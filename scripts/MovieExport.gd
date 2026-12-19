extends RefCounted

# Render by frame number rather than wall clock, even on a slow GPU.
# A private MJPEG spool lets us cancel without blocking Godot on encoder stdin.
const Tape = preload("res://scripts/MatchTape.gd")
const RATE := 22050
const FPS := 30
const SAMPLES := RATE / FPS
const STEP := Tape.FPS / FPS
var tape: Tape
var encoder := ""
var target := ""
var partial := ""
var video: FileAccess
var pcm: FileAccess
var files := PackedStringArray()
var frame := 0
var pid := -1
var next_cue := 0
var active: Array[Dictionary] = []
var total := 0
var error := ""
var complete := false


static func find_encoder() -> String:
	var win := OS.get_name() == "Windows"
	var exe := "ffmpeg.exe" if win else "ffmpeg"
	for location in OS.get_environment("PATH").split(";" if win else ":", false):
		var path := location.strip_edges().trim_prefix('"').trim_suffix('"')
		if path.is_absolute_path() and FileAccess.file_exists(path.path_join(exe)):
			return path.path_join(exe)
	return ""


func begin(record: Tape, filename: String) -> bool:
	encoder = find_encoder()
	target = filename
	tape = record
	total = ceili(float(tape.board.size()) / STEP)
	if encoder.is_empty():
		error = "Нужен FFmpeg в PATH. Установите FFmpeg и перезапустите игру."
	elif FileAccess.file_exists(target):
		error = "Файл уже существует. Выберите другое имя."
	elif total == 0 or not filename.is_absolute_path():
		error = "Нет кадров или неверный путь."
	else:
		video = FileAccess.create_temp(FileAccess.WRITE, "tom", "mjpg", true)
		pcm = FileAccess.create_temp(FileAccess.WRITE, "tom", "pcm", true)
		for file in [video, pcm]:
			if file:
				files.append(file.get_path_absolute())
		if files.size() < 2:
			error = "Не удалось создать временные файлы."
	if not error.is_empty():
		cleanup()
		return false
	return true


# Mix the same mono samples, gains and pitches that were actually triggered.
# Keep just one video frame of PCM in memory.
func mix() -> PackedByteArray:
	var buffer := PackedByteArray()
	buffer.resize(SAMPLES * 2)
	while next_cue < tape.audio.size() and tape.audio[next_cue].at < (frame + 1) * STEP:
		var cue := tape.audio[next_cue]
		active.append(
			{
				"samples": cue.stream.data,
				"pitch": cue.pitch,
				"gain": cue.gain,
				"start": roundi(float(cue.at) * RATE / Tape.FPS)
			}
		)
		next_cue += 1
	for k in range(active.size() - 1, -1, -1):
		var voice := active[k]
		var samples: PackedByteArray = voice.samples
		var offset: int = frame * SAMPLES - voice.start
		for i in range(maxi(0, -offset), SAMPLES):
			var index := 2 * int((offset + i) * voice.pitch)
			if index + 1 >= samples.size():
				active.remove_at(k)
				break
			var value := buffer.decode_s16(i * 2) + roundi(samples.decode_s16(index) * voice.gain)
			buffer.encode_s16(i * 2, clampi(value, -32768, 32767))
	return buffer


func write(image: Image) -> void:
	image.convert(Image.FORMAT_RGB8)
	var jpeg := image.save_jpg_to_buffer(.84)
	if jpeg.is_empty() or not video.store_buffer(jpeg) or not pcm.store_buffer(mix()):
		error = "Ошибка записи. Проверьте свободное место."
		return
	frame += 1
	if frame < total:
		return
	video.close()
	pcm.close()
	partial = target + "." + files[0].get_file() + ".mp4"
	if FileAccess.file_exists(partial):
		error = "Временный файл уже существует."
		return
	files.append(partial)
	pid = OS.create_process(
		encoder,
		[
			"-nostdin",
			"-loglevel",
			"error",
			"-n",
			"-f",
			"mjpeg",
			"-framerate",
			str(FPS),
			"-i",
			files[0],
			"-f",
			"s16le",
			"-ar",
			str(RATE),
			"-ac",
			"1",
			"-i",
			files[1],
			"-vf",
			"tpad=stop_mode=clone:stop_duration=1.5",
			"-af",
			"apad=pad_dur=1.5",
			"-c:v",
			"libx264",
			"-preset",
			"veryfast",
			"-pix_fmt",
			"yuv420p",
			"-crf",
			"20",
			"-c:a",
			"aac",
			"-b:a",
			"96k",
			"-movflags",
			"+faststart",
			partial
		]
	)
	if pid < 0:
		error = "Не удалось запустить FFmpeg."


func poll() -> void:
	if pid < 0 or OS.is_process_running(pid):
		return
	var code := OS.get_process_exit_code(pid)
	pid = -1
	if code != 0 or not FileAccess.file_exists(partial):
		error = "Ошибка FFmpeg. Проверьте поддержку libx264, AAC и путь сохранения."
	elif FileAccess.file_exists(target) or DirAccess.rename_absolute(partial, target) != OK:
		error = "Файл не сохранён. Проверьте имя и права доступа."
	else:
		complete = true
	cleanup()


func cleanup() -> void:
	if pid > 0 and OS.is_process_running(pid):
		OS.kill(pid)
	pid = -1
	for file in [video, pcm]:
		if file and file.is_open():
			file.close()
	for file in files:
		if FileAccess.file_exists(file):
			DirAccess.remove_absolute(file)
	files.clear()
