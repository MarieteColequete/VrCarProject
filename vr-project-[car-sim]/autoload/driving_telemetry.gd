extends Node
## Local public instruments and exam facts. The simulation has no dependency on the host.

const STATES := {
	"vehicle.speed": "f32-le indicated km/h", "vehicle.rpm": "f32-le rpm",
	"vehicle.gear": "utf8 dashboard", "vehicle.gear_number": "i32-le reverse=-1",
	"vehicle.engine_state": "utf8 off/cranking/running", "vehicle.steering": "f32-le radians left positive",
	"vehicle.throttle": "f32-le 0..1", "vehicle.brake": "f32-le 0..1",
	"vehicle.handbrake": "bool", "vehicle.reversing": "bool",
	"vehicle.acceleration": "json v1 forward/left/up m/s2", "vehicle.yaw_rate": "f32-le rad/s",
	"vehicle.wheel_speed": "json v1 wheels FL FR RL RR m/s", "vehicle.wheel_slip": "json v1 wheels FL FR RL RR ratio",
	"vehicle.rear_slip": "f32-le radians", "vehicle.abs": "bool", "vehicle.tcs": "bool",
	"vehicle.esc": "bool", "vehicle.shifting": "bool", "vehicle.throttle_scale": "f32-le 0..1",
	"lights.indicator": "utf8 off/left/right/hazard/unknown", "lights.headlights": "bool",
	"lights.brake": "bool", "lights.reverse": "bool", "game.phase": "utf8", "game.paused": "bool",
	"exam.id": "utf8 opaque attempt identifier", "exam.scenario": "json v1 id/title/category/difficulty", "exam.attempt": "u32-le",
	"exam.elapsed": "f32-le seconds", "exam.time_limit": "f32-le seconds 0=unlimited",
	"exam.step": "json v1 title/instruction", "exam.progress": "json v1 completed/total",
	"exam.faults": "u32-le", "exam.faults.minor": "u32-le", "exam.faults.serious": "u32-le",
	"exam.faults.critical": "u32-le", "exam.policy": "json v1 tiers",
	"exam.result": "json v1 outcome or null", "navigation.instruction": "utf8",
	"navigation.distance": "f32-le metres", "navigation.speed_limit": "f32-le active zone km/h",
}
const EVENTS := ["exam.started", "exam.step_changed", "exam.fault", "exam.finished", "exam.restarted",
	"vehicle.stalled", "vehicle.shift_refused", "vehicle.aid_activated", "game.pause_changed"]

var host := KerygmaHost.new()
var attempt := 0
var _exam_id := ""
var runner: ExamRunner
var _edges := {}
var _paused := false
var _dirty := true
var _last_phase := ""
var _limits := []

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_physics_priority = 100
	host.configure("org.vrcarproject.game", "VR Driving Test")
	for key: String in STATES:
		var spec: String = STATES[key]
		var fmt := spec.get_slice(" ", 0)
		host.declare_state(key, fmt, spec.substr(fmt.length()).strip_edges())
	for key: String in EVENTS:
		host.declare_event(key, Kerygma.JSON_DATA, "v1 attempt")
	Settings.telemetry_changed.connect(_apply)
	_apply()

func _apply() -> void:
	host.rate = Settings.publication_rate
	if Settings.sharing_enabled():
		if not host.running:
			_dirty = true
			_edges.clear()
			_paused = get_tree().paused
			host.start()
	else:
		host.stop()
	set_physics_process(host.running)

func observe(active: ExamRunner) -> void:
	runner = active
	active.tree_exiting.connect(_leave.bind(active), CONNECT_ONE_SHOT)
	active.scenario_loaded.connect(_loaded.bind(active))
	var session := active.session
	session.started.connect(_event.bind("exam.started", {}, active))
	session.restart_requested.connect(_event.bind("exam.restarted", {}, active))
	session.step_changed.connect(_step.bind(active))
	session.fault_committed.connect(_fault.bind(active))
	session.finished.connect(_finish.bind(active))

func _leave(active: ExamRunner) -> void:
	if active == runner:
		runner = null
		_dirty = true
		_limits.clear()

func _loaded(_scenario: Scenario, _car: Node3D, active: ExamRunner) -> void:
	runner = active
	attempt += 1
	_exam_id = Crypto.new().generate_random_bytes(16).hex_encode()
	_edges.clear()
	_dirty = true
	_limits.clear()

func _event(key: String, data: Dictionary, active: ExamRunner) -> void:
	if active == runner and host.running:
		host.emit_event(key, data.merged({"version": 1, "attempt": attempt, "exam_id": _exam_id}))
		_dirty = true

func _step(step: ScenarioStep, active: ExamRunner) -> void:
	_event("exam.step_changed", {"title": step.title, "instruction": step.instruction}, active)

func _fault(record: FaultRecord, active: ExamRunner) -> void:
	_event("exam.fault", {"id": record.def.id, "title": record.def.title,
		"tier": record.def.tier, "time": record.time}, active)

func _outcome(result: ScenarioResult) -> Dictionary:
	return {"version": 1, "attempt": attempt, "passed": result.passed, "reason": result.reason,
		"failing_tier": result.failing_tier, "duration": result.duration,
		"completed": result.steps_completed, "total": result.step_count}

func _finish(result: ScenarioResult, active: ExamRunner) -> void:
	_event("exam.finished", _outcome(result), active)

func phase() -> String:
	if not is_instance_valid(runner) or not is_instance_valid(runner.car):
		return "menu"
	if runner.session.state == ExamSession.State.FINISHED:
		return "results"
	if runner.map_scene:
		return "free_drive"
	return "driving" if runner.session.is_running() else "briefing"

func _physics_process(delta: float) -> void:
	if _paused != get_tree().paused:
		_paused = get_tree().paused
		_event("game.pause_changed", {"paused": _paused}, runner)
	var current := phase()
	if current != "menu" and not _paused and "signals" in runner.car:
		var bus: CarSignals = runner.car.signals
		_edge("stalled", bus.stalled)
		_edge("shift_refused", bus.shift_refused)
		_edge("abs", bus.abs_active)
		_edge("tcs", bus.tcs_active)
		_edge("esc", bus.esc_active)
	if host.due(delta) or _dirty or current != _last_phase:
		host.publish("game.phase", current)
		host.publish("game.paused", _paused)
		if current == "menu":
			if _last_phase != current:
				for key: String in STATES:
					if not key.begins_with("game."):
						host.publish(key, null)
		else:
			if "signals" in runner.car:
				_vehicle(runner.car.signals, runner.car.probe)
			_exam(runner.session, _dirty or current != _last_phase)
		_last_phase = current
		_dirty = false
	host.flush()

func _edge(key: String, on: bool) -> void:
	if on and not _edges.get(key, false):
		if key in ["abs", "tcs", "esc"]:
			_event("vehicle.aid_activated", {"aid": key}, runner)
		else:
			_event("vehicle." + key, {}, runner)
	_edges[key] = on

func _vehicle(s: CarSignals, probe: VehicleProbe) -> void:
	host.publish("vehicle.speed", absf(s.vehicle_speed) * 3.6)
	host.publish("vehicle.rpm", s.rpm)
	host.publish("vehicle.gear", s.gear_letter)
	host.publish("vehicle.gear_number", s.gear)
	host.publish("vehicle.engine_state", CarDynamics.EngineState.keys()[s.engine_state].to_lower())
	host.publish("vehicle.steering", s.steer_angle)
	host.publish("vehicle.throttle", s.throttle_position)
	host.publish("vehicle.brake", s.brake_pedal)
	host.publish("vehicle.handbrake", probe.handbrake == VehicleProbe.Toggle.ON)
	host.publish("vehicle.reversing", s.reverse_switch)
	host.publish("vehicle.acceleration", {"version": 1, "forward": s.accel.x, "left": s.accel.y, "up": s.accel_up})
	host.publish("vehicle.yaw_rate", s.yaw_rate)
	host.publish("vehicle.wheel_speed", {"version": 1, "wheels": Array(s.wheel_speed)})
	host.publish("vehicle.wheel_slip", {"version": 1, "wheels": Array(s.wheel_slip)})
	host.publish("vehicle.rear_slip", s.rear_slip)
	host.publish("vehicle.abs", s.abs_active)
	host.publish("vehicle.tcs", s.tcs_active)
	host.publish("vehicle.esc", s.esc_active)
	host.publish("vehicle.shifting", s.shifting)
	host.publish("vehicle.throttle_scale", s.throttle_scale)
	host.publish("lights.indicator", VehicleProbe.Indicator.keys()[probe.indicator].to_lower())
	host.publish("lights.headlights", probe.headlights == VehicleProbe.Toggle.ON)
	host.publish("lights.brake", s.brake_light)
	host.publish("lights.reverse", s.reverse_light)

func _exam(session: ExamSession, changed: bool) -> void:
	host.publish("exam.elapsed", session.elapsed)
	var tablet: CarTablet = runner.car.get("tablet") if "tablet" in runner.car else null
	host.publish("navigation.distance", tablet.left if tablet and tablet.left >= 0 else null)
	if changed:
		var d := session.definition
		host.publish("exam.id", _exam_id if phase() != "free_drive" else null)
		host.publish("exam.attempt", attempt)
		host.publish("exam.scenario", {"version": 1, "id": d.id, "title": d.title,
			"category": d.category, "difficulty": d.difficulty})
		host.publish("exam.time_limit", d.time_limit)
		var step := session.current_step()
		host.publish("exam.step", {"version": 1, "title": step.title if step else "",
			"instruction": step.instruction if step else ""})
		host.publish("navigation.instruction", tablet.instruction if tablet else null)
		var total := session.steps.size()
		host.publish("exam.progress", {"version": 1, "completed": session.steps_completed, "total": total})
		var counts := {}
		for fault: FaultRecord in session.faults:
			counts[fault.def.tier] = counts.get(fault.def.tier, 0) + 1
		host.publish("exam.faults", session.faults.size())
		for key: StringName in [&"minor", &"serious", &"critical"]:
			host.publish("exam.faults." + key, counts.get(key, 0))
		var tiers := []
		for tier in d.policy.tiers:
			tiers.append({"id": tier.id, "title": tier.title, "max_allowed": tier.max_allowed,
				"eliminating": tier.eliminating, "count": counts.get(tier.id, 0)})
		host.publish("exam.policy", {"version": 1, "tiers": tiers})
		host.publish("exam.result", _outcome(session.result) if session.result else null)
		var rules := runner.world().store(Schema.RULE)
		_limits.clear()
		for row in rules.size():
			var params: Dictionary = rules.column(&"params")[row]
			var steps: PackedInt64Array = rules.column(&"active_steps")[row]
			if params.has("limit_kmh") and params.has("zone") and (steps.is_empty() or steps.has(session.steps_completed if step else -1)):
				_limits.append(params)
	var limit: Variant = null
	if session.is_running():
		for p: Dictionary in _limits:
			if runner.world().get_value(Schema.ZONE, p.zone, &"inside"):
				limit = p.limit_kmh if limit == null else minf(limit, p.limit_kmh)
	host.publish("navigation.speed_limit", limit)

func _exit_tree() -> void:
	host.stop()
