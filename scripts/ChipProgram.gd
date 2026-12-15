class_name ChipProgram
extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
const Rig = preload("res://scripts/ActiveRig.gd")

enum Sensor { ALWAYS, NEAR, FAR, ATTACK, GUARD, RETURNING, TIRED, HEAD, TORSO, FOE_TIRED, ARM }
enum Action { ADAPT, HEAD, BODY, LEGS, BLOCK, BACK, CLOSE, REST }

const SENSORS := [
	"Всегда",
	"В зоне удара",
	"Соперник далеко",
	"Соперник атакует",
	"Соперник в блоке",
	"Возврат после удара",
	"Стамина ниже 40%",
	"Голова врага < 40%",
	"Корпус врага < 40%",
	"Враг устал",
	"Своя рука изношена"
]
const ACTIONS := [
	"Выбрать цель",
	"В голову",
	"В корпус",
	"По ногам",
	"Блок",
	"Шаг назад",
	"Сблизиться",
	"Восстановиться"
]
const SENSOR_MHZ := [2, 4, 4, 12, 10, 11, 5, 8, 8, 9, 7]
const ACTION_MHZ := [18, 10, 8, 14, 9, 7, 6, 5]
const PRESETS := ["Баланс", "Натиск", "Контратака"]
const SIZE := 6
const MIN_ACTIVE := 4
const FILE := "user://deadweight_chips_v1.json"

var slots: Array = []


static func rule(sensor: Sensor, action: Action, priority: int, enabled := true) -> Dictionary:
	return {"sensor": sensor, "action": action, "priority": priority, "enabled": enabled}


func _init(preset := 0) -> void:
	match preset:
		1:
			slots = [
				rule(Sensor.RETURNING, Action.HEAD, 95),
				rule(Sensor.FOE_TIRED, Action.HEAD, 90),
				rule(Sensor.GUARD, Action.LEGS, 75),
				rule(Sensor.NEAR, Action.BODY, 55),
				rule(Sensor.FAR, Action.CLOSE, 30),
				rule(Sensor.ATTACK, Action.BLOCK, 65, false)
			]
		2:
			slots = [
				rule(Sensor.ATTACK, Action.BLOCK, 98),
				rule(Sensor.RETURNING, Action.HEAD, 90),
				rule(Sensor.TIRED, Action.REST, 80),
				rule(Sensor.TORSO, Action.BODY, 70),
				rule(Sensor.NEAR, Action.ADAPT, 25),
				rule(Sensor.ARM, Action.BACK, 85, false)
			]
		_:
			slots = [
				rule(Sensor.ATTACK, Action.BLOCK, 90),
				rule(Sensor.TIRED, Action.REST, 80),
				rule(Sensor.GUARD, Action.LEGS, 70),
				rule(Sensor.HEAD, Action.HEAD, 60),
				rule(Sensor.NEAR, Action.ADAPT, 35),
				rule(Sensor.FAR, Action.CLOSE, 20, false)
			]


func copy() -> ChipProgram:
	var other := new()
	other.slots = slots.duplicate(true)
	return other


func title() -> String:
	for i in PRESETS.size():
		if slots == new(i).slots:
			return PRESETS[i]
	return "Своя схема"


func active_count() -> int:
	var total := 0
	for slot in slots:
		total += int(slot.enabled)
	return total


func cost(index: int) -> int:
	var slot: Dictionary = slots[index]
	return SENSOR_MHZ[slot.sensor] + ACTION_MHZ[slot.action]


func load_mhz() -> int:
	var total := 0
	for i in slots.size():
		if slots[i].enabled:
			total += cost(i)
	return total


func delay() -> float:
	return maxi(0, load_mhz() - B.CPU_CLOCK_MHZ) * B.THROTTLE_PER_MHZ


func matches(sensor: Sensor, bot: Rig, foe: Rig, distance: float) -> bool:
	match sensor:
		Sensor.ALWAYS:
			return true
		Sensor.NEAR:
			return distance <= B.ATTACK_DISTANCE
		Sensor.FAR:
			return distance > B.ATTACK_DISTANCE
		Sensor.ATTACK:
			return foe.attacking and foe.release_time < 0 and distance < B.CHIP_THREAT_RANGE
		Sensor.GUARD:
			return foe.guarding
		Sensor.RETURNING:
			return foe.attacking and foe.release_time >= 0
		Sensor.TIRED:
			return bot.stamina < B.CHIP_FATIGUE
		Sensor.HEAD:
			return foe.hp.Head < foe.capacity.Head * B.CHIP_WEAK_HP
		Sensor.TORSO:
			return foe.hp.Torso < foe.capacity.Torso * B.CHIP_WEAK_HP
		Sensor.FOE_TIRED:
			return foe.stamina < B.CHIP_FATIGUE
		Sensor.ARM:
			return bot.hp.ArmL * 2 < bot.capacity.ArmL or bot.hp.ArmR * 2 < bot.capacity.ArmR
	return false


func choose(bot: Rig, foe: Rig, distance: float, can_strike: bool) -> int:
	var picked := -1
	var best := -1
	for i in slots.size():
		var slot: Dictionary = slots[i]
		if (
			not slot.enabled
			or slot.priority <= best
			or not matches(slot.sensor, bot, foe, distance)
		):
			continue
		match slot.action:
			Action.ADAPT, Action.HEAD, Action.BODY, Action.LEGS:
				if not can_strike or distance > B.ATTACK_DISTANCE or distance < B.RETREAT_DISTANCE:
					continue
			Action.BLOCK:
				if not bot.can_guard() or distance > B.CHIP_THREAT_RANGE:
					continue
			Action.BACK:
				if distance >= B.CHIP_BACKSTEP_RANGE:
					continue
			Action.CLOSE:
				if distance <= B.ATTACK_DISTANCE:
					continue
			Action.REST:
				if bot.stamina >= B.RESUME_STAMINA:
					continue
		best = slot.priority
		picked = i
	return picked


static func valid_index(value: Variant, size: int) -> bool:
	return (
		(value is float or value is int) and value >= 0 and value < size and value == floor(value)
	)


static func decode(rows: Variant) -> ChipProgram:
	if not rows is Array or rows.size() != SIZE:
		return null
	var program := new()
	for i in SIZE:
		var row: Variant = rows[i]
		if not row is Dictionary or not row.get("enabled") is bool:
			return null
		if (
			not valid_index(row.get("sensor"), SENSORS.size())
			or not valid_index(row.get("action"), ACTIONS.size())
		):
			return null
		if not valid_index(row.get("priority"), 101) or row.priority < 1:
			return null
		program.slots[i] = rule(int(row.sensor), int(row.action), int(row.priority), row.enabled)
	return program if program.active_count() >= MIN_ACTIVE else null


static func load_pair(path := FILE) -> Array:
	var pair := [new(), new(2)]
	if FileAccess.file_exists(path):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if data is Array and data.size() == 2:
			for i in 2:
				var decoded := decode(data[i])
				if decoded:
					pair[i] = decoded
	return pair


static func save_pair(pair: Array, path := FILE) -> Error:
	# Replace the previous pair only once both programs have been written.
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify([pair[0].slots, pair[1].slots]))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(
		ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(path)
	)
