extends Node

# Short mono samples, rendered once. Sound must never advance the combat RNG.
signal played(stream: AudioStreamWAV, db: float, pitch: float)

enum Cue { HIT, STEP, READY, COUNT }
const RATE := 22050
const CALLS := ["res://audio/left.ogg", "res://audio/right.ogg", "res://audio/draw.ogg"]
var announcer := AudioStreamPlayer.new()
var spoken := false
var players: Array[AudioStreamPlayer] = []
var planted := [true, true, true, true]
var cooldown := [0.0, 0.0]
var rng := RandomNumberGenerator.new()


func _ready() -> void:
	rng.seed = 4193
	announcer.volume_db = -4
	add_child(announcer)
	for cue in Cue.size():
		var player := AudioStreamPlayer.new()
		player.stream = synth(cue, [0.52, 0.21, 0.15, 0.32][cue])
		player.max_polyphony = 3
		add_child(player)
		players.append(player)


func synth(cue: int, duration: float) -> AudioStreamWAV:
	var sound := AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = RATE
	var samples := PackedByteArray()
	var frames := roundi(RATE * duration)
	samples.resize(2 * frames)
	var filtered := 0.0
	for i in frames:
		var t := float(i) / RATE
		var phase := TAU * t
		var value := 0.0
		match cue:
			Cue.HIT:
				# Low thump, inharmonic plate resonances and a short rasp of sliding metal.
				var noise := rng.randf_range(-1, 1)
				filtered += 0.48 * (noise - filtered)
				var rasp := (noise - filtered) * (0.65 + 0.35 * sin(phase * 67))
				value = .85 * sin(phase * (137 - 190 * t)) * exp(-22 * t)
				value += .72 * sin(phase * 82.) * exp(-13. * t)
				value += (
					0.31 * sin(phase * 473) * exp(-11 * t) + 0.23 * sin(phase * 1193) * exp(-14 * t)
				)
				value += 0.17 * sin(phase * 2451) * exp(-20 * t) + 0.69 * rasp * exp(-9 * t)
				value = tanh(value * 1.6)
			Cue.STEP:
				filtered += 0.14 * (rng.randf_range(-1, 1) - filtered)
				value = (0.74 * sin(phase * (104 - 155 * t)) + filtered) * exp(-24 * t)
				value += 0.24 * sin(phase * 835) * exp(-48 * t)
				if t > 0.043:
					value += 0.18 * sin(TAU * 614 * (t - 0.043)) * exp(-50 * (t - 0.043))
			Cue.READY:
				value = (0.75 * sin(phase * 876) + 0.16 * sin(phase * 1752)) * exp(-15 * t)
			Cue.COUNT:
				value = (0.64 * sin(phase * 264) + 0.28 * sin(phase * 396)) * exp(-9 * t)
				value += 0.14 * sin(phase * 1056) * exp(-45 * t)
		var fade := smoothstep(0, 0.0015, t) * (1.0 - smoothstep(duration - 0.025, duration, t))
		samples.encode_s16(2 * i, roundi(clampf(value * fade, -1, 1) * 32767))
	sound.data = samples
	return sound


func play(cue: int, db: float, pitch := 1.0) -> void:
	var player := players[cue]
	player.volume_db = db
	player.pitch_scale = pitch
	played.emit(player.stream, db, pitch)
	player.play()


func announce(winner: int, names: Array) -> void:
	# Linux builds can report TTS support even when Speech Dispatcher is absent.
	if (
		winner >= 0
		and ProjectSettings.get_setting_with_override("audio/general/text_to_speech")
		and DisplayServer.has_feature(DisplayServer.FEATURE_TEXT_TO_SPEECH)
	):
		var voices := DisplayServer.tts_get_voices_for_language("ru")
		if not voices.is_empty():
			spoken = true
			DisplayServer.tts_speak(
				"Победитель. " + names[winner], voices[0], 76, 1.0, 1.0, 0, true
			)
			return
	announcer.stream = load(CALLS[2 if winner < 0 else winner])
	announcer.play()


func stop_announcement() -> void:
	announcer.stop()
	if spoken:
		DisplayServer.tts_stop()
		spoken = false


func _exit_tree() -> void:
	stop_announcement()


func reset() -> void:
	stop_announcement()
	for player in players:
		player.stop()
	planted.fill(true)
	cooldown.fill(0.0)


func impact(impulse: float, blocked: bool) -> void:
	var strength := smoothstep(1., 38., impulse)
	var pitch := lerpf(1.24, .98, strength) if blocked else lerpf(1.05, .72, strength)
	play(Cue.HIT, lerpf(-11., -3., strength), pitch * rng.randf_range(0.94, 1.06))


func footsteps(bots: Array, dt: float) -> void:
	for i in 2:
		var bot = bots[i]
		cooldown[i] -= dt
		for side in 2:
			var foot: RigidBody3D = bot.forward_foot if side == 0 else bot.rear_foot
			var index := 2 * i + side
			var down := foot.get_contact_count() > 0
			if (
				down
				and not planted[index]
				and cooldown[i] <= 0
				and bot.upright()
				and bot.feet.swing == (1 if side == 0 else -1)
			):
				var pitch := clampf(1.30 - foot.mass * 0.055, 0.80, 1.12)
				play(
					Cue.STEP,
					-20.0 + 3.0 * maxf(absf(bot.stride), absf(bot.sidestep)),
					pitch * rng.randf_range(0.94, 1.06)
				)
				cooldown[i] = 0.19
			planted[index] = down
