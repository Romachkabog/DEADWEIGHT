class_name RobotKit
extends RefCounted

# Adjacent even/odd model IDs are industrial and league variants of the same weight.
const B = preload("res://scripts/BalanceConfig.gd")
const SERIES := ["Цех", "Лига"]
const DRIVES := [&"ArmL", &"ArmR", &"LegL", &"LegR"]
enum { HEAD, CORE, ARM_L, ARM_R, FIST_L, FIST_R, LEG_L, LEG_R, FOOT_L, FOOT_R }
const LABELS := [
	"Голова",
	"Корпус",
	"Левая рука",
	"Правая рука",
	"Левый кулак",
	"Правый кулак",
	"Левая нога",
	"Правая нога",
	"Левая ступня",
	"Правая ступня"
]
const TYPE := [0, 1, 2, 2, 3, 3, 4, 4, 5, 5]
const CLASSES := ["Лёгкий", "Средний", "Тяжёлый"]
const MODELS := [
	["Искатель", "Стриж", "Клепальщик", "Фантом", "Барон", "Монолит"],
	["Ферма", "Дельта", "Котёл", "Вектор", "Литейщик", "Титан"],
	["Трос", "Стрела", "Привод", "Ротор", "Пресс", "Атлант"],
	["Шайба", "Стингер", "Кастет", "Комета", "Кувалда", "Метеор"],
	["Рессора", "Спринт", "Шатун", "Марш", "Опора", "Колосс"],
	["Шип", "Скат", "Трак", "Контур", "Якорь", "Бастион"]
]
# Per installed part. Hands share arm integrity, soles share leg integrity.
const KG := [
	[6, 5, 8, 7, 12, 11],
	[35, 32, 44, 41, 57, 54],
	[5, 4, 8, 7, 13, 12],
	[2, 2.5, 4, 4.5, 7, 8],
	[9, 8, 13, 12, 18, 17],
	[4, 3.5, 6, 5.5, 9, 8]
]
const HP := [
	[70, 65, 90, 85, 130, 120],
	[118, 108, 150, 141, 205, 192],
	[34, 31, 49, 46, 80, 74],
	[15, 13, 23, 21, 40, 36],
	[19, 17, 30, 28, 44, 41],
	[9, 8, 14, 13, 23, 21]
]
const CLOCK := [116, 144, B.CPU_CLOCK_MHZ, 128, 88, 116]
const RATE := [1.12, 1.18, 1.0, 1.06, 0.87, 0.92]
const BOOT := [0.90, 0.87, 1.0, 0.98, 1.17, 1.13]
var models: Array
var title := ""


func _init(top_heavy := false) -> void:
	models = [2, 2, 4, 4, 4, 4, 0, 0, 0, 0] if top_heavy else [2, 2, 2, 2, 2, 2, 2, 2, 2, 2]


func copy() -> RobotKit:
	var result := new()
	result.models = models.duplicate()
	result.title = title
	return result


static func decode(data: Variant) -> RobotKit:
	if not data is Dictionary or not data.get("title") is String:
		return null
	var parts: Variant = data.get("models")
	if not parts is Array or parts.size() != LABELS.size():
		return null
	var kit := new()
	kit.title = data.title.strip_edges().left(16)
	for i in parts.size():
		var id: Variant = parts[i]
		if (
			not (id is int or id is float)
			or id != floor(id)
			or id < 0
			or id >= MODELS[TYPE[i]].size()
		):
			return null
		kit.models[i] = int(id)
	return kit


func data() -> Dictionary:
	return {"title": title, "models": models.duplicate()}


func kg(slot: int) -> float:
	return KG[TYPE[slot]][models[slot]]


func hp(slot: int) -> int:
	return HP[TYPE[slot]][models[slot]]


func label(slot: int) -> String:
	return MODELS[TYPE[slot]][models[slot]]


func clock() -> int:
	return CLOCK[models[HEAD]]


func series(slot: int) -> int:
	return models[slot] % 2


func weight_class(slot: int) -> int:
	return int(models[slot]) / 2


static func drive_slot(zone: StringName) -> int:
	match zone:
		&"ArmL":
			return ARM_L
		&"ArmR":
			return ARM_R
		&"LegL":
			return LEG_L
		&"LegR":
			return LEG_R
	return -1


static func zone_for(slot: int) -> StringName:
	if slot < ARM_L:
		return &"Head" if slot == HEAD else &"Torso"
	return DRIVES[(2 if slot >= LEG_L else 0) + slot % 2]


func heat_gain(worn: float, eco := false) -> float:
	var percent: int = B.HEAT_PERCENT[2 * series(HEAD) + series(CORE)]
	return (B.CPU_PER_DOWN + B.CPU_HEAD_WEAR * worn) * percent * .01 * (.75 if eco else 1.)


func failure_risk(zone: StringName, worn: float, fuse := false) -> float:
	var drive := drive_slot(zone)
	if drive < 0:
		return 0.
	var percent: int = B.FAILURE_PERCENT[2 * series(drive) + series(drive + 2)]
	var risk := (
		B.ARM_FAILURE + B.ARM_WEAR_RISK * worn * worn
		if drive < LEG_L
		else B.LEG_FAILURE + B.LEG_WEAR_RISK * worn * worn
	)
	return risk * percent * .01 * (.5 if fuse else 1.)


func total(health := false) -> float:
	var amount := 0.0
	for slot in models.size():
		amount += hp(slot) if health else kg(slot)
	return amount


func capacity() -> Dictionary:
	return {
		&"Head": hp(HEAD),
		&"Torso": hp(CORE),
		&"ArmL": hp(ARM_L) + hp(FIST_L),
		&"ArmR": hp(ARM_R) + hp(FIST_R),
		&"LegL": hp(LEG_L) + hp(FOOT_L),
		&"LegR": hp(LEG_R) + hp(FOOT_R)
	}


func speed(slot: int) -> float:
	return RATE[models[slot]]


func boot(right: int) -> float:
	return BOOT[models[FOOT_L + right]]


func fist_width(right: int) -> float:
	return 0.131 + 0.009 * kg(FIST_L + right)


func shoulder_span() -> float:
	return 0.295 + (kg(CORE) - 32.0) * 0.002


func arm_width(right: int) -> float:
	return 0.098 + 0.0045 * kg(ARM_L + right)


func chest() -> Vector3:
	return Vector3(0.302 + kg(CORE) * 0.0016, 0.54, 2.0 * shoulder_span() - 0.133)


func strike_cost(right: int) -> float:
	return 15.0 + kg(ARM_L + right) * 0.45 + kg(FIST_L + right) * 0.95


func duration(right: int) -> float:
	var extension: float = (0.157 + kg(FIST_L + right) * 0.009) / speed(ARM_L + right)
	return extension * (0.84 if right == 1 else 1.03)


func pace() -> float:
	return clampf(0.5 * (speed(LEG_L) + speed(LEG_R)) * sqrt(114.0 / total()), 0.76, 1.18)
