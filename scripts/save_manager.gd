extends Node
## Crash-safe JSON save file in user:// (works offline on Android).

const SAVE_PATH := "user://savegame.json"
const TMP_PATH := "user://savegame.tmp"
const BAK_PATH := "user://savegame.bak"
const VERSION := 1

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH) or FileAccess.file_exists(BAK_PATH)

func peek_seed() -> int:
	var data := read_save()
	return int(data.get("seed", 0))

func write_save(data: Dictionary) -> bool:
	var payload: Dictionary = data.duplicate(true)
	payload["version"] = VERSION
	payload["saved_at"] = Time.get_datetime_string_from_system()
	var file := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Could not open save temp file: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()

	var dir := DirAccess.open("user://")
	if dir == null:
		push_warning("Could not open user:// for saving.")
		return false
	if dir.file_exists("savegame.bak"):
		dir.remove("savegame.bak")
	if dir.file_exists("savegame.json"):
		dir.copy("savegame.json", "savegame.bak")
		dir.remove("savegame.json")
	var err := dir.rename("savegame.tmp", "savegame.json")
	if err != OK:
		push_warning("Save rename failed: %s" % error_string(err))
		if dir.file_exists("savegame.bak"):
			dir.rename("savegame.bak", "savegame.json")
		return false
	return true

func read_save() -> Dictionary:
	var data := _read_file(SAVE_PATH)
	if data.is_empty():
		data = _read_file(BAK_PATH)
	return data

func _read_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var text := FileAccess.get_file_as_string(path)
	if text.strip_edges().is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		var data: Dictionary = parsed
		var version: int = int(data.get("version", 0))
		if version > VERSION:
			push_warning("Save file is from a newer version (%d)." % version)
		return data
	push_warning("Save file is not valid JSON: " + path)
	return {}

func clear_save() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	if dir.file_exists("savegame.json"):
		dir.remove("savegame.json")
	if dir.file_exists("savegame.tmp"):
		dir.remove("savegame.tmp")
	if dir.file_exists("savegame.bak"):
		dir.remove("savegame.bak")
