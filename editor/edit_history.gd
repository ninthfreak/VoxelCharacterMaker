@tool
class_name EditHistory
extends RefCounted

## Undo/redo for every edit (SPEC.md section 8), by snapshot.
##
## A snapshot per edit cannot drift out of sync with the model the way a command
## stack can. Each is kept packed (var_to_bytes, then zstd): a game file of a few
## hundred things is about 10 MB as a Dictionary in memory and a few hundred KB
## packed, and 200 steps of the first would hold gigabytes. Packing costs a few
## milliseconds more an edit than a deep copy did, and an undo about 15 ms more.
## Every edit path goes through one call:
##
##   history.commit("Set bulk on upper chest", game_file.to_json())
##
## taken AFTER the change is applied. The entry before it is what undo restores.
##
## This class knows nothing about what a snapshot contains. The game file stores
## its JSON here and the body editor stores its cells; each caller turns what
## comes back into its own model again. That is what lets one undo stack serve
## both without either knowing about the other.

const MAX_ENTRIES := 200

signal changed

class Entry extends RefCounted:
	var label: String
	var packed: PackedByteArray                      # the snapshot, var_to_bytes and then zstd
	var size: int                                    # its var_to_bytes length, to unpack it

	func _init(p_label: String, p_data: Dictionary) -> void:
		label = p_label
		pack(p_data)

	func pack(data: Dictionary) -> void:
		var bytes := var_to_bytes(data)
		size = bytes.size()
		packed = bytes.compress(FileAccess.COMPRESSION_ZSTD)

	func data() -> Dictionary:
		var back: Variant = bytes_to_var(packed.decompress(size, FileAccess.COMPRESSION_ZSTD))
		return back if back is Dictionary else {}

## Array of Entry. Untyped on purpose: a typed array of an inner class is
## fragile in GDScript.
var _entries: Array = []
var _at: int = -1


## Record the starting state. Call once, with the freshly loaded document.
func reset(data: Dictionary, label: String = "Opened") -> void:
	_entries.clear()
	_at = -1
	_entries.append(Entry.new(label, data))
	_at = 0
	changed.emit()


## Record the state after an edit. With `merge`, an edit that continues the last one (the same label, nothing undone
## since) replaces it rather than adding a step: a color dragged through fifty values is one undo. Returns whether
## it did.
func commit(label: String, data: Dictionary, merge: bool = false) -> bool:
	if merge and _at >= 1 and _at == _entries.size() - 1 and (_entries[_at] as Entry).label == label:
		(_entries[_at] as Entry).pack(data)
		changed.emit()
		return true
	# Drop anything that was undone: a new edit replaces that future.
	while _entries.size() > _at + 1:
		_entries.remove_at(_entries.size() - 1)
	_entries.append(Entry.new(label, data))
	if _entries.size() > MAX_ENTRIES:
		_entries.remove_at(0)
	_at = _entries.size() - 1
	changed.emit()
	return false


func can_undo() -> bool:
	return _at > 0


func can_redo() -> bool:
	return _at >= 0 and _at < _entries.size() - 1


## Step back and return the snapshot to restore, or {} when there is none.
func undo() -> Dictionary:
	if not can_undo():
		return {}
	_at -= 1
	changed.emit()
	return _snapshot_at(_at)


func redo() -> Dictionary:
	if not can_redo():
		return {}
	_at += 1
	changed.emit()
	return _snapshot_at(_at)


## Take out the entries whose snapshot `unwanted` says so of. For a history of edits that stand each on its own (the
## clips'), not one of whole states. The first entry, which nothing undoes, stays. Returns the places of those taken
## out beside the current one as it was: 0 it, -1 the one before it, 1 the next.
func forget(unwanted: Callable) -> Array[int]:
	var out: Array[int] = []
	var was := _at
	for i in range(_entries.size() - 1, 0, -1):
		if unwanted.call(_snapshot_at(i)):
			_entries.remove_at(i)
			out.append(i - was)
			if i <= _at:
				_at -= 1
	if not out.is_empty():
		changed.emit()
	return out


## Change every snapshot: `change` is given each, and gives back what it is to be. For what came from outside (another program's save),
## which no undo may take back out.
func rewrite(change: Callable) -> void:
	for entry: Entry in _entries:
		entry.pack(change.call(entry.data()))


## The state as it currently stands, for a caller that needs to re-read it.
func current() -> Dictionary:
	if _at < 0:
		return {}
	return _snapshot_at(_at)


func _snapshot_at(index: int) -> Dictionary:
	return (_entries[index] as Entry).data()


func is_empty() -> bool:
	return _entries.is_empty()


## What undo would reverse, for the menu label. Kept short and plain.
func undo_label() -> String:
	if not can_undo():
		return ""
	return (_entries[_at] as Entry).label


func redo_label() -> String:
	if not can_redo():
		return ""
	return (_entries[_at + 1] as Entry).label


func depth() -> int:
	return _entries.size()
