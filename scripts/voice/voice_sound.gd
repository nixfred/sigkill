class_name VoiceSound
extends RefCounted
## Voice commands' sounds (W7), made in code once each and kept (no recorded or downloaded audio): a command heard (a
## quick rising two-note blip, a modem's handshake in miniature), the feed found (three soft rising ticks) and lost (a
## falling tick), and your AI's cover drone: deployed (a rising whirr with a click as its ring locks open), locking on (a
## short high tick), firing (a bright snap over a low thump), and leaving (a falling whirr).

const RATE := 22050
const LENGTHS := {"heard": 0.26, "found": 0.36, "lost": 0.3, "deploy": 0.62, "lock": 0.07, "shot": 0.2, "leave": 0.55}

static var _sounds := {}


static func of(id: String) -> AudioStreamWAV:
	if _sounds.has(id):
		return _sounds[id]
	var seconds: float = LENGTHS.get(id, 0.1)
	var count := maxi(int(seconds * RATE), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("voice:" + id)
	var ph := 0.0
	var ph2 := 0.0
	var mean := 0.0
	for i in count:
		var s := float(i) / RATE
		var u := s / seconds
		var v := 0.0
		match id:
			"heard":
				var first := s < 0.09
				var note_t := s if first else s - 0.09
				var f := 660.0 if first else 990.0
				ph += TAU * f / RATE
				ph2 += TAU * f * 2.01 / RATE
				var env := minf(note_t / 0.003, 1.0) * exp(-note_t * 14.0)
				if first:
					env *= 1.0 - smoothstep(0.083, 0.09, s)
				v = (sin(ph) * 0.26 + sin(ph2) * 0.07) * env
			"found":
				var k := mini(floori(s / 0.12), 2)
				var note_t := s - float(k) * 0.12
				var f: float = 523.0 * float([1.0, 1.26, 1.5][k])
				ph += TAU * f / RATE
				var env := minf(note_t / 0.003, 1.0) * exp(-note_t * 22.0)
				if k < 2:
					env *= 1.0 - smoothstep(0.112, 0.12, note_t)
				v = sin(ph) * 0.18 * env
			"lost":
				ph += TAU * lerpf(700.0, 260.0, u) / RATE
				v = sin(ph) * 0.18 * (1.0 - u)
			"deploy":
				ph += TAU * lerpf(180.0, 1250.0, pow(u, 0.7)) / RATE
				ph2 += TAU * 37.0 / RATE
				var whirr := sin(ph) * 0.2 * (0.6 + 0.4 * sin(ph2 * 6.0)) * minf(u * 6.0, 1.0)
				var click := 0.0
				var click_t := s - seconds * 0.82
				if click_t >= 0.0:
					click = sin(TAU * 3200.0 * click_t) * minf(click_t / 0.002, 1.0) * exp(-click_t * 120.0) * 0.4
				v = whirr * (1.0 - smoothstep(0.75, 0.9, u)) + click + rng.randf_range(-1.0, 1.0) * 0.05 * (1.0 - u)
			"lock":
				v = sin(TAU * 2600.0 * s) * exp(-s * 55.0) * 0.22
			"shot":
				ph += TAU * lerpf(2100.0, 600.0, u) / RATE
				ph2 += TAU * lerpf(120.0, 55.0, u) / RATE
				v = sin(ph) * 0.25 * exp(-s * 26.0) + sin(ph2) * 0.35 * exp(-s * 16.0) + rng.randf_range(-1.0, 1.0) * 0.12 * exp(-s * 40.0)
			"leave":
				ph += TAU * lerpf(1100.0, 140.0, u) / RATE
				v = sin(ph) * 0.18 * (1.0 - u) * minf(u * 8.0, 1.0)
			_:
				ph += TAU * 1320.0 / RATE
				v = sin(ph) * exp(-s * 60.0) * 0.3
		samples[i] = v
		mean += v
	mean /= float(count)
	var data := PackedByteArray()
	data.resize(count * 2)
	var atk := 0.002 if seconds <= 0.12 else 0.003
	var rel := 0.008 if seconds <= 0.12 else 0.014
	for i in count:
		var s := float(i) / RATE
		var edge := minf(s / atk, 1.0) * (1.0 - smoothstep(seconds - rel, seconds, s))
		var v := (samples[i] - mean) * edge * 0.85
		data.encode_s16(i * 2, int(clampf(v, -0.92, 0.92) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = data
	_sounds[id] = stream
	return stream
