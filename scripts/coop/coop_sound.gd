class_name CoopSound
extends RefCounted
## Split-screen co-op's sounds (W6), made in code once each and kept (no recorded or downloaded audio): a tile resized (a
## quick swish that rises when it grows and falls when it shrinks, a click as it lands), the split flipped (two swishes
## crossing), a wave forking in (a low rising chord with ticks), a wave cleared (a bright two-note chime), a player downed
## (a falling tone into a stopped hum: a job suspended), a revive's progress (a soft tick), revived (a rising arpeggio:
## the job continued), a player out (a crackling fall), the boss (a deep pulse), wiped (a long falling drone), the run's
## results (an arpeggio).

const RATE := 22050
const LENGTHS := {"grow": 0.24, "shrink": 0.24, "flip": 0.42, "wave": 0.9, "clear": 0.6, "down": 0.9, "tick": 0.06, "revived": 0.7, "out": 0.8, "boss": 1.2, "wiped": 1.6, "results": 1.0}

static var _sounds := {}


static func of(id: String) -> AudioStreamWAV:
	if _sounds.has(id):
		return _sounds[id]
	var seconds: float = LENGTHS.get(id, 0.1)
	var count := maxi(int(seconds * RATE), 1)
	var samples := PackedFloat32Array()
	samples.resize(count)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("coop:" + id)
	var ph := 0.0
	var ph2 := 0.0
	var ph3 := 0.0
	var mean := 0.0
	for i in count:
		var s := float(i) / RATE
		var u := s / seconds
		var v := 0.0
		match id:
			"grow", "shrink":
				var up := id == "grow"
				var f := lerpf(300.0, 900.0, u if up else 1.0 - u)
				ph += TAU * f / RATE
				var swish := rng.randf_range(-1.0, 1.0) * 0.22 * sin(PI * minf(u * 1.25, 1.0))
				var click := 0.0
				var click_t := s - seconds * 0.8
				if click_t >= 0.0:
					click = sin(TAU * 2400.0 * click_t) * minf(click_t / 0.002, 1.0) * exp(-click_t * 90.0) * 0.35
				v = swish + sin(ph) * 0.12 * sin(PI * u) + click
			"flip":
				ph += TAU * lerpf(250.0, 1100.0, u) / RATE
				ph2 += TAU * lerpf(1100.0, 250.0, u) / RATE
				v = (sin(ph) + sin(ph2)) * 0.12 * sin(PI * u) + rng.randf_range(-1.0, 1.0) * 0.12 * sin(PI * u)
			"wave":
				ph += TAU * lerpf(70.0, 110.0, u) / RATE
				ph2 += TAU * lerpf(105.0, 165.0, u) / RATE
				ph3 += TAU * lerpf(140.0, 220.0, u) / RATE
				var tick_t := fmod(s, 0.11)
				var tick := rng.randf_range(-1.0, 1.0) * minf(tick_t / 0.002, 1.0) * exp(-tick_t * 80.0) * 0.25
				var body_env := minf(u * 4.0, 1.0) * (1.0 - u * 0.4) * (1.0 - smoothstep(seconds - 0.04, seconds, s))
				v = (sin(ph) + sin(ph2) * 0.7 + sin(ph3) * 0.5) * 0.2 * body_env + tick * (1.0 - smoothstep(seconds - 0.02, seconds, s))
			"clear":
				var first := s < 0.16
				var note_t := s if first else s - 0.16
				var f := 880.0 if first else 1320.0
				ph += TAU * f / RATE
				var env := minf(note_t / 0.004, 1.0) * exp(-note_t * 6.0)
				if first:
					env *= 1.0 - smoothstep(0.15, 0.16, s)
				v = sin(ph) * 0.3 * env
			"down":
				var f := lerpf(700.0, 90.0, pow(u, 0.5))
				ph += TAU * f / RATE
				ph2 += TAU * 60.0 / RATE
				v = sin(ph) * 0.32 * (1.0 - u) + signf(sin(ph2)) * 0.1 * smoothstep(0.4, 0.6, u) * (1.0 - u)
			"tick":
				v = sin(TAU * 1600.0 * s) * exp(-s * 70.0) * 0.25
			"revived":
				var k := mini(floori(s / 0.11), 4)
				var note_t := s - float(k) * 0.11
				var f: float = 392.0 * float([1.0, 1.26, 1.5, 2.0, 2.52][k])
				ph += TAU * f / RATE
				var env := minf(note_t / 0.004, 1.0) * exp(-note_t * (5.0 if k < 4 else 6.5))
				if k < 4:
					env *= 1.0 - smoothstep(0.102, 0.11, note_t)
				v = sin(ph) * 0.3 * env * (1.0 - u * 0.35)
			"out":
				var f := lerpf(500.0, 40.0, u)
				ph += TAU * f / RATE
				v = sin(ph) * 0.25 * (1.0 - u) + rng.randf_range(-1.0, 1.0) * 0.3 * (1.0 - u) * (0.5 + 0.5 * sin(s * 90.0))
			"boss":
				ph += TAU * 48.0 / RATE
				v = sin(ph) * 0.5 * (0.5 + 0.5 * sin(TAU * 2.5 * s)) * minf(u * 5.0, 1.0) * (1.0 - u)
			"wiped":
				ph += TAU * lerpf(220.0, 40.0, u) / RATE
				ph2 += TAU * lerpf(226.0, 41.0, u) / RATE
				v = (sin(ph) + sin(ph2)) * 0.2 * (1.0 - u)
			"results":
				var k := mini(floori(s / 0.16), 4)
				var note_t := s - float(k) * 0.16
				var f: float = 440.0 * float([1.0, 1.19, 1.5, 1.78, 2.0][k])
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
	mean /= float(count)
	var data := PackedByteArray()
	data.resize(count * 2)
	var atk := 0.002 if seconds <= 0.12 else 0.004
	var rel := 0.008 if seconds <= 0.12 else 0.015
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
