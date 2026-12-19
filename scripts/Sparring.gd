extends "res://scripts/ContactStand.gd"

const Program = preload("res://scripts/ChipProgram.gd")
const Editor = preload("res://scripts/ChipEditor.gd")
const Brain = preload("res://scripts/BoxerAI.gd")
const Referee = preload("res://scripts/Referee.gd")
const Phase = Referee.Phase
const Walk = preload("res://scripts/CornerWalk.gd")
const Tape = preload("res://scripts/MatchTape.gd")
const Replay = preload("res://scripts/ReplayPanel.gd")
var tape := Tape.new()
const Collision = preload("res://scripts/CollisionDamage.gd")
var collisions := Collision.new()
var replay := Replay.new()
var walk: Walk
var gong: AudioStreamPlayer
const DEFAULT_NAMES := ["Янтарь", "Рубин"]
const Garage = preload("res://scripts/Garage.gd")
var names := DEFAULT_NAMES.duplicate()
var garage: Garage
var garage_button: Button
const Loadout = preload("res://scripts/ChipLoadout.gd")
const CornerUI = preload("res://scripts/CornerPanel.gd")
const Card = preload("res://scripts/ScoreCard.gd")
var save_path := Loadout.FILE
var loadouts: Array
# Snapshot the programs and the starting pack. Round edits affect only
# the live robots and cannot mutate the garage or add a fourth chip.
var profiles: Array
var installed := [0, 2]
var history: Array = []
var corner: CornerUI
var scorecard: Card
var keys: HBoxContainer
var length_button: Button
var stats_button: Button
var round_label: Label
var length_index := 0
var rounds := B.ROUNDS
var settings: HBoxContainer
var rounds_label: Label
var match_seed := 0
var editor: Editor
var editor_button: Button
var judge := Referee.new()
var bots: Array[Rig] = []
var brains: Array[Brain] = []
var builds := [false, false]
var last_hit := ""
var last_time := 0.0
var landed := [0, 0]
var panels: Array[Dictionary] = []
var scores: Array[Label] = []
var time_label: Label
var start_button: Button
var leave_button: Button
const Broadcast = preload("res://scripts/FightCamera.gd")
var broadcast := Broadcast.new()
var match_paused := false
var hud: CanvasLayer
var pause_button: Button
var camera_button: Button
var ring_physics := preload("res://scripts/RingPhysics.gd").new()
var ring_view := preload("res://scripts/RingView.gd").new()
var dock := preload("res://scripts/DockArena.gd").new()
var original: Array[MeshInstance3D] = []
var venue_button: Button
var backdrop: Array[MeshInstance3D] = []
var rear_visible := true
var kick_direction := 0.


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	loadouts = Loadout.load_pair(save_path)
	if DisplayServer.get_name() != "headless":
		gong = AudioStreamPlayer.new()
		gong.stream = bell_sound()
		gong.volume_db = -8.0
		add_child(gong)
	bots = [rig, rival]
	for bot in bots:
		bot.process_mode = Node.PROCESS_MODE_PAUSABLE
		bot.dueling = true
		bot.sparring = true
	super()
	if sounds:
		sounds.process_mode = Node.PROCESS_MODE_PAUSABLE
		gong.process_mode = Node.PROCESS_MODE_PAUSABLE
		sounds.played.connect(record_sound)


func record_sound(stream: AudioStreamWAV, db: float, pitch: float) -> void:
	tape.cue(stream, db, pitch)


func ring_bell() -> void:
	gong.play()
	tape.cue(gong.stream, gong.volume_db, gong.pitch_scale)


func build_ring() -> void:
	var first := get_child_count()
	build_workshop()
	for i in range(first, get_child_count()):
		var part := get_child(i)
		if part is MeshInstance3D:
			original.append(part)
			if part.position.z < -2.15:
				backdrop.append(part)
	add_child(dock)
	add_child(ring_physics)
	add_child(ring_view)
	for part in original:
		part.hide()


func change_venue() -> void:
	if not setup_allowed() or scorecard.visible:
		return
	dock.visible = not dock.visible
	for part in original:
		part.visible = not dock.visible
	rear_visible = true
	venue_button.text = "[V] Док 07" if dock.visible else "[V] Цех"
	show_background()


func show_background() -> void:
	ring_view.sightline(camera.position)
	if dock.visible:
		return
	var show_rear := camera.position.z > -2.06
	if show_rear != rear_visible:
		rear_visible = show_rear
		for part in backdrop:
			part.visible = show_rear


# A short brass bell with faster decay on the upper partials.
func bell_sound() -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = 22050
	var samples := PackedByteArray()
	samples.resize(2 * sound.mix_rate * 2)
	for i in 2 * sound.mix_rate:
		var t := float(i) / sound.mix_rate
		var wave := 0.44 * sin(TAU * 542 * t) + 0.24 * sin(TAU * 547 * t)
		wave += 0.21 * sin(TAU * 1307 * t) * exp(-3 * t) + 0.11 * sin(TAU * 2045 * t) * exp(-7 * t)
		var envelope := smoothstep(0, 0.003, t) * exp(-2.2 * t) * (1.0 - smoothstep(1.7, 2.0, t))
		samples.encode_s16(2 * i, roundi(wave * envelope * 32767))
	sound.data = samples
	return sound


func select_build(index: int) -> void:
	builds[0] = index == 1
	prepare()


func prepare() -> void:
	if replay.visible or judge.phase in [Phase.CORNER, Phase.RETURNING]:
		return
	if match_paused:
		toggle_pause()
	replay.clear()
	tape = Tape.new()
	judge = Referee.new()
	judge.round_limit = rounds
	judge.round_seconds = B.ROUND_LENGTHS[length_index]
	judge.remaining = judge.round_seconds
	brains = []
	history = []
	landed = [0, 0]
	scorecard.hide()
	stats_button.hide()
	profiles = [loadouts[0].copy(), loadouts[1].copy()]
	for i in 2:
		if not profiles[i].kit:
			profiles[i].kit = Loadout.Kit.new(builds[i])
	installed = [profiles[0].choice, profiles[1].choice]
	reset_ring()
	refresh_programs()


func reset_ring(plans: Array = []) -> void:
	walk = null
	collisions = Collision.new()
	ring_physics.reset()
	ring_view.display({})
	if sounds:
		sounds.reset()
		gong.stop()
	broadcast.reset()
	last_hit = ""
	last_time = 0.0
	flash = 0
	for i in 2:
		var robot := bots[i]
		robot.position = Vector3((i - 0.5) * B.OPENING_DISTANCE, 0, 0)
		robot.reset(builds[i], plans[i].health if not plans.is_empty() else {}, profiles[i].kit)
		robot.modules = (plans[i].modules if not plans.is_empty() else profiles[i].modules).copy()
		if not plans.is_empty():
			robot.faults = plans[i].faults.duplicate()
			robot.cpu_heat = plans[i].cpu_heat
		names[i] = robot.kit.title if not robot.kit.title.is_empty() else DEFAULT_NAMES[i]
		var label: Label = panels[i].nameplate
		label.text = names[i].to_upper()
		label.tooltip_text = names[i]


func start_bout(bout_seed: int) -> void:
	if not setup_allowed():
		return
	prepare()
	match_seed = bout_seed
	tape.begin(self)
	start_brains()
	judge.start()


func start_brains() -> void:
	brains = []
	for i in 2:
		var chip: Program = profiles[i].make_chip(installed[i])
		bots[i].wear_rng.seed = match_seed + 7919 * judge.round_number + 101 * i
		brains.append(
			Brain.new(
				match_seed + 43 * (judge.round_number - 1) + i,
				chip,
				bots[i].kit.clock(),
				bots[i].modules
			)
		)
	history.append(brains)
	if sounds:
		sounds.play(RingAudio.Cue.READY, -10)


func start_walk() -> void:
	walk = Walk.new()
	if gong:
		ring_bell()
	keys.hide()
	for i in 2:
		brains[i].stop(bots[i])


func show_decision() -> void:
	scorecard.display(judge.records, names)
	if tape.recording:
		tape.finish(judge)
		replay.offer(tape)
	if sounds:
		sounds.announce(judge.winner, names)


func finish_walk() -> void:
	judge.after_walk()
	for bot in bots:
		bot.stride = 0.0
	var panel: Control
	if judge.phase == Phase.FINISHED:
		keys.show()
		show_decision()
		stats_button.show()
		panel = scorecard
	else:
		corner.open(bots, installed, profiles, judge)
		get_tree().paused = true
		panel = corner
	panel.modulate.a = 0.0
	panel.create_tween().tween_property(panel, "modulate:a", 1.0, 0.28).set_trans(Tween.TRANS_SINE)


func advance_round() -> void:
	if judge.phase != Phase.CORNER:
		return
	get_tree().paused = false
	corner.close()
	for i in 2:
		var plan = corner.plans[i]
		installed[i] = plan.choice if plan.choice in plan.choices() else plan.packed[0]
	reset_ring(corner.plans)
	judge.next_round()
	if tape.recording:
		tape.bind_round(bots)
	start_brains()
	refresh_programs()
	keys.show()


func _exit_tree() -> void:
	if match_paused or replay.visible or judge.phase == Phase.CORNER:
		get_tree().paused = false


func _physics_process(dt: float) -> void:
	if match_paused or replay.visible:
		return
	if judge.phase != Phase.CORNER:
		tape.capture(judge)
	flash = maxf(0, flash - dt)
	last_time = maxf(0, last_time - dt)
	if judge.phase in [Phase.READY, Phase.FINISHED]:
		return
	if judge.phase == Phase.CORNER:
		judge.tick(dt, [], [])
		corner.update_clock(judge.corner_left)
		if judge.corner_left <= 0.000001:
			advance_round()
		return
	if sounds:
		sounds.footsteps(bots, dt)
	if judge.phase == Phase.RETURNING:
		if walk.tick(bots, dt):
			finish_walk()
		return
	if judge.phase == Phase.FIGHT:
		for bot in bots:
			bot.passive_tick(dt)
		resolve_impacts(dt)
	elif judge.phase in [Phase.COUNT, Phase.RECOVERY]:
		resolve_crashes(collisions.sample(bots, ring_physics, dt, false))
	elif judge.phase == Phase.INTRO:
		collisions.snapshot(bots, ring_physics)
	var previous := judge.phase
	var intro_second := ceili(judge.intro)
	var count_second := floori(judge.elapsed)
	var left_down: int = judge.knockdowns[0]
	var right_down: int = judge.knockdowns[1]
	judge.tick(
		dt,
		[rig.upright(), rival.upright()],
		[has_hands(rig), has_hands(rival)],
		[rig.head_shock, rival.head_shock]
	)
	if judge.knockdowns[0] > left_down or judge.knockdowns[1] > right_down:
		tape.mark(
			"Двойной нокдаун" if judge.double_down else "Нокдаун",
			550. if judge.double_down else 250.
		)
	if judge.knockdowns[0] > left_down:
		rig.register_down()
	if judge.knockdowns[1] > right_down:
		rival.register_down()
	# The bell interrupts a count, but cannot restore a destroyed chassis
	# or a CPU that has already shut down permanently.
	if judge.phase != Phase.FINISHED and (rig.disabled or rival.disabled):
		if (
			judge.phase == Phase.RETURNING
			or (rig.disabled and not rig.overloaded)
			or (rival.disabled and not rival.overloaded)
		):
			judge.saved_by_bell = false
			judge.finish(
				-1 if rig.disabled and rival.disabled else int(rig.disabled),
				"Двойной нокаут" if rig.disabled and rival.disabled else "Нокаут"
			)
	if sounds:
		if previous == Phase.INTRO:
			if judge.phase == Phase.FIGHT:
				ring_bell()
			elif ceili(judge.intro) < intro_second:
				sounds.play(RingAudio.Cue.READY, -10, 1.12)
		elif (
			previous == Phase.COUNT
			and judge.phase == Phase.COUNT
			and floori(judge.elapsed) > count_second
		):
			var urgent := judge.elapsed >= 8.0
			sounds.play(RingAudio.Cue.COUNT, -7 if urgent else -10, 1.25 if urgent else 1.0)
	for bot in bots:
		bot.live = judge.phase == Phase.FIGHT
	if judge.phase == Phase.RETURNING:
		start_walk()
		return
	if judge.phase == Phase.FINISHED:
		if rig.overloaded or rival.overloaded:
			judge.verdict = (
				"Двойная перегрузка ЦПУ"
				if rig.overloaded and rival.overloaded
				else (
					"Нокаут · Перегрузка ЦПУ"
					if judge.winner >= 0
					else "Двойной нокаут · Перегрузка ЦПУ"
				)
			)
		show_decision()
		stats_button.show()
	for i in 2:
		if judge.phase == Phase.FIGHT:
			brains[i].decide(bots[i], bots[1 - i], dt)
		elif judge.phase in [Phase.COUNT, Phase.RECOVERY]:
			brains[i].step_aside(bots[i], bots[1 - i])
		else:
			brains[i].stop(bots[i])
			if judge.phase == Phase.FINISHED:
				if not bots[i].upright() and not bots[i].disabled:
					bots[i].disabled = true
					bots[i].knock_down()
				elif bots[i].attacking:
					bots[i].recoil()


func has_hands(bot: Rig) -> bool:
	return bot.hp.ArmR + bot.hp.ArmL > 0


func resolve_impacts(dt := 1. / 120.) -> void:
	var hits: Array[Hit] = [null, null]
	for i in 2:
		if bots[i].can_hit() and bots[1 - i].upright():
			var hit := Hit.new()
			if hit.sample(bots[i], bots[1 - i]):
				hits[i] = hit
	var crashes := collisions.sample(bots, ring_physics, dt, hits[0] != null or hits[1] != null)
	for i in 2:
		var hit := hits[i]
		if not hit:
			continue
		var other := bots[1 - i]
		var shock_scale := other.shock_resistance(hit.zone)
		hit.resolve(bots[i], other)
		show_hit(hit)
		kick_direction = hit.drive.normalized().dot(camera.global_basis.x)
		if not hit.blocked:
			judge.record_hit(i, hit.damage)
			landed[i] += 1
		last_time = 1.2
		last_hit = (
			"%s  ·  %s  −%d"
			% [names[i], "Блок  ·  0 очков" if hit.blocked else ZONES[hit.zone], hit.damage]
		)
		if hit.zone != &"Torso" and other.hp[hit.zone] == 0:
			last_hit = "%s  ·  Отрыв  ·  %s" % [names[1 - i], ZONES[hit.zone]]
		tape.impact(hit, last_hit, hit.zone != &"Torso" and other.hp[hit.zone] == 0)
		if (
			other.upright()
			and (
				(hit.zone == &"Head" and hit.impulse >= B.HEAD_SHOCK * shock_scale)
				or (
					hit.zone == &"Torso"
					and hit.impulse >= (B.KICK_SHOCK if hit.kick else B.BODY_SHOCK) * shock_scale
				)
			)
		):
			if hit.zone == &"Head":
				other.head_impact()
			else:
				other.knock_down()
	resolve_crashes(crashes)


func resolve_crashes(crashes: Array) -> void:
	var strongest := 0
	for i in 2:
		for hit: Collision.Crash in crashes[i].values():
			Collision.apply(bots[i], hit)
			if not hit.damage:
				continue
			var lost: bool = hit.zone != &"Torso" and bots[i].hp[hit.zone] == 0
			var title := (
				"%s · %s · %s −%d"
				% [names[i], Collision.LABEL[hit.surface], ZONES[hit.zone], hit.damage]
			)
			if lost:
				title = "%s · Отрыв · %s" % [names[i], ZONES[hit.zone]]
			tape.impact(hit, title, lost)
			if hit.damage > strongest:
				strongest = hit.damage
				last_hit = title
				last_time = 1.2
				kick_direction = 0.
				play_impact(hit)


func build_controls() -> void:
	var layer := CanvasLayer.new()
	hud = layer
	add_child(layer)
	for i in 2:
		var tint := GOLD if i == 0 else RED
		var board := panel_at(layer, Vector2(18 if i == 0 else 846, 18), 236)
		var heading := HBoxContainer.new()
		board.add_child(heading)
		var title := caption(heading, names[i].to_upper(), 19, tint)
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var drops := caption(heading, "", 13, WHITE)
		var setup := caption(board, "", 13, Color("#b4c5d5"))
		var chip_status := caption(board, "", 13, tint)
		var meters := {}
		var labels := {}
		for part in ZONES:
			var line := HBoxContainer.new()
			board.add_child(line)
			var label := caption(line, ZONES[part], 13, WHITE)
			label.custom_minimum_size.x = 86
			meters[part] = meter(line, 77, tint)
			var hp_label := caption(line, "", 13, WHITE)
			hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			labels[part] = hp_label
		var state := caption(board, "", 14, MINT)
		var bar := meter(board, 192, MINT)
		panels.append(
			{
				"panel": board.get_parent(),
				"nameplate": title,
				"drops": drops,
				"setup": setup,
				"chip": chip_status,
				"meters": meters,
				"labels": labels,
				"state": state,
				"bar": bar
			}
		)
	var center := VBoxContainer.new()
	center.position = Vector2(265, 13)
	center.custom_minimum_size.x = 570
	center.add_theme_constant_override("separation", 1)
	layer.add_child(center)
	round_label = caption(center, "", 14, WHITE)
	round_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	center.add_child(row)
	scores.append(caption(row, "", 27, GOLD))
	time_label = caption(row, "", 29, WHITE)
	scores.append(caption(row, "", 27, RED))
	for item in scores:
		item.custom_minimum_size.x = 82
		item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	callout = caption(center, "", 19, WHITE)
	callout.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result = caption(center, "", 15, MINT)
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for label in [round_label, scores[0], time_label, scores[1], callout, result]:
		label.add_theme_color_override("font_outline_color", Color("#0c1524cc"))
		label.add_theme_constant_override("outline_size", 5)
	keys = HBoxContainer.new()
	keys.position = Vector2(0, 610)
	keys.custom_minimum_size.x = 1100
	keys.alignment = BoxContainer.ALIGNMENT_CENTER
	keys.add_theme_constant_override("separation", 7)
	layer.add_child(keys)
	garage_button = action(keys, "[G] Гараж", open_garage, true)
	editor_button = action(keys, "[C] Чипы", open_editor)
	settings = HBoxContainer.new()
	settings.position = Vector2(0, 552)
	settings.custom_minimum_size.x = 1100
	settings.alignment = BoxContainer.ALIGNMENT_CENTER
	settings.add_theme_constant_override("separation", 10)
	layer.add_child(settings)
	action(settings, "−", change_rounds.bind(-1))
	rounds_label = caption(settings, "", 16, WHITE)
	rounds_label.custom_minimum_size.x = 148
	rounds_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rounds_label.tooltip_text = "N — следующий формат, Shift + N — предыдущий"
	action(settings, "+", change_rounds.bind(1))
	length_button = action(settings, "", cycle_duration)
	venue_button = action(settings, "[V] Док 07", change_venue)
	venue_button.custom_minimum_size.x = 140
	venue_button.tooltip_text = "Сменить арену до начала матча"
	stats_button = action(keys, "[I] Итоги", toggle_stats)
	stats_button.hide()
	start_button = action(keys, "[Пробел] Бой", start_pressed, true)
	pause_button = action(keys, "[Пробел] Пауза", toggle_pause, true)
	pause_button.custom_minimum_size.x = 173
	camera_button = action(keys, "", switch_camera)
	camera_button.custom_minimum_size.x = 218
	leave_button = action(keys, "[R] Прервать бой", prepare)
	for item in [garage_button, editor_button, start_button, leave_button, stats_button]:
		item.custom_minimum_size.x = 158
	scorecard = Card.new()
	layer.add_child(scorecard)
	corner = CornerUI.new()
	layer.add_child(corner)
	corner.ready_for_round.connect(advance_round)
	editor = Editor.new()
	layer.add_child(editor)
	editor.applied.connect(apply_programs)
	editor.cancelled.connect(close_editor)
	garage = Garage.new()
	layer.add_child(garage)
	garage.cancelled.connect(close_garage)
	garage.applied.connect(apply_garage)
	var theater := CanvasLayer.new()
	theater.layer = 3
	add_child(theater)
	theater.add_child(replay)
	replay.setup(self)


func open_garage() -> void:
	if setup_allowed():
		garage.open(loadouts, bots, save_path)


func close_garage() -> void:
	garage.hide()
	garage.pair = []


func apply_garage(pair: Array, edit_chip: bool) -> void:
	var err := Loadout.save_pair(pair, save_path)
	if err != OK:
		garage.status.text = "Ошибка записи. " + error_string(err)
		return
	var index := garage.selected
	loadouts = pair
	close_garage()
	prepare()
	if edit_chip:
		open_editor()
		editor.select_robot(index)


func refresh_programs() -> void:
	for i in 2:
		var chip: Program = profiles[i].make_chip(installed[i])
		var extra := roundi(chip.delay(bots[i].kit.clock(), bots[i].modules) * 1000)
		var summary := (
			"%s  ·  %d МГц" % [Loadout.chip_name(installed[i]), chip.load_mhz(bots[i].modules)]
		)
		if extra > 0:
			summary += "  +%d мс" % extra
		panels[i].summary = summary
		panels[i].chip.tooltip_text = "Задержка ЦПУ   +%d мс" % extra


func open_editor() -> void:
	if setup_allowed():
		editor.open(loadouts, history)


func close_editor() -> void:
	editor.hide()
	editor.drafts = []
	editor.last_bout = []


func apply_programs(pair: Array) -> void:
	var error := Loadout.save_pair(pair, save_path)
	if error != OK:
		editor.hint.text = "Не удалось записать схемы. " + error_string(error)
		return
	loadouts = pair
	close_editor()
	prepare()


func change_rounds(step: int) -> void:
	if setup_allowed():
		rounds = wrapi(rounds + step, 1, B.MAX_ROUNDS + 1)
		prepare()


func cycle_duration() -> void:
	if setup_allowed():
		length_index = (length_index + 1) % B.ROUND_LENGTHS.size()
		prepare()


func toggle_stats() -> void:
	if judge.phase == Phase.FINISHED:
		scorecard.visible = not scorecard.visible


func _input(event: InputEvent) -> void:
	if replay.visible:
		replay.handle(event)
		if event is InputEventKey:
			get_viewport().set_input_as_handled()
		return
	if replay.file.visible:
		return
	if judge.phase == Phase.FINISHED and replay.tape and setup_allowed():
		if event.is_pressed():
			replay.cancel_auto()
		if event is InputEventKey and event.pressed and not event.echo:
			match event.physical_keycode:
				KEY_F, KEY_L:
					replay.play(event.physical_keycode == KEY_L)
					get_viewport().set_input_as_handled()
					return
				KEY_M:
					scorecard.show()
					replay.pick_file()
					get_viewport().set_input_as_handled()
					return
	if judge.phase in [Phase.CORNER, Phase.RETURNING]:
		return
	if (editor and editor.visible) or (garage and garage.visible):
		if (
			event is InputEventKey
			and event.pressed
			and not event.echo
			and event.physical_keycode == KEY_ESCAPE
		):
			var section = garage if garage.visible else editor
			if section.module_panel.visible:
				section.module_panel.hide()
			elif garage.visible:
				close_garage()
			else:
				close_editor()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_H and match_paused:
			hud.visible = not hud.visible
			get_viewport().set_input_as_handled()
		elif key == KEY_TAB or (key == KEY_C and can_pause()):
			switch_camera(-1 if event.shift_pressed else 1)
			get_viewport().set_input_as_handled()
		elif can_pause() and key in [KEY_SPACE, KEY_P, KEY_ESCAPE]:
			toggle_pause()
			get_viewport().set_input_as_handled()
	elif match_paused:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			broadcast.inspect(camera, event.relative, 0)
			get_viewport().set_input_as_handled()
		elif (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			broadcast.inspect(
				camera, Vector2.ZERO, 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			)
			get_viewport().set_input_as_handled()


func can_pause() -> bool:
	return judge.phase in [Phase.INTRO, Phase.FIGHT, Phase.COUNT, Phase.RECOVERY]


func toggle_pause() -> void:
	if not can_pause() and not match_paused:
		return
	match_paused = not match_paused
	get_tree().paused = match_paused
	if not match_paused:
		hud.show()
		broadcast.orbit = false
		broadcast.dirty = true
	update_board()


func switch_camera(step := 1) -> void:
	if not can_pause() and not setup_allowed():
		return
	broadcast.cycle(step)
	camera_button.text = "[Tab] " + broadcast.title(names)


func setup_allowed() -> bool:
	return (
		not replay.visible
		and not garage.visible
		and not editor.visible
		and judge.phase in [Phase.READY, Phase.FINISHED]
	)


func start_pressed() -> void:
	if setup_allowed():
		start_bout(randi())


func _unhandled_key_input(event: InputEvent) -> void:
	if (
		editor.visible
		or garage.visible
		or not event is InputEventKey
		or not event.pressed
		or event.echo
	):
		return
	if judge.phase == Phase.RETURNING:
		return
	if judge.phase == Phase.CORNER:
		if corner.module_panel.visible:
			if event.physical_keycode == KEY_ESCAPE:
				corner.module_panel.hide()
			return
		if event.physical_keycode == KEY_SPACE:
			advance_round()
		return
	match event.physical_keycode:
		KEY_V:
			change_venue()
		KEY_G:
			open_garage()
		KEY_N:
			change_rounds(-1 if event.shift_pressed else 1)
		KEY_T:
			cycle_duration()
		KEY_I:
			toggle_stats()
		KEY_C:
			open_editor()
		KEY_SPACE:
			start_pressed()
		KEY_R:
			prepare()


func update_panel(i: int) -> void:
	var bot := bots[i]
	var board := panels[i]
	# Clear the sides of the frame before the boxers reach their corners.
	board.panel.modulate.a = 1.0 - smoothstep(0.0, 0.65, walk.elapsed) if walk else 1.0
	board.setup.text = "%.1f кг   ·   ЦПУ %d МГц" % [bot.kit.total(), bot.kit.clock()]
	if bot.cpu_heat > 0.:
		board.setup.text = "Нагрев ЦПУ   %d%%" % floori(bot.cpu_heat)
	if judge.phase not in [Phase.READY, Phase.FINISHED]:
		var state := ""
		if bot.modules.slots[0] == Loadout.Rack.RESERVE:
			state = (
				"Дублёр готов"
				if bot.reserve_ready()
				else ("Дублёр сработал" if bot.reserve_used else "Дублёр выкл.")
			)
		elif bot.modules.slots[0] == Loadout.Rack.TURBO:
			state = "Разгон −30 мс" if bot.turbo_active() else "Разгон выкл."
		if state:
			board.setup.text = "%s  ·  ЦПУ %d%%" % [state, floori(bot.cpu_heat)]
	board.setup.add_theme_color_override(
		"font_color", RED if bot.cpu_heat >= 70. else Color("#b4c5d5")
	)
	board.chip.text = board.summary
	if judge.phase == Phase.FIGHT:
		var ai := brains[i]
		if ai.active_slot >= 0:
			var slot: Dictionary = ai.program.slots[ai.active_slot]
			board.chip.text = "%02d  ·  %s" % [ai.active_slot + 1, Program.ACTIONS[slot.action]]
			if ai.throttle > 0:
				board.chip.text += "  +%d мс" % roundi(ai.throttle * 1000)
	board.drops.text = "Нокдауны   %d" % judge.knockdowns[i]
	for part in ZONES:
		board.meters[part].max_value = bot.capacity[part]
		board.meters[part].value = bot.hp[part]
		var failed := bot.faults.has(part)
		board.labels[part].text = (
			"ОТКАЗ" if failed else (str(bot.hp[part]) if bot.hp[part] else "×")
		)
		board.labels[part].add_theme_color_override("font_color", RED if failed else WHITE)
	report_energy(bot, board.state, board.bar)
	if not bot.upright():
		board.state.text = (
			"Перегрузка ЦПУ"
			if bot.overloaded
			else ("Подъём" if bot.phase == Rig.Phase.RISING else "На настиле")
		)
	elif bot.motion.active and not bot.attacking:
		board.state.text = "%s   %d%%" % [Rig.Motion.LABELS[bot.motion.kind], bot.stamina]
	elif bot.running:
		board.state.text = "Сближение   %d%%" % bot.stamina
	elif bot.attacking and not bot.overheated:
		var title := Rig.Punch.title(bot.technique, bot.hand, bot.low_target)
		board.state.text = "%s   %d%%" % [title, bot.stamina]
	scores[i].text = str(judge.score[i])


func update_board() -> void:
	round_label.text = (
		"Taste Of Metal    /    РАУНД  %d ИЗ %d" % [judge.round_number, judge.round_limit]
	)
	pause_button.visible = can_pause()
	pause_button.text = "[Пробел] Продолжить" if match_paused else "[Пробел] Пауза"
	camera_button.visible = (setup_allowed() and not scorecard.visible) or can_pause()
	camera_button.text = "[Tab] " + broadcast.title(names)
	settings.visible = setup_allowed() and not scorecard.visible
	rounds_label.text = "[N] Раунды   %d" % rounds
	length_button.text = "[T] Раунд   %d с" % judge.round_seconds
	stats_button.text = "[I] Скрыть" if scorecard.visible else "[I] Итоги"
	var clock_seconds := ceili(judge.remaining)
	time_label.text = "%02d:%02d" % [floori(clock_seconds / 60.0), clock_seconds % 60]
	for item in [garage_button, editor_button, start_button]:
		item.visible = setup_allowed()
	leave_button.visible = (
		judge.phase in [Phase.FIGHT, Phase.INTRO, Phase.COUNT, Phase.RECOVERY, Phase.FINISHED]
	)
	leave_button.text = "[R] Новый бой" if judge.phase == Phase.FINISHED else "[R] Прервать бой"
	start_button.text = ("[Пробел] Реванш" if judge.phase == Phase.FINISHED else "[Пробел] Бой")
	callout.add_theme_color_override("font_color", WHITE)
	result.text = ""
	match judge.phase:
		Phase.READY:
			callout.text = "Подготовка к бою"
			result.text = "%d × %d с" % [judge.round_limit, judge.round_seconds]
			if judge.round_limit > 1:
				result.text += "  ·  Перерыв %d с" % B.CORNER_SECONDS
		Phase.INTRO:
			callout.text = "До гонга   %d" % ceili(judge.intro)
		Phase.FIGHT:
			callout.text = last_hit if last_time > 0 else "Бой"
			if landed[0] + landed[1] > 0:
				result.text = "Попадания   %d  /  %d" % landed
		Phase.RECOVERY:
			callout.text = (
				"Оба бойца упали"
				if not rig.upright() and not rival.upright()
				else "Падение · %s" % names[int(rig.upright())]
			)
			result.text = last_hit if last_time > 0 else "Возвращение в стойку"
		Phase.RETURNING:
			callout.text = "Гонг  ·  Раунд %d завершён" % judge.round_number
			result.text = "По углам" if judge.round_number < judge.round_limit else "Решение судей"
			if judge.saved_by_bell:
				result.text = "Гонг прервал отсчёт"
		Phase.COUNT:
			var index := 0 if judge.clocks[0] >= judge.clocks[1] else 1
			var down_name: String = "Оба бойца" if judge.double_down else names[index]
			callout.text = (
				"Нокдаун  ·  %s  ·  %d / 10" % [down_name, mini(10, floori(judge.elapsed))]
			)
			result.text = last_hit if last_time > 0 else "Раунд продолжается"
			if rig.overloaded or rival.overloaded:
				result.text = "Перегрузка ЦПУ"
			if judge.counted[0] and judge.counted[1] and not judge.double_down:
				callout.text = (
					"%s   %d / 10      %s   %d / 10"
					% [
						names[0].left(9),
						floori(judge.clocks[0]),
						names[1].left(9),
						floori(judge.clocks[1])
					]
				)
		Phase.FINISHED:
			callout.text = "Ничья" if judge.winner == -1 else "Победитель — " + names[judge.winner]
			if judge.winner >= 0:
				callout.add_theme_color_override("font_color", GOLD if judge.winner == 0 else RED)
			result.text = judge.verdict + ("  ·  10 / 10" if judge.elapsed >= B.COUNT_LIMIT else "")
			result.text += "    /    Попадания   %d  /  %d" % landed


func _process(dt: float) -> void:
	if replay.visible or judge.phase == Phase.CORNER:
		return
	update_sparks()
	update_panel(0)
	update_panel(1)
	update_board()
	var frozen := match_paused and not broadcast.dirty
	broadcast.frame(
		camera,
		rig.pelvis.global_position,
		rival.pelvis.global_position,
		dt,
		match_paused,
		judge.phase in [Phase.FIGHT, Phase.COUNT, Phase.RECOVERY],
		judge.phase == Phase.COUNT,
		judge.phase == Phase.RETURNING
	)
	ring_view.display(ring_physics.snapshot())
	show_background()
	if match_paused:
		round_label.text = "Ⅱ    ПАУЗА    /    РАУНД %d" % judge.round_number
		if judge.phase == Phase.FIGHT and last_time <= 0:
			callout.text = ""
		result.text = "ПКМ · Вращать     Колесо · Масштаб     Tab · Камера     H · Интерфейс"
		if frozen or broadcast.orbit:
			return
	# A single damped camera kick tied to contact, independent of simulation speed.
	var age := .45 - flash
	var kick := smoothstep(9., 53., effect_impulse) * (1. - smoothstep(.015, .18, age))
	camera.h_offset = kick * .046 * kick_direction * cos(32. * age)
	camera.v_offset = kick * .028 * sin(36. * age)
