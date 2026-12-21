class_name RFSaveService
extends RefCounted
## Versioned JSON saves built from named sections. Any system can register a section.
##
## File layout: {"format": "runforge", "version": N, "saved_at": unix, "sections": {name: {...}}}
## Writes go to a temp file first and are then moved into place, so a crash never leaves half a save.

const FORMAT := "runforge"

signal saved(path: String)
signal loaded(path: String)

## Bump this when your section data changes shape, and handle the old shape in migrate().
var version: int = 1
var path: String = "user://runforge_save.json"

var _savers: Dictionary = {}    # name -> Callable() -> Dictionary
var _loaders: Dictionary = {}   # name -> Callable(Dictionary)
var _pending: Dictionary = {}   # sections loaded before anyone registered for them


## save_cb returns a JSON-safe Dictionary; load_cb receives it back.
## If a save was already loaded, load_cb is called right away with its section.
func register_section(section: StringName, save_cb: Callable, load_cb: Callable) -> void:
	_savers[section] = save_cb
	_loaders[section] = load_cb
	if _pending.has(section):
		var data: Dictionary = _pending[section]
		_pending.erase(section)
		load_cb.call(data)


func unregister_section(section: StringName) -> void:
	_savers.erase(section)
	_loaders.erase(section)


func has_save() -> bool:
	return FileAccess.file_exists(path)


func delete_save() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	_pending.clear()


func build_save_data() -> Dictionary:
	var sections := {}
	# Keep sections nobody has claimed yet so they survive a resave.
	for k in _pending:
		sections[String(k)] = _pending[k]
	for k in _savers:
		var cb: Callable = _savers[k]
		if cb.is_valid():
			sections[String(k)] = cb.call()
	return {
		"format": FORMAT,
		"version": version,
		"saved_at": int(Time.get_unix_time_from_system()),
		"sections": sections,
	}


func save() -> Error:
	var text := JSON.stringify(build_save_data(), "\t")
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_string(text)
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	var err := DirAccess.rename_absolute(tmp, path)
	if err == OK:
		saved.emit(path)
	return err


func load() -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var text := FileAccess.get_file_as_string(path)
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		push_warning("RunForge: save file is not valid JSON (%s line %d): %s" % [json.get_error_message(), json.get_error_line(), path])
		return ERR_PARSE_ERROR
	var data: Dictionary = json.data
	if data.get("format", "") != FORMAT:
		return ERR_FILE_UNRECOGNIZED
	var file_version := int(data.get("version", 0))
	if file_version > version:
		push_warning("RunForge: save version %d is newer than this build (%d)" % [file_version, version])
		return ERR_FILE_UNRECOGNIZED
	if file_version < version:
		data = migrate(data, file_version)
	apply_save_data(data)
	loaded.emit(path)
	return OK


func apply_save_data(data: Dictionary) -> void:
	_pending.clear()
	var sections: Dictionary = data.get("sections", {})
	for k in sections:
		var key := StringName(k)
		if _loaders.has(key):
			var cb: Callable = _loaders[key]
			cb.call(sections[k])
		else:
			_pending[key] = sections[k]


## Override (or replace this service) to upgrade old saves. Return the upgraded data.
func migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data
