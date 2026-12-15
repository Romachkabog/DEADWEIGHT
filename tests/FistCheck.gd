extends SceneTree

const Rig = preload("res://scripts/ActiveRig.gd")
var failed := false


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, message: String) -> void:
	if not ok:
		failed = true
		push_error(message)


# Use actual vertices. The bounding box of a rotated primitive overestimates
# the extent of an octagonal pad.
func bounds(group: Node3D, frame: Node3D) -> AABB:
	var result := AABB()
	var first := true
	var inverse := frame.global_transform.affine_inverse()
	for item in group.find_children("*", "MeshInstance3D", true, false):
		var local: Transform3D = inverse * item.global_transform
		for vertex in item.mesh.get_faces():
			var point: Vector3 = local * vertex
			if first:
				result = AABB(point, Vector3.ZERO)
				first = false
			result = result.expand(point)
	check(not first, "Missing mesh on %s" % group.name)
	return result


func inspect(hand: Node3D, side: int, label: String) -> void:
	var palm: Node3D = hand.get_node("Fist")
	var shape: CollisionShape3D = hand.get_node("Glove")
	var half: Vector3 = shape.shape.size * .5
	var envelope := AABB(-half, half * 2.)
	var actual := bounds(palm, shape)
	check(envelope.grow(.0001).encloses(actual), label + " outside collider")
	check(
		actual.size.x > .95 * envelope.size.x and actual.size.z > .95 * envelope.size.z,
		label + " invisible contact surface"
	)
	var thumb := bounds(palm.get_node("Thumb"), palm)
	check(thumb.get_center().z * side < -.12 and thumb.end.x > .46, label + " thumb on wrong side")
	var previous: Array[AABB] = [thumb]
	for i in 4:
		var finger := palm.get_node("Finger%d" % i)
		var box := bounds(finger, palm)
		check(box.end.x >= .48 and box.end.y < 0., label + " buried finger")
		for other in previous:
			check(not other.intersects(box), label + " intersecting digits")
		previous.append(box)
		var pad := bounds(finger.get_node("Knuckle"), shape)
		var gap := pad.position.y + half.y
		check(absf(gap) < (.007 if i == 3 else .0001), label + " knuckle plane mismatch")


func run() -> void:
	var bot := Rig.new()
	bot.dueling = true
	root.add_child(bot)
	for model in 6:
		var kit := Rig.Kit.new()
		kit.models.fill(model)
		bot.reset(false, {}, kit)
		inspect(bot.get_node("ForeL"), -1, "%d L" % model)
		inspect(bot.get_node("ForeR"), 1, "%d R" % model)
	print("Checked 12 glove envelopes, mirrored thumbs and 48 knuckles")
	quit(1 if failed else 0)
