extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
enum Phase { READY, INTRO, FIGHT, RECOVERY, COUNT, RETURNING, CORNER, FINISHED }

var phase := Phase.READY
var round_number := 1
var round_limit := B.ROUNDS
var round_seconds := B.ROUND_SECONDS
var remaining := B.ROUND_SECONDS
var corner_left := 0.0
var records: Array[Dictionary] = []
var prior_score := [0, 0]
var hits := [0, 0]
var damage := [0, 0]
var intro := 0.0
var clocks := [0.0, 0.0]
var saved_by_bell := false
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
	saved_by_bell = false
	corner_left = 0.0
	start()


func finish(index: int, reason: String) -> void:
	if phase != Phase.RETURNING:
		record_round()
	phase = Phase.FINISHED
	winner = index
	verdict = reason


func bell() -> void:
	saved_by_bell = counted[0] or counted[1]
	clocks = [0., 0.]
	counted = [false, false]
	double_down = false
	record_round()
	phase = Phase.RETURNING


func after_walk() -> void:
	if phase != Phase.RETURNING:
		return
	if round_number < round_limit:
		phase = Phase.CORNER
		corner_left = B.CORNER_SECONDS
	else:
		phase = Phase.FINISHED
		winner = -1 if score[0] == score[1] else int(score[1] > score[0])
		verdict = "По очкам"


func tick(dt: float, upright: Array, armed: Array, shocks: Array = [false, false]) -> void:
	if phase == Phase.CORNER:
		corner_left = maxf(0, corner_left - dt)
		return
	if phase == Phase.INTRO:
		intro -= dt
		if intro <= 0:
			phase = Phase.FIGHT
		return
	if phase not in [Phase.FIGHT, Phase.RECOVERY, Phase.COUNT]:
		return
	remaining = maxf(0., remaining - dt)
	if remaining < .000001:
		remaining = 0.
	if not armed[0] or not armed[1]:
		finish(-1 if not armed[0] and not armed[1] else int(armed[1]), "ТКО · Потеря обеих рук")
		return

	# A fall during a count only starts another clock on a genuine head impact.
	for i in 2:
		if not upright[i] and shocks[i] and not counted[i]:
			counted[i] = true
			knockdowns[i] += 1
			score[1 - i] += B.KNOCKDOWN_POINTS
			if counted[1 - i] and clocks[1 - i] <= B.DOUBLE_WINDOW:
				double_down = true
	# A last-tick hit counts, but the bell wins a tie with the ten count.
	if remaining <= 0.:
		bell()
		return
	for i in 2:
		if counted[i]:
			clocks[i] += dt
	if double_down:
		phase = Phase.COUNT
		if upright[0] or upright[1]:
			finish(-1 if upright[0] and upright[1] else int(upright[1]), "Двойной нокдаун")
		elif elapsed + .000001 >= B.COUNT_LIMIT:
			finish(-1, "Двойной нокаут")
		return
	for i in 2:
		if upright[i]:
			counted[i] = false
			clocks[i] = 0.
		elif clocks[i] + .000001 >= B.COUNT_LIMIT:
			finish(1 - i, "Нокаут")
			return
	if counted[0] or counted[1]:
		phase = Phase.COUNT
	elif upright[0] and upright[1]:
		phase = Phase.FIGHT
	else:
		phase = Phase.RECOVERY
