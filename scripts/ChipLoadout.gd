class_name ChipLoadout
extends RefCounted

const Program = preload("res://scripts/ChipProgram.gd")
const FILE := "user://deadweight_chips_v2.json"
const CUSTOM := 6

# There is one selector. The saved custom design is independent of the installed chip.
var choice: int
var custom: Program


func _init(index := 0, design: Program = null) -> void:
	choice = index
	custom = design.copy() if design else Program.new(index)


func copy() -> ChipLoadout:
	return new(choice, custom)


static func chip_name(index: int) -> String:
	return "Свой чип" if index == CUSTOM else Program.PRESETS[index]


func make_chip(index := -1) -> Program:
	var pick := choice if index < 0 else index
	return custom.copy() if pick == CUSTOM else Program.new(pick)


static func load_pair(path := FILE) -> Array:
	var pair := [new(), new(2)]
	var source := path
	if not FileAccess.file_exists(path) and path == FILE:
		source = Program.FILE
	if not FileAccess.file_exists(source):
		return pair
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
	if not data is Array or data.size() != 2:
		return pair
	for i in 2:
		var entry: Variant = data[i]
		var legacy := entry is Array
		if not legacy and not entry is Dictionary:
			continue
		var design := Program.decode(entry if legacy else entry.get("custom"))
		if design == null:
			continue
		if legacy:
			var index := Program.PRESETS.find(design.title())
			pair[i] = new(CUSTOM if index < 0 else index, design)
		elif Program.valid_index(entry.get("choice"), CUSTOM + 1):
			pair[i] = new(int(entry.choice), design)
	return pair


static func save_pair(pair: Array, path := FILE) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	var data := []
	for profile in pair:
		data.append({"choice": profile.choice, "custom": profile.custom.slots})
	file.store_string(JSON.stringify(data))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)
	)
