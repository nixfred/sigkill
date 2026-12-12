class_name DaemonDirector
extends Node
## The arena's daemons fighting back (C27b): one of these lives beside the arena (main.gd makes
## it) and steps every daemon's brain (scripts/fight/daemon_brain.gd) each physics frame, in
## a fixed order. It says who the daemons may hunt (alone the player; hosting, every player of the
## match: its own and each joiner's avatar), where each is and whether it is alive, attackable
## (not spawn-protected) or frozen by SIGSTOP; it keeps the attacker cap (at most max_attackers
## daemons in a tell or a strike on one player at a time); it checks sight and walls against the
## level; it throws the zombies' bolts from a fixed pool (scripts/fight/glitch_bolt.gd); it passes a
## ping's ring meeting a daemon (C28) on to its brain, which staggers when caught mid-tell; and it
## lands every hit through the combat path, the difficulty's damage scale on it: alone through
## the player's own health (scripts/fight/solo_life.gd, which runs the match's combat rules),
## hosting through the session (scripts/net/net_session.gd), which judges it in the match's
## combat and tells everyone.
##
## Its mode: RUN alone or hosting (the brains decide), FOLLOW on a joiner (the brains play the
## host's word, judge nothing), REST in practice (the brains walk home and stand as the old
## never-attack dummies). Alone the settings decide practice and the difficulty; in a match the
## host's do, as its light-trail rule (a joiner's own count for nothing).
##
## ICEbreakers (I2, scripts/ice/breaker_director.gd): a cloaked player is hidden (prey_hidden(): no
## daemon spots it, sees it or ends a tell on it, so a hunt falls back to where it was last seen), and a
## decoy calling is prey of its own (an id below 0, never a player): within a decoy's pull a daemon (and
## hunter ICE, which shares this world) takes the decoy as its prey instead (lure_for()), knows where it
## is without sight (it calls), and what lands on it only flashes it (hurt()). Bolts meet decoys as
## they meet players (bodies()).
##
## SIGHUP (C32): a confused daemon's lash at another daemon lands here too (hurt_daemon()): only while the
## brains decide, on a living daemon of this arena (never a player, never ICE), as a hit on it with no
## weapon's name (the hunter adapts to weapons, not to a daemon's claws); its kill is the hangup's
## thrower's (alone this player's; in a match that player's, as any hit the host judges for a joiner).
##
## Fiction only: nothing here touches a real process, file or the system.

const GROUP := &"daemon_director"
const NODE_NAME := "DaemonDirector"
const TUNING_PATH := "res://resources/daemon_ai.tres"
const TARGET_GROUP := &"targets"
enum Mode { REST, RUN, FOLLOW }
## The bolts in flight at most, arena-wide: a fixed pool (sized for concurrent boss volleys and zombies).
const BOLTS := 20
## The level: what blocks sight, steps and bolts.
const LEVEL_MASK := 1
## A player's body round its middle, for a bolt passing it.
const BODY_RADIUS_M := 0.4
## On a joiner, how long a bolt of its own may fly before the host's word must list it, and how
## long after one of its bolts ended the host's word may not throw it again (its own channel).
const BOLT_GRACE_S := 0.3

## A DaemonAiTuning; null for resources/daemon_ai.tres. Set before the node enters the tree.
var tuning: DaemonAiTuning
## The local player (scripts/player.gd), its solo life, and the session beside the arena (null
## alone). Set by main.gd.
var player: Node3D = null
var life: Node = null
var session: Node = null
## The ICEbreakers' director (I2): who is cloaked, where the decoys call. Set by main.gd; null for none.
var breakers: Node = null
## Split-screen co-op (W6, scripts/coop/coop_hunt.gd), set by main.gd: while it runs the daemons hunt both players (ids 1
## and 2), each where it stands, up while not downed, and every hit lands through the mode's two lives.
var coop: Node = null
var mode: Mode = Mode.REST

var _brains: Array = []
var _slots := {}
var _bolts: Array[GlitchBolt] = []
var _arena: Node3D
## The host's last bolt id, this director's clock, and on a joiner when each bolt id last ended.
var _bolt_id := 0
var _clock := 0.0
var _ended := {}
## Whether a match was on at the last step: a match starting or ending is a mode's change too.
var _was_online := false
## A joiner's bolt further than this from the host's word of it is put where the host's is.
const BOLT_SNAP_M := 0.5


static func of(node: Node) -> DaemonDirector:
	if node == null or not node.is_inside_tree():
		return null
	for d in node.get_tree().get_nodes_in_group(GROUP):
		var host := (d as Node).get_parent()
		if host != null and (host == node or host.is_ancestor_of(node)):
			return d
	return null


func _init() -> void:
	name = NODE_NAME


func _ready() -> void:
	add_to_group(GROUP)
	_arena = get_parent() as Node3D
	if not (tuning is DaemonAiTuning):
		tuning = load(TUNING_PATH)
	if tuning == null or not tuning.problems().is_empty():
		if tuning != null:
			for issue in tuning.problems():
				push_warning("daemon AI tuning: " + issue + "; using the built-in defaults instead")
		tuning = DaemonAiTuning.new()
	for i in BOLTS:
		var bolt := GlitchBolt.new()
		bolt.name = "Bolt%d" % i
		_bolts.append(bolt)  # out of the tree until thrown: the trails let go of a bolt that leaves it
	_mode_now()


func _exit_tree() -> void:
	_slots.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for bolt in _bolts:
			if is_instance_valid(bolt) and not bolt.is_inside_tree():
				bolt.free()


func _physics_process(delta: float) -> void:
	_clock += delta
	_mode_now()
	_prune_slots()
	for brain in brains():
		match mode:
			Mode.RUN:
				brain.step(delta, self)
			Mode.FOLLOW:
				brain.follow(delta, self)
			_:
				brain.rest(delta, self)


## Every daemon's brain in this arena, in a fixed order (by the dummy's name).
func brains() -> Array:
	if _brains.is_empty() or not _all_valid():
		_brains = []
		var dummies := get_tree().get_nodes_in_group(TARGET_GROUP).filter(func(n): return _arena != null and _arena.is_ancestor_of(n) and n.get("brain") != null)
		dummies.sort_custom(func(a, b): return String(a.name) < String(b.name))
		for dummy in dummies:
			_brains.append(dummy.brain)
	return _brains


## The brains are looked for again at the next step (C37): a mission's daemon climbed out of a vent.
func forget_brains() -> void:
	_brains = []
	_prune_slots()


func _all_valid() -> bool:
	for brain in _brains:
		if not is_instance_valid(brain.dummy) or not brain.dummy.is_inside_tree():
			return false
	return true


## True while the brains decide here: alone, or hosting a match.
func runs() -> bool:
	return mode == Mode.RUN


## Practice and the difficulty in force: alone (and hosting) the settings', on a joiner the
## host's word.
func practice_on() -> bool:
	if _online() and not session.is_hosting():
		return session.host_practice
	return GameSettings.current().value("gameplay", "practice") == true


func difficulty() -> String:
	if _online() and not session.is_hosting():
		return session.host_difficulty
	return GameSettings.current().value("gameplay", "difficulty")


func damage_scale() -> float:
	return tuning.damage_scale(difficulty())


func aggression() -> float:
	return tuning.aggression(difficulty())


func _mode_now() -> void:
	var was := mode
	var was_online := _was_online
	_was_online = _online()
	if practice_on():
		mode = Mode.REST
	elif _online() and not session.is_hosting():
		mode = Mode.FOLLOW
	else:
		mode = Mode.RUN
	if mode != was or _was_online != was_online:
		# Every bolt in the air was thrown under the old mode: practice coming on, a match starting
		# or ending (hosting is as RUN as alone is), none of them lands anything now (Codex review).
		for bolt in _bolts:
			bolt.stop()
		if mode != Mode.RUN:
			_clear_slots()


func _online() -> bool:
	return session != null and is_instance_valid(session) and session.is_online()


# --- Who the daemons hunt. ---

## The players they may hunt: alone this player (1); hosting, every player of the match.
func prey_ids() -> Array:
	if _online():
		return session.players.keys()
	if _coop_on():
		return [1, 2]
	return [1]


## True while split-screen co-op runs here (W6).
func _coop_on() -> bool:
	return coop != null and is_instance_valid(coop) and coop.running


## Where player `id`'s middle is now (world space); INF when it is down, not shown or unknown. A decoy's
## id (below 0, I2): its middle while it calls.
func prey_point(id: int) -> Vector3:
	if id == 0:
		return Vector3.INF
	if id < 0:
		var decoy = breakers.decoy_of(id) if _has_breakers() else null
		return decoy.point() if decoy != null else Vector3.INF
	if _online():
		if id == session.my_id:
			return player.global_position if _player_up() else Vector3.INF
		var avatar = session.avatars.get(id)
		if avatar == null or not is_instance_valid(avatar) or not avatar.visible or avatar.dead:
			return Vector3.INF
		# Its newest received place, not the drawn one a little behind it: a joiner's dodge counts
		# as soon as the host hears of it (Codex review), as the host's own blasts judge it.
		return to_world(avatar.latest_position())
	if _coop_on():
		return coop.prey_point(id)
	return player.global_position if id == 1 and _player_up() else Vector3.INF


## True while player `id` can be hunted: known, shown and alive (a decoy: while it calls).
func prey_valid(id: int) -> bool:
	if id == 0 or not prey_point(id).is_finite():
		return false
	if id < 0:
		return true
	if _online():
		return session.combat != null and session.combat.alive(id)
	if _coop_on():
		return coop.up(id)
	return life == null or life.alive()


## True while player `id` can be attacked: hunted, and not spawn-protected (a decoy: while it calls).
func prey_attackable(id: int) -> bool:
	if not prey_valid(id):
		return false
	if id < 0:
		return true
	if _online():
		return not session.combat.protected(id)
	if _coop_on():
		return coop.attackable(id)
	return life == null or not life.protected()


## True while SIGSTOP freezes the daemons hunting player `id`: alone, the player's SIGSTOP
## (every daemon hunts it); in a match, that player's, by the host's count.
func frozen(id: int) -> bool:
	if _online():
		return id > 0 and session.combat != null and session.combat.sigstop_on(id)
	if _coop_on():
		return false  # SIGSTOP is off in co-op: the two share one clock
	return _player_up() and player.sigstop != null and player.sigstop.is_on()


## True while any player's SIGSTOP is active (used for un-targeted lash bolts online).
func any_frozen() -> bool:
	if _online():
		if session.combat == null:
			return false
		for pid in session.players:
			if session.combat.sigstop_on(pid):
				return true
		return false
	if _coop_on():
		return false
	return _player_up() and player.sigstop != null and player.sigstop.is_on()


## The nearest hunted player in sight of `eye`, whatever the range (a daemon roused by a shot), never
## a cloaked one (I2); 0 for none.
func nearest_prey(_from: Vector3, eye: Vector3) -> int:
	var best := 0
	var best_d := INF
	for id in prey_ids():
		if not prey_valid(id) or prey_hidden(id):
			continue
		var at := prey_point(id)
		var gap := eye.distance_to(at)
		if gap < best_d and clear(eye, at):
			best = id
			best_d = gap
	return best


## True while player `id` is cloaked (I2): no daemon or ICE sees it.
func prey_hidden(id: int) -> bool:
	return id > 0 and _has_breakers() and breakers.cloaked(id)


## True for a decoy's id (I2).
static func is_decoy(id: int) -> bool:
	return id < 0


## The decoy `brain` should go after instead of its prey now (I2): the nearest calling within the
## breakers' pull of its eye that its own reach allows (a daemon's leash; the hunter has none), as prey;
## 0 for none. Only while the brains decide here.
func lure_for(brain: DaemonBrain) -> int:
	if mode != Mode.RUN or not _has_breakers():
		return 0
	var lure: int = breakers.lure(brain._eye(self), breakers.tuning.decoy_pull_m)
	if lure != 0 and not brain.lure_ok(prey_point(lure), self):
		return 0
	return lure


func _has_breakers() -> bool:
	return breakers != null and is_instance_valid(breakers)


func _player_up() -> bool:
	return player != null and is_instance_valid(player) and player.is_inside_tree() and player.alive


# --- The attacker cap. ---

## A slot for `brain` to attack player `id`, under the cap; false when the cap is full.
func take_slot(brain: DaemonBrain, id: int) -> bool:
	_prune_slots()
	release_slot(brain)
	if not _slot_valid(brain):
		return false
	var holders: Array = _slots.get(id, [])
	if holders.size() >= tuning.max_attackers:
		return false
	holders.append(brain)
	_slots[id] = holders
	return true


func release_slot(brain: DaemonBrain) -> void:
	if brain != null:
		brain.holds_slot = false
	for id in _slots.keys():
		var holders: Array = _slots[id]
		holders.erase(brain)
		if holders.is_empty():
			_slots.erase(id)


## How many daemons hold a slot on player `id` now.
func attackers(id: int) -> int:
	_prune_slots()
	return (_slots.get(id, []) as Array).size()


func _slot_valid(brain) -> bool:
	if brain == null or not is_instance_valid(brain.dummy):
		return false
	var dummy: Node = brain.dummy
	if dummy.is_queued_for_deletion():
		return false
	if brain.state == DaemonBrain.State.DOWN or brain.dormant:
		return false
	if dummy.has_method("is_alive"):
		if not dummy.is_inside_tree() or not dummy.is_alive():
			return false
		if not dummy.is_in_group(TARGET_GROUP) and not dummy.is_in_group(IceDirector.PIECES):
			return false
	return true


func _prune_slots() -> void:
	for id in _slots.keys():
		var holders: Array = _slots[id]
		var kept: Array = []
		for brain in holders:
			if _slot_valid(brain):
				kept.append(brain)
			elif brain != null:
				brain.holds_slot = false
		if kept.is_empty():
			_slots.erase(id)
		else:
			_slots[id] = kept


func _clear_slots() -> void:
	for id in _slots.keys():
		for brain in _slots[id]:
			if brain != null:
				brain.holds_slot = false
	_slots.clear()


# --- Landing it. ---

## `base` damage from `brain`'s attack on player `id`, along `way`: the difficulty's scale on it,
## landed through the combat path. True when it took health.
func hurt(id: int, base: float, brain: DaemonBrain, way: Vector3) -> bool:
	var amount := base * damage_scale()
	if mode != Mode.RUN or amount <= 0.0 or not prey_attackable(id):
		return false  # only while the brains decide here: never in practice or on a joiner
	if id < 0:
		return breakers.strike_decoy(id, brain.dummy.global_position)  # a decoy (I2): it flashes, no one is hurt
	if _online():
		return session.daemon_hurt(id, amount, brain.dummy, way)
	if _coop_on():
		return coop.damage(id, amount, brain.dummy, way)
	if life == null or id != 1:
		return false
	return life.damage(amount, brain.dummy, way)


## `amount` of a confused daemon's lash (C32) from `brain` on the daemon `mark`, along `way`: landed as a hit
## on it (no difficulty scale: that is for players), credited to the hangup's thrower. Only while the brains
## decide here, on a living daemon of this arena. True when it landed.
func hurt_daemon(mark: Node, amount: float, brain: DaemonBrain, way: Vector3) -> bool:
	if mode != Mode.RUN or not is_finite(amount) or amount <= 0.0 or mark == null or not is_instance_valid(mark):
		return false
	if mark is IcePiece or mark.get("brain") == null or not brains().has(mark.brain) or not mark.is_alive():
		return false
	var point: Vector3 = (mark as Node3D).global_position + Vector3.UP * DaemonBrain.MIDDLE_M
	var by: int = brain.hup_by if brain != null else 0
	if _online() and by != 0 and by != session.my_id:
		return mark.hit_by_other(amount, point, way, by, "")
	var landed: bool = mark.hit(amount, point, way, "")
	if landed and not mark.is_alive():
		Progress.judged_feat(self, "lash_kills")  # this player's hangup made a daemon kill another (C33)
	return landed


## A deciding lash bolt of `brain`'s met the daemon `mark` (C32): `scale` of the bolt's damage on it.
func lash_met(brain: DaemonBrain, mark: Node, way: Vector3, scale: float) -> void:
	if brain != null and hurt_daemon(mark, tuning.zombie_bolt_damage * scale, brain, way):
		brain.lash_bolt_landed()


## A zombie's bolt from `from` along `dir` (world space): deciding here when the brains run, else
## only drawn, as the host's bolt `bolt_id`. Null when every bolt of the pool is in flight.
func throw_bolt(brain: DaemonBrain, from: Vector3, dir: Vector3, bolt_id: int = 0) -> GlitchBolt:
	for bolt in _bolts:
		if bolt.live:
			continue
		if not bolt.is_inside_tree():
			add_child(bolt)
		bolt.launch(self, brain, from, dir, tuning.zombie_bolt_speed, tuning.zombie_bolt_life_s, tuning.zombie_bolt_radius_m, mode == Mode.RUN, brain.prey)
		if mode == Mode.RUN:
			_bolt_id = _bolt_id % 2000000000 + 1
			bolt.id = _bolt_id
			if _online():
				session.daemon_bolt(brain.dummy, bolt.id, from, dir)
		else:
			bolt.id = bolt_id
		return bolt
	return null


## A ping's ring met `dummy` from `from` (world space, C28): its brain staggers when the ping caught it
## in the middle of a tell. Only while the brains decide here: never in practice, never on a joiner
## (the host's own pulse judges a match's). True when it staggered.
func pinged(dummy: Node, from: Vector3) -> bool:
	if mode != Mode.RUN or dummy == null or dummy.get("brain") == null:
		return false
	return dummy.brain.pinged(from, self)


## Every bolt of `brain`'s ends now: its daemon's reset (a new round) leaves nothing of it flying.
func stop_bolts_of(brain: DaemonBrain) -> void:
	for bolt in _bolts:
		if bolt.live and bolt.brain == brain:
			bolt.stop()


## The players' avatars' hit volumes in a match: a bolt passes them and meets each player where it
## was last heard (bodies()), never where its avatar is drawn a moment behind (Codex review).
func avatar_rids() -> Array[RID]:
	var out: Array[RID] = []
	if _online():
		for id in session.avatars:
			var avatar = session.avatars[id]
			if avatar != null and is_instance_valid(avatar):
				out.append(avatar.hit_rid())
	return out


## The bolt in flight with id `bolt_id`, or null.
func bolt_of(bolt_id: int) -> GlitchBolt:
	for bolt in _bolts:
		if bolt.live and bolt.id == bolt_id:
			return bolt
	return null


## On a joiner (C27b), the host's bolts in the air now, id -> [brain, where, way, held] (world
## space): one this screen does not draw is thrown from where the host's is (a launch word lost to
## an R reload); one it draws that the host no longer has is stopped once its launch word's grace
## is over; one it draws takes the host's word on SIGSTOP's hold and is put where the host's is
## when it has strayed (Codex review). One that ended here a moment ago is not thrown again.
func follow_bolts(live: Dictionary) -> void:
	for bolt in _bolts:
		if bolt.live and bolt.id > 0 and not live.has(bolt.id) and bolt.age() > BOLT_GRACE_S:
			bolt.stop()
	for bolt_id in live:
		var word: Array = live[bolt_id]
		var drawn := bolt_of(bolt_id)
		if drawn == null:
			if _clock - float(_ended.get(bolt_id, -INF)) < BOLT_GRACE_S:
				continue
			drawn = throw_bolt(word[0], word[1], word[2], bolt_id)
			if drawn == null:
				continue
		drawn.held_word = word[3]
		if drawn.global_position.distance_to(word[1]) > BOLT_SNAP_M:
			drawn.global_position = word[1]
	for bolt_id in _ended.keys():
		if _clock - float(_ended[bolt_id]) >= BOLT_GRACE_S:
			_ended.erase(bolt_id)


## A deciding bolt of `brain`'s passed player `id`: its damage, through the combat path.
func bolt_met(brain: DaemonBrain, id: int, way: Vector3) -> void:
	if hurt(id, tuning.zombie_bolt_damage, brain, way):
		brain.bolt_landed()
	else:
		brain._note("miss")


## A bolt is done: out of the tree once this frame is over, so its trail lets go (unless it was
## thrown again meanwhile).
func bolt_done(bolt: GlitchBolt) -> void:
	if bolt.id > 0 and mode == Mode.FOLLOW:
		_ended[bolt.id] = _clock
	_put_away.call_deferred(bolt)


func _put_away(bolt: GlitchBolt) -> void:
	if is_instance_valid(bolt) and not bolt.live and bolt.get_parent() == self:
		remove_child(bolt)


func bolts() -> Array[GlitchBolt]:
	return _bolts


## The bolts in flight now.
func bolts_live() -> int:
	var n := 0
	for bolt in _bolts:
		n += 1 if bolt.live else 0
	return n


## The players a bolt can pass, with where each one's middle is (world space): id -> point. The decoys
## calling too (I2), by their ids.
func bodies() -> Dictionary:
	var out := {}
	if _has_breakers():
		for id in breakers.decoy_ids():
			out[id] = prey_point(id)
	if _online():
		for id in session.players:
			var at := prey_point(id)
			if at.is_finite():
				out[id] = at
	elif _coop_on():
		for id in [1, 2]:
			var at := prey_point(id)
			if at.is_finite():
				out[id] = at
	elif _player_up():
		out[1] = player.global_position
	return out


# --- The level. ---

## True when nothing of the level lies between `from` and `to`.
func clear(from: Vector3, to: Vector3) -> bool:
	return cast(from, to).is_empty()


## The level's first hit from `from` to `to`, or {}.
func cast(from: Vector3, to: Vector3) -> Dictionary:
	if not is_inside_tree() or _arena == null or from.is_equal_approx(to):
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, to, LEVEL_MASK)
	return _arena.get_world_3d().direct_space_state.intersect_ray(query)


## Arena space (the session's) to the world and back.
func to_world(local: Vector3) -> Vector3:
	return _arena.to_global(local) if _arena != null else local


func to_arena(world: Vector3) -> Vector3:
	return _arena.to_local(world) if _arena != null else world
