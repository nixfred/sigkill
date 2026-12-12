extends RefCounted
## One agent CLI the game started itself, and the only code that starts or stops a process
## for the guide (PRD section 6 execute exception, and the producer's clarification that
## the game may stop ONLY its own child, by the PID its own launch returned).
##
## It starts the command from an absolute path with an argument array, never through a
## shell, and reads its output without ever blocking: poll() takes what is there. stdout is
## kept up to a cap and the rest dropped; stderr is drained and dropped. stop() kills the
## child only while it is still ours: running, and not yet reaped, so its PID cannot have
## been reused. Godot's kill reaps it, so no zombie is left, and the PID is never asked
## about again afterwards (Godot would print an error).

## Bytes read from a pipe per call.
const READ_CHUNK := 65536
## Small internal cap on stderr kept for CLI flag-compatibility checks (never shown to players).
const STDERR_CAP := 4096
## Upper bound on post-exit drain iterations so an inherited grandchild fd can never loop forever.
const MAX_DRAIN_CHUNKS := 64

var pid := 0
## The exit code once the child has exited on its own, else -1.
var exit_code := -1

var _stdio: FileAccess
var _stderr: FileAccess
var _out := PackedByteArray()
var _err := PackedByteArray()
var _cap := 0
var _overflow := false
var _alive := false


## Starts `path` (absolute, executable) with `args`. With `close_stdin` the child sees end of
## input at once; its stdout then goes nowhere, so use it only for a child that writes its
## answer elsewhere. False if it could not start.
func start(path: String, args: PackedStringArray, close_stdin: bool, cap: int) -> bool:
	if _alive or not path.is_absolute_path():
		return false
	exit_code = -1
	_out = PackedByteArray()
	_err = PackedByteArray()
	_overflow = false
	var run := OS.execute_with_pipe(path, args, false)
	if run.is_empty():
		return false
	pid = run["pid"]
	_stdio = run["stdio"]
	_stderr = run["stderr"]
	_cap = cap
	_alive = true
	if close_stdin:
		_stdio.close()
		_stdio = null
	return true


## Writes raw bytes to the child's stdin pipe and flushes them. False if closed or empty.
func write_stdin(data: PackedByteArray) -> bool:
	if not _alive or _stdio == null or data.is_empty():
		return false
	_stdio.store_buffer(data)
	_stdio.flush()
	return true


## Reads what is there without waiting. True once the child has exited and its output has
## been drained; then exit_code holds its status.
func poll() -> bool:
	if not _alive:
		return true
	_read_some()
	if OS.is_process_running(pid):
		return false
	_drain_all()  # drain all buffered output written just before exit
	exit_code = OS.get_process_exit_code(pid)
	_close()
	return true


## True while the child is running and ours.
func is_alive() -> bool:
	return _alive


## Stops the child if it is still running: our own PID only, checked just before. Godot's
## kill reaps it. Safe to call at any time, any number of times.
func stop() -> void:
	if not _alive:
		return
	if OS.is_process_running(pid):
		OS.kill(pid)
	else:
		exit_code = OS.get_process_exit_code(pid)
	_close()


## What the child wrote to stdout, up to the cap.
func output() -> PackedByteArray:
	return _out


## True if the child wrote more to stdout than the cap kept.
func overflowed() -> bool:
	return _overflow


## ASCII diagnostic excerpt from stderr (for CLI flag compatibility fallback only; never displayed).
func stderr_text() -> String:
	var ascii := PackedByteArray()
	for b in _err:
		if b == 0x0A or b == 0x09 or (b >= 0x20 and b <= 0x7E):
			ascii.append(b)
	return ascii.get_string_from_ascii()


func _read_some() -> bool:
	var got_any := false
	if _stdio != null:
		var chunk := _stdio.get_buffer(READ_CHUNK)
		if not chunk.is_empty():
			got_any = true
			if not _overflow:
				var room := _cap - _out.size()
				if chunk.size() > room:
					_out.append_array(chunk.slice(0, room))
					_overflow = true
				else:
					_out.append_array(chunk)
	if _stderr != null:
		var err_chunk := _stderr.get_buffer(READ_CHUNK)
		if not err_chunk.is_empty():
			got_any = true
			var err_room := STDERR_CAP - _err.size()
			if err_room > 0:
				_err.append_array(err_chunk.slice(0, mini(err_chunk.size(), err_room)))
	return got_any


func _drain_all() -> void:
	for i in MAX_DRAIN_CHUNKS:
		if not _read_some():
			break


func _close() -> void:
	_alive = false
	if _stdio != null:
		_stdio.close()
		_stdio = null
	if _stderr != null:
		_stderr.close()
		_stderr = null


func _notification(what: int) -> void:
	# Freed while the child still runs or exited uncollected: stop or reap it so no zombie
	# survives. Only engine and other objects' calls here; a GDScript object cannot call its
	# own methods while freed.
	if what == NOTIFICATION_PREDELETE and _alive:
		if OS.is_process_running(pid):
			OS.kill(pid)
		else:
			OS.get_process_exit_code(pid)
		if _stdio != null:
			_stdio.close()
		if _stderr != null:
			_stderr.close()
