extends SceneTree

const TITLE := preload("res://game/ui/title.gd")

var _selected := -1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(960, 540)
	var title := TITLE.new()
	root.add_child(title)
	title.training_requested.connect(func(index: int) -> void: _selected = index)
	await process_frame
	_click(title._training.get_global_rect().get_center(), MOUSE_BUTTON_LEFT)
	await process_frame
	await process_frame
	var last_index := title._room_buttons.get_child_count() - 1
	var last := title._room_buttons.get_child(last_index) as Button
	var viewport := root.get_visible_rect()
	if not _expect(title._room_buttons.columns == 2 and not title._scroll_hint.visible
		and not title._room_scroll.get_v_scroll_bar().visible
		and viewport.encloses(title._menu.get_global_rect())
		and title._room_scroll.get_global_rect().encloses(last.get_global_rect()),
		"Two columns fit every training button in a 960x540 window"):
		return
	root.size = Vector2i(720, 450)
	await process_frame
	await process_frame
	var list_rect := title._room_scroll.get_global_rect()
	if not _expect(title._room_buttons.columns == 1 and title._scroll_hint.visible
		and title._room_scroll.get_v_scroll_bar().visible
		and root.get_visible_rect().encloses(title._menu.get_global_rect())
		and not list_rect.has_point(last.get_global_rect().get_center()),
		"A narrow window shows the scroll bar and a visible hint below the list"):
		return
	for _tick in 14:
		_click(list_rect.get_center(), MOUSE_BUTTON_WHEEL_DOWN)
		await process_frame
	var at := last.get_global_rect().get_center()
	if not _expect(list_rect.has_point(at), "Wheel scrolling brings the last lesson into the narrow list"):
		return
	_click(at, MOUSE_BUTTON_LEFT)
	if not _expect(_selected == last_index and not title._room_scroll.visible and not title._scroll_hint.visible,
		"The last lesson can be selected and the launcher returns to its collapsed state"):
		return
	print("Training menu passed: two columns at 960x540, narrow scroll hint, scroll bar and lesson selection.")
	quit()


func _click(at: Vector2, button: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.button_index = button
	event.pressed = true
	root.push_input(event, true)
	event.pressed = false
	root.push_input(event, true)


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
		quit(1)
	return condition
