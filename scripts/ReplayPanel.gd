extends "res://scripts/TacticsPanel.gd"

const Tape = preload("res://scripts/MatchTape.gd")
const View = preload("res://scripts/ReplayView.gd")
const Movie = preload("res://scripts/MovieExport.gd")
const SPEEDS := [.25, .5, 1., 2.]
const Lens = preload("res://scripts/FightCamera.gd")
var stage
var tape: Tape
var view: View
var film := TextureRect.new()
var file := FileDialog.new()
var movie: Movie
var bar: Control
var transport: Control
var timeline: HSlider
var play_button: Button
var speed_button: Button
var angle: Button
var elapsed: Label
var note: Label
var exit_button: Button
var speaker: Array[AudioStreamPlayer] = []
var next_sound := 0
var cursor := 0.
var clip := -1
var stopped := false
var speed := 2
var autoplay := -1.
var auto_button: Button
var result_row: Control
var notice: Label
var last_path := ""
var was_disabled := false
var export_mode := Lens.TV
var folder_button: Button


func setup(host) -> void:
	stage = host
	hide()
	size = Vector2(1100, 680)
	place(film, Rect2(0, 0, 1100, 680))
	film.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bar = page()
	mount = bar
	var rail := Panel.new()
	rail.add_theme_stylebox_override("panel", box(Color("#091623f5"), Color("#304758"), 10))
	place(rail, Rect2(20, 572, 1060, 96))
	note = label("", Rect2(40, 578, 835, 30), 15, MINT)
	exit_button = button("", Rect2(888, 587, 172, 54), close)
	paint(exit_button, GOLD, INK)
	transport = Control.new()
	place(transport, Rect2(40, 611, 830, 44))
	mount = transport
	play_button = button("", Rect2(0, 0, 109, 40), toggle)
	speed_button = button("", Rect2(119, 0, 78, 40), change_speed)
	angle = button("", Rect2(207, 0, 186, 40), cycle)
	elapsed = label("", Rect2(695, 0, 143, 40), 14)
	elapsed.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	timeline = HSlider.new()
	place(timeline, Rect2(412, 0, 280, 40))
	timeline.step = 1.
	timeline.value_changed.connect(seek)
	for control in [exit_button, play_button, speed_button, angle, timeline]:
		control.focus_mode = Control.FOCUS_NONE
	mount = null
	for i in 8:
		var player := AudioStreamPlayer.new()
		add_child(player)
		speaker.append(player)
	# Keep post-match actions on the card, separate from the setup hotkeys.
	result_row = Control.new()
	stage.scorecard.add_child(result_row)
	result_row.size = Vector2(580, 86)
	mount = result_row
	auto_button = button("Хайлайты", Rect2(0, 0, 190, 43), play.bind(true))
	button("[F] Весь бой", Rect2(197, 0, 177, 43), play.bind(false))
	var export_btn := button("[M] Сохранить MP4", Rect2(381, 0, 199, 43), pick_file)
	paint(export_btn, GOLD, INK)
	notice = label("", Rect2(0, 48, 580, 35), 14)
	notice.add_theme_stylebox_override("normal", box(Color("#0c1926f5")))
	notice.clip_text = true
	folder_button = button("Открыть папку", Rect2(424, 48, 156, 35), open_folder)
	mount = null
	file.access = FileDialog.ACCESS_FILESYSTEM
	file.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	file.title = "Сохранить полный бой в MP4"
	file.filters = PackedStringArray(["*.mp4 ; Видео MP4"])
	file.file_selected.connect(save)
	add_child(file)
	set_process(false)


func message(value: String, path := "") -> void:
	last_path = path
	notice.text = value
	notice.tooltip_text = path if path else value
	notice.visible = not value.is_empty()
	notice.size.x = 416 if path else 580
	folder_button.visible = not path.is_empty()


func open_folder() -> void:
	OS.shell_open(last_path.get_base_dir())


func clear() -> void:
	autoplay = -1.
	set_process(false)
	tape = null
	result_row.hide()


func offer(record: Tape) -> void:
	if record.board.size() < 2:
		return
	tape = record
	export_mode = stage.broadcast.mode
	result_row.position = Vector2(0, stage.scorecard.size.y + 9)
	result_row.show()
	message("")
	autoplay = 2.5
	set_process(true)


func cancel_auto() -> void:
	autoplay = -1.
	auto_button.text = "[L] Хайлайты"
	if not visible:
		set_process(false)


func pick_file() -> void:
	cancel_auto()
	if Movie.find_encoder().is_empty():
		message("Нужен FFmpeg в PATH. Инструкция по установке в README, раздел 9.16.")
		return
	var movies := OS.get_system_dir(OS.SYSTEM_DIR_MOVIES)
	file.current_dir = (
		movies
		if movies.is_absolute_path() and DirAccess.dir_exists_absolute(movies)
		else OS.get_user_data_dir()
	)
	file.title = "Сохранить бой в MP4   /   " + Lens.LABELS[export_mode]
	file.current_file = (
		"Taste Of Metal " + Time.get_datetime_string_from_system().replace(":", "-") + ".mp4"
	)
	file.popup_centered(Vector2i(850, 500))


func save(path: String) -> void:
	if path.get_extension().to_lower() != "mp4":
		path += ".mp4"
	movie = Movie.new()
	if not movie.begin(tape, path):
		message(movie.error)
		movie = null
		return
	play(false)
	RenderingServer.frame_post_draw.connect(capture_frame)


func capture_frame() -> void:
	if movie and movie.error.is_empty() and movie.frame < movie.total:
		movie.write(view.get_texture().get_image())


func play(best: bool) -> void:
	if visible or not tape:
		return
	cancel_auto()
	bar.show()
	stage.hud.hide()
	was_disabled = get_viewport().disable_3d
	get_viewport().disable_3d = true
	stage.get_tree().paused = true
	if stage.sounds:
		stage.sounds.reset()
		stage.gong.stop()
	view = View.new()
	add_child(view)
	view.build(stage, tape)
	film.texture = view.get_texture()
	clip = 0 if best else -1
	view.lens.mode = Lens.DIRECTOR if best else export_mode
	speed = 2
	stopped = false
	transport.visible = movie == null
	exit_button.text = (
		"[Esc] Отменить" if movie else ("[Esc] Пропустить" if best else "[Esc] Итоги")
	)
	timeline.max_value = tape.board.size() - 1
	show()
	set_process(true)
	seek(tape.clips[0].start if best else 0.)
	if movie:
		progress()


func close() -> void:
	if not visible:
		return
	if movie:
		RenderingServer.frame_post_draw.disconnect(capture_frame)
		if movie.complete:
			message("Видео сохранено  ·  " + movie.target.get_file(), movie.target)
		else:
			message(movie.error if movie.error else "Сохранение отменено")
		movie.cleanup()
		movie = null
	for player in speaker:
		player.stop()
		player.stream = null
	film.texture = null
	view.queue_free()
	view = null
	hide()
	stage.hud.show()
	get_viewport().disable_3d = was_disabled
	stage.get_tree().paused = false
	set_process(false)


func _exit_tree() -> void:
	if movie:
		movie.cleanup()
	if visible:
		get_viewport().disable_3d = was_disabled


func seek(value: float) -> void:
	if clip >= 0 and (value < tape.clips[clip].start or value > tape.clips[clip].end):
		clip = -1
		exit_button.text = "[Esc] Итоги"
	cursor = clampf(value, 0, tape.board.size() - 1)
	for player in speaker:
		player.stop()
	next_sound = 0
	while next_sound < tape.audio.size() and tape.audio[next_sound].at < cursor:
		next_sound += 1
	view.opening_shot = Lens.RINGSIDE if clip == 1 else Lens.TV
	view.draw_frame(cursor, 0., true)
	refresh()


func toggle() -> void:
	stopped = not stopped
	if not stopped:
		view.lens.orbit = false
		view.lens.dirty = true
		if cursor >= tape.board.size() - 1:
			seek(0)
	for player in speaker:
		player.stream_paused = stopped
	refresh()


func change_speed() -> void:
	speed = (speed + 1) % SPEEDS.size()
	refresh()


func cycle(step := 1) -> void:
	view.lens.cycle(step)
	if clip < 0:
		export_mode = view.lens.mode
	view.draw_frame(cursor, 0., false, stopped)
	refresh()


func stamp(value: float) -> String:
	var sec := int(value / Tape.FPS)
	return "%02d:%02d" % [sec / 60, sec % 60]


func refresh() -> void:
	timeline.set_value_no_signal(cursor)
	elapsed.text = stamp(cursor) + "  /  " + stamp(tape.board.size() - 1)
	play_button.text = "Продолжить" if stopped else "Пауза"
	speed_button.text = "×" + str(SPEEDS[speed])
	angle.text = view.lens.title(tape.names)
	if clip >= 0:
		note.text = (
			"ХАЙЛАЙТЫ    %d / %d      •      %s"
			% [clip + 1, tape.clips.size(), tape.clips[clip].title]
		)
		if slow() and not stopped:
			note.text += "      •      ЗАМЕДЛЕНИЕ"
	elif stopped:
		note.text = "СТОП-КАДР     •     ПКМ · Вращать     Колесо · Масштаб     ← / → · 5 с"
	else:
		note.text = "ВЕСЬ БОЙ     •     Пробел · Пауза     Tab · Камера     ← / → · 5 с     H · Интерфейс"


func slow() -> bool:
	return clip >= 0 and cursor >= tape.clips[clip].at - 9 and cursor < tape.clips[clip].at + 24


func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: Key = event.physical_keycode if event.physical_keycode else event.keycode
		if key == KEY_ESCAPE:
			close()
		elif movie:
			return
		elif key == KEY_SPACE:
			toggle()
		elif key in [KEY_TAB, KEY_C]:
			cycle(-1 if event.shift_pressed else 1)
		elif key == KEY_H:
			bar.visible = not bar.visible
		elif key in [KEY_LEFT, KEY_RIGHT]:
			seek(cursor + (300 if key == KEY_RIGHT else -300))
	elif stopped and not movie:
		if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
			view.lens.inspect(view.camera, event.relative, 0)
		elif (
			event is InputEventMouseButton
			and event.pressed
			and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			view.lens.inspect(
				view.camera,
				Vector2.ZERO,
				1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
			)


func progress() -> void:
	note.text = (
		"ЭКСПОРТ MP4      •      Подготовка кадров   %d%%      •      %d / %d"
		% [100 * movie.frame / movie.total, movie.frame, movie.total]
	)
	if movie.frame >= movie.total:
		note.text = "ЭКСПОРТ MP4      •      Кодирование видео и звука…"


func _process(dt: float) -> void:
	if autoplay >= 0.:
		autoplay -= dt
		auto_button.text = "[L] Хайлайты  ·  %d" % ceili(autoplay)
		if autoplay <= 0.:
			play(true)
		return
	if movie:
		movie.poll()
		if movie.complete or movie.error:
			close()
			return
		progress()
		if movie.frame < movie.total:
			var sample := movie.frame * Movie.STEP
			if movie.frame == movie.total - 1:
				sample = tape.board.size() - 1
			view.draw_frame(sample, 1. / Movie.FPS)
		return
	if stopped:
		view.draw_frame(cursor, 0., false, true)
		refresh()
		return
	var rate: float = SPEEDS[speed] * (.35 if slow() else 1.)
	cursor += dt * Tape.FPS * rate
	if clip >= 0 and cursor > tape.clips[clip].end:
		clip += 1
		if clip == tape.clips.size():
			close()
		else:
			seek(tape.clips[clip].start)
		return
	if cursor >= tape.board.size() - 1:
		cursor = tape.board.size() - 1
		toggle()
		bar.show()
	view.draw_frame(cursor, dt * rate)
	while next_sound < tape.audio.size() and tape.audio[next_sound].at <= cursor:
		var cue := tape.audio[next_sound]
		var voice := speaker[next_sound % speaker.size()]
		voice.stream = cue.stream
		voice.volume_linear = cue.gain
		voice.pitch_scale = maxf(.25, cue.pitch * rate)
		voice.play()
		next_sound += 1
	refresh()
