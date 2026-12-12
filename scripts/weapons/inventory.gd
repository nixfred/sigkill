extends RefCounted
## What one player holds and the state of each weapon (C16): the loadout in slot order,
## which slot is drawn and which was drawn before it (Q swaps back), every magazine and
## reserve, each weapon's own fire interval, and the swap and reload in progress. Pure
## bookkeeping, no nodes: scripts/player.gd owns one, ticks it every physics frame and
## asks it before every shot. The host's own check of a shot lives in scripts/net/combat.gd.
##
## Rules: no shot while a weapon is being drawn or reloaded. Drawing another weapon stops a
## reload (its rounds are not moved). Pressing fire with an empty magazine starts a reload
## when there are rounds in reserve. A reload moves the rounds when it finishes. Each
## weapon's interval runs on while another is drawn.
##
## The ult meter (C17): one meter for the loadout's ult weapon (the SIGKILL rail), filled by
## what the player's other weapons do (scripts/player.gd solo, the host's results in a
## match), kept across swaps, emptied by the ult's one shot, and reset by a new life, a death
## and a new round. The ult fires only with the meter full.
##
## Thrown weapons (C19, the fork bomb): their magazine is their bombs, with nothing in reserve.
## A quick throw (G) spends one from the thrown weapon's own slot without drawing it, by its
## own interval alone (try_throw()); a new life and a new round give the bombs back.
##
## Root's overcharge (C22): while free_ammo is set (the player sets it from its sudo state
## every physics frame) nothing spends a round or a bomb, and an empty magazine still fires.
##
## ICE's jam (I1): a white ICE node's field jams the weapon in hand for a few seconds (jam()): it
## cannot fire or throw until its jam runs out, the others still draw and fire. A new life clears it.
##
## chmod 000's coolant (C29): a freeze weapon has no magazine but a tank (scripts/weapons/coolant.gd):
## each beam tick (each try_fire()) spends its fire interval's seconds of coolant, the tank refills on its
## own after a rest, drawn or not, and a tank run dry vents ("coolant") until it has refilled to its share.
## Root's free ammo spends none. A new life refills it.
##
## /dev/null's charges (C31): its magazine; a spent one comes back recharge_s later (its tuning's step_charges(),
## the host's count the same), drawn or not; root throws for free; a new life fills them.
##
## pipe |'s buffer (C30): the chain beam has no magazine but the pipe's buffer (scripts/weapons/pipe_buffer.gd):
## each chain (each try_fire()) writes into it, it drains on its own after a rest, drawn or not, and a full
## one blocks ("buffer") until it has drained to its share. Root's free ammo writes nothing. A new life
## empties it.

const WeaponDefScript = preload("res://scripts/weapons/weapon_def.gd")
const CoolantScript = preload("res://scripts/weapons/coolant.gd")
const PipeBufferScript = preload("res://scripts/weapons/pipe_buffer.gd")

## Why try_fire() did not fire.
const BLOCK_SWAP := "swap"
const BLOCK_RELOAD := "reload"
const BLOCK_COOLDOWN := "cooldown"
const BLOCK_EMPTY := "empty"
const BLOCK_DRY := "dry"
const BLOCK_METER := "meter"
const BLOCK_JAMMED := "jammed"
## A freeze weapon's tank is venting or dry (C29).
const BLOCK_COOLANT := "coolant"
## The chain beam's buffer is full and blocks (C30).
const BLOCK_BUFFER := "buffer"
## A meter this close below full counts as full: sums of float shares (a joiner adds a hit
## and its kill bonus in two steps where the host adds them in one) must never leave it a
## hair short.
const METER_EPS := 0.0001

## The weapons, slot 1 first. Every one is a usable WeaponDef.
var defs: Array = []
## Per slot: rounds in the magazine, rounds in reserve (WeaponDef.INFINITE for no limit),
## seconds until the weapon may fire again.
var mags: Array[int] = []
var reserves: Array[int] = []
var cooldowns: Array[float] = []
## The drawn slot, and the slot drawn before it (the same slot when there was none).
var current := 0
var last := 0
var swap_s := 0.3
var swap_left := 0.0
var reload_left := 0.0
## Seconds no shot may go off although this side's own draw and reload are done: the host
## still counts one of them running (a LAN match, C16). A new draw, a hold or a refill ends it.
var block_left := 0.0
## Seconds the HUD keeps showing the drawn weapon's fiction line.
var fiction_left := 0.0
var fiction_s := 1.6
## The ult meter, from 0 to the ult's ult_meter.
var meter := 0.0
## Root (C22): shots and throws spend nothing and an empty magazine does not block them.
var free_ammo := false
## ICE's jam on each slot (I1): seconds left, 0 for none.
var jams: Array[float] = []
## Each slot's coolant tank (C29): a Coolant for a freeze weapon, null for every other.
var coolants: Array = []
## Each slot's pipe buffer (C30): a PipeBuffer for the chain beam, null for every other.
var buffers: Array = []
## /dev/null's recharge (C31): seconds to its next charge coming back, each slot (0: none coming).
var recharges: Array[float] = []


func _init(weapon_defs: Array, swap_seconds: float = 0.3, fiction_seconds: float = 1.6) -> void:
	defs = weapon_defs.duplicate()
	swap_s = swap_seconds
	fiction_s = fiction_seconds
	for def in defs:
		mags.append(def.magazine_size)
		reserves.append(def.reserve_ammo)
		cooldowns.append(0.0)
		jams.append(0.0)
		coolants.append(CoolantScript.new(def.freeze_tuning()) if def.is_freeze() else null)
		buffers.append(PipeBufferScript.new(def.pipe_tuning()) if def.is_chain() else null)
		recharges.append(0.0)


func slot_count() -> int:
	return defs.size()


## The slot of the loadout's ult weapon, or -1 when it has none.
func ult_slot() -> int:
	for i in defs.size():
		if defs[i].is_ult():
			return i
	return -1


## Points the meter needs; 0 when the loadout has no ult.
func meter_full() -> float:
	var slot := ult_slot()
	return defs[slot].ult_meter if slot >= 0 else 0.0


## True when the ult can take its one shot.
func meter_ready() -> bool:
	return meter_full() > 0.0 and meter >= meter_full()


## How full the meter is, from 0 to 1.
func meter_share() -> float:
	var full := meter_full()
	return clampf(meter / full, 0.0, 1.0) if full > 0.0 else 0.0


## Adds what another weapon's hit earned (see WeaponDef.meter_gain), capped at full.
func add_meter(amount: float) -> void:
	if is_finite(amount) and amount > 0.0:
		meter = minf(meter + amount, meter_full())
		if meter >= meter_full() - METER_EPS:
			meter = meter_full()


func reset_meter() -> void:
	meter = 0.0


## The slot of the loadout's thrown weapon (the fork bomb), or -1 when it has none.
func thrown_slot() -> int:
	for i in defs.size():
		if defs[i].is_thrown():
			return i
	return -1


## A quick throw from slot `slot` (a thrown weapon), drawn or not: "" when one is spent (its
## interval set), otherwise why not: "empty" with none left, "cooldown" inside its interval,
## "jammed" while an ICE field's jam holds it (I1). Nothing else blocks it: no draw or reload of the
## weapon in hand.
func try_throw(slot: int) -> String:
	if slot < 0 or slot >= defs.size() or not defs[slot].is_thrown():
		return BLOCK_EMPTY
	if jams[slot] > 0.0:
		return BLOCK_JAMMED
	if cooldowns[slot] > 0.0:
		return BLOCK_COOLDOWN
	if mags[slot] <= 0 and not free_ammo:
		return BLOCK_EMPTY
	if not free_ammo:
		mags[slot] -= 1
	cooldowns[slot] = defs[slot].fire_cooldown
	return ""


## Every thrown weapon's bombs back to full (a new round, C19), clearing any charge timer.
func refill_thrown() -> void:
	for i in defs.size():
		if defs[i].is_thrown():
			mags[i] = defs[i].magazine_size
			recharges[i] = 0.0


## The drawn weapon.
func def() -> WeaponDefScript:
	return defs[current]


## The slot of the weapon with `id`, or -1.
func slot_of(id: String) -> int:
	for i in defs.size():
		if defs[i].id == id:
			return i
	return -1


## Draws the weapon in `slot` (0 for slot 1). False when it is already drawn or there is no
## such slot. A reload in progress stops; the new weapon is ready after the swap time.
func select(slot: int) -> bool:
	if slot < 0 or slot >= defs.size() or slot == current:
		return false
	last = current
	current = slot
	swap_left = swap_s
	reload_left = 0.0
	block_left = 0.0
	fiction_left = fiction_s
	return true


## Holds the weapon in `slot` at once, ready, nothing running: a new life taking the weapon
## the host says is in hand. False when there is no such slot.
func hold(slot: int) -> bool:
	if slot < 0 or slot >= defs.size():
		return false
	if slot != current:
		last = current
		current = slot
	swap_left = 0.0
	reload_left = 0.0
	block_left = 0.0
	return true


## The next (`step` 1) or previous (-1) slot, wrapping round.
func cycle(step: int) -> bool:
	if defs.size() < 2:
		return false
	return select(posmod(current + step, defs.size()))


## Back to the weapon drawn before this one.
func swap_last() -> bool:
	return select(last)


## Starts reloading the drawn weapon. False when it has no magazine, the magazine is full,
## the reserve is empty, or a swap or a reload is already running.
func reload() -> bool:
	var d := def()
	if not d.has_magazine() or swap_left > 0.0 or reload_left > 0.0:
		return false
	if d.reload_take(mags[current], reserves[current]) <= 0:
		return false
	reload_left = d.reload_s
	return true


func is_swapping() -> bool:
	return swap_left > 0.0


func is_reloading() -> bool:
	return reload_left > 0.0


## How far the reload has come, from 0 to 1; 0 when none is running.
func reload_progress() -> float:
	if reload_left <= 0.0:
		return 0.0
	return clampf(1.0 - reload_left / maxf(def().reload_s, 0.001), 0.0, 1.0)


## How far the swap has come, from 0 to 1; 1 when none is running.
func swap_progress() -> float:
	if swap_left <= 0.0:
		return 1.0
	return clampf(1.0 - swap_left / maxf(swap_s, 0.001), 0.0, 1.0)


## Fires the drawn weapon if it may: "" when it fired (a round spent, its interval set, the
## ult's meter emptied), otherwise why not. An empty magazine with rounds in reserve starts
## a reload.
func try_fire() -> String:
	var why := fire_block()
	if why == BLOCK_EMPTY:
		return BLOCK_EMPTY if reload() else BLOCK_DRY
	if why != "":
		return why
	var d := def()
	if d.has_magazine() and not free_ammo:
		mags[current] -= 1
	if d.is_ult():
		meter = 0.0
	if coolants[current] != null and not free_ammo:
		coolants[current].spend(d.fire_cooldown)  # a beam tick's coolant (C29)
	if buffers[current] != null and not free_ammo:
		buffers[current].write()  # a chain's write into the pipe's buffer (C30)
	cooldowns[current] = d.fire_cooldown
	return ""


## Why the drawn weapon could not fire right now, or "": the same rules as try_fire(),
## changing nothing (a charging shot asks before it starts).
func fire_block() -> String:
	if swap_left > 0.0:
		return BLOCK_SWAP
	if jams[current] > 0.0:
		return BLOCK_JAMMED
	if reload_left > 0.0 or block_left > 0.0:
		return BLOCK_RELOAD
	if cooldowns[current] > 0.0:
		return BLOCK_COOLDOWN
	var d := def()
	if d.has_magazine() and mags[current] <= 0 and not free_ammo:
		return BLOCK_EMPTY
	if d.is_ult() and not meter_ready():
		return BLOCK_METER
	if coolants[current] != null and not free_ammo and not coolants[current].ready():
		return BLOCK_COOLANT
	if buffers[current] != null and not free_ammo and not buffers[current].ready():
		return BLOCK_BUFFER
	return ""


## Moves every timer on by `delta` seconds; a reload that finishes moves its rounds.
func tick(delta: float) -> void:
	for i in cooldowns.size():
		cooldowns[i] = maxf(cooldowns[i] - delta, 0.0)
	swap_left = maxf(swap_left - delta, 0.0)
	block_left = maxf(block_left - delta, 0.0)
	fiction_left = maxf(fiction_left - delta, 0.0)
	for i in jams.size():
		jams[i] = maxf(jams[i] - delta, 0.0)
	for tank in coolants:
		if tank != null:
			tank.tick(delta)
	for pipe in buffers:
		if pipe != null:
			pipe.tick(delta)
	for i in defs.size():
		var charges = defs[i].charges_tuning()
		if charges != null:
			var now: Array = charges.step_charges(mags[i], defs[i].magazine_size, recharges[i], delta)  # /dev/null's charges (C31), SIGHUP's (C32)
			mags[i] = now[0]
			recharges[i] = now[1]
	if reload_left > 0.0:
		reload_left -= delta
		if reload_left <= 0.0:
			reload_left = 0.0
			var d := def()
			var take := d.reload_take(mags[current], reserves[current])
			mags[current] += take
			if reserves[current] != WeaponDefScript.INFINITE:
				reserves[current] -= take


## Slot `slot`'s coolant tank (C29), or null when its weapon has none.
func coolant(slot: int) -> CoolantScript:
	return coolants[slot] if slot >= 0 and slot < coolants.size() else null


## Slot `slot`'s pipe buffer (C30), or null when its weapon has none.
func buffer(slot: int) -> PipeBufferScript:
	return buffers[slot] if slot >= 0 and slot < buffers.size() else null


## How far slot `slot`'s next charge has come back (/dev/null's, C31; SIGHUP's, C32), 0 just spent to 1; 1
## when none is coming.
func recharge_share(slot: int) -> float:
	if slot < 0 or slot >= defs.size() or defs[slot].charges_tuning() == null or recharges[slot] <= 0.0:
		return 1.0
	return clampf(1.0 - recharges[slot] / defs[slot].charges_tuning().recharge_s, 0.0, 1.0)


## The slot of the loadout's freeze weapon (chmod 000, C29), or -1 when it has none.
func freeze_slot() -> int:
	for i in defs.size():
		if defs[i].is_freeze():
			return i
	return -1


## Slot `slot` jammed for `seconds` by an ICE field (I1); a longer jam already on it stays.
func jam(slot: int, seconds: float) -> void:
	if slot >= 0 and slot < jams.size() and is_finite(seconds):
		jams[slot] = maxf(jams[slot], seconds)


## Every jam cleared.
func clear_jams() -> void:
	for i in jams.size():
		jams[i] = 0.0


## Every magazine and reserve full again, nothing in progress, the ult meter empty: a fresh
## life.
## Takes `old`'s state over for the same weapons worn anew (C33: a skin or a mod changed, scripts/player.gd
## wear()): the drawn and last slots, the ult meter (at most the new full), each magazine (at most its new size)
## and reserve, each interval, jam and recharge, and each tank or buffer whose tuning did not change (a changed
## one starts as a new life's). Nothing refills; a reload or a draw in progress is let go.
func take_state(old: RefCounted) -> void:
	if old == null or old.slot_count() != defs.size():
		return
	current = old.current
	last = old.last
	fiction_left = old.fiction_left
	block_left = old.block_left
	free_ammo = old.free_ammo
	var ult := ult_slot()
	meter = minf(old.meter, defs[ult].ult_meter) if ult >= 0 else 0.0
	for i in defs.size():
		var mag: int = old.mags[i]
		var reserve: int = old.reserves[i]
		mags[i] = mag if defs[i].magazine_size == WeaponDefScript.INFINITE else mini(maxi(mag, 0), defs[i].magazine_size)
		reserves[i] = reserve if defs[i].reserve_ammo == WeaponDefScript.INFINITE or reserve == WeaponDefScript.INFINITE else mini(reserve, defs[i].reserve_ammo)
		cooldowns[i] = old.cooldowns[i]
		jams[i] = old.jams[i]
		recharges[i] = old.recharges[i]
		if old.coolants[i] != null and coolants[i] != null and defs[i].freeze_tuning() == old.defs[i].freeze_tuning():
			coolants[i] = old.coolants[i]
		if old.buffers[i] != null and buffers[i] != null and defs[i].pipe_tuning() == old.defs[i].pipe_tuning():
			buffers[i] = old.buffers[i]


func refill() -> void:
	meter = 0.0
	for i in defs.size():
		mags[i] = defs[i].magazine_size
		reserves[i] = defs[i].reserve_ammo
		cooldowns[i] = 0.0
		jams[i] = 0.0
		if coolants[i] != null:
			coolants[i].refill()
		if buffers[i] != null:
			buffers[i].empty()
		recharges[i] = 0.0
	swap_left = 0.0
	reload_left = 0.0
	block_left = 0.0
