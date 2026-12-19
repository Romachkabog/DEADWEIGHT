extends RefCounted

const B = preload("res://scripts/BalanceConfig.gd")
const Loadout = preload("res://scripts/ChipLoadout.gd")

var initial_modules: Loadout.Rack
var modules: Loadout.Rack
var packed: Array
var original_heat: float
var cooling := 0
var choice: int
var initial: Dictionary
var capacity: Dictionary
var health: Dictionary
var faults: Dictionary
var initial_faults: Dictionary
var cpu_heat: float
var remaining := B.REPAIR_POINTS


func _init(robot, equipped: int, profile: Loadout = null) -> void:
	packed = profile.pack() if profile else [equipped]
	modules = robot.modules.copy()
	original_heat = robot.cpu_heat
	for i in modules.slots.size():
		if robot.hp[Loadout.Rack.zone_at(i)] <= 0:
			modules.put(i, Loadout.Rack.EMPTY)
	initial_modules = modules.copy()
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


func cool(delta: int) -> void:
	var change := clampi(
		delta, -cooling, mini(remaining, ceili(original_heat / B.CPU_REPAIR) - cooling)
	)
	cooling += change
	remaining -= change
	cpu_heat = maxf(0., original_heat - cooling * B.CPU_REPAIR)


func choices() -> Array:
	return packed.slice(0, modules.capacity())


func replace_modules(rack: Loadout.Rack) -> bool:
	if rack.capacity() > packed.size() or rack.changes(initial_modules) > B.MODULE_SWAPS:
		return false
	var valid := Loadout.Rack.decode(rack.slots, initial_modules.parts)
	if valid.slots != rack.slots:
		return false
	for i in rack.slots.size():
		if rack.slots[i] and health[Loadout.Rack.zone_at(i)] <= 0:
			return false
	modules = valid
	if choice not in choices():
		choice = packed[0]
	return true


func select_chip(index: int) -> void:
	if index in choices():
		choice = index
