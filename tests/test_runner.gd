# Headless test runner, loaded through TestRunner.tscn so autoload globals
# resolve. Godot's exit code ignores script errors, so failures are counted
# here and passed to quit() explicitly.
# These fixtures write real user:// saves. Set DEADHOURS_TEST_USER_DATA and
# redirect the platform user-data root before launch; the runner refuses to
# continue unless OS.get_user_data_dir() is inside that root.
# Linux: DEADHOURS_TEST_USER_DATA=/tmp/deadhours-test-data XDG_DATA_HOME=/tmp/deadhours-test-data godot --headless --path . res://tests/TestRunner.tscn
# macOS: DEADHOURS_TEST_USER_DATA=/tmp/deadhours-test-data HOME=/tmp/deadhours-test-data godot --headless --path . res://tests/TestRunner.tscn
# Windows PowerShell: $env:DEADHOURS_TEST_USER_DATA="$env:TEMP\deadhours-test-data"; $env:APPDATA=$env:DEADHOURS_TEST_USER_DATA; godot --headless --path . res://tests/TestRunner.tscn
extends Node

var passed := 0
var failed := 0

func _ready() -> void:
	if not _test_user_data_is_isolated():
		push_error("Refusing to run save fixtures without an isolated user-data root; see tests/test_runner.gd")
		get_tree().quit(1)
		return
	for test_name in [
		"test_story_validator",
		"test_validator_fallback_entry_fixture",
		"test_declared_start",
		"test_wasd_input_bindings",
		"test_user_data_guard_rejects_roots",
		"test_story_tools_declared_entry",
		"test_story_path_counts_are_path_dependent",
		"test_cyclic_path_count_skips_unreachable_nodes",
		"test_story_path_counts_are_linear_for_dags",
		"test_save_roundtrip_and_backup",
		"test_v1_migration",
		"test_v1_chapter_zero_migration",
		"test_slot_bounds",
		"test_numeric_field_types",
		"test_fractional_save_version_uses_backup",
		"test_omitted_numeric_defaults",
		"test_flags_merge_and_types",
		"test_endings_merge",
		"test_checkpoint_sync",
		"test_checkpoint_index_rebuild",
		"test_save_nested_checkpoint_validation",
		"test_normal_mission_does_not_queue",
		"test_restored_ending_fallback",
		"test_normal_ending_waits_for_fallback_dialogue",
		"test_ending_scene_completion_opens_results",
		"test_typewriter_accumulator_reset",
		"test_topdown_painted_sprite_hides_figure",
		"test_enemy_cone_retains_clipped_geometry",
		"test_topdown_decal_caps",
		"test_choice_requires_rechecked",
		"test_dialogue_operator_requirements",
		"test_rejected_choice_overlay",
		"test_choice_timer_starts_before_overlay_signal",
		"test_no_eligible_choices_offers_recovery",
		"test_unavailable_choice_ui_offers_menu_recovery",
		"test_resumed_mission_queued",
	]:
		var result: Variant = await call(test_name) if test_name == "test_topdown_decal_caps" else call(test_name)
		if result != true:
			failed += 1
			push_error("FAIL %s: did not finish (runtime error?)" % test_name)
	print("Results: %d passed, %d failed" % [passed, failed])
	get_tree().quit(1 if failed > 0 else 0)

func _test_user_data_is_isolated() -> bool:
	return _user_data_is_inside(OS.get_user_data_dir(), OS.get_environment("DEADHOURS_TEST_USER_DATA"), OS.get_name())

static func _user_data_is_inside(user_dir: String, root: String, platform: String) -> bool:
	var normalized_root := root.replace("\\", "/").simplify_path().trim_suffix("/")
	if normalized_root.is_empty():
		return false
	if platform == "Windows" and normalized_root.length() == 2 and normalized_root[1] == ":":
		return false
	var normalized_user := user_dir.replace("\\", "/").simplify_path().trim_suffix("/")
	if platform == "Windows":
		normalized_root = normalized_root.to_lower()
		normalized_user = normalized_user.to_lower()
	return normalized_user == normalized_root or normalized_user.begins_with(normalized_root + "/")

func test_user_data_guard_rejects_roots() -> bool:
	check(not _user_data_is_inside("C:/Users/player/AppData", "C:/", "Windows"),
		"Windows drive root is not an approved test directory")
	check(not _user_data_is_inside("C:/Users/player/AppData", "C:", "Windows"),
		"Windows drive-only root is not an approved test directory")
	check(not _user_data_is_inside("/home/player/saves", "/", "Linux"),
		"filesystem root is not an approved test directory")
	check(_user_data_is_inside("C:/Temp/deadhours-test-data/Godot/app_userdata/Dead Hours",
		"C:/Temp/deadhours-test-data", "Windows"),
		"Windows test subdirectory is accepted")
	return true

func check(condition: bool, label: String) -> void:
	if condition:
		passed += 1
	else:
		failed += 1
		push_error("FAIL " + label)

func test_wasd_input_bindings() -> bool:
	var bindings := {
		KEY_W: "move_up",
		KEY_A: "move_left",
		KEY_S: "move_down",
		KEY_D: "move_right",
	}
	for key in bindings:
		var action: String = bindings[key]
		var has_wasd := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and event.physical_keycode == key and event.keycode == 0:
				has_wasd = true
				break
		check(has_wasd, "%s has a physical WASD binding" % action)
	return true

func _story_dialogue_fixture() -> Dictionary:
	var lines: Array = StoryManager.find_checkpoint("ch1_start").get("dialogue", [])
	return lines[0].duplicate(true) if not lines.is_empty() else {}

func test_story_validator() -> bool:
	var script: GDScript = load("res://addons/story_validator/StoryValidator.gd")
	var result: Dictionary = script.validate_story()
	check((result.get("errors", []) as Array).is_empty(), "story validator reports no errors")
	return true

func test_validator_fallback_entry_fixture() -> bool:
	var script: GDScript = load("res://addons/story_validator/StoryValidator.gd")
	# Pass 1 discards a checkpoint whose value is not an object; the fallback
	# entry must not resurrect it.
	var discarded := {"1": {"checkpoints": {"bad": null}}}
	check(script._fallback_entry_id(discarded, {}) == "",
		"validator rejects a fallback entry Pass 1 discarded")
	var collected := {"1": {"checkpoints": {"good": {}}}}
	check(script._fallback_entry_id(collected, {"good": {}}) == "",
		"validator rejects an empty fallback checkpoint")
	var usable := {"1": {"checkpoints": {"good": {"type": "cutscene"}}}}
	check(script._fallback_entry_id(usable, {"good": {"type": "cutscene"}}) == "good",
		"validator still selects a nonempty collected first checkpoint")
	return true

func test_declared_start() -> bool:
	StoryManager.load_story_data()
	check(StoryManager.get_entry_checkpoint_id() == "ch1_start", "declared start_checkpoint is used")
	# Make the fallback differ from the declared start so the test fails if the
	# declaration is ignored.
	StoryManager.story_data = {"start_checkpoint": "ch1_start", "chapters": {"1": {"checkpoints": {
		"wrong_start": {},
		"ch1_start": {"id": "ch1_start"},
	}}}}
	check(StoryManager.get_entry_checkpoint_id() == "ch1_start", "declared start beats first checkpoint")
	StoryManager.load_story_data()
	return true

func test_story_tools_declared_entry() -> bool:
	var story := {"start_checkpoint": "ch1_live", "chapters": {"1": {"checkpoints": {
		"ch1_unused": {},
		"ch1_live": {"next": "ch1_next"},
		"ch1_next": {},
	}}}}
	check(StoryTools.get_orphan_checkpoints("", story) == ["ch1_unused"],
		"default reachability starts at the declared runtime entry")
	check(not "ch1_unused" in StoryTools.get_orphan_checkpoints("ch1_unused", story),
		"explicit reachability start is preserved")
	check(StoryTools.get_reachable_checkpoints("", {"chapters": {"1": null}}).is_empty(),
		"invalid lowest chapter does not break reachability")
	check(StoryTools.get_reachable_checkpoints("", {"chapters": {"1": {"checkpoints": null}}}).is_empty(),
		"invalid checkpoint collection does not break reachability")
	var empty_declared := {"start_checkpoint": "empty", "chapters": {"1": {"checkpoints": {
		"fallback": {"type": "cutscene"}, "empty": {},
	}}}}
	check(StoryTools.get_orphan_checkpoints("", empty_declared) == ["empty"],
		"empty declared checkpoint falls back to the chapter entry")
	check(StoryTools.get_reachable_checkpoints("", {"chapters": {"1": {"checkpoints": {
		"empty": {}, "later": {"next": "target"}, "target": {},
	}}}}).is_empty(),
		"empty fallback checkpoint is not used as a reachability entry")
	return true

func test_story_path_counts_are_path_dependent() -> bool:
	var first_graph := {"chapters": {"1": {"checkpoints": {
		"S": {"choices": [{"next": "A"}, {"next": "B"}]},
		"A": {"choices": [{"next": "B"}, {"next": "T"}]},
		"B": {"next": "A"},
		"T": {"type": "end"},
	}}}}
	check(StoryTools.count_paths_to_ending("T", "S", first_graph) == 2,
		"path count excludes a cycle reached through one ancestor")
	var second_graph := {"chapters": {"1": {"checkpoints": {
		"S": {"choices": [{"next": "A"}, {"next": "B"}]},
		"A": {"choices": [{"next": "B"}, {"next": "T"}]},
		"B": {"choices": [{"next": "A"}, {"next": "T"}]},
		"T": {"type": "end"},
	}}}}
	check(StoryTools.count_paths_to_ending("T", "S", second_graph) == 4,
		"path count does not reuse counts from a different ancestor path")
	return true

func test_cyclic_path_count_skips_unreachable_nodes() -> bool:
	var graph := {"chapters": {"1": {"checkpoints": {
		"S": {"choices": [{"next": "A"}, {"next": "T"}, {"next": "dead"}]},
		"A": {"choices": [{"next": "S"}, {"next": "T"}]},
		"T": {"type": "end"},
		"dead": null,
	}}}}
	check(StoryTools.count_paths_to_ending("T", "S", graph) == 2,
		"cyclic path count skips branches that cannot reach the target")
	return true

func test_story_path_counts_are_linear_for_dags() -> bool:
	var checkpoints := {"T": {"type": "end"}}
	checkpoints["S"] = {"choices": [{"next": "L0_A"}, {"next": "L0_B"}]}
	for layer in range(25):
		for branch in ["A", "B"]:
			var id := "L%d_%s" % [layer, branch]
			if layer == 24:
				checkpoints[id] = {"next": "T"}
			else:
				checkpoints[id] = {"choices": [
					{"next": "L%d_A" % (layer + 1)},
					{"next": "L%d_B" % (layer + 1)},
				]}
	checkpoints["dead_a"] = {"next": "dead_b"}
	checkpoints["dead_b"] = {"next": "dead_a"}
	checkpoints["S"]["choices"].append({"next": "dead_a"})
	checkpoints["T"]["next"] = "S"
	checkpoints["bad"] = null
	var story := {"chapters": {"1": {"checkpoints": checkpoints}}}
	check(StoryTools.count_paths_to_ending("T", "S", story) == (1 << 25),
		"branching DAG path count uses checkpoint memoization")
	return true

func test_save_roundtrip_and_backup() -> bool:
	SaveManager.delete_save(2)
	GameManager.current_chapter = 1
	GameManager.current_checkpoint = "ch1_start"
	StoryManager.current_checkpoint_id = "ch1_start"
	GameManager.play_time = 12.0
	FlagsManager.reset_all_flags()
	FlagsManager.set_flag("trust_elena", 7)
	SaveManager.save_game(2)

	FlagsManager.set_flag("trust_elena", 8)
	SaveManager.save_game(2)
	var path := "user://saves/save_slot_2.json"
	check(FileAccess.file_exists(path + ".bak"), "backup written on second save")

	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string("{\"version\": 2, \"sta")
	f.close()
	check(SaveManager.load_game(2), "truncated primary falls back to backup")
	check(not StoryManager.current_checkpoint.is_empty(), "loaded save restores checkpoint data")
	check(FlagsManager.get_flag("trust_elena") == 7, "backup state restored")
	# A crash between the two renames leaves only .bak; the slot must stay usable.
	DirAccess.remove_absolute(path)
	check(SaveManager.has_save(2), "backup-only slot is discoverable")
	check(SaveManager.load_game(2), "backup-only slot loads")
	SaveManager.delete_save(2)
	check(not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"), "delete removes save and backup")
	return true

func test_v1_migration() -> bool:
	SaveManager.delete_save(3)
	var path := "user://saves/save_slot_3.json"
	var v1 := {
		"version": 1,
		"timestamp": 1.0,
		"play_time": 5.0,
		"chapter": 1,
		"story": {"current_checkpoint_id": "ch1_start", "current_chapter": 1, "story_path_history": []},
		"flags": {"trust_elena": 6},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(v1))
	f.close()
	check(SaveManager.load_game(3), "v1 save loads after migration")
	check(GameManager.current_checkpoint == "ch1_start", "v1 checkpoint migrated")
	check(GameManager.current_chapter == 1, "v1 chapter preserved")
	check(FlagsManager.get_flag("trust_elena") == 6, "v1 flags preserved")
	SaveManager.delete_save(3)
	return true

func test_v1_chapter_zero_migration() -> bool:
	SaveManager.delete_save(3)
	var path := "user://saves/save_slot_3.json"
	# The v1 writer stored GameManager.current_chapter, which stayed at 0
	# because only StoryManager's chapter was updated on checkpoint entry.
	var v1 := {
		"version": 1,
		"timestamp": 1.0,
		"play_time": 5.0,
		"chapter": 0,
		"story": {"current_checkpoint_id": "ch1_start", "current_chapter": 2, "story_path_history": []},
		"flags": {},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(v1))
	f.close()
	check(SaveManager.load_game(3), "v1 save with chapter 0 loads after migration")
	check(GameManager.current_chapter == 2, "v1 chapter 0 recovered from the story chapter")
	check(SaveManager.get_save_info(3).get("chapter", 0) == 2, "save info shows the repaired chapter")
	SaveManager.delete_save(3)
	GameManager.current_chapter = 1
	return true

func test_slot_bounds() -> bool:
	SaveManager.save_game(-1)
	SaveManager.save_game(99)
	check(not FileAccess.file_exists("user://saves/save_slot_-1.json"), "negative slot rejected")
	check(not FileAccess.file_exists("user://saves/save_slot_99.json"), "out-of-range slot rejected")
	check(not SaveManager.load_game(99), "out-of-range load rejected")
	var bad := FileAccess.open("user://saves/save_slot_1.json", FileAccess.WRITE)
	bad.store_string("{\"version\":-1000000000,\"story\":{},\"flags\":{}}")
	bad.close()
	check(not SaveManager.load_game(1), "unsupported low version rejected")
	SaveManager.delete_save(1)
	return true

func test_numeric_field_types() -> bool:
	SaveManager.delete_save(2)
	GameManager.current_chapter = 1
	GameManager.current_checkpoint = "ch1_start"
	StoryManager.current_checkpoint_id = "ch1_start"
	SaveManager.save_game(2)
	SaveManager.save_game(2)  # the first good save becomes .bak
	var path := "user://saves/save_slot_2.json"
	for bad_field in ["chapter", "play_time"]:
		var bad := {
			"version": 2, "chapter": 1, "play_time": 1.0,
			"checkpoint": "ch1_start",
			"story": {"current_checkpoint_id": "ch1_start", "current_chapter": 1},
			"flags": {},
		}
		bad[bad_field] = {}
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(bad))
		f.close()
		check(not SaveManager._validate_save(bad), bad_field + " with a bad type is rejected")
		check(SaveManager.load_game(2), "bad " + bad_field + " falls back to the backup")
	SaveManager.delete_save(2)
	return true

func test_fractional_save_version_uses_backup() -> bool:
	SaveManager.delete_save(3)
	FlagsManager.reset_all_flags()
	FlagsManager.set_flag("trust_elena", 6)
	SaveManager.save_game(3)
	FlagsManager.set_flag("trust_elena", 7)
	SaveManager.save_game(3)
	var path := "user://saves/save_slot_3.json"
	var data := SaveManager._read_save(path)
	data["version"] = 2.9
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	check(SaveManager.load_game(3), "fractional primary version falls back to a valid backup")
	check(FlagsManager.get_flag("trust_elena") == 6, "fractional primary cannot replace the backup state")
	SaveManager.delete_save(3)
	FlagsManager.reset_all_flags()
	return true

func test_omitted_numeric_defaults() -> bool:
	SaveManager.delete_save(3)
	var path := "user://saves/save_slot_3.json"
	var data := {
		"version": 2, "checkpoint": "ch1_start",
		"story": {"current_checkpoint_id": "ch1_start", "current_chapter": 1},
		"flags": {},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	check(SaveManager.load_game(3), "omitted chapter/play_time still load")
	check(GameManager.current_chapter == 1 and GameManager.play_time == 0.0, "omitted numeric fields use defaults")
	SaveManager.delete_save(3)
	return true

func test_flags_merge_and_types() -> bool:
	FlagsManager.reset_all_flags()
	FlagsManager.load_flags({
		"trust_elena": 4.0,
		"has_key": true,
		"met_elena": "yes",
		"unknown_flag": 9,
	})
	check(FlagsManager.get_flag("trust_elena") == 4, "JSON float value restored")
	check(typeof(FlagsManager.get_flag("trust_elena")) == TYPE_INT, "JSON float coerced to int flag")
	check(FlagsManager.get_flag("has_key") == true, "bool flag loaded")
	check(FlagsManager.get_flag("supplies") == 3, "missing flag keeps its default")
	check(not FlagsManager.has_flag("unknown_flag"), "unknown flag ignored")
	check(FlagsManager.get_flag("met_elena") == false, "wrong type ignored")
	return true

func test_endings_merge() -> bool:
	FlagsManager._flags["endings_seen"] = []
	FlagsManager.unlock_ending("ending_hero")
	FlagsManager.load_flags({"endings_seen": ["ending_survivor", "ending_hero"]})
	var endings: Array = FlagsManager.get_unlocked_endings()
	check(endings.size() == 2, "saved endings merge without duplicates")
	check("ending_hero" in endings and "ending_survivor" in endings,
		"current and saved endings are both preserved")
	FlagsManager._flags["endings_seen"] = []
	FlagsManager.load_flags({"endings_seen": ["ending_cure"]})
	check(FlagsManager.get_unlocked_endings() == ["ending_cure"],
		"saved endings load into an empty collection")
	return true

func test_checkpoint_sync() -> bool:
	StoryManager.story_data = {"chapters": {"1": {"checkpoints": {
		"probe_a": {"id": "probe_a", "chapter": 1, "type": "cutscene"},
		"probe_b": {"id": "probe_b", "chapter": 1, "type": "cutscene"},
	}}}}
	StoryManager.enter_checkpoint("probe_a")
	check(GameManager.current_checkpoint == "probe_a", "GameManager checkpoint follows StoryManager")
	check(GameManager.current_chapter == 1, "GameManager chapter follows StoryManager")
	StoryManager.load_story_data()
	return true

func test_checkpoint_index_rebuild() -> bool:
	StoryManager.story_data = {"chapters": {"1": {"checkpoints": {
		"old_probe": {"id": "old_probe"},
	}}}}
	check(not StoryManager.find_checkpoint("old_probe").is_empty(), "first dataset is indexed")
	StoryManager.story_data = {"chapters": {"1": {"checkpoints": {
		"new_probe": {"id": "new_probe"},
	}}}}
	check(StoryManager.find_checkpoint("old_probe").is_empty(), "replaced dataset drops stale index entries")
	check(not StoryManager.find_checkpoint("new_probe").is_empty(), "replaced dataset indexes new entries")
	StoryManager.load_story_data()
	return true

func test_save_nested_checkpoint_validation() -> bool:
	var bad := {
		"version": 2, "checkpoint": "ch1_start",
		"story": {"current_checkpoint_id": "missing_checkpoint", "current_chapter": 1},
		"flags": {},
	}
	check(not SaveManager._validate_save(bad), "unresolved restored checkpoint is rejected")
	var legacy := {
		"version": 2, "checkpoint": "stale_metadata",
		"story": {"current_checkpoint_id": "ch1_start", "current_chapter": 1},
		"flags": {},
	}
	check(SaveManager._validate_save(legacy), "valid nested checkpoint survives stale outer metadata")
	return true

func test_normal_mission_does_not_queue() -> bool:
	var scene: Node = load("res://scenes/core/GameScene.tscn").instantiate()
	StoryManager.current_checkpoint = {"type": "mission", "scene": "res://scenes/gameplay/TopDownMission.tscn"}
	SceneManager._is_transitioning = true
	SceneManager._pending_scene = ""
	scene._on_checkpoint_entered("probe_mission")
	check(SceneManager._pending_scene.is_empty(), "normal mission entry leaves scene transition to StoryManager")
	scene.free()
	StoryManager.current_checkpoint = {}
	SceneManager._pending_scene = ""
	SceneManager._is_transitioning = false
	return true

func test_restored_ending_fallback() -> bool:
	var scene: Node = load("res://scenes/core/GameScene.tscn").instantiate()
	var content_layer := Node2D.new()
	add_child(content_layer)
	scene._content_layer = content_layer
	StoryManager.current_checkpoint = {
		"type": "end", "end_type": "good", "scene": "res://scenes/missing.tscn",
		"ending_title": "Restored Dawn", "narration": "Restored ending narration.",
		"dialogue": [_story_dialogue_fixture()],
	}
	StoryManager.last_ending_type = "bad"
	StoryManager.last_ending_title = "Stale title"
	StoryManager.last_ending_narration = "Stale narration."
	var saves := {"count": 0}
	var on_saved := func(_slot): saves["count"] += 1
	SaveManager.game_saved.connect(on_saved)
	SceneManager._is_transitioning = true
	SceneManager._pending_scene = ""
	scene._restore_checkpoint("probe_ending")
	check(scene._restored_ending_dialogue, "restored ending waits for fallback dialogue")
	check(SceneManager._pending_scene.is_empty(), "restored ending does not skip ahead to results")
	var dialogue: Node = scene._current_content
	check(dialogue != null and dialogue.is_active(), "fallback dialogue instance is active")
	dialogue.advance()
	dialogue.advance()
	check(SceneManager._pending_scene == "res://scenes/ui/GameOverScreen.tscn",
		"restored ending opens GameOverScreen after fallback dialogue")
	check(StoryManager.last_ending_type == "good", "restored ending type reaches the results screen")
	check(StoryManager.last_ending_title == "Restored Dawn", "restored ending title replaces stale metadata")
	check(StoryManager.last_ending_narration == "Restored ending narration.",
		"restored ending narration replaces stale metadata")
	check(saves["count"] == 0, "restored ending does not overwrite slot 0")
	if SaveManager.game_saved.is_connected(on_saved):
		SaveManager.game_saved.disconnect(on_saved)
	scene.free()
	content_layer.queue_free()
	StoryManager.current_checkpoint = {}
	SceneManager._pending_scene = ""
	SceneManager._is_transitioning = false
	return true

func test_normal_ending_waits_for_fallback_dialogue() -> bool:
	var scene: Node = load("res://scenes/core/GameScene.tscn").instantiate()
	var content_layer := Node2D.new()
	add_child(content_layer)
	scene._content_layer = content_layer
	var checkpoint := {
		"id": "probe_ending", "chapter": 1, "type": "end", "end_type": "good",
		"scene": "res://scenes/missing.tscn", "dialogue": [_story_dialogue_fixture()],
	}
	StoryManager.story_data = {"chapters": {"1": {"checkpoints": {"probe_ending": checkpoint}}}}
	SceneManager._current_scene_path = StoryManager.GAME_SCENE_PATH
	SceneManager._is_transitioning = true
	SceneManager._pending_scene = ""
	var saves := {"count": 0}
	var on_saved := func(_slot): saves["count"] += 1
	SaveManager.game_saved.connect(on_saved)
	StoryManager.checkpoint_entered.connect(scene._on_checkpoint_entered)
	StoryManager.enter_checkpoint("probe_ending")
	check(SceneManager._pending_scene.is_empty(), "normal fallback ending waits for dialogue")
	check(saves["count"] == 1, "normal ending is unlocked and saved once")
	var dialogue: Node = scene._current_content
	check(dialogue != null and dialogue.is_active(), "normal fallback ending dialogue is active")
	dialogue.advance()
	dialogue.advance()
	check(SceneManager._pending_scene == "res://scenes/ui/GameOverScreen.tscn",
		"normal fallback ending opens results after dialogue")
	StoryManager.checkpoint_entered.disconnect(scene._on_checkpoint_entered)
	if SaveManager.game_saved.is_connected(on_saved):
		SaveManager.game_saved.disconnect(on_saved)
	scene.free()
	content_layer.free()
	StoryManager.load_story_data()
	SaveManager.delete_save(0)
	FlagsManager.reset_all_flags()
	SceneManager._pending_scene = ""
	SceneManager._is_transitioning = false
	SceneManager._current_scene_path = ""
	return true

func test_ending_scene_completion_opens_results() -> bool:
	var player: Node = load("res://scripts/narrative/CutscenePlayer.gd").new()
	StoryManager.current_checkpoint = {"type": "end", "end_type": "good"}
	var saves := {"count": 0}
	var on_saved := func(_slot): saves["count"] += 1
	SaveManager.game_saved.connect(on_saved)
	SceneManager._is_transitioning = true
	SceneManager._pending_scene = ""
	player._on_cutscene_complete()
	check(SceneManager._pending_scene == "res://scenes/ui/GameOverScreen.tscn",
		"authored ending completion opens the results screen")
	check(saves["count"] == 0, "ending scene completion does not repeat the save")
	if SaveManager.game_saved.is_connected(on_saved):
		SaveManager.game_saved.disconnect(on_saved)
	player.free()
	StoryManager.current_checkpoint = {}
	SceneManager._pending_scene = ""
	SceneManager._is_transitioning = false
	return true

func test_typewriter_accumulator_reset() -> bool:
	var dialogue: Node = load("res://scenes/narrative/DialogueSystem.tscn").instantiate()
	add_child(dialogue)
	dialogue._dialogue_queue = [_story_dialogue_fixture()]
	dialogue._current_index = 0
	dialogue._typewriter_accumulator = 30.0
	dialogue._show_line()
	check(dialogue._typewriter_accumulator == 0.0, "each dialogue line resets the typewriter accumulator")
	check(dialogue._visible_characters == 0, "each dialogue line starts with no visible characters")
	dialogue.queue_free()
	return true

func test_topdown_painted_sprite_hides_figure() -> bool:
	var enemy: Node = TopDownEnemy.new()
	add_child(enemy)
	check(enemy.painted_sprite != null, "painted zombie sprite is created")
	check(enemy.figure != null and not enemy.figure.visible,
		"procedural figure is hidden after the painted sprite replaces it")
	enemy.free()
	return true

func test_enemy_cone_retains_clipped_geometry() -> bool:
	var enemy: Node = TopDownEnemy.new()
	add_child(enemy)
	var clipped := PackedVector2Array([Vector2.ZERO, Vector2(0, -100)])
	enemy._cone.polygon = clipped
	enemy._cone_tick = 1
	enemy._update_cone()
	check(enemy._cone.polygon == clipped,
		"non-sampled cone update retains the most recent clipped polygon")
	enemy.free()
	return true

func test_topdown_decal_caps() -> bool:
	var mission: Node = TopDownMission.new()
	mission.decals = Node2D.new()
	mission.add_child(mission.decals)
	for i in range(TopDownMission.MAX_DECALS + 1):
		mission.decals.add_child(Node2D.new())
	mission._cap_decals()
	check(mission.decals.get_child_count() <= TopDownMission.MAX_DECALS,
		"mission decal cap removes children without deferring the count reduction")
	mission.free()

	var fx: Node = TopDownFX.new()
	add_child(fx)
	# A real WAV playback can outlive the runner when the full suite is integrated.
	TopDownFX._sfx_cache["impact_wall"] = null
	fx.impact(Vector2.ZERO, Vector2.RIGHT)
	TopDownFX._sfx_cache.clear()
	TopDownFX._soft = null
	TopDownFX._shard = null
	for player in AudioManager._sfx_pool:
		player.stop()
		player.stream = null
	check(fx._decals.size() == 1, "wall impacts register persistent scorch decals")
	for i in range(TopDownMission.MAX_DECALS + 1):
		fx._add_decal(Node2D.new())
	check(fx._decals.size() <= TopDownMission.MAX_DECALS,
		"persistent FX decals use the same bounded collection")
	fx.blood_pool(Vector2.ZERO)
	var pool: Node2D = fx._decals.back()
	check(pool.scale.x < 1.0, "blood pool starts small and grows by node scale")
	var particles_left := func() -> bool:
		return fx.get_children().any(func(child): return child is CPUParticles2D)
	var deadline := Time.get_ticks_msec() + 2000
	while particles_left.call() and Time.get_ticks_msec() < deadline:
		await get_tree().process_frame
	check(not particles_left.call(), "transient impact particles finish before teardown")
	fx.free()
	return true

func test_choice_requires_rechecked() -> bool:
	FlagsManager.reset_all_flags()
	FlagsManager.set_flag("trust_elena", 0)
	StoryManager.current_checkpoint_id = "probe_a"
	StoryManager.current_checkpoint = {"choices": [{
		"id": "locked",
		"requires": {"met_elena": true},
		"effects": [{"set": {"trust_elena": 9}}],
		"next": "probe_b",
	}]}
	StoryManager.make_choice("locked")
	check(FlagsManager.get_flag("trust_elena") == 0, "ineligible choice applies no effects")
	check(StoryManager.current_checkpoint_id == "probe_a", "ineligible choice does not advance")
	StoryManager.load_story_data()
	FlagsManager.reset_all_flags()
	return true

func test_dialogue_operator_requirements() -> bool:
	var dialogue = NpcDialogue.new()
	FlagsManager.reset_all_flags()
	FlagsManager.set_flag("trust_elena", 2)
	check(dialogue._requirements_met({"trust_elena": {">=": 2}}),
		"dialogue accepts a satisfied operator requirement")
	check(not dialogue._requirements_met({"trust_elena": {">=": 3}}),
		"dialogue rejects an unsatisfied operator requirement")
	check(dialogue._requirements_met({}), "dialogue accepts an empty requirement")
	dialogue.free()
	FlagsManager.reset_all_flags()
	return true

func test_rejected_choice_overlay() -> bool:
	var counts := {"shown": 0, "hidden": 0}
	ChoiceManager.choices_shown.connect(func(_choices): counts["shown"] += 1)
	ChoiceManager.choices_hidden.connect(func(): counts["hidden"] += 1)
	StoryManager.story_data = {"chapters": {"1": {"checkpoints": {
		"probe_choice": {"id": "probe_choice", "chapter": 1, "type": "choice", "choices": [
			{"id": "blocked", "requires": {"met_elena": true}, "next": "probe_a"},
			{"id": "open", "next": "probe_a"},
			{"id": "newly_open", "requires": {"met_elena": false}, "next": "probe_a"},
		]},
		"probe_a": {"id": "probe_a", "chapter": 1, "type": "cutscene"},
	}}}}
	FlagsManager.reset_all_flags()
	FlagsManager.set_flag("met_elena", true)
	StoryManager.enter_checkpoint("probe_choice")
	FlagsManager.set_flag("met_elena", false)
	ChoiceManager.select_choice("blocked")
	check(counts["hidden"] == 0, "rejected choice does not hide the overlay")
	check(counts["shown"] >= 2, "rejected choice re-shows eligible choices")
	check(ChoiceManager.get_current_choices().any(func(c): return c.get("id") == "newly_open"),
		"rejected choice list rebuilt from the current checkpoint")
	var order: Array[String] = []
	ChoiceManager.choice_selected.connect(func(_id: String): order.append("selected"), CONNECT_ONE_SHOT)
	ChoiceManager.choices_hidden.connect(func(): order.append("hidden"), CONNECT_ONE_SHOT)
	ChoiceManager.select_choice("open")
	check(order == ["selected", "hidden"], "accepted choice emits selection before hiding the overlay")
	StoryManager.load_story_data()
	FlagsManager.reset_all_flags()
	return true

func test_choice_timer_starts_before_overlay_signal() -> bool:
	var timer_state := {"active": false}
	var on_shown := func(_choices): timer_state["active"] = ChoiceManager.is_timer_active()
	ChoiceManager.choices_shown.connect(on_shown, CONNECT_ONE_SHOT)
	ChoiceManager.use_choice_timer = true
	StoryManager.story_data = {"chapters": {"1": {"checkpoints": {
		"probe_choice": {"id": "probe_choice", "chapter": 1, "type": "choice", "choices": [
			{"id": "a", "next": "probe_a"},
			{"id": "b", "next": "probe_a"},
		]},
		"probe_a": {"id": "probe_a", "chapter": 1, "type": "cutscene"},
	}}}}
	StoryManager.enter_checkpoint("probe_choice")
	check(timer_state["active"], "choice countdown is active when the overlay is shown")
	ChoiceManager.use_choice_timer = false
	ChoiceManager.hide_choices()
	StoryManager.load_story_data()
	return true

func test_no_eligible_choices_offers_recovery() -> bool:
	var counts := {"shown": 0, "unavailable": 0}
	var on_shown := func(_choices): counts["shown"] += 1
	var on_unavailable := func(): counts["unavailable"] += 1
	ChoiceManager.choices_shown.connect(on_shown)
	ChoiceManager.choices_unavailable.connect(on_unavailable)
	StoryManager.story_data = {"chapters": {"1": {"checkpoints": {
		"probe_choice": {"id": "probe_choice", "chapter": 1, "type": "choice", "choices": [
			{"id": "blocked", "requires": {"met_elena": true}, "next": "probe_a"},
		]},
		"probe_a": {"id": "probe_a", "chapter": 1, "type": "cutscene"},
	}}}}
	FlagsManager.reset_all_flags()
	FlagsManager.set_flag("met_elena", true)
	StoryManager.enter_checkpoint("probe_choice")
	FlagsManager.set_flag("met_elena", false)
	ChoiceManager.select_choice("blocked")
	check(counts["unavailable"] == 1, "rejected choice offers explicit recovery when none remain eligible")
	check(ChoiceManager.get_current_choices().is_empty(), "recovery does not re-present refused choices")
	StoryManager.enter_checkpoint("probe_choice")
	check(counts["unavailable"] == 2, "initially empty choice set also offers explicit recovery")
	check(counts["shown"] == 1, "empty choice sets are never presented as usable options")
	ChoiceManager.choices_shown.disconnect(on_shown)
	ChoiceManager.choices_unavailable.disconnect(on_unavailable)
	ChoiceManager.hide_choices()
	StoryManager.load_story_data()
	FlagsManager.reset_all_flags()
	return true

func test_unavailable_choice_ui_offers_menu_recovery() -> bool:
	var ui: Control = load("res://scenes/ui/ChoiceUI.tscn").instantiate()
	add_child(ui)
	ui._on_choices_unavailable()
	check(ui.visible, "unavailable-choice recovery is visible")
	check(ui._choice_buttons.size() == 1 and ui._choice_buttons[0].text == tr("Quit to Menu"),
		"unavailable-choice recovery offers a menu button")
	SceneManager._is_transitioning = true
	SceneManager._pending_scene = ""
	ui._choice_buttons[0].pressed.emit()
	check(SceneManager._pending_scene == "res://scenes/ui/MainMenu.tscn",
		"unavailable-choice recovery returns to the main menu")
	check(not ui.visible, "unavailable-choice recovery hides the overlay before transitioning")
	ui.free()
	SceneManager._pending_scene = ""
	SceneManager._is_transitioning = false
	return true

func test_resumed_mission_queued() -> bool:
	var scene: Node = load("res://scenes/core/GameScene.tscn").instantiate()
	StoryManager.current_checkpoint = {"type": "mission", "scene": "res://scenes/gameplay/TopDownMission.tscn"}
	SceneManager._is_transitioning = true
	scene._restore_checkpoint("probe_mission")
	# While a fade is in progress, change_scene queues into _pending_scene
	# instead of silently dropping; no signal connection is added.
	check(SceneManager._pending_scene == "res://scenes/gameplay/TopDownMission.tscn",
		"resumed mission path queued during a transition")
	scene.free()
	StoryManager.current_checkpoint = {}
	StoryManager.current_checkpoint_id = ""
	SceneManager._pending_scene = ""
	SceneManager._is_transitioning = false
	return true
