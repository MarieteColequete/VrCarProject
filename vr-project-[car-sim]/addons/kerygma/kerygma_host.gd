class_name KerygmaHost
extends RefCounted
## Call flush every tick, including while paused. Handlers take and return PackedByteArray.
signal connected(id: int)
signal disconnected(id: int)

var error := ""
var rate := 30
var running := false
var _bridge
var _id := ""
var _title := ""
var _channels := {}
var _latest := {}
var _elapsed := 0.0

func configure(id: String, title: String) -> void:
	if running:
		return
	_id = id
	_title = title
	_channels.clear()
	_bridge = null
	if ClassDB.class_exists("KerygmaBridge") and ClassDB.can_instantiate("KerygmaBridge"):
		_bridge = ClassDB.instantiate("KerygmaBridge")

func declare_state(key: String, format: String, description := "", handler := Callable()) -> bool:
	return _declare(key, format, description, false, handler)

func declare_event(key: String, format: String, description := "") -> bool:
	return _declare(key, format, description, true, Callable())

func _declare(key: String, format: String, description: String, event: bool, handler: Callable) -> bool:
	if running or key.is_empty() or key in _channels or format not in Kerygma.FORMATS:
		error = "Invalid or duplicate declaration: " + key
		return false
	_channels[key] = {"id": _channels.size() + 1, "format": format, "event": event}
	if _bridge:
		_bridge.register_channel(key, (format + " " + description).strip_edges(), event, handler)
	return true

func start() -> bool:
	if not running:
		error = _bridge.listen(_id, _title) if _bridge else "Kerygma native library unavailable"
		running = error.is_empty()
		_elapsed = 1.0
	return running

func due(delta: float) -> bool:
	_elapsed += delta
	var interval := 1.0 / maxi(1, rate)
	if not running or _elapsed + 0.000001 < interval:
		return false
	_elapsed = maxf(0, _elapsed - interval) if _elapsed < 2 * interval else 0.0
	return true

func publish(key: String, value: Variant) -> bool:
	if not running or not _channels.has(key) or _channels[key].event:
		return false
	if value == null:
		if _latest.erase(key):
			_bridge.clear_state(_channels[key].id)
		return true
	if _latest.has(key) and typeof(_latest[key]) == typeof(value) and _latest[key] == value:
		return true
	if not _send(key, value):
		return false
	_latest[key] = value.duplicate(true) if value is Array or value is Dictionary else value
	return true

func emit_event(key: String, value: Variant) -> bool:
	return running and _channels.has(key) and _channels[key].event and _send(key, value)

func _send(key: String, value: Variant) -> bool:
	var channel: Dictionary = _channels[key]
	var data: Variant = Kerygma.encode(channel.format, value)
	if data == null:
		error = "Invalid " + channel.format + " for " + key
		return false
	return _bridge.submit(channel.id, data)

func flush() -> void:
	if running:
		for peer in _bridge.pump():
			if peer > 0:
				connected.emit(peer - 1)
			else:
				disconnected.emit(-peer - 1)

func stats() -> Dictionary:
	return _bridge.stats() if running else {}

func stop() -> void:
	if running:
		running = false
		_latest.clear()
		_bridge.stop()
