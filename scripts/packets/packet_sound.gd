class_name PacketSound
extends RefCounted
## The packet tracer's sounds (W5), made in code once each and kept (no recorded or downloaded audio): boarding (a
## handshake's two chirps, SYN and ACK), a burst (a rising rush), landing (a thump and a click), a hop traced (three
## rising pings), a route coming up (a dial chirp), a refused port (a low buzz), intercepted (static over a low drone), a
## packet lost (a falling whistle into static), retransmitted (a reversed chirp and a zap), misrouted by a stale route (two
## detuned tones falling), a flood (a burst of clicks), the trace complete (an arpeggio).

const RATE := 22050
const LENGTHS := {"board": 0.28, "burst": 0.45, "land": 0.2, "hop": 0.42, "syn": 0.4, "refused": 0.22, "intercepted": 0.55, "lost": 0.95, "retransmit": 0.38, "stale": 0.55, "flood": 0.6, "done": 1.0}

static var _sounds := {}


static func of(id: String) -> AudioStreamWAV:
	if _sounds.has(id):
		return _sounds[id]
	var seconds: float = LENGTHS.get(id, 0.1)
	var count := maxi(int(seconds * RATE), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("packet:" + id)
	var ph := 0.0
	var ph2 := 0.0
	var mean := 0.0
	var peak := 0.0001
	for i in count:
		var s := float(i) / RATE
		var u := s / seconds
		var v := 0.0
		match id:
			"board":
				var f := 1200.0 if s < 0.12 else 1800.0
				ph += TAU * f / RATE
				var gate := 0.0
				if s < 0.105:
					gate = smoothstep(0.0, 0.004, s) * (1.0 - smoothstep(0.095, 0.105, s))
				elif s >= 0.14 and s < 0.26:
					gate = smoothstep(0.14, 0.144, s) * (1.0 - smoothstep(0.245, 0.26, s))
				v = sin(ph) * 0.35 * gate * (1.0 - u * 0.45)
			"burst":
				var f := lerpf(200.0, 1400.0, u)
				ph += TAU * f / RATE
				v = (rng.randf_range(-1.0, 1.0) * 0.4 + sin(ph) * 0.15) * sin(PI * u)
			"land":
				ph += TAU * lerpf(140.0, 50.0, u) / RATE
				v = sin(ph) * exp(-s * 18.0) * 0.8 + rng.randf_range(-1.0, 1.0) * exp(-s * 160.0) * 0.5
			"hop":
				var k := floori(s / 0.12)
				if k < 3:
					var note_t := s - float(k) * 0.12
					var f := 880.0 * pow(1.26, k)
					ph += TAU * f / RATE
					var env := minf(note_t / 0.003, 1.0) * exp(-note_t * 30.0) * (1.0 - smoothstep(0.112, 0.12, note_t))
					v = sin(ph) * 0.3 * env
			"syn":
				var f := lerpf(600.0, 2200.0, u * u)
				ph += TAU * f / RATE
				v = sin(ph) * 0.22 * sin(PI * u)
			"refused":
				ph += TAU * 110.0 / RATE
				v = signf(sin(ph)) * 0.18 * (1.0 - u)
			"intercepted":
				ph += TAU * 70.0 / RATE
				v = (rng.randf_range(-1.0, 1.0) * 0.35 * (0.5 + 0.5 * sin(s * 60.0)) + sin(ph) * 0.4) * (1.0 - u)
			"lost":
				var f := lerpf(1600.0, 120.0, pow(u, 0.6))
				ph += TAU * f / RATE
				v = sin(ph) * 0.35 * (1.0 - u) + rng.randf_range(-1.0, 1.0) * 0.25 * smoothstep(0.3, 1.0, u) * (1.0 - u)
			"retransmit":
				var f := lerpf(2000.0, 500.0, 1.0 - u)
				ph += TAU * f / RATE
				var snap := 0.0
				var snap_t := s - 0.3
				if snap_t >= 0.0:
					snap = rng.randf_range(-1.0, 1.0) * minf(snap_t / 0.002, 1.0) * exp(-snap_t * 60.0) * 0.6
				v = sin(ph) * 0.3 * sin(PI * u) + snap
			"stale":
				ph += TAU * lerpf(520.0, 300.0, u) / RATE
				ph2 += TAU * lerpf(540.0, 310.0, u) / RATE
				v = (sin(ph) + sin(ph2)) * 0.18 * (1.0 - u)
			"flood":
				var tick := fmod(s, 0.025)
				v = rng.randf_range(-1.0, 1.0) * minf(tick / 0.0015, 1.0) * exp(-tick * 400.0) * 0.6 * (1.0 - u)
			"done":
				var k := mini(floori(s / 0.16), 4)
				var note_t := s - float(k) * 0.16
				var f: float = 523.25 * float([1.0, 1.26, 1.5, 2.0, 2.52][k])
				ph += TAU * f / RATE
				var env := minf(note_t / 0.004, 1.0) * exp(-note_t * (4.0 if k < 4 else 5.5))
				if k < 4:
					env *= 1.0 - smoothstep(0.15, 0.16, note_t)
				v = sin(ph) * 0.28 * env * (1.0 - u * 0.4)
			_:
				ph += TAU * 1320.0 / RATE
				v = sin(ph) * exp(-s * 60.0) * 0.35
		samples[i] = v
		mean += v
		peak = maxf(peak, absf(v))
	mean /= float(count)
	var scale := minf(0.85, 0.90 / maxf(peak + absf(mean), 0.001))
	var data := PackedByteArray()
	data.resize(count * 2)
	var atk := 0.002 if seconds <= 0.12 else 0.003
	var rel := 0.008 if seconds <= 0.12 else 0.015
	for i in count:
		var s := float(i) / RATE
		var edge := minf(s / atk, 1.0) * (1.0 - smoothstep(seconds - rel, seconds, s))
		var v := (samples[i] - mean) * edge * scale
		data.encode_s16(i * 2, int(clampf(v, -0.92, 0.92) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	_sounds[id] = stream
	return stream
