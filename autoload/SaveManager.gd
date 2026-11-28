# SaveManager.gd
# Handles save/load to user:// directory. Auto-saves at choice boundaries.
# Stores story progress, flags, play time, and ending unlocks.
# Writes are atomic (temp + .bak) so a crash cannot truncate the only good save.
extends Node

signal game_saved(slot: int)
signal game_loaded_slot(slot: int)
signal save_error(message: String)

const SAVE_DIR := "user://saves/"
const MAX_SLOTS := 4  # slots 0-3; slot 0 is the auto-save
const SAVE_VERSION := 2

func _ready() -> void:
	_ensure_save_dir()

func _ensure_save_dir() -> void:
	DirAccess.make_dir_recursive_absolute(SAVE_DIR)

func _slot_path(slot: int) -> String:
	return SAVE_DIR + "save_slot_" + str(slot) + ".json"

func _valid_slot(slot: int) -> bool:
	if slot < 0 or slot >= MAX_SLOTS:
		save_error.emit("Invalid save slot: " + str(slot))
		return false
	return true

func auto_save() -> void:
	save_game(0)  # Slot 0 is auto-save

func save_game(slot: int) -> void:
	if not _valid_slot(slot):
		return
	var save_data := {
		"version": SAVE_VERSION,
		"timestamp": Time.get_unix_time_from_system(),
		"play_time": GameManager.play_time,
		"chapter": GameManager.current_chapter,
		"checkpoint": GameManager.current_checkpoint,
		"story": StoryManager.get_save_data(),
		"flags": FlagsManager.get_all_flags(),
	}
	var err := _write_atomic(_slot_path(slot), save_data)
	if err != OK:
		save_error.emit("Failed to save slot " + str(slot) + ": " + error_string(err))
		return
	game_saved.emit(slot)

func _write_atomic(path: String, data: Dictionary) -> Error:
	var tmp := path + ".tmp"
	var payload := JSON.stringify(data, "\t")
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	# store_string() returns void on Godot 4.3 — check the file's error instead.
	file.store_string(payload)
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		return write_err
	# Some backends miss short writes; compare what landed before rotating.
	var verify := FileAccess.open(tmp, FileAccess.READ)
	if verify == null:
		return FileAccess.get_open_error()
	var written := verify.get_as_text()
	verify.close()
	if written != payload:
		DirAccess.remove_absolute(tmp)
		return ERR_FILE_CANT_WRITE
	# Only rotate a primary we can actually read: a corrupt primary must never
	# replace a good .bak that load_game just recovered from.
	if FileAccess.file_exists(path) and _is_usable_save(path):
		if FileAccess.file_exists(path + ".bak"):
			DirAccess.remove_absolute(path + ".bak")
		var err := DirAccess.rename_absolute(path, path + ".bak")
		if err != OK:
			return err
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path)

func load_game(slot: int) -> bool:
	if not _valid_slot(slot):
		return false
	var path := _slot_path(slot)
	# Try the primary, then the backup. A file that parses but fails migration
	# or validation must not stop us from trying the other copy.
	for candidate in [path, path + ".bak"]:
		var data := _prepare_candidate(_read_save(candidate))
		if data.is_empty():
			continue
		GameManager.play_time = float(data.get("play_time", 0.0))
		GameManager.current_chapter = int(data.get("chapter", 1))
		GameManager.current_checkpoint = String(data.get("checkpoint", ""))
		StoryManager.load_from_save(data["story"])
		GameManager.current_checkpoint = StoryManager.current_checkpoint_id
		FlagsManager.load_flags(data["flags"])
		game_loaded_slot.emit(slot)
		return true
	save_error.emit("No readable save in slot " + str(slot))
	return false

func _read_save(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	file.close()
	if err == OK and json.data is Dictionary:
		return json.data
	return {}

func _prepare_candidate(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {}
	# Reject non-numeric or fractional versions before int() — int({}) is a
	# runtime error and int(2.9) would silently accept a malformed save.
	var supplied: Variant = data.get("version", 1)
	if typeof(supplied) != TYPE_INT and typeof(supplied) != TYPE_FLOAT:
		save_error.emit("Save file has an unsupported version")
		return {}
	if typeof(supplied) == TYPE_FLOAT and (not is_finite(float(supplied)) or float(supplied) != floor(float(supplied))):
		save_error.emit("Save file has an unsupported version")
		return {}
	var version := int(supplied)
	if version < 1 or version > SAVE_VERSION:
		save_error.emit("Save file has an unsupported version")
		return {}
	# Keep every step: removing one strands saves written at that version.
	while version < SAVE_VERSION:
		data = _migrate(data, version)
		version += 1
		data["version"] = version
	if not _validate_save(data):
		return {}
	return data

func _is_usable_save(path: String) -> bool:
	return not _prepare_candidate(_read_save(path)).is_empty()

func _migrate(data: Dictionary, version: int) -> Dictionary:
	match version:
		1:  # v1 stored the checkpoint only in GameManager, which went stale.
			var story: Variant = data.get("story", {})
			if not data.has("checkpoint") and story is Dictionary and story.has("current_checkpoint_id"):
				data["checkpoint"] = story["current_checkpoint_id"]
			if not (data.get("flags") is Dictionary):
				data["flags"] = {}
			if not data.has("play_time"):
				data["play_time"] = 0.0
			# v1 autosaves wrote GameManager.current_chapter, which stayed at 0
			# because checkpoint entry only updated StoryManager's chapter.
			var chapter: Variant = data.get("chapter", 1)
			if (typeof(chapter) == TYPE_INT or typeof(chapter) == TYPE_FLOAT) and int(chapter) < 1:
				data["chapter"] = 1
				if story is Dictionary:
					var story_chapter: Variant = story.get("current_chapter", 1)
					if (typeof(story_chapter) == TYPE_INT or typeof(story_chapter) == TYPE_FLOAT) and int(story_chapter) >= 1:
						data["chapter"] = int(story_chapter)
	return data

func _validate_save(data: Dictionary) -> bool:
	if not data.has("story") or not data.has("flags"):
		return false
	if not (data["story"] is Dictionary) or not (data["flags"] is Dictionary):
		return false
	# Validate what load_from_save() consumes, before any manager is mutated.
	var story: Dictionary = data["story"]
	if not (story.get("current_checkpoint_id", "") is String):
		return false
	var supplied: Variant = story.get("current_chapter", 1)
	if typeof(supplied) != TYPE_INT and typeof(supplied) != TYPE_FLOAT:
		return false
	var history: Variant = story.get("story_path_history", [])
	if not (history is Array):
		return false
	for cp_id in history:
		if not (cp_id is String):
			return false
	if not (data.get("checkpoint", "") is String):
		return false
	# Numbers are converted in load_game(); reject hostile types here so a bad
	# primary falls through to .bak instead of raising mid-load. Omitted fields
	# keep the defaults applied by load_game().
	for field in ["chapter", "play_time", "timestamp"]:
		if not data.has(field):
			continue
		var number: Variant = data[field]
		if typeof(number) != TYPE_INT and typeof(number) != TYPE_FLOAT:
			return false
		if field == "chapter" and int(number) < 1:
			return false
	var restored_id := String(story.get("current_checkpoint_id", ""))
	if not restored_id.is_empty() and StoryManager.find_checkpoint(restored_id).is_empty():
		return false
	# The top-level checkpoint is legacy metadata. Keep its type check, but
	# repair it from the authoritative story id after a successful load.
	return true

func has_save(slot: int) -> bool:
	if not _valid_slot(slot):
		return false
	var path := _slot_path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

func get_save_info(slot: int) -> Dictionary:
	if not _valid_slot(slot):
		return {}
	var path := _slot_path(slot)
	var data := _prepare_candidate(_read_save(path))
	if data.is_empty():
		data = _prepare_candidate(_read_save(path + ".bak"))
	if data.is_empty():
		return {}
	return {
		"chapter": int(data.get("chapter", 1)),
		"checkpoint": String(data.get("checkpoint", "")),
		"play_time": float(data.get("play_time", 0.0)),
		"timestamp": float(data.get("timestamp", 0.0)),
	}

func delete_save(slot: int) -> void:
	if not _valid_slot(slot):
		return
	var path := _slot_path(slot)
	for candidate in [path, path + ".bak", path + ".tmp"]:
		if FileAccess.file_exists(candidate):
			DirAccess.remove_absolute(candidate)

func get_unlocked_endings() -> Array:
	return FlagsManager.get_unlocked_endings()

func format_play_time(seconds: float) -> String:
	var hours := int(seconds) / 3600
	var minutes := (int(seconds) % 3600) / 60
	return "%02d:%02d" % [hours, minutes]
