extends RefCounted
## SIGKILL's one settings file, user://settings.cfg (C16b): a Godot ConfigFile, versioned,
## holding everything the game keeps between launches, a section each:
##   [meta]         version=1
##   [privacy]      the AI opt-in, the roast announcer, real-machine data and the opener's
##                  real data (C39), read and written only by scripts/boot/guide_settings.gd
##   [controls] [binds] [video] [audio] [hud] [multiplayer]
##                  the settings screen's own, scripts/settings/game_settings.gd
## Reading is strict and quiet, as the C9 file's always was: at most MAX_BYTES of plain
## ASCII, and every line a comment, a [section] or key=value whose value is true, false, a
## number or a plain "string" with no quote or backslash inside. A key twice in a section,
## a section twice, anything else (Color(...), Object(...), Resource(...), a list or a
## dictionary) and the whole file counts as missing: nothing in it ever becomes an object,
## and a damaged file means the defaults and one more AI question, never a call without
## consent. Only text that passed that scan is handed to ConfigFile. A file from a newer
## version reads as missing and is overwritten only when the player saves. The C9 to C16
## file (plain key=value lines, no sections) is read by its old rules as version 0: its
## privacy answers carry over, and the next save writes version 1. A save goes to a
## temporary name in the same folder and is renamed over the old file; each writer replaces
## only its own sections and keeps every other one as it was read.

const DEFAULT_PATH := "user://settings.cfg"
const VERSION := 1
const MAX_BYTES := 4096
## Larger cap for progress and campaign saves (user://progress.cfg), which hold feats, unlocks,
## loadout choices and mission records across the whole arsenal.
const PROGRESS_MAX_BYTES := 65536
const BACKUP_SUFFIX := ".bak"
const META := "meta"
const PRIVACY := "privacy"
const PROGRESS_SECTIONS := ["progress", "feats", "unlocked", "loadout", "missions"]
const LEGACY_KEYS := ["ai_consent_source", "ai_consent", "roast_announcer"]
const NAME_LAST := 40
const STRING_LAST := 64
const NEWLINE := 0x0A
const CARRIAGE_RETURN := 0x0D
const PRINTABLE_FIRST := 0x20
const PRINTABLE_LAST := 0x7E
const HEADER := "; SIGKILL settings. The game writes this file; a line it cannot read resets the whole file to the defaults.\n"
## true, false, an integer, a decimal (Godot writes 1e-05 as is) or a plain "string".
const LITERAL := "^(true|false|-?[0-9]{1,10}|-?[0-9]{1,10}\\.[0-9]{1,17}(e[-+]?[0-9]{1,3})?|-?[0-9]{1,10}e[-+]?[0-9]{1,3}|\"[ !#-\\[\\]-~]{0,64}\")$"
const NAME := "^[a-z][a-z0-9_]*$"

static var _literal_regex: RegEx
static var _name_regex: RegEx


## Path of the rolling backup kept beside `path` for crash recovery.
static func backup_path(path: String) -> String:
	return path + BACKUP_SUFFIX


## Effective byte limit for `path` / `sections`: explicit `max_bytes` when positive, PROGRESS_MAX_BYTES
## for progress/mission saves, and MAX_BYTES for settings/privacy files.
static func limit_for(path: String, sections: Dictionary = {}, max_bytes: int = -1) -> int:
	if max_bytes > 0:
		return max_bytes
	if not sections.has(PRIVACY):
		for section in PROGRESS_SECTIONS:
			if sections.has(section):
				return PROGRESS_MAX_BYTES
		if path.get_file().to_lower().contains("progress"):
			return PROGRESS_MAX_BYTES
	return MAX_BYTES


## {section: {key: value}} with meta.version, from the file; {} when it is missing, damaged,
## from a newer version or not somewhere the game keeps settings. When `allow_backup` is true
## and the primary file is missing or damaged (never when it is a valid newer-version file),
## falls back to `<path>.bak` with [privacy] stripped so a damaged file never grants consent
## without asking.
static func read(path: String = DEFAULT_PATH, max_bytes: int = -1, allow_backup: bool = true) -> Dictionary:
	if not usable_path(path):
		return {}
	if FileAccess.file_exists(path):
		var primary := _read_one_status(path, max_bytes)
		if primary["status"] == "ok":
			return primary["doc"]
		if primary["status"] == "newer":
			return {}
	if allow_backup:
		var bak_path := backup_path(path)
		if FileAccess.file_exists(bak_path):
			var backup := _read_one_status(bak_path, max_bytes)
			if backup["status"] == "ok":
				var recovered: Dictionary = backup["doc"]
				recovered.erase(PRIVACY)
				if _has_backup_worthy_sections(recovered):
					return recovered
	return {}


## Replaces the given sections (each {key: value}, values bool, int, float or a plain
## string) and keeps every other section the file holds; a kept value the file could not
## read back (a hand-edited old file's) is left out rather than block the save. False, and
## nothing written, for a path the game does not keep settings in, a new value it could not
## read back, an oversized encoded file, or a failed write.
static func write_sections(path: String, sections: Dictionary, max_bytes: int = -1) -> bool:
	if not usable_path(path):
		return false
	for section in sections:
		if not (section is String) or not _name_ok(section) or not (sections[section] is Dictionary):
			return false
		for key in sections[section]:
			if not (key is String) or not _name_ok(key) or not value_ok(sections[section][key]):
				return false
	var limit := limit_for(path, sections, max_bytes)
	var primary := _read_one_status(path, limit) if FileAccess.file_exists(path) else {"status": "missing", "doc": {}}
	var doc: Dictionary = primary["doc"].duplicate(true) if primary["status"] == "ok" else read(path, limit)
	doc.erase(META)
	for section in sections:
		doc[section] = sections[section]
	var config := ConfigFile.new()
	config.set_value(META, "version", VERSION)
	for section in doc:
		if not (section is String) or not _name_ok(section) or not (doc[section] is Dictionary):
			continue
		for key in doc[section]:
			if not (key is String):
				continue
			var value = doc[section][key]
			if _name_ok(key) and value_ok(value):
				config.set_value(section, key, value)
	var payload := HEADER + config.encode_to_text()
	var payload_bytes := payload.to_utf8_buffer()
	if payload_bytes.size() > limit or not _ascii_ok(payload_bytes):
		return false
	var dir := ProjectSettings.globalize_path(path.get_base_dir())
	if not DirAccess.dir_exists_absolute(dir) and DirAccess.make_dir_recursive_absolute(dir) != OK:
		return false
	var target := ProjectSettings.globalize_path(path)
	var temporary := target + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var stored: bool = file.store_buffer(payload_bytes)
	file.flush()
	var err := file.get_error()
	var written_size := file.get_length()
	file.close()
	if not stored or err != OK or written_size != payload_bytes.size():
		DirAccess.remove_absolute(temporary)
		return false
	if primary["status"] == "ok" and _has_backup_worthy_sections(primary["doc"]) and FileAccess.file_exists(target):
		_write_backup(target)
	if DirAccess.rename_absolute(temporary, target) != OK:
		DirAccess.remove_absolute(temporary)
		return false
	return true


## True for a value the file can hold and read back: a bool, an int, a finite float, or a
## string of up to STRING_LAST printable ASCII characters with no quote or backslash.
static func value_ok(value: Variant) -> bool:
	match typeof(value):
		TYPE_BOOL, TYPE_INT:
			return true
		TYPE_FLOAT:
			return is_finite(value)
		TYPE_STRING:
			var s: String = value
			if s.length() > STRING_LAST:
				return false
			for i in s.length():
				var code := s.unicode_at(i)
				if code < PRINTABLE_FIRST or code > PRINTABLE_LAST or code == 0x22 or code == 0x5C:
					return false
			return true
	return false


## The game keeps its settings in user://; tests use an absolute path in a temporary
## folder. Never anywhere inside the project.
static func usable_path(path: String) -> bool:
	return path.begins_with("user://") or (path.begins_with("/") and not path.contains(".."))


static func _read_one_status(path: String, max_bytes: int) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"status": "bad", "doc": {}}
	var read_cap := max_bytes if max_bytes > 0 else PROGRESS_MAX_BYTES
	var bytes := file.get_buffer(read_cap + 1)
	file.close()
	if bytes.is_empty() or bytes.size() > read_cap or not _ascii_ok(bytes):
		return {"status": "bad", "doc": {}}
	var text := bytes.get_string_from_ascii()
	var lines := text.split("\n", false)
	var result := {}
	var has_section := false
	for line in lines:
		if line.strip_edges().begins_with("["):
			has_section = true
			result = _read_sections_status(text, lines)
			break
	if not has_section:
		var legacy := _read_legacy(lines)
		result = {"status": "bad" if legacy.is_empty() else "ok", "doc": legacy}
	if result["status"] == "ok":
		var effective_limit := limit_for(path, result["doc"], max_bytes)
		if bytes.size() > effective_limit:
			return {"status": "bad", "doc": {}}
	return result


static func _read_sections_status(text: String, lines: PackedStringArray) -> Dictionary:
	var literal := _get_literal_regex()
	var seen := {}
	var section := ""
	for line in lines:
		var s := line.strip_edges()
		if s.is_empty() or s.begins_with(";") or s.begins_with("#"):
			continue
		if s.begins_with("["):
			if not s.ends_with("]"):
				return {"status": "bad", "doc": {}}
			section = s.substr(1, s.length() - 2)
			if not _name_ok(section) or seen.has(section):
				return {"status": "bad", "doc": {}}
			seen[section] = {}
			continue
		var eq := s.find("=")
		if section == "" or eq <= 0:
			return {"status": "bad", "doc": {}}
		var key := s.substr(0, eq).strip_edges()
		var value := s.substr(eq + 1).strip_edges()
		if not _name_ok(key) or seen[section].has(key) or literal.search(value) == null:
			return {"status": "bad", "doc": {}}
		seen[section][key] = true
	var config := ConfigFile.new()
	if config.parse(text) != OK:
		return {"status": "bad", "doc": {}}
	if not config.has_section_key(META, "version"):
		return {"status": "bad", "doc": {}}
	var version = config.get_value(META, "version")
	if typeof(version) != TYPE_INT or version < 1:
		return {"status": "bad", "doc": {}}
	if version > VERSION:
		return {"status": "newer", "doc": {}}
	var doc := {}
	for name in config.get_sections():
		doc[name] = {}
		for key in config.get_section_keys(name):
			doc[name][key] = config.get_value(name, key)
	return {"status": "ok", "doc": doc}


## The C9 to C16 file: lines of key=value, # comments; each known key once, a line without
## "=" not at all. Only the privacy answers were ever in it.
static func _read_legacy(lines: PackedStringArray) -> Dictionary:
	var values := {}
	for line in lines:
		var s := line.strip_edges()
		if s.is_empty() or s.begins_with("#"):
			continue
		var eq := s.find("=")
		if eq <= 0:
			return {}
		var key := s.substr(0, eq).strip_edges()
		if not LEGACY_KEYS.has(key):
			continue
		if values.has(key):
			return {}
		values[key] = s.substr(eq + 1).strip_edges()
	return {META: {"version": 0}, PRIVACY: values}


static func _ascii_ok(bytes: PackedByteArray) -> bool:
	for b in bytes:
		if b != NEWLINE and b != CARRIAGE_RETURN and (b < PRINTABLE_FIRST or b > PRINTABLE_LAST):
			return false
	return true


static func _has_backup_worthy_sections(doc: Dictionary) -> bool:
	for section in doc:
		if section != META and section != PRIVACY and doc[section] is Dictionary:
			return true
	return false


static func _write_backup(target: String) -> bool:
	var src := FileAccess.open(target, FileAccess.READ)
	if src == null:
		return false
	var raw := src.get_buffer(src.get_length())
	src.close()
	if raw.is_empty():
		return false
	var bak := target + BACKUP_SUFFIX
	var bak_tmp := bak + ".tmp"
	var dst := FileAccess.open(bak_tmp, FileAccess.WRITE)
	if dst == null:
		return false
	var stored: bool = dst.store_buffer(raw)
	dst.flush()
	var err := dst.get_error()
	var written := dst.get_length()
	dst.close()
	if not stored or err != OK or written != raw.size():
		DirAccess.remove_absolute(bak_tmp)
		return false
	if DirAccess.rename_absolute(bak_tmp, bak) != OK:
		DirAccess.remove_absolute(bak_tmp)
		return false
	return true


static func _get_literal_regex() -> RegEx:
	if _literal_regex == null:
		_literal_regex = RegEx.create_from_string(LITERAL)
	return _literal_regex


static func _get_name_regex() -> RegEx:
	if _name_regex == null:
		_name_regex = RegEx.create_from_string(NAME)
	return _name_regex


static func _name_ok(name: String) -> bool:
	return name.length() <= NAME_LAST and _get_name_regex().search(name) != null
