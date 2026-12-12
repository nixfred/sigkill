extends Node
## Code-rain vision (C21, PRD 5.3: "see enemies through walls as glyphs, drains fast"), the
## player's ability: hold V (rebindable in the settings) and every enemy body within
## range_m shows as a silhouette of the walls' own Matrix glyphs, through any wall, while the
## world on your screen dims toward green. Releasing V, an empty meter, a death, a respawn,
## the Esc menu or the ask box (anything that stops the player's input) and leaving a match
## turn it off; none of them changes the meter, and a start needs a new press of V. One of
## these lives under the player (scripts/player.gd makes it), beside SIGSTOP. Its numbers are
## resources/code_rain_vision.tres, its meter's rules scripts/abilities/code_rain_vision_meter.gd,
## and the glyphs come from the code rain's own tuning, resources/code_rain.tres.
##
## The enemies: alone, the arena's target dummies; in a match, the other players, from the
## avatars this machine already draws. Purely local and visual: it reads only positions this
## machine already has, sends nothing, asks the host nothing, and nobody else ever learns of
## it. Your weapons fire as always.
##
## The look: a full-screen layer under the HUD multiplies the picture toward the tint, eased
## in and out over fade_s, never a flash. With the comfort settings (screen shake or motion
## blur turned off) the tint is calmer and the glyphs hold still.
##
## Cosmetic fiction: nothing real is watched, read or signalled.

## Vision came on, and went off (released, emptied, or a hard stop).
signal started
signal ended

const TuningScript = preload("res://scripts/abilities/code_rain_vision_tuning.gd")
const Meter = preload("res://scripts/abilities/code_rain_vision_meter.gd")
const RainTuning = preload("res://scripts/code_rain_tuning.gd")
const GlyphShader = preload("res://shaders/vision_glyphs.gdshader")
const SfxSynth = preload("res://scripts/sfx_synth.gd")
const SettingsApply = preload("res://scripts/settings/settings_apply.gd")
const DEFAULT_TUNING_PATH := "res://resources/code_rain_vision.tres"
const RAIN_TUNING_PATH := "res://resources/code_rain.tres"
## Over the 3D world, under the HUD (layer 1), as SIGSTOP's look.
const LOOK_LAYER := 0
## Target dummies: the enemies alone.
const TARGET_GROUP := &"targets"
## A target dummy's middle above its origin (scenes/target_dummy.tscn); a remote player's
## origin is its middle already.
const DUMMY_MIDDLE_M := 0.9
## In the Matrix register (M3), where the world is the walls' own green, a silhouette takes its daemon's own colour (its
## edge lit as a hologram's) and the world dims toward MATRIX_TINT, a plain grey that keeps that colour as it is, so the
## silhouettes stand out of it: daemons stay readable in every register.
const MATRIX_TINT := Color(0.4, 0.4, 0.4)
## The walls' glyph values the silhouettes take as they are.
const RAIN_UNIFORMS := ["glyph_size", "column_density", "fall_speed_min", "fall_speed_max", "tail_length", "flicker_rate", "head_color", "tail_color"]

## A CodeRainVisionTuning; null for resources/code_rain_vision.tres. Set before the node
## enters the tree.
var tuning: Resource = null
## The session beside the arena (scripts/net/net_session.gd), set by it when it attaches:
## whether a match is on, and its avatars.
var session: Node = null
## The meter, this machine's alone.
var meter: Meter

var _t: TuningScript
var _rain: RainTuning
var _held := false
var _press := false
var _look := 0.0
var _calm := false
## The comfort settings changed: the look is written again even if it has settled.
var _restyle := false
var _was_online := false
var _layer: CanvasLayer
var _cover: ColorRect
var _paint: ShaderMaterial
var _sfx: AudioStreamPlayer
var _markers: Array[MeshInstance3D] = []

static var _sfx_streams := {}
var _marked: Array[Node3D] = []
## Reusable per-tick scratch buffers: zero array or closure allocations while vision runs.
var _enemies_buf: Array[Node3D] = []
var _seen_buf: Array = []
var _entry_pool: Array = []
var _empty_seen: Array = []


static func usable_tuning(candidate: Resource) -> TuningScript:
	if candidate is TuningScript:
		var issues: PackedStringArray = candidate.problems()
		if issues.is_empty():
			return candidate
		for issue in issues:
			push_warning("code rain vision tuning: " + issue + "; using the shipped tuning instead")
	var shipped = load(DEFAULT_TUNING_PATH)
	if shipped is TuningScript and shipped.problems().is_empty():
		return shipped
	return TuningScript.new()


func _ready() -> void:
	_t = usable_tuning(tuning)
	var rain = load(RAIN_TUNING_PATH)
	_rain = rain if rain is RainTuning and rain.problems().is_empty() else RainTuning.new()
	meter = Meter.new(_t)
	_build_look()
	_sfx = AudioStreamPlayer.new()
	_sfx.name = "VisionSfx"
	_sfx.bus = _effects_bus()
	_sfx.volume_db = -4.0
	add_child(_sfx)


func _exit_tree() -> void:
	if _sfx != null and is_instance_valid(_sfx):
		_sfx.stop()


func tuning_in_use() -> TuningScript:
	return _t


## V held (true) or let go (false). A start is taken on the next physics frame and needs a
## press: holding V on through an empty meter never starts it again.
func hold(on: bool) -> void:
	if on and not _held:
		_press = true
	_held = on


func is_on() -> bool:
	return meter.on


func is_held() -> bool:
	return _held


## True when a press now would start vision.
func can_start() -> bool:
	return meter.can_start()


## How strong the look is now, from 0 to its full strength (calmer with the comfort settings).
func look_strength() -> float:
	return _look * (_t.calm_strength if _calm else _t.strength)


## True while the comfort settings make the look calmer and hold the glyphs still.
func calm() -> bool:
	return _calm


## The enemies shown as silhouettes right now, nearest first.
func marked() -> Array[Node3D]:
	return _marked.duplicate()


## The silhouette standing on `enemy`, or null when it has none.
func marker_of(enemy: Node3D) -> MeshInstance3D:
	var at := _marked.find(enemy)
	return _markers[at] if at >= 0 else null


## The silhouettes' material: every marker shares it.
func marker_material() -> ShaderMaterial:
	return _paint


## Vision off at once, the meter as it is (a death, a respawn, the menu). The hold is let
## go too: a key released while input was stopped never says so, and a new press is needed.
func end_now() -> void:
	_held = false
	if meter.stop():
		_play_sfx("vision_off")
		ended.emit()
	_show_markers(_empty_seen)


## A death: vision off, the meter left as it was.
func on_death() -> void:
	end_now()


func _physics_process(_delta: float) -> void:
	var real := 1.0 / maxf(float(Engine.physics_ticks_per_second), 1.0)
	var player := get_parent()
	var alive: bool = player == null or player.get("alive") != false
	var blocked: bool = player != null and player.get("input_blocked") == true
	var online := _online()
	if online != _was_online:
		_was_online = online
		end_now()  # a match starting or ending: vision off
	var pressed := _press
	_press = false
	if pressed and alive and not blocked and meter.start():
		_play_sfx("vision_on")
		started.emit()
	if meter.on and (not _held or not alive or blocked):
		end_now()
	elif not alive or blocked:
		_held = false  # whatever V does meanwhile, the next start is a new press
	if meter.tick(real, alive):
		_play_sfx("vision_off")
		ended.emit()  # the meter ran out
	_step_look(real)
	_show_markers(_enemies_in_sight() if meter.on else _empty_seen)


## The look follows vision: up while it is on, down after, over fade_s.
func _step_look(real: float) -> void:
	var calm_now := _comfort()
	if calm_now != _calm:
		_calm = calm_now
		_restyle = true  # the look's strength changes with it
		_paint.set_shader_parameter("flicker_rate", 0.0 if _calm else _rain.flicker_rate)
	var look := move_toward(_look, 1.0 if meter.on else 0.0, real / maxf(_t.fade_s, 0.001))
	if look == _look and not _restyle:
		return  # settled: nothing to write this frame
	_look = look
	_restyle = false
	_cover.color = Color.WHITE.lerp(MATRIX_TINT if _in_matrix() else _t.tint, look_strength())
	_cover.visible = _look > 0.0
	_paint.set_shader_parameter("strength", _look)


## The comfort settings: screen shake or motion blur turned off asks for a calmer screen.
func _comfort() -> bool:
	var s := GameSettings.current()
	return s.value("hud", "screen_shake") == false or s.value("hud", "motion_blur") == false


static func _by_distance(a: Array, b: Array) -> bool:
	return a[2] < b[2]


## Every enemy body within range_m of this player, nearest first, at most MARKERS_LAST, each
## with its middle and its silhouette's scale: [body, middle, distance, scale]. A rooted daemon bigger than the silhouette
## (M3: a loop's core, M2's parent) has it stretched round its body, at its body's middle.
func _enemies_in_sight() -> Array:
	_seen_buf.clear()
	var player := get_parent() as Node3D
	if player == null:
		return _seen_buf
	var enemies := _enemies()
	var used := 0
	for body in enemies:
		var middle: Vector3
		if body is IcePiece:
			middle = (body as IcePiece).aim_point()
		elif body.is_in_group(TARGET_GROUP):
			middle = body.global_position + Vector3.UP * DUMMY_MIDDLE_M
		else:
			middle = body.global_position
		var stretch := Vector3.ONE
		var art = body.call("art_node") if body.has_method("art_node") and body.has_method("sessile") and body.call("sessile") else null
		if art != null and is_instance_valid(art):
			var box: Vector3 = art.body_box_size() * art.global_transform.basis.get_scale()
			var round_w := _t.marker_radius_m * 2.0
			if box.x > round_w * 1.3 or box.y > _t.marker_height_m * 1.3:
				middle = art.global_transform * art.body_box().origin
				stretch = Vector3(maxf(box.x, box.z) / round_w, box.y / _t.marker_height_m, maxf(box.x, box.z) / round_w)
		var far := middle.distance_to(player.global_position)
		if far <= _t.range_m:
			if used >= _entry_pool.size():
				_entry_pool.append([null, Vector3.ZERO, 0.0, Vector3.ONE])
			var entry: Array = _entry_pool[used]
			entry[0] = body
			entry[1] = middle
			entry[2] = far
			entry[3] = stretch
			_seen_buf.append(entry)
			used += 1
	_seen_buf.sort_custom(_by_distance)
	if _seen_buf.size() > TuningScript.MARKERS_LAST:
		_seen_buf.resize(TuningScript.MARKERS_LAST)
	return _seen_buf


## The enemies of this player: alone, the living target dummies and active ICE of its own arena;
## in a match, the other players' living avatars plus fighting daemons and ICE when active.
func _enemies() -> Array[Node3D]:
	_enemies_buf.clear()
	var player := get_parent()
	var arena: Node = player.get_parent() if player != null else null
	if _online():
		for avatar in session.avatars.values():
			if avatar != null and is_instance_valid(avatar) and avatar.visible and not avatar.get("dead"):
				_enemies_buf.append(avatar)
		if arena != null and session.has_method("daemons_fight") and session.daemons_fight():
			_append_arena_hostiles(arena)
		return _enemies_buf
	if arena == null:
		return _enemies_buf
	_append_arena_hostiles(arena)
	return _enemies_buf


func _append_arena_hostiles(arena: Node) -> void:
	for body in get_tree().get_nodes_in_group(TARGET_GROUP):
		if body is Node3D and not (body is IcePiece) and arena.is_ancestor_of(body) and (not body.has_method("is_alive") or body.call("is_alive")):
			_enemies_buf.append(body)
	var ice := IceDirector.of(arena)
	if ice != null:
		for piece in ice.pieces():
			if not is_instance_valid(piece) or not arena.is_ancestor_of(piece):
				continue
			if piece is HunterIce or piece is IceNode:
				if (piece as IcePiece).is_alive():
					_enemies_buf.append(piece)
			elif piece is BlackIce:
				if piece.has_method("present_now") and piece.present_now():
					_enemies_buf.append(piece)


## True while the player stands in ruins in the Matrix register (M3).
func _in_matrix() -> bool:
	var world := RuinsWorld.of(self) if is_inside_tree() else null
	return world != null and world.register == "matrix"


## Stands a silhouette on each of `seen` ([body, middle] each), hides the rest; in the Matrix register each in its
## daemon's own colour (M3).
func _show_markers(seen: Array) -> void:
	while _markers.size() < seen.size():
		_markers.append(_marker())
	_marked.clear()
	var matrix := _in_matrix() and not seen.is_empty()
	for i in _markers.size():
		var shown := i < seen.size()
		_markers[i].visible = shown
		if shown:
			_markers[i].global_position = seen[i][1]
			_markers[i].scale = seen[i][3] if seen[i].size() > 3 else Vector3.ONE
			var own := Color(0, 0, 0, 0)
			if matrix:
				var body_art = seen[i][0].call("art_node") if seen[i][0].has_method("art_node") else seen[i][0].get("art")
				if body_art != null and is_instance_valid(body_art):
					var col = body_art.get("core_color")
					if col is Color:
						own = Color(col, 1.0)
			_markers[i].set_instance_shader_parameter("body_color", own)
			_marked.append(seen[i][0])


func _marker() -> MeshInstance3D:
	var capsule := CapsuleMesh.new()
	capsule.radius = _t.marker_radius_m
	capsule.height = _t.marker_height_m
	capsule.radial_segments = 12
	capsule.rings = 4
	var marker := MeshInstance3D.new()
	marker.name = "VisionMarker%d" % _markers.size()
	marker.mesh = capsule
	marker.material_override = _paint
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.top_level = true
	marker.visible = false
	add_child(marker)
	return marker


func _online() -> bool:
	return session != null and is_instance_valid(session) and session.has_method("is_online") and session.is_online()


## The look (a full-screen layer that multiplies the picture toward the tint, hidden while
## off) and the silhouettes' one material, the walls' glyphs over everything.
func _build_look() -> void:
	_layer = CanvasLayer.new()
	_layer.name = "VisionLook"
	_layer.layer = LOOK_LAYER
	add_child(_layer)
	_cover = ColorRect.new()
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var multiply := CanvasItemMaterial.new()
	multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
	_cover.material = multiply
	_cover.color = Color.WHITE
	_layer.add_child(_cover)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.visible = false
	_paint = ShaderMaterial.new()
	_paint.shader = GlyphShader
	_paint.render_priority = Material.RENDER_PRIORITY_MAX
	for key in RAIN_UNIFORMS:
		_paint.set_shader_parameter(key, _rain.get(key))
	_paint.set_shader_parameter("energy", _t.marker_energy)
	_paint.set_shader_parameter("strength", 0.0)
	_calm = _comfort()
	_paint.set_shader_parameter("flicker_rate", 0.0 if _calm else _rain.flicker_rate)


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
