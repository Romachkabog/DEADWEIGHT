extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")

var choice: int
var initial: Dictionary
var capacity: Dictionary
var health: Dictionary
var faults: Dictionary
var initial_faults: Dictionary
var cpu_heat: float
var remaining := B.REPAIR_POINTS


func _init(robot, equipped: int) -> void:
	choice = equipped
	initial_faults = robot.faults.duplicate()
	faults = initial_faults.duplicate()
	cpu_heat = robot.cpu_heat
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


# Restart and HP repair are separate, reversible purchases.
func toggle_restart(zone: StringName) -> void:
	if not initial_faults.has(zone) or initial.get(zone, 0) <= 0:
		return
	if not faults.has(zone):
		faults[zone] = true
		remaining += B.RESTART_COST
	elif remaining >= B.RESTART_COST:
		faults.erase(zone)
		remaining -= B.RESTART_COST


func select_chip(index: int) -> void:
	if index >= 0 and index <= Loadout.CUSTOM:
		choice = index
