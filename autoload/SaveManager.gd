# SaveManager.gd
# Handles save/load to user:// directory. Auto-saves at choice boundaries.
# Stores story progress, flags, play time, and ending unlocks.
# Writes are atomic (temp + .bak) so a crash cannot truncate the only good save.
extends Node

signal game_saved(slot: int)
signal game_loaded_slot(slot: int)
signal save_error(message: String)

const SAVE_DIR := "user://saves/"
const MAX_SLOTS := 3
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
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	# store_string() returns void on Godot 4.3 — check the file's error instead.
	file.store_string(JSON.stringify(data, "\t"))
	var write_err := file.get_error()
	file.close()
	if write_err != OK:
		return write_err
	if FileAccess.file_exists(path + ".bak"):
		DirAccess.remove_absolute(path + ".bak")
	if FileAccess.file_exists(path):
		var err := DirAccess.rename_absolute(path, path + ".bak")
		if err != OK:
			return err
	return DirAccess.rename_absolute(tmp, path)

func load_game(slot: int) -> bool:
	if not _valid_slot(slot):
		return false
	var path := _slot_path(slot)
	var data := _read_save(path)
	if data.is_empty():
		save_error.emit("No readable save in slot " + str(slot))
		return false

	var version := int(data.get("version", 1))
	if version > SAVE_VERSION:
		save_error.emit("Save file is from a newer version")
		return false
	# Keep every step: removing one strands saves written at that version.
	while version < SAVE_VERSION:
		data = _migrate(data, version)
		version += 1
		data["version"] = version
	if not _validate_save(data):
		save_error.emit("Save file has invalid data: " + path)
		return false

	GameManager.play_time = float(data.get("play_time", 0.0))
	GameManager.current_chapter = int(data.get("chapter", 1))
	GameManager.current_checkpoint = String(data.get("checkpoint", ""))
	StoryManager.load_from_save(data["story"])
	FlagsManager.load_flags(data["flags"])

	game_loaded_slot.emit(slot)
	return true

func _read_save(path: String) -> Dictionary:
	for candidate in [path, path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var file := FileAccess.open(candidate, FileAccess.READ)
		if file == null:
			continue
		var json := JSON.new()
		var err := json.parse(file.get_as_text())
		file.close()
		if err == OK and json.data is Dictionary:
			return json.data
	return {}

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
	return data

func _validate_save(data: Dictionary) -> bool:
	if not data.has("story") or not data.has("flags"):
		return false
	if not (data["story"] is Dictionary) or not (data["flags"] is Dictionary):
		return false
	if not (data.get("checkpoint", "") is String):
		return false
	if int(data.get("chapter", 0)) < 1:
		return false
	var cp_id := String(data.get("checkpoint", ""))
	if not cp_id.is_empty() and StoryManager.find_checkpoint(cp_id).is_empty():
		return false
	return true

func has_save(slot: int) -> bool:
	return _valid_slot(slot) and FileAccess.file_exists(_slot_path(slot))

func get_save_info(slot: int) -> Dictionary:
	var data := _read_save(_slot_path(slot)) if _valid_slot(slot) else {}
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
