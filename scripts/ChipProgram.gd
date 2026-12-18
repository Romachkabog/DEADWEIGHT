class_name ChipProgram
extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
const Rig = preload("res://scripts/ActiveRig.gd")

# IDs already in garage saves stay in their original order.
enum Sensor {
	ALWAYS,
	NEAR,
	FAR,
	ATTACK,
	GUARD,
	RETURNING,
	TIRED,
	HEAD,
	TORSO,
	FOE_TIRED,
	ARM,
	HIGH,
	LOW,
	HIGH_GUARD,
	LOW_GUARD,
	ROPES,
	CORNERED,
	LANDED,
	BLOCKED,
	MISSED,
	MY_HEAD,
	MY_TORSO,
	INSIDE,
	CHARGING
}
enum Action {
	ADAPT,
	HEAD,
	BODY,
	LEGS,
	BLOCK,
	BACK,
	CLOSE,
	REST,
	HOOK,
	UPPERCUT,
	OVERHAND,
	JAB,
	CROSS,
	RIBS,
	COVER_HIGH,
	COVER_LOW,
	LEFT,
	RIGHT,
	SLIP,
	RUSH,
	RETREAT,
	HEADBUTT,
	RAM,
	COUNTER,
	KICK,
	DASH,
	BOUNCE,
	CUT,
	LARIAT,
	SUPERMAN,
	KNEE,
	LOW_KICK,
	FLYING_KICK,
	CHECK_HOOK
}
enum Link { SINGLE, ALL, ANY, UNLESS }
const ATTACKS := [
	Action.ADAPT,
	Action.HEAD,
	Action.BODY,
	Action.LEGS,
	Action.HOOK,
	Action.UPPERCUT,
	Action.OVERHAND,
	Action.JAB,
	Action.CROSS,
	Action.RIBS,
	Action.RUSH,
	Action.RETREAT,
	Action.HEADBUTT,
	Action.RAM,
	Action.COUNTER,
	Action.KICK,
	Action.LARIAT,
	Action.SUPERMAN,
	Action.KNEE,
	Action.LOW_KICK,
	Action.FLYING_KICK,
	Action.CHECK_HOOK
]
const JUMPS := [Action.SUPERMAN, Action.KNEE, Action.FLYING_KICK]
const LEGS := [Action.KICK, Action.LOW_KICK, Action.KNEE, Action.FLYING_KICK]
const BURSTS := [Action.DASH, Action.BOUNCE, Action.CUT]
const REACH := {
	Action.CHECK_HOOK: Vector2(.80, 1.02),
	Action.LARIAT: Vector2(.82, 1.09),
	Action.SUPERMAN: Vector2(1.24, 1.61),
	Action.KNEE: Vector2(1.04, 1.25),
	Action.LOW_KICK: Vector2(.95, 1.22),
	Action.FLYING_KICK: Vector2(1.35, 1.72)
}
const DEFENSE := [
	Action.BLOCK,
	Action.COVER_HIGH,
	Action.COVER_LOW,
	Action.BACK,
	Action.SLIP,
	Action.BOUNCE,
	Action.CUT
]
const RUNS := [Action.RUSH, Action.RAM]
const PERCENT := [
	Sensor.TIRED, Sensor.HEAD, Sensor.TORSO, Sensor.FOE_TIRED, Sensor.MY_HEAD, Sensor.MY_TORSO
]
const LINKS := ["Одно условие", "И", "ИЛИ", "И НЕ"]
const SENSORS := [
	"Всегда",
	"В зоне удара",
	"Враг далеко",
	"Враг атакует",
	"Враг в блоке",
	"Враг убирает руку",
	"Моя стамина",
	"Голова врага",
	"Корпус врага",
	"Стамина врага",
	"Рука ниже 50%",
	"Атака в голову",
	"Атака ниже головы",
	"Блок сверху",
	"Блок снизу",
	"Я у канатов",
	"Враг у канатов",
	"Я попал",
	"Я попал в блок",
	"Я промахнулся",
	"Моя голова",
	"Мой корпус",
	"Вплотную",
	"Враг разгоняется"
]
const ACTIONS := [
	"Выбрать цель",
	"В голову",
	"В корпус",
	"По ногам",
	"Блок",
	"Шаг назад",
	"Сблизиться",
	"Восстановиться",
	"Хук в голову",
	"Апперкот в голову",
	"Оверхенд",
	"Джеб правой",
	"Кросс левой",
	"Апперкот в корпус",
	"Высокий блок",
	"Низкий блок",
	"Обход слева",
	"Обход справа",
	"Уклон",
	"Удар с разбега",
	"Прямой на отходе",
	"Удар головой",
	"Таран плечом",
	"Ответный удар",
	"Ногой в корпус",
	"Рывок вперёд",
	"Отскок назад",
	"Уход вбок",
	"Лариат",
	"Супермен",
	"Колено в прыжке",
	"Лоу-кик",
	"Ногой в прыжке",
	"Чек-хук с уходом"
]
const SENSOR_MHZ := [2, 4, 4, 12, 10, 11, 5, 8, 8, 9, 7, 14, 14, 11, 11, 4, 6, 4, 5, 4, 5, 5, 6, 8]
const ACTION_MHZ := [
	18,
	10,
	8,
	14,
	9,
	7,
	6,
	5,
	14,
	15,
	13,
	8,
	11,
	14,
	7,
	7,
	8,
	8,
	13,
	16,
	11,
	13,
	18,
	14,
	17,
	10,
	11,
	13,
	14,
	18,
	19,
	14,
	21,
	16
]
const PRESETS := ["Баланс", "Натиск", "Контратака", "Тяжёлый пресс", "На дистанции", "По опорам"]
const DESCRIPTIONS := [
	"Ставит блок, бережёт энергию и бьёт по ногам под защитой.",
	"С разбега давит на корпус. На средней дистанции бьёт кулаком в прыжке.",
	"Уходит вбок от разбега и бьёт в ответ. Может встретить коленом в прыжке.",
	"Таран плечом, лариат предплечьем и удар головой вблизи.",
	"Отскакивает от атак, меняет угол у канатов и врывается с прямым.",
	"Удар ногой в прыжке, лоу-кик и прямой удар ногой в корпус."
]
const PAGE_SIZE := 6
const SIZE := 18
const MIN_ACTIVE := 4
const FILE := "user://deadweight_chips_v1.json"

var slots: Array = []


static func rule(
	sensor: Sensor,
	action: Action,
	priority: int,
	enabled := true,
	link := Link.SINGLE,
	secondary := Sensor.ALWAYS,
	threshold := 40,
	cooldown := 0
) -> Dictionary:
	return {
		"sensor": sensor,
		"action": action,
		"priority": priority,
		"enabled": enabled,
		"link": link,
		"secondary": secondary,
		"threshold": threshold,
		"cooldown": cooldown
	}


static func condition_name(sensor: int, threshold: int) -> String:
	return SENSORS[sensor] + (" < %d%%" % threshold if sensor in PERCENT else "")


static func describe(slot: Dictionary) -> String:
	var title := condition_name(slot.sensor, slot.threshold)
	if slot.link == Link.UNLESS and slot.secondary in PERCENT:
		title += " И %s ≥ %d%%" % [SENSORS[slot.secondary].to_lower(), slot.threshold]
	elif slot.link != Link.SINGLE:
		title += (
			" %s %s" % [LINKS[slot.link], condition_name(slot.secondary, slot.threshold).to_lower()]
		)
	return title + " → " + ACTIONS[slot.action]


func _init(preset := 0) -> void:
	match preset:
		1:
			slots = [
				rule(Sensor.RETURNING, Action.HEAD, 95),
				rule(Sensor.FAR, Action.SUPERMAN, 68, true, Link.SINGLE, Sensor.ALWAYS, 40, 47),
				rule(Sensor.ATTACK, Action.BLOCK, 72, true, Link.SINGLE, Sensor.ALWAYS, 40, 22),
				rule(Sensor.NEAR, Action.BODY, 55),
				rule(Sensor.FAR, Action.RUSH, 65, true, Link.SINGLE, Sensor.ALWAYS, 40, 42),
				rule(Sensor.ALWAYS, Action.KICK, 87, true, Link.SINGLE, Sensor.ALWAYS, 40, 40)
			]
		2:
			slots = [
				rule(Sensor.ATTACK, Action.BLOCK, 98),
				rule(Sensor.ALWAYS, Action.COUNTER, 96, true, Link.SINGLE, Sensor.ALWAYS, 40, 25),
				rule(Sensor.CHARGING, Action.KNEE, 100, true, Link.SINGLE, Sensor.ALWAYS, 40, 43),
				rule(Sensor.CHARGING, Action.CUT, 99, true, Link.SINGLE, Sensor.ALWAYS, 40, 32),
				rule(Sensor.NEAR, Action.JAB, 25, true, Link.SINGLE, Sensor.ALWAYS, 40, 10),
				rule(Sensor.LOW, Action.COVER_LOW, 100, true, Link.SINGLE, Sensor.ALWAYS, 40, 31)
			]
		3:
			slots = [
				rule(Sensor.INSIDE, Action.HEADBUTT, 86, true, Link.SINGLE, Sensor.ALWAYS, 40, 42),
				rule(Sensor.NEAR, Action.LARIAT, 78, true, Link.SINGLE, Sensor.ALWAYS, 40, 36),
				rule(Sensor.HIGH, Action.COVER_HIGH, 89),
				rule(Sensor.NEAR, Action.BODY, 70),
				rule(Sensor.FAR, Action.RAM, 60, true, Link.SINGLE, Sensor.ALWAYS, 40, 50),
				rule(Sensor.LOW, Action.COVER_LOW, 89, true, Link.SINGLE, Sensor.ALWAYS, 40, 18)
			]
		4:
			slots = [
				rule(Sensor.INSIDE, Action.RETREAT, 68, true, Link.SINGLE, Sensor.ALWAYS, 40, 23),
				rule(Sensor.ALWAYS, Action.COUNTER, 90, true, Link.SINGLE, Sensor.ALWAYS, 40, 22),
				rule(Sensor.FAR, Action.DASH, 54, true, Link.SINGLE, Sensor.ALWAYS, 40, 44),
				rule(Sensor.ATTACK, Action.BOUNCE, 95, true, Link.SINGLE, Sensor.ALWAYS, 40, 30),
				rule(Sensor.NEAR, Action.ADAPT, 40),
				rule(Sensor.CHARGING, Action.CUT, 96, true, Link.ANY, Sensor.ROPES, 40, 26)
			]
		5:
			slots = [
				rule(Sensor.ATTACK, Action.BLOCK, 90),
				rule(Sensor.FAR, Action.FLYING_KICK, 78, true, Link.SINGLE, Sensor.ALWAYS, 40, 49),
				rule(Sensor.ALWAYS, Action.LOW_KICK, 72, true, Link.SINGLE, Sensor.ALWAYS, 40, 31),
				rule(Sensor.NEAR, Action.LEGS, 70, true, Link.SINGLE, Sensor.ALWAYS, 40, 24),
				rule(Sensor.ALWAYS, Action.KICK, 74, true, Link.SINGLE, Sensor.ALWAYS, 40, 45),
				rule(Sensor.LOW, Action.COVER_LOW, 95, true, Link.SINGLE, Sensor.ALWAYS, 40, 18)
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
	# Optional examples for reactions and chains. They have no effect until enabled.
	slots.append_array(
		[
			rule(Sensor.HIGH, Action.SLIP, 98, false, Link.UNLESS, Sensor.TIRED, 30, 16),
			rule(Sensor.LOW, Action.COVER_LOW, 92, false),
			rule(Sensor.ROPES, Action.LEFT, 85, false, Link.UNLESS, Sensor.ATTACK, 40, 20),
			rule(Sensor.HIGH_GUARD, Action.RIBS, 81, false),
			rule(Sensor.LOW_GUARD, Action.OVERHAND, 82, false),
			rule(Sensor.MY_HEAD, Action.COVER_HIGH, 88, false, Link.ALL, Sensor.ATTACK, 30),
			rule(Sensor.LANDED, Action.CROSS, 73, false, Link.UNLESS, Sensor.TIRED, 35, 18),
			rule(Sensor.BLOCKED, Action.CHECK_HOOK, 81, false, Link.ALL, Sensor.NEAR, 40, 23),
			rule(Sensor.MISSED, Action.RIGHT, 72, false, Link.SINGLE, Sensor.ALWAYS, 40, 25),
			rule(Sensor.INSIDE, Action.HOOK, 62, false, Link.UNLESS, Sensor.GUARD),
			rule(Sensor.RETURNING, Action.UPPERCUT, 79, false, Link.ALL, Sensor.NEAR),
			rule(Sensor.FOE_TIRED, Action.JAB, 52, false, Link.ANY, Sensor.CORNERED, 25)
		]
	)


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
	var sensors: int = SENSOR_MHZ[slot.sensor]
	if slot.link != Link.SINGLE:
		sensors += SENSOR_MHZ[slot.secondary] + 1
	# A deliberately rate-limited output needs fewer CPU cycles. Always pay for sensors.
	var duty := 1. - .4 * minf(slot.cooldown / 30., 1.)
	return sensors + ceili(ACTION_MHZ[slot.action] * duty)


func load_mhz() -> int:
	var total := 0
	for i in slots.size():
		if slots[i].enabled:
			total += cost(i)
	return total


func delay(clock := B.CPU_CLOCK_MHZ) -> float:
	return maxi(0, load_mhz() - clock) * B.THROTTLE_PER_MHZ


static func at_ropes(bot: Rig) -> bool:
	var pos := bot.pelvis.global_position
	return absf(pos.x) > B.RING_HALF_SIZE.x - .38 or absf(pos.z) > B.RING_HALF_SIZE.y - .38


func matches(sensor: Sensor, bot: Rig, foe: Rig, distance: float, threshold := 40) -> bool:
	match sensor:
		Sensor.ALWAYS:
			return true
		Sensor.NEAR:
			return distance <= B.ATTACK_DISTANCE
		Sensor.CHARGING:
			return foe.running
		Sensor.INSIDE:
			return distance < .99
		Sensor.FAR:
			return distance > B.ATTACK_DISTANCE
		Sensor.ATTACK, Sensor.HIGH, Sensor.LOW:
			if not foe.attacking or foe.release_time >= 0 or distance >= B.CHIP_THREAT_RANGE:
				return false
			return sensor == Sensor.ATTACK or foe.high_target == (sensor == Sensor.HIGH)
		Sensor.GUARD, Sensor.HIGH_GUARD, Sensor.LOW_GUARD:
			return (
				foe.guarding
				and (sensor == Sensor.GUARD or foe.high_guard == (sensor == Sensor.HIGH_GUARD))
			)
		Sensor.RETURNING:
			return foe.counter_window > 0. or (foe.attacking and foe.release_time >= 0)
		Sensor.TIRED:
			return bot.stamina < threshold
		Sensor.FOE_TIRED:
			return foe.stamina < threshold
		Sensor.HEAD, Sensor.TORSO, Sensor.MY_HEAD, Sensor.MY_TORSO:
			var robot := bot if sensor in [Sensor.MY_HEAD, Sensor.MY_TORSO] else foe
			var zone := &"Head" if sensor in [Sensor.HEAD, Sensor.MY_HEAD] else &"Torso"
			return robot.hp[zone] * 100 < robot.capacity[zone] * threshold
		Sensor.ARM:
			return bot.hp.ArmL * 2 < bot.capacity.ArmL or bot.hp.ArmR * 2 < bot.capacity.ArmR
		Sensor.ROPES:
			return at_ropes(bot)
		Sensor.CORNERED:
			return at_ropes(foe)
		Sensor.LANDED:
			return bot.outcome == Rig.Outcome.LANDED
		Sensor.BLOCKED:
			return bot.outcome == Rig.Outcome.BLOCKED
		Sensor.MISSED:
			return bot.outcome == Rig.Outcome.MISSED
	return false


func triggered(slot: Dictionary, bot: Rig, foe: Rig, distance: float) -> bool:
	var first := matches(slot.sensor, bot, foe, distance, slot.threshold)
	if slot.link == Link.SINGLE:
		return first
	if slot.link == Link.ANY:
		return first or matches(slot.secondary, bot, foe, distance, slot.threshold)
	return (
		first
		and matches(slot.secondary, bot, foe, distance, slot.threshold) == (slot.link == Link.ALL)
	)


func choose(bot: Rig, foe: Rig, distance: float, can_strike: bool, timers: Array = []) -> int:
	var picked := -1
	var best := -1
	for i in slots.size():
		var slot: Dictionary = slots[i]
		if not slot.enabled or slot.priority <= best or (not timers.is_empty() and timers[i] > 0.):
			continue
		if not triggered(slot, bot, foe, distance):
			continue
		if slot.action in BURSTS:
			if not bot.motion.available(bot):
				continue
			match slot.action:
				Action.DASH:
					if (
						not can_strike
						or distance < 1.38
						or distance > 2.08
						or not Rig.Motion.space(bot, Vector2.RIGHT)
					):
						continue
				Action.BOUNCE:
					if distance > 1.32 or not Rig.Motion.space(bot, Vector2.LEFT):
						continue
				Action.CUT:
					if (
						distance > 1.66
						or not (
							Rig.Motion.space(bot, Vector2(-.2, 1.).normalized())
							or Rig.Motion.space(bot, Vector2(-.2, -1.).normalized())
						)
					):
						continue
		if slot.action in ATTACKS:
			if not can_strike:
				continue
			if (
				slot.action not in LEGS
				and slot.action != Action.HEADBUTT
				and not (bot.working(&"ArmL") or bot.working(&"ArmR"))
			):
				continue
			if REACH.has(slot.action):
				var gap: Vector2 = REACH[slot.action]
				if distance < gap.x or distance > gap.y:
					continue
				if slot.action == Action.CHECK_HOOK and not bot.mobile():
					continue
				if slot.action in LEGS and not bot.can_kick():
					continue
				if (
					slot.action in JUMPS
					and (
						not bot.motion.available(bot, true)
						or not Rig.Motion.space(bot, Vector2.RIGHT)
					)
				):
					continue
				if slot.action == Action.LOW_KICK and bot.stamina < B.KICK_COST + B.OVERHEAT:
					continue
			elif slot.action == Action.KICK:
				if (
					distance < B.KICK_MIN
					or distance > B.KICK_RANGE
					or bot.stamina < B.KICK_COST + B.OVERHEAT
					or not bot.can_kick()
				):
					continue
			elif slot.action in RUNS:
				if not bot.mobile() or distance < B.RUN_START or distance > B.RUN_RANGE:
					continue
				if slot.action == Action.RAM and not bot.working(&"ArmR"):
					continue
				var cost := B.HEAD_COST
				if slot.action == Action.RUSH:
					cost = minf(
						bot.attack_cost("R") if bot.working(&"ArmR") else INF,
						bot.attack_cost("L") if bot.working(&"ArmL") else INF
					)
				if bot.stamina < cost + B.RUN_COST + B.OVERHEAT:
					continue
			elif slot.action == Action.HEADBUTT:
				if (
					not bot.mobile()
					or distance > B.HEAD_RANGE
					or distance < .55
					or bot.stamina < B.HEAD_COST + B.OVERHEAT
				):
					continue
			elif distance > B.ATTACK_DISTANCE or distance < B.RETREAT_DISTANCE:
				continue
			if (
				slot.action == Action.HEADBUTT
				and bot.hp.Head < bot.capacity.Head * B.MIN_HEAD_RATIO
			):
				continue
			if slot.action == Action.RETREAT and (distance > B.WITHDRAW_RANGE or at_ropes(bot)):
				continue
			if slot.action == Action.COUNTER and not matches(Sensor.RETURNING, bot, foe, distance):
				continue
			if slot.action in [Action.JAB, Action.CROSS]:
				var side := "R" if slot.action == Action.JAB else "L"
				if not bot.working("Arm" + side) or bot.stamina < bot.attack_cost(side):
					continue
		match slot.action:
			Action.BLOCK, Action.COVER_HIGH, Action.COVER_LOW:
				if not bot.can_guard() or distance > B.CHIP_THREAT_RANGE:
					continue
			Action.SLIP:
				if (
					not bot.can_evade()
					or not matches(Sensor.HIGH, bot, foe, distance)
					or foe.extension > .64
				):
					continue
			Action.LEFT, Action.RIGHT:
				if distance > B.CHIP_BACKSTEP_RANGE:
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
	if not rows is Array or rows.size() not in [PAGE_SIZE, SIZE]:
		return null
	var program := new()
	for i in rows.size():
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
		if (
			not valid_index(row.get("link", 0), LINKS.size())
			or not valid_index(row.get("secondary", 0), SENSORS.size())
			or not valid_index(row.get("threshold", 40), 96)
			or row.get("threshold", 40) < 5
			or not valid_index(row.get("cooldown", 0), 51)
		):
			return null
		program.slots[i] = rule(
			int(row.sensor),
			int(row.action),
			int(row.priority),
			row.enabled,
			int(row.get("link", 0)),
			int(row.get("secondary", 0)),
			int(row.get("threshold", 40)),
			int(row.get("cooldown", 0))
		)
	return program if program.active_count() >= MIN_ACTIVE else null
