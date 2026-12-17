extends RefCounted
class_name InteractPromptHelper
## Shared helper for formatting world-space interact prompts from the `interact` InputMap action.


static func get_interact_key_label() -> String:
	if InputMap.has_action(&"interact"):
		for ev in InputMap.action_get_events(&"interact"):
			if ev is InputEventKey:
				var key_ev := ev as InputEventKey
				var label: String = key_ev.as_text_physical_keycode()
				if label.is_empty():
					label = OS.get_keycode_string(key_ev.keycode)
				if not label.is_empty():
					return label
	return "G"


static func get_prompt_text(verb: String = "Interact") -> String:
	return "[%s] %s" % [get_interact_key_label(), verb]
