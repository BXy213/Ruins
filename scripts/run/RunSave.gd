class_name RunSave
extends RefCounted

const VERSION := 1
const MAX_BYTES := 2 * 1024 * 1024
# Integration tests redirect the slot before opening any menu.
static var path := "user://adventure.save"

static func exists() -> bool:
	return FileAccess.file_exists(path)

static func read() -> RunState:
	if not exists():
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() > MAX_BYTES or file.get_length() < 4:
		return null
	# Keep object deserialization disabled. The size prefix must fit the actual file.
	if file.get_32() != file.get_length() - 4:
		return null
	file.seek(0)
	var data = file.get_var(false)
	if not data is Dictionary or not data.get("version") is int or data.version != VERSION:
		return null
	return RunState.from_data(data)

static func write(state: RunState) -> Error:
	if state.phase not in [RunState.Phase.PLAYING, RunState.Phase.FLOOR_CLEARED]:
		return ERR_INVALID_DATA
	var data := state.to_data()
	if not RunState.from_data(data):
		return ERR_INVALID_DATA
	data.version = VERSION
	var encoded := var_to_bytes(data)
	if encoded.is_empty() or encoded.size() + 4 > MAX_BYTES:
		return ERR_INVALID_DATA
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if not file:
		return FileAccess.get_open_error()
	file.store_32(encoded.size())
	file.store_buffer(encoded)
	file.flush()
	var error := file.get_error()
	var length := file.get_length()
	file.close()
	if error != OK or length != encoded.size() + 4:
		return ERR_FILE_CANT_WRITE
	return DirAccess.rename_absolute(temporary, path)

static func clear() -> Error:
	return DirAccess.remove_absolute(path) if exists() else OK
