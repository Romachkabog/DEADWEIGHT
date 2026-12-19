extends SubViewport

const Tape = preload("res://scripts/MatchTape.gd")
const Lens = preload("res://scripts/FightCamera.gd")
const Shell = preload("res://scripts/FighterShell.gd")
const Dock = preload("res://scripts/DockArena.gd")
const Stand = preload("res://scripts/ContactStand.gd")
var tape: Tape
var parts: Array[Node3D] = []
var camera := Camera3D.new()
var lens := Lens.new()
var dock: Dock
var ring_view := preload("res://scripts/RingView.gd").new()
var rear: Array[Node3D] = []
var spark_nodes: Array[MeshInstance3D] = []
var light: OmniLight3D
var clock: Label
var decision: Label
var status: Label
var points: Array[Label] = []
var last_round := -1
var opening_shot := Lens.TV


# Pure geometry. A separate world keeps the referee, live bodies and contact
# callbacks out of the replay and the player controls out of the video.
func build(stage, record: Tape) -> void:
	tape = record
	own_world_3d = true
	size = Vector2i(1100, 680)
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	camera.environment = stage.camera.environment
	add_child(camera)
	add_child(ring_view)
	for child in stage.get_children():
		if child is DirectionalLight3D:
			add_child(child.duplicate(0))
	if tape.dock:
		dock = Dock.new()
		add_child(dock)
	else:
		for mesh in stage.original:
			var copy: MeshInstance3D = mesh.duplicate(0)
			copy.show()
			add_child(copy)
			if mesh in stage.backdrop:
				rear.append(copy)
	for i in 2:
		var shell := Shell.new(i == 1)
		shell.kit = tape.kits[i]
		var links := {}
		for key in Tape.PARTS:
			var link := Node3D.new()
			add_child(link)
			parts.append(link)
			links[key] = link
		shell.chassis(links.Pelvis, links.Torso, links.Head)
		for side in ["L", "R"]:
			var r := int(side == "R")
			var sign_z := 2. * r - 1.
			shell.arm(links["Arm" + side], links["Fore" + side], sign_z, shell.kit.arm_width(r))
			var width := .107 + shell.kit.kg(Shell.Kit.LEG_L + r) * .0045
			shell.leg(
				links["Thigh" + side], links["Shin" + side], links["Foot" + side], sign_z, width
			)
	light = stage.flare.duplicate(0)
	add_child(light)
	for original in stage.sparks:
		var spark: MeshInstance3D = original.duplicate(0)
		spark_nodes.append(spark)
		add_child(spark)
	banner(Rect2(24, 22, 157, 31), "TASTE OF METAL", 14, Color("#6de9cd"))
	status = banner(Rect2(919, 22, 157, 31), "ПОВТОР", 14, Color.WHITE)
	decision = banner(Rect2(250, 86, 600, 46), "", 19, Color("#6de9cd"))
	decision.text = (
		(
			"НИЧЬЯ"
			if tape.winner < 0
			else "ПОБЕДА   /   " + str(tape.names[tape.winner]).left(14).to_upper()
		)
		+ "      •      "
		+ tape.verdict
	)
	clock = banner(Rect2(463, 22, 174, 42), "", 17, Color.WHITE)
	for i in 2:
		points.append(
			banner(Rect2(256 + 388 * i, 22, 200, 42), "", 16, Stand.GOLD if i == 0 else Stand.RED)
		)


func banner(rect: Rect2, title: String, px: int, ink: Color) -> Label:
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#08131fef")
	bg.set_corner_radius_all(6)
	var label := Label.new()
	label.add_theme_stylebox_override("normal", bg)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_font_size_override("font_size", px)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = title
	label.position = rect.position
	label.size = rect.size
	label.clip_text = true
	add_child(label)
	return label


func draw_frame(frame: float, dt: float, cut := false, hold := false) -> void:
	tape.pose(parts, frame)
	var info := tape.board[int(frame)]
	var count := tape.counts[int(frame)]
	var a := parts[0].position
	var b := parts[Tape.PARTS.size()].position
	if cut or last_round != int(info.x):
		last_round = int(info.x)
		lens.reset()
		lens.shot = opening_shot
		lens.focus = (a + b) * Vector3(.5, 0, .5)
		lens.angle = atan2(a.z - b.z, b.x - a.x)
		lens.zoom = clampf(.86 + a.distance_to(b) * .1, 1., 1.55)
	lens.frame(camera, a, b, dt, hold, true, count > 0, count in [-1, Tape.SAVE_STATUS])
	var sample := int(frame)
	var next := mini(sample + 1, tape.board.size() - 1)
	var blend := frame - sample if tape.board[next].x == info.x else 0.
	ring_view.display(tape.ring_frames[sample], tape.ring_frames[next], blend)
	ring_view.sightline(camera.position)
	if not dock:
		for mesh in rear:
			mesh.visible = camera.position.z > -2.06
	clock.text = "РАУНД %d    %02d:%02d" % [int(info.x) + 1, int(info.y) / 60, int(info.y) % 60]
	points[0].text = "%s    %d" % [str(tape.names[0]).left(12).to_upper(), int(info.z)]
	points[1].text = "%d    %s" % [int(info.w), str(tape.names[1]).left(12).to_upper()]
	status.text = "ПОВТОР"
	if count > 0:
		status.text = "НОКДАУН   %d / 10" % mini(10, count - 1)
	elif count == Tape.FALL_STATUS:
		status.text = "ПАДЕНИЕ"
	elif count == Tape.SAVE_STATUS:
		status.text = "ГОНГ · СПАСЕНИЕ"
	elif count == -1:
		status.text = "ГОНГ"
	elif count < 0:
		status.text = "ДО ГОНГА   %d" % (-count - 1)
	decision.visible = int(frame) == tape.board.size() - 1
	if decision.visible:
		status.text = "ФИНАЛ"
	var flash := 0.
	var impulse := 0.
	var point := Vector3.ZERO
	for i in range(tape.hits.size() - 1, -1, -1):
		var hit := tape.hits[i]
		if hit.at > frame:
			continue
		if hit.at >= tape.rounds[last_round]:
			flash = maxf(0., .45 - (frame - hit.at) / Tape.FPS)
			point = hit.point
			impulse = hit.power
		break
	light.position = point + Vector3(0, 0, .24)
	Stand.render_sparks(spark_nodes, light, point, impulse, flash)
