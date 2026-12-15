extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")

var choice: int
var initial: Dictionary
var capacity: Dictionary
var health: Dictionary
var remaining := B.REPAIR_POINTS


func _init(robot, equipped: int) -> void:
	choice = equipped
	initial = robot.hp.duplicate()
	capacity = robot.capacity.duplicate()
	health = initial.duplicate()


func repair(zone: StringName, delta: int) -> void:
	if initial.get(zone, 0) <= 0:
		return
	var change := clampi(
		delta, initial[zone] - health[zone], mini(remaining, capacity[zone] - health[zone])
	)
	health[zone] += change
	remaining -= change


func select_chip(index: int) -> void:
	if index >= 0 and index <= Loadout.CUSTOM:
		choice = index
