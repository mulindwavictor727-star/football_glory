class_name UiInputConfig
extends RefCounted

const ACTION_KEYS: Dictionary = {
	"match_toggle_pause": KEY_SPACE,
	"match_speed_1": KEY_1,
	"match_speed_2": KEY_2,
	"match_speed_3": KEY_3,
	"match_speed_4": KEY_4,
	"ui_back_menu": KEY_ESCAPE,
	"debug_toggle_overlay": KEY_D,
}


static func register_default_actions() -> void:
	_register_action("match_toggle_pause", KEY_SPACE)
	_register_action("match_speed_1", KEY_1)
	_register_action("match_speed_2", KEY_2)
	_register_action("match_speed_3", KEY_3)
	_register_action("match_speed_4", KEY_4)
	_register_action("ui_back_menu", KEY_ESCAPE)
	_register_action("debug_toggle_overlay", KEY_D)
	if not InputMap.has_action("ui_focus_next"):
		InputMap.add_action("ui_focus_next")
	if not InputMap.has_action("ui_focus_prev"):
		InputMap.add_action("ui_focus_prev")
	_register_key_if_missing("ui_focus_next", KEY_TAB)
	_register_key_if_missing("ui_focus_prev", KEY_TAB, true)


static func _register_action(action_name: String, key_code: Key) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name)
	_register_key_if_missing(action_name, key_code)


static func _register_key_if_missing(
	action_name: String, key_code: Key, shift: bool = false
) -> void:
	for event: InputEvent in InputMap.action_get_events(action_name):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if key_event.keycode == key_code and key_event.shift_pressed == shift:
				return
	var key_event: InputEventKey = InputEventKey.new()
	key_event.keycode = key_code
	key_event.shift_pressed = shift
	key_event.pressed = true
	InputMap.action_add_event(action_name, key_event)
