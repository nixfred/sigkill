extends "res://scripts/ai/agent_adapter.gd"
## The player's Claude Code CLI as the guide: its own print mode, every tool off, no
## permission bypass. Each flag and the `claude --help` line (Claude Code 2.1.310) it
## relies on:
##   -p                         "-p, --print  Print response and exit (useful for pipes)"
##   --tools ""                 "--tools <tools...> ... Use "" to disable all tools"
##   --permission-mode dontAsk  "--permission-mode <mode>  Permission mode ... (choices:
##                              "acceptEdits", "auto", "bypassPermissions", "manual",
##                              "dontAsk", "plan")": deny anything not pre-approved, never
##                              acceptEdits, auto or bypassPermissions
##   --permission-prompts none  ""none" (nobody: anything that would prompt is denied
##                              automatically ...)"
##   --strict-mcp-config        "Only use MCP servers from --mcp-config, ignoring all other
##                              MCP configurations"; no --mcp-config is given, so none run
##   --safe-mode                "Start with all customizations (CLAUDE.md, skills, installed
##                              plugins, hooks, MCP servers, custom commands and agents ...)
##                              disabled ... Auth, model selection ... work normally"
##   --disable-slash-commands   "Disable all skills and commands"
##   --no-session-persistence   "Disable session persistence - sessions will not be saved to
##                              disk and cannot be resumed (only works with --print)"
##   --output-format text       "Output format (only works with --print): "text" (default)"
##   --system-prompt <preamble> "System prompt to use for the session": it replaces the
##                              default one, so the per-machine sections (working
##                              directory, environment, memory paths, git status) are
##                              never sent; only the game's fixed preamble is
## The prompt is the last argument, one element, and always starts with "Game stats:", so
## it can never be read as an option; stdin is left alone and nothing is written to it.

const COMMAND := "claude"
const Request = preload("res://scripts/ai/guide_request.gd")
const QuietJson = preload("res://scripts/ai/quiet_json.gd")
const FLAGS: PackedStringArray = [
	"-p",
	"--tools", "",
	"--permission-mode", "dontAsk",
	"--permission-prompts", "none",
	"--strict-mcp-config",
	"--safe-mode",
	"--disable-slash-commands",
	"--no-session-persistence",
	"--output-format", "text",
]
## Fallback text-mode flags for pre-2.1.310 Claude Code installs lacking --safe-mode or --permission-prompts.
const COMPAT_TEXT_FLAGS: PackedStringArray = [
	"-p",
	"--tools", "",
	"--permission-mode", "dontAsk",
	"--strict-mcp-config",
	"--disable-slash-commands",
	"--no-session-persistence",
	"--output-format", "text",
]
## Stream-JSON flags for real windowed runs: feeds one NDJSON user turn on stdin and stops as
## soon as the result event arrives, avoiding the 3 s–60 s piped-stdin EOF stall in real `claude -p`.
const STREAM_FLAGS: PackedStringArray = [
	"-p",
	"--tools", "",
	"--permission-mode", "dontAsk",
	"--permission-prompts", "none",
	"--strict-mcp-config",
	"--safe-mode",
	"--disable-slash-commands",
	"--no-session-persistence",
	"--effort", "low",
	"--input-format", "stream-json",
	"--output-format", "stream-json",
	"--verbose",
]
## Compatibility stream-JSON flags without 2.1.310+ --safe-mode / --permission-prompts / --effort.
const COMPAT_STREAM_FLAGS: PackedStringArray = [
	"-p",
	"--tools", "",
	"--permission-mode", "dontAsk",
	"--strict-mcp-config",
	"--disable-slash-commands",
	"--no-session-persistence",
	"--input-format", "stream-json",
	"--output-format", "stream-json",
	"--verbose",
]

enum ProtocolMode { STREAM_FULL, STREAM_COMPAT, TEXT_FULL, TEXT_COMPAT }

## Stream-JSON mode avoids piped-stdin EOF stalls in real `claude -p` (Godot's execute_with_pipe
## shares one handle for stdin and stdout). Enabled by default in real windowed sessions; off
## under --headless so stub CLI tests keep the documented C9b text-mode argv and open-stdin checks.
var stream_json := DisplayServer.get_name() != "headless"

var _mode: ProtocolMode = ProtocolMode.TEXT_FULL
var _mode_locked := false
var _retries_left := 0
var _stream_cursor := 0
var _stream_assistant := ""


func adapter_name() -> String:
	return COMMAND


func _effective_mode() -> ProtocolMode:
	if _mode_locked:
		return _mode
	return ProtocolMode.STREAM_FULL if stream_json else ProtocolMode.TEXT_FULL


func _is_stream_mode() -> bool:
	var mode := _effective_mode()
	return mode == ProtocolMode.STREAM_FULL or mode == ProtocolMode.STREAM_COMPAT


func arguments(request: RefCounted, _workdir: String) -> PackedStringArray:
	var mode := _effective_mode()
	var args: PackedStringArray
	match mode:
		ProtocolMode.STREAM_FULL:
			args = STREAM_FLAGS.duplicate()
			args.append_array(PackedStringArray(["--system-prompt", request.preamble()]))
		ProtocolMode.STREAM_COMPAT:
			args = COMPAT_STREAM_FLAGS.duplicate()
			args.append_array(PackedStringArray(["--system-prompt", request.preamble()]))
		ProtocolMode.TEXT_COMPAT:
			args = COMPAT_TEXT_FLAGS.duplicate()
			args.append_array(PackedStringArray(["--system-prompt", request.preamble(), request.user_message()]))
		_:
			args = FLAGS.duplicate()
			args.append_array(PackedStringArray(["--system-prompt", request.preamble(), request.user_message()]))
	return args


func _begin(request: RefCounted) -> String:
	if not _mode_locked:
		_mode = ProtocolMode.STREAM_FULL if stream_json else ProtocolMode.TEXT_FULL
	_retries_left = 2
	_stream_cursor = 0
	_stream_assistant = ""
	return super._begin(request)


func _after_start(request: RefCounted) -> void:
	if _is_stream_mode() and _process != null:
		var turn := {
			"type": "user",
			"message": {
				"role": "user",
				"content": request.user_message(),
			},
		}
		_process.write_stdin((JSON.stringify(turn) + "\n").to_utf8_buffer())


func _step() -> Dictionary:
	if _process == null:
		return {}
	if _is_stream_mode():
		var exited := _process.poll()
		var ready := _consume_stream_lines(_process.output(), exited)
		if not ready.is_empty():
			_mode_locked = true
			if _process != null:
				_process.stop()
				_process = null
			_clear_active()
			return ready
		if not exited:
			return {}
		if _process.exit_code != 0 and _try_compat_fallback(_process):
			return {}
		var exit_code := _process.exit_code
		var fallback_text := _stream_assistant
		_process = null
		_clear_active()
		if exit_code == 0 and not fallback_text.is_empty():
			_mode_locked = true
			var answer := clean_answer(fallback_text.to_utf8_buffer(), _t.answer_max_chars)
			return result(answer != "", answer, "" if answer != "" else "empty")
		return result(false, "", "agent_error" if exit_code != 0 else "empty")
	if not _process.poll():
		return {}
	if _process.exit_code != 0 and _try_compat_fallback(_process):
		return {}
	if _process.exit_code == 0:
		_mode_locked = true
	var done := _finish(_process)
	_process = null
	_clear_active()
	return done


func _abort() -> void:
	_retries_left = 0
	_stream_cursor = 0
	_stream_assistant = ""
	super._abort()


## Consumes complete NDJSON lines from `raw`; returns a finished result on the `result` event.
func _consume_stream_lines(raw: PackedByteArray, include_tail: bool) -> Dictionary:
	var n := raw.size()
	while _stream_cursor < n:
		var nl := raw.find(0x0A, _stream_cursor)
		if nl < 0:
			if not include_tail:
				break
			nl = n
		var end := nl
		if end > _stream_cursor and raw[end - 1] == 0x0D:
			end -= 1
		var line := raw.slice(_stream_cursor, end)
		_stream_cursor = mini(nl + 1, n)
		if line.is_empty():
			continue
		var parsed := QuietJson.parse(line)
		if not parsed[0] or not (parsed[1] is Dictionary):
			continue
		var ev: Dictionary = parsed[1]
		var kind = QuietJson.field(ev, "type")
		if kind == "assistant":
			var blocks = QuietJson.field(QuietJson.field(ev, "message"), "content")
			if blocks is Array:
				for block in blocks:
					if QuietJson.field(block, "type") == "text":
						var piece = QuietJson.field(block, "text")
						if piece is String and not (piece as String).is_empty():
							_stream_assistant += piece
		elif kind == "result":
			if QuietJson.field(ev, "is_error") == true:
				return result(false, "", "agent_error")
			var raw_res = QuietJson.field(ev, "result")
			var source: String = raw_res if raw_res is String and not (raw_res as String).is_empty() else _stream_assistant
			var answer := clean_answer(source.to_utf8_buffer(), _t.answer_max_chars)
			return result(answer != "", answer, "" if answer != "" else "empty")
	return {}


## Retries once with fewer bleeding-edge flags when an older Claude Code rejects a newer option.
func _try_compat_fallback(failed: Process) -> bool:
	if _retries_left <= 0 or _active_request == null:
		return false
	var err := failed.stderr_text()
	if not _is_flag_error(err):
		return false
	var next := _next_compat_mode(err)
	if next < 0:
		return false
	_retries_left -= 1
	_mode = next as ProtocolMode
	_mode_locked = true
	_stream_cursor = 0
	_stream_assistant = ""
	_process = Process.new()
	if not _process.start(command_path, arguments(_active_request, _active_workdir), closes_stdin(), stdout_cap()):
		_process = null
		return false
	_after_start(_active_request)
	return true


func _next_compat_mode(stderr_text: String) -> int:
	var low := stderr_text.to_lower()
	match _effective_mode():
		ProtocolMode.STREAM_FULL:
			if low.contains("input-format") or low.contains("stream-json"):
				return ProtocolMode.TEXT_COMPAT
			return ProtocolMode.STREAM_COMPAT
		ProtocolMode.STREAM_COMPAT:
			return ProtocolMode.TEXT_COMPAT
		ProtocolMode.TEXT_FULL:
			return ProtocolMode.TEXT_COMPAT
	return -1


static func _is_flag_error(stderr_text: String) -> bool:
	var low := stderr_text.to_lower()
	if low.is_empty():
		return false
	for token in ["unknown option", "unrecognized option", "invalid option", "unknown argument", "unexpected argument", "unknown flag"]:
		if low.contains(token):
			return true
	return false
