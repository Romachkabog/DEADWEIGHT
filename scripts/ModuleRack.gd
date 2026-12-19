class_name ModuleRack
extends RefCounted

# Stable save IDs. The two sockets on a limb share the same HP pool.
enum { EMPTY, PATCH, PLATE, MEMORY, ECO, PUSH, DAMPER, STANCE, SPRING, FUSE }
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
	"Предохранитель"
]
const MHZ := [0, 8, 7, 12, 0, 11, 6, 9, 6, 5]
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
	"Вдвое меньше риск отказа этого привода."
]
const REPAIR_SECONDS := 5.
var slots := [0, 0, 0, 0, 0, 0, 0, 0, 0]


static func zone_at(socket: int) -> StringName:
	return ZONES[(socket + 1) / 2]


static func options(socket: int) -> Array:
	if socket == 0:
		return [MEMORY, ECO, PATCH, PLATE]
	if socket <= 4:
		return [PUSH, DAMPER, PATCH, PLATE, FUSE]
	return [STANCE, SPRING, PATCH, PLATE, FUSE]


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
	var result := new()
	result.slots = slots.duplicate()
	return result


static func decode(raw: Variant) -> ModuleRack:
	var rack := new()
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
