class_name ModuleRack
extends RefCounted

# Stable save IDs. The two sockets on a limb share the same HP pool.
const Kit = preload("res://scripts/RobotKit.gd")
enum {
	EMPTY,
	PATCH,
	PLATE,
	MEMORY,
	ECO,
	PUSH,
	DAMPER,
	STANCE,
	SPRING,
	FUSE,
	COOLER,
	READ,
	LINER,
	CABLE,
	PARRY,
	BREAKER,
	FLOW,
	PULSE,
	DRILL,
	QUICK,
	COIL,
	PISTON,
	GLIDE,
	PIVOT,
	ANCHOR,
	RESERVE,
	TURBO
}
# The four limb pairs still share legacy modules and HP. Only the new
# specialists bind to an exact model, including the fist or sole.
const PARTS := [
	Kit.HEAD,
	Kit.ARM_L,
	Kit.FIST_L,
	Kit.ARM_R,
	Kit.FIST_R,
	Kit.LEG_L,
	Kit.FOOT_L,
	Kit.LEG_R,
	Kit.FOOT_R
]
const MOUNTS := ["Голова", "Рука", "Кулак", "Рука", "Кулак", "Нога", "Ступня", "Нога", "Ступня"]
const SPECIALS := [
	[COOLER, READ, LINER],
	[CABLE, PARRY, BREAKER],
	[FLOW, PULSE, DRILL],
	[QUICK, COIL, PISTON],
	[GLIDE, PIVOT, ANCHOR]
]
const BY_SOCKET := [0, 1, 2, 1, 2, 3, 4, 3, 4]
const RESERVE_HEAT := 8.
const TURBO_HEAT := 2.
const TURBO_LIMIT := 60.
const TURBO_ADVANCE := .030
const ZONES := [&"Head", &"ArmL", &"ArmR", &"LegL", &"LegR"]
const LABELS := ["Голова", "Левая рука", "Правая рука", "Левая нога", "Правая нога"]
const START := [0, 1, 3, 5, 7]
const NAMES := [
	"Пусто",
	"Ремонтник",
	"Броня",
	"Память",
	"Экорежим",
	"Толкатель",
	"Демпфер",
	"Стабилизатор",
	"Рекуператор",
	"Предохранитель",
	"Радиатор",
	"Анализ блока",
	"Амортизатор",
	"Лёгкий ход",
	"Щиток",
	"Взломщик",
	"Серия",
	"Импульс",
	"Бур",
	"Разворот",
	"Катапульта",
	"Тяжёлый удар",
	"Скольжение",
	"Поворотная опора",
	"Якорь",
	"Дублёр",
	"Разгон"
]
const MHZ := [
	0, 8, 7, 12, 0, 11, 6, 9, 6, 5, 6, 8, 10, 9, 7, 11, 8, 9, 12, 9, 7, 10, 6, 7, 9, 8, 12
]
const INFO := [
	"Снять модуль и освободить частоту.",
	"+1 HP узлу каждые 5 с боя. Отказ требует перезапуска.",
	"На 15% меньше урона по этому узлу.",
	"Третий чип в комплекте. Нужно установить до боя.",
	"−20% нагрузки чипа и −25% нагрева при нокдауне.",
	"+25% к толчку привода кулака при чистом попадании.",
	"−40% обратного урона при ударе этой рукой.",
	"+8% к порогу нокдауна, пока нога исправна.",
	"−15% расхода на рывки и отскоки за каждую ногу.",
	"Вдвое меньше риск отказа этого привода.",
	"При стамине от 70% ЦПУ остывает ещё на 0,3 п. п. в секунду.",
	"Каждый принятый в блок удар экономит 4 стамины.",
	"+18% к порогу нокдауна от удара в голову.",
	"−18% расхода стамины на обычные удары этой рукой.",
	"Вдвое меньше урона этой руке при успешном блоке.",
	"Удар этой рукой в блок отнимает у врага ещё 7 стамины.",
	"Чистое попадание этой рукой возвращает 5 стамины.",
	"Чистое попадание этой рукой отнимает у врага 5 стамины.",
	"+15% урона при чистом попадании этой рукой в корпус.",
	"−15% общей паузы после рывков и прыжков, включая уход вбок.",
	"−12% расхода стамины на атаки в прыжке.",
	"+10% урона при чистом ударе ногой за каждую такую опору.",
	"−20% расхода стамины на уклон корпусом.",
	"−12% расхода на удары ногой с земли.",
	"+10% к порогу нокдауна от удара в корпус.",
	"Раз за раунд отменяет первый отказ привода при нагреве ниже 90%. ЦПУ получает +8 п. п.",
	"При нагреве ниже 60% решения на 30 мс быстрее. Начало атаки добавляет 2 п. п. нагрева."
]
const REPAIR_SECONDS := 5.
var slots := [0, 0, 0, 0, 0, 0, 0, 0, 0]

var parts: Kit


static func zone_at(socket: int) -> StringName:
	return ZONES[(socket + 1) / 2]


func _init(build: Kit = null) -> void:
	parts = build.copy() if build else Kit.new()


func special(socket: int) -> int:
	return SPECIALS[BY_SOCKET[socket]][parts.weight_class(PARTS[socket])]


func signature() -> int:
	return TURBO if parts.series(Kit.HEAD) else RESERVE


func options(socket: int) -> Array:
	var unique := special(socket)
	if socket == 0:
		return [unique, signature(), MEMORY, ECO, PATCH, PLATE]
	if socket <= 4:
		return [unique, PUSH, DAMPER, PATCH, PLATE, FUSE]
	return [unique, STANCE, SPRING, PATCH, PLATE, FUSE]


func fit(build: Kit) -> Array:
	parts = build.copy() if build else Kit.new()
	var removed := []
	for socket in slots.size():
		if not allows(socket, slots[socket]):
			removed.append(slots[socket])
			slots[socket] = EMPTY
	return removed


func heat_gain(worn: float) -> float:
	return parts.heat_gain(worn, slots[0] == ECO)


func failure_risk(zone: StringName, worn: float) -> float:
	return parts.failure_risk(zone, worn, has(zone, FUSE))


func hand_cost(right: int) -> float:
	var discount := has(&"ArmR" if right else &"ArmL", CABLE)
	return parts.strike_cost(right) * (.82 if discount else 1.)


func allows(socket: int, id: int) -> bool:
	if socket < 0 or socket >= slots.size():
		return false
	if id == EMPTY:
		return true
	if id not in options(socket):
		return false
	return socket == 0 or slots[socket + 1 if socket % 2 else socket - 1] != id


func put(socket: int, id: int) -> bool:
	if not allows(socket, id):
		return false
	slots[socket] = id
	return true


func has(zone: StringName, id: int) -> bool:
	var i := ZONES.find(zone)
	if i < 0:
		return false
	return slots[START[i]] == id or (i > 0 and slots[START[i] + 1] == id)


func copy() -> ModuleRack:
	var result := new(parts)
	result.slots = slots.duplicate()
	return result


static func decode(raw: Variant, build: Kit = null) -> ModuleRack:
	var rack := new(build)
	if not raw is Array or raw.size() != rack.slots.size():
		return rack
	for i in raw.size():
		var id: Variant = raw[i]
		if (id is int or id is float) and id >= 0 and id < NAMES.size() and id == floor(id):
			rack.put(i, int(id))
	return rack


func cost() -> int:
	var total := 0
	for id in slots:
		total += MHZ[id]
	return total


func chip_cost(base: int) -> int:
	return ceili(base * .8) if slots[0] == ECO else base


func capacity() -> int:
	return 3 if slots[0] == MEMORY else 2


func changes(initial: ModuleRack) -> int:
	var count := 0
	for i in slots.size():
		count += int(initial.slots[i] != slots[i])
	return count
