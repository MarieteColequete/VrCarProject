extends SceneTree
## Disposable rendering and keyboard check for the shared options panel.
func _initialize() -> void:
	_show.call_deferred()

func _show() -> void:
	var menu = load("res://ui/menus/main_menu_ui.tscn").instantiate()
	root.add_child(menu)
	await process_frame
	var panel = menu.get_node("%OptionsMenu")
	menu.open_options()
	var toggle = panel.get_node("%ShareCheck")
	toggle.grab_focus()
	toggle.button_pressed = true
	await create_timer(2.0).timeout
	print("SETTINGS ", panel.get_global_rect(), " ", panel.get_node("%HostStatus").text)
	await create_timer(5.0).timeout
	quit()
