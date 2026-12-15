extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
enum Phase { READY, INTRO, FIGHT, COUNT, RETURNING, CORNER, FINISHED }

var phase := Phase.READY
var round_number := 1
var round_seconds := B.ROUND_SECONDS
var remaining := B.ROUND_SECONDS
var corner_left := 0.0
var records: Array[Dictionary] = []
var prior_score := [0, 0]
var hits := [0, 0]
var damage := [0, 0]
var intro := 0.0
var clocks := [0.0, 0.0]
var double_down := false
var elapsed: float:
	get:
		return maxf(clocks[0], clocks[1])
var counted := [false, false]
var knockdowns := [0, 0]
var score := [0, 0]
var winner := -1
var verdict := ""


func start() -> void:
	remaining = round_seconds
	phase = Phase.INTRO
	intro = 2.0


func record_hit(index: int, amount: int) -> void:
	if phase != Phase.FIGHT:
		return
	score[index] += amount
	damage[index] += amount
	hits[index] += 1


func record_round() -> void:
	records.append(
		{
			"points": [score[0] - prior_score[0], score[1] - prior_score[1]],
			"hits": hits.duplicate(),
			"damage": damage.duplicate(),
			"downs": knockdowns.duplicate()
		}
	)


func next_round() -> void:
	if phase != Phase.CORNER:
		return
	round_number += 1
	prior_score = score.duplicate()
	knockdowns = [0, 0]
	hits = [0, 0]
	damage = [0, 0]
	clocks = [0.0, 0.0]
	counted = [false, false]
	double_down = false
	corner_left = 0.0
	start()


func finish(index: int, reason: String) -> void:
	record_round()
	phase = Phase.FINISHED
	winner = index
	verdict = reason


func bell() -> void:
	record_round()
	phase = Phase.RETURNING


func after_walk() -> void:
	if phase != Phase.RETURNING:
		return
	if round_number < B.ROUNDS:
		phase = Phase.CORNER
		corner_left = B.CORNER_SECONDS
	else:
		phase = Phase.FINISHED
		winner = -1 if score[0] == score[1] else int(score[1] > score[0])
		verdict = "По очкам"


func tick(dt: float, upright: Array, armed: Array) -> void:
	if phase == Phase.CORNER:
		corner_left = maxf(0, corner_left - dt)
		return
	if phase == Phase.INTRO:
		intro -= dt
		if intro <= 0:
			phase = Phase.FIGHT
		return
	if phase == Phase.FIGHT:
		remaining = maxf(0, remaining - dt)
		if remaining < 0.000001:
			remaining = 0
		if not upright[0] or not upright[1]:
			phase = Phase.COUNT
			clocks = [0.0, 0.0]
			counted = [false, false]
			double_down = false
		elif not armed[0] or not armed[1]:
			finish(-1 if not armed[0] and not armed[1] else int(armed[1]), "ТКО · Потеря обеих рук")
		elif remaining <= 0:
			bell()
	if phase != Phase.COUNT:
		return
	# A late fall during the other boxer's recovery starts its own count.
	for i in 2:
		if not upright[i] and not counted[i]:
			counted[i] = true
			knockdowns[i] += 1
			score[1 - i] += B.KNOCKDOWN_POINTS
			if counted[1 - i] and clocks[1 - i] <= B.DOUBLE_WINDOW:
				double_down = true
	for i in 2:
		if counted[i]:
			clocks[i] += dt
	if elapsed < B.DOUBLE_WINDOW:
		return
	var tko_a: bool = knockdowns[0] >= B.TKO_LIMIT
	var tko_b: bool = knockdowns[1] >= B.TKO_LIMIT
	if tko_a or tko_b:
		finish(-1 if tko_a and tko_b else int(tko_a), "ТКО · Три нокдауна")
		return
	if double_down:
		if upright[0] or upright[1]:
			finish(-1 if upright[0] and upright[1] else int(upright[1]), "Двойной нокдаун")
		elif elapsed >= B.COUNT_LIMIT:
			finish(-1, "Двойной нокаут")
		return
	for i in 2:
		if upright[i]:
			counted[i] = false
			clocks[i] = 0.0
		elif clocks[i] >= B.COUNT_LIMIT:
			finish(1 - i, "Нокаут")
			return
	if upright[0] and upright[1]:
		phase = Phase.FIGHT
		if not armed[0] or not armed[1]:
			finish(-1 if not armed[0] and not armed[1] else int(armed[1]), "ТКО · Потеря обеих рук")
		elif remaining <= 0:
			bell()
