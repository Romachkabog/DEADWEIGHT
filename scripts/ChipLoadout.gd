class_name ChipLoadout
extends RefCounted

const Kit = preload("res://scripts/RobotKit.gd")
const Program = preload("res://scripts/ChipProgram.gd")
const FILE := "user://deadweight_chips_v3.json"
const PREVIOUS := "user://deadweight_chips_v2.json"
const CUSTOM := 6

# There is one selector. The saved custom design is independent of the installed chip.
var kit: Kit
var choice: int
var custom: Program


func _init(index := 0, design: Program = null) -> void:
	choice = index
	custom = design.copy() if design else Program.new(index)


func copy() -> ChipLoadout:
	var profile := new(choice, custom)
	profile.kit = kit.copy() if kit else null
	return profile


func data() -> Dictionary:
	return {"choice": choice, "custom": custom.slots, "kit": kit.data() if kit else null}


func cpu() -> int:
	return kit.clock() if kit else Program.B.CPU_CLOCK_MHZ


static func decode(entry: Variant) -> ChipLoadout:
	if not entry is Dictionary or not Program.valid_index(entry.get("choice"), CUSTOM + 1):
		return null
	var design := Program.decode(entry.get("custom"))
	if design == null:
		return null
	var profile := new(int(entry.choice), design)
	profile.kit = Kit.decode(entry.get("kit"))
	return profile


static func chip_name(index: int) -> String:
	return "Свой чип" if index == CUSTOM else Program.PRESETS[index]


func make_chip(index := -1) -> Program:
	var pick := choice if index < 0 else index
	return custom.copy() if pick == CUSTOM else Program.new(pick)


static func load_pair(path := FILE) -> Array:
	var pair := [new(), new(2)]
	var source := path
	if not FileAccess.file_exists(path) and path == FILE:
		source = PREVIOUS if FileAccess.file_exists(PREVIOUS) else Program.FILE
	if not FileAccess.file_exists(source):
		return pair
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(source))
	if not data is Array or data.size() != 2:
		return pair
	for i in 2:
		var entry: Variant = data[i]
		if entry is Array:
			var design := Program.decode(entry)
			if design:
				var index := Program.PRESETS.find(design.title())
				pair[i] = new(CUSTOM if index < 0 else index, design)
		else:
			var profile := decode(entry)
			if profile:
				pair[i] = profile
	return pair


static func save_pair(pair: Array, path := FILE) -> Error:
	return write_data([pair[0].data(), pair[1].data()], path)


static func write_data(payload: Array, path: String) -> Error:
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(payload))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)
	)
