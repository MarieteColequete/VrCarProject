extends SceneTree
## Disposable live fixture. No permanent settings or player saves.
func _initialize() -> void:
	_start.call_deferred()

func _start() -> void:
	var runner := TestCase.RUNNER.instantiate() as ExamRunner
	root.add_child(runner)
	await process_frame
	await physics_frame
	var car = runner.car
	car.held_controls = {"select": "D", "throttle": 0.16}
	print("DRIVING READY ", root.get_node("DrivingTelemetry").host.stats())
	var frames := []
	var last := Time.get_ticks_usec()
	for i in 1800:
		await physics_frame
		var now := Time.get_ticks_usec()
		if i >= 60:
			frames.append(now - last)
		last = now
		if i == 300:
			car.held_controls = {"select": "D", "brake": 0.5}
		if i == 480:
			print("FAULT MS ", roundi(Time.get_unix_time_from_system() * 1000))
			runner.session.report_fault(load(TestCase.FAULTS % "speeding_serious"), Vector3.ZERO)
		if i == 1000:
			runner.session.report_fault(load(TestCase.FAULTS % "stop_not_made"), Vector3.ZERO)
		if i == 1350:
			runner.session.restart()
	frames.sort()
	print("QA frames us ", frames[870], " ", frames[1653], " ", frames[1722], " ", root.get_node("DrivingTelemetry").host.stats())
	quit()
