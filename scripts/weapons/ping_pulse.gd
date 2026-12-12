class_name PingPulse
extends Node3D
## One ping (C28, PRD 5.2: "sonar pulse that reveals hidden daemons"): the sonar ring going out from
## where its pinger stood, and what it meets. The ring grows from the pinger's middle to the weapon's
## ping_radius_m over ping_ring_s, through the level: a daemon whose middle the ring has reached is
## met, once. On the pinger's screen (`reveals`) a daemon met is outlined through the level for
## reveal_s (scripts/weapons/ping_reveal.gd). Where the daemons are decided (`deciding`: alone, or
## the host's pulse in a match) a daemon met in the middle of its tell has that attack called off
## and staggers (the arena's director, scripts/fight/daemon_director.gd); elsewhere it only draws.
## Nothing is damaged and nothing is roused: a ping has no damage at all.
##
## The look: a flat ring across the floor with a bright front, a fading wash and echo lines behind
## it, a low wall of light standing on the front (shaders/ping_wave.gdshader), a disc of lime streaks
## flying out with the front (scripts/fx/particle_fx.gd's ping pool), and a small burst on each
## daemon it meets; all of it fades out after the ring stops. The meshes and materials are made once
## for every pulse; a pulse only scales its wall and sets its two nodes' instance uniforms.
##
## Fiction only: a ping is a game object; nothing real is sent or listened for.

## A daemon met, and the pulse done (after its fade), with how many it met.
signal met(dummy: Node3D)
signal finished(met_count: int)

const Palette = preload("res://scripts/palette.gd")
const WaveShader = preload("res://shaders/ping_wave.gdshader")
const SfxSynth = preload("res://scripts/sfx_synth.gd")
const SettingsApply = preload("res://scripts/settings/settings_apply.gd")
const TARGET_GROUP := &"targets"
## The wall of light on the ring's front, metres tall; how long the whole pulse fades after the ring
## stops; the floor ring's lift off the floor; the front's width on the floor; the burst on a daemon
## met, metres.
const WALL_M := 1.6
const FADE_S := 0.35
const LIFT_M := 0.03
const FRONT_M := 0.6
const MET_BURST_M := 1.6
## Where the streaks fly from, over the floor.
const STREAKS_UP_M := 0.2

static var _floor_mesh: PlaneMesh
static var _wall_mesh: CylinderMesh
## The ring's looks, made once per light skin (C33) and shared: "<skin>/floor" and "<skin>/wall".
static var _materials := {}
static var _sfx_streams := {}

## The weapon (a WeaponDef with fire_mode ping), the ring's centre (world space, the pinger's
## middle) and the floor under it; whether it decides (staggers daemons) and whether it reveals.
var weapon: Resource
var center := Vector3.ZERO
var floor_y := 0.0
var deciding := false
var reveals := false

var _age := 0.0
var _met: Array[Node3D] = []
var _floor: MeshInstance3D
var _wall: MeshInstance3D
var _sonar_sfx: AudioStreamPlayer3D
var _echo_sfx: AudioStreamPlayer3D
var _echoed := false
var _ended := false


## A ping of `def` from `at` (world space, the pinger's middle) over the floor at `floor_height`,
## under `parent` (the arena or the scene that holds it): judged here when `decide`, outlined here
## when `reveal`.
static func spawn(parent: Node, def: Resource, at: Vector3, floor_height: float, decide: bool, reveal: bool) -> PingPulse:
	var pulse := PingPulse.new()
	pulse.name = "PingPulse"
	pulse.weapon = def
	pulse.center = at
	pulse.floor_y = floor_height
	pulse.deciding = decide
	pulse.reveals = reveal
	parent.add_child(pulse)
	return pulse


func _ready() -> void:
	global_position = Vector3(center.x, floor_y, center.z)
	_floor = MeshInstance3D.new()
	_floor.name = "Floor"
	_floor.mesh = _floor_shape()
	_floor.material_override = _look_of(_skin(), false)
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var span: float = weapon.ping_radius_m + FRONT_M
	_floor.scale = Vector3(span, 1.0, span)
	_floor.position.y = LIFT_M
	add_child(_floor)
	_wall = MeshInstance3D.new()
	_wall.name = "Wall"
	_wall.mesh = _wall_shape()
	_wall.material_override = _look_of(_skin(), true)
	_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_wall.position.y = WALL_M * 0.5
	add_child(_wall)
	var fx := ParticleFx.of(self)
	if fx != null:
		fx.ping(Vector3(center.x, floor_y + STREAKS_UP_M, center.z), Palette.skin_body(_skin()), weapon.ping_radius_m, weapon.ping_ring_s)
	_sonar_sfx = AudioStreamPlayer3D.new()
	_sonar_sfx.name = "SonarSfx"
	_sonar_sfx.bus = _effects_bus()
	_sonar_sfx.unit_size = 12.0
	_sonar_sfx.volume_db = -2.0
	_sonar_sfx.stream = _sfx_stream("ping_sonar")
	add_child(_sonar_sfx)
	_sonar_sfx.global_position = center
	if _sonar_sfx.stream != null:
		_sonar_sfx.play()
	_echo_sfx = AudioStreamPlayer3D.new()
	_echo_sfx.name = "EchoSfx"
	_echo_sfx.bus = _effects_bus()
	_echo_sfx.unit_size = 10.0
	_echo_sfx.volume_db = -3.0
	_echo_sfx.stream = _sfx_stream("ping_echo")
	add_child(_echo_sfx)
	_step(0.0)


func _exit_tree() -> void:
	if _sonar_sfx != null and is_instance_valid(_sonar_sfx):
		_sonar_sfx.stop()
	if _echo_sfx != null and is_instance_valid(_echo_sfx):
		_echo_sfx.stop()


func _physics_process(delta: float) -> void:
	_step(delta)


## The ring's radius now, metres.
func radius() -> float:
	return weapon.ping_radius_m * clampf(_age / weapon.ping_ring_s, 0.0, 1.0)


## Seconds since it went out.
func age() -> float:
	return _age


## The daemons it has met, in the order met.
func met_daemons() -> Array[Node3D]:
	return _met


func ended() -> bool:
	return _ended


func _step(delta: float) -> void:
	if _ended:
		return
	_age += delta
	var r := radius()
	_meet(r)
	var strength := 1.0 if _age <= weapon.ping_ring_s else clampf(1.0 - (_age - weapon.ping_ring_s) / FADE_S, 0.0, 1.0)
	for node in [_floor, _wall]:
		node.set_instance_shader_parameter(&"radius_m", r)
		node.set_instance_shader_parameter(&"reach_m", weapon.ping_radius_m)
		node.set_instance_shader_parameter(&"strength", strength)
	_wall.scale = Vector3(maxf(r, 0.01), WALL_M, maxf(r, 0.01))
	if _age >= weapon.ping_ring_s + FADE_S:
		_ended = true
		finished.emit(_met.size())
		queue_free()


## Every live daemon of this pulse's own arena whose middle the ring has reached, met once each; and
## (I1) hunter ICE, staggered the same way when the ring catches it mid-tell; and (C29) the hunter, the
## nodes and Black ICE outlined as a daemon is.
func _meet(r: float) -> void:
	var scope := get_parent()
	if scope == null:
		return
	var fx := ParticleFx.of(self)
	for dummy in get_tree().get_nodes_in_group(TARGET_GROUP):
		if not scope.is_ancestor_of(dummy) or not dummy.has_method("art_node") or _met.has(dummy) or not dummy.is_alive():
			continue
		var middle: Vector3 = dummy.threat_point()
		if center.distance_to(middle) > r:
			continue
		_met.append(dummy)
		if reveals and dummy.art_node() != null:
			PingReveal.of(dummy.art_node(), dummy.tag_text).light(weapon.reveal_s, weapon.reveal_fade_s)
		if deciding:
			var director := DaemonDirector.of(dummy)
			if director != null:
				director.pinged(dummy, center)
		if fx != null:
			fx.blast(middle, Palette.skin_body(_skin()), MET_BURST_M)
		if not _echoed and _echo_sfx != null and _echo_sfx.stream != null:
			_echoed = true
			_echo_sfx.global_position = middle
			_echo_sfx.play()
		met.emit(dummy)
	# ICE (I1): a ping meeting the hunter mid-tell staggers it as it does a daemon; and since C29 the hunter,
	# the nodes and Black ICE are outlined through the level as a daemon is (the walls stand in plain sight).
	var ice := IceDirector.of(self)
	if ice == null:
		return
	for piece in ice.pieces():
		if not is_instance_valid(piece) or piece is IceBarrier or not piece.is_alive() or _met.has(piece) or not scope.is_ancestor_of(piece):
			continue
		var middle: Vector3 = piece.aim_point()
		if center.distance_to(middle) > r:
			continue
		_met.append(piece)
		if reveals and piece.art != null:
			PingReveal.of(piece.art, piece.tag_text).light(weapon.reveal_s, weapon.reveal_fade_s)
		if piece == ice.hunter and deciding and ice.decides():
			piece.brain.pinged(center, ice.daemons)
		if fx != null:
			fx.blast(middle, Palette.skin_body(_skin()), MET_BURST_M)
		if not _echoed and _echo_sfx != null and _echo_sfx.stream != null:
			_echoed = true
			_echo_sfx.global_position = middle
			_echo_sfx.play()


static func _floor_shape() -> PlaneMesh:
	if _floor_mesh == null:
		_floor_mesh = PlaneMesh.new()
		_floor_mesh.size = Vector2(2.0, 2.0)
	return _floor_mesh


static func _wall_shape() -> CylinderMesh:
	if _wall_mesh == null:
		_wall_mesh = CylinderMesh.new()
		_wall_mesh.top_radius = 1.0
		_wall_mesh.bottom_radius = 1.0
		_wall_mesh.height = 1.0
		_wall_mesh.radial_segments = 96
		_wall_mesh.rings = 1
		_wall_mesh.cap_top = false
		_wall_mesh.cap_bottom = false
	return _wall_mesh


## The pinger's skin of ping (C33): the ring, its streaks and the bursts where it meets something are its; the
## outlines it leaves stay ping's own lime (scripts/weapons/ping_reveal.gd), a state that reads the same for all.
func _skin() -> String:
	var skin = weapon.get("light_skin") if weapon != null else null
	return skin if skin is String else "lime"


static func _look_of(skin: String, wall: bool) -> ShaderMaterial:
	var key := "%s/%s" % [skin, "wall" if wall else "floor"]
	if not _materials.has(key):
		_materials[key] = _look(wall, Palette.skin_body(skin), Palette.skin_beam(skin))
	return _materials[key]


static func _look(wall: bool, color: Color, front: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WaveShader
	m.set_shader_parameter("wall", wall)
	m.set_shader_parameter("color", color)
	m.set_shader_parameter("front_color", front)
	m.set_shader_parameter("front_m", FRONT_M)
	return m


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
