# BackgroundManager.gd
# Maps checkpoints to background images and handles loading/displaying them.
# Used by cutscene and exploration scenes to set the right background art.
#
# Backgrounds are defined in assets/data/portraits.json under "backgrounds".
# Scenes can request a background by key, or the checkpoint can specify
# a "background" field in story.json to set it automatically.
extends Node

signal background_changed(key: String, texture: Texture2D)

var _background_textures: Dictionary = {}  # key -> CompressedTexture2D (cached)
var _background_map: Dictionary = {}       # checkpoint_id -> background key
var _config: Dictionary = {}

const CONFIG_PATH := "res://assets/data/portraits.json"
const BACKGROUND_MAP_PATH := "res://assets/data/background_map.json"

func _ready() -> void:
	_load_config()
	_load_background_map()

func _load_config() -> void:
	if not FileAccess.file_exists(CONFIG_PATH):
		return
	
	var file := FileAccess.open(CONFIG_PATH, FileAccess.READ)
	if file == null:
		return
	
	var json := JSON.new()
	if json.parse(file.get_as_text()) == OK:
		_config = json.data.get("backgrounds", {})
	file.close()

func _load_background_map() -> void:
	if not FileAccess.file_exists(BACKGROUND_MAP_PATH):
		return

	var file := FileAccess.open(BACKGROUND_MAP_PATH, FileAccess.READ)
	if file == null:
		return

	var json := JSON.new()
	var err := json.parse(file.get_as_text())
	file.close()
	if err != OK:
		push_error("BackgroundManager: failed to parse %s at line %d: %s" % [
			BACKGROUND_MAP_PATH, json.get_error_line(), json.get_error_message()])
		return
	if not json.data is Dictionary:
		push_error("BackgroundManager: background map must be a JSON object")
		return
	var candidate: Dictionary = json.data
	for checkpoint_id in candidate:
		if not candidate[checkpoint_id] is String:
			push_error("BackgroundManager: background for '%s' must be a string" % checkpoint_id)
			return
	_background_map = candidate

func get_background(key: String) -> Texture2D:
	# Check cache
	if _background_textures.has(key):
		return _background_textures[key]
	
	# Load from config
	var path: String = _config.get(key, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	
	var texture := load(path) as Texture2D
	if texture:
		_background_textures[key] = texture
	return texture

func get_background_for_checkpoint(checkpoint: Dictionary) -> Texture2D:
	# If checkpoint explicitly specifies a background key
	if checkpoint.has("background"):
		return get_background(checkpoint["background"])
	
	# Infer from the checkpoint mapping in assets/data/background_map.json.
	var checkpoint_id: String = checkpoint.get("id", "")
	var key := _infer_background_key(checkpoint_id)
	if not key.is_empty():
		return get_background(key)

	return null

func _infer_background_key(checkpoint_id: String) -> String:
	if _background_map.has(checkpoint_id):
		return _background_map[checkpoint_id]
	
	return ""

func list_available_backgrounds() -> Array:
	return _config.keys()

func preload_all_backgrounds() -> void:
	for key in _config:
		get_background(key)
