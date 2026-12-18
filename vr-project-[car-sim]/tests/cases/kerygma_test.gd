extends TestCase

func run() -> void:
	var service = root.get_node("DrivingTelemetry")
	var settings = root.get_node("Settings")
	var saved: bool = settings.share_telemetry
	var rate: int = settings.publication_rate
	settings.set_sharing(false)
	expect(not service.host.running, "disabled host")
	expect(Kerygma.encode(Kerygma.FLOAT32, 45.0).hex_encode() == "00003442", "little endian speed")
	expect(Kerygma.encode(Kerygma.UINT32, -1) == null, "reject unsigned overflow")
	if not ClassDB.class_exists("KerygmaBridge"):
		settings.set_sharing(true)
		expect(not service.host.running, "unsupported builds stay offline")
	else:
		settings.set_sharing(true)
		expect(service.host.running, "toggle starts listener")
		var runner := RUNNER.instantiate() as ExamRunner
		runner.autostart = false
		root.add_child(runner)
		runner.load_scenario(STOP_JUNCTION)
		await process_frame
		runner.session.begin()
		expect(service.phase() == "driving", "running phase")
		var attempt: int = service.attempt
		runner.session.report_fault(load(FAULTS % "stop_not_made"), Vector3.ZERO)
		await physics_frame
		expect(service.phase() == "results", "elimination reflected")
		runner.session.restart()
		await process_frame
		await process_frame
		expect(service.attempt > attempt and runner.session.faults.is_empty(), "clean retry")
		runner.free()
		expect(service.phase() == "menu", "clear readings on exit")
		settings.reset_to_defaults()
		expect(service.host.running and settings.publication_rate == 30, "desktop telemetry defaults")
		settings.set_sharing(false)
		settings.set_sharing(true)
		expect(service.host.running, "restart listener")
	settings.set_rate(rate)
	settings.set_sharing(saved)
