# godot --headless --fixed-fps 120 --script tests/DriveCheck.gd
extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
const Hit = preload("res://scripts/GloveHit.gd")
var stage
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failed = true


func prepare_pair(profile: int, distance: float) -> void:
	for loadout in stage.loadouts:
		var kit := Rig.Kit.new()
		kit.models.fill(profile)
		loadout.kit = kit
	stage.prepare()
	stage.rig.position.x = -distance * .5
	stage.rival.position.x = distance * .5
	for i in 65:
		await physics_frame


# This low shot brushes the pelvis before reaching the leg. Observe the
# solver contacts independently so the check also catches a premature hit.
func check_brush() -> void:
	await prepare_pair(0, .94)
	var a: Rig = stage.rig
	var b: Rig = stage.rival
	a.begin_attack(false, true, "L", b.get_node("ThighR"), Rig.Punch.STRAIGHT)
	var hand: RigidBody3D = a.get_node("ForeL")
	var hit := Hit.new()
	var brushed := false
	for tick in 155:
		await physics_frame
		if not a.can_hit():
			continue
		var state := PhysicsServer3D.body_get_direct_state(hand.get_rid())
		var strength := 0.
		for i in state.get_contact_count():
			if state.get_contact_collider_object(i) not in [b.torso, b.pelvis]:
				continue
			var shape := hand.shape_find_owner(state.get_contact_local_shape(i))
			if hand.shape_owner_get_owner(shape).name == &"Glove":
				strength += absf(
					state.get_contact_impulse(i).dot(state.get_contact_local_normal(i))
				)
		if hit.sample(a, b):
			check(
				brushed and hit.zone in [&"LegR", &"LegL"], "Glancing contact consumed the low shot"
			)
			return
		if strength >= Rig.B.MIN_IMPULSE and strength < Rig.B.MIN_HAND_CONTACT:
			brushed = true
	push_error("No follow-up contact after the brush")
	failed = true


func run() -> void:
	stage = load("res://scenes/Sparring.tscn").instantiate()
	stage.save_path = "user://drive_%d.json" % OS.get_process_id()
	root.add_child(stage)
	stage.set_process(false)
	for kind in [Rig.Punch.STRAIGHT, Rig.Punch.UPPERCUT]:
		var strikes := 0
		var delivered := 0.
		var recoil := 0.
		for profile in [2, 0, 4]:
			for distance in [.94, 1.02]:
				for side in ["R", "L"]:
					await prepare_pair(profile, distance)
					var a: Rig = stage.rig
					var b: Rig = stage.rival
					a.begin_attack(false, false, side, b.torso, kind)
					var hit := Hit.new()
					var at := -1
					var origin := b.torso.global_position.x
					var reach := 0.
					for tick in 155:
						await physics_frame
						if a.can_hit() and hit.sample(a, b):
							hit.resolve(a, b)
							at = tick
							reach = a.extension
							check(hit.contact_impulse >= Rig.B.MIN_HAND_CONTACT, "Brush scored")
							if hit.zone == &"Torso":
								strikes += 1
							delivered += hit.impulse
						if at >= 0 and tick == at + 10:
							check(
								not a.can_hit() and a.extension >= reach - .025,
								"Reopened hit window or snapped back"
							)
							check(
								a.shoulder_drive > .35 and a.hip_drive > .35,
								"Missing body drive after contact"
							)
						if at >= 0 and tick == at + 22:
							recoil += b.torso.global_position.x - origin
							break
		print(
			(
				"Body shot %d / targets %d of 12 / impulse %.2f N s / chest travel %.2f cm"
				% [kind, strikes, delivered / 12., 100. * recoil / 12.]
			)
		)
		check(strikes >= 10, "Unreliable body shots")
		if kind == Rig.Punch.STRAIGHT:
			check(
				delivered / 12. > 37. and recoil / 12. > .11, "Lost straight punch follow-through"
			)
		else:
			check(delivered / 12. > 32. and recoil / 12. > .08, "Lost rising punch follow-through")
	await check_brush()
	quit(1 if failed else 0)
