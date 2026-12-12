extends CharacterBody3D
## First-person player: WASD + mouse look, jump and slide, plus a small arsenal (C16):
## the hitscan terminal cannon in slot 1 and SIGTERM, the polite shotgun, in slot 2.
##
## Movement feel lives in one resource: scripts/movement_tuning.gd, with the default
## instance in resources/movement_tuning.tres. Every movement and camera number comes
## from it. All motion is scaled by delta, so it feels the same at any physics rate.
## Weapons work the same way: each is a WeaponDef (scripts/weapons/weapon_def.gd, one .tres
## per weapon: resources/terminal_cannon.tres, resources/sigterm.tres), the loadout and
## swap timing are resources/arsenal.tres, and what the player holds, its ammo, swap and
## reload live in scripts/weapons/inventory.gd. Effects are scripts/cannon_fx.gd and the
## synthesised sounds scripts/sfx_synth.gd. 1 to 9 pick a weapon, the wheel cycles, Q
## swaps back, E reloads; no shot goes off while a weapon is drawn or reloaded.
##
## Mouse rules: the mouse is captured only after the player clicks into the window.
## Esc, or the window losing focus, releases it. The game never grabs the mouse on
## its own and never steals focus. Esc also asks the HUD for the menu (C16b).
##
## The SIGKILL rail rifle (C17), slot 3: the ult. Its meter fills from what the other
## weapons do (solo: damage and kills on this machine's dummies; in a match only the host's
## confirmed results, which the session hands in), stays across swaps and empties when it
## fires, and a death or a new round resets it. Fire with the meter full charges for the
## rail's charge_s with a growing glow, then one ray pierces every target on the line up to
## the first wall. A rail kill with the hit in the target's head zone emits rail_kill(true),
## which the round HUD calls out as "kill -9".
##
## SIGSTOP bullet time (C18): F, its own meter, kept by the node scripts/abilities/sigstop.gd
## makes under the player. Solo it slows the world and hands the player its own time for
## each frame (player_step()), so the player keeps close to full speed: every step here runs
## on that time, and the body's velocity is scaled to it for the move. In a match nothing
## global slows; while the host says SIGSTOP is on, shots go steady: zero spread, zero
## recoil. A death empties its meter.
##
## The fork bomb (C19), slot 4: fire with it drawn throws one on an arc, and G throws one
## without drawing it (its own interval and its two bombs alone count). Solo the throw is its
## own chain here (scripts/weapons/fork_bomb.gd), and its blasts hurt this arena's daemons
## in their radius with nothing of the level in between; in a match only the intent goes to
## the session (throw_intent) and the host runs the chain. The first blast of each throw of
## this player is the ":(){ :|:& };:" callout (fork_bomb_burst). A new round gives the bombs
## back, as a new life does.
##
## Code-rain vision (C21): hold V, its own meter, kept by the node
## scripts/abilities/code_rain_vision.gd makes under the player beside SIGSTOP. Enemy bodies
## in range show as glyph silhouettes through walls, on this screen only; a death or a
## respawn turns it off and leaves its meter as it was. Shots are untouched.
##
## Root vs user and sudo overcharge (C22): Z, kept by the node scripts/abilities/sudo_overcharge.gd
## makes under the player. Every life starts as user; kills in one life earn a sudo charge
## (alone, this arena's daemons going down; in a match, the host's credit). While root the
## weapon in hand, whichever it is, hits damage_scale times harder and spends nothing from its
## magazine or bombs, and every viewmodel and the muzzle flash glow root's red. Its share of
## the ult meter is what the hit would have been at user's strength: root fills it no faster.
## In a match the host applies all of it to players; this side only shows it.
##
## grep (C25), slot 6: the seeker. While it is in hand and the aim is held (or toggled), the
## node scripts/weapons/grep_lock.gd makes under the player builds a lock on the target nearest
## the crosshair in its narrow cone and marks it (up to 3, 5 as root, whose locks build twice as
## fast); each completed mark is the round's "grep" callout. A shot spends every mark: one dart
## per mark homes on it (scripts/weapons/seeker_volley.gd), or one flies straight with none.
## Alone the darts run here against this arena's daemons; in a match only the intent goes,
## with the marks' player ids as its claims, and the host decides which it believes. Putting
## grep away, a death and a respawn drop every mark.
##
## The rm -rf cannon (C26), slot 7: fire winds it up first (the rail's charge, C17: charge_s,
## half that as root), with the weapon's charge prompt typed out on the strip; letting go does
## not stop it, but putting it away, dying or respawning does, with nothing spent. Through the
## wind-up and move_slow_s after the shot the player moves at move_scale of its pace and starts
## no slide. The shot is one slow slug (scripts/weapons/rm_slug.gd) that blasts where it stops;
## alone the blast hurts this arena's daemons in its radius with nothing of the level between
## (the player has no health alone, so its own share of the blast is a match's), in a match only
## the intent goes and the host judges everyone in the radius, the shooter too. Each blast of
## this player's is the round's "rm -rf" callout (rm_blast).
##
## cron mines (C27), slot 8: fire places a mine (scripts/weapons/cron_mine.gd) on the surface
## aimed at within the weapon's placement range, or at the feet. Alone the player runs it: its
## runs hurt this arena's daemons in reach (never the player), and it keeps running whatever the
## player does, until its job is done; a new round clears them. The crontab holds crontab_limit
## jobs: one more removes the oldest, and the strip notes it. In a match only the intent goes; the
## host places, schedules and judges every mine, and hands this player its own (take_mine) for the
## strip's count. The first run of each of this player's mines is the round's "cron" callout.
##
## ICEbreakers (I2): U runs the loaded breaker and Y loads the next kind; the presses go to the arena's
## breaker director (scripts/ice/breaker_director.gd, `breakers`), which keeps them and decides. The
## player only says where it looks from and along (eye_position(), aim_direction()).
##
## The second bank (C29): keys 1 to 9 draw slots 1 to 9; with the bank key held (Shift, rebindable as
## "weapon bank 2") they draw slots 10 to 18; Q and the wheel reach every slot of both banks.
##
## chmod 000 (C29), slot 10 (Shift+1): fire held runs the freeze beam, a tick every fire_cooldown while
## its coolant lasts (the inventory's tank). Each tick casts one ray along the aim to fire_range and gives
## what it meets that many seconds of beam: alone and hosting this arena's daemons and ICE take it here
## (their freeze meters, scripts/weapons/frost.gd); in a match the intent goes as for any shot, and the
## host judges the players it meets (and a joiner's daemons and ICE). The beam is drawn continuously
## (scripts/weapons/freeze_beam.gd); a freeze this beam made plays the weapon's hit sound. Never a shot:
## no damage, no accuracy. In a match the host's word freezes this player too (take_frost()): its pace
## falls as its meter fills, and frozen it cannot move, jump, slide, fire, throw, draw or reload, only
## look round, until it thaws.
##
## pipe | (C30), slot 11 (Shift+2): a click runs one chain while its buffer is not blocked (the inventory's
## pipe buffer). One ray along the aim to fire_range meets the first target; the chain arcs on from it
## (scripts/weapons/pipe_chain.gd, over this arena's daemons and ICE and, in a match, the other players'
## avatars) and is drawn racing link to link (scripts/weapons/pipe_arc.gd). Alone and hosting, this arena's
## daemons and ICE on it take their links here (a joiner's copies take nothing: the host judges); in a
## match the intent goes as for any shot, and the host judges the players on it (and a joiner's whole
## chain). The host's own chain is the one built here (pipe_last()), so its judgement never sees an arena
## this chain's own hits already changed.
##
## /dev/null (C31), slot 12 (Shift+3): a click throws the device (the fork bomb's throw: from just in front
## of the eyes along the aim, one charge spent); alone its hole runs here (scripts/weapons/dev_null_hole.gd),
## this player's own hits on what it holds (hole_judge()), its discards the round HUD's "> /dev/null"; in a
## match the intent goes as any throw does and the host runs it. Every other player's open hole drags this
## player toward its core (_drag_by_holes(): level, under a run, never its own, never spawn-protected).
##
## SIGHUP (C32), slot 13 (Shift+4): a click throws the device the same way (one charge spent); alone its burst
## runs here (scripts/weapons/sighup_burst.gd), its catches the round HUD's "kill -HUP" callout; in a match
## the intent goes as any throw does and the host runs it. Another player's burst catching this player (the
## host's word) confuses it on this screen alone for a moment (take_hup(): hup_left, the HUD's glitch, the
## crosshair as drawn drifting, the AI link "hung up"). It never inverts, slows or takes away a control and
## never moves the aim: only what is drawn is confused.
##
## Settings (C16b, scripts/settings/game_settings.gd) the player reads: invert Y for the
## mouse and the right stick alike, the mouse and aim-down-sights sensitivity multipliers,
## hold or toggle for crouch (X) and aim (right mouse), the field of view, screen shake (the
## camera jolt of a shot, which never moves the aim, and the head bob) and motion blur (the
## view stretching wider at speed). Every default is the movement tuning as it shipped.

const Palette = preload("res://scripts/palette.gd")
const Controls = preload("res://scripts/controls.gd")
const Tuning = preload("res://scripts/movement_tuning.gd")
const DEFAULT_TUNING_PATH := "res://resources/movement_tuning.tres"
const CannonFx = preload("res://scripts/cannon_fx.gd")
const Sfx = preload("res://scripts/sfx_synth.gd")
const WeaponDefScript = preload("res://scripts/weapons/weapon_def.gd")
const Arsenal = preload("res://scripts/weapons/arsenal_tuning.gd")
const Inventory = preload("res://scripts/weapons/inventory.gd")
const DEFAULT_ARSENAL_PATH := "res://resources/arsenal.tres"
const SettingsApply = preload("res://scripts/settings/settings_apply.gd")
const Sigstop = preload("res://scripts/abilities/sigstop.gd")
const CodeRainVision = preload("res://scripts/abilities/code_rain_vision.gd")
## The viewmodels' fixed projection (A4): they are drawn as at this field of view whatever the
## camera's (the setting, the speed kick, aiming), and shrunk toward the eye by VIEWMODEL_SHRINK,
## which looks the same from the eye but keeps every model inside the player's own radius, so a
## barrel never pokes into a wall. The camera's near plane comes in to keep them in view.
const VIEWMODEL_FOV_DEGREES := 80.0
const VIEWMODEL_SHRINK := 0.25
const VIEWMODEL_NEAR_M := 0.01
## Downed in co-op (W6): the eye's height over the body's origin at a full slump, and the view's lean.
const SLUMP_HEAD_M := -0.45
const SLUMP_ROLL_DEGREES := 16.0
## A seat's stand-in for a game action it has no key for (W6): an action with no events, made while co-op runs.
const NO_ACTION := &"coop_none"
## How far a daemon's hit jolts the view alone (C27b), in metres, when screen shake is on.
const HIT_SHAKE_M := 0.035
const SudoOvercharge = preload("res://scripts/abilities/sudo_overcharge.gd")
const ForkBomb = preload("res://scripts/weapons/fork_bomb.gd")
const ForkVolley = preload("res://scripts/weapons/fork_volley.gd")
const GrepLock = preload("res://scripts/weapons/grep_lock.gd")
const SeekerVolley = preload("res://scripts/weapons/seeker_volley.gd")
const RmSlug = preload("res://scripts/weapons/rm_slug.gd")
const CronMine = preload("res://scripts/weapons/cron_mine.gd")
const PingPulseScript = preload("res://scripts/weapons/ping_pulse.gd")
const FreezeBeamScript = preload("res://scripts/weapons/freeze_beam.gd")
const PipeArcScript = preload("res://scripts/weapons/pipe_arc.gd")
const DevNullHoleScript = preload("res://scripts/weapons/dev_null_hole.gd")
const SighupBurstScript = preload("res://scripts/weapons/sighup_burst.gd")
## pipe |'s chain (C30): the level's own layer, which a chain never arcs through.
const LEVEL_MASK := 1
## A daemon's middle, above its feet: where a blast aims at it.
const DUMMY_MIDDLE_M := 0.9
## The feats (C33): a pipe chain landing on this many links, one fork bomb's tree derezzing this many.
const CHAIN_FEAT_LINKS := 3
const BOMB_FEAT_KILLS := 3
## A throw leaves this far in front of the eyes, or this far short of a wall nearer than that.
const THROW_AHEAD_M := 0.4
const THROW_CLEAR_M := 0.1
## Added to the host's remaining reload or draw time when this side's has to wait for it:
## three physics frames at 60 Hz.
const TIMING_MARGIN_S := 0.05
## A charge or wind-up counts as done within this many seconds: a sum of physics steps can leave
## a hair over 0, which would hold the shot a frame past its time (C26).
const CHARGE_EPS := 0.000001

## Emitted after each shot. `hit_target` is true when the ray struck a target.
signal shot_fired(hit_target: bool)
## A shot met a target that refused it (P2: M7's shell, anything but kill -9): the HUD shows the blocked marker. At most
## once a frame, however many pellets or links met it.
signal shot_refused
## Emitted with each shot's origin, aim direction in world space and weapon id: the intent
## the host of a LAN session validates (C14, C16). The host draws a pellet weapon's pellets
## itself. Local effects never wait for it.
signal fire_intent(origin: Vector3, direction: Vector3, weapon: String)
## Emitted when a weapon is drawn and when a reload starts, with the weapon's id: in a LAN
## session the host keeps the same rules from them (C16).
signal weapon_drawn(weapon: String)
signal reload_started(weapon: String)
## Emitted when a jump starts, from the ground or out of a slide. Round stats count it.
signal jumped
## Emitted when a slide starts. Round stats count it.
signal slid
## Emitted on Esc when nothing else took the key: the HUD opens the menu (C16b).
signal menu_requested
## A key pressed for a weapon (its id) or an ability (its id) a mission has not handed over (C37): the HUD says so.
signal locked(what: String)
## I, the Audit Trail visor's key (C43): the arena's visor turns on or off (scripts/visor/audit_visor.gd). It reads
## nothing and is never gated by a mission: it only shows.
signal visor_pressed
## The cover key (P, W7): your AI's cover drone, sent out by scripts/voice/voice_commands.gd. Only where the player's
## abilities are not gated (never in a mission or co-op).
signal cover_pressed
## Emitted for each target a rail shot of this player derezzes (C17): a dummy here at once,
## another player once the host confirms the kill. `headshot` when the rail struck it in the
## head zone.
signal rail_kill(headshot: bool)
## A throw of the fork bomb (C19): where from, which way, which weapon. In a match the host
## runs the chain from it; solo this player runs its own.
signal throw_intent(origin: Vector3, direction: Vector3, weapon: String)
## The first blast of a throw of this player's: the round HUD's ":(){ :|:& };:".
signal fork_bomb_burst
## A shot of this player's fork() forked for the first time (C24): the round HUD's callout.
signal fork_split
## grep marked a target (C25): the round HUD's "grep" callout.
signal grep_marked
## A slug of this player's rm -rf went off (C26): the round HUD's "rm -rf" callout.
signal rm_blast
## A mine of this player's ran for the first time (C27): the round HUD's "cron" callout.
signal cron_ran
## Something reached the core of this player's /dev/null and was discarded (C31): the round HUD's
## "> /dev/null".
signal hole_discarded
## This player's SIGHUP confused something (C32): the round HUD's "kill -HUP" callout.
signal hup_caught

## Movement and camera tuning. Leave empty to use resources/movement_tuning.tres.
@export var tuning: Resource
## A WeaponDef to put in slot 1 instead of the arsenal's own (tests). Leave empty, as the
## shipped scene does, so the arsenal alone decides the loadout on every side. A bad one is
## replaced by the built-in cannon; a slot further on with the same id is left out.
@export var weapon: Resource
## The loadout and swap timing, an ArsenalTuning. Leave empty to use resources/arsenal.tres.
## A weapon in it that fails its own checks is refused and left out.
@export var arsenal: Resource
## SIGSTOP's numbers, a SigstopTuning (C18). Leave empty to use resources/sigstop.tres.
@export var sigstop_tuning: Resource
## Code-rain vision's numbers, a CodeRainVisionTuning (C21). Leave empty to use
## resources/code_rain_vision.tres.
@export var code_rain_vision_tuning: Resource
## Root vs user and sudo overcharge's numbers, a SudoOverchargeTuning (C22). Leave empty to
## use resources/sudo_overcharge.tres.
@export var sudo_tuning: Resource

## Shots and hits since the arena loaded, for the guide's ask stats. Each round counts its
## own from shot_fired, jumped and slid (scripts/round/round_stats.gd).
var shots_fired := 0
var hits_landed := 0
## True while the guide HUD's ask box is open: no movement, jump, slide, look or fire, and a
## click does not grab the mouse. The HUD sets it and clears it.
var input_blocked := false
## True while keybind gunplay's stand-in for Super is held (W4, scripts/keys/keybind_gunplay.gd): the keys pressed with it
## are the mode's chord, so this player stands still and fires nothing; looking stays free.
var chord_open := false
## True while the packet tracer (W5, scripts/packets/packet_tracer.gd) carries this player down a link on a packet: the
## mode sets where it is every physics frame, so it neither walks, jumps, slides nor falls; looking and fire stay free.
var riding := false
## The ride's widening of the view in degrees (W5: faster in a burst), with the speed effects setting like the run's own.
var ride_kick := 0.0
## The arena's ICEbreakers director (I2), set by main.gd: U and Y go to it.
var breakers: Node = null
## Split-screen co-op (W6, scripts/coop/coop_hunt.gd): this player's seat, 1 (the game's own player) or 2 (the second, made
## by the mode). Seat 2 reads only the actions `actions` names (player 2's own keys and the gamepad), never the mouse, and
## is always engaged (it has no mouse to capture); seat 1 reads the game's own, with the right stick off while the mode
## runs (`stick_look`: the pad is player 2's then). Outside co-op `actions` is empty and nothing here changes.
var seat := 1
var actions := {}
var stick_look := true
## The tile's trade (W6): look speed, and the spread and recoil of a shot, times these; and the view's vertical field
## times `view_tan` on its tangent (the tile's height share of the screen: a window onto the same world at the same zoom).
var aim_scale := 1.0
var steady_scale := 1.0
var view_tan := 1.0
## Downed in co-op (W6): 0 standing, up to 1 slumped on the floor (the view drops and tilts); the mode eases it.
var slump := 0.0
## The weapons a mission lets this player carry (C35, scripts/missions/mission_runner.gd), by id: only those draw,
## cycle, swap back or throw. Empty (the arena, a match): every one, as ever.
var carried := PackedStringArray()
## The abilities a mission lets this player use (C37, MissionDef.allowed_abilities()), by id: SIGSTOP ("sigstop"),
## code-rain vision ("code_rain_vision"), sudo ("sudo") and the ICEbreakers ("breakers"). Not gated (the arena, a
## match): every one, as ever. Gated, a press of one it has not been handed does nothing but say so (`locked`), and its
## kills earn no sudo charge.
var abilities_gated := false
var abilities := PackedStringArray()
## Test hook: a headless run cannot capture the mouse, so tests set this to have the player
## read keyboard and mouse input as if it were captured. Never set by the game.
var assume_captured := false
## False while derezzed in a LAN match (C14): no movement, no fire, no weapon in view. The
## session sets it from the host's word and clears it at the respawn, which refills every
## weapon.
var alive := true
## The weapons held and their state (scripts/weapons/inventory.gd).
var inventory: Inventory
## Set by the session while a match is on (C17): the ult meter then fills only from the
## host's confirmed results, never from this machine's own dummies.
var match_meter := false
## SIGSTOP bullet time (C18): the node under this player that runs it.
var sigstop: Sigstop
## Code-rain vision (C21): the node under this player that runs it.
var vision: CodeRainVision
## Root vs user and sudo overcharge (C22): the node under this player that runs it.
var sudo: SudoOvercharge
## grep's marks (C25): the node under this player that keeps them.
var grep: GrepLock
## The marks' player ids a grep shot claims, set only while its intent is being emitted.
var _claims := PackedInt32Array()
## Whether the viewmodels show root's red right now.
var _root_look := false

var _t: Tuning
var _w: WeaponDefScript  # the drawn weapon
var _a: Arsenal
## The arsenal's weapons as shipped, slot 1 first (a test's slot-1 weapon in its place), and the look they are
## worn in now (C33, scripts/unlocks/loadout.gd): each one's skin and mod.
var _base_defs: Array = []
var worn_look := PackedByteArray()
var _spawn: Transform3D
var _fire_queued := false
var _throw_queued := false
var _throw_pressed := false
var _bomb_rng := RandomNumberGenerator.new()
var _viewmodel: Viewmodel  # the drawn weapon's model (A1)
var _viewmodels: Array[Viewmodel] = []
## The drawn weapon's barrel tip, its model's Muzzle marker: the muzzle flash starts here, and beams
## and projectiles from where the eye sees it (muzzle_point()).
var _muzzle: Marker3D
## Holds every viewmodel under the camera, scaled to give them their fixed projection (A4).
var _viewmodel_rig: Node3D
var _rng := RandomNumberGenerator.new()
## Draws this player's own pellets: cosmetic tracers and its own dummies. In a match the
## host draws the pellets that count with its own generator.
var _pellet_rng := RandomNumberGenerator.new()
var _recoil := Vector2.ZERO  # pitch and yaw kick in radians, applied to the camera
var _viewmodel_kick := 0.0
# The drawn weapon's own motion (A1), visual only: its lag behind a turn, the turn since the last
# step (radians right and down) and its trail behind a jump or a fall.
var _sway := Vector2.ZERO
var _turned := Vector2.ZERO
var _fall_lag := 0.0
var _shake := 0.0  # the camera's shot jolt in metres, visual only
var _shake_rng := RandomNumberGenerator.new()
var _fire_sfx: AudioStreamPlayer  # the drawn weapon's
var _hit_sfx: AudioStreamPlayer
var _reload_sfx: AudioStreamPlayer
var _sfx: Array = []  # per slot: [fire, hit, reload]

# Movement state.
var _sliding := false
var _slide_time := 0.0
var _slide_cooldown_left := 0.0
var _was_on_floor := false
var _air_speed_cap := 0.0
var _bob_phase_v := 0.0
var _bob_phase_h := 0.0
var _bob_weight := 0.0
var _fov_kick := 0.0
var _crouching := false
var _aiming := false
# The rail's charge (C17): seconds left before it fires, the slot charging, and the players
# its last shot struck in the head (id -> true), for the session's kill confirmations.
var _charge_left := 0.0
var _charge_slot := -1
## The charge's whole length as it started: the rail's charge_s, or the rm -rf cannon's wind-up,
## shorter as root (C26).
var _charge_total := 0.0
## Seconds the rm -rf cannon still slows its shooter after a shot, and the share of its pace it
## keeps meanwhile, taken at the shot (C26).
var _slow_left := 0.0
var _slow_scale := 1.0
## This player's own cron mines (C27), oldest first: alone the ones it runs, in a match the ones the
## host says are its; and seconds the strip still notes a full crontab.
var _jobs: Array = []
var _crontab_note_left := 0.0
## Mines this player placed alone: each one's id.
var _placed := 0
## Pings this player sent (C28), and the last one's ring while it is out alone (for the checks).
var pings_sent := 0
var last_ping: Node = null
## chmod 000 (C29): beam ticks run, freezes this player's beam made, what the last tick met (null for
## none) and where it ended; this player's own freeze meter (the host's word in a match).
var beam_ticks := 0
var freezes_made := 0
var beam_target: Node = null
var beam_end := Vector3.INF
var frost: Frost
## A test's hold of fire (C29: the beam is held, not clicked).
var hold_fire := false
var _fire_held := false
## True from a fire press made while engaged until fire is let go: the beam never starts from the click
## that grabbed the mouse (C29).
var _fire_down := false
## The frame a refusal was last said (shot_refused, P2): once a frame.
var _refused_frame := -1
var _freeze_beam: Node3D
var _beaming := 0.0
## pipe | (C30): chains run, the last one's links (PipeChain's dictionaries: who, where, how hard) and how
## it ended ("" a chain, "miss", "wall", "black", "protected"; chain_walled when a wall hid the next target
## in reach), the physics frame it ran in and the seconds since; its look.
var chains_run := 0
var last_chain: Array = []
var chain_end := ""
var chain_walled := false
var chain_frame := -1
var chain_age := INF
## Seconds since a press was refused for a full buffer (C30), for the HUD's note.
var blocked_age := INF
## /dev/null (C31): this player's last hole (its readout's), and the drag of other players' holes on it now
## (metres a second, level).
var last_hole: Node3D
var hole_drag := Vector3.ZERO
## SIGHUP (C32): this player's last burst, and its own confusion on this screen (seconds left of it, its
## whole length and how far the drawn crosshair may drift); hangups taken, for the checks.
var last_hup: Node3D
var hup_left := 0.0
var hup_s := 0.0
var hup_drift_px := 0.0
var hups_taken := 0
var _pipe_arc: Node3D
var _rail_heads := {}
var _ads_blend := 0.0  # 0 at the hip, 1 fully aimed down the sights

# What the settings say (C16b), read when they change.
var _settings: GameSettings
var _invert_y := false
var _mouse_scale := 1.0
var _ads_scale := 0.7
var _crouch_toggles := false
var _aim_toggles := false
var _fov_setting := 0
var _shake_on := true
var _speed_fx_on := true

# Input for this physics frame: from the keyboard, or from a test through drive_input().
var _move_input := Vector2.ZERO
var _jump_pressed := false
var _slide_pressed := false
var _fire_pressed := false
var _scripted_input := false

@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera


func _ready() -> void:
	Controls.ensure()
	if not (tuning is Tuning):
		tuning = load(DEFAULT_TUNING_PATH)
	_t = tuning as Tuning
	if _t == null:
		push_error("player: no movement tuning resource at " + DEFAULT_TUNING_PATH)
		set_physics_process(false)
		set_process_unhandled_input(false)
		return
	var issues := _t.problems()
	if not issues.is_empty():
		for issue in issues:
			push_warning("movement tuning: " + issue + "; using the built-in defaults instead")
		_t = Tuning.new()
	_spawn = global_transform
	_head.position.y = _t.stand_head_height
	_settings = GameSettings.current()
	_settings.changed.connect(_on_setting_changed)
	_read_settings()
	_camera.fov = standard_fov()

	if not (arsenal is Arsenal):
		arsenal = load(DEFAULT_ARSENAL_PATH)
	_a = Arsenal.usable_timing(arsenal)
	var defs: Array = Arsenal.usable_loadout(arsenal)
	if weapon != null:
		var weapon_issues: PackedStringArray = weapon.problems() if weapon is WeaponDefScript else PackedStringArray(["not a WeaponDef"])
		for issue in weapon_issues:
			push_warning("weapon tuning: " + issue + "; using the built-in defaults instead")
		var first: Resource = weapon if weapon_issues.is_empty() else WeaponDefScript.new()
		defs = [first] + defs.slice(1).filter(func(def): return def.id != first.id)
	_base_defs = defs
	# Worn as this player chose on the loadout screen (C33): each weapon's skin and mod, from its progress.
	worn_look = Loadout.clean(Loadout.look_of(defs, Progress.current()), defs)
	inventory = Inventory.new(Loadout.defs_for(defs, worn_look), _a.swap_s, _a.fiction_s)
	_rng.randomize()
	_pellet_rng.randomize()
	_shake_rng.randomize()
	_bomb_rng.randomize()
	SettingsApply.ensure_buses()
	_viewmodel_rig = Node3D.new()
	_viewmodel_rig.name = "ViewmodelRig"
	_camera.add_child(_viewmodel_rig)
	_camera.near = VIEWMODEL_NEAR_M
	_fit_viewmodels()
	for def in inventory.defs:
		_viewmodels.append(_build_viewmodel(def))
		_sfx.append([_make_sfx_player(Sfx.fire_zap(def), def), _make_sfx_player(Sfx.hit_blip(def), def), _make_sfx_player(Sfx.reload_clack(def), def)])
	_show_weapon()
	sigstop = Sigstop.new()
	sigstop.name = "Sigstop"
	sigstop.tuning = sigstop_tuning
	add_child(sigstop)
	vision = CodeRainVision.new()
	vision.name = "CodeRainVision"
	vision.tuning = code_rain_vision_tuning
	add_child(vision)
	sudo = SudoOvercharge.new()
	sudo.name = "SudoOvercharge"
	sudo.tuning = sudo_tuning
	add_child(sudo)
	grep = GrepLock.new()
	grep.name = "GrepLock"
	add_child(grep)
	grep.marked.connect(func(_target: Node3D): grep_marked.emit(); Progress.judged_feat(self, "grep_marks"))
	frost = Frost.new(Frost.Kind.PLAYER)
	_freeze_beam = FreezeBeamScript.new()
	add_child(_freeze_beam)
	_pipe_arc = PipeArcScript.new()
	add_child(_pipe_arc)
	_paint_emitters()


## Applies current graphics quality settings to continuous beam effects (chmod 000).
func apply_beam_quality() -> void:
	if _freeze_beam != null and is_instance_valid(_freeze_beam):
		_freeze_beam.apply_quality()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		_release_mouse()


func _unhandled_input(event: InputEvent) -> void:
	if input_blocked:
		return
	if event.is_action_released(_act(&"code_rain_vision")) and vision != null:
		vision.hold(false)  # let go wherever the mouse is: vision never sticks on
	if event.is_action_released(_act(&"fire")):
		_fire_down = false
	if event.is_action_pressed(_act(&"release_mouse")):
		_release_mouse()
		get_viewport().set_input_as_handled()
		menu_requested.emit()
		return

	if not _captured():
		# Click to engage, or press fire wherever the settings put it (C16b). That press is
		# consumed so it never fires the cannon.
		var click := event is InputEventMouseButton and event.is_pressed() and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT
		if click or event.is_action_pressed(_act(&"fire")):
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			get_viewport().set_input_as_handled()
		return

	if event is InputEventMouseMotion:
		if seat == 1:
			_look((event as InputEventMouseMotion).relative)  # the mouse is player 1's (W6)
	elif event.is_action_pressed(_act(&"fire")) and (not (event is InputEventJoypadMotion) or Input.is_action_just_pressed(_act(&"fire"))):
		# A trigger (W6, player 2's pad) sends a stream of motion while held: only the pull itself is a press.
		_fire_queued = true
		_fire_down = true
	elif event.is_action_pressed(_act(&"reload")):
		reload_weapon()
	elif event.is_action_pressed(_act(&"weapon_last")):
		swap_to_last()
	elif event.is_action_pressed(_act(&"weapon_next")):
		cycle_weapon(1)
	elif event.is_action_pressed(_act(&"weapon_prev")):
		cycle_weapon(-1)
	elif frozen_now() and (event.is_action_pressed(_act(&"sigstop")) or event.is_action_pressed(_act(&"sudo_overcharge")) or event.is_action_pressed(_act(&"run_breaker")) or event.is_action_pressed(_act(&"cycle_breaker")) or event.is_action_pressed(_act(&"cover_me"))):
		pass  # read-only while chmod 000 holds it (C29): no ability runs
	elif event.is_action_pressed(_act(&"sigstop")):
		if _ability_pressed("sigstop"):
			sigstop.press()
	elif event.is_action_pressed(_act(&"code_rain_vision")):
		if _ability_pressed("code_rain_vision"):
			vision.hold(true)
	elif event.is_action_pressed(_act(&"sudo_overcharge")):
		if _ability_pressed("sudo"):
			sudo.press()
	elif event.is_action_pressed(_act(&"throw_bomb")):
		var bomb := inventory.thrown_slot()
		if bomb >= 0 and not slot_carried(bomb):
			locked.emit(inventory.defs[bomb].id)  # not handed over in this mission (C37)
		else:
			_throw_queued = true
	elif event.is_action_pressed(_act(&"run_breaker")):
		if breakers != null and is_instance_valid(breakers) and _ability_pressed("breakers"):
			breakers.press_run()
	elif event.is_action_pressed(_act(&"cycle_breaker")):
		if breakers != null and is_instance_valid(breakers) and _ability_pressed("breakers"):
			breakers.press_cycle()
	elif event.is_action_pressed(_act(&"audit_visor")):
		visor_pressed.emit()
	elif event.is_action_pressed(_act(&"cover_me")):
		if _ability_pressed("cover"):
			cover_pressed.emit()
	else:
		for i in Controls.SLOT_KEYS.size():
			if event.is_action_pressed(_act(StringName("weapon_%d" % (i + 1)))):
				# The bank key held, the same key draws bank 2's weapon (C29).
				var slot := i + (Arsenal.BANK_SLOTS if bank_held() else 0)
				if slot < inventory.slot_count() and not slot_carried(slot):
					locked.emit(inventory.defs[slot].id)  # not handed over in this mission (C37)
				else:
					select_slot(slot)
				break


## Mouse look: the tuning's sensitivity times the settings' multiplier (the aim one while
## aiming down the sights).
func _look(relative: Vector2) -> void:
	var sensitivity := _t.mouse_sensitivity * _look_scale()
	_turn(relative.x * sensitivity, relative.y * sensitivity)


## Right-stick look for `delta` seconds: full tilt turns gamepad_look_degrees a second,
## times the same multiplier as the mouse. Test hook too.
func look_with_stick(stick: Vector2, delta: float) -> void:
	var rate := deg_to_rad(_t.gamepad_look_degrees) * delta * _look_scale()
	_turn(stick.x * rate, stick.y * rate)


## Turns the view `right` radians to the right and `down` radians down (up with invert Y):
## yaw on the body, pitch on the head, clamped to the pitch limit. The recoil on the camera
## is re-clamped straight away, so aim plus recoil never tips the view past the limit, not
## even between physics ticks.
func _turn(right: float, down: float) -> void:
	var pitch_limit := deg_to_rad(_t.pitch_limit_degrees)
	if _invert_y:
		down = -down
	rotate_y(-right)
	_head.rotation.x = clampf(_head.rotation.x - down, -pitch_limit, pitch_limit)
	_turned += Vector2(right, down)  # the drawn weapon lags it (A1)
	_apply_recoil()


func _look_scale() -> float:
	return (_ads_scale if _aiming else _mouse_scale) * aim_scale


## The input action this player reads for the game's action `base` (W6): its own name, or player 2's in co-op.
func _act(base: StringName) -> StringName:
	return actions.get(base, NO_ACTION) if not actions.is_empty() else base


# --- Movement and camera. Every number below comes from the tuning resource. ---

func _physics_process(frame_delta: float) -> void:
	# The player's own time: the frame's own, or near full speed while SIGSTOP slows the world.
	var delta: float = sigstop.player_step(frame_delta) if sigstop != null else frame_delta
	if not _scripted_input:
		_read_player_input()
	# The right stick looks while the player is engaged, as the mouse does.
	if stick_look and not input_blocked and (alive or slump > 0.0) and _captured():
		var stick := Input.get_vector(_act(&"look_left"), _act(&"look_right"), _act(&"look_up"), _act(&"look_down"))
		if not stick.is_zero_approx():
			look_with_stick(stick, delta)
	if not alive:
		# Derezzed: neither the keyboard nor a test's scripted input moves the body.
		_move_input = Vector2.ZERO
		_jump_pressed = false
		_slide_pressed = false
		_fire_pressed = false
	if frost != null:
		frost.tick(delta)
		if frost.frozen():
			# Frozen by chmod 000 (C29): read-only, it looks round and nothing else.
			_move_input = Vector2.ZERO
			_jump_pressed = false
			_slide_pressed = false
			_fire_pressed = false
			_fire_held = false
			_throw_pressed = false
	_step_movement(delta, delta / frame_delta if frame_delta > 0.0 else 1.0)
	_step_camera(delta)
	_step_weapon(delta)
	# Presses are one-shot. Scripted input lasts exactly one physics frame, then the
	# keyboard takes over again.
	_jump_pressed = false
	_slide_pressed = false
	_fire_pressed = false
	if _scripted_input:
		_move_input = Vector2.ZERO
		_scripted_input = false

	if global_position.y < _t.fall_respawn_height:
		_respawn()


## Test hook: supplies the input for the next physics frame only, instead of the
## keyboard and mouse. jump, slide and fire are one-shot presses. Used by the tests in
## tests/.
func drive_input(move: Vector2, jump: bool = false, slide: bool = false, fire: bool = false) -> void:
	_scripted_input = true
	_move_input = move.limit_length(1.0)
	_jump_pressed = jump
	_slide_pressed = slide
	_fire_pressed = fire


## Where the player looks up or down, in radians: the head's pitch, without recoil. Sent to
## other players (C13).
func view_pitch() -> float:
	return _head.rotation.x


## True while a slide is running.
func is_sliding() -> bool:
	return _sliding


## True while crouched (X, held or toggled) and while aiming down the sights (right mouse).
func is_crouching() -> bool:
	return _crouching


func is_aiming() -> bool:
	return _aiming


## The field of view at rest at the hip: the settings' own, or the tuning's.
func standard_fov() -> float:
	return float(_fov_setting) if _fov_setting > 0 else _t.base_fov


## The camera's shot jolt right now, in metres: 0 with screen shake off.
func shake_offset() -> Vector2:
	return Vector2(_camera.h_offset, _camera.v_offset)


## Current speed along the ground plane, in m/s.
func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


func _captured() -> bool:
	return assume_captured or seat != 1 or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _read_player_input() -> void:
	if input_blocked or chord_open or not alive or not _captured():
		_move_input = Vector2.ZERO
		_jump_pressed = false
		_slide_pressed = false
		_fire_pressed = false
		_fire_queued = false
		_throw_pressed = false
		_throw_queued = false
		_fire_held = false
		# A held crouch or aim lets go; a toggled one stays as it was until the player is back.
		_crouching = _crouching and _crouch_toggles and alive
		_aiming = _aiming and _aim_toggles and alive
		return
	_move_input = Input.get_vector(_act(&"move_left"), _act(&"move_right"), _act(&"move_forward"), _act(&"move_back"))
	_jump_pressed = Input.is_action_just_pressed(_act(&"jump"))
	_slide_pressed = Input.is_action_just_pressed(_act(&"slide"))
	_fire_held = _fire_down and Input.is_action_pressed(_act(&"fire"))
	_crouching = (not _crouching if Input.is_action_just_pressed(_act(&"crouch")) else _crouching) if _crouch_toggles else Input.is_action_pressed(_act(&"crouch"))
	_aiming = (not _aiming if Input.is_action_just_pressed(_act(&"aim")) else _aiming) if _aim_toggles else Input.is_action_pressed(_act(&"aim"))
	# Clicks arrive through _unhandled_input; the shot itself is resolved in the physics step.
	_fire_pressed = _fire_queued
	_fire_queued = false
	_throw_pressed = _throw_queued
	_throw_queued = false


## `delta` is the player's own time; `own_rate` how much faster than the world's it runs
## this frame (1 but for SIGSTOP solo), so the move covers the player's own time too.
func _step_movement(delta: float, own_rate: float = 1.0) -> void:
	var on_floor := is_on_floor()
	_slide_cooldown_left = maxf(_slide_cooldown_left - delta, 0.0)
	if riding:
		# Carried by a packet (W5): the mode places the body; no walk, jump, slide or gravity of its own.
		velocity = Vector3.ZERO
		if _sliding:
			_end_slide()
		return
	if not on_floor:
		velocity += get_gravity() * _t.gravity_scale * delta

	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var speed := horizontal.length()
	var wish := global_transform.basis * Vector3(_move_input.x, 0.0, _move_input.y)
	wish.y = 0.0
	wish = wish.limit_length(1.0)

	# A running slide ends by jumping, leaving the ground, timing out or slowing down.
	var slide_jump := false
	if _sliding:
		_slide_time += delta
		if _jump_pressed and on_floor:
			slide_jump = true
			_end_slide()
		elif not on_floor or _slide_time >= _t.slide_max_duration or speed <= _t.slide_end_speed:
			_end_slide()

	# A jump pressed on the same frame wins: no slide starts and the normal jump runs.
	# The rm -rf cannon's weight (C26): a share of the pace while it winds up and just after the
	# shot, and no slide starts then.
	var weight := move_scale()
	_slow_left = maxf(_slow_left - delta, 0.0)
	var start_slide := (
		_slide_pressed and not _jump_pressed and on_floor and not _sliding and not slide_jump
		and _slide_cooldown_left <= 0.0 and speed > 0.0 and speed >= _t.slide_min_speed and weight >= 1.0
	)

	if slide_jump:
		# Jump out of the slide and keep its momentum, up to a cap.
		velocity.y = _t.jump_velocity
		horizontal = horizontal.limit_length(_t.slide_jump_max_speed)
		jumped.emit()
	elif start_slide:
		# Short burst along the current direction of travel. Never slows the player down.
		_sliding = true
		_slide_time = 0.0
		var burst := maxf(speed, minf(speed + _t.slide_boost, _t.slide_max_speed))
		horizontal = horizontal / speed * burst
		slid.emit()
	elif _sliding:
		horizontal = horizontal.move_toward(Vector3.ZERO, _t.slide_friction * delta)
	elif on_floor:
		if wish.is_zero_approx():
			horizontal = horizontal.move_toward(Vector3.ZERO, _t.ground_friction * delta)
		else:
			var pace := (minf(_t.crouch_speed, _t.walk_speed) if _crouching else _t.walk_speed) * weight
			horizontal = horizontal.move_toward(wish * pace, _t.ground_accel * delta)
		if _jump_pressed:
			velocity.y = _t.jump_velocity
			jumped.emit()
	else:
		# Air: reduced steering. Speed is capped at walk speed or at the speed carried off
		# the ground, whichever is higher, so strafing never builds extra speed.
		# The rm -rf cannon's weight (C26) slows only where the steering leads, never the momentum
		# already carried: a wind-up started mid-air eases the speed down, it does not cut it.
		var cap := maxf(_air_speed_cap, _t.walk_speed)
		if wish.is_zero_approx():
			horizontal = horizontal.move_toward(Vector3.ZERO, _t.air_drag * delta)
		else:
			horizontal = horizontal.move_toward(wish * cap * weight, _t.ground_accel * _t.air_control * delta)
		horizontal = horizontal.limit_length(cap)

	velocity.x = horizontal.x
	velocity.z = horizontal.z
	velocity *= own_rate
	move_and_slide()
	velocity /= own_rate
	_drag_by_holes(delta)

	var grounded := is_on_floor()
	if _was_on_floor and not grounded:
		_air_speed_cap = clampf(horizontal_speed(), _t.walk_speed, _t.slide_jump_max_speed)
	_was_on_floor = grounded


## The share of its pace the player keeps right now: the rm -rf cannon's move_scale while it winds
## up and for move_slow_s after its shot (C26), else 1.
func move_scale() -> float:
	var chilled := frost.pace() if frost != null else 1.0  # chmod 000's chill, the host's word (C29)
	var slug: bool = _charge_left > 0.0 and _charge_slot >= 0 and _charge_slot < inventory.defs.size() and inventory.defs[_charge_slot].is_slug()
	if slug:
		return inventory.defs[_charge_slot].move_factor() * chilled
	return (_slow_scale if _slow_left > 0.0 else 1.0) * chilled


func _end_slide() -> void:
	_sliding = false
	_slide_cooldown_left = _t.slide_cooldown


func _step_camera(delta: float) -> void:
	var speed := horizontal_speed()
	var grounded := is_on_floor()

	# Camera height: lowered while sliding and crouching, eased both ways.
	var head_target := _t.slide_head_height if _sliding else (_t.crouch_head_height if _crouching else _t.stand_head_height)
	if slump > 0.0:
		head_target = lerpf(head_target, SLUMP_HEAD_M, slump)  # downed in co-op (W6): the view sinks toward the floor
	_head.position.y = lerpf(_head.position.y, head_target, _smoothing(_t.head_height_smoothing, delta))

	# Head bob: scales with ground speed, fades out in the air and while sliding.
	var bob_target := 0.0
	if _t.head_bob_enabled and _shake_on and grounded and not _sliding and _t.walk_speed > 0.0:
		bob_target = clampf(speed / _t.walk_speed, 0.0, 1.0)
	_bob_weight = lerpf(_bob_weight, bob_target, _smoothing(_t.bob_smoothing, delta))
	var advance := TAU * _t.bob_frequency * bob_target * delta
	_bob_phase_v = wrapf(_bob_phase_v + advance, 0.0, TAU)
	_bob_phase_h = wrapf(_bob_phase_h + advance * _t.bob_lateral_ratio, 0.0, TAU)
	_camera.position = Vector3(
		sin(_bob_phase_h) * _t.bob_lateral, sin(_bob_phase_v) * _t.bob_vertical, 0.0
	) * _bob_weight

	# FOV kick: widens above walk speed and while sliding, capped, eased in and out.
	var kick := 0.0
	var span := _t.fov_full_speed - _t.walk_speed
	if span > 0.0:
		kick = _t.fov_speed_kick * clampf((speed - _t.walk_speed) / span, 0.0, 1.0)
	if _sliding:
		kick += _t.fov_slide_kick
	kick = minf(kick, _t.fov_max_kick) if _speed_fx_on else 0.0
	if _speed_fx_on:
		kick += ride_kick  # a packet ride's rush (W5), past the run's own cap: it is far faster than a run
	_fov_kick = lerpf(_fov_kick, kick, _smoothing(_t.fov_smoothing, delta))
	# Aiming down the sights narrows the view to ads_fov_scale of it, eased the same way.
	_ads_blend = lerpf(_ads_blend, 1.0 if _aiming else 0.0, _smoothing(_t.fov_smoothing, delta))
	_camera.fov = standard_fov() * lerpf(1.0, _t.ads_fov_scale, _ads_blend) + _fov_kick
	if view_tan != 1.0:
		# A co-op tile (W6): the same zoom as the whole screen, over the tile's share of its height.
		_camera.fov = rad_to_deg(2.0 * atan(tan(deg_to_rad(_camera.fov) * 0.5) * view_tan))
	if slump > 0.0 or _camera.rotation.z != 0.0:
		_apply_recoil()  # and leans over (W6)
	_fit_viewmodels()


## The viewmodels' fixed projection (A4): across the view they are stretched by how much wider the
## camera sees than VIEWMODEL_FOV_DEGREES, so they fill the same share of the screen at any field of
## view, and the whole rig is shrunk toward the eye. Sets one transform; makes nothing.
func _fit_viewmodels() -> void:
	if _viewmodel_rig == null:
		return
	var wide := tan(deg_to_rad(_camera.fov) * 0.5) / tan(deg_to_rad(VIEWMODEL_FOV_DEGREES) * 0.5)
	_viewmodel_rig.basis = Basis.from_scale(Vector3(wide, wide, 1.0) * VIEWMODEL_SHRINK)
	# The shot jolt moves the picture by the camera's lens offset; the rig moves with it by all but
	# the shrink's share, so the shrunk models jolt on screen exactly as full-sized ones would
	# (Codex review).
	_viewmodel_rig.position = Vector3(_camera.h_offset, _camera.v_offset, 0.0) * (1.0 - VIEWMODEL_SHRINK)


## Where the eye sees the drawn weapon's barrel tip, in the world (A4): the Muzzle marker grown back
## out from the eye (the camera's, its shot jolt included) to the model's full size, so on screen it
## is exactly the marker, at the distance the model's offsets mean. Beams start here, and
## projectiles are drawn coming out of it.
func muzzle_point() -> Vector3:
	var eye := _camera.get_camera_transform().origin
	if _muzzle == null:
		return eye
	return eye + (_muzzle.global_position - eye) / VIEWMODEL_SHRINK

## Share of the way to move toward a target this frame, for exponential easing at `rate`
## per second. The same total easing happens per second at any frame rate.
func _smoothing(rate: float, delta: float) -> float:
	return 1.0 - exp(-rate * delta)


func _respawn() -> void:
	respawn_at(_spawn.origin)
	global_transform = _spawn


## A daemon's hit landed on this player alone (C27b): the view jolts, if screen shake is on.
## The flash and the vignette are the combat HUD's.
func take_hit(_amount: float) -> void:
	if _shake_on:
		_shake = maxf(_shake, HIT_SHAKE_M)


## Put down at `pos` with everything at rest; the view keeps its direction.
func respawn_at(pos: Vector3) -> void:
	if vision != null and vision.meter != null:
		vision.end_now()  # a respawn turns code-rain vision off, its meter as it was (C21)
	if sudo != null and sudo.state != null:
		sudo.end_root()  # and ends root (C22)
	if grep != null:
		grep.clear()  # and drops grep's marks (C25)
	if _charge_left > 0.0:
		_end_charge()  # and a wind-up or charge stops with nothing spent (C26)
	_slow_left = 0.0
	_stop_beam()
	global_position = pos
	velocity = Vector3.ZERO
	_sliding = false
	_slide_cooldown_left = 0.0
	_air_speed_cap = 0.0
	_recoil = Vector2.ZERO
	_fire_queued = false
	_crouching = false
	_aiming = false


## Alive or derezzed (C14). Derezzed: no input counts, the body stops where it is (a slide
## ends, momentum goes; it still falls if in the air) and the weapon is out of view. Coming
## back to life (the host's respawn) refills every weapon (C16).
func set_alive(on: bool) -> void:
	if on and not alive and inventory != null:
		inventory.refill()
	if not on and inventory != null:
		inventory.reset_meter()  # a death empties the ult meter (C17)
		_end_charge()
	if not on and sigstop != null and sigstop.meter != null:
		sigstop.on_death()  # and the SIGSTOP meter, ending it at once (C18)
	if not on and vision != null and vision.meter != null:
		vision.on_death()  # code-rain vision off, its meter as it was (C21)
	if not on and sudo != null and sudo.state != null:
		sudo.on_death()  # root over, the streak and any unused sudo charge gone (C22)
	if not on and grep != null:
		grep.clear()  # every grep mark gone (C25)
	if not on:
		_slow_left = 0.0  # the rm -rf cannon's weight goes with the life (C26)
		_stop_beam()  # the freeze beam lets go (C29)
		hup_left = 0.0  # SIGHUP's confusion goes with the life (C32)
	if frost != null:
		frost.clear()  # a death and a new life thaw this player (C29)
	alive = on
	if _viewmodel != null:
		_viewmodel.visible = on
	if not on:
		_move_input = Vector2.ZERO
		_jump_pressed = false
		_slide_pressed = false
		_fire_pressed = false
		_fire_queued = false
		velocity = Vector3(0.0, minf(velocity.y, 0.0), 0.0)
		_sliding = false
		_air_speed_cap = 0.0
		_crouching = false
		_aiming = false


## Where the eyes are, in world space, right now.
func eye_position() -> Vector3:
	return _camera.global_position


## How far above the body's origin the eyes sit when standing.
## The way the player looks (world space, a unit vector): where a breaker is run along (I2).
func aim_direction() -> Vector3:
	return -_camera.global_transform.basis.z


func eye_height() -> float:
	return _t.stand_head_height


func _release_mouse() -> void:
	if vision != null:
		vision.hold(false)  # a key held into another window never comes back released
	if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


# --- Weapons. Every number below comes from the drawn weapon's WeaponDef. ---

## The drawn weapon's WeaponDef: the shipped one, or the built-in cannon if slot 1's was bad.
func weapon_tuning() -> Resource:
	return _w


## Draws the weapon in `slot` (0 for slot 1): ready to fire after the swap time. False when
## it is already drawn, there is no such slot, or the player is derezzed.
func select_slot(slot: int) -> bool:
	if not slot_carried(slot) or not alive or frozen_now() or not inventory.select(slot):
		return false
	_show_weapon()
	weapon_drawn.emit(_w.id)
	return true


## The next (`step` 1) or previous (-1) weapon, wrapping round: the mouse wheel. A mission's loadout (C35) skips
## what it does not carry.
func cycle_weapon(step: int) -> bool:
	var n := inventory.slot_count()
	for i in range(1, n):
		var slot := posmod(inventory.current + step * i, n)
		if slot_carried(slot):
			return select_slot(slot)
	return false


## Back to the weapon drawn before this one: Q.
func swap_to_last() -> bool:
	return select_slot(inventory.last)


## True when ability `id` (MissionDef.ABILITIES) may be used: every one, unless a mission gates them (C37).
func ability_ok(id: String) -> bool:
	return not abilities_gated or abilities.has(id)


## A mission's abilities (C37): only `ids` may be used while `gated` (off lifts it). One running that it takes away
## stops at once: SIGSTOP ends, vision lets go, root ends.
func set_abilities(ids: PackedStringArray, gated: bool) -> void:
	abilities = ids.duplicate()
	abilities_gated = gated
	if not ability_ok("sigstop") and sigstop != null and sigstop.is_on():
		end_sigstop()
	if not ability_ok("code_rain_vision") and vision != null:
		vision.end_now()
	if not ability_ok("sudo") and sudo != null and sudo.state != null:
		sudo.end_root()


## A press of ability `id`: true when it may run; else said (`locked`) and nothing runs.
func _ability_pressed(id: String) -> bool:
	if ability_ok(id):
		return true
	locked.emit(id)
	return false


## True when the weapon in `slot` may be drawn: every one, unless a mission says what is carried (C35).
func slot_carried(slot: int) -> bool:
	if carried.is_empty():
		return true
	return slot >= 0 and slot < inventory.slot_count() and carried.has(inventory.defs[slot].id)


## Where it stands from now on, and where a fall puts it back (C36: an arena stood in ruins starts it at theirs):
## put there at once, at rest, facing the way `at` faces.
func set_spawn(at: Transform3D) -> void:
	_spawn = at
	respawn_at(at.origin)
	global_transform = at


## A mission's loadout (C35): only the weapons `ids` may be drawn ([] lifts it). The one in hand, if it is not among
## them, gives way at once to the first that is.
func set_carried(ids: PackedStringArray) -> void:
	carried = ids.duplicate()
	if slot_carried(inventory.current):
		return
	for slot in inventory.slot_count():
		if slot_carried(slot):
			inventory.hold(slot)
			inventory.last = slot
			_show_weapon()
			weapon_drawn.emit(_w.id)
			return


## An ICE field's jam (I1): `weapon` (its id; "" the one in hand) cannot fire for `seconds`; the
## others still draw and fire.
func ice_jam(weapon: String, seconds: float) -> void:
	var slot := inventory.current if weapon == "" else inventory.slot_of(weapon)
	inventory.jam(slot, seconds)


func clear_ice_jams() -> void:
	inventory.clear_jams()


## Every jammed slot now, slot -> seconds left (I1).
func ice_jams() -> Dictionary:
	var out := {}
	for i in inventory.jams.size():
		if inventory.jams[i] > 0.0:
			out[i] = inventory.jams[i]
	return out


## Reloads the drawn weapon: E. False when there is nothing to reload or it cannot now.
func reload_weapon() -> bool:
	if not alive or frozen_now() or not inventory.reload():
		return false
	reload_started.emit(_w.id)
	return true


## A fresh loadout: slot 1 drawn, every weapon full, nothing running. The session calls it
## when a match starts, so the host's count and the player's begin the same. With `drawing`
## slot 1 is still being drawn for the swap time, as on the host after a draw.
func reset_inventory(drawing: bool = false) -> void:
	inventory = Inventory.new(inventory.defs, _a.swap_s, _a.fiction_s)
	if drawing:
		inventory.swap_left = _a.swap_s
	_show_weapon()


## Wears `look` (C33, scripts/unlocks/loadout.gd): each weapon in its skin, with its mod or without. The weapons
## keep their state: the drawn slot, the ult meter, each magazine (at most its new size) and reserve, a tank or a
## buffer whose numbers did not change; nothing refills, and a reload or draw in progress is let go. Each model
## whose weapon changed is built again (its seams, its hot parts and its muzzle burst in the new skin). Alone the
## loadout screen calls it as it closes; the session when a match starts (the look the host accepted) and ends.
func wear(look: PackedByteArray) -> void:
	var next := Loadout.clean(look, _base_defs)
	if next == worn_look:
		return
	worn_look = next
	var old := inventory
	inventory = Inventory.new(Loadout.defs_for(_base_defs, worn_look), _a.swap_s, _a.fiction_s)
	inventory.take_state(old)
	if _viewmodel_rig != null:
		for i in inventory.defs.size():
			if inventory.defs[i] != old.defs[i] and i < _viewmodels.size():
				_viewmodels[i].queue_free()
				_viewmodels[i] = _build_viewmodel(inventory.defs[i])
		_root_look = false
		_step_root()
	_paint_emitters()
	_show_weapon()


## chmod 000's beam and pipe |'s arcs in the skins their weapons wear (C33).
func _paint_emitters() -> void:
	if _freeze_beam == null:
		return
	for def in inventory.defs:
		if def.is_freeze():
			_freeze_beam.paint(def.light_skin)
		elif def.is_chain():
			_pipe_arc.paint(def.light_skin)


## The look this player chose (its progress): what it wears alone and asks to wear in a match.
func chosen_look() -> PackedByteArray:
	return Loadout.clean(Loadout.look_of(_base_defs, Progress.current()), _base_defs)


## Every weapon full again, the drawn one kept: a respawn that came while this arena was away.
func refill_weapons() -> void:
	inventory.refill()


## Takes the host's count for the weapon with `id` (C16): its magazine and reserve. A reload
## running here goes on and moves what the new count leaves room for. With `host_reloading`
## (the host is running a reload of it) and none running here any more (this side's
## finished first), the count is taken as that reload will leave it, so a late reply never
## undoes a reload this side has finished. False for a weapon not in the loadout.
func take_ammo(id: String, mag: int, reserve: int, host_reloading: bool = false) -> bool:
	var slot := inventory.slot_of(id)
	if slot < 0:
		return false
	if host_reloading and not (slot == inventory.current and inventory.is_reloading()):
		var take: int = inventory.defs[slot].reload_take(mag, reserve)
		mag += take
		if reserve != WeaponDefScript.INFINITE:
			reserve -= take
	inventory.mags[slot] = mag
	inventory.reserves[slot] = reserve
	return true


## The host's timing for the weapon in hand (C16): its reload or draw still has `reload_s`
## or `draw_s` to go there, so no shot goes off here until then and a little more
## (TIMING_MARGIN_S, so a shot never lands on the host's last frame of it). This side's own
## reload or draw, if still running, is stretched; if it has already ended, a fire block holds
## the shot instead (the reload is not run again, so no rounds move twice). Never shortens.
func take_timing(id: String, reloading: String, reload_s: float, draw_s: float) -> void:
	if inventory.def().id != id:
		return
	if reloading == id and reload_s > 0.0:
		if inventory.is_reloading():
			inventory.reload_left = maxf(inventory.reload_left, reload_s + TIMING_MARGIN_S)
		else:
			inventory.block_left = maxf(inventory.block_left, reload_s + TIMING_MARGIN_S)
	if draw_s > 0.0:
		if inventory.is_swapping():
			inventory.swap_left = maxf(inventory.swap_left, draw_s + TIMING_MARGIN_S)
		else:
			inventory.block_left = maxf(inventory.block_left, draw_s + TIMING_MARGIN_S)


## Holds the weapon with `id` at once, ready (a respawn with the weapon the host says is in
## hand). Nothing is sent: the host already knows. False for a weapon not in the loadout.
func hold_weapon(id: String) -> bool:
	if not inventory.hold(inventory.slot_of(id)):
		return false
	_show_weapon()
	return true


## Takes over `other`'s weapons and their state, when it holds the same loadout: the session
## hands a match's inventory to the new arena after an R reload, so R never refills ammo
## mid-match. False when the loadouts differ.
func adopt_inventory(other: Inventory) -> bool:
	if other == null or other.slot_count() != inventory.slot_count():
		return false
	for i in other.slot_count():
		if other.defs[i].id != inventory.defs[i].id:
			return false
	inventory = other
	_show_weapon()
	return true


func _step_weapon(delta: float) -> void:
	var reloading := inventory.is_reloading()
	inventory.tick(delta)
	if reloading and not inventory.is_reloading() and alive:
		_reload_sfx.play()  # the rounds are in
	# Recover first, then apply any new shot, so a shot's kick is the same size at any
	# physics rate. Mouse aim is never touched, so the view settles back on target.
	_recoil = _recoil.lerp(Vector2.ZERO, _smoothing(_w.recoil_recovery, delta))
	_viewmodel_kick = lerpf(_viewmodel_kick, 0.0, _smoothing(_w.viewmodel_recovery, delta))
	# The shot jolt moves the picture, never the camera, so the ray below is unchanged.
	_shake = lerpf(_shake, 0.0, _smoothing(_w.recoil_recovery, delta)) if _shake_on else 0.0
	_camera.h_offset = _shake_rng.randf_range(-1.0, 1.0) * _shake
	_camera.v_offset = _shake_rng.randf_range(-1.0, 1.0) * _shake
	_fit_viewmodels()  # the models ride the jolt's offset (A4)
	# The ray is cast from the camera exactly as the player sees it, clamp included.
	_apply_recoil()
	_step_root()
	_step_grep(delta)
	_crontab_note_left = maxf(_crontab_note_left - delta, 0.0)
	if _charge_left > 0.0:
		_step_charge(delta)
	elif _wants_fire() and alive and not frozen_now() and not (_w.is_thrown() and _bombs_full(inventory.current)):
		if _w.charge_s > 0.0:
			if inventory.fire_block() == "":
				# The shot goes off when the charge is done: the rail's charge, or the rm -rf
				# cannon's wind-up, shorter as root (C26).
				var root: bool = sudo != null and sudo.state != null and sudo.is_root()
				_charge_total = _w.charge_for(root)
				_charge_left = _charge_total
				_charge_slot = inventory.current
		else:
			var why := inventory.try_fire()
			if why == "":
				_fire()
				_apply_recoil()
			elif why == Inventory.BLOCK_EMPTY:
				reload_started.emit(_w.id)  # fire on an empty magazine started a reload
			elif why == Inventory.BLOCK_BUFFER:
				blocked_age = 0.0  # the pipe's buffer is full: the HUD says so (C30)
	if _throw_pressed and alive:
		quick_throw()
	_throw_pressed = false
	if _w.is_ping():
		_viewmodel.set_charge(ping_ready())  # the dish's rings relight as the cooldown comes back (C28)
	_step_beam(delta)
	chain_age += delta
	blocked_age += delta
	if _w.is_chain():
		var pipe = inventory.buffer(inventory.current)
		_viewmodel.set_charge(pipe.share() if pipe != null else 0.0)  # the gauge's bars: the buffer's fill (C30)
	if _w.is_hole() or _w.is_hup():
		_viewmodel.set_charge(float(inventory.mags[inventory.current]) / maxf(float(_w.magazine_size), 1.0))  # /dev/null's cells (C31), SIGHUP's carrier lights (C32): the charges left
	hup_left = maxf(hup_left - delta, 0.0)
	_place_viewmodel(delta)


## The drawn weapon's place in view (A1), visual only: at its offset, risen from below and tipped
## as it is drawn, kicked back and up by a shot and settling, tipped over and back by a reload,
## lagging the view's turn, swaying with the stride and trailing a jump or a fall, all calmer aimed
## down the sights. Its muzzle rides along; the shot itself still leaves from the eyes.
func _place_viewmodel(delta: float) -> void:
	var calm := lerpf(1.0, _a.aim_motion_share, _ads_blend)
	var cap := deg_to_rad(_a.sway_cap_degrees)
	var rate := _turned / maxf(delta, 0.0001)
	_turned = Vector2.ZERO
	var lag := Vector2(clampf(rate.x * _a.sway_lag_s, -cap, cap), clampf(rate.y * _a.sway_lag_s, -cap, cap)) * calm
	var settle := _smoothing(_a.sway_recovery, delta)
	_sway = _sway.lerp(lag, settle)
	_fall_lag = lerpf(_fall_lag, clampf(-velocity.y * _a.fall_lag_m, -_a.fall_lag_cap_m, _a.fall_lag_cap_m) * calm, settle)
	var stride := _bob_weight * calm
	var rising := 1.0 - inventory.swap_progress()
	var kick := _viewmodel_kick
	_viewmodel.position = _w.viewmodel_offset + Vector3(
		-sin(_bob_phase_h) * _a.bob_m.x * stride,
		-sin(_bob_phase_v) * _a.bob_m.y * stride - _a.swap_drop_m * rising + _w.viewmodel_kick_back * _a.kick_lift_share * kick + _fall_lag,
		_w.viewmodel_kick_back * kick)
	_viewmodel.rotation = Vector3(
		deg_to_rad(_w.viewmodel_kick_pitch_degrees) * kick - deg_to_rad(_a.swap_tilt_degrees) * rising + _sway.y,
		_sway.x,
		deg_to_rad(_a.reload_tilt_degrees) * sin(PI * inventory.reload_progress()) + deg_to_rad(_a.bob_roll_degrees) * sin(_bob_phase_h) * stride)
	_viewmodel.idle(delta)


## A charging rail: the glow grows, and when the charge is done the shot goes off along the
## aim as it is then. Drawing another weapon, dying or the input being stopped (the menu)
## lets the charge go with nothing spent.
func _step_charge(delta: float) -> void:
	if not alive or input_blocked or inventory.current != _charge_slot:
		_end_charge()
		return
	_charge_left -= delta
	_set_glow(_charge_slot, 1.0 + 3.0 * charge_progress())
	_viewmodels[_charge_slot].set_charge(charge_progress())  # the rail's coils, rm -rf's core (A1)
	if _charge_left > CHARGE_EPS:
		return
	_end_charge()
	if inventory.try_fire() == "":
		_fire()
		_apply_recoil()


func _end_charge() -> void:
	# The charging slot's own model gets its glow back, even when another weapon is now drawn.
	_set_glow(_charge_slot, 1.0)
	if _charge_slot >= 0 and _charge_slot < _viewmodels.size():
		_viewmodels[_charge_slot].set_charge(0.0)
	_charge_left = 0.0
	_charge_slot = -1


## The glow of slot `slot`'s viewmodel at `scale` times that weapon's own base.
func _set_glow(slot: int, scale: float) -> void:
	if slot < 0 or slot >= _viewmodels.size():
		return
	_viewmodels[slot].set_glow(inventory.defs[slot].viewmodel_glow_energy * scale)


## How far the rail's charge (or the rm -rf cannon's wind-up, C26) has come, from 0 to 1; 0 when
## it is not charging.
func charge_progress() -> float:
	if _charge_left <= 0.0 or _charge_total <= 0.0:
		return 0.0
	return clampf(1.0 - _charge_left / _charge_total, 0.0, 1.0)


func is_charging() -> bool:
	return _charge_left > 0.0


## SIGSTOP (C18): a round's end stops it at once; a new round fills its meter.
func end_sigstop() -> void:
	if sigstop != null and sigstop.meter != null:
		sigstop.end_now()


func refill_sigstop() -> void:
	if sigstop != null and sigstop.meter != null:
		sigstop.refill()


## The ult meter (C17): what a hit with another weapon earned, and back to empty.
func add_meter(amount: float) -> void:
	inventory.add_meter(amount)


func reset_meter() -> void:
	inventory.reset_meter()


## What the loadout's ult gains for a hit taking `share` of a target's health; 0 with no ult.
func meter_gain(share: float, killed: bool) -> float:
	var slot := inventory.ult_slot()
	return inventory.defs[slot].meter_gain(share, killed) if slot >= 0 else 0.0


## True when the player's last rail shot struck player `id` in the head zone (C17).
func took_head(id: int) -> bool:
	return _rail_heads.get(id, false)


## True when `point` is in this body's head zone: the top HEAD_ZONE_M of the capsule.
func is_head_hit(point: Vector3) -> bool:
	var shape := ($Shape as CollisionShape3D).shape as CapsuleShape3D
	var top := global_position.y + (shape.height * 0.5 if shape != null else 0.9)
	return point.y >= top - WeaponDefScript.HEAD_ZONE_M


## One shot of the drawn weapon: one ray for a single shot, one per pellet for SIGTERM, each
## pellet's damage eased by its distance; the rail's one piercing ray; a thrown weapon throws
## (C19). Hits on this machine's own dummies land here (and, solo, fill the ult meter); in a
## match the host judges every shot at another player from the intent alone.
func _fire() -> void:
	if _w.is_thrown():
		_throw_from(inventory.current)
		return
	if _w.is_fork():
		_fire_fork()
		return
	if _w.is_seeker():
		_fire_grep()
		return
	if _w.is_slug():
		_fire_slug()
		return
	if _w.is_mine():
		_fire_mine()
		return
	if _w.is_ping():
		_fire_ping()
		return
	if _w.is_freeze():
		_fire_freeze()
		return
	if _w.is_chain():
		_fire_pipe()
		return
	shots_fired += 1
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	var hit_target := false
	var fx_root := _fx_root()
	if _w.pierce:
		hit_target = _fire_rail(origin, forward, fx_root)
	for dir in (PackedVector3Array() if _w.pierce else _pellets(forward)):
		var far_point := origin + dir * _w.fire_range
		var query := PhysicsRayQueryParameters3D.create(origin, far_point, _w.hit_mask)
		var result := get_world_3d().direct_space_state.intersect_ray(query)
		var end_point := far_point
		if not result.is_empty():
			end_point = result["position"]
			var normal: Vector3 = result["normal"]
			if normal.is_zero_approx():
				normal = -dir
			var landed := false
			var collider = result["collider"]
			if is_instance_valid(collider) and collider.has_method("hit"):
				var before: float = collider.call("health") if collider.has_method("health") else 0.0
				var base: float = _w.damage_at(origin.distance_to(end_point))
				landed = _strike(collider, base * _damage_scale(), end_point, dir, _w.id)
				if landed:
					_meter_from(collider, before, base)
			hit_target = hit_target or landed
			CannonFx.spawn_impact(fx_root, end_point, normal, landed, _w)
		CannonFx.spawn_beam(fx_root, muzzle_point(), end_point, _w)
	CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
	_kick()
	if _shake_on:
		_shake = maxf(_shake, _w.shake_m)
	_fire_sfx.play()
	if hit_target:
		hits_landed += 1
		_hit_sfx.play()
	shot_fired.emit(hit_target)
	fire_intent.emit(origin, forward, _w.id)


## The rail's one ray, piercing: every target on the line up to fire_range takes the hit,
## dummies and other players alike, and the first piece of the level stops it. Dummies it
## derezzes count as rail kills here at once; for other players this machine only notes
## which were struck in the head, for when the host's word of the kill arrives. True when a
## dummy took a hit.
func _fire_rail(origin: Vector3, dir: Vector3, fx_root: Node) -> bool:
	var space := get_world_3d().direct_space_state
	var far_point := origin + dir * _w.fire_range
	var end_point := far_point
	var exclude: Array[RID] = [get_rid()]
	var landed_any := false
	_rail_heads = {}
	for i in WeaponDefScript.PIERCE_LAST + 1:
		var query := PhysicsRayQueryParameters3D.create(origin, far_point, _w.hit_mask)
		query.exclude = exclude
		var result := space.intersect_ray(query)
		if result.is_empty():
			break
		var collider = result["collider"]
		var point: Vector3 = result["position"]
		var normal: Vector3 = result["normal"] if not (result["normal"] as Vector3).is_zero_approx() else -dir
		var dummy: bool = is_instance_valid(collider) and collider.has_method("hit")
		var avatar: bool = is_instance_valid(collider) and collider.has_meta("player_id")
		if not dummy and not avatar:
			end_point = point  # the level: the rail stops here
			CannonFx.spawn_impact(fx_root, point, normal, false, _w)
			break
		exclude.append(collider.get_rid())
		var owner_node: Node = collider if dummy else collider.get_parent()
		var head: bool = owner_node != null and owner_node.has_method("is_head_hit") and owner_node.call("is_head_hit", point)
		if dummy:
			var landed: bool = _strike(collider, _w.damage_at(origin.distance_to(point)) * _damage_scale(), point, dir, _w.id)
			landed_any = landed_any or landed
			if landed and collider.has_method("is_alive") and not collider.call("is_alive"):
				rail_kill.emit(head)
				if head:
					Progress.judged_feat(self, "rail_heads")  # a kill -9 headshot (C33)
		else:
			_rail_heads[int(collider.get_meta("player_id", 0))] = head
		CannonFx.spawn_impact(fx_root, point, normal, true, _w)
	CannonFx.spawn_beam(fx_root, muzzle_point(), end_point, _w)
	return landed_any


## A shot of fork() (C24): the muzzle flash, the kick and the sound here at once; the pellets
## fly as a volley (scripts/weapons/fork_volley.gd) from the eyes along the aim. Alone the
## volley runs here, its seed this player's own, and judges this arena's dummies (fork_hit);
## in a match only the intent goes, and the host runs the shot: every screen, this one too,
## draws its pellets from the host's seed. Root (C22) forks them once more.
func _fire_fork() -> void:
	shots_fired += 1
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
	_kick()
	if _shake_on:
		_shake = maxf(_shake, _w.shake_m)
	_fire_sfx.play()
	fire_intent.emit(origin, forward, _w.id)
	if match_meter:
		return
	var root: bool = sudo != null and sudo.state != null and sudo.is_root()
	var volley := ForkVolley.spawn(_fx_root(), _w, origin, forward, _pellet_rng.randi(), _w.forks_for(root), true, _w.hit_mask, _not_me, fork_hit.bind(_w))
	take_volley(volley)


## A volley of this player's own fork() or grep shot, alone or drawn from the host's word in a
## match: a fork()'s first fork is the "fork()" callout, and when it is done the shot counts as
## fired, and as a hit, with the weapon's own hit sound, when a pellet or dart of it landed here.
func take_volley(volley: Node) -> void:
	# Drawn coming out of this player's barrel (A4), alone or in a match; it still flies from the
	# eyes (Codex review: a match's volleys reach the player only here).
	if volley.has_method("draw_from"):
		volley.draw_from(muzzle_point())
	if volley.has_signal("forked"):
		volley.forked.connect(_on_volley_forked)
	if volley.has_signal("blasted"):
		volley.blasted.connect(_on_volley_blasted)
	volley.finished.connect(_on_volley_finished.bind(inventory.slot_of(volley.def.id)))


func _on_volley_blasted(_at: Vector3) -> void:
	rm_blast.emit()


func _on_volley_forked(gen: int) -> void:
	if gen == 1:
		fork_split.emit()


func _on_volley_finished(landed: int, slot: int) -> void:
	if landed > 0:
		hits_landed += 1
		if slot >= 0 and slot < _sfx.size():
			_sfx[slot][1].play()
	shot_fired.emit(landed > 0)


## A fork() pellet of generation `gen` (C24), or a grep dart (C25, always generation 0), met
## `collider` at `at`: on a daemon of this arena it lands with the weapon's damage for its
## generation (root's harder hit alone, C22), and fills the ult meter as the other weapons do.
## True when it landed. Never a player: in a match the host judges those.
func fork_hit(collider: Object, gen: int, at: Vector3, dir: Vector3, def: WeaponDefScript) -> bool:
	if not is_instance_valid(collider) or not collider.has_method("hit"):
		return false
	var before: float = collider.call("health") if collider.has_method("health") else 0.0
	var base: float = def.fork_damage(gen)
	var landed: bool = _strike(collider, base * _damage_scale(), at, dir, def.id)
	if landed:
		_meter_from(collider, before, base)
	return landed


## A shot of grep (C25): the muzzle flash, the kick and the sound here at once, and every mark
## spent. Alone a volley of darts runs here from the eyes along the aim, one homing on each mark
## (or one straight with none), its seed this player's own, judging this arena's dummies
## (fork_hit); in a match only the intent goes, its claims the marks' player ids
## (grep_claims()), and the host runs the shot: every screen, this one too, draws the darts the
## host believed.
func _fire_grep() -> void:
	shots_fired += 1
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
	_kick()
	if _shake_on:
		_shake = maxf(_shake, _w.shake_m)
	_fire_sfx.play()
	var held: Array = grep.spend()
	_claims = PackedInt32Array()
	for m in held:
		_claims.append(m["id"])
	fire_intent.emit(origin, forward, _w.id)
	_claims = PackedInt32Array()
	if match_meter:
		return
	var points := []
	for m in held:
		points.append(GrepLock.mark_point.bind(m["target"]))
	var volley := SeekerVolley.spawn(_fx_root(), _w, origin, forward, _pellet_rng.randi(), points, true, _w.hit_mask, _not_me, fork_hit.bind(_w))
	take_volley(volley)


## A shot of the rm -rf cannon (C26), its wind-up done: the muzzle flash, the kick and the sound
## here at once, and the weight for move_slow_s. Alone the slug flies here from the eyes along
## the aim and blasts this arena's daemons (_judge_slug); in a match only the intent goes, and
## the host runs the slug: every screen, this one too, draws it and its blast from the host.
func _fire_slug() -> void:
	shots_fired += 1
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
	_kick()
	if _shake_on:
		_shake = maxf(_shake, _w.shake_m)
	_fire_sfx.play()
	_slow_left = _w.move_slow_s
	_slow_scale = _w.move_factor()
	fire_intent.emit(origin, forward, _w.id)
	if match_meter:
		return
	var root: bool = sudo != null and sudo.state != null and sudo.is_root()
	var slug := RmSlug.spawn(_fx_root(), _w, origin, forward, root, true, _w.hit_mask, _not_me, _judge_slug.bind(_w, root))
	take_volley(slug)


## A placement of cron (C27): the small flash, kick and sound here at once. Alone the mine sticks
## where the aim meets the level within the placement range (at the feet with none), runs from
## here, judged by _judge_mine, and the crontab keeps its limit (the oldest removed, and noted);
## in a match only the intent goes, and the host places it. Root's mine gets its extra run.
func _fire_mine() -> void:
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
	_kick()
	_fire_sfx.play()
	fire_intent.emit(origin, forward, _w.id)
	if match_meter:
		return
	var root: bool = sudo != null and sudo.state != null and sudo.is_root()
	var place := CronMine.place(get_world_3d().direct_space_state, origin, forward, _w.place_range_m, global_position, _half_height())
	_placed += 1
	var mine := CronMine.spawn(_fx_root(), _w, place["at"], place["normal"], _placed, 0, _w.runs_for(root), true, false, _judge_mine.bind(_w))
	take_mine(mine)
	var live := _live_jobs()
	if live.size() > _w.crontab_limit:
		live[0].remove(CronMine.CRONTAB)
		note_crontab_full(_w)


## A ping (C28): the small flash, kick and sound here at once. Alone the ring goes out from this
## player's middle, deciding (it staggers a daemon caught mid-tell) and revealing here; in a match only
## the intent goes: the host sends the ring from where it heard this player, judges its daemons, and
## this screen draws the ring and outlines what it meets. Never a shot: no damage, no accuracy.
func _fire_ping() -> void:
	pings_sent += 1
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
	_kick()
	_fire_sfx.play()
	fire_intent.emit(origin, forward, _w.id)
	if match_meter:
		return
	last_ping = PingPulseScript.spawn(_fx_root(), _w, global_position, global_position.y - _half_height(), true, true)
	if last_ping != null and last_ping.has_signal("met"):
		last_ping.met.connect(func(_dummy: Node3D): Progress.judged_feat(self, "pings"))  # each daemon found (C33)


## True when fire asks for a shot this frame: a click, or for the freeze beam fire held (C29).
func _wants_fire() -> bool:
	return _fire_pressed or (_w.is_freeze() and (_fire_held or hold_fire))


## One tick of chmod 000's beam (C29): one ray along the aim to its reach; what it meets takes the tick's
## seconds of beam here (this arena's daemons and ICE, alone and hosting: their freeze meters; a joiner's
## copies take nothing, the host judges), a freeze it made plays the weapon's hit sound; in a match the
## intent goes too, for the host to judge the players it meets. The first tick of a beam flashes the
## muzzle and starts its sound. Never a shot: no damage, no accuracy.
func _fire_freeze() -> void:
	beam_ticks += 1
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	var hit := _beam_ray(origin, forward)
	beam_target = hit["collider"]
	beam_end = hit["end"]
	if beam_target != null and beam_target.has_method("chill") and beam_target.call("chill", _w.fire_cooldown, beam_end, forward, _w.id) == true:
		freezes_made += 1
		Progress.judged_feat(self, "freezes")  # a freeze earns toward chmod 000's unlocks (C33)
		_hit_sfx.play()
	if _beaming <= 0.0:
		CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
		_fire_sfx.play()
	_beaming = maxf(_beaming, 0.01)
	_kick()
	fire_intent.emit(origin, forward, _w.id)


## One chain of pipe | (C30): one ray along the aim meets the first target, the chain arcs on from it over
## everything that could be a link here, and is drawn from the muzzle. Alone and hosting, this arena's
## daemons and ICE on it take their links now (the frozen-hit rule, exploit's seams and ICE's cap are their
## own); a joiner's copies take nothing. In a match the intent goes as for any shot: the host judges the
## players on it (this chain itself when this is the host: pipe_last()).
func _fire_pipe() -> void:
	shots_fired += 1
	chains_run += 1
	var origin := _camera.global_position
	var forward := -_camera.global_transform.basis.z
	var far := origin + forward * _w.fire_range
	var query := PhysicsRayQueryParameters3D.create(origin, far, _w.hit_mask)
	query.exclude = _not_me()
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	var end: Vector3 = result["position"] if not result.is_empty() else far
	var first := {}
	chain_end = "miss"
	if not result.is_empty():
		var collider = result["collider"]
		if is_instance_valid(collider) and collider.has_meta("player_id"):
			var avatar = collider.get_parent()
			if avatar is Node3D and GrepLock.alive(avatar) and avatar.get("protected") != true:
				first = PipeChain.player_target(avatar, int(collider.get_meta("player_id", 0)), String(avatar.get("player_name")))
			else:
				chain_end = "protected"
		else:
			first = PipeChain.target_of(collider)
	var root: bool = sudo != null and sudo.state != null and sudo.is_root()
	var report := {}
	last_chain = PipeChain.build(first, end, _pipe_pool(), _pipe_sight, _w.pipe_tuning(), _w.damage, root, report)
	chain_walled = report.get("walled", false) == true
	chain_frame = Engine.get_physics_frames()
	chain_age = 0.0
	if not first.is_empty():
		chain_end = "wall" if first["kind"] == PipeChain.Kind.WALL else ("black" if first["kind"] == PipeChain.Kind.BLACK else "")
	var points := PipeChain.points_of(last_chain)
	_pipe_arc.fire(muzzle_point(), points if not points.is_empty() else PackedVector3Array([end]), last_chain.size())
	# The links this machine lands: every one that is not a player (whose hits the host judges).
	var hit_target := false
	var from := origin
	var linked := 0
	for link in last_chain:
		var point: Vector3 = link["point"]
		var node = link["node"]
		if link["kind"] != PipeChain.Kind.PLAYER and is_instance_valid(node) and node.has_method("hit"):
			var before: float = node.call("health") if node.has_method("health") else 0.0
			var base: float = link["damage"]
			var landed: bool = _strike(node, base * _damage_scale(), point, (point - from).normalized(), _w.id)
			if landed:
				_meter_from(node, before, base)
				linked += 1
			hit_target = hit_target or landed
		from = point
	if linked >= CHAIN_FEAT_LINKS:
		Progress.judged_feat(self, "chains3")  # a chain through three or more (C33)
	CannonFx.spawn_muzzle_flash(_muzzle, _w, Palette.HOSTILE_RED if _root_look else Color.TRANSPARENT)
	_kick()
	if _shake_on:
		_shake = maxf(_shake, _w.shake_m)
	_viewmodel.set("streaming", 1.0)
	_fire_sfx.play()
	if hit_target:
		hits_landed += 1
		_hit_sfx.play()
	shot_fired.emit(hit_target)
	fire_intent.emit(origin, forward, _w.id)


## Everything that could be a link of this player's chain now: this arena's living daemons, its hunter and
## nodes, and in a match the other players' avatars that are shown, alive and out of spawn protection.
func _pipe_pool() -> Array:
	var pool := PipeChain.pool_in(get_parent())
	var session = grep.session if grep != null else null
	if session != null and is_instance_valid(session) and session.has_method("is_online") and session.is_online():
		for id in session.avatars:
			var avatar = session.avatars[id]
			if avatar is Node3D and GrepLock.alive(avatar) and avatar.get("protected") != true:
				pool.append(PipeChain.player_target(avatar, int(id), String(avatar.get("player_name"))))
	return pool


## True when nothing of the level lies between `a` and `b`: a chain never arcs through a wall (C30).
func _pipe_sight(a: Vector3, b: Vector3) -> bool:
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a, b, LEVEL_MASK)).is_empty()


## /dev/null (C31): a hole of this player's, alone or told by the match's session: the readout's, and its
## discards the round HUD's callout.
func take_hole(hole: Node3D) -> void:
	last_hole = hole
	if hole != null and hole.has_signal("discarded") and not hole.discarded.is_connected(_on_hole_discarded):
		hole.discarded.connect(_on_hole_discarded)


func _on_hole_discarded(_what: Node, _at: Vector3) -> void:
	hole_discarded.emit()
	Progress.judged_feat(self, "discards")  # a discard earns toward /dev/null's unlocks (C33)


## This player's SIGHUP burst (C32): kept, its catches the round HUD's callout (once a burst).
func take_hup_burst(burst: Node3D) -> void:
	last_hup = burst
	if burst != null and burst.has_signal("caught") and not burst.caught.is_connected(_on_hup_caught):
		burst.caught.connect(_on_hup_caught.bind(burst))


func _on_hup_caught(_what: Node, _at: Vector3, burst: Node3D) -> void:
	Progress.judged_feat(self, "hups")  # each one hung up earns toward SIGHUP's unlocks (C33)
	if is_instance_valid(burst) and burst.get("caught_count") == 1:
		hup_caught.emit()


## Another player's SIGHUP caught this player (C32, the host's word in a match): confused on this screen alone
## for `seconds`, the drawn crosshair drifting by up to `drift_px`. Never while dead; a second one while
## confused starts it over, never longer. No control is touched.
func take_hup(seconds: float, drift_px: float) -> void:
	if not alive or not is_finite(seconds) or seconds <= 0.0:
		return
	hups_taken += 1
	hup_s = minf(seconds, 6.0)
	hup_left = hup_s
	hup_drift_px = clampf(drift_px, 0.0, 80.0) if is_finite(drift_px) else 0.0


## How confused this player's screen is now, 0 to 1 (C32): 1 as it is caught, easing out over its last third.
func hup_amount() -> float:
	if hup_left <= 0.0 or hup_s <= 0.0:
		return 0.0
	return clampf(hup_left / (hup_s / 3.0), 0.0, 1.0)


## How this player's own hole lands its damage on a daemon or a piece of ICE it holds (C31): `def`'s hit at
## this player's strength (root's harder, C22), the ult meter filled solo as the other weapons fill it.
func hole_judge(def: WeaponDefScript) -> Callable:
	return func(node: Node, damage: float, point: Vector3, way: Vector3) -> bool:
		if not is_instance_valid(node) or not node.has_method("hit"):
			return false
		var before: float = node.call("health") if node.has_method("health") else 0.0
		var landed: bool = _strike(node, damage * _damage_scale(), point, way, def.id)
		if landed and not match_meter and node.has_method("health"):
			var max_health = node.get("max_health")
			if max_health is float and max_health > 0.0:
				var killed: bool = node.has_method("is_alive") and not node.call("is_alive")
				inventory.add_meter(meter_gain(clampf(minf(damage, before), 0.0, before) / float(max_health), killed))
		if landed:
			hits_landed += 1
		return landed


## /dev/null (C31): every other player's open hole drags this player toward its core: level, each hole's
## at most its player_pull_cap (under a run, so running out gets out), never through the level. Never its
## own hole, never while dead or spawn-protected; alone no one else throws, so nothing drags it.
func _drag_by_holes(delta: float) -> void:
	hole_drag = Vector3.ZERO
	var session = grep.session if grep != null else null
	if not alive or session == null or not is_instance_valid(session) or not session.is_online():
		return
	if session.protected_now(session.my_id):
		return
	var root = session.get("_arena")
	if root == null or not is_instance_valid(root):
		return
	hole_drag = DevNullHoleScript.drag_on(root, global_position, session.my_id, get_world_3d().direct_space_state)
	if hole_drag.is_zero_approx():
		return
	var hit := move_and_collide(hole_drag * delta)
	if hit != null:
		move_and_collide(hit.get_remainder().slide(hit.get_normal()))


## This player's chain of this physics frame, for the host to judge its own shot by (C30): the same links
## its look and its own hits came from, never a second chain built after those hits changed the arena.
## Empty once the frame is over.
func pipe_last() -> Array:
	return last_chain if chain_frame == Engine.get_physics_frames() else []


## pipe |'s look (C30), for the checks.
func pipe_arc() -> Node3D:
	return _pipe_arc


## The freeze beam's ray from `origin` along `forward` (C29): {end, collider}, the collider null for none
## (the beam ran its reach) and for the level's own pieces.
func _beam_ray(origin: Vector3, forward: Vector3) -> Dictionary:
	var far := origin + forward * _w.fire_range
	var query := PhysicsRayQueryParameters3D.create(origin, far, _w.hit_mask)
	query.exclude = _not_me()
	var result := get_world_3d().direct_space_state.intersect_ray(query)
	if result.is_empty():
		return {"end": far, "collider": null}
	var collider = result["collider"]
	var target: bool = is_instance_valid(collider) and (collider.has_method("chill") or collider.has_method("hit") or collider.has_meta("player_id"))
	return {"end": result["position"], "collider": collider if target else null}


## The beam's look each frame (C29): while chmod 000 is drawn, fire is held and its coolant lets it run,
## the beam stretches from the muzzle to where the aim meets something now, and the model's tumblers
## spin up; else it lets go. The coolant lights the tank's cells.
func _step_beam(delta: float) -> void:
	if _freeze_beam == null:
		return
	# Only between ticks (its interval) or ready: never drawing, jammed by ICE, or venting.
	var why := inventory.fire_block()
	var running: bool = _w.is_freeze() and alive and not frozen_now() and _wants_fire() and (why == "" or why == Inventory.BLOCK_COOLDOWN)
	if running:
		var origin := _camera.global_position
		var forward := -_camera.global_transform.basis.z
		var hit := _beam_ray(origin, forward)
		var struck: bool = hit["collider"] != null and hit["collider"].has_method("chill")
		_freeze_beam.aim(muzzle_point(), hit["end"], struck)
		_beaming = minf(_beaming + delta * 6.0, 1.0)
	else:
		if _beaming > 0.0:
			_freeze_beam.stop()
		_beaming = maxf(_beaming - delta * 3.0, 0.0)
		if _beaming <= 0.0:
			beam_target = null
	if _w.is_freeze():
		var tank = inventory.coolant(inventory.current)
		_viewmodel.set_charge(tank.share() if tank != null else 0.0)
		_viewmodel.set("beaming", _beaming)


## Lets the freeze beam go at once (a death, a respawn).
func _stop_beam() -> void:
	if _freeze_beam != null:
		_freeze_beam.stop()
	_beaming = 0.0
	beam_target = null


## True while the freeze beam runs (C29), for the HUD and the checks.
func beaming() -> bool:
	return _beaming > 0.0 and _freeze_beam != null and _freeze_beam.on()


## The beam's look (C29), for the checks.
func freeze_beam() -> Node3D:
	return _freeze_beam


## True while the bank key is held (C29): 1 to 9 then draw bank 2's weapons.
func bank_held() -> bool:
	return Input.is_action_pressed(_act(&"weapon_bank"))


## True while chmod 000 holds this player frozen (C29, the host's word in a match).
func frozen_now() -> bool:
	return frost != null and frost.frozen() and alive


## The host's word on this player's freeze meter (C29): the bits Frost packs. A freeze lets the beam go.
func take_frost(bits: int) -> void:
	if frost == null:
		return
	if frost.take_bits(bits):
		_stop_beam()
		if _charge_left > 0.0:
			_end_charge()


## How far ping's cooldown has come back (C28), 0 just sent to 1 ready: its dish's rings and the strip.
func ping_ready() -> float:
	var slot := -1
	for i in inventory.defs.size():
		if inventory.defs[i].is_ping():
			slot = i
	if slot < 0:
		return 0.0
	var wait: float = inventory.defs[slot].fire_cooldown
	return clampf(1.0 - inventory.cooldowns[slot] / maxf(wait, 0.0001), 0.0, 1.0)


## A mine of this player's (C27): kept for the strip's count, its first run the callout.
func take_mine(mine: Node) -> void:
	_jobs = _live_jobs()
	_jobs.append(mine)
	mine.ran.connect(_on_mine_ran.bind(mine))


func _on_mine_ran(left: int, _at: Vector3, mine: Node) -> void:
	if is_instance_valid(mine) and left == mine.runs_total - 1:
		cron_ran.emit()


## This player's mines still running, oldest first.
func _live_jobs() -> Array:
	return _jobs.filter(func(m): return is_instance_valid(m) and m.running())


## How many of this player's jobs run now (C27): the strip's "crontab N/limit".
func crontab_count() -> int:
	return _live_jobs().size()


## The crontab was full and its oldest job went: the strip says so for crontab_note_s.
func note_crontab_full(def: WeaponDefScript) -> void:
	_crontab_note_left = def.crontab_note_s


func crontab_noted() -> bool:
	return _crontab_note_left > 0.0


## A new round, alone: every job of this player's ends (C27). In a match the host owns them.
func clear_jobs() -> void:
	if match_meter:
		return
	for mine in _live_jobs():
		mine.remove(CronMine.GONE)
	_jobs = []


## Half the body's height: from its middle down to its feet.
func _half_height() -> float:
	var shape := ($Shape as CollisionShape3D).shape as CapsuleShape3D
	return shape.height * 0.5 if shape != null else DUMMY_MIDDLE_M


## Alone, a run of this player's cron mine at `at` (C27): every daemon of this arena within the
## blast's radius with nothing of the level between takes the blast's damage for its distance at
## this player's strength (root's harder hit, C22). The player itself is never hurt by its own
## mines (nor has health alone). How many it hurt.
func _judge_mine(at: Vector3, def: WeaponDefScript) -> int:
	return _judge_slug(at, def, false)


## Alone, the blast of this player's rm -rf slug at `at` (C26): every daemon of this arena whose
## middle is within the blast's radius (root's larger one with `root`), with nothing of the level
## between, takes the blast's damage for its distance at this player's strength (root's harder
## hit alone, C22) and fills the ult meter as the other weapons do. The player itself has no
## health alone. How many it hurt.
func _judge_slug(at: Vector3, def: WeaponDefScript, root: bool) -> int:
	var arena := _fx_root()
	var space := get_world_3d().direct_space_state
	var hurt := 0
	for dummy in get_tree().get_nodes_in_group("targets"):
		if not arena.is_ancestor_of(dummy) or not dummy.has_method("hit") or (dummy.has_method("is_alive") and not dummy.call("is_alive")):
			continue
		var middle: Vector3 = (dummy as Node3D).global_position + Vector3.UP * DUMMY_MIDDLE_M
		var base: float = def.blast_damage_at(at.distance_to(middle), root)
		if base <= 0.0:
			continue
		var sight := PhysicsRayQueryParameters3D.create(at + Vector3.UP * ForkBomb.SIGHT_LIFT_M, middle, 1)
		if not space.intersect_ray(sight).is_empty():
			continue  # a wall between: the blast does not reach
		var before: float = dummy.call("health") if dummy.has_method("health") else 0.0
		if _strike(dummy, base * _damage_scale(), middle, (middle - at).normalized(), def.id):
			hurt += 1
			_meter_from(dummy, before, base)
	var ice := IceDirector.of(self)
	if ice != null:
		hurt += ice.blast(at, func(dist: float) -> float: return def.blast_damage_at(dist, root), _damage_scale(), def.id, space)  # and ICE (I1)
	return hurt


## The marks' player ids the grep shot being sent claims (C25): the session reads them while
## the intent is emitted. Empty at any other moment.
func grep_claims() -> PackedInt32Array:
	return _claims


## grep's lock for this physics step (C25): with grep in hand and drawn, its marks are kept and
## a lock builds while the aim is held (or toggled) and nothing blocks the input.
func _step_grep(delta: float) -> void:
	if grep == null or not _w.is_seeker() or not alive:
		return
	var root: bool = sudo != null and sudo.state != null and sudo.is_root()
	var aiming := _aiming and not input_blocked and not inventory.is_swapping()
	grep.step(delta, _w, _camera.global_position, -_camera.global_transform.basis.z, aiming, root)


## What this player's own pellets pass through: its own body.
func _not_me() -> Array[RID]:
	return [get_rid()]


## Solo, a hit on a dummy with a weapon other than the ult fills the meter: the share of the
## dummy's health it took, and the kill bonus if it went down. In a match only the host's
## results fill it. `base` is the hit at user's strength: root's harder hit counts as that,
## so root fills the meter no faster (C22).
func _meter_from(dummy: Node, before: float, base: float) -> void:
	if match_meter or _w.is_ult() or not dummy.has_method("health"):
		return
	var max_health = dummy.get("max_health")
	if not (max_health is float) or max_health <= 0.0:
		return
	var killed: bool = dummy.has_method("is_alive") and not dummy.call("is_alive")
	var share: float = clampf(minf(base, before), 0.0, before) / float(max_health)
	inventory.add_meter(meter_gain(share, killed))


## G: one fork bomb thrown from its own slot without drawing it (C19). False when there is
## none to throw (no thrown weapon, none left, inside its interval, or derezzed).
func quick_throw() -> bool:
	var slot := inventory.thrown_slot()
	if slot < 0 or not slot_carried(slot) or not alive or _bombs_full(slot) or inventory.try_throw(slot) != "":
		return false
	_throw_from(slot)
	return true


## True solo while this player's live bomblets are at the fork bomb's cap: no throw, and no
## bomb spent (in a match the host keeps the cap).
func _bombs_full(slot: int) -> bool:
	var tuning: Resource = inventory.defs[slot].projectile
	if tuning == null or match_meter:
		return false
	if inventory.defs[slot].is_hole():
		return DevNullHoleScript.live_of(_fx_root(), "solo") >= tuning.live_cap  # /dev/null's own holes (C31)
	if inventory.defs[slot].is_hup():
		return SighupBurstScript.live_of(_fx_root(), "solo") >= tuning.live_cap  # SIGHUP's devices in the air (C32)
	return ForkBomb.live_of(_fx_root(), "solo") >= tuning.live_cap


## A throw of the thrown weapon in `slot`, its bomb already spent: from just in front of the
## eyes along the aim. Solo its chain runs here, judged by _judge_blast(); in a match the
## intent goes to the session and the host runs it.
func _throw_from(slot: int) -> void:
	var def: WeaponDefScript = inventory.defs[slot]
	var forward := -_camera.global_transform.basis.z
	var eye := _camera.global_position
	var origin := eye + forward * THROW_AHEAD_M
	# Never past the level: against a wall the bomb leaves on this side of it (a ray that
	# starts inside a wall would not see it, and the bomb would fly on beyond).
	var probe := PhysicsRayQueryParameters3D.create(eye, origin, 1)
	var wall := get_world_3d().direct_space_state.intersect_ray(probe)
	if not wall.is_empty():
		origin = eye + forward * maxf(eye.distance_to(wall["position"]) - THROW_CLEAR_M, 0.0)
	_sfx[slot][0].play()
	if slot == inventory.current:
		_viewmodel_kick = 1.0
	throw_intent.emit(origin, forward, def.id)
	if match_meter:
		return
	var never: Array[RID] = [get_rid()]
	if def.is_hole():
		# /dev/null (C31): alone its hole runs here, this player's own hits on what it holds.
		var root: bool = sudo != null and sudo.state != null and sudo.is_root()
		var hole := DevNullHoleScript.spawn(_fx_root(), def.hole_tuning(), origin, DevNullHoleScript.throw_velocity(def.hole_tuning(), forward), _bomb_rng.randi(), "solo", true, 0, root, def.light_skin, never, hole_judge(def))
		take_hole(hole)
		return
	if def.is_hup():
		# SIGHUP (C32): alone its burst runs here and confuses what it reaches.
		var root_on: bool = sudo != null and sudo.state != null and sudo.is_root()
		var burst := SighupBurstScript.spawn(_fx_root(), def.hup_tuning(), origin, SighupBurstScript.throw_velocity(def.hup_tuning(), forward), _bomb_rng.randi(), "solo", true, 0, root_on, def.light_skin, never)
		take_hup_burst(burst)
		return
	var chain := ForkBomb.spawn(_fx_root(), def.projectile, origin, ForkBomb.throw_velocity(def.projectile, forward), _bomb_rng.randi(), "solo", true, def.light_skin, never, _judge_blast.bind(def, {}))
	chain.blasted.connect(_on_bomb_blasted)


## The first blast of a throw (generation 0): the callout.
func _on_bomb_blasted(gen: int, _index: int, _at: Vector3) -> void:
	if gen == 0:
		fork_bomb_burst.emit()


## Solo, a blast of this player's fork bomb: every daemon of this arena within its radius,
## with nothing of the level between the blast and the daemon's middle, takes the tuning's
## damage for its distance (the thrower is never hurt: no self-damage). A daemon it hurts
## fills the ult meter as the other weapons do.
func _judge_blast(_gen: int, _index: int, at: Vector3, def: WeaponDefScript, tally: Dictionary = {}) -> void:
	var tuning: Resource = def.projectile
	var root := _fx_root()
	var space := get_world_3d().direct_space_state
	for dummy in get_tree().get_nodes_in_group("targets"):
		if not root.is_ancestor_of(dummy) or not dummy.has_method("hit") or (dummy.has_method("is_alive") and not dummy.call("is_alive")):
			continue
		var middle: Vector3 = (dummy as Node3D).global_position + Vector3.UP * DUMMY_MIDDLE_M
		var base: float = tuning.damage_at(at.distance_to(middle))
		var amount: float = base * _damage_scale()
		if amount <= 0.0:
			continue
		var sight := PhysicsRayQueryParameters3D.create(at + Vector3.UP * ForkBomb.SIGHT_LIFT_M, middle, 1)
		if not space.intersect_ray(sight).is_empty():
			continue  # a wall between: the blast does not reach
		var before: float = dummy.call("health") if dummy.has_method("health") else 0.0
		var struck: bool = _strike(dummy, amount, middle, (middle - at).normalized(), def.id)
		if struck and dummy.has_method("is_alive") and not dummy.call("is_alive"):
			tally["kills"] = int(tally.get("kills", 0)) + 1
			if tally["kills"] == BOMB_FEAT_KILLS:
				Progress.judged_feat(self, "bomb_triples")  # one fork bomb's tree derezzed three (C33)
		if struck and not match_meter:
			var max_health = dummy.get("max_health")
			if max_health is float and max_health > 0.0:
				var killed: bool = dummy.has_method("is_alive") and not dummy.call("is_alive")
				inventory.add_meter(meter_gain(clampf(minf(base, before), 0.0, before) / max_health, killed))  # at user's strength (C22)
	var ice := IceDirector.of(self)
	if ice != null:
		ice.blast(at, func(dist: float) -> float: return tuning.damage_at(dist), _damage_scale(), def.id, space)  # and ICE (I1)


## How hard this player's weapons hit right now, alone: root's damage_scale, or 1 as user
## (C22). In a match 1: only the host applies root's harder hits, where it judges them; since
## C27b the host's own hits on its daemons, in a match where they fight, are such a judgement.
func _damage_scale() -> float:
	if sudo == null or sudo.state == null:
		return 1.0
	if match_meter and not _judges_daemons():
		return 1.0
	return sudo.damage_scale()


## True while this machine's own hits on its daemons are the match's (C27b): hosting a match whose
## daemons fight. Root's harder hits then land on them here, as the host lands a joiner's (Codex
## review); the host's word on root is this player's sudo state.
func _judges_daemons() -> bool:
	var director := DaemonDirector.of(self)
	return director != null and director.mode == DaemonDirector.Mode.RUN


## A daemon of this arena went down: alone, a kill toward a sudo charge (C22).
func on_dummy_downed() -> void:
	if sudo != null and sudo.state != null and ability_ok("sudo"):
		sudo.local_kill()


## Root's free ammo for this physics step, and its look on every viewmodel when it changes.
func _step_root() -> void:
	var root: bool = sudo != null and sudo.state != null and sudo.is_root()
	inventory.free_ammo = root
	if root == _root_look:
		return
	_root_look = root
	var scale: float = sudo.tuning_in_use().glow_scale if root else 1.0
	for i in _viewmodels.size():
		var color: Color = Palette.HOSTILE_RED if root else inventory.defs[i].skin_body()
		var beam: Color = Palette.HOSTILE_RED if root else inventory.defs[i].skin_beam()
		_viewmodels[i].set_look(color, beam, inventory.defs[i].viewmodel_glow_energy * scale)


## True while the weapons wear root's red (C22).
func shows_root() -> bool:
	return _root_look


## The bombs back to full: a new round (C19). In a match the host's count decides.
func refill_bombs() -> void:
	if inventory != null and not match_meter:
		inventory.refill_thrown()


## Puts the drawn weapon in view, with its muzzle and its sounds.
func _show_weapon() -> void:
	if grep != null:
		grep.clear()  # putting grep away, or drawing it again, drops its marks (C25)
	_w = inventory.def()
	for i in _viewmodels.size():
		_viewmodels[i].visible = i == inventory.current and alive
	_viewmodel = _viewmodels[inventory.current]
	_muzzle = _viewmodel.muzzle
	_fire_sfx = _sfx[inventory.current][0]
	_hit_sfx = _sfx[inventory.current][1]
	_reload_sfx = _sfx[inventory.current][2]
	_viewmodel_kick = 0.0


## Puts the recoil on the camera, clamped so aim plus recoil stays within the pitch limit.
func _apply_recoil() -> void:
	var pitch_room := maxf(deg_to_rad(_t.pitch_limit_degrees) - _head.rotation.x, 0.0)
	_recoil.x = minf(_recoil.x, pitch_room)
	_camera.rotation = Vector3(_recoil.x, _recoil.y, deg_to_rad(SLUMP_ROLL_DEGREES) * slump)


## Every pellet's direction for a shot along `forward`: the weapon's spread, or all of them
## straight along it while SIGSTOP holds this player's hands steady (C18).
func _pellets(forward: Vector3) -> PackedVector3Array:
	if sigstop != null and sigstop.steady():
		return _w.steady_directions(forward)
	var dirs := _w.pellet_directions(forward, _pellet_rng)
	if steady_scale != 1.0:
		# A co-op tile's trade (W6): every pellet's angle off the aim times the scale.
		var aim := forward.normalized()
		for i in dirs.size():
			var off := aim.angle_to(dirs[i])
			var axis := aim.cross(dirs[i])
			if off > 0.0 and not axis.is_zero_approx():
				dirs[i] = aim.rotated(axis.normalized(), off * steady_scale)
	return dirs


## Camera kick up plus a small random yaw, both capped, and a cannon jolt. None while SIGSTOP
## holds the hands steady (C18): the viewmodel still kicks.
func _kick() -> void:
	_viewmodel_kick = 1.0
	if sigstop != null and sigstop.steady():
		return
	var max_pitch := deg_to_rad(_w.recoil_max_pitch_degrees)
	var max_yaw := deg_to_rad(_w.recoil_max_yaw_degrees)
	var yaw := deg_to_rad(_rng.randf_range(-_w.recoil_yaw_degrees, _w.recoil_yaw_degrees)) * steady_scale
	_recoil.x = minf(_recoil.x + deg_to_rad(_w.recoil_pitch_degrees) * steady_scale, max_pitch)
	_recoil.y = clampf(_recoil.y + yaw, -max_yaw, max_yaw)


## A hit of this player's weapon on `target` (a daemon, or ICE): its `hit`, true when it landed. The target is told who
## struck it first (W6: co-op credits each kill to the player whose hit took it down).
func _strike(target: Object, amount: float, point: Vector3, dir: Vector3, source: String) -> bool:
	if "struck_by" in target:
		target.set("struck_by", self)
	var landed: bool = target.call("hit", amount, point, dir, source) == true
	if not landed and target.has_method("refuses") and target.call("refuses", source) and Engine.get_process_frames() != _refused_frame:
		_refused_frame = Engine.get_process_frames()
		shot_refused.emit()  # P2: the blocked marker, not the hit marker
	return landed


## Where world-space effects live: the running scene, or the player's parent in tests.
func _fx_root() -> Node:
	var scene := get_tree().current_scene
	return scene if scene != null else get_parent()


## The weapon's model in first person (A1, scripts/viewmodels/), the one its viewmodel_model names,
## out of view until drawn.
func _build_viewmodel(def: WeaponDefScript) -> Viewmodel:
	var model := Viewmodel.make(def)
	_viewmodel_rig.add_child(model)
	return model


func _make_sfx_player(stream: AudioStream, def: WeaponDefScript) -> AudioStreamPlayer:
	var sfx := AudioStreamPlayer.new()
	sfx.stream = stream
	sfx.bus = SettingsApply.EFFECTS
	sfx.volume_db = Sfx.volume_db(def.master_volume)
	sfx.max_polyphony = def.sfx_polyphony
	add_child(sfx)
	return sfx


func _on_setting_changed(_section: String, _key: String) -> void:
	_read_settings()


func _read_settings() -> void:
	_invert_y = _settings.value("controls", "invert_y")
	_mouse_scale = _settings.value("controls", "mouse_sensitivity")
	_ads_scale = _settings.value("controls", "ads_sensitivity")
	_crouch_toggles = _settings.value("controls", "crouch_mode") == "toggle"
	_aim_toggles = _settings.value("controls", "aim_mode") == "toggle"
	_fov_setting = _settings.value("video", "fov")
	_shake_on = _settings.value("hud", "screen_shake")
	_speed_fx_on = _settings.value("hud", "motion_blur")
