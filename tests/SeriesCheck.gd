# godot --headless --fixed-fps 120 --script tests/SeriesCheck.gd
extends SceneTree

const Profile = preload("res://scripts/ChipLoadout.gd")
const Hit = preload("res://scripts/GloveHit.gd")
const Plan = preload("res://scripts/CornerPlan.gd")
const Badge = preload("res://scripts/GearBadge.gd")
const Rig = Hit.Rig
const Rack = Profile.Rack
const Kit = Profile.Kit
const B = Rig.B
var failed := false
var ring
var a: Rig
var b: Rig


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)


func near(value: float, expected: float, label: String) -> void:
	check(is_equal_approx(value, expected), "%s got %f expected %f" % [label, value, expected])


func kit_for(index: int) -> Kit:
	var kit := Kit.new()
	kit.models.fill(index)
	return kit


func setup(model: int) -> void:
	ring.loadouts[0] = Profile.new()
	ring.loadouts[1] = Profile.new(2)
	ring.loadouts[0].kit = kit_for(model)
	ring.loadouts[1].kit = kit_for(2)
	ring.prepare()


func compatibility() -> void:
	var total := Rack.NAMES.size()
	check(
		(
			total == 27
			and total == Rack.MHZ.size()
			and total == Rack.INFO.size()
			and total == Badge.COLORS.size()
		),
		"Incomplete catalogue"
	)
	var specialists := {}
	for model in 6:
		var kit := kit_for(model)
		var rack := Rack.new(kit)
		check(rack.signature() == (Rack.RESERVE if model % 2 == 0 else Rack.TURBO), "Wrong family")
		for socket in 9:
			var part: int = Rack.PARTS[socket]
			check(Kit.zone_for(part) == Rack.zone_at(socket), "HP pool")
			var chosen := rack.special(socket)
			specialists[chosen] = true
			check(
				rack.options(socket).size() == 6 and rack.put(socket, chosen), "Missing specialist"
			)
			for id in range(Rack.COOLER, Rack.TURBO + 1):
				check(
					(
						rack.allows(socket, id)
						== (id == chosen or (socket == 0 and id == rack.signature()))
					),
					"Wrong model allowed"
				)
		check(Rack.decode(rack.slots, kit).slots == rack.slots, "Specialists failed round trip")
		if model % 2 == 0:
			var league := kit_for(model + 1)
			check(league.clock() - kit.clock() == 28, "Paired clock difference")
			near(league.heat_gain(0.), 19.2, "League down")
			near(kit.heat_gain(0.), 12.8, "Workshop down")
			for zone in Kit.DRIVES:
				for wear in [0., .5, .9]:
					near(
						league.failure_risk(zone, wear) / kit.failure_risk(zone, wear),
						13. / 7.,
						"Reliability by series"
					)
	check(specialists.size() == 15, "Missing classes")
	var mixed := kit_for(2)
	mixed.models[Kit.HEAD] = 3
	mixed.models[Kit.ARM_R] = 1
	mixed.models[Kit.FIST_L] = 5
	mixed.models[Kit.LEG_L] = 4
	mixed.models[Kit.FOOT_L] = 3
	var fitted := Rack.new(mixed)
	near(fitted.heat_gain(0.), 17.6, "Mixed reactor")
	near(fitted.failure_risk(&"ArmR", 0.), .0022, "Right drive")
	near(fitted.failure_risk(&"ArmL", 0.), .0018, "Left fist")
	near(fitted.failure_risk(&"LegL", 0.), .000495, "Left boot")
	near(fitted.failure_risk(&"LegR", 0.), .000385, "Unmodified right boot")
	check(
		fitted.put(2, Rack.DRILL) and fitted.put(3, Rack.CABLE) and fitted.put(6, Rack.PIVOT),
		"Mixed socket map"
	)
	check(not fitted.put(5, Rack.PIVOT) and not fitted.put(4, Rack.DRILL), "Cross-limb specialist")
	var forged := Rack.decode([Rack.RESERVE, Rack.CABLE, Rack.DRILL, 0, 0, 0, 0, 0, 0], mixed)
	check(forged.slots == [0, 0, Rack.DRILL, 0, 0, 0, 0, 0, 0], "Malformed specialist save")
	var legacy := [
		Rack.MEMORY,
		Rack.PATCH,
		Rack.DAMPER,
		Rack.PUSH,
		Rack.FUSE,
		Rack.STANCE,
		Rack.SPRING,
		Rack.PLATE,
		0
	]
	check(Rack.decode(legacy, mixed).slots == legacy, "Legacy common and drive modules")


func knockdowns() -> void:
	for grade in 3:
		for series in 2:
			setup(2 * grade + series)
			var limit := 6 if series else 8
			for i in limit:
				a.register_down()
				check(a.disabled == (i == limit - 1), "Clean CPU knockout boundary")
			b.hp.Head = b.capacity.Head / 2
			b.register_down()
			near(b.cpu_heat, 18.4, "Workshop heat with wear")


func signatures() -> void:
	setup(2)
	a.modules.put(0, Rack.RESERVE)
	a.live = true
	a.hp.ArmR = 1
	var rng := RandomNumberGenerator.new()
	var seed_value := 0
	while seed_value < 1000:
		rng.seed = seed_value
		if rng.randf() < a.failure_risk(&"ArmR"):
			break
		seed_value += 1
	a.wear_rng.seed = seed_value
	check(
		a.use_drive(&"ArmR", .2) and a.reserve_used and a.cpu_heat == 8. and a.failure_time < 0.,
		"Standby drive"
	)
	a.wear_rng.seed = seed_value
	check(not a.use_drive(&"ArmR"), "Second failure protected")
	setup(2)
	a.modules.put(0, Rack.RESERVE)
	check(a.reserve_ready(), "Reserve did not reset")
	a.live = true
	a.hp.ArmR = 1
	a.wear_rng.seed = seed_value
	a.cpu_heat = 90.
	check(not a.use_drive(&"ArmR") and not a.reserve_used, "Reserve above safe heat")
	setup(3)
	var slow = ring.Brain.new(552)
	slow.decide(a, b, 1. / 120.)
	a.modules.put(0, Rack.TURBO)
	var fast = ring.Brain.new(552)
	fast.decide(a, b, 1. / 120.)
	near(slow.reaction - fast.reaction, .03, "Acceleration")
	a.cpu_heat = 60.
	var hot = ring.Brain.new(552)
	hot.decide(a, b, 1. / 120.)
	near(hot.reaction, slow.reaction, "Heat cutoff")
	a.live = true
	a.cpu_heat = 58.
	a.begin_attack(false, false, "R", b.torso)
	check(a.attacking and a.cpu_heat == 60. and not a.turbo_active(), "Heat charged on attack")
	a.passive_tick(.5)
	check(a.turbo_active(), "Turbo stayed disabled after cooling")


func contact(block := false, kick := false) -> int:
	var hit := Hit.new()
	hit.zone = &"ArmL" if block else &"Torso"
	hit.striking_zone = &"LegR" if kick else &"ArmR"
	hit.blocked = block
	hit.kick = kick
	hit.source = a.get_node("ShinR" if kick else "ForeR")
	hit.receiver = b.get_node("ForeL") if block else b.torso
	hit.impulse = 40. / B.MATCH_DAMAGE_FACTOR
	a.connected = false
	hit.resolve(a, b)
	return hit.damage


func effects() -> void:
	setup(0)
	a.cpu_heat = 40.
	a.stamina = 70.
	for socket in 9:
		a.modules.put(socket, a.modules.special(socket))
	a.passive_tick(10.)
	near(a.cpu_heat, 35.2, "Radiator")
	a.stamina = 60.
	a.passive_tick(10.)
	near(a.cpu_heat, 33.4, "Stamina cutoff")
	near(a.dodge_cost(), .60 * B.DODGE_COST, "Light boots")
	near(a.burst_recovery(), .70 * B.PUSH_RECOVERY / a.step_rate, "Light legs")
	near(a.attack_cost("R"), .82 * a.kit.strike_cost(1), "Light arm")
	check(contact() == 40 and a.stamina == 65., "Light fist")
	contact(true)
	near(a.stamina, 65., "Blocked recovery")
	setup(2)
	for socket in 9:
		a.modules.put(socket, a.modules.special(socket))
	near(a.kick_cost(), .76 * B.KICK_COST, "Medium boots")
	near(a.leap_cost(), .76 * B.LEAP_COST, "Medium legs")
	check(contact() == 40 and b.stamina == 95., "Medium fist")
	setup(4)
	var head := a.shock_resistance(&"Head")
	var torso := a.shock_resistance(&"Torso")
	for socket in 9:
		a.modules.put(socket, a.modules.special(socket))
	near(a.shock_resistance(&"Head"), head * 1.18, "Liner")
	near(a.shock_resistance(&"Torso"), torso * 1.20, "Anchors")
	check(contact() == 46, "Heavy fist")
	check(contact(false, true) == 48, "Heavy leg pair")
	b.modules.put(0, Rack.READ)
	b.modules.put(1, Rack.PARRY)
	check(contact(true) == 6 and b.stamina == 87., "Heavy guard pressure and medium guard")
	check(contact(true, true) == 6 and b.stamina == 81., "Hand bonus leaked into kick")


func interface_check() -> void:
	setup(2)
	ring.open_garage()
	var g = ring.garage
	g.pick_slot(Kit.FIST_L)
	check(
		(
			g.options[4].button.tooltip_text.contains("Бур")
			and g.options[4].button.tooltip_text.contains("+15%")
		),
		"Missing weight preview"
	)
	g.pick_model(4)
	g.open_modules()
	var m = g.module_panel
	check(m.pick == 2 and m.choices()[0] == Rack.DRILL, "Garage focused wrong socket")
	m.catalogue[0].button.pressed.emit()
	m.select(1)
	m.catalogue[0].button.pressed.emit()
	m.select(0)
	m.catalogue[1].button.pressed.emit()
	m.confirm()
	g.pick_model(5)
	check(g.pair[0].modules.slots[2] == Rack.DRILL, "Series change removed valid specialist")
	g.pick_model(2)
	check(
		(
			g.status.text.contains("Бур")
			and g.pair[0].modules.slots.slice(0, 3) == [Rack.RESERVE, Rack.PARRY, 0]
		),
		"Invalidation spread across paired sockets"
	)
	g.pick_slot(Kit.HEAD)
	g.pick_model(3)
	check(
		g.pair[0].modules.slots[0] == 0 and g.rates[0].text.contains("17.6"),
		"Changed series retained standby"
	)
	g.open_modules()
	m.choose(1)
	m.confirm()
	g.accept_build(true)
	ring.editor.confirm()
	var saved := Profile.load_pair(ring.save_path)
	check(
		saved[0].modules.slots.slice(0, 3) == [Rack.TURBO, Rack.PARRY, 0] and saved[0].cpu() == 128,
		"Saved incompatible pack"
	)
	ring.start_bout(914)
	check(
		a.modules.slots[0] == Rack.TURBO and a.modules.parts.models == a.kit.models,
		"Rack not bound to actual fighter"
	)
	var plan := Plan.new(a, 0, ring.profiles[0])
	var impostor := Rack.new(kit_for(2))
	impostor.put(0, Rack.RESERVE)
	impostor.put(1, Rack.PARRY)
	check(not plan.replace_modules(impostor), "Corner accepted foreign series")
	ring.judge.phase = ring.Phase.CORNER
	ring.judge.corner_left = 30.
	ring.judge.records.append({"points": [1, 0], "hits": [1, 0]})
	a.cpu_heat = 83.
	ring.corner.open(ring.bots, ring.installed, ring.profiles, ring.judge)
	var board = ring.corner.boards[0]
	check(board.forecast.text.contains("нокаута"), "Missing danger forecast")
	board.cpu.pressed.emit()
	check(not board.forecast.text.contains("нокаута"), "Repair did not update forecast")
	ring.corner.open_modules(0)
	m = ring.corner.module_panel
	m.remove_module.pressed.emit()
	m.confirm()
	ring.advance_round()
	check(
		a.modules.slots[0] == Rack.EMPTY and ring.loadouts[0].modules.slots[0] == Rack.TURBO,
		"Corner persisted into garage"
	)


func run() -> void:
	compatibility()
	ring = load("res://scenes/Sparring.tscn").instantiate()
	ring.save_path = "user://series_check_%d.json" % Time.get_ticks_usec()
	root.add_child(ring)
	await physics_frame
	a = ring.rig
	b = ring.rival
	knockdowns()
	signatures()
	effects()
	interface_check()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ring.save_path))
	if not failed:
		print(
			"Series, mixed drives, 15 specialists, two signatures, hits, guards, garage and corner passed"
		)
	quit(1 if failed else 0)
