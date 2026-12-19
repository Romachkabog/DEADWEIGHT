# Optional integration test. Requires an FFmpeg build with H.264 and AAC.
extends SceneTree

const Movie = preload("res://scripts/MovieExport.gd")
const Tape = preload("res://scripts/MatchTape.gd")


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	if Movie.find_encoder().is_empty():
		print("SKIP MP4: FFmpeg missing in PATH")
		quit()
		return
	var tape := Tape.new()
	tape.recording = true
	var bell := AudioStreamWAV.new()
	bell.mix_rate = Movie.RATE
	bell.format = AudioStreamWAV.FORMAT_16_BITS
	bell.data = PackedByteArray([0, 8, 0, 4])
	tape.board.resize(1)
	tape.cue(bell, 0, 1.)
	tape.board.resize(60)
	var target := OS.get_user_data_dir().path_join("Тест видео %d.mp4" % Time.get_ticks_usec())
	var movie := Movie.new()
	if not movie.begin(tape, target):
		push_error(movie.error)
		quit(1)
		return
	var scratch := movie.files.duplicate()
	var mixed := movie.mix()
	movie.cleanup()
	if (
		mixed.decode_s16(roundi(22050. / 60) * 2) != 2048
		or FileAccess.file_exists(scratch[0])
		or FileAccess.file_exists(scratch[1])
	):
		push_error("Audio timing or cancellation failed")
		quit(1)
		return
	movie = Movie.new()
	if not movie.begin(tape, target):
		push_error(movie.error)
		quit(1)
		return
	var image := Image.create(160, 96, false, Image.FORMAT_RGBA8)
	for i in movie.total:
		image.fill(Color(i / 30., .2, .4))
		movie.write(image)
		if movie.error:
			break
	var deadline := Time.get_ticks_msec() + 15000
	while not movie.complete and not movie.error and Time.get_ticks_msec() < deadline:
		await process_frame
		movie.poll()
	movie.cleanup()
	if not movie.complete:
		push_error("MP4 encoding failed. " + movie.error)
		quit(1)
		return
	var duplicate_export := Movie.new()
	var valid := not duplicate_export.begin(tape, target)
	var video := FileAccess.open(target, FileAccess.READ)
	valid = valid and video.get_buffer(12).slice(4, 8).get_string_from_ascii() == "ftyp"
	video.close()
	DirAccess.remove_absolute(target)
	if valid:
		print("MP4, PCM timing, cancellation, Unicode path and overwrite protection passed")
	quit(0 if valid else 1)
