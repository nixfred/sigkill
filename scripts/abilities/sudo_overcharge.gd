extends Node
## Root vs user and sudo overcharge (C22, PRD 5.3 and 5.2), the player's ability. Every
## life starts as user ("user$" on the HUD). Kills in one life earn a sudo charge (the rules:
## scripts/abilities/sudo_state.gd, the numbers: resources/sudo_overcharge.tres); Z (rebindable
## in the settings) spends it: the HUD shows the cosmetic "[sudo] password for user: ********"
## for a moment and then "root#" for the root time, while the weapon in hand, whichever it is,
## hits harder and spends no ammo, and glows root's red. One of these lives under the player
## (scripts/player.gd makes it), beside SIGSTOP and code-rain vision.
##
## Alone it is all here: this player's own dummy kills count (the arena tells it,
## local_kill()), a press with a charge starts root, and its timer ends it. In a match the
## host owns it, as every other rule: kills count only as the host credits them, a press is
## only a request (the intent signal, sent by scripts/net/net_session.gd) and root starts and
## ends only on the host's word (take_host()); the host alone applies the harder hits and the
## free ammo where it judges shots. This side shows the host's word and counts its root down
## between words. Root also ends at a death, at a respawn and on leaving a match.
##
## Fiction only: nothing real is run, called or read. No sudo command exists anywhere in the
## game; "user" is a fixed word, never the name of anyone on this machine.

## Root came on (the password line first), and went off.
signal activated
signal ended
## A sudo charge was earned.
signal granted
## In a match: this player asks the host to start root.
signal intent

const TuningScript = preload("res://scripts/abilities/sudo_overcharge_tuning.gd")
const SudoState = preload("res://scripts/abilities/sudo_state.gd")
const SfxSynth = preload("res://scripts/sfx_synth.gd")
const SettingsApply = preload("res://scripts/settings/settings_apply.gd")
const DEFAULT_TUNING_PATH := "res://resources/sudo_overcharge.tres"

## A SudoOverchargeTuning; null for resources/sudo_overcharge.tres. Set before the node
## enters the tree.
var tuning: Resource = null
## The session beside the arena (scripts/net/net_session.gd), set by it when it attaches.
var session: Node = null
## The rules: this player's own alone, in a match a copy of the host's word.
var state: SudoState

var _t: TuningScript
var _press := false
var _was_online := false
## In a match: the host's authoritative root state, tracked separately from local countdown ticks.
var _host_root := false
var _password_left := 0.0
var _sfx: AudioStreamPlayer

static var _sfx_streams := {}


static func usable_tuning(candidate: Resource) -> TuningScript:
	if candidate is TuningScript:
		var issues: PackedStringArray = candidate.problems()
		if issues.is_empty():
			return candidate
		for issue in issues:
			push_warning("sudo overcharge tuning: " + issue + "; using the shipped tuning instead")
	var shipped = load(DEFAULT_TUNING_PATH)
	if shipped is TuningScript and shipped.problems().is_empty():
		return shipped
	return TuningScript.new()


func _ready() -> void:
	_t = usable_tuning(tuning)
	state = SudoState.new(_t)
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "SudoSfx"
	_sfx.bus = _effects_bus()
	_sfx.volume_db = -2.0
	add_child(_sfx)


func _exit_tree() -> void:
	if _sfx != null and is_instance_valid(_sfx):
		_sfx.stop()


func tuning_in_use() -> TuningScript:
	return _t


## Z: spend a sudo charge on root. Taken on the next physics frame. Nothing with no charge,
## while root, derezzed or with the player's input stopped.
func press() -> void:
	_press = true


func is_root() -> bool:
	return state.is_root()


func charges() -> int:
	return state.charges


func root_left() -> float:
	return state.root_left


## How hard the weapon in hand hits now, as a multiple of its own damage.
func damage_scale() -> float:
	return state.damage_scale()


## True while the cosmetic password line shows, just after root starts.
func showing_password() -> bool:
	return _password_left > 0.0


## A daemon of this arena derezzed by this player, alone: a kill toward the next charge. In a
## match only the host's word counts.
func local_kill() -> void:
	if not _online() and state.kill():
		_play_sfx("sudo_charge")
		granted.emit()


## A death: root over, the streak and every unused charge gone (in a match the host does the
## same and says so).
func on_death() -> void:
	var was := _host_root if _online() else state.is_root()
	_host_root = false
	state.die()
	_password_left = 0.0
	if was:
		_play_sfx("sudo_expire")
		ended.emit()


## A respawn: root over, the charges kept.
func end_root() -> void:
	var was := _host_root if _online() else state.is_root()
	_host_root = false
	_password_left = 0.0
	var state_was := state.end_root()
	if was or state_was:
		_play_sfx("sudo_expire")
		ended.emit()


## The host's word in a match: this player's sudo charges and the root it has left (0: user).
## A word handed over by the session (an arena back from an R reload) counts as the match
## already seen, so the first frame's change to online never wipes it.
func take_host(charges_now: int, left: float) -> void:
	_was_online = _online()
	var was := _host_root
	var had := state.charges
	_host_root = left > 0.0
	state.charges = charges_now
	state.root_left = left
	if charges_now > had:
		_play_sfx("sudo_charge")
		granted.emit()
	if _host_root and not was:
		_password_left = _t.password_s
		_play_sfx("sudo_activate")
		activated.emit()
	elif was and not _host_root:
		_password_left = 0.0
		_play_sfx("sudo_expire")
		ended.emit()


func _physics_process(_delta: float) -> void:
	var real := 1.0 / maxf(float(Engine.physics_ticks_per_second), 1.0)
	var player := get_parent()
	var alive: bool = player == null or player.get("alive") != false
	var blocked: bool = player != null and player.get("input_blocked") == true
	var online := _online()
	if online != _was_online:
		# A match starting or ending: a fresh user either way (in a match the host's word
		# follows).
		_was_online = online
		on_death()
	var pressed := _press
	_press = false
	if pressed and alive and not blocked and state.can_activate():
		if online:
			intent.emit()  # only a request: the host decides
		elif state.activate():
			_password_left = _t.password_s
			_play_sfx("sudo_activate")
			activated.emit()
	if online:
		_password_left = maxf(_password_left - real, 0.0)
		# Count down visually between host words without expiring locally before the host says so.
		if _host_root:
			state.root_left = maxf(state.root_left - real, 0.001)
		else:
			state.root_left = 0.0
	else:
		var paused := get_tree() != null and get_tree().paused
		if not blocked and not paused:
			_password_left = maxf(_password_left - real, 0.0)
			if state.tick(real):
				_play_sfx("sudo_expire")
				ended.emit()


func _online() -> bool:
	return session != null and is_instance_valid(session) and session.has_method("is_online") and session.is_online()


func _play_sfx(method_name: String) -> void:
	if _sfx == null or not is_instance_valid(_sfx) or not _sfx.is_inside_tree():
		return
	var stream := _sfx_stream(method_name)
	if stream == null:
		return
	_sfx.stream = stream
	_sfx.play()


static func _effects_bus() -> StringName:
	return SettingsApply.EFFECTS if AudioServer.get_bus_index(SettingsApply.EFFECTS) >= 0 else &"Master"


static func _sfx_stream(method_name: String) -> AudioStreamWAV:
	if _sfx_streams.has(method_name):
		return _sfx_streams[method_name]
	var stream: AudioStreamWAV = null
	var sfx_cls: Script = SfxSynth
	for info in sfx_cls.get_script_method_list():
		if info.get("name", "") == method_name:
			var req: int = info.get("args", []).size() - info.get("default_args", []).size()
			if req == 0:
				var made: Variant = sfx_cls.call(method_name)
				if made is AudioStreamWAV:
					stream = made
			break
	_sfx_streams[method_name] = stream
	return stream
