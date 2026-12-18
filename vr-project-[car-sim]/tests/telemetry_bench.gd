extends SceneTree
## Controlled benchmark. Each run uses a fresh process and isolated settings.
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var service = root.get_node("DrivingTelemetry")
	var hz := int(OS.get_environment("TELEMETRY_HZ"))
	root.get_node("Settings").set_rate(hz)
	root.get_node("Settings").set_sharing(hz > 0)
	# Measure the same callback directly instead of double sampling.
	service.set_physics_process(false)
	var runner := TestCase.RUNNER.instantiate() as ExamRunner
	root.add_child(runner)
	await process_frame
	runner.car.held_controls = {"select": "D", "throttle": 0.16}
	print("BENCH READY ", service.host.stats())
	var frames := []
	var costs := []
	var physics := []
	var last := Time.get_ticks_usec()
	var start := 0
	var emitted := 0
	for i in 420:
		await physics_frame
		var now := Time.get_ticks_usec()
		if hz > 0:
			service._physics_process(1.0 / 60.0)
		var cost := Time.get_ticks_usec() - now
		if i == 119:
			start = now
			emitted = service.host.stats().get("emitted", 0)
		if i >= 120:
			costs.append(cost)
			frames.append(now - last)
			physics.append(roundi(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1e6))
		last = now
	var stats: Dictionary = service.host.stats()
	var elapsed := (last - start) / 1e6
	print("BENCH DATA ", JSON.stringify({"frame_us": percentiles(frames),
		"adapter_us": percentiles(costs), "physics_monitor_us": percentiles(physics),
		"seconds": elapsed, "emits_per_s": (stats.get("emitted", 0) - emitted) / elapsed,
		"stats": stats}))
	quit()

func percentiles(samples: Array) -> Array:
	samples.sort()
	return [samples[149], samples[284], samples[296]]
