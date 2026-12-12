class_name CoopTileHud
extends Control
## One co-op tile's HUD (W6, scripts/coop/coop_hunt.gd), drawn over its picture in its player's colour: the crosshair (its
## gap the tile's steadiness: tighter in a smaller tile), a hit's tick on it; the health bar (segments, bottom left); the
## weapon and its ammo (bottom right); the tile's trade (top right: the view in degrees across and down, the aim's speed,
## the spread); the player's kills and downs (top left); and the moments: downed (the job stopped, bleeding out, the
## partner told where to stand), out (back at the wave's end), and the partner down (a marker over them, through walls,
## with the distance, and the revive's progress while standing close). Made in code; it reads the mode and the player.

const Palette = preload("res://scripts/palette.gd")
const WeaponDefScript = preload("res://scripts/weapons/weapon_def.gd")
const GrepLock = preload("res://scripts/weapons/grep_lock.gd")

var mode: CoopHunt = null
var seat := 1
var _hit := 0.0
var _refused := 0.0
var _clock := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var p = _me()
	if p != null:
		if p.has_signal("shot_fired"):
			p.shot_fired.connect(_on_shot)
		if p.has_signal("shot_refused"):
			p.shot_refused.connect(_on_refused)


func _on_shot(hit: bool) -> void:
	if hit:
		_hit = 0.22
		_refused = 0.0


func _on_refused() -> void:
	_refused = 0.24
	_hit = 0.0


func _me():
	if mode == null or not is_instance_valid(mode):
		return null
	return mode.player if seat == 1 else mode.player2


func _process(delta: float) -> void:
	_clock += delta
	_hit = maxf(_hit - delta, 0.0)
	_refused = maxf(_refused - delta, 0.0)
	queue_redraw()


func _k() -> float:
	return clampf(minf(size.y / 620.0, size.x / 560.0), 0.55, 1.25)


## The tile's trade as shown: {"view": "VIEW 98x74", "aim": "AIM x1.18", "spread": "SPREAD -22%"}.
func trade_text() -> Dictionary:
	var screen := mode.screen if mode != null else null
	if screen == null:
		return {}
	var v := screen.view_degrees(seat)
	var tr := CoopScreen.trade_for(screen.share_of(seat, true))
	var spread := int(round((float(tr["steady"]) - 1.0) * 100.0))
	return {"view": "VIEW %d°x%d°" % [int(round(v.x)), int(round(v.y))], "aim": "AIM x%.2f" % float(tr["aim"]), "spread": "SPREAD %s%d%%" % ["+" if spread > 0 else ("-" if spread < 0 else "±"), absi(spread)]}


func _draw() -> void:
	if mode == null or not is_instance_valid(mode) or not mode.running:
		return
	var p = _me()
	if p == null or not is_instance_valid(p):
		return
	var k := _k()
	var font := Palette.mono_font()
	var hue: Color = CoopScreen.COLOR[seat]
	var hi: Color = CoopScreen.COLOR_HI[seat]
	var st := mode.state(seat)
	var mid := size * 0.5
	# The trade, top right.
	var tt := trade_text()
	if not tt.is_empty():
		var fs := int(round(15.0 * k))
		var y := 22.0 * k
		for key in ["view", "aim", "spread"]:
			var line: String = tt[key]
			var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
			draw_rect(Rect2(Vector2(size.x - w - 18.0 * k, y - fs * 0.95), Vector2(w + 10.0 * k, fs * 1.25)), Color(0, 0, 0, 0.42))
			draw_string(font, Vector2(size.x - w - 13.0 * k, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, hi if key == "view" else Color(hi, 0.9))
			y += fs * 1.35
	# Kills and downs, top left (giving way to the visor's header in player 1's tile while it is on).
	var r: Dictionary = mode.per[seat] if not mode.per[seat].is_empty() else {}
	var visor_up: bool = seat == 1 and mode.visor != null and is_instance_valid(mode.visor) and mode.visor.get("on") == true
	var fs2 := int(round(15.0 * k))
	var left := "kills %d   downs %d   revives %d" % [int(r.get("kills", 0)), int(r.get("downs", 0)), int(r.get("revives", 0))]
	var ly := 22.0 * k if not visor_up else size.y - 64.0 * k
	draw_rect(Rect2(Vector2(8.0 * k, ly - fs2 * 0.95), Vector2(font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2).x + 10.0 * k, fs2 * 1.25)), Color(0, 0, 0, 0.42))
	draw_string(font, Vector2(13.0 * k, ly), left, HORIZONTAL_ALIGNMENT_LEFT, -1, fs2, Color(hi, 0.92))
	if st == "up":
		_grep(k, font, p)
		_crosshair(mid, k, hue, hi, p)
		_charge(mid, k, font, p)
	_health(k, hue, hi, font)
	_weapon(k, hi, font, p)
	_help(k, hi, font)
	_partner(k, font)
	if seat == 1 and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and st == "up" and not p.get("input_blocked"):
		_banner(mid + Vector2(0, -90.0 * k), "[ click to engage ]", int(26 * k), hi, font)
	if st == "down":
		_downed(mid, k, font)
	elif st == "out":
		_banner(mid, "[%d]+  Killed" % seat, int(34 * k), Color(1.0, 0.35, 0.42), font)
		_banner(mid + Vector2(0, 40.0 * k), "back at the wave's end", int(18 * k), Color(1, 1, 1, 0.8), font)


func _crosshair(mid: Vector2, k: float, hue: Color, hi: Color, p) -> void:
	var steady := float(p.get("steady_scale")) if p.get("steady_scale") != null else 1.0
	var gap := (7.0 + 9.0 * steady) * k
	var arm := 9.0 * k
	var w := maxf(1.5, 2.0 * k)
	var c := Color(hi, 0.95)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(mid + d * gap, mid + d * (gap + arm), Color(0, 0, 0, 0.6), w + 2.0)
		draw_line(mid + d * gap, mid + d * (gap + arm), c, w)
	draw_circle(mid, maxf(1.5, 1.8 * k), c)
	if _hit > 0.0:
		var a := _hit / 0.22
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := (d as Vector2).normalized()
			draw_line(mid + n * 10.0 * k, mid + n * 20.0 * k, Color(1, 1, 1, a), w)
	elif _refused > 0.0:
		var a := _refused / 0.24
		var rc := Color(0.85, 0.9, 0.95, a)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := (d as Vector2).normalized()
			draw_line(mid + n * 7.0 * k, mid + n * 16.0 * k, rc, w + 0.5)


## Active wind-up gauge for charge weapons (rm -rf, kill -9) directly under the tile's crosshair.
func _charge(mid: Vector2, k: float, font: Font, p) -> void:
	if not p.has_method("is_charging") or not p.is_charging():
		return
	var prog: float = clampf(float(p.charge_progress()), 0.0, 1.0) if p.has_method("charge_progress") else 0.0
	var inv = p.get("inventory")
	var def: WeaponDefScript = inv.def() if inv != null else null
	var bw := 110.0 * k
	var bh := 6.0 * k
	var bar := Rect2(mid + Vector2(-bw * 0.5, 28.0 * k), Vector2(bw, bh))
	var col: Color = def.skin_beam() if def != null else Palette.FLASH
	draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.72))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * prog, bar.size.y)), col)
	if def != null and def.charge_prompt != "":
		var shown := clampi(ceili(prog * def.charge_prompt.length()), 1, def.charge_prompt.length())
		var txt: String = def.charge_prompt.left(shown)
		var fs := int(round(12.0 * k))
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(font, mid + Vector2(-tw * 0.5, 48.0 * k), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


## Compact per-tile grep lock-on brackets projected through this tile's own camera.
func _grep(k: float, font: Font, p) -> void:
	if mode == null or mode.screen == null:
		return
	var inv = p.get("inventory")
	var def: WeaponDefScript = inv.def() if inv != null else null
	var lock: GrepLock = p.get("grep") if def != null else null
	if def == null or not def.is_seeker() or lock == null:
		return
	var cam := mode.screen.camera(seat)
	if cam == null:
		return
	var col: Color = def.skin_body()
	var beam: Color = def.skin_beam()
	var line_w := maxf(1.2, 1.6 * k)
	var tag_fs := maxi(int(round(11.0 * k)), 9)
	for m in lock.marks:
		_draw_grep_box(cam, m["target"], def.bracket_marked_px * k, true, col, line_w, font, tag_fs)
	if lock.locking != null:
		var half: float = lerpf(def.bracket_open_px, def.bracket_marked_px, lock.progress()) * k
		_draw_grep_box(cam, lock.locking, half, false, col, line_w, font, tag_fs)
	var count_txt := "grep -c: %d" % lock.count()
	var cfs := maxi(int(round(13.0 * k)), 10)
	var cw := font.get_string_size(count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
	var at := Vector2(size.x * 0.5 - cw * 0.5, size.y * 0.5 + 34.0 * k)
	draw_rect(Rect2(at + Vector2(-5.0 * k, -cfs * 0.9), Vector2(cw + 10.0 * k, cfs * 1.2)), Color(0, 0, 0, 0.52))
	draw_string(font, at, count_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, beam)


## `target` untyped: a mark's target may have been freed since.
func _draw_grep_box(cam: Camera3D, target, half: float, marked: bool, col: Color, line_w: float, font: Font, tag_fs: int) -> void:
	if not GrepLock.alive(target):
		return
	var at := GrepLock.point_of(target)
	if cam.is_position_behind(at):
		return
	var middle := cam.unproject_position(at)
	if not Rect2(Vector2(-half, -half), size + Vector2(half, half) * 2.0).has_point(middle):
		return
	var r := Rect2(middle - Vector2(half, half), Vector2(half, half) * 2.0)
	var arm := r.size.x * 0.35
	for corner in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var sx := 1.0 if corner.x == r.position.x else -1.0
		var sy := 1.0 if corner.y == r.position.y else -1.0
		draw_line(corner, corner + Vector2(arm * sx, 0.0), col, line_w)
		draw_line(corner, corner + Vector2(0.0, arm * sy), col, line_w)
	if marked:
		draw_string(font, Vector2(r.position.x, r.position.y - 4.0), "match", HORIZONTAL_ALIGNMENT_LEFT, -1, tag_fs, col)


func _health(k: float, hue: Color, hi: Color, font: Font) -> void:
	var hp := mode.health(seat)
	var share := clampf(hp / CoopHunt.MAX_HEALTH, 0.0, 1.0)
	var cells := 10
	var cw := 15.0 * k
	var ch := 12.0 * k
	var at := Vector2(16.0 * k, size.y - 26.0 * k)
	var fs := int(round(15.0 * k))
	var hp_text := "HP %d" % int(ceil(hp))
	draw_rect(Rect2(at + Vector2(-5.0 * k, -8.0 * k - fs), Vector2(font.get_string_size(hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 10.0 * k, fs * 1.25)), Color(0, 0, 0, 0.45))
	draw_string(font, at + Vector2(0, -8.0 * k), hp_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, hi)
	var lit := int(ceil(share * cells - 0.001))
	var low := share <= 0.3
	for i in cells:
		var r := Rect2(at + Vector2(i * (cw + 3.0 * k), 0), Vector2(cw, ch))
		draw_rect(r, Color(0, 0, 0, 0.5))
		if i < lit:
			var c := hue if not low else Color(1.0, 0.22, 0.3).lerp(hue, 0.5 + 0.5 * sin(_clock * 8.0))
			draw_rect(r.grow(-1.5), c)
	var life: Dictionary = mode.lives[seat]
	var protect := float(life.get("protect", 0.0))
	if protect > 0.0 and protect <= CoopHunt.PROTECT_S and str(life.get("state", "")) == "up":
		draw_string(font, at + Vector2(cells * (cw + 3.0 * k) + 8.0 * k, ch), "protected", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), Color(hi, 0.7))


## The formatted weapon readout for this seat (also read by tests).
func weapon_line() -> String:
	var p = _me()
	if p == null or not is_instance_valid(p):
		return ""
	var info := _weapon_info(p)
	return str(info.get("line", ""))


func _weapon_info(p) -> Dictionary:
	var inv = p.get("inventory")
	if inv == null:
		return {}
	var def: WeaponDefScript = inv.def()
	if def == null:
		return {}
	var line := ""
	var bar_share := -1.0
	var bar_color: Color = CoopScreen.COLOR_HI[seat]
	var warn := false
	var mag: int = inv.mags[inv.current]
	var reserve: int = inv.reserves[inv.current]
	if def.is_ult():
		var ready: bool = inv.meter_ready()
		line = "%s  %s" % [def.short_name, "READY" if ready else "%d%%" % floori(inv.meter_share() * 100.0)]
		bar_share = inv.meter_share()
		bar_color = def.skin_beam()
	elif def.is_thrown():
		line = "%s  x%d" % [def.short_name, mag]
		if def.charges_tuning() != null and mag < def.magazine_size:
			bar_share = inv.recharge_share(inv.current)
			bar_color = Palette.HOSTILE_AMBER if mag <= 0 else def.skin_beam()
			warn = mag <= 0
	elif def.is_ping():
		var wait: float = inv.cooldowns[inv.current]
		line = "%s  %.1fs" % [def.short_name, wait] if wait > 0.0 else "%s  ready" % def.short_name
		bar_share = float(p.ping_ready()) if p.has_method("ping_ready") else (0.0 if wait > 0.0 else 1.0)
		bar_color = def.skin_beam() if bar_share >= 1.0 else def.skin_body()
	elif def.is_freeze() and inv.coolant(inv.current) != null:
		var tank = inv.coolant(inv.current)
		warn = bool(tank.venting)
		line = "%s  VENTING" % def.short_name if warn else "%s  %d%%" % [def.short_name, roundi(tank.share() * 100.0)]
		bar_share = float(tank.share())
		bar_color = Palette.HOSTILE_AMBER if warn else def.skin_beam()
	elif def.is_chain() and inv.buffer(inv.current) != null:
		var pipe = inv.buffer(inv.current)
		warn = bool(pipe.blocked)
		line = "%s  BLOCKED" % def.short_name if warn else "%s  %dK/%dK" % [def.short_name, ceili(pipe.fill - 0.001), roundi(pipe.full())]
		bar_share = float(pipe.share())
		bar_color = Palette.HOSTILE_AMBER if warn else def.skin_beam()
	elif def.is_mine() and p.has_method("crontab_count"):
		var count: int = int(p.crontab_count())
		line = "%s  %d/%d" % [def.short_name, count, def.crontab_limit]
		bar_share = clampf(float(count) / maxf(float(def.crontab_limit), 1.0), 0.0, 1.0)
		bar_color = def.skin_body()
	elif not def.has_magazine():
		line = "%s  inf" % def.short_name
	else:
		line = "%s  %d / %s" % [def.short_name, mag, "inf" if reserve == WeaponDefScript.INFINITE else str(reserve)]
		warn = mag <= 0
	if inv.is_reloading():
		line += "  reloading"
		bar_share = float(inv.reload_progress())
		bar_color = Palette.TEAL
	var cycle := ""
	var n: int = inv.slot_count()
	if n >= 3:
		var prev_i := posmod(inv.current - 1, n)
		var next_i := posmod(inv.current + 1, n)
		cycle = "< %s | %s | %s >" % [inv.defs[prev_i].short_name, def.short_name, inv.defs[next_i].short_name]
	return {"line": line, "bar": bar_share, "bar_color": bar_color, "warn": warn, "cycle": cycle}


func _weapon(k: float, hi: Color, font: Font, p) -> void:
	var info := _weapon_info(p)
	if info.is_empty():
		return
	var line: String = info["line"]
	var fs := int(round(19.0 * k))
	var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(size.x - w - 16.0 * k, size.y - 16.0 * k)
	var text_col := Palette.HOSTILE_AMBER if bool(info["warn"]) else hi
	draw_rect(Rect2(at + Vector2(-6.0 * k, -fs), Vector2(w + 12.0 * k, fs * 1.3)), Color(0, 0, 0, 0.52))
	draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
	var bar_share := float(info["bar"])
	var top_y := at.y - fs - 4.0 * k
	if bar_share >= 0.0:
		var bw := maxf(w + 12.0 * k, 110.0 * k)
		var bar := Rect2(Vector2(size.x - bw - 10.0 * k, top_y - 6.0 * k), Vector2(bw, 5.0 * k))
		draw_rect(bar, Color(0, 0, 0, 0.65))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(bar_share, 0.0, 1.0), bar.size.y)), info["bar_color"])
		top_y = bar.position.y - 4.0 * k
	var cycle: String = info["cycle"]
	if cycle != "":
		var cfs := maxi(int(round(11.0 * k)), 9)
		var cw := font.get_string_size(cycle, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs).x
		var cx := size.x - cw - 16.0 * k
		if cx > 180.0 * k:
			draw_rect(Rect2(Vector2(cx - 5.0 * k, top_y - cfs), Vector2(cw + 10.0 * k, cfs * 1.25)), Color(0, 0, 0, 0.42))
			draw_string(font, Vector2(cx, top_y), cycle, HORIZONTAL_ALIGNMENT_LEFT, -1, cfs, Color(hi, 0.68))


## Tile resize/flip and P2 keypad hints shown during ready/break so controls are discoverable without cluttering waves.
func _help(k: float, hi: Color, font: Font) -> void:
	if mode == null or not (mode.phase in ["ready", "break"]):
		return
	var line := CoopInput.P1_HELP if seat == 1 else CoopInput.P2_HELP
	var fs := maxi(int(round(12.0 * k)), 10)
	var w := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var y := size.y - 54.0 * k
	if w + 24.0 * k < size.x - 20.0:
		var x := (size.x - w) * 0.5
		draw_rect(Rect2(Vector2(x - 8.0 * k, y - fs * 0.95), Vector2(w + 16.0 * k, fs * 1.3)), Color(0, 0, 0, 0.55))
		draw_string(font, Vector2(x, y), line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(hi, 0.85))
	if seat == 2 and Input.get_connected_joypads().is_empty():
		var kfs := maxi(int(round(10.0 * k)), 9)
		var kp := CoopInput.P2_KEYPAD_HELP
		var kw := font.get_string_size(kp, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs).x
		if kw + 16.0 * k < size.x - 16.0:
			var kx := (size.x - kw) * 0.5
			var ky := y - fs * 1.45
			draw_rect(Rect2(Vector2(kx - 6.0 * k, ky - kfs * 0.95), Vector2(kw + 12.0 * k, kfs * 1.28)), Color(0, 0, 0, 0.55))
			draw_string(font, Vector2(kx, ky), kp, HORIZONTAL_ALIGNMENT_LEFT, -1, kfs, Color(hi, 0.78))


## Pure screen-space locator for world point `at` inside this tile: keeps behind-camera markers pinned cleanly on the
## perimeter pointing in the true turn direction (never floating over the center crosshair).
func _partner_locator(cam: Camera3D, at: Vector3, k: float) -> Dictionary:
	var local := cam.global_transform.affine_inverse() * at
	var behind := local.z > 0.0
	var margin := 40.0 * k
	var inset := Rect2(Vector2.ONE * margin, (size - Vector2.ONE * margin * 2.0).max(Vector2.ONE))
	var center := size * 0.5
	var hx := maxf(inset.size.x * 0.5, 1.0)
	var hy := maxf(inset.size.y * 0.5, 1.0)
	if behind:
		var d := Vector2(local.x, -local.y)
		d = Vector2.DOWN if d.length_squared() < 0.0001 else d.normalized()
		var tx := hx / absf(d.x) if absf(d.x) > 0.0001 else INF
		var ty := hy / absf(d.y) if absf(d.y) > 0.0001 else INF
		var sp := (center + d * minf(tx, ty)).clamp(inset.position, inset.end)
		return {"pos": sp, "inside": false, "dir": d}
	if absf(local.z) < 0.05:
		local.z = -0.05
	var sp := cam.unproject_position(cam.global_transform * local)
	if inset.has_point(sp):
		return {"pos": sp, "inside": true, "dir": Vector2.ZERO}
	var d := sp - center
	d = Vector2.DOWN if d.length_squared() < 0.0001 else d.normalized()
	var tx := hx / absf(d.x) if absf(d.x) > 0.0001 else INF
	var ty := hy / absf(d.y) if absf(d.y) > 0.0001 else INF
	sp = (center + d * minf(tx, ty)).clamp(inset.position, inset.end)
	return {"pos": sp, "inside": false, "dir": d}


## Current screen position of the downed-partner marker in this tile (Vector2(-1, -1) when partner is not down).
func partner_marker_pos() -> Vector2:
	var other := 3 - seat
	if mode == null or mode.state(other) != "down" or mode.screen == null:
		return Vector2(-1, -1)
	var them = mode.player if other == 1 else mode.player2
	var cam := mode.screen.camera(seat)
	if them == null or not is_instance_valid(them) or cam == null:
		return Vector2(-1, -1)
	return _partner_locator(cam, them.global_position + Vector3.UP * 0.4, _k())["pos"]


## The partner, when down: a marker over them in this tile (clamped to its edge with a turn arrow when out of view),
## the distance, and the revive's progress while this player stands close (no duplicate floating label in range).
func _partner(k: float, font: Font) -> void:
	var other := 3 - seat
	if mode.state(other) != "down" or mode.screen == null:
		return
	var them = mode.player if other == 1 else mode.player2
	var cam := mode.screen.camera(seat)
	var me = _me()
	if them == null or not is_instance_valid(them) or cam == null or me == null:
		return
	var at: Vector3 = them.global_position + Vector3.UP * 0.4
	var dist: float = Vector2(me.global_position.x - them.global_position.x, me.global_position.z - them.global_position.z).length()
	var in_range := CoopHunt.within_revive(me.global_position, them.global_position)
	var loc := _partner_locator(cam, at, k)
	var sp: Vector2 = loc["pos"]
	var inside: bool = bool(loc["inside"])
	var dir: Vector2 = loc["dir"]
	var hue: Color = CoopScreen.COLOR[other]
	var pulse := 0.6 + 0.4 * sin(_clock * 6.0)
	var red := Color(1.0, 0.25, 0.32)
	var rev: float = float(mode.lives[other].get("revive", 0.0))
	if not in_range:
		draw_circle(sp, 13.0 * k, Color(red, 0.25 + 0.2 * pulse))
		draw_arc(sp, 13.0 * k, 0.0, TAU, 24, red, maxf(1.5, 2.0 * k))
		if not inside and dir.length_squared() > 0.01:
			var perp := Vector2(-dir.y, dir.x)
			var tip := sp + dir * 23.0 * k
			var base_a := sp + dir * 15.0 * k + perp * 6.0 * k
			var base_b := sp + dir * 15.0 * k - perp * 6.0 * k
			draw_colored_polygon(PackedVector2Array([tip, base_a, base_b]), red)
		if rev > 0.0:
			draw_arc(sp, 18.0 * k, -PI * 0.5, -PI * 0.5 + TAU * rev, 32, hue, maxf(2.0, 4.0 * k))
		var fs := int(round(14.0 * k))
		var text := "p%d DOWN  %dm" % [other, int(round(dist))]
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var tx := clampf(sp.x - w * 0.5, 10.0 * k, maxf(size.x - w - 10.0 * k, 10.0 * k))
		var ty := sp.y - 22.0 * k if sp.y > 60.0 * k else sp.y + 32.0 * k
		draw_rect(Rect2(Vector2(tx - 6.0 * k, ty - fs * 0.95), Vector2(w + 12.0 * k, fs * 1.3)), Color(0, 0, 0, 0.68))
		draw_string(font, Vector2(tx, ty), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, red.lerp(hue, rev) if inside or rev > 0.0 else red)
	else:
		_banner(size * 0.5 + Vector2(0, 70.0 * k), "fg %%%d   reviving p%d   %d%%" % [other, other, int(rev * 100.0)], int(22 * k), hue, font)
		var bar := Rect2(size * 0.5 + Vector2(-110.0 * k, 86.0 * k), Vector2(220.0 * k, 8.0 * k))
		draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.72))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * rev, bar.size.y)), hue)


## This player down: the job stopped, bleeding out, the partner told what to do.
func _downed(mid: Vector2, k: float, font: Font) -> void:
	var life: Dictionary = mode.lives[seat]
	var bleed := maxf(float(life.get("bleed", 0.0)), 0.0)
	var rev := float(life.get("revive", 0.0))
	_banner(mid + Vector2(0, -24.0 * k), "[%d]+  Stopped" % seat, int(40 * k), Color(1.0, 0.3, 0.38), font)
	_banner(mid + Vector2(0, 18.0 * k), "bleeding out  %ds" % int(ceil(bleed)), int(20 * k), Color(1, 1, 1, 0.85), font)
	var other := 3 - seat
	var line := "p%d: stand close to revive  (fg %%%d)" % [other, seat] if rev <= 0.0 else "fg %%%d   %d%%" % [seat, int(rev * 100.0)]
	_banner(mid + Vector2(0, 52.0 * k), line, int(18 * k), CoopScreen.COLOR_HI[other], font)
	var lfs := maxi(int(round(11.0 * k)), 9)
	var bar_w := 240.0 * k
	var bar_h := 8.0 * k
	var bx := mid.x - bar_w * 0.5 + 24.0 * k
	var bleed_y := mid.y + 70.0 * k
	draw_rect(Rect2(Vector2(bx - 56.0 * k, bleed_y - 4.0 * k), Vector2(bar_w + 62.0 * k, bar_h + 8.0 * k)), Color(0, 0, 0, 0.65))
	draw_string(font, Vector2(bx - 50.0 * k, bleed_y + bar_h), "BLEED", HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, Color(1.0, 0.45, 0.5))
	draw_rect(Rect2(Vector2(bx, bleed_y), Vector2(bar_w, bar_h)), Color(0.15, 0.05, 0.07, 0.9))
	draw_rect(Rect2(Vector2(bx, bleed_y), Vector2(bar_w * clampf(bleed / CoopHunt.BLEED_S, 0.0, 1.0), bar_h)), Color(1.0, 0.25, 0.32))
	if rev > 0.0:
		var rev_y := bleed_y + 18.0 * k
		draw_rect(Rect2(Vector2(bx - 56.0 * k, rev_y - 4.0 * k), Vector2(bar_w + 62.0 * k, bar_h + 8.0 * k)), Color(0, 0, 0, 0.65))
		draw_string(font, Vector2(bx - 50.0 * k, rev_y + bar_h), "REVIVE", HORIZONTAL_ALIGNMENT_LEFT, -1, lfs, CoopScreen.COLOR_HI[other])
		draw_rect(Rect2(Vector2(bx, rev_y), Vector2(bar_w, bar_h)), Color(0.05, 0.12, 0.15, 0.9))
		draw_rect(Rect2(Vector2(bx, rev_y), Vector2(bar_w * rev, bar_h)), CoopScreen.COLOR[other])


func _banner(center: Vector2, text: String, fs: int, color: Color, font: Font) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_rect(Rect2(center + Vector2(-w * 0.5 - 12.0, -fs * 1.0), Vector2(w + 24.0, fs * 1.35)), Color(0, 0, 0, 0.55))
	draw_string(font, center + Vector2(-w * 0.5, fs * 0.05), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, color)
