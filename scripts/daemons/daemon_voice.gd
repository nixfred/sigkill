class_name DaemonVoice
extends Node3D
## A daemon's or a piece of ICE's own sounds in the arena (C42): its tell, its strike, a hit landing on it and its
## death, in its type's voice (scripts/sfx_synth.gd, daemon_voice(): rogue.d, the zombie, the runaway's swarm, a wall, a
## node, the hunter), from where it is, on the Effects bus (so the Effects and Master volumes rule it). It sits under
## the daemon or the piece and goes where it goes. Its owner tells it of hits and deaths (hit(), death()); the tell and
## the strike it hears for itself, from the owner's brain (scripts/fight/daemon_brain.gd, or the hunter's) entering
## those states, so a joiner's copy of the host's daemon says the same as the host's. A hit sounds at most once in
## HIT_GAP_S, so a stream of small hits (a beam) never machine-guns. Each type's sounds are made once a run.

const SfxSynth = preload("res://scripts/sfx_synth.gd")
const SettingsApply = preload("res://scripts/settings/settings_apply.gd")

## Linear volumes for each kind of sound; how far a voice carries (metres) and its size (unit_size).
const VOLUMES := {"tell": 0.5, "strike": 0.62, "hit": 0.45, "death": 0.72}
const REACH_M := 70.0
const UNIT_M := 7.0
const HIT_GAP_S := 0.07
const MAX_SAID := 64
const ELITE_PITCH_SCALE := 0.78
const ELITE_DB_BOOST := 2.0

## Its type: a DaemonArt.ai_kind ("rogue", "zombie", "swarm", "barrier", "node", "hunter").
var kind := "rogue"
## The owner's brain, or null (walls and nodes, and practice's dummies still have one that never attacks). Untyped on
## purpose, so the hunter's fits.
var brain = null

var _call: AudioStreamPlayer3D
var _hurt: AudioStreamPlayer3D
var _last_state := -1
var _last_hit := -1.0
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
## What it said, in order, for the checks: [[seconds, what], ...].
var said: Array = []

static var _made := {}


func _init() -> void:
	name = "Voice"
	_rng.randomize()


func _ready() -> void:
	_call = _player("Call", 2)
	_hurt = _player("Hurt", 4)
	for what in SfxSynth.DAEMON_WHATS:
		sound(kind, what)


func _exit_tree() -> void:
	if is_instance_valid(_call):
		_call.stop()
	if is_instance_valid(_hurt):
		_hurt.stop()


## Every type's sounds made now (the arena does this as it loads, so no round's start waits on them).
static func prewarm() -> void:
	for of_kind in SfxSynth.DAEMON_KINDS:
		for what in SfxSynth.DAEMON_WHATS:
			sound(of_kind, what)


## Kind `kind`'s `what`, canonicalised and made once a run.
static func sound(of_kind: String, what: String) -> AudioStreamWAV:
	var canon: String = SfxSynth.daemon_voice_key(of_kind)
	var clean_what: String = what if SfxSynth.DAEMON_WHATS.has(what) else "hit"
	var key := canon + ":" + clean_what
	if not _made.has(key):
		_made[key] = SfxSynth.daemon_voice(canon, clean_what)
	return _made[key]


## A hit landed on it (not a quiet one).
func hit() -> void:
	if _last_hit >= 0.0 and _clock - _last_hit < HIT_GAP_S:
		return
	_last_hit = _clock
	_say(_hurt, "hit")


## It died: its death, over whatever it was saying.
func death() -> void:
	if is_instance_valid(_call):
		_call.stop()
	_say(_hurt, "death")


## Called when a tell is interrupted (ping stagger, chmod 000 freeze, SIGHUP hangup): cuts the tell cleanly
## and plays a crisp short-circuit interrupt cue.
func interrupt() -> void:
	if is_instance_valid(_call):
		_call.stop()
	if not is_inside_tree() or not is_instance_valid(_hurt):
		return
	var chirp := SfxSynth.hit_refused()
	if _hurt.stream != chirp:
		_hurt.stream = chirp
	_hurt.pitch_scale = _rng.randf_range(1.12, 1.24)
	_hurt.volume_db = SfxSynth.volume_db(0.5)
	_hurt.play()


func _physics_process(delta: float) -> void:
	_clock += delta
	if brain == null or not is_instance_valid(brain):
		return
	var state: int = brain.state
	if state == _last_state:
		return
	var prev := _last_state
	_last_state = state
	if prev == DaemonBrain.State.TELL and state != DaemonBrain.State.STRIKE:
		if is_instance_valid(_call):
			_call.stop()
	if state == DaemonBrain.State.TELL:
		_say(_call, "tell")
	elif state == DaemonBrain.State.STRIKE:
		_say(_call, "strike")
	elif state == DaemonBrain.State.DOWN:
		if is_instance_valid(_call):
			_call.stop()


func _say(player: AudioStreamPlayer3D, what: String) -> void:
	if not is_inside_tree() or not is_instance_valid(player):
		return
	var stream := sound(kind, what)
	if player.stream != stream:
		player.stream = stream
	var is_elite: bool = brain != null and is_instance_valid(brain) and brain.get("elite") == true
	var pitch := _rng.randf_range(0.92, 1.08)
	var db := SfxSynth.volume_db(float(VOLUMES.get(what, 0.5)))
	if is_elite:
		pitch *= ELITE_PITCH_SCALE
		db += ELITE_DB_BOOST
	player.pitch_scale = pitch
	player.volume_db = db
	player.play()
	if said.size() >= MAX_SAID:
		said.pop_front()
	said.append([_clock, what])


func _player(node_name: String, polyphony: int = 1) -> AudioStreamPlayer3D:
	var player := AudioStreamPlayer3D.new()
	player.name = node_name
	player.bus = SettingsApply.bus_or_master(SettingsApply.EFFECTS)
	player.max_polyphony = polyphony
	player.max_distance = REACH_M
	player.unit_size = UNIT_M
	player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(player)
	return player
