extends RefCounted
## Procedural placeholder sound effects for every weapon, synthesised here at load time.
## No audio file is downloaded, copied or shipped. Deterministic: the same tuning always
## gives the same sound. Every parameter comes from the weapon's resource.

const Weapon = preload("res://scripts/weapon_tuning.gd")

## AudioStreamPlayer volume treated as silence.
const SILENT_DB := -80.0
const INT16_FULL_SCALE := 32767.0
## Peak ceiling across all generated PCM buffers so no stream clips before int16 encoding.
const MAX_PEAK := 0.92
## Fixed so every build makes the same noise.
const NOISE_SEED := 9
## Static cache of generated AudioStreamWAV buffers keyed by method and parameters (immutable once built).
static var _cache := {}


## Clears the static PCM stream cache (for tests).
static func clear_cache() -> void:
	_cache.clear()
## The reload clack: two short clicks, the second a little higher, this far apart.
const CLACK_GAP_S := 0.11
const CLACK_SECONDS := 0.04
const CLACK_DECAY := 90.0
const CLACK_NOISE := 0.45
const CLACK_SECOND_PITCH := 1.35
const CHIME_SECONDS := 0.16
const CHIME_START_HZ := 880.0
const CHIME_END_HZ := 1320.0
const CHIME_DECAY := 16.0
const CHIME_SECOND_RATIO := 1.5
const CHIME_GAIN := 0.35
const ICE_BURST_SECONDS := 0.35
const ICE_BURST_DECAY := 11.0
const ICE_BURST_NOISE := 0.35


## Player volume in dB for a linear master volume from 0 to 1.
static func volume_db(linear: float) -> float:
	return linear_to_db(linear) if linear > 0.0 else SILENT_DB


## Fire: 4-layer procedural weapon synth tailored per weapon archetype (sub-bass chest thump, crisp transient
## crack/click, soft-saturated harmonic body, and band-shaped noise tail), respecting every WeaponTuning field.
static func fire_zap(w: Weapon) -> AudioStreamWAV:
	var wid: String = str(w.get("id")) if w.get("id") != null else ""
	var mode: int = int(w.get("fire_mode")) if w.get("fire_mode") != null else -1
	var key := "fire:%s:%d:%d:%.4f:%.4f:%.2f:%.2f:%.2f:%.3f:%.3f" % [wid, mode, w.sfx_mix_rate, w.sfx_attack_seconds, w.fire_sfx_seconds, w.fire_start_hz, w.fire_end_hz, w.fire_decay, w.fire_noise, w.fire_gain]
	if _cache.has(key):
		return _cache[key]
	var rate := w.sfx_mix_rate
	var seconds := w.fire_sfx_seconds
	var count := maxi(int(seconds * rate), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + (absi(wid.hash()) % 997)
	var p_body := 0.0
	var p_over := 0.0
	var p_sub := 0.0
	var p_ring := 0.0
	var p_ring2 := 0.0
	var lp := 0.0
	var lp2 := 0.0
	var hp_prev := 0.0
	var start_hz := maxf(w.fire_start_hz, 20.0)
	var end_hz := maxf(w.fire_end_hz, 20.0)
	var decay := maxf(w.fire_decay, 0.5)
	var noise_share := clampf(w.fire_noise, 0.0, 1.0)
	for i in count:
		var t := float(i) / rate
		var u := float(i) / float(count)
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		var freq := start_hz * pow(end_hz / start_hz, u)
		p_body = fmod(p_body + TAU * freq / rate, TAU)
		var sample := 0.0
		match wid:
			"sigterm":
				# Heavy double-barrel chest-thump + wide low-pass roar + metallic rack tail.
				p_sub = fmod(p_sub + TAU * (115.0 * exp(-t * 14.0) + 38.0) / rate, TAU)
				p_over = fmod(p_over + TAU * freq * 1.5 / rate, TAU)
				p_ring = fmod(p_ring + TAU * 640.0 / rate, TAU)
				p_ring2 = fmod(p_ring2 + TAU * 1580.0 / rate, TAU)
				lp = lerpf(lp, n, 0.24)
				lp2 = lerpf(lp2, lp, 0.32)
				var sub := sin(p_sub) * exp(-t * 10.0) * 0.95
				var crack := hp * exp(-t * 220.0) * 0.85
				var body := tanh((sin(p_body) * 0.7 + sin(p_over) * 0.35) * 2.2) * exp(-decay * t) * (1.0 - noise_share * 0.5)
				var roar := (lp * 0.65 + (lp - lp2) * 0.85) * exp(-decay * 0.82 * t) * (0.45 + noise_share * 0.75)
				var rack_t := t - 0.16
				var rack := 0.0
				if rack_t >= 0.0:
					rack = (sin(p_ring) * 0.35 + sin(p_ring2) * 0.25 + hp * 0.2) * minf(rack_t / 0.003, 1.0) * exp(-rack_t * 38.0) * 0.28
				sample = sub + crack + body * 0.55 + roar * 0.85 + rack
			"fork_shotgun":
				# Staggered double-snap transient hinting at pellet split + punchy sub + bright fifth overtone.
				p_sub = fmod(p_sub + TAU * (105.0 * exp(-t * 16.0) + 44.0) / rate, TAU)
				p_over = fmod(p_over + TAU * freq * 1.5 / rate, TAU)
				p_ring = fmod(p_ring + TAU * freq * 2.0 / rate, TAU)
				lp = lerpf(lp, n, 0.32)
				var sub := sin(p_sub) * exp(-t * 12.0) * 0.82
				var snap1 := hp * exp(-t * 260.0) * 0.85
				var snap2_t := t - 0.024
				var snap2 := (hp * 0.7 + sin(p_ring) * 0.4) * minf(snap2_t / 0.002, 1.0) * exp(-snap2_t * 140.0) * 0.72 if snap2_t >= 0.0 else 0.0
				var body := tanh((sin(p_body) * 0.6 + sin(p_over) * 0.35 + sin(p_ring) * 0.2) * 2.0) * exp(-decay * t)
				var roar := lp * exp(-decay * 0.9 * t) * (0.35 + noise_share * 0.65)
				sample = sub + snap1 + snap2 + body * 0.6 + roar * 0.7
			"sigkill_rail":
				# Razor electromagnetic plasma crack + massive sub-drop + screaming harmonic tear + coil ring.
				p_sub = fmod(p_sub + TAU * (145.0 * exp(-t * 10.0) + 30.0) / rate, TAU)
				p_over = fmod(p_over + TAU * freq * 2.0 / rate, TAU)
				p_ring = fmod(p_ring + TAU * 1840.0 / rate, TAU)
				p_ring2 = fmod(p_ring2 + TAU * 3190.0 / rate, TAU)
				lp = lerpf(lp, n, 0.38)
				var sub := sin(p_sub) * exp(-t * 4.5) * 1.0
				var crack := hp * exp(-t * 180.0) * 0.95
				var tear := tanh((sin(p_body) * 0.7 + sin(p_over) * 0.45) * 2.8) * exp(-decay * 0.95 * t) * 0.75
				var plasma := (sin(p_ring) * 0.55 + sin(p_ring2) * 0.35) * exp(-t * 9.5) * 0.38
				var air := lp * exp(-decay * 1.1 * t) * (0.3 + noise_share * 0.6)
				sample = sub + crack + tear + plasma + air
			"grep_seeker":
				# Crisp smart-gun laser-dart chirp + high resonant zip + tight micro-click.
				p_sub = fmod(p_sub + TAU * (95.0 * exp(-t * 28.0) + 52.0) / rate, TAU)
				p_over = fmod(p_over + TAU * freq * 1.5 / rate, TAU)
				p_ring = fmod(p_ring + TAU * lerpf(3200.0, 1450.0, u) / rate, TAU)
				lp = lerpf(lp, n, 0.45)
				var sub := sin(p_sub) * exp(-t * 24.0) * 0.5
				var click := hp * exp(-t * 320.0) * 0.6
				var dart := tanh((sin(p_body) * 0.65 + sin(p_over) * 0.35) * 1.8) * exp(-decay * t) * 0.75
				var zip := sin(p_ring) * exp(-t * 20.0) * 0.35 + (n - lp) * exp(-t * 30.0) * noise_share * 0.5
				sample = sub + click + dart + zip
			"rm_rf_cannon":
				# Cavernous sub-cannon earth-shaker thump + tearing static roar + heavy iron clang.
				p_sub = fmod(p_sub + TAU * (125.0 * exp(-t * 9.0) + 26.0) / rate, TAU)
				p_over = fmod(p_over + TAU * freq * 1.5 / rate, TAU)
				p_ring = fmod(p_ring + TAU * 310.0 / rate, TAU)
				p_ring2 = fmod(p_ring2 + TAU * 745.0 / rate, TAU)
				lp = lerpf(lp, n, 0.18)
				var sub := sin(p_sub) * exp(-t * 4.2) * 1.1
				var tear := tanh((sin(p_body) * 0.55 + sin(p_over) * 0.35 + lp * 1.1) * 2.6) * exp(-decay * 0.85 * t) * 0.85
				var clang := (sin(p_ring) * 0.5 + sin(p_ring2) * 0.35) * exp(-t * 14.0) * 0.35
				var snap := hp * exp(-t * 190.0) * 0.7
				sample = sub + tear + clang + snap
			"fork_bomb":
				# Distinct mechanical pin-pull clink + rising spring-arm chirp + sweeping air-throw whoosh.
				p_over = fmod(p_over + TAU * lerpf(320.0, 960.0, u) / rate, TAU)
				p_ring = fmod(p_ring + TAU * 1850.0 / rate, TAU)
				p_ring2 = fmod(p_ring2 + TAU * 3420.0 / rate, TAU)
				lp = lerpf(lp, n, 0.08 + 0.32 * sin(PI * u))
				var pin := (sin(p_ring) * 0.6 + sin(p_ring2) * 0.4 + hp * 0.5) * exp(-t * 55.0) * 0.75
				var whoosh := lp * sin(PI * minf(u * 1.15, 1.0)) * 0.95
				var arm_t := t - 0.045
				var arm := sin(p_over) * minf(arm_t / 0.004, 1.0) * exp(-arm_t * 18.0) * 0.45 if arm_t >= 0.0 else 0.0
				sample = pin + whoosh + arm
			"dev_null":
				# Deep gravitational release whoosh: dark vacuum pull + beating sub thrum + latch click.
				p_sub = fmod(p_sub + TAU * lerpf(88.0, 34.0, u) / rate, TAU)
				p_over = fmod(p_over + TAU * lerpf(92.0, 35.5, u) / rate, TAU)
				lp = lerpf(lp, n, 0.14)
				lp2 = lerpf(lp2, lp, 0.25)
				var latch := hp * exp(-t * 200.0) * 0.55
				var thrum := (sin(p_sub) * 0.65 + sin(p_over) * 0.45) * smoothstep(0.0, 0.025, t) * exp(-t * 6.5) * 0.85
				var vacuum := (lp - lp2) * 2.0 * sin(PI * u) * 0.65 + sin(p_body) * exp(-decay * t) * 0.28
				sample = latch + thrum + vacuum
			"sighup":
				# Tactile handset-release click + upward toss whoosh + quick dual-tone modem carrier hint.
				p_over = fmod(p_over + TAU * (1200.0 if t < 0.09 else 2100.0) / rate, TAU)
				lp = lerpf(lp, n, 0.22)
				var click := (hp * 0.7 + sin(TAU * 220.0 * t) * 0.6) * exp(-t * 110.0) * 0.75
				var whoosh := lp * sin(PI * u) * 0.65
				var carrier_t := t - 0.03
				var carrier := sin(p_over) * minf(carrier_t / 0.004, 1.0) * exp(-carrier_t * 14.0) * 0.35 if carrier_t >= 0.0 else 0.0
				sample = click + whoosh + carrier + sin(p_body) * exp(-decay * t) * 0.22
			"cron_mines":
				# Precision magnetic deploy: double relay clack + short arming confirmation chirp.
				p_over = fmod(p_over + TAU * lerpf(820.0, 1280.0, u) / rate, TAU)
				p_ring = fmod(p_ring + TAU * 1480.0 / rate, TAU)
				var clack1 := (hp * 0.7 + sin(p_body) * 0.5) * exp(-t * 130.0) * 0.8
				var clack2_t := t - 0.045
				var clack2 := (hp * 0.5 + sin(p_ring) * 0.55) * minf(clack2_t / 0.002, 1.0) * exp(-clack2_t * 75.0) * 0.65 if clack2_t >= 0.0 else 0.0
				var chirp_t := t - 0.075
				var chirp := sin(p_over) * minf(chirp_t / 0.003, 1.0) * exp(-chirp_t * 28.0) * 0.45 if chirp_t >= 0.0 else 0.0
				sample = clack1 + clack2 + chirp
			"ping_sonar":
				# Pure glassy submarine/cyber sonar ping with shimmering inharmonic bell partials.
				p_over = fmod(p_over + TAU * freq * 2.0 / rate, TAU)
				p_ring = fmod(p_ring + TAU * freq * 2.756 / rate, TAU)
				p_sub = fmod(p_sub + TAU * (freq * 0.25) / rate, TAU)
				var ping_env := smoothstep(0.0, 0.004, t) * exp(-decay * t)
				sample = (sin(p_body) * 0.72 + sin(p_over) * 0.22 * exp(-t * 8.0) + sin(p_ring) * 0.14 * exp(-t * 14.0) + sin(p_sub) * 0.25 * exp(-t * 7.0)) * ping_env
			"chmod_000":
				# Pressurized cryo-valve ignition hiss + cold crystalline chime overtone.
				p_over = fmod(p_over + TAU * freq * 1.333 / rate, TAU)
				p_ring = fmod(p_ring + TAU * 4120.0 / rate, TAU)
				lp = lerpf(lp, n, 0.35)
				var frost := (n - lp) * (0.4 + 0.6 * noise_share) * exp(-decay * 0.75 * t) * 0.85
				var crystal := (sin(p_body) * 0.45 + sin(p_over) * 0.35 + sin(p_ring) * 0.2) * exp(-decay * 1.15 * t) * 0.5
				sample = frost + crystal
			"pipe_chain":
				# High-voltage electric arc snap + buzzing resonant plasma fundamental + fizz.
				p_sub = fmod(p_sub + TAU * (130.0 * exp(-t * 22.0) + 58.0) / rate, TAU)
				p_over = fmod(p_over + TAU * freq * 1.5 / rate, TAU)
				lp = lerpf(lp, n, 0.42)
				var snap := hp * exp(-t * 220.0) * 0.9
				var arc := tanh((sin(p_body) * 0.6 + sin(p_over) * 0.45) * 2.6) * exp(-decay * t) * 0.65
				var fizz := (n - lp) * (1.0 if rng.randf() < 0.65 else 0.25) * exp(-decay * 0.85 * t) * (0.35 + noise_share * 0.55)
				var thump := sin(p_sub) * exp(-t * 18.0) * 0.45
				sample = snap + arc + fizz + thump
			_:
				# terminal_cannon (and custom WeaponTuning): tight cyber-carbine punch + bolt snap + saturated laser body.
				p_sub = fmod(p_sub + TAU * (96.0 * exp(-t * 28.0) + 46.0) / rate, TAU)
				p_over = fmod(p_over + TAU * freq * 1.5 / rate, TAU)
				p_ring = fmod(p_ring + TAU * freq * 2.0 / rate, TAU)
				lp = lerpf(lp, n, 0.36)
				var sub := sin(p_sub) * exp(-t * 22.0) * 0.68
				var bolt := hp * exp(-t * 320.0) * 0.72
				var body := tanh((sin(p_body) * 0.72 + sin(p_over) * 0.28 + sin(p_ring) * 0.14) * 1.9) * exp(-decay * t) * (1.0 - noise_share * 0.45)
				var air := lp * exp(-decay * 1.05 * t) * (0.18 + noise_share * 0.85)
				sample = sub + bolt + body * 0.78 + air * 0.55
		samples[i] = sample
	var atk := maxf(w.sfx_attack_seconds, 0.0015)
	var rel := minf(0.010, seconds * 0.15)
	var target := minf(w.fire_gain * 0.96, 0.90) if w.fire_gain > 0.0 else 0.0
	var stream := _finalize_pcm(samples, rate, target, atk, rel, true, true)
	_cache[key] = stream
	return stream


## Hit: crisp transient tick + bright harmonic two-tone confirmation, peaking cleanly within w.hit_gain.
static func hit_blip(w: Weapon) -> AudioStreamWAV:
	var wid: String = str(w.get("id")) if w.get("id") != null else ""
	var key := "hit:%s:%d:%.4f:%.4f:%.2f:%.3f:%.2f:%.3f" % [wid, w.sfx_mix_rate, w.sfx_attack_seconds, w.hit_sfx_seconds, w.hit_hz, w.hit_second_ratio, w.hit_decay, w.hit_gain]
	if _cache.has(key):
		return _cache[key]
	var rate := w.sfx_mix_rate
	var seconds := w.hit_sfx_seconds
	var count := maxi(int(seconds * rate), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 17 + (absi(wid.hash()) % 199)
	var p1 := 0.0
	var p2 := 0.0
	var p_body := 0.0
	var hz := maxf(w.hit_hz, 80.0)
	var ratio := w.hit_second_ratio if w.hit_second_ratio > 0.0 else 1.5
	var decay := maxf(w.hit_decay, 1.0)
	var hp_prev := 0.0
	for i in count:
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		p1 = fmod(p1 + TAU * hz / rate, TAU)
		p2 = fmod(p2 + TAU * hz * ratio / rate, TAU)
		p_body = fmod(p_body + TAU * (260.0 * exp(-t * 45.0) + 120.0) / rate, TAU)
		var tick := hp * exp(-t * 420.0) * 0.45
		var snap := sin(p_body) * exp(-t * 50.0) * 0.32
		var tone := tanh((sin(p1) * 0.62 + sin(p2) * 0.42) * 1.4) * exp(-decay * t) * 0.85
		samples[i] = tick + snap + tone
	var atk := maxf(w.sfx_attack_seconds, 0.0015)
	var rel := minf(0.008, seconds * 0.16)
	var target := minf(w.hit_gain * 0.95, 0.90) if w.hit_gain > 0.0 else 0.0
	var stream := _finalize_pcm(samples, rate, target, atk, rel, true, true)
	_cache[key] = stream
	return stream


## The announcer's callout chime (C16b): a short rising two-tone, on the Announcer bus.
static func callout_chime() -> AudioStreamWAV:
	var key := "callout_chime"
	if _cache.has(key):
		return _cache[key]
	var stream := _render(Weapon.new(), CHIME_SECONDS, CHIME_START_HZ, CHIME_END_HZ, CHIME_DECAY, 0.0, CHIME_SECOND_RATIO, CHIME_GAIN)
	_cache[key] = stream
	return stream


## Reload: crisp two-stage mechanical mag-seat + bolt-rack clack at the weapon's reload pitch. WeaponDef only.
static func reload_clack(w: Weapon) -> AudioStreamWAV:
	var wid: String = str(w.get("id")) if w.get("id") != null else ""
	var hz: float = w.get("reload_click_hz") if w.get("reload_click_hz") != null else 900.0
	var gain: float = w.get("reload_gain") if w.get("reload_gain") != null else 0.5
	var key := "reload:%s:%d:%.2f:%.3f" % [wid, w.sfx_mix_rate, hz, gain]
	if _cache.has(key):
		return _cache[key]
	var rate := w.sfx_mix_rate
	var total_s := CLACK_GAP_S + CLACK_SECONDS + 0.035
	var count := maxi(int(total_s * rate), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 29 + (absi(wid.hash()) % 211)
	var p1 := 0.0
	var p1b := 0.0
	var p2 := 0.0
	var p2b := 0.0
	var p_thump := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in count:
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.28)
		# Stage 1 (t = 0): mag seat thump + metallic latch click.
		p1 = fmod(p1 + TAU * (hz * (0.65 + 0.35 * exp(-t * 40.0))) / rate, TAU)
		p1b = fmod(p1b + TAU * (hz * 2.13) / rate, TAU)
		p_thump = fmod(p_thump + TAU * (135.0 * exp(-t * 35.0) + 65.0) / rate, TAU)
		var c1 := (sin(p1) * 0.45 + sin(p1b) * 0.25 + hp * 0.55) * exp(-t * 80.0) + sin(p_thump) * exp(-t * 48.0) * 0.45
		# Short spring slide between clicks.
		var slide := (n - lp) * smoothstep(0.025, 0.055, t) * (1.0 - smoothstep(0.085, CLACK_GAP_S, t)) * 0.14
		# Stage 2 (t = CLACK_GAP_S): crisp higher bolt lock-in.
		var c2 := 0.0
		var t2 := t - CLACK_GAP_S
		if t2 >= 0.0:
			var hz2 := hz * CLACK_SECOND_PITCH
			p2 = fmod(p2 + TAU * (hz2 * (0.65 + 0.35 * exp(-t2 * 45.0))) / rate, TAU)
			p2b = fmod(p2b + TAU * (hz2 * 2.31) / rate, TAU)
			c2 = (sin(p2) * 0.5 + sin(p2b) * 0.32 + hp * 0.65) * minf(t2 / 0.002, 1.0) * exp(-t2 * 68.0)
		samples[i] = c1 * 0.85 + slide + c2
	var target := minf(gain * 0.96, 0.88) if gain > 0.0 else 0.0
	var stream := _finalize_pcm(samples, rate, target, 0.002, 0.010, true, true)
	_cache[key] = stream
	return stream


## ICE's tell (I1): a rising crystalline swell `seconds` long, the whole of the tell, sweeping from
## `start_hz` to `end_hz` with a glassy fifth over it and a tremolo quickening as it climbs, louder all
## the way and cut off at its peak, so the ear hears exactly when the tell ends.
static func ice_charge(seconds: float, start_hz: float, end_hz: float, gain: float) -> AudioStreamWAV:
	var key := "ice_charge:%.4f:%.2f:%.2f:%.4f" % [seconds, start_hz, end_hz, gain]
	if _cache.has(key):
		return _cache[key]
	var rate := Weapon.new().sfx_mix_rate
	var count := maxi(int(seconds * rate), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	var phase2 := 0.0
	var wobble := 0.0
	for i in count:
		var u := float(i) / float(count)
		var freq := start_hz * pow(end_hz / start_hz, u)
		phase = fmod(phase + TAU * freq / rate, TAU)
		phase2 = fmod(phase2 + TAU * freq * 1.5 / rate, TAU)
		wobble = fmod(wobble + TAU * lerpf(5.0, 22.0, u) / rate, TAU)
		var tone := sin(phase) * 0.65 + sin(phase2) * 0.35
		var swell := u * u * (0.75 + 0.25 * sin(wobble))
		var tail := minf((1.0 - u) * 200.0, 1.0)
		samples[i] = tone * swell * tail * gain
	var stream := _finalize_pcm(samples, rate, minf(gain, 0.90), 0.004, 0.008, false, true)
	_cache[key] = stream
	return stream


## ICE firing (I1): a short glassy crack, bright tones over a burst of noise, at `hz`.
static func ice_burst(hz: float, gain: float) -> AudioStreamWAV:
	var key := "ice_burst:%.2f:%.4f" % [hz, gain]
	if _cache.has(key):
		return _cache[key]
	var stream := _render(Weapon.new(), ICE_BURST_SECONDS, hz * 2.0, hz, ICE_BURST_DECAY, ICE_BURST_NOISE, 2.01, gain)
	_cache[key] = stream
	return stream


## The ICEbreakers' own sounds (I2), by name: "brute" a heavy downward thump with a crack of noise,
## "exploit" a bright rising chirp, "cloak" an airy falling hush, "decoy" a two-note call, "empty" a dull
## click (H with none of the loaded kind), "cycle" a short tick (Y), "pickup" a bright chime, "uncloak" a
## rising hush as a cloak ends. Each is one of BREAKER_SOUNDS' [seconds, from Hz, to Hz, decay, noise,
## second tone's ratio, gain].
static func breaker(word: String) -> AudioStreamWAV:
	var key := "breaker:" + word
	if _cache.has(key):
		return _cache[key]
	var s: Array = BREAKER_SOUNDS.get(word, BREAKER_SOUNDS["empty"])
	var stream := _render(Weapon.new(), s[0], s[1], s[2], s[3], s[4], s[5], s[6])
	_cache[key] = stream
	return stream


const BREAKER_SOUNDS := {
	"brute": [0.45, 190.0, 48.0, 7.0, 0.45, 1.5, 0.6],
	"exploit": [0.32, 520.0, 1560.0, 6.0, 0.05, 2.0, 0.32],
	"cloak": [0.5, 900.0, 180.0, 5.5, 0.7, 1.5, 0.3],
	"decoy": [0.36, 660.0, 990.0, 8.0, 0.08, 0.5, 0.32],
	"empty": [0.06, 160.0, 120.0, 60.0, 0.5, 0.0, 0.3],
	"cycle": [0.035, 1400.0, 1200.0, 80.0, 0.2, 0.0, 0.22],
	"pickup": [0.22, 980.0, 1960.0, 12.0, 0.0, 1.5, 0.34],
	"uncloak": [0.4, 220.0, 880.0, 7.0, 0.6, 1.5, 0.3],
}


## chmod 000's beam (C29): a cold hiss, a loop of HISS_S seconds: bright noise through a slowly sweeping
## band with a thin high whine and a faint crackle of ice in it, crossfaded seamlessly across the loop boundary.
static func freeze_hiss() -> AudioStreamWAV:
	var key := "freeze_hiss"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(HISS_S * rate)
	var blend := int(0.08 * rate)
	var samples := PackedFloat32Array()
	samples.resize(count + blend)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var low := 0.0
	var high := 0.0
	for i in count + blend:
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, n, 0.35)
		high = n - low
		var sweep := 0.6 + 0.4 * sin(TAU * t / HISS_S * 2.0)
		var whine := sin(TAU * 1800.0 * t) * 0.12 + sin(TAU * 2700.0 * t) * 0.06
		var crackle := rng.randf_range(-1.0, 1.0) if rng.randf() < 0.004 else 0.0
		samples[i] = (high * sweep * 0.7 + whine + crackle * 0.6) * HISS_GAIN
	var stream := _finalize_loop_pcm(samples, count, blend, rate, 0.88, false)
	_cache[key] = stream
	return stream


const HISS_S := 0.5
const HISS_GAIN := 0.5


## pipe |'s crackle (C30): a chain's stream snapping from link to link, made once per shooter: a bright
## electric crackle (bursts of noise, each a little later and weaker, PACKETS of them as the stream reaches
## each link) over a quick chirp of data stepping down in pitch, packet by packet, dying fast.
static func pipe_crackle() -> AudioStreamWAV:
	var key := "pipe_crackle"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(CRACKLE_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var phase := 0.0
	var low := 0.0
	for i in count:
		var t := float(i) / rate
		var packet := mini(int(t / CRACKLE_STEP_S), CRACKLE_PACKETS - 1)
		var into := t - packet * CRACKLE_STEP_S
		var hz := CRACKLE_START_HZ * pow(CRACKLE_FALL, packet)
		phase = fmod(phase + TAU * hz / rate, TAU)
		var pkt_atk := minf(into / 0.002, 1.0)
		var chirp := (1.0 if sin(phase) >= 0.0 else -1.0) * 0.22 * exp(-into * 40.0) * pow(0.8, packet) * pkt_atk
		var n := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, n, 0.55)
		var snap := (n - low) * exp(-into * 26.0) * pow(0.82, packet) * pkt_atk if rng.randf() < 0.6 else 0.0
		var tail := exp(-t * 7.0)
		samples[i] = (chirp + snap * 0.8) * tail * CRACKLE_GAIN
	var stream := _finalize_pcm(samples, rate, 0.88, 0.002, 0.012, false, true)
	_cache[key] = stream
	return stream


const CRACKLE_S := 0.38
const CRACKLE_STEP_S := 0.045
const CRACKLE_PACKETS := 6
const CRACKLE_START_HZ := 1900.0
const CRACKLE_FALL := 0.78
const CRACKLE_GAIN := 0.8


## /dev/null's hole while it pulls (C31): a loop of VOID_HUM_S seconds (every tone a whole number of cycles
## and the wind crossfaded across the seam): a deep sub and its beating neighbour under a wind of filtered noise
## that swells twice a second, the air being drawn in.
static func void_hum() -> AudioStreamWAV:
	var key := "void_hum"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(VOID_HUM_S * rate)
	var blend := int(0.15 * rate)
	var samples := PackedFloat32Array()
	samples.resize(count + blend)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var wind := 0.0
	var slow := 0.0
	for i in count + blend:
		var t := float(i) / rate
		var sub := sin(TAU * 36.0 * t) * 0.55 + sin(TAU * 37.0 * t) * 0.35 + sin(TAU * 72.0 * t) * 0.12
		var n := rng.randf_range(-1.0, 1.0)
		wind = lerpf(wind, n, 0.08)
		slow = lerpf(slow, wind, 0.05)
		var swell := 0.55 + 0.45 * sin(TAU * 2.0 * t)
		samples[i] = (sub * 0.8 + (wind - slow) * 2.2 * swell) * VOID_GAIN
	var stream := _finalize_loop_pcm(samples, count, blend, rate, 0.88, false)
	_cache[key] = stream
	return stream


## /dev/null's implosion (C31): a short rush of air drawn in, then a deep falling boom with a crackle in it.
static func void_implosion() -> AudioStreamWAV:
	var key := "void_implosion"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(IMPLOSION_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 1
	var phase := 0.0
	var low := 0.0
	for i in count:
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, n, 0.25)
		var rush := (n - low) * smoothstep(0.0, IMPLOSION_RUSH_S, t) * (1.0 if t < IMPLOSION_RUSH_S else exp(-(t - IMPLOSION_RUSH_S) * 40.0))
		var boom := 0.0
		var crackle := 0.0
		if t >= IMPLOSION_RUSH_S:
			var into := t - IMPLOSION_RUSH_S
			var hz := 28.0 + 70.0 * exp(-into * 6.0)
			phase = fmod(phase + TAU * hz / rate, TAU)
			var gate := smoothstep(0.0, 0.003, into)
			boom = sin(phase) * exp(-into * 3.2) * gate
			crackle = n * exp(-into * 14.0) * 0.35 * gate
		samples[i] = (rush * 0.6 + boom + crackle) * VOID_GAIN * 1.4
	var stream := _finalize_pcm(samples, rate, 0.90, 0.003, 0.015, false, true)
	_cache[key] = stream
	return stream


## SIGHUP's hangup (C32): the handset slammed down (a hard plastic click over a thump), a modem's screech as
## the carrier drops (its tones flipping between a mark and a space, falling, in a hiss), then two beeps of a
## busy line, quieter.
static func hangup() -> AudioStreamWAV:
	var key := "hangup"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(HANGUP_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 2
	var phase := 0.0
	var hiss := 0.0
	var tone := 1.0
	var flip := 0.0
	var screech_len := HANGUP_SCREECH_S - HANGUP_CLICK_S
	for i in count:
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var click := (n * 0.8 + sin(TAU * 170.0 * t) * 0.9) * minf(t / 0.002, 1.0) * exp(-t * 90.0)
		var screech := 0.0
		if t >= HANGUP_CLICK_S and t < HANGUP_SCREECH_S:
			var into := t - HANGUP_CLICK_S
			flip -= 1.0 / rate
			if flip <= 0.0:
				flip = rng.randf_range(0.006, 0.016)
				tone = 1.8 if tone < 1.5 else 1.0
			var hz := (1150.0 * tone) * (1.0 - 0.35 * into / screech_len)
			phase = fmod(phase + TAU * hz / rate, TAU)
			hiss = lerpf(hiss, n, 0.6)
			var screech_gate := smoothstep(0.0, 0.004, into) * (1.0 - smoothstep(screech_len - 0.006, screech_len, into))
			screech = (signf(sin(phase)) * 0.35 + sin(phase) * 0.4 + hiss * 0.35) * exp(-into * 3.0) * screech_gate
		var busy := 0.0
		for start: float in HANGUP_BEEPS:
			if t >= start and t < start + HANGUP_BEEP_S:
				var u := t - start
				busy = (sin(TAU * 480.0 * u) + sin(TAU * 620.0 * u)) * 0.22 * smoothstep(0.0, 0.01, u) * (1.0 - smoothstep(HANGUP_BEEP_S - 0.02, HANGUP_BEEP_S, u))
		samples[i] = (click + screech + busy) * HANGUP_GAIN
	var stream := _finalize_pcm(samples, rate, 0.88, 0.002, 0.015, false, true)
	_cache[key] = stream
	return stream


const HANGUP_S := 1.45
const HANGUP_CLICK_S := 0.03
const HANGUP_SCREECH_S := 0.55
const HANGUP_BEEPS := [0.68, 1.12]
const HANGUP_BEEP_S := 0.26
const HANGUP_GAIN := 0.5


const VOID_HUM_S := 2.0
const IMPLOSION_S := 1.2
const IMPLOSION_RUSH_S := 0.14
const VOID_GAIN := 0.55


## The arena's hum (I3): a low, steady server-room drone, a loop of HUM_S seconds (every tone a whole
## number of cycles in it, and the air noise crossfaded so the loop has no seam): a mains hum and its octave
## and fifth, swelling slowly, with a breath of air. It plays under everything on the Music bus until Black ICE
## takes it away.
static func arena_hum() -> AudioStreamWAV:
	var key := "arena_hum"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(HUM_S * rate)
	var blend := int(0.15 * rate)
	var samples := PackedFloat32Array()
	samples.resize(count + blend)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var air := 0.0
	for i in count + blend:
		var t := float(i) / rate
		var swell := 0.8 + 0.2 * sin(TAU * t / HUM_S)
		var tone := sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 110.0 * t) * 0.3 + sin(TAU * 165.0 * t) * 0.12 + sin(TAU * 220.0 * t + 0.6) * 0.08
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.02)
		samples[i] = (tone * swell + air * 0.5) * HUM_GAIN
	var stream := _finalize_loop_pcm(samples, count, blend, rate, 0.85, false)
	_cache[key] = stream
	return stream


const HUM_S := 4.0
## The hum, the drone and the fall hold nothing above a few hundred hertz: half the usual rate does.
const LOW_RATE := 22050
const HUM_GAIN := 0.3


## Black ICE's sounds (I3), by name: "arrive" a deep fall `seconds` long (its whole arrival: a low tone
## sinking under a growing rumble, cut at the tell's end); "drone" its presence, a loop of low beating
## tones heard near it; "crack" a seal breaking, a glassy crack over a boom; "break" its end, a long
## shattering fall; "mend" a seal closing, a cold rising tone; "withdraw" its sinking away.
static func black_ice(word: String, seconds: float = 6.0) -> AudioStreamWAV:
	var key := "black_ice:%s:%.3f" % [word, seconds]
	if _cache.has(key):
		return _cache[key]
	var stream: AudioStreamWAV
	match word:
		"arrive":
			stream = _fall(seconds, 160.0, 34.0, 0.75)
		"drone":
			var rate := LOW_RATE
			var count := int(DRONE_S * rate)
			var data := PackedByteArray()
			data.resize(count * 2)
			for i in count:
				var t := float(i) / rate
				var tone := sin(TAU * 41.0 * t) * 0.55 + sin(TAU * 43.0 * t) * 0.35 + sin(TAU * 82.5 * t) * 0.1
				data.encode_s16(i * 2, int(clampf(tone * 0.7, -MAX_PEAK, MAX_PEAK) * INT16_FULL_SCALE))
			stream = _stream(data, rate)
			stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
			stream.loop_begin = 0
			stream.loop_end = count
		_:
			var s: Array = BLACK_ICE_SOUNDS.get(word, BLACK_ICE_SOUNDS["crack"])
			stream = _render(Weapon.new(), s[0], s[1], s[2], s[3], s[4], s[5], s[6])
	_cache[key] = stream
	return stream


const DRONE_S := 2.0
const BLACK_ICE_SOUNDS := {
	"crack": [0.7, 1400.0, 90.0, 5.0, 0.55, 2.7, 0.7],
	"break": [1.6, 420.0, 28.0, 2.2, 0.65, 1.5, 0.75],
	"mend": [0.6, 180.0, 540.0, 4.0, 0.1, 1.5, 0.4],
	"withdraw": [1.4, 90.0, 30.0, 2.0, 0.4, 1.5, 0.5],
}


## A deep fall `seconds` long from `start_hz` to `end_hz`: a sinking tone with its true sub-octave under a
## rumble that grows all the way, cut cleanly at the end so the ear hears where it lands with zero DC offset.
static func _fall(seconds: float, start_hz: float, end_hz: float, gain: float) -> AudioStreamWAV:
	var rate := LOW_RATE
	var count := maxi(int(seconds * rate), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var phase := 0.0
	var phase_sub := 0.0
	var rumble := 0.0
	for i in count:
		var u := float(i) / float(count)
		var freq := start_hz * pow(end_hz / start_hz, sqrt(u))
		phase = fmod(phase + TAU * freq / rate, TAU)
		phase_sub = fmod(phase_sub + TAU * freq * 0.5 / rate, TAU)
		rumble = lerpf(rumble, rng.randf_range(-1.0, 1.0), 0.01)
		var tone := sin(phase) * 0.6 + sin(phase_sub) * 0.4
		var swell := minf(u * 6.0, 1.0) * (0.5 + 0.5 * u)
		var tail := minf((1.0 - u) * 120.0, 1.0)
		samples[i] = (tone * 0.7 + rumble * 2.5 * u) * swell * tail * gain
	return _finalize_pcm(samples, rate, minf(gain, 0.90), 0.005, 0.015, false, true)


static func _stream(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream


## Encodes float samples to 16-bit mono PCM with optional DC removal, de-click start/end ramps, and safe peak ceiling.
static func _finalize_pcm(samples: PackedFloat32Array, rate: int, target_peak: float, attack_s: float = 0.002, release_s: float = 0.008, normalize: bool = false, remove_dc: bool = true) -> AudioStreamWAV:
	var count := samples.size()
	if count <= 0:
		var empty := PackedByteArray()
		empty.resize(2)
		empty.fill(0)
		return _stream(empty, rate)
	var mean := 0.0
	if remove_dc:
		for v in samples:
			mean += v
		mean /= float(count)
	var seconds := float(count) / float(rate)
	var atk := minf(attack_s, seconds * 0.35)
	var rel := minf(release_s, seconds * 0.35)
	var shaped := PackedFloat32Array()
	shaped.resize(count)
	var peak := 0.0
	for i in count:
		var t := float(i) / float(rate)
		var edge := 1.0
		if atk > 0.0 and t < atk:
			edge *= t / atk
		if rel > 0.0 and t > seconds - rel:
			edge *= 1.0 - smoothstep(seconds - rel, seconds, t)
		var v := (samples[i] - mean) * edge
		shaped[i] = v
		peak = maxf(peak, absf(v))
	var cap := minf(maxf(target_peak, 0.0), MAX_PEAK)
	var scale := 0.0
	if cap > 0.0 and peak > 0.00001:
		if normalize:
			scale = cap / peak
		else:
			scale = cap / peak if peak > cap else 1.0
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(shaped[i] * scale, -MAX_PEAK, MAX_PEAK) * INT16_FULL_SCALE))
	return _stream(data, rate)


## Crossfades an extended buffer (length `count + blend`) into a seamless DC-free loop of `count` samples.
static func _finalize_loop_pcm(samples: PackedFloat32Array, count: int, blend: int, rate: int, target_peak: float, normalize: bool = false) -> AudioStreamWAV:
	var out := PackedFloat32Array()
	out.resize(count)
	var mean := 0.0
	var b := mini(blend, count)
	for i in count:
		var s := samples[i]
		if i < b and count + i < samples.size():
			var k := float(i) / float(b)
			s = s * k + samples[count + i] * (1.0 - k)
		out[i] = s
		mean += s
	mean /= float(maxi(count, 1))
	var peak := 0.0
	for i in count:
		out[i] -= mean
		peak = maxf(peak, absf(out[i]))
	var cap := minf(maxf(target_peak, 0.0), MAX_PEAK)
	var scale := 0.0
	if cap > 0.0 and peak > 0.00001:
		if normalize:
			scale = cap / peak
		else:
			scale = cap / peak if peak > cap else 1.0
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(out[i] * scale, -MAX_PEAK, MAX_PEAK) * INT16_FULL_SCALE))
	var stream := _stream(data, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	return stream


static func _render(w: Weapon, seconds: float, start_hz: float, end_hz: float, decay: float, noise: float, second_ratio: float, gain: float) -> AudioStreamWAV:
	var rate := w.sfx_mix_rate
	var count := maxi(int(seconds * rate), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED
	var phase := 0.0
	var phase2 := 0.0
	for i in count:
		var t := float(i) / rate
		var freq := start_hz * pow(end_hz / start_hz, float(i) / float(count))
		phase = fmod(phase + TAU * freq / rate, TAU)
		var tone := sin(phase)
		if second_ratio > 0.0:
			phase2 = fmod(phase2 + TAU * freq * second_ratio / rate, TAU)
			tone = (tone + sin(phase2)) * 0.5
		samples[i] = (tone * (1.0 - noise) + rng.randf_range(-1.0, 1.0) * noise) * exp(-decay * t) * gain
	var atk := w.sfx_attack_seconds if w.sfx_attack_seconds > 0.0 else 0.002
	var rel := minf(0.010, seconds * 0.15)
	return _finalize_pcm(samples, rate, minf(gain, MAX_PEAK), atk, rel, false, true)


## The opener's sounds (C38), made here like every other: a keyboard's keys, the stuck buffer of a frozen game, the
## crackle of its picture coming apart, and the low hum under the fake terminal.

## Key click variants (0 to OPENER_KEYS - 1); -1 is the space bar, -2 a backspace.
const OPENER_KEYS := 6
const OPENER_BUZZ_GRAIN_S := 0.046
const OPENER_CRACKLE_S := 1.2
const OPENER_HUM_S := 2.0


## A key on a keyboard: a short tick (a decaying burst of noise through a resonance at the key's pitch) over a
## small thump; each variant its own pitch and bite, the space bar deeper and longer, a backspace sharper.
static func opener_key(variant: int) -> AudioStreamWAV:
	var key := "opener_key:%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rate := 44100
	var seconds := 0.05 if variant == -1 else 0.032
	var count := int(seconds * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 31 * (variant + 3)
	var hz := 1700.0 if variant == -1 else (3900.0 if variant == -2 else 2500.0 + 230.0 * variant)
	var thump_hz := 95.0 if variant == -1 else 150.0 + 12.0 * maxi(variant, 0)
	var w := TAU * hz / rate
	var r := 0.965
	var c1 := 2.0 * r * cos(w)
	var c2 := -r * r
	var y1 := 0.0
	var y2 := 0.0
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / rate
		var burst := rng.randf_range(-1.0, 1.0) * exp(-t * 420.0)
		var y := c1 * y1 + c2 * y2 + burst
		y2 = y1
		y1 = y
		var thump := sin(TAU * thump_hz * t) * exp(-t * 110.0) * 6.0
		samples[i] = y + thump
	var stream := _finalize_pcm(samples, rate, 0.80, 0.001, 0.004, true, true)
	_cache[key] = stream
	return stream


## A frozen game's sound: its last 46 ms of audio played over and over, a buzz at the grain's own rate with the
## arena's hum chord and grit in it. Loops until the opener cuts it dead.
static func opener_buzz() -> AudioStreamWAV:
	var key := "opener_buzz"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_BUZZ_GRAIN_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 1
	var grit := 0.0
	var mean := 0.0
	for i in count:
		var t := float(i) / rate
		grit = lerpf(grit, rng.randf_range(-1.0, 1.0), 0.3)
		var tone := sin(TAU * 55.0 * t) * 0.5 + sin(TAU * 110.0 * t + 0.3) * 0.35 + sin(TAU * 220.0 * t) * 0.22 + sin(TAU * 660.0 * t) * 0.08
		samples[i] = (tone + grit * 0.3) * 0.75
		mean += samples[i]
	mean /= float(maxi(count, 1))
	var peak := 0.0
	for i in count:
		samples[i] -= mean
		peak = maxf(peak, absf(samples[i]))
	var scale := 0.88 / peak if peak > 0.88 else 1.0
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		data.encode_s16(i * 2, int(clampf(samples[i] * scale, -MAX_PEAK, MAX_PEAK) * INT16_FULL_SCALE))
	var stream := _stream(data, rate)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	_cache[key] = stream
	return stream


## A picture coming apart: sparse bursts of held, coarsely stepped noise, as a broken decoder's output sounds.
static func opener_crackle() -> AudioStreamWAV:
	var key := "opener_crackle"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_CRACKLE_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 2
	var held := 0.0
	var hold := 0
	var gate := 0.0
	for i in count:
		if i % 220 == 0:
			gate = 1.0 if rng.randf() < 0.3 else 0.0
		if hold <= 0:
			held = floorf(rng.randf_range(-1.0, 1.0) * 4.0) / 4.0
			hold = rng.randi_range(1, 40)
		hold -= 1
		samples[i] = held * gate * 0.7
	var stream := _finalize_pcm(samples, rate, 0.85, 0.004, 0.008, false, true)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	_cache[key] = stream
	return stream


## The low hum under the fake terminal: mains hum and its harmonics with a little air, a loop that closes on itself.
static func opener_hum() -> AudioStreamWAV:
	var key := "opener_hum"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_HUM_S * rate)
	var blend := int(0.15 * rate)
	var samples := PackedFloat32Array()
	samples.resize(count + blend)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 3
	var air := 0.0
	for i in count + blend:
		var t := float(i) / rate
		air = lerpf(air, rng.randf_range(-1.0, 1.0), 0.015)
		var swell := 0.85 + 0.15 * sin(TAU * t / OPENER_HUM_S)
		var tone := sin(TAU * 50.0 * t) * 0.5 + sin(TAU * 100.0 * t) * 0.28 + sin(TAU * 150.0 * t + 0.4) * 0.14 + sin(TAU * 250.0 * t) * 0.05
		samples[i] = (tone * swell + air * 0.6) * 0.6
	var stream := _finalize_loop_pcm(samples, count, blend, rate, 0.85, false)
	_cache[key] = stream
	return stream


## The opener's machine (C40): the rush as the terminal shrinks away into it, the wind of the fall, the landing, and
## the hottest process beating at the bottom. Made here like every other sound.
const OPENER_WHOOSH_S := 3.4
const OPENER_WIND_S := 2.0
const OPENER_WIND_BLEND_S := 0.3
const OPENER_THUD_S := 0.9
const OPENER_BEAT_S := 0.55


## The camera pulling back from the screen: air rushing away (noise through a resonance falling from bright to dark)
## over a sub tone sinking, a swell that peaks as the dark opens up, then dies away.
static func opener_whoosh() -> AudioStreamWAV:
	var key := "opener_whoosh"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_WHOOSH_S * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 40
	var y1 := 0.0
	var y2 := 0.0
	var phase := 0.0
	var samples := PackedFloat32Array()
	samples.resize(count)
	for i in count:
		var t := float(i) / rate
		var u := t / OPENER_WHOOSH_S
		var hz := 2400.0 * pow(160.0 / 2400.0, u)
		var w := TAU * hz / rate
		var r := 0.985
		var y := 2.0 * r * cos(w) * y1 - r * r * y2 + rng.randf_range(-1.0, 1.0) * 0.06
		y2 = y1
		y1 = y
		phase = fmod(phase + TAU * lerpf(92.0, 36.0, u) / rate, TAU)
		var swell := smoothstep(0.0, 0.42, u) * (1.0 - smoothstep(0.42, 1.0, u))
		samples[i] = (y * 0.9 + sin(phase) * 0.55) * swell
	var stream := _finalize_pcm(samples, rate, 0.85, 0.005, 0.015, true, true)
	_cache[key] = stream
	return stream


## Falling: wind, noise darkened and brightened by two slow gusts, its last moment blended into its first so it
## loops without a seam. The opener raises its volume and pitch with the speed.
static func opener_wind() -> AudioStreamWAV:
	var key := "opener_wind"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_WIND_S * rate)
	var blend := int(OPENER_WIND_BLEND_S * rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 41
	var low := 0.0
	var high := 0.0
	var samples := PackedFloat32Array()
	samples.resize(count + blend)
	for i in count + blend:
		var t := float(i) / rate
		var gust := 0.6 + 0.25 * sin(TAU * t / OPENER_WIND_S) + 0.15 * sin(TAU * 3.0 * t / OPENER_WIND_S + 1.3)
		var n := rng.randf_range(-1.0, 1.0)
		low = lerpf(low, n, 0.035 + 0.05 * gust)
		high = lerpf(high, n, 0.3)
		samples[i] = (low * 2.2 + (high - low) * 0.25 * gust) * gust
	var stream := _finalize_loop_pcm(samples, count, blend, rate, 0.80, true)
	_cache[key] = stream
	return stream


## Landing: a deep thump (a sine sinking fast) and the slap of the floor (a short burst of dark noise).
static func opener_thud() -> AudioStreamWAV:
	var key := "opener_thud"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_THUD_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 42
	var phase := 0.0
	var dark := 0.0
	for i in count:
		var t := float(i) / rate
		phase = fmod(phase + TAU * (34.0 + 46.0 * exp(-t * 9.0)) / rate, TAU)
		dark = lerpf(dark, rng.randf_range(-1.0, 1.0), 0.08)
		samples[i] = sin(phase) * exp(-t * 4.5) * minf(t * 400.0, 1.0) + dark * 2.0 * exp(-t * 30.0)
	var stream := _finalize_pcm(samples, rate, 0.88, 0.002, 0.015, true, true)
	_cache[key] = stream
	return stream


## The hottest process's beat: one low, soft thump, with the pit's red swell.
static func opener_beat() -> AudioStreamWAV:
	var key := "opener_beat"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_BEAT_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var phase := 0.0
	for i in count:
		var t := float(i) / rate
		phase = fmod(phase + TAU * (48.0 + 22.0 * exp(-t * 14.0)) / rate, TAU)
		samples[i] = (sin(phase) + 0.25 * sin(phase * 3.0)) * exp(-t * 7.0) * minf(t * 250.0, 1.0) * 0.75
	var stream := _finalize_pcm(samples, rate, 0.85, 0.003, 0.012, false, true)
	_cache[key] = stream
	return stream


# --- The opener's link and the copy (C41). ---

const OPENER_CARRIER_S := 2.6
const OPENER_LOCK_S := 0.9
const OPENER_RISE_S := 4.2
const OPENER_STEP_S := 0.6


## The link: a carrier finding its line (an old modem's handshake, made here: a tone that sweeps, warbles between two
## pitches faster and faster, then settles into a soft steady hiss of data).
static func opener_carrier() -> AudioStreamWAV:
	var key := "opener_carrier"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_CARRIER_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 50
	var phase := 0.0
	var hiss := 0.0
	for i in count:
		var t := float(i) / rate
		var u := t / OPENER_CARRIER_S
		var sweep := lerpf(420.0, 1800.0, smoothstep(0.0, 0.25, u))
		var warble := 1.0 + 0.22 * signf(sin(TAU * lerpf(4.0, 26.0, u) * t)) * smoothstep(0.2, 0.35, u)
		phase = fmod(phase + TAU * sweep * warble / rate, TAU)
		hiss = lerpf(hiss, rng.randf_range(-1.0, 1.0), 0.45)
		var tone := sin(phase) * (1.0 - smoothstep(0.62, 0.8, u))
		var noise := hiss * smoothstep(0.55, 0.75, u) * 0.6
		var envelope := minf(t * 60.0, 1.0) * (1.0 - smoothstep(0.85, 1.0, u))
		samples[i] = (tone * 0.45 + noise) * envelope
	var stream := _finalize_pcm(samples, rate, 0.88, 0.004, 0.015, false, true)
	_cache[key] = stream
	return stream


## The link locking: two clean notes rising, a fifth apart, with a short shimmer after.
static func opener_lock() -> AudioStreamWAV:
	var key := "opener_lock"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_LOCK_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var a := 0.0
	var b := 0.0
	for i in count:
		var t := float(i) / rate
		a = fmod(a + TAU * 660.0 / rate, TAU)
		b = fmod(b + TAU * 990.0 / rate, TAU)
		var first := sin(a) * exp(-t * 6.0) * minf(t * 300.0, 1.0)
		var second := (sin(b) + 0.3 * sin(b * 2.0)) * exp(-maxf(t - 0.12, 0.0) * 4.5) * (1.0 if t >= 0.12 else 0.0) * minf(maxf(t - 0.12, 0.0) * 300.0, 1.0)
		samples[i] = first * 0.45 + second * 0.4
	var stream := _finalize_pcm(samples, rate, 0.88, 0.003, 0.015, false, true)
	_cache[key] = stream
	return stream


## The copy rising: a low drone swelling up from nothing, a metal shimmer over it, beating against itself.
static func opener_rise() -> AudioStreamWAV:
	var key := "opener_rise"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_RISE_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 51
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var grit := 0.0
	for i in count:
		var t := float(i) / rate
		var u := t / OPENER_RISE_S
		p1 = fmod(p1 + TAU * 41.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 41.7 / rate, TAU)
		p3 = fmod(p3 + TAU * lerpf(310.0, 370.0, u) / rate, TAU)
		grit = lerpf(grit, rng.randf_range(-1.0, 1.0), 0.2)
		var drone := (sin(p1) + sin(p2)) * 0.5 + 0.3 * sin(p1 * 2.0)
		var shimmer := sin(p3 + 2.0 * sin(p1 * 7.0)) * 0.18 + grit * 0.08
		var swell := smoothstep(0.0, 0.6, u) * (1.0 - smoothstep(0.85, 1.0, u))
		samples[i] = (drone * 0.7 + shimmer) * swell
	var stream := _finalize_pcm(samples, rate, 0.88, 0.005, 0.015, false, true)
	_cache[key] = stream
	return stream


## A step of the copy's: a heavy foot coming down on metal (a low knock and a clean inharmonic clank ringing off).
static func opener_step() -> AudioStreamWAV:
	var key := "opener_step"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var count := int(OPENER_STEP_S * rate)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 52
	var knock := 0.0
	var ring := 0.0
	var ring2 := 0.0
	var dark := 0.0
	for i in count:
		var t := float(i) / rate
		knock = fmod(knock + TAU * (52.0 + 60.0 * exp(-t * 22.0)) / rate, TAU)
		ring = fmod(ring + TAU * 437.0 / rate, TAU)
		ring2 = fmod(ring2 + TAU * (437.0 * 2.76) / rate, TAU)
		dark = lerpf(dark, rng.randf_range(-1.0, 1.0), 0.12)
		var low := sin(knock) * exp(-t * 11.0)
		var clank := (sin(ring) + 0.5 * sin(ring2)) * exp(-t * 16.0) * 0.35
		var slap := dark * exp(-t * 45.0) * 1.6
		var attack := minf(t * 600.0, 1.0)
		samples[i] = (low * 0.8 + clank + slap) * attack
	var stream := _finalize_pcm(samples, rate, 0.88, 0.002, 0.015, true, true)
	_cache[key] = stream
	return stream


## The daemons' and ICE's voices (C42; T1's footage found the arena's enemies near silent): each type's own tell,
## strike, hit and death, made here like every other sound, at LOW_RATE. rogue.d chitters, shrieks and slashes with a
## blade's ring; the zombie groans, booms and crumbles; the runaway's swarm buzzes, dives and bursts into a cascade of
## falling blips (a fork tree coming down); ICE rings like glass (a wall's low, a node's high and electric, the hunter's
## cobalt and metallic: its lock-on chirps and its lance's zap) and shatters. Peaks are normalised to DAEMON_PEAK, so
## no voice is harsh at full volume; scripts/daemons/daemon_voice.gd plays them, on the Effects bus.

## The kinds (DaemonArt.ai_kind) and what each says.
const DAEMON_KINDS := ["rogue", "zombie", "swarm", "barrier", "node", "hunter"]
const DAEMON_WHATS := ["tell", "strike", "hit", "death"]
const DAEMON_PEAK := 0.62


## Canonical base voice kind for any DaemonArt.ai_kind (maps mission/mode variants cleanly).
static func daemon_voice_key(kind: String) -> String:
	if DAEMON_KINDS.has(kind):
		return kind
	if kind == "parent" or kind == "shell" or kind == "pegged":
		return "zombie"
	if kind == "core" or kind == "nest" or kind == "drone":
		return "swarm"
	return "rogue"


## Kind `kind`'s `what` ("tell", "strike", "hit" or "death"); a kind with no tell or strike of its own (a wall, a node)
## gets its hit for them, and an unknown kind or action falls back safely without recursion.
static func daemon_voice(kind: String, what: String) -> AudioStreamWAV:
	var key := daemon_voice_key(kind)
	var clean_what := what if DAEMON_WHATS.has(what) else "hit"
	if (key == "barrier" or key == "node") and (clean_what == "tell" or clean_what == "strike"):
		clean_what = "hit"
	var cache_key := "daemon:%s:%s" % [key, clean_what]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var rate := LOW_RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 300 + DAEMON_KINDS.find(key) * 10 + DAEMON_WHATS.find(clean_what)
	var out := PackedFloat32Array()
	match key + ":" + clean_what:
		"rogue:tell":
			# A rising chitter: a reedy tone climbing, chopped into clicks that quicken, louder all the way.
			out = _buffer(0.55, rate)
			var p := 0.0
			var chop := 0.0
			for i in out.size():
				var u := float(i) / out.size()
				var t := float(i) / rate
				p += TAU * (700.0 + 1300.0 * u * u) / rate
				chop += TAU * (24.0 + 26.0 * u) / rate
				var gate := pow(maxf(sin(chop), 0.0), 3.0)
				var reed := sin(p) + 0.45 * sin(p * 2.01 + sin(p * 0.5) * 2.0)
				out[i] = (reed * 0.7 + rng.randf_range(-1.0, 1.0) * 0.3) * gate * (0.25 + 0.75 * u) * minf(t * 40.0, 1.0) * minf((1.0 - u) * 30.0, 1.0)
		"rogue:strike":
			# The slash: a rush of air sweeping up through the blade's path, then its ring.
			out = _buffer(0.42, rate)
			var lp := 0.0
			var hp := 0.0
			var a := 0.0
			var b := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				var n := rng.randf_range(-1.0, 1.0)
				var k := clampf(0.04 + 0.5 * u, 0.0, 0.95)
				lp += (n - lp) * k
				hp = lp - hp * 0.6
				a += TAU * 2310.0 / rate
				b += TAU * 3190.0 / rate
				var air := hp * sin(PI * clampf(t / 0.2, 0.0, 1.0)) * 1.4
				var ring := (sin(a) + 0.6 * sin(b)) * exp(-maxf(t - 0.12, 0.0) * 14.0) * smoothstep(0.1, 0.13, t) * 0.4
				out[i] = air + ring
		"rogue:hit":
			# Chitin cracking: a hard click, a short bright blip, and a glitch stuttering its tail.
			out = _buffer(0.2, rate)
			var p := 0.0
			for i in out.size():
				var t := float(i) / rate
				p += TAU * (1500.0 - 600.0 * t * 5.0) / rate
				var stutter := 1.0 if fmod(t * 55.0, 1.0) < 0.6 or t < 0.05 else 0.15
				out[i] = (rng.randf_range(-1.0, 1.0) * exp(-t * 90.0) * 1.2 + signf(sin(p)) * 0.35 * exp(-t * 18.0)) * stutter
		"rogue:death":
			# A shriek collapsing into a crunch: a bitcrushed tone falling away fast, noise grinding under it.
			out = _buffer(0.95, rate)
			var p := 0.0
			var crunch := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				p += TAU * (1900.0 * pow(0.14, u)) / rate
				var tone := signf(sin(p)) * 0.5 + sin(p * 1.5) * 0.3
				tone = floorf(tone * 6.0) / 6.0
				crunch = lerpf(crunch, rng.randf_range(-1.0, 1.0), 0.35)
				out[i] = (tone * (1.0 - u) + crunch * (0.4 + 0.6 * u) * 0.8) * minf(t * 80.0, 1.0) * pow(1.0 - u, 1.4)
		"zombie:tell":
			# The bolt charging in its cannon arm: a low groan wavering up, an electric whine climbing over it.
			out = _buffer(0.85, rate)
			var g := 0.0
			var w := 0.0
			var lp := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				g += TAU * (68.0 + 50.0 * u + 4.0 * sin(t * 31.0)) / rate
				w += TAU * (320.0 + 1100.0 * u * u) / rate
				var groan := fposmod(g / TAU, 1.0) * 2.0 - 1.0
				lp += (groan - lp) * 0.08
				out[i] = (lp * 1.6 + sin(w) * 0.25 * u) * minf(t * 10.0, 1.0) * minf((1.0 - u) * 25.0, 1.0)
		"zombie:strike":
			# The bolt fired: a heavy boom with a bitcrushed blast on it.
			out = _buffer(0.5, rate)
			var p := 0.0
			for i in out.size():
				var t := float(i) / rate
				p += TAU * (40.0 + 70.0 * exp(-t * 18.0)) / rate
				var blast := floorf(rng.randf_range(-1.0, 1.0) * 4.0) / 4.0 * exp(-t * 16.0)
				out[i] = sin(p) * exp(-t * 6.0) * 1.2 + blast * 0.7
		"zombie:hit":
			# Dull, heavy armour taking it: a clank of low inharmonic metal and a thud.
			out = _buffer(0.26, rate)
			var a := 0.0
			var b := 0.0
			var c := 0.0
			var d := 0.0
			for i in out.size():
				var t := float(i) / rate
				a += TAU * 182.0 / rate
				b += TAU * 263.0 / rate
				c += TAU * 397.0 / rate
				d += TAU * (60.0 + 40.0 * exp(-t * 30.0)) / rate
				out[i] = (sin(a) + 0.7 * sin(b) + 0.5 * sin(c)) * exp(-t * 17.0) * 0.5 + sin(d) * exp(-t * 14.0) + rng.randf_range(-1.0, 1.0) * exp(-t * 70.0) * 0.5
		"zombie:death":
			# A long groan falling, the body coming apart into rubble under it.
			out = _buffer(1.25, rate)
			var g := 0.0
			var rumble := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				g += TAU * (110.0 * pow(0.36, u)) / rate
				var groan := fposmod(g / TAU, 1.0) * 2.0 - 1.0
				rumble = lerpf(rumble, rng.randf_range(-1.0, 1.0), 0.05)
				var clicks := rng.randf_range(-1.0, 1.0) * (1.0 if rng.randf() < 0.004 + 0.02 * u else 0.0)
				out[i] = (groan * 0.5 * (1.0 - u) + rumble * 2.6 * u + clicks * 0.8) * minf(t * 30.0, 1.0) * minf((1.0 - u) * 8.0, 1.0)
		"swarm:tell":
			# The swarm gathering: five detuned buzzing tones beating against each other, swelling and rising.
			out = _buffer(0.62, rate)
			var ph := PackedFloat32Array([0.0, 0.0, 0.0, 0.0, 0.0])
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				var s := 0.0
				for k in 5:
					ph[k] = fposmod(ph[k] + (196.0 + 90.0 * u) * (1.0 + 0.013 * (k - 2)) / rate, 1.0)
					s += ph[k] * 2.0 - 1.0
				out[i] = s * 0.2 * (0.3 + 0.7 * u) * minf(t * 20.0, 1.0) * minf((1.0 - u) * 30.0, 1.0)
		"swarm:strike":
			# The dive: a whine dropping as it comes, the buzz under it.
			out = _buffer(0.42, rate)
			var p := 0.0
			var z := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				p += TAU * (2300.0 * pow(0.22, u)) / rate
				z = fposmod(z + 150.0 / rate, 1.0)
				out[i] = (sin(p) * 0.6 + (z * 2.0 - 1.0) * 0.35) * minf(t * 60.0, 1.0) * (1.0 - u * 0.7)
		"swarm:hit":
			# High chirps scattering: three quick blips.
			out = _buffer(0.16, rate)
			var p := 0.0
			for i in out.size():
				var t := float(i) / rate
				var n := mini(floori(t / 0.05), 2)
				var local := t - n * 0.05
				p += TAU * [2600.0, 3150.0, 2250.0][n] / rate
				out[i] = sin(p) * exp(-local * 70.0) * (1.0 - 0.25 * n)
		"swarm:death":
			# The fork tree coming down: a pop, then a cascade of blips falling in pitch, faster and faster.
			out = _buffer(0.85, rate)
			var p := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				var slot := floori(pow(u, 0.7) * 18.0)
				var local := fposmod(pow(u, 0.7) * 18.0, 1.0)
				p += TAU * (3200.0 * pow(0.1, slot / 18.0)) / rate
				var blip := signf(sin(p)) * 0.4 * exp(-local * 6.0)
				var pop := rng.randf_range(-1.0, 1.0) * exp(-t * 60.0) * 1.3
				out[i] = (blip + pop) * minf((1.0 - u) * 12.0, 1.0)
		"barrier:hit", "node:hit", "hunter:hit":
			# Glass ringing: three inharmonic partials, a wall's low, a node's high with a buzz, the hunter's metallic.
			out = _buffer(0.32, rate)
			var f := {"barrier": [1180.0, 1871.0, 2950.0], "node": [2090.0, 3310.0, 5150.0], "hunter": [880.0, 1430.0, 2210.0]}[key] as Array
			var a := 0.0
			var b := 0.0
			var c := 0.0
			for i in out.size():
				var t := float(i) / rate
				a += TAU * f[0] / rate
				b += TAU * f[1] / rate
				c += TAU * f[2] / rate
				var buzz := (signf(sin(t * TAU * 120.0)) * 0.15 * exp(-t * 20.0)) if key == "node" else 0.0
				out[i] = (sin(a) * exp(-t * 11.0) + 0.6 * sin(b) * exp(-t * 16.0) + 0.4 * sin(c) * exp(-t * 24.0)) * 0.6 + rng.randf_range(-1.0, 1.0) * exp(-t * 120.0) * 0.6 + buzz
		"barrier:death", "node:death", "hunter:death":
			# Shattering: a burst, then a cascade of glass pings at random pitches, thinning out; the hunter a low thud
			# under it, a node a falling zap.
			out = _buffer(1.05, rate)
			var low := 0.0
			var zap := 0.0
			for i in out.size():
				var t := float(i) / rate
				var s := rng.randf_range(-1.0, 1.0) * exp(-t * 14.0) * 0.8
				if key == "hunter":
					low += TAU * (55.0 + 50.0 * exp(-t * 20.0)) / rate
					s += sin(low) * exp(-t * 7.0) * 0.9
				elif key == "node":
					zap += TAU * (1800.0 * pow(0.08, minf(t / 0.5, 1.0))) / rate
					s += signf(sin(zap)) * 0.2 * exp(-t * 5.0)
				out[i] = s
			# Each ping only over its own quarter second.
			var ring := int(0.25 * rate)
			for k in 26:
				var from := int(rng.randf_range(0.0, 0.6) * rng.randf() * rate)
				var step := TAU * rng.randf_range(1700.0, 5200.0) / rate
				var level := rng.randf_range(0.3, 1.0) * 0.3
				var fall := exp(-22.0 / rate)
				var amp := level
				for j in mini(ring, out.size() - from):
					out[from + j] += sin(step * j) * amp
					amp *= fall
		"hunter:tell":
			# Locking on: three rising beeps, then the held tone of the lock.
			out = _buffer(0.7, rate)
			var p := 0.0
			for i in out.size():
				var t := float(i) / rate
				var n := mini(floori(t / 0.14), 3)
				var local := t - float(n) * 0.14
				var on := 1.0
				if n < 3:
					on = smoothstep(0.0, 0.003, local) * (1.0 - smoothstep(0.086, 0.092, local))
				else:
					on = smoothstep(0.0, 0.004, local)
				p += TAU * [1180.0, 1480.0, 1760.0, 2210.0][n] / rate
				out[i] = (sin(p) * 0.7 + signf(sin(p)) * 0.15) * on * (0.5 if n == 3 else 1.0) * minf((0.7 - t) * 40.0, 1.0)
		"hunter:strike":
			# The lance: a hot zap tearing down, crackling.
			out = _buffer(0.4, rate)
			var p := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := float(i) / out.size()
				p += TAU * (3100.0 * pow(0.13, u)) / rate
				var saw := fposmod(p / TAU, 1.0) * 2.0 - 1.0
				out[i] = (saw * 0.55 + rng.randf_range(-1.0, 1.0) * 0.35 * (1.0 - u)) * minf(t * 200.0, 1.0) * pow(1.0 - u, 1.2)
		_:
			out = _buffer(0.08, rate)
			var pf := 0.0
			for i in out.size():
				var t := float(i) / rate
				pf += TAU * 900.0 / rate
				out[i] = sin(pf) * exp(-t * 40.0)
	var stream := _daemon_pcm(out, rate)
	_cache[cache_key] = stream
	return stream


static func _buffer(seconds: float, rate: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(maxi(int(seconds * rate), 1))
	return out


## Floats to a 16-bit stream, DC-free, its peak at DAEMON_PEAK and its very ends faded so nothing clicks.
static func _daemon_pcm(samples: PackedFloat32Array, rate: int) -> AudioStreamWAV:
	var mean := 0.0
	for v in samples:
		mean += v
	mean /= float(maxi(samples.size(), 1))
	var edge := mini(int(rate * 0.004), samples.size() / 2)
	var peak := 0.0001
	var shaped := PackedFloat32Array()
	shaped.resize(samples.size())
	for i in samples.size():
		var fade := minf(1.0, minf(float(i + 1) / maxf(edge, 1.0), float(samples.size() - i) / maxf(edge, 1.0)))
		var v := (samples[i] - mean) * fade
		shaped[i] = v
		peak = maxf(peak, absf(v))
	var scale := DAEMON_PEAK / peak
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(shaped[i] * scale, -MAX_PEAK, MAX_PEAK) * INT16_FULL_SCALE))
	return _stream(data, rate)


## The opener's forge and kill (C42): `kill -9` struck key by key (a heavy mechanical key with a teal zap on it), its
## letters charging (a rising electric hum), breaking into cells (a digital scatter), the rifle printing (a crackling
## sizzle climbing), locking into the hands (a heavy clack and a charge), and the copy's own keys as it types "you
## won't." (deeper, distorted). The shot is the rail's own fire (fire_zap) under the score's crack.
const FORGE_KEY_S := 0.22
const FORGE_CHARGE_S := 0.8
const FORGE_BREAK_S := 0.7
const FORGE_PRINT_S := 1.7
const FORGE_LOCK_S := 0.6
const COPY_KEY_S := 0.16


## A key of `kill -9` struck: a hard click, a thump, and a short teal zap falling; `variant` shifts its pitch a little.
static func opener_forge_key(variant: int) -> AudioStreamWAV:
	var key := "opener_forge_key:%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 400 + variant
	var out := _buffer(FORGE_KEY_S, rate)
	var zap := 0.0
	var thump := 0.0
	var shift := 1.0 + 0.06 * (variant % 4)
	for i in out.size():
		var t := float(i) / rate
		zap += TAU * (2600.0 * shift * pow(0.25, minf(t / 0.12, 1.0))) / rate
		thump += TAU * (95.0 + 80.0 * exp(-t * 40.0)) / rate
		out[i] = rng.randf_range(-1.0, 1.0) * exp(-t * 260.0) * 1.3 + sin(thump) * exp(-t * 28.0) * 0.8 + signf(sin(zap)) * 0.22 * exp(-t * 22.0)
	var stream := _daemon_pcm(out, rate)
	_cache[key] = stream
	return stream



## The letters charging: an electric hum climbing and swelling, crackling more as it goes.
static func opener_forge_charge() -> AudioStreamWAV:
	var key := "opener_forge_charge"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 410
	var out := _buffer(FORGE_CHARGE_S, rate)
	var p := 0.0
	for i in out.size():
		var u := float(i) / out.size()
		p += TAU * (120.0 + 380.0 * u * u) / rate
		var hum := signf(sin(p)) * 0.3 + sin(p * 2.0) * 0.3
		var crackle := rng.randf_range(-1.0, 1.0) * (1.0 if rng.randf() < 0.02 + 0.2 * u else 0.0)
		out[i] = (hum + crackle * 0.8) * (0.2 + 0.8 * u * u) * minf((1.0 - u) * 60.0, 1.0)
	var stream := _daemon_pcm(out, rate)
	_cache[key] = stream
	return stream



## The letters breaking into cells: a burst, then a scatter of tiny digital blips flying apart.
static func opener_forge_break() -> AudioStreamWAV:
	var key := "opener_forge_break"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 420
	var out := _buffer(FORGE_BREAK_S, rate)
	for i in out.size():
		var t := float(i) / rate
		out[i] = rng.randf_range(-1.0, 1.0) * exp(-t * 25.0)
	for k in 40:
		var from := int(rng.randf_range(0.0, 0.55) * rate)
		var step := TAU * rng.randf_range(900.0, 4200.0) / rate
		var level := rng.randf_range(0.15, 0.4)
		for j in mini(int(0.03 * rate), out.size() - from):
			out[from + j] += signf(sin(step * j)) * level * (1.0 - float(j) / (0.03 * rate))
	var stream := _daemon_pcm(out, rate)
	_cache[key] = stream
	return stream



## The rifle printing: a sizzle of sparks, thicker and higher as the print runs down the barrel.
static func opener_forge_print() -> AudioStreamWAV:
	var key := "opener_forge_print"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 430
	var out := _buffer(FORGE_PRINT_S, rate)
	var lp := 0.0
	var p := 0.0
	for i in out.size():
		var u := float(i) / out.size()
		var n := rng.randf_range(-1.0, 1.0)
		lp += (n - lp) * (0.2 + 0.6 * u)
		p += TAU * (300.0 + 900.0 * u) / rate
		var spark := n * (1.0 if rng.randf() < 0.03 + 0.08 * u else 0.0)
		out[i] = (lp * 0.35 + spark * 0.9 + sin(p) * 0.08) * minf(u * 20.0, 1.0) * minf((1.0 - u) * 15.0, 1.0)
	var stream := _daemon_pcm(out, rate)
	_cache[key] = stream
	return stream



## The rifle locking into the hands: a heavy metal clack, its ring, and a charge winding up under it.
static func opener_forge_lock() -> AudioStreamWAV:
	var key := "opener_forge_lock"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 440
	var out := _buffer(FORGE_LOCK_S, rate)
	var a := 0.0
	var b := 0.0
	var w := 0.0
	for i in out.size():
		var t := float(i) / rate
		a += TAU * 211.0 / rate
		b += TAU * 557.0 / rate
		w += TAU * (200.0 + 1400.0 * minf(t / FORGE_LOCK_S, 1.0)) / rate
		var clack := rng.randf_range(-1.0, 1.0) * exp(-t * 120.0) * 1.2 + (sin(a) + 0.6 * sin(b)) * exp(-t * 18.0) * 0.6
		var second := rng.randf_range(-1.0, 1.0) * exp(-maxf(t - 0.07, 0.0) * 140.0) * (1.0 if t > 0.07 else 0.0) * 0.9
		out[i] = clack + second + sin(w) * 0.12 * minf(t * 4.0, 1.0)
	var stream := _daemon_pcm(out, rate)
	_cache[key] = stream
	return stream



## A key under the copy's hand: deeper than the player's, a little distorted, with a low hum behind it.
static func opener_copy_key(variant: int) -> AudioStreamWAV:
	var key := "opener_copy_key:%d" % variant
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 450 + variant
	var out := _buffer(COPY_KEY_S, rate)
	var p := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		p += TAU * (70.0 + 10.0 * (variant % 3)) / rate
		lp += (rng.randf_range(-1.0, 1.0) - lp) * 0.3
		out[i] = tanh((lp * exp(-t * 90.0) * 3.0 + sin(p) * exp(-t * 20.0) * 0.8) * 2.0)
	var stream := _daemon_pcm(out, rate)
	_cache[key] = stream
	return stream


# --- Gameplay explosions & weapon payoff SFX (AUD-W2). ---


## Fork Bomb canister bounce: crisp metallic clink + hollow floor tap.
static func fork_bomb_bounce() -> AudioStreamWAV:
	var key := "fork_bomb_bounce"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var out := _buffer(0.14, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 501
	var p1 := 0.0
	var p2 := 0.0
	var p_tap := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		p1 = fmod(p1 + TAU * 1420.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 2765.0 / rate, TAU)
		p_tap = fmod(p_tap + TAU * (145.0 * exp(-t * 32.0) + 65.0) / rate, TAU)
		var metal := (sin(p1) * 0.55 + sin(p2) * 0.35) * exp(-t * 28.0)
		var tap := sin(p_tap) * exp(-t * 40.0) * 0.6 + hp * exp(-t * 260.0) * 0.5
		out[i] = metal * 0.65 + tap
	var stream := _finalize_pcm(out, rate, 0.72, 0.002, 0.010, true, true)
	_cache[key] = stream
	return stream


## Fork Bomb detonation: escalating digital pop-boom across generations 0..3 so cascades pop higher as they fork.
static func fork_bomb_blast(gen: int = 0) -> AudioStreamWAV:
	var g := clampi(gen, 0, 3)
	var key := "fork_bomb_blast:%d" % g
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.44 - 0.04 * g
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 510 + g * 7
	var pitch_mul: float = [1.0, 1.15, 1.32, 1.5][g]
	var p_sub := 0.0
	var p_pop := 0.0
	var p_over := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.22 + 0.04 * g)
		p_sub = fmod(p_sub + TAU * ((115.0 * exp(-t * 14.0) + 36.0) * pitch_mul) / rate, TAU)
		p_pop = fmod(p_pop + TAU * (680.0 * pitch_mul * exp(-t * 18.0) + 180.0) / rate, TAU)
		p_over = fmod(p_over + TAU * (1480.0 * pitch_mul) / rate, TAU)
		var sub := sin(p_sub) * exp(-t * (6.5 + 1.4 * g)) * 1.05
		var crack := hp * exp(-t * 190.0) * 0.9
		var pop := tanh((sin(p_pop) * 0.6 + sin(p_over) * 0.25) * 2.2) * exp(-t * 18.0) * 0.65
		var debris := lp * exp(-t * (8.5 + 1.2 * g)) * 0.8
		out[i] = sub + crack + pop + debris
	var stream := _finalize_pcm(out, rate, 0.88, 0.002, 0.015, true, true)
	_cache[key] = stream
	return stream


## rm -rf cannon wind-up: taut 0.60 s rising capacitor/turbine hum + accelerating warning ticks.
static func rm_rf_windup() -> AudioStreamWAV:
	var key := "rm_rf_windup"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.60
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 520
	var p_hum := 0.0
	var p_whine := 0.0
	var p_tick := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.08 + 0.25 * u)
		p_hum = fmod(p_hum + TAU * lerpf(55.0, 185.0, u * u) / rate, TAU)
		p_whine = fmod(p_whine + TAU * lerpf(240.0, 1180.0, u * u) / rate, TAU)
		var tick_rate := lerpf(7.0, 22.0, u)
		p_tick = fmod(p_tick + TAU * tick_rate / rate, TAU)
		var pulse := pow(maxf(sin(p_tick), 0.0), 6.0)
		var hum := tanh((sin(p_hum) * 0.75 + sin(p_whine) * 0.32) * (1.2 + 1.2 * u))
		var rush := lp * 0.45 * u
		var env := smoothstep(0.0, 0.05, u) * (0.35 + 0.65 * u)
		out[i] = (hum * 0.7 + rush + sin(p_whine) * pulse * 0.35) * env
	var stream := _finalize_pcm(out, rate, 0.76, 0.004, 0.012, true, true)
	_cache[key] = stream
	return stream


## rm -rf detonation: cavernous sub-drop crater boom + roaring broadband shockwave + falling metallic debris.
static func rm_rf_blast() -> AudioStreamWAV:
	var key := "rm_rf_blast"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 1.15
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 521
	var p_sub := 0.0
	var p_mid := 0.0
	var p_iron := 0.0
	var lp := 0.0
	var lp2 := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.14)
		lp2 = lerpf(lp2, lp, 0.22)
		p_sub = fmod(p_sub + TAU * (130.0 * exp(-t * 7.5) + 24.0) / rate, TAU)
		p_mid = fmod(p_mid + TAU * (320.0 * exp(-t * 11.0) + 52.0) / rate, TAU)
		p_iron = fmod(p_iron + TAU * 412.0 / rate, TAU)
		var sub := sin(p_sub) * exp(-t * 2.5) * 1.2
		var crack := hp * exp(-t * 120.0) * 1.0
		var shock := tanh((sin(p_mid) * 0.55 + lp * 1.4) * 2.4) * exp(-t * 3.8) * 0.9
		var rumble := lp2 * 1.8 * exp(-t * 2.1)
		var debris := (sin(p_iron) * 0.25 + (n - lp) * (1.0 if rng.randf() < 0.06 else 0.0)) * exp(-t * 4.5) * 0.4
		out[i] = sub + crack + shock + rumble + debris
	var stream := _finalize_pcm(out, rate, 0.90, 0.002, 0.025, true, true)
	_cache[key] = stream
	return stream


## Cron mine planted: magnetic clamp clack + 2-tone arming chirp.
static func cron_plant() -> AudioStreamWAV:
	var key := "cron_plant"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.22
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 530
	var p_thud := 0.0
	var p_tone := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		p_thud = fmod(p_thud + TAU * (160.0 * exp(-t * 40.0) + 75.0) / rate, TAU)
		var clamp_hit := (sin(p_thud) * 0.7 + hp * 0.75) * exp(-t * 75.0)
		var chirp := 0.0
		if t >= 0.055:
			var first := t < 0.13
			var local_t := t - (0.055 if first else 0.13)
			var f := 880.0 if first else 1320.0
			p_tone = fmod(p_tone + TAU * f / rate, TAU)
			var env := minf(local_t / 0.003, 1.0) * exp(-local_t * 24.0)
			if first:
				env *= 1.0 - smoothstep(0.122, 0.13, t)
			chirp = sin(p_tone) * env * 0.55
		out[i] = clamp_hit + chirp
	var stream := _finalize_pcm(out, rate, 0.75, 0.002, 0.010, true, true)
	_cache[key] = stream
	return stream


## Cron mine warning telegraph tick: crisp high-tech countdown ping.
static func cron_tick() -> AudioStreamWAV:
	var key := "cron_tick"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.09
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		p1 = fmod(p1 + TAU * 1760.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 2640.0 / rate, TAU)
		out[i] = (sin(p1) * 0.65 + sin(p2) * 0.35) * exp(-t * 48.0)
	var stream := _finalize_pcm(out, rate, 0.70, 0.002, 0.008, true, true)
	_cache[key] = stream
	return stream


## Cron mine detonation: tight concussive sub slam + bright plasma snap + shrapnel hiss.
static func cron_blast() -> AudioStreamWAV:
	var key := "cron_blast"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.52
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 532
	var p_sub := 0.0
	var p_snap := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.25)
		p_sub = fmod(p_sub + TAU * (120.0 * exp(-t * 14.0) + 34.0) / rate, TAU)
		p_snap = fmod(p_snap + TAU * (1200.0 * exp(-t * 22.0) + 220.0) / rate, TAU)
		var sub := sin(p_sub) * exp(-t * 5.2) * 1.1
		var crack := hp * exp(-t * 180.0) * 0.9
		var plasma := tanh(sin(p_snap) * 2.2) * exp(-t * 16.0) * 0.55
		var tail := lp * exp(-t * 7.5) * 0.75
		out[i] = sub + crack + plasma + tail
	var stream := _finalize_pcm(out, rate, 0.88, 0.002, 0.015, true, true)
	_cache[key] = stream
	return stream


## SIGKILL railgun charge-up: taut 0.35 s ascending electromagnetic coil whine + sub tension.
static func rail_charge() -> AudioStreamWAV:
	var key := "rail_charge"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.35
	var out := _buffer(seconds, rate)
	var p_sub := 0.0
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		p_sub = fmod(p_sub + TAU * lerpf(70.0, 165.0, u) / rate, TAU)
		var f := 380.0 * pow(6.5, u * u)
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 1.5 / rate, TAU)
		var swell := smoothstep(0.0, 0.08, u) * (0.25 + 0.75 * u)
		out[i] = (sin(p_sub) * 0.4 + sin(p1) * 0.55 + sin(p2) * 0.25) * swell
	var stream := _finalize_pcm(out, rate, 0.78, 0.003, 0.010, true, true)
	_cache[key] = stream
	return stream


## grep smart-gun lock-on acquiring tick: quick high-precision optical tracker chirp.
static func grep_lock_tick() -> AudioStreamWAV:
	var key := "grep_lock_tick"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.065
	var out := _buffer(seconds, rate)
	var p := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		p = fmod(p + TAU * lerpf(1500.0, 2250.0, u) / rate, TAU)
		out[i] = sin(p) * exp(-t * 42.0)
	var stream := _finalize_pcm(out, rate, 0.65, 0.002, 0.006, true, true)
	_cache[key] = stream
	return stream


## grep target locked: crisp ascending 2-tone lock-on confirmation chime.
static func grep_locked() -> AudioStreamWAV:
	var key := "grep_locked"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.16
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var first := t < 0.065
		var local_t := t if first else t - 0.065
		var f := 1320.0 if first else 1980.0
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 1.5 / rate, TAU)
		var env := minf(local_t / 0.0025, 1.0) * exp(-local_t * (26.0 if first else 20.0))
		if first:
			env *= 1.0 - smoothstep(0.058, 0.065, t)
		out[i] = (sin(p1) * 0.72 + sin(p2) * 0.28) * env
	var stream := _finalize_pcm(out, rate, 0.78, 0.002, 0.010, true, true)
	_cache[key] = stream
	return stream


## ping sonar emission wave: deep resonant cyber-sonar bloom with shimmering harmonic ring.
static func ping_sonar() -> AudioStreamWAV:
	var key := "ping_sonar"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.65
	var out := _buffer(seconds, rate)
	var p_sub := 0.0
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var f := lerpf(1620.0, 1520.0, u)
		p_sub = fmod(p_sub + TAU * lerpf(180.0, 95.0, u) / rate, TAU)
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 2.0 / rate, TAU)
		p3 = fmod(p3 + TAU * f * 2.756 / rate, TAU)
		var env := smoothstep(0.0, 0.006, t) * exp(-t * 4.5)
		out[i] = (sin(p1) * 0.68 + sin(p2) * 0.2 * exp(-t * 6.0) + sin(p3) * 0.14 * exp(-t * 11.0) + sin(p_sub) * 0.35 * exp(-t * 8.0)) * env
	var stream := _finalize_pcm(out, rate, 0.78, 0.003, 0.015, true, true)
	_cache[key] = stream
	return stream


## ping sonar return echo: bright crystalline radar ping when a daemon is revealed or staggered.
static func ping_echo() -> AudioStreamWAV:
	var key := "ping_echo"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.28
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		p1 = fmod(p1 + TAU * 2093.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 3136.0 / rate, TAU)
		out[i] = (sin(p1) * 0.65 + sin(p2) * 0.35) * exp(-t * 12.0)
	var stream := _finalize_pcm(out, rate, 0.74, 0.002, 0.012, true, true)
	_cache[key] = stream
	return stream


## fork() pellet mid-air split: crisp electric double-snap shimmer.
static func fork_split() -> AudioStreamWAV:
	var key := "fork_split"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.12
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 540
	var p1 := 0.0
	var p2 := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		p1 = fmod(p1 + TAU * 1850.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 2775.0 / rate, TAU)
		var s1 := (sin(p1) * 0.55 + hp * 0.55) * exp(-t * 65.0)
		var t2 := t - 0.022
		var s2 := (sin(p2) * 0.6 + hp * 0.45) * minf(t2 / 0.002, 1.0) * exp(-t2 * 45.0) if t2 >= 0.0 else 0.0
		out[i] = s1 + s2
	var stream := _finalize_pcm(out, rate, 0.72, 0.002, 0.008, true, true)
	_cache[key] = stream
	return stream


# --- Combat feedback & weapon handling SFX (AUD-W4). ---


## Headshot / rail critical hit: razor crystalline ping + tight sub punch + harmonic sparkle.
static func hit_crit() -> AudioStreamWAV:
	var key := "hit_crit"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.17
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 601
	var p_sub := 0.0
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		p_sub = fmod(p_sub + TAU * (190.0 * exp(-t * 35.0) + 75.0) / rate, TAU)
		p1 = fmod(p1 + TAU * 2637.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 3951.0 / rate, TAU)
		p3 = fmod(p3 + TAU * 5274.0 / rate, TAU)
		var punch := sin(p_sub) * exp(-t * 32.0) * 0.65 + hp * exp(-t * 280.0) * 0.55
		var chime := (sin(p1) * 0.65 + sin(p2) * 0.45 + sin(p3) * 0.25) * exp(-t * 17.0)
		out[i] = punch + chime
	var stream := _finalize_pcm(out, rate, 0.86, 0.0015, 0.010, true, true)
	_cache[key] = stream
	return stream


## Frozen shatter impact (chmod 000): glassy crack + sparkling ice-shard cascade.
static func hit_shatter() -> AudioStreamWAV:
	var key := "hit_shatter"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.28
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 602
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		out[i] = hp * exp(-t * 38.0) * 0.85
	for k in 14:
		var from := int(rng.randf_range(0.0, 0.14) * rate)
		var step := TAU * rng.randf_range(2400.0, 6200.0) / rate
		var amp := rng.randf_range(0.2, 0.45)
		var fall := exp(-38.0 / rate)
		var span := mini(int(0.10 * rate), out.size() - from)
		for j in span:
			out[from + j] += sin(step * j) * amp * minf(float(j) / 22.0, 1.0)
			amp *= fall
	var stream := _finalize_pcm(out, rate, 0.86, 0.002, 0.012, true, true)
	_cache[key] = stream
	return stream


## Shot refused (armor shell, sealed daemon, Black ICE deflection): cold metallic ricochet clang.
static func hit_refused() -> AudioStreamWAV:
	var key := "hit_refused"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.16
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 603
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		p1 = fmod(p1 + TAU * (740.0 * (1.0 - 0.18 * t / seconds)) / rate, TAU)
		p2 = fmod(p2 + TAU * 1590.0 / rate, TAU)
		p3 = fmod(p3 + TAU * 2310.0 / rate, TAU)
		var clang := (sin(p1) * 0.55 + sin(p2) * 0.42 + sin(p3) * 0.25) * exp(-t * 24.0)
		var slap := hp * exp(-t * 220.0) * 0.6
		out[i] = clang + slap
	var stream := _finalize_pcm(out, rate, 0.78, 0.0015, 0.010, true, true)
	_cache[key] = stream
	return stream


## Kill confirmation: tight low-mid thump + rewarding ascending fifth cyber chime.
static func kill_confirm() -> AudioStreamWAV:
	var key := "kill_confirm"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.18
	var out := _buffer(seconds, rate)
	var p_sub := 0.0
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		p_sub = fmod(p_sub + TAU * (145.0 * exp(-t * 26.0) + 52.0) / rate, TAU)
		p1 = fmod(p1 + TAU * 880.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 1318.5 / rate, TAU)
		var thump := sin(p_sub) * exp(-t * 20.0) * 0.75
		var n1 := sin(p1) * exp(-t * 22.0) * 0.45
		var t2 := t - 0.032
		var n2 := sin(p2) * minf(t2 / 0.0025, 1.0) * exp(-t2 * 16.0) * 0.65 if t2 >= 0.0 else 0.0
		out[i] = thump + n1 + n2
	var stream := _finalize_pcm(out, rate, 0.84, 0.002, 0.012, true, true)
	_cache[key] = stream
	return stream


## Dry fire: hollow metallic empty-magazine striker click.
static func dry_fire() -> AudioStreamWAV:
	var key := "dry_fire"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.06
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 605
	var p1 := 0.0
	var p2 := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		p1 = fmod(p1 + TAU * 1120.0 / rate, TAU)
		p2 = fmod(p2 + TAU * 2390.0 / rate, TAU)
		out[i] = (hp * 0.7 + sin(p1) * 0.45 + sin(p2) * 0.25) * exp(-t * 125.0)
	var stream := _finalize_pcm(out, rate, 0.68, 0.0015, 0.006, true, true)
	_cache[key] = stream
	return stream


## Reload start: crisp magazine-release latch + eject slide.
static func reload_start() -> AudioStreamWAV:
	var key := "reload_start"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.14
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 606
	var p1 := 0.0
	var p2 := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.3)
		p1 = fmod(p1 + TAU * 980.0 / rate, TAU)
		p2 = fmod(p2 + TAU * lerpf(540.0, 320.0, t / seconds) / rate, TAU)
		var latch := (hp * 0.75 + sin(p1) * 0.5) * exp(-t * 115.0)
		var slide := ((n - lp) * 0.45 + sin(p2) * 0.25) * smoothstep(0.015, 0.04, t) * (1.0 - smoothstep(0.095, seconds, t))
		out[i] = latch + slide
	var stream := _finalize_pcm(out, rate, 0.72, 0.0015, 0.008, true, true)
	_cache[key] = stream
	return stream


## Weapon swap: sleek mechanical draw and lock-ready handling foley.
static func weapon_swap() -> AudioStreamWAV:
	var key := "weapon_swap"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.13
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 607
	var p_lock := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.18 + 0.25 * u)
		var sweep := lp * sin(PI * u) * 0.55
		var t2 := t - 0.068
		var lock := 0.0
		if t2 >= 0.0:
			p_lock = fmod(p_lock + TAU * 1380.0 / rate, TAU)
			lock = (hp * 0.65 + sin(p_lock) * 0.45) * minf(t2 / 0.002, 1.0) * exp(-t2 * 95.0) * 0.75
		out[i] = sweep + lock
	var stream := _finalize_pcm(out, rate, 0.68, 0.002, 0.008, true, true)
	_cache[key] = stream
	return stream


## Weapon jammed by ICE: short harsh electrical stutter buzz.
static func weapon_jammed() -> AudioStreamWAV:
	var key := "weapon_jammed"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.14
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 608
	var p := 0.0
	for i in out.size():
		var t := float(i) / rate
		p = fmod(p + TAU * 145.0 / rate, TAU)
		var pulse := smoothstep(0.0, 0.003, fmod(t, 0.045)) * (1.0 - smoothstep(0.028, 0.033, fmod(t, 0.045)))
		out[i] = (signf(sin(p)) * 0.45 + rng.randf_range(-1.0, 1.0) * 0.35) * pulse * (1.0 - t / seconds * 0.4)
	var stream := _finalize_pcm(out, rate, 0.74, 0.002, 0.008, true, true)
	_cache[key] = stream
	return stream


# --- Movement & player life foley (AUD-W3). ---


## Cyber-floor boot footstep (4 deterministic variants for natural stride alternation).
static func footstep(variant: int = 0) -> AudioStreamWAV:
	var v := posmod(variant, 4)
	var key := "footstep:%d" % v
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.085
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 700 + v * 13
	var pitch: float = [0.94, 1.0, 1.06, 0.98][v]
	var p_heel := 0.0
	var p_grate := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.16)
		p_heel = fmod(p_heel + TAU * ((105.0 * exp(-t * 42.0) + 46.0) * pitch) / rate, TAU)
		p_grate = fmod(p_grate + TAU * (520.0 * pitch) / rate, TAU)
		var heel := sin(p_heel) * exp(-t * 38.0) * 0.85
		var scuff := (lp * 0.55 + hp * 0.35) * exp(-t * 68.0) * 0.55
		var grate := sin(p_grate) * exp(-t * 85.0) * 0.14
		out[i] = heel + scuff + grate
	var stream := _finalize_pcm(out, rate, 0.62, 0.002, 0.008, true, true)
	_cache[key] = stream
	return stream


## Jump whoosh: crisp upward air-servo lift.
static func jump_whoosh() -> AudioStreamWAV:
	var key := "jump_whoosh"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.16
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 710
	var p := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.08 + 0.32 * u)
		p = fmod(p + TAU * lerpf(150.0, 420.0, u) / rate, TAU)
		var env := sin(PI * u)
		out[i] = (lp * 0.85 + sin(p) * 0.25) * env
	var stream := _finalize_pcm(out, rate, 0.60, 0.003, 0.010, true, true)
	_cache[key] = stream
	return stream


## Landing thud: velocity-scaled impact (`strength` in 0.2..2.0, quantized to 0.1 steps for cache reuse).
static func land_thud(strength: float = 1.0) -> AudioStreamWAV:
	var q := roundi(clampf(strength, 0.2, 2.0) * 10.0)
	var key := "land_thud:%d" % q
	if _cache.has(key):
		return _cache[key]
	var s := float(q) * 0.1
	var rate := LOW_RATE
	var seconds := 0.16 + 0.05 * clampf(s, 0.2, 1.5)
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 720 + q
	var p := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.10)
		p = fmod(p + TAU * (36.0 + 68.0 * exp(-t * 24.0)) / rate, TAU)
		var thump := sin(p) * exp(-t * (16.0 - 3.0 * minf(s, 1.5)))
		var slap := lp * exp(-t * 48.0) * 1.4
		out[i] = thump + slap
	var target := clampf(0.38 + 0.30 * s, 0.38, 0.86)
	var stream := _finalize_pcm(out, rate, target, 0.002, 0.012, true, true)
	_cache[key] = stream
	return stream


## Slide friction loop: seamless band-passed cyber-floor whoosh/scrape (`LOOP_FORWARD`) modulated by speed.
static func slide_whoosh() -> AudioStreamWAV:
	var key := "slide_whoosh"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.80
	var count := int(seconds * rate)
	var blend := int(0.12 * rate)
	var samples := PackedFloat32Array()
	samples.resize(count + blend)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 730
	var lp1 := 0.0
	var lp2 := 0.0
	for i in count + blend:
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, n, 0.28)
		lp2 = lerpf(lp2, lp1, 0.12)
		var band := lp1 - lp2
		var shimmer := 0.82 + 0.18 * sin(TAU * t / seconds * 2.0)
		samples[i] = band * shimmer
	var stream := _finalize_loop_pcm(samples, count, blend, rate, 0.65, true)
	_cache[key] = stream
	return stream


## Player hurt: visceral body-hit low impact + brief digital shield-static crack.
static func player_hurt() -> AudioStreamWAV:
	var key := "player_hurt"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.22
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 740
	var p_sub := 0.0
	var p_grit := 0.0
	var lp := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		lp = lerpf(lp, n, 0.24)
		p_sub = fmod(p_sub + TAU * (105.0 * exp(-t * 18.0) + 38.0) / rate, TAU)
		p_grit = fmod(p_grit + TAU * 195.0 / rate, TAU)
		var body := sin(p_sub) * exp(-t * 13.0) * 1.1
		var crack := (hp * 0.65 + signf(sin(p_grit)) * 0.22) * exp(-t * 45.0)
		var thud := lp * exp(-t * 24.0) * 0.6
		out[i] = body + crack + thud
	var stream := _finalize_pcm(out, rate, 0.86, 0.002, 0.012, true, true)
	_cache[key] = stream
	return stream


## Low-health heartbeat pulse: seamless looping muffled lub-dub (`LOOP_FORWARD`, 0.95 s cycle, silent seam).
static func low_health_pulse() -> AudioStreamWAV:
	var key := "low_health_pulse"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.95
	var count := int(seconds * rate)
	var out := PackedFloat32Array()
	out.resize(count)
	var p1 := 0.0
	var p2 := 0.0
	for i in count:
		var t := float(i) / rate
		var v := 0.0
		# Lub at t = 0.04 s
		var t1 := t - 0.04
		if t1 >= 0.0 and t1 < 0.26:
			p1 = fmod(p1 + TAU * (44.0 + 26.0 * exp(-t1 * 18.0)) / rate, TAU)
			v += sin(p1) * minf(t1 / 0.008, 1.0) * exp(-t1 * 13.0) * (1.0 - smoothstep(0.22, 0.26, t1)) * 0.95
		# Dub at t = 0.28 s
		var t2 := t - 0.28
		if t2 >= 0.0 and t2 < 0.24:
			p2 = fmod(p2 + TAU * (52.0 + 22.0 * exp(-t2 * 20.0)) / rate, TAU)
			v += sin(p2) * minf(t2 / 0.008, 1.0) * exp(-t2 * 16.0) * (1.0 - smoothstep(0.20, 0.24, t2)) * 0.68
		out[i] = v
	var stream := _finalize_pcm(out, rate, 0.76, 0.005, 0.015, true, true)
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = count
	_cache[key] = stream
	return stream


## Black ICE flatline: visceral derezz crash dropping into a chilling 1000 Hz flatline monitor tone.
static func player_flatline() -> AudioStreamWAV:
	var key := "player_flatline"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 1.80
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 750
	var p_drop := 0.0
	var p_line := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.22)
		p_drop = fmod(p_drop + TAU * (190.0 * exp(-t * 5.0) + 28.0) / rate, TAU)
		p_line = fmod(p_line + TAU * 1000.0 / rate, TAU)
		var crash := (sin(p_drop) * 0.9 + lp * 0.7) * exp(-t * 5.5)
		var line_env := smoothstep(0.14, 0.22, t) * (1.0 - smoothstep(1.45, seconds, t))
		var tone := (sin(p_line) * 0.52 + sin(p_line * 2.0) * 0.05) * line_env
		out[i] = crash + tone
	var stream := _finalize_pcm(out, rate, 0.82, 0.003, 0.025, true, true)
	_cache[key] = stream
	return stream


## Player death: descending derezz power-down crash.
static func player_death() -> AudioStreamWAV:
	var key := "player_death"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.75
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 751
	var p := 0.0
	var p_sub := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.35 * (1.0 - u * 0.6))
		p = fmod(p + TAU * (520.0 * pow(0.12, u)) / rate, TAU)
		p_sub = fmod(p_sub + TAU * (95.0 * pow(0.35, u)) / rate, TAU)
		var body := tanh((sin(p) * 0.55 + sin(p_sub) * 0.75) * 1.8) * pow(1.0 - u, 1.2)
		var static_crunch := floorf(lp * 5.0) / 5.0 * 0.55 * (1.0 - u)
		out[i] = body + static_crunch
	var stream := _finalize_pcm(out, rate, 0.86, 0.003, 0.020, true, true)
	_cache[key] = stream
	return stream


## Player respawn: ascending cyber phase-in chime.
static func player_respawn() -> AudioStreamWAV:
	var key := "player_respawn"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.36
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var f := lerpf(330.0, 880.0, smoothstep(0.0, 0.7, u))
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 1.5 / rate, TAU)
		var env := smoothstep(0.0, 0.05, u) * (1.0 - smoothstep(0.65, 1.0, u))
		out[i] = (sin(p1) * 0.65 + sin(p2) * 0.35) * env
	var stream := _finalize_pcm(out, rate, 0.76, 0.003, 0.015, true, true)
	_cache[key] = stream
	return stream


# --- Abilities, UI & campaign cues (AUD-W5). ---


## SIGSTOP bullet-time enter: deep downward tape-stop bass dive + time-freeze shimmer.
static func sigstop_in() -> AudioStreamWAV:
	var key := "sigstop_in"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.42
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 801
	var p_dive := 0.0
	var p_shim := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.35 * (1.0 - u * 0.85))
		var f_dive := 240.0 * pow(0.14, pow(u, 0.75))
		var f_shim := 1680.0 * pow(0.22, u)
		p_dive = fmod(p_dive + TAU * f_dive / rate, TAU)
		p_shim = fmod(p_shim + TAU * f_shim / rate, TAU)
		var env := smoothstep(0.0, 0.03, u) * (1.0 - smoothstep(0.75, 1.0, u))
		out[i] = (tanh(sin(p_dive) * 1.8) * 0.85 + sin(p_shim) * 0.25 * (1.0 - u) + lp * 0.35 * (1.0 - u)) * env
	var stream := _finalize_pcm(out, rate, 0.86, 0.003, 0.018, true, true)
	_cache[key] = stream
	return stream


## SIGCONT bullet-time exit: crisp upward elastic tape-snap-back + kinetic release punch.
static func sigstop_out() -> AudioStreamWAV:
	var key := "sigstop_out"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.30
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 802
	var p_rise := 0.0
	var p_snap := 0.0
	var hp_prev := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		var hp := n - hp_prev
		hp_prev = n
		var f_rise := 48.0 * pow(7.5, u * u)
		p_rise = fmod(p_rise + TAU * f_rise / rate, TAU)
		p_snap = fmod(p_snap + TAU * (f_rise * 2.0) / rate, TAU)
		var swell := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.78, 1.0, u))
		var snap_t := t - 0.21
		var snap := (hp * 0.65 + sin(p_snap) * 0.45) * minf(snap_t / 0.002, 1.0) * exp(-snap_t * 55.0) if snap_t >= 0.0 else 0.0
		out[i] = (sin(p_rise) * 0.72 + sin(p_snap) * 0.25) * swell + snap * 0.75
	var stream := _finalize_pcm(out, rate, 0.84, 0.003, 0.014, true, true)
	_cache[key] = stream
	return stream


## sudo root# activate: aggressive red-shift privilege sub-surge + power chord harmonic bite.
static func sudo_activate() -> AudioStreamWAV:
	var key := "sudo_activate"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.55
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 810
	var p_sub := 0.0
	var p_root := 0.0
	var p_fifth := 0.0
	var p_oct := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.25)
		p_sub = fmod(p_sub + TAU * (110.0 * exp(-t * 9.0) + 41.2) / rate, TAU)
		var f := lerpf(82.4, 164.8, smoothstep(0.0, 0.22, u))
		p_root = fmod(p_root + TAU * f / rate, TAU)
		p_fifth = fmod(p_fifth + TAU * f * 1.5 / rate, TAU)
		p_oct = fmod(p_oct + TAU * f * 2.0 / rate, TAU)
		var surge := sin(p_sub) * exp(-t * 3.8) * 1.0
		var chord := tanh((sin(p_root) * 0.6 + sin(p_fifth) * 0.45 + sin(p_oct) * 0.3) * 2.6) * smoothstep(0.0, 0.04, t) * exp(-t * 4.2) * 0.8
		var grit := lp * exp(-t * 14.0) * 0.5
		out[i] = surge + chord + grit
	var stream := _finalize_pcm(out, rate, 0.88, 0.002, 0.018, true, true)
	_cache[key] = stream
	return stream


## sudo charge earned: crisp ascending 2-note privilege-escalation chime.
static func sudo_charge() -> AudioStreamWAV:
	var key := "sudo_charge"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.22
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var first := t < 0.08
		var local_t := t if first else t - 0.08
		var f := 587.33 if first else 880.0
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 1.5 / rate, TAU)
		var env := minf(local_t / 0.003, 1.0) * exp(-local_t * (18.0 if first else 14.0))
		if first:
			env *= 1.0 - smoothstep(0.072, 0.08, t)
		out[i] = (sin(p1) * 0.72 + sin(p2) * 0.28) * env
	var stream := _finalize_pcm(out, rate, 0.76, 0.002, 0.012, true, true)
	_cache[key] = stream
	return stream


## sudo root# expired: gentle downward power-down drop.
static func sudo_expire() -> AudioStreamWAV:
	var key := "sudo_expire"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.32
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var f := lerpf(440.0, 146.8, u)
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 0.5 / rate, TAU)
		out[i] = (sin(p1) * 0.55 + sin(p2) * 0.45) * (1.0 - u)
	var stream := _finalize_pcm(out, rate, 0.72, 0.003, 0.015, true, true)
	_cache[key] = stream
	return stream


## Code Rain Vision on: quick digital-visor scan-in shimmer.
static func vision_on() -> AudioStreamWAV:
	var key := "vision_on"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.24
	var out := _buffer(seconds, rate)
	var rng := RandomNumberGenerator.new()
	rng.seed = NOISE_SEED + 820
	var p1 := 0.0
	var p2 := 0.0
	var lp := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var n := rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, n, 0.3)
		var f := lerpf(620.0, 2480.0, pow(u, 0.7))
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 1.25 / rate, TAU)
		var env := smoothstep(0.0, 0.06, u) * (1.0 - smoothstep(0.68, 1.0, u))
		out[i] = (sin(p1) * 0.5 + sin(p2) * 0.3 + (n - lp) * 0.25) * env
	var stream := _finalize_pcm(out, rate, 0.74, 0.003, 0.012, true, true)
	_cache[key] = stream
	return stream


## Code Rain Vision off: crisp downward visor power-down sweep.
static func vision_off() -> AudioStreamWAV:
	var key := "vision_off"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.18
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var f := lerpf(1850.0, 460.0, u)
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 0.75 / rate, TAU)
		out[i] = (sin(p1) * 0.6 + sin(p2) * 0.35) * (1.0 - u)
	var stream := _finalize_pcm(out, rate, 0.68, 0.002, 0.012, true, true)
	_cache[key] = stream
	return stream


## Rail ult ready ("kill -9 READY"): unmistakable rising harmonic power ping + neon ring.
static func ult_ready() -> AudioStreamWAV:
	var key := "ult_ready"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.48
	var out := _buffer(seconds, rate)
	var p_sub := 0.0
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	for i in out.size():
		var t := float(i) / rate
		var u := t / seconds
		var f := lerpf(659.25, 1318.5, smoothstep(0.0, 0.28, u))
		p_sub = fmod(p_sub + TAU * 164.81 / rate, TAU)
		p1 = fmod(p1 + TAU * f / rate, TAU)
		p2 = fmod(p2 + TAU * f * 1.5 / rate, TAU)
		p3 = fmod(p3 + TAU * f * 2.0 / rate, TAU)
		var env := smoothstep(0.0, 0.025, t) * exp(-maxf(t - 0.10, 0.0) * 6.0)
		out[i] = (sin(p1) * 0.58 + sin(p2) * 0.32 + sin(p3) * 0.22 + sin(p_sub) * 0.35 * exp(-t * 7.0)) * env
	var stream := _finalize_pcm(out, rate, 0.84, 0.003, 0.018, true, true)
	_cache[key] = stream
	return stream


## Unlock fanfare (skin, mod, weapon handoff): celebratory 3-note neon synth arpeggio (E5 -> B5 -> E6).
static func unlock_fanfare() -> AudioStreamWAV:
	var key := "unlock_fanfare"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.68
	var out := _buffer(seconds, rate)
	var p1 := 0.0
	var p2 := 0.0
	var p3 := 0.0
	var notes := [659.25, 987.77, 1318.51]
	var starts := [0.0, 0.11, 0.22]
	for i in out.size():
		var t := float(i) / rate
		var v := 0.0
		p1 = fmod(p1 + TAU * float(notes[0]) / rate, TAU)
		p2 = fmod(p2 + TAU * float(notes[1]) / rate, TAU)
		p3 = fmod(p3 + TAU * float(notes[2]) / rate, TAU)
		for k in 3:
			var local_t := t - float(starts[k])
			if local_t >= 0.0:
				var osc := sin(p1) if k == 0 else (sin(p2) if k == 1 else sin(p3))
				var env := minf(local_t / 0.004, 1.0) * exp(-local_t * (9.0 if k < 2 else 5.2))
				v += osc * env * (0.45 if k < 2 else 0.62)
		out[i] = v
	var stream := _finalize_pcm(out, rate, 0.82, 0.003, 0.020, true, true)
	_cache[key] = stream
	return stream


## UI micro-click: ultra-clean subtle tactile tick for buttons, tabs, toggles, and sliders (< 30 ms).
static func ui_click() -> AudioStreamWAV:
	var key := "ui_click"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.028
	var out := _buffer(seconds, rate)
	var p := 0.0
	for i in out.size():
		var t := float(i) / rate
		p = fmod(p + TAU * 1950.0 / rate, TAU)
		out[i] = sin(p) * exp(-t * 165.0)
	var stream := _finalize_pcm(out, rate, 0.52, 0.0015, 0.005, true, true)
	_cache[key] = stream
	return stream


## UI confirm: crisp 2-step positive confirmation chirp.
static func ui_confirm() -> AudioStreamWAV:
	var key := "ui_confirm"
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var seconds := 0.095
	var out := _buffer(seconds, rate)
	var p := 0.0
	for i in out.size():
		var t := float(i) / rate
		var first := t < 0.04
		var local_t := t if first else t - 0.04
		var f := 1046.5 if first else 1567.98
		p = fmod(p + TAU * f / rate, TAU)
		var env := minf(local_t / 0.002, 1.0) * exp(-local_t * 36.0)
		if first:
			env *= 1.0 - smoothstep(0.035, 0.04, t)
		out[i] = sin(p) * env
	var stream := _finalize_pcm(out, rate, 0.62, 0.0015, 0.008, true, true)
	_cache[key] = stream
	return stream


## Campaign mission cue by kind: "objective", "complete", "fail", "stage", or "alert".
static func campaign_cue(kind: String = "objective") -> AudioStreamWAV:
	var k := kind if ["objective", "complete", "fail", "stage", "alert"].has(kind) else "objective"
	var key := "campaign_cue:" + k
	if _cache.has(key):
		return _cache[key]
	var rate := LOW_RATE
	var out: PackedFloat32Array
	var target := 0.80
	match k:
		"complete":
			# Triumphant 4-note E-minor-to-octave resolution fanfare.
			out = _buffer(0.85, rate)
			var freqs := [329.63, 493.88, 659.25, 987.77]
			var starts := [0.0, 0.12, 0.24, 0.36]
			var ph := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
			for i in out.size():
				var t := float(i) / rate
				var v := 0.0
				for idx in 4:
					ph[idx] = fmod(ph[idx] + TAU * float(freqs[idx]) / rate, TAU)
					var lt := t - float(starts[idx])
					if lt >= 0.0:
						v += sin(ph[idx]) * minf(lt / 0.004, 1.0) * exp(-lt * (7.0 if idx < 3 else 4.2)) * 0.42
				out[i] = v
			target = 0.84
		"fail":
			# Somber descending tritone drop.
			out = _buffer(0.75, rate)
			var p1 := 0.0
			var p2 := 0.0
			for i in out.size():
				var t := float(i) / rate
				var u := t / 0.75
				var f := lerpf(329.63, 155.56, u)
				p1 = fmod(p1 + TAU * f / rate, TAU)
				p2 = fmod(p2 + TAU * f * 0.5 / rate, TAU)
				out[i] = (sin(p1) * 0.55 + sin(p2) * 0.45) * (1.0 - u)
			target = 0.80
		"stage":
			# Crisp mid-mission stage shift double pulse.
			out = _buffer(0.32, rate)
			var p1 := 0.0
			var p2 := 0.0
			for i in out.size():
				var t := float(i) / rate
				var first := t < 0.11
				var lt := t if first else t - 0.11
				var f := 493.88 if first else 659.25
				p1 = fmod(p1 + TAU * f / rate, TAU)
				p2 = fmod(p2 + TAU * f * 2.0 / rate, TAU)
				var env := minf(lt / 0.003, 1.0) * exp(-lt * 14.0)
				if first:
					env *= 1.0 - smoothstep(0.10, 0.11, t)
				out[i] = (sin(p1) * 0.7 + sin(p2) * 0.25) * env
			target = 0.78
		"alert":
			# Urgent double cyber-warning ping.
			out = _buffer(0.36, rate)
			var p := 0.0
			for i in out.size():
				var t := float(i) / rate
				var first := t < 0.16
				var lt := t if first else t - 0.16
				p = fmod(p + TAU * 1174.66 / rate, TAU)
				var env := minf(lt / 0.003, 1.0) * exp(-lt * 18.0)
				if first:
					env *= 1.0 - smoothstep(0.145, 0.16, t)
				out[i] = (sin(p) * 0.72 + signf(sin(p)) * 0.14) * env
			target = 0.82
		_:
			# "objective": clean 2-note terminal directive ping.
			out = _buffer(0.28, rate)
			var p1 := 0.0
			var p2 := 0.0
			for i in out.size():
				var t := float(i) / rate
				var first := t < 0.09
				var lt := t if first else t - 0.09
				var f := 659.25 if first else 987.77
				p1 = fmod(p1 + TAU * f / rate, TAU)
				p2 = fmod(p2 + TAU * f * 1.5 / rate, TAU)
				var env := minf(lt / 0.003, 1.0) * exp(-lt * (18.0 if first else 12.0))
				if first:
					env *= 1.0 - smoothstep(0.082, 0.09, t)
				out[i] = (sin(p1) * 0.72 + sin(p2) * 0.28) * env
			target = 0.76
	var stream := _finalize_pcm(out, rate, target, 0.003, 0.015, true, true)
	_cache[key] = stream
	return stream
