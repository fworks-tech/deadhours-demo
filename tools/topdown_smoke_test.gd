# topdown_smoke_test.gd
# Headless QA harness for the top-down mission layer. Builds a level, fires a
# melee and a ranged attack, kills an enemy, raises the alarm and walks into
# the exit zone, then asserts the mission counters. Exits nonzero on any
# failure so CI can catch gameplay regressions.
# Run with: godot --headless --path . res://tools/TopDownSmokeTest.tscn
extends Node

var _failed: bool = false

func _fail(msg: String) -> void:
	print("SMOKE: FAIL " + msg)
	_failed = true

func _check(cond: bool, msg: String) -> void:
	if not cond:
		_fail(msg)

func _ready() -> void:
	await get_tree().process_frame
	var packed: PackedScene = load("res://scenes/gameplay/TopDownMission.tscn")
	var mission = packed.instantiate()
	mission.debug_skip_briefing = true
	add_child(mission)
	await get_tree().process_frame
	await get_tree().process_frame

	var p = mission.player
	_check(mission.enemies.size() >= 9, "expected at least 9 enemies, got %d" % [mission.enemies.size()])
	if _failed:
		get_tree().quit(1)
		return
	_check(p.weapon_id != "", "player has no starting weapon")
	_check(p.alive, "player should start alive")
	print("SMOKE: enemies=", mission.enemies.size(), " start_weapon=", p.weapon_id, " alive=", p.alive)

	# melee kill
	var e = mission.enemies[0]
	p.global_position = e.global_position + Vector2(-34, 0)
	p.aim_dir = Vector2.RIGHT
	p._attack_cd = 0.0
	p._attack()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not e.alive, "melee target should die")
	_check(mission.kills >= 1, "kills should be >= 1 after melee, got %d" % [mission.kills])
	print("SMOKE: after melee kills=", mission.kills, " enemy_alive=", e.alive)

	# firearm kill
	var e2 = mission.enemies[8]
	p.global_position = e2.global_position + Vector2(-150, 0)
	p.set_weapon("pistol", 7)
	p.aim_dir = Vector2.RIGHT
	p._attack_cd = 0.0
	p._attack()
	await get_tree().process_frame
	await get_tree().process_frame
	_check(not e2.alive, "shot target should die")
	_check(mission.kills >= 2, "kills should be >= 2 after shot, got %d" % [mission.kills])
	print("SMOKE: after shot kills=", mission.kills, " ammo=", p.ammo, " enemy_alive=", e2.alive)

	# noise + alarm path
	mission.emit_noise(p.global_position, 900.0, p)
	await get_tree().process_frame
	_check(mission.alarm_raised, "alarm should raise on loud noise")
	print("SMOKE: alarm=", mission.alarm_raised)

	# exit
	p.global_position = mission.exit_zone.global_position
	await get_tree().create_timer(0.2).timeout
	_check(mission.mission_complete, "mission should complete at exit zone")
	print("SMOKE: complete=", mission.mission_complete, " kills=", mission.kills, " time=", mission._elapsed)

	if _failed:
		get_tree().quit(1)
		return

	mission.queue_free()
	packed = null
	await get_tree().create_timer(2.2).timeout
	await get_tree().process_frame
	print("SMOKE: OK")
	get_tree().quit(0)
