extends RefCounted
const _COUNTERS = preload("res://scripts/world/battle_call_counters.gd")
## Derived expiry index. Public deadline dictionaries remain authoritative.
## Native dictionary equality detects replacement and untracked external edits.
var table: Dictionary
var shadow: Dictionary = {}
var deadlines: Dictionary = {}
var mask := PackedByteArray()
var legacy_keys := false
var min_deadline := INF

func record(source: Dictionary, changed: Array, deadline: float) -> void:
	if not is_same(source, table) or legacy_keys: return
	var indices = deadlines.get(deadline)
	if indices == null:
		indices = []
		deadlines[deadline] = indices
	(indices as Array).append_array(changed)
	if deadline < min_deadline: min_deadline = deadline
	for index in changed:
		shadow[index] = deadline
		mask[index] = 1

func rebuild(source: Dictionary, size: int) -> void:
	table = source
	shadow = source.duplicate()
	deadlines.clear()
	mask.resize(size)
	mask.fill(0)
	legacy_keys = false
	min_deadline = INF
	for index in source:
		# Public state can be replaced by loaders/tools. Mixed numeric and string
		# keys may denote the same cell, so retain the reference traversal there.
		if typeof(index) != TYPE_INT: legacy_keys = true
		var deadline := float(source[index])
		if deadline < min_deadline: min_deadline = deadline
		var indices = deadlines.get(deadline)
		if indices == null:
			indices = []
			deadlines[deadline] = indices
		(indices as Array).append(index)
		mask[int(index)] = 1

func expire(source: Dictionary, size: int, clock: float, expired_out = null) -> PackedByteArray:
	if not is_same(source, table) or mask.size() != size or ((not source.is_empty() or not shadow.is_empty()) and source != shadow):
		rebuild(source, size)
	if legacy_keys:
		mask.fill(0)
		if _COUNTERS.owner != 0: _COUNTERS.iterations(41, source.size())
		for index in source.keys():
			if clock >= float(source[index]):
				source.erase(index)
				if expired_out != null: expired_out.append(index)
			else: mask[int(index)] = 1
		shadow = source.duplicate()
		return mask.duplicate()
	var visited := 0
	if clock >= min_deadline and not deadlines.is_empty():
		var next_min := INF
		var expired_keys: Array = []
		for deadline in deadlines:
			var d := float(deadline)
			if clock < d:
				if d < next_min: next_min = d
				continue
			expired_keys.append(deadline)
			var bucket: Array = deadlines[deadline]
			visited += bucket.size()
			for index in bucket:
				# A newer lease can supersede this pending entry without cancellation.
				var cur = source.get(index)
				if cur != null and float(cur) <= clock:
					source.erase(index)
					shadow.erase(index)
					mask[int(index)] = 0
					if expired_out != null: expired_out.append(index)
		for k in expired_keys:
			deadlines.erase(k)
		min_deadline = next_min
	if _COUNTERS.owner != 0: _COUNTERS.iterations(41, visited)
	return mask.duplicate()
