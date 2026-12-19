extends Node
## Global story and dialogue flag registry persisted across zones and rooms.

signal flag_changed(flag: StringName, value: bool)

var _flags: Dictionary = {}


func has_flag(flag: StringName) -> bool:
	if flag == &"":
		return true
	return bool(_flags.get(flag, false))


func set_flag(flag: StringName, value: bool = true) -> void:
	if flag == &"":
		return
	var previous: bool = has_flag(flag)
	if value:
		_flags[flag] = true
	else:
		_flags.erase(flag)
	if previous != value:
		flag_changed.emit(flag, value)


func clear_all() -> void:
	_flags.clear()


func export_save_data() -> Dictionary:
	var out: Dictionary = {}
	for k in _flags.keys():
		if bool(_flags[k]):
			out[String(k)] = true
	return out


func import_save_data(data: Dictionary) -> void:
	_flags.clear()
	for k in data.keys():
		if bool(data[k]):
			var flag := StringName(String(k))
			_flags[flag] = true
			flag_changed.emit(flag, true)
