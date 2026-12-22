class_name DiagnosticLogger
extends RefCounted

## Strictly in memory O(1) circular buffer of diagnostic log entries.
## Owned by MatchRunner and exported on demand through SaveRepository.

const DEFAULT_MAX_ENTRIES: int = 2000

var _max_entries: int = DEFAULT_MAX_ENTRIES
var _buffer: Array[DiagnosticLogEntryData] = []
var _write_index: int = 0
var _count: int = 0
var _next_seq: int = 1
var _dropped_count: int = 0
var _total_captured: int = 0


func _init(max_entries: int = DEFAULT_MAX_ENTRIES) -> void:
	_max_entries = maxi(1, max_entries)
	reset()


func reset() -> void:
	_buffer.resize(_max_entries)
	for i: int in range(_max_entries):
		_buffer[i] = null
	_write_index = 0
	_count = 0
	_next_seq = 1
	_dropped_count = 0
	_total_captured = 0


func record(entry: DiagnosticLogEntryData) -> void:
	if entry == null:
		return
	var stored: DiagnosticLogEntryData = DiagnosticLogEntryData.new()
	stored.seq = _next_seq
	_next_seq += 1
	stored.tick_index = entry.tick_index
	stored.half_number = entry.half_number
	stored.clock_seconds = entry.clock_seconds
	stored.category = entry.category
	stored.level = entry.level
	stored.team_id = entry.team_id
	stored.player_id = entry.player_id
	stored.message = entry.message
	stored.payload = entry.payload.duplicate(true)

	if _count == _max_entries:
		_dropped_count += 1
	else:
		_count += 1
	_total_captured += 1

	_buffer[_write_index] = stored
	_write_index = (_write_index + 1) % _max_entries


func record_fields(
	tick_index: int,
	half_number: int,
	clock_seconds: float,
	category: String,
	level: String,
	team_id: String,
	player_id: String,
	message: String,
	payload: Dictionary = {}
) -> void:
	var entry: DiagnosticLogEntryData = DiagnosticLogEntryData.new()
	entry.tick_index = tick_index
	entry.half_number = half_number
	entry.clock_seconds = clock_seconds
	entry.category = category
	entry.level = level
	entry.team_id = team_id
	entry.player_id = player_id
	entry.message = message
	entry.payload = payload
	record(entry)


func get_entries() -> Array[DiagnosticLogEntryData]:
	var ordered: Array[DiagnosticLogEntryData] = []
	if _count == 0:
		return ordered
	ordered.resize(_count)
	var start_index: int = (_write_index - _count + _max_entries) % _max_entries
	for i: int in range(_count):
		var src: DiagnosticLogEntryData = _buffer[(start_index + i) % _max_entries]
		var copy: DiagnosticLogEntryData = DiagnosticLogEntryData.new()
		copy.seq = src.seq
		copy.tick_index = src.tick_index
		copy.half_number = src.half_number
		copy.clock_seconds = src.clock_seconds
		copy.category = src.category
		copy.level = src.level
		copy.team_id = src.team_id
		copy.player_id = src.player_id
		copy.message = src.message
		copy.payload = src.payload.duplicate(true)
		ordered[i] = copy
	return ordered


func get_dropped_count() -> int:
	return _dropped_count


func get_total_captured() -> int:
	return _total_captured


func get_size() -> int:
	return _count


func to_jsonl(header: DiagnosticLogHeaderData) -> String:
	var lines: PackedStringArray = PackedStringArray()
	if header != null:
		lines.append(JSON.stringify(header.to_dict()))
	var start_index: int = (_write_index - _count + _max_entries) % _max_entries
	for i: int in range(_count):
		var entry: DiagnosticLogEntryData = _buffer[(start_index + i) % _max_entries]
		if entry != null:
			lines.append(JSON.stringify(entry.to_dict()))
	return "\n".join(lines)
