# StoryTools.gd
# Static utility functions for story authors, narrative designers, and debug tooling.
# Provides analytical helpers to query story graph topology, compute reachability,
# detect orphans, count path combinations to endings, and export graph structures.
class_name StoryTools
extends RefCounted

const STORY_DATA_PATH := "res://assets/data/story.json"

## Helper to load story dictionary if not provided explicitly.
static func load_story_dict(provided_data: Dictionary = {}) -> Dictionary:
	if not provided_data.is_empty():
		return provided_data
	
	# Check if running within engine scene tree with StoryManager autoload
	if Engine.get_main_loop() != null and Engine.get_main_loop().root != null and Engine.get_main_loop().root.has_node("StoryManager"):
		var sm = Engine.get_main_loop().root.get_node("StoryManager")
		if sm != null and sm.get("story_data") != null and not sm.story_data.is_empty():
			return sm.story_data
	
	# Fallback to direct disk read
	if FileAccess.file_exists(STORY_DATA_PATH):
		var file := FileAccess.open(STORY_DATA_PATH, FileAccess.READ)
		if file != null:
			var json := JSON.new()
			if json.parse(file.get_as_text()) == OK and json.data is Dictionary:
				return json.data
	
	return {}

## Returns an Array of all checkpoint IDs in the story.
static func get_all_checkpoints(story_data: Dictionary = {}) -> Array[String]:
	var data := load_story_dict(story_data)
	var checkpoints_list: Array[String] = []
	var chapters: Dictionary = data.get("chapters", {})
	
	for ch_key in chapters:
		var ch = chapters[ch_key]
		if ch is Dictionary:
			var cps = ch.get("checkpoints", {})
			if cps is Dictionary:
				for cp_id in cps:
					checkpoints_list.append(str(cp_id))
	return checkpoints_list

## Returns an Array of choices (Dictionaries) for a given checkpoint ID.
static func get_checkpoint_choices(cp_id: String, story_data: Dictionary = {}) -> Array:
	var data := load_story_dict(story_data)
	var chapters: Dictionary = data.get("chapters", {})
	
	for ch_key in chapters:
		var ch = chapters[ch_key]
		if ch is Dictionary:
			var cps = ch.get("checkpoints", {})
			if cps is Dictionary and cps.has(cp_id):
				var cp = cps[cp_id]
				if cp is Dictionary:
					return cp.get("choices", []).duplicate(true)
	return []

## Returns the runtime entry checkpoint, or the first checkpoint in the
## lowest-numbered chapter when no valid start_checkpoint is declared.
static func _default_start_id(data: Dictionary, all_cps: Dictionary) -> String:
	var declared: String = data.get("start_checkpoint", "")
	if not declared.is_empty() and all_cps.has(declared):
		var declared_checkpoint: Variant = all_cps[declared]
		if declared_checkpoint is Dictionary and not declared_checkpoint.is_empty():
			return declared
	var chapters: Dictionary = data.get("chapters", {})
	var keys := chapters.keys()
	keys.sort_custom(func(a, b): return int(str(a)) < int(str(b)))
	if keys.is_empty():
		return ""
	var chapter: Variant = chapters[keys[0]]
	if not chapter is Dictionary:
		return ""
	var checkpoints: Variant = chapter.get("checkpoints", {})
	if not checkpoints is Dictionary or checkpoints.is_empty():
		return ""
	var first_id := str(checkpoints.keys()[0])
	var checkpoint: Variant = checkpoints[first_id]
	return first_id if checkpoint is Dictionary and not checkpoint.is_empty() else ""

## Returns an Array of checkpoint IDs reachable starting from entry points.
static func get_reachable_checkpoints(start_id: String = "", story_data: Dictionary = {}) -> Array[String]:
	var data := load_story_dict(story_data)
	var all_cps: Dictionary = _get_all_checkpoints_dict(data)
	
	var starts: Array[String] = []
	if not start_id.is_empty():
		if all_cps.has(start_id):
			starts.append(start_id)
	else:
		var default_start := _default_start_id(data, all_cps)
		if not default_start.is_empty():
			starts.append(default_start)
	
	var visited: Dictionary = {}
	var queue: Array[String] = []
	for s in starts:
		if not visited.has(s):
			visited[s] = true
			queue.append(s)
	
	while not queue.is_empty():
		var curr_id: String = queue.pop_front()
		var cp: Dictionary = all_cps.get(curr_id, {})
		
		# Direct next
		if cp.has("next"):
			var next_id: String = str(cp.get("next", ""))
			if not next_id.is_empty() and all_cps.has(next_id) and not visited.has(next_id):
				visited[next_id] = true
				queue.append(next_id)
		
		# Choices
		if cp.has("choices") and cp["choices"] is Array:
			for choice in cp["choices"]:
				if choice is Dictionary:
					var c_next: String = str(choice.get("next", ""))
					if not c_next.is_empty() and all_cps.has(c_next) and not visited.has(c_next):
						visited[c_next] = true
						queue.append(c_next)
	
	var reachable: Array[String] = []
	for id in visited:
		reachable.append(id)
	return reachable

## Returns an Array of unreachable checkpoint IDs.
static func get_orphan_checkpoints(start_id: String = "", story_data: Dictionary = {}) -> Array[String]:
	var data := load_story_dict(story_data)
	var all_list: Array[String] = get_all_checkpoints(data)
	var reachable_list: Array[String] = get_reachable_checkpoints(start_id, data)
	
	var reachable_set: Dictionary = {}
	for r in reachable_list:
		reachable_set[r] = true
	
	var orphans: Array[String] = []
	for id in all_list:
		if not reachable_set.has(id):
			orphans.append(id)
	return orphans

## Returns an Array of dictionaries for all ending checkpoints.
static func get_all_endings(story_data: Dictionary = {}) -> Array:
	var data := load_story_dict(story_data)
	var endings: Array = []
	var chapters: Dictionary = data.get("chapters", {})
	
	for ch_key in chapters:
		var ch = chapters[ch_key]
		if ch is Dictionary:
			var cps = ch.get("checkpoints", {})
			if cps is Dictionary:
				for cp_id in cps:
					var cp = cps[cp_id]
					if cp is Dictionary and cp.get("type", "") == "end":
						var ending_info: Dictionary = cp.duplicate(true)
						ending_info["id"] = str(cp_id)
						ending_info["chapter"] = str(ch_key)
						endings.append(ending_info)
	return endings

## Counts total distinct narrative paths leading from start_id to ending_id.
static func count_paths_to_ending(ending_id: String, start_id: String = "ch1_start", story_data: Dictionary = {}) -> int:
	var data := load_story_dict(story_data)
	var all_cps: Dictionary = _get_all_checkpoints_dict(data)

	if not all_cps.has(start_id) or not all_cps.has(ending_id):
		return 0
	var can_reach_target := _nodes_reaching_target(ending_id, all_cps)
	if not can_reach_target.has(start_id):
		return 0

	# Checkpoint-keyed memoization is valid only for acyclic reachable graphs.
	# Cyclic graphs keep the path-sensitive traversal so a partial count is
	# never reused across different ancestor paths.
	if _is_acyclic(start_id, ending_id, all_cps, can_reach_target):
		var memo: Dictionary = {}
		return _count_paths_dag_dfs(start_id, ending_id, all_cps, memo, can_reach_target)
	var visited_in_path: Dictionary = {}
	return _count_paths_dfs(start_id, ending_id, all_cps, visited_in_path, can_reach_target)

static func _nodes_reaching_target(target_id: String, all_cps: Dictionary) -> Dictionary:
	var reverse: Dictionary = {}
	for checkpoint_id in all_cps:
		var value: Variant = all_cps.get(checkpoint_id, {})
		if not value is Dictionary:
			continue
		var cp: Dictionary = value
		if cp.has("next"):
			var next_id: String = str(cp.get("next", ""))
			if not next_id.is_empty() and all_cps.has(next_id):
				if not reverse.has(next_id):
					reverse[next_id] = []
				reverse[next_id].append(checkpoint_id)
		if cp.has("choices") and cp["choices"] is Array:
			for choice in cp["choices"]:
				if choice is Dictionary:
					var choice_next: String = str(choice.get("next", ""))
					if not choice_next.is_empty() and all_cps.has(choice_next):
						if not reverse.has(choice_next):
							reverse[choice_next] = []
						reverse[choice_next].append(checkpoint_id)
	var reachable: Dictionary = {target_id: true}
	var queue: Array[String] = [target_id]
	while not queue.is_empty():
		var current: String = queue.pop_front()
		for parent in reverse.get(current, []):
			if not reachable.has(parent):
				reachable[parent] = true
				queue.append(parent)
	return reachable

static func _is_acyclic(start_id: String, target_id: String, all_cps: Dictionary, can_reach_target: Dictionary) -> bool:
	return _visit_for_cycle(start_id, target_id, all_cps, {}, can_reach_target)

static func _visit_for_cycle(curr_id: String, target_id: String, all_cps: Dictionary, state: Dictionary, can_reach_target: Dictionary) -> bool:
	if curr_id == target_id:
		state[curr_id] = 2
		return true
	var mark: int = state.get(curr_id, 0)
	if mark == 1:
		return false
	if mark == 2:
		return true
	state[curr_id] = 1
	var cp: Dictionary = all_cps.get(curr_id, {})
	if cp.has("next"):
		var next_id: String = str(cp.get("next", ""))
		if not next_id.is_empty() and all_cps.has(next_id) and can_reach_target.has(next_id):
			if not _visit_for_cycle(next_id, target_id, all_cps, state, can_reach_target):
				return false
	if cp.has("choices") and cp["choices"] is Array:
		for choice in cp["choices"]:
			if choice is Dictionary:
				var choice_next: String = str(choice.get("next", ""))
				if not choice_next.is_empty() and all_cps.has(choice_next) and can_reach_target.has(choice_next):
					if not _visit_for_cycle(choice_next, target_id, all_cps, state, can_reach_target):
						return false
	state[curr_id] = 2
	return true

static func _count_paths_dag_dfs(curr_id: String, target_id: String, all_cps: Dictionary, memo: Dictionary, can_reach_target: Dictionary) -> int:
	if curr_id == target_id:
		return 1
	if memo.has(curr_id):
		return memo[curr_id]
	var total_paths := 0
	var cp: Dictionary = all_cps.get(curr_id, {})
	if cp.has("next"):
		var next_id: String = str(cp.get("next", ""))
		if not next_id.is_empty() and all_cps.has(next_id) and can_reach_target.has(next_id):
			total_paths += _count_paths_dag_dfs(next_id, target_id, all_cps, memo, can_reach_target)
	if cp.has("choices") and cp["choices"] is Array:
		for choice in cp["choices"]:
			if choice is Dictionary:
				var choice_next: String = str(choice.get("next", ""))
				if not choice_next.is_empty() and all_cps.has(choice_next) and can_reach_target.has(choice_next):
					total_paths += _count_paths_dag_dfs(choice_next, target_id, all_cps, memo, can_reach_target)
	memo[curr_id] = total_paths
	return total_paths

static func _count_paths_dfs(curr_id: String, target_id: String, all_cps: Dictionary, visited: Dictionary, can_reach_target: Dictionary) -> int:
	if curr_id == target_id:
		return 1

	if visited.has(curr_id):
		# Prevent infinite loops in non-DAG graphs.
		return 0

	visited[curr_id] = true
	var total_paths := 0
	var cp: Dictionary = all_cps.get(curr_id, {})

	# Linear next link
	if cp.has("next"):
		var next_id: String = str(cp.get("next", ""))
		if not next_id.is_empty() and all_cps.has(next_id) and can_reach_target.has(next_id):
			total_paths += _count_paths_dfs(next_id, target_id, all_cps, visited, can_reach_target)

	# Choice links
	if cp.has("choices") and cp["choices"] is Array:
		for choice in cp["choices"]:
			if choice is Dictionary:
				var c_next: String = str(choice.get("next", ""))
				if not c_next.is_empty() and all_cps.has(c_next) and can_reach_target.has(c_next):
					total_paths += _count_paths_dfs(c_next, target_id, all_cps, visited, can_reach_target)

	visited.erase(curr_id)
	return total_paths

## Exports the story graph layout as a Dictionary for visualization or graph exporters.
static func export_story_graph(story_data: Dictionary = {}) -> Dictionary:
	var data := load_story_dict(story_data)
	var all_cps: Dictionary = _get_all_checkpoints_dict(data)
	
	var nodes: Array = []
	var edges: Array = []
	var endings: Array = []
	
	for cp_id in all_cps:
		var cp: Dictionary = all_cps[cp_id]
		var cp_type: String = cp.get("type", "cutscene")
		
		nodes.append({
			"id": cp_id,
			"type": cp_type,
			"chapter": cp.get("chapter", 1),
			"scene": cp.get("scene", "")
		})
		
		if cp_type == "end":
			endings.append(cp_id)
		
		# Edge via 'next'
		if cp.has("next"):
			var next_id: String = str(cp.get("next", ""))
			if not next_id.is_empty():
				edges.append({
					"from": cp_id,
					"to": next_id,
					"label": "next",
					"type": "linear"
				})
		
		# Edges via 'choices'
		if cp.has("choices") and cp["choices"] is Array:
			for choice in cp["choices"]:
				if choice is Dictionary:
					var c_next: String = str(choice.get("next", ""))
					if not c_next.is_empty():
						edges.append({
							"from": cp_id,
							"to": c_next,
							"label": choice.get("text", "choice"),
							"choice_id": choice.get("id", ""),
							"type": "choice"
						})
	
	return {
		"game_title": data.get("game_title", "Dead Hours"),
		"version": data.get("version", "1.0"),
		"nodes": nodes,
		"edges": edges,
		"endings": endings
	}

static func _get_all_checkpoints_dict(data: Dictionary) -> Dictionary:
	var dict: Dictionary = {}
	var chapters: Dictionary = data.get("chapters", {})
	for ch_key in chapters:
		var ch = chapters[ch_key]
		if ch is Dictionary:
			var cps = ch.get("checkpoints", {})
			if cps is Dictionary:
				for cp_id in cps:
					dict[str(cp_id)] = cps[cp_id]
	return dict
