extends RefCounted
## Short-lived visual effects for every hitscan weapon (Terminal Cannon, SIGTERM pellets, SIGKILL rail):
## layered energy beam (hot core spine + outer translucent energy sheath + pulse + rail shock rings),
## crossed-fin directional star muzzle flash + light, and oriented impact shock ring + quality-scaled
## sparks. Every tunable comes from the weapon's resource and every colour from palette.gd through the
## weapon's light skin (C16); plain WeaponTuning gets the cannon's teal and mint.
##
## Upgraded (PERF-04 + CRAFT-01 + WP-VP-03): beams, muzzle star flashes, and impact shock rings share
## compiled ShaderMaterials driven by per-instance uniforms (zero per-shot material allocations), spark
## meshes/materials/ramps are cached statically, CPUParticles3D scales cleanly with ParticleFx.share()
## (kept minimal when GPU ParticleFx is active), and _basis_with_up guards against zero-length normals.
## Effects are cosmetic only and never touch anything outside the game.

const Palette = preload("res://scripts/palette.gd")
const Weapon = preload("res://scripts/weapon_tuning.gd")
const BeamShader = preload("res://shaders/weapon_beam.gdshader")
const ImpactShader = preload("res://shaders/weapon_impact.gdshader")
const MuzzleShader = preload("res://shaders/weapon_muzzle.gdshader")

## Every effect node joins this group, so tests can count what is still alive.
const FX_GROUP := &"cannon_fx"

# Geometry, not tunables.
const HALF := 0.5
const QUARTER_TURN := PI / 2.0
const NEAR_PARALLEL := 0.98
const SPARK_MATS_CAP := 32

static var _beam_mat: ShaderMaterial
static var _impact_mat: ShaderMaterial
static var _muzzle_mat: ShaderMaterial
static var _muzzle_mesh: ArrayMesh
static var _impact_quad: QuadMesh
static var _spark_ramp: Gradient
static var _spark_meshes: Dictionary = {}
static var _spark_mats: Dictionary = {}


## Layered glowing energy beam from the barrel to where the shot ended, fading out cleanly.
## Child 0 stays the primary CylinderMesh sized to (w.beam_radius, length) for cannon_test & rail_test.
static func spawn_beam(root: Node, start: Vector3, finish: Vector3, w: Weapon) -> void:
	# A beam with no impact of its own (a remote player's shot) sparks where it ends (A4).
	var fx := ParticleFx.of(root)
	if fx != null:
		fx.beam_end(start, finish, _beam_color(w), w.fire_range)
	var length := start.distance_to(finish)
	if length < w.beam_min_length:
		return
	var pivot := _effect_root(root, "CannonBeam")
	pivot.global_position = start.lerp(finish, HALF)
	var dir := (finish - start) / length
	var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < NEAR_PARALLEL else Vector3.RIGHT
	pivot.look_at(finish, up)

	var color := _beam_color(w)
	var style := _beam_style(w)
	var mat := _beam_material()

	# Primary beam cylinder (Child 0: exact radius & length pinned by cannon_test.gd and rail_test.gd).
	var cyl := CylinderMesh.new()
	cyl.top_radius = w.beam_radius
	cyl.bottom_radius = w.beam_radius
	cyl.height = length
	cyl.radial_segments = w.beam_sides
	cyl.cap_top = false
	cyl.cap_bottom = false
	var beam := _mesh(cyl, mat)
	beam.rotation.x = QUARTER_TURN  # cylinder axis Y onto the pivot's -Z
	beam.set_instance_shader_parameter(&"beam_color", color)
	beam.set_instance_shader_parameter(&"age", 0.0)
	beam.set_instance_shader_parameter(&"energy", w.beam_energy)
	beam.set_instance_shader_parameter(&"length_m", length)
	beam.set_instance_shader_parameter(&"style", style)
	pivot.add_child(beam)

	# Outer translucent energy sheath for single-shot cannons and railguns (skip on multi-pellet bursts).
	var sheath: MeshInstance3D = null
	if style < 1.5:
		var outer := CylinderMesh.new()
		outer.top_radius = w.beam_radius * 2.1
		outer.bottom_radius = w.beam_radius * 2.1
		outer.height = length
		outer.radial_segments = maxi(w.beam_sides, 6)
		outer.cap_top = false
		outer.cap_bottom = false
		sheath = _mesh(outer, mat)
		sheath.rotation.x = QUARTER_TURN
		sheath.set_instance_shader_parameter(&"beam_color", color)
		sheath.set_instance_shader_parameter(&"age", 0.0)
		sheath.set_instance_shader_parameter(&"energy", minf(w.beam_energy * 0.42, 1.4))
		sheath.set_instance_shader_parameter(&"length_m", length)
		sheath.set_instance_shader_parameter(&"style", style)
		pivot.add_child(sheath)

	var tween := pivot.create_tween()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(beam):
			beam.set_instance_shader_parameter(&"age", t)
		if sheath != null and is_instance_valid(sheath):
			sheath.set_instance_shader_parameter(&"age", t)
	, 0.0, 1.0, w.beam_lifetime)
	tween.tween_callback(pivot.queue_free)


## Directional crossed-fin star flash at the barrel plus a light, both gone in a blink.
static func spawn_muzzle_flash(muzzle: Node3D, w: Weapon, tint: Color = Color.TRANSPARENT) -> void:
	var flash := _effect_root(muzzle, "MuzzleFlash")
	# `tint`, when given (root's red while overcharged, C22), colours the flash and its light.
	var tinted := tint.a > 0.0
	var color := tint if tinted else _beam_color(w)
	var star := _mesh(_muzzle_star_mesh(), _muzzle_material())
	star.scale = Vector3.ONE * maxf(w.muzzle_flash_radius * 2.4, 0.05)
	star.rotation.z = fmod(float(Engine.get_physics_frames()) * 1.17, TAU)
	star.set_instance_shader_parameter(&"flash_color", color)
	star.set_instance_shader_parameter(&"age", 0.0)
	star.set_instance_shader_parameter(&"energy", minf(w.muzzle_flash_energy, 3.0))
	flash.add_child(star)

	var light := OmniLight3D.new()
	light.light_color = tint if tinted else _body_color(w)
	light.light_energy = w.muzzle_light_energy
	light.omni_range = w.muzzle_light_range
	light.shadow_enabled = false
	flash.add_child(light)
	# Placed in the world, not scaled with a viewmodel's fixed projection (A4), so it reaches as
	# far as its range says: a scaled light's reach is scaled with it.
	light.top_level = true
	light.global_position = muzzle.global_position

	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(star):
			star.set_instance_shader_parameter(&"age", t)
	, 0.0, 1.0, w.muzzle_flash_lifetime)
	tween.tween_property(light, "light_energy", 0.0, w.muzzle_flash_lifetime)
	tween.chain().tween_callback(flash.queue_free)
	# The family's GPU burst (A4), when the muzzle is a model's.
	ParticleFx.fire_muzzle(muzzle, tint)


## Oriented impact shock ring and quality-scaled spark burst where the shot landed. The node's +Y
## points along the surface normal, so sparks fly off the surface. Hostile hits spark amber, the
## world in the weapon's beam colour (mint for the cannon).
static func spawn_impact(root: Node, point: Vector3, normal: Vector3, hostile: bool, w: Weapon) -> void:
	var impact := _effect_root(root, "CannonImpact")
	impact.global_transform = Transform3D(_basis_with_up(normal), point)
	var color := Palette.HOSTILE_AMBER if hostile else _beam_color(w)

	# Crisp expanding impact shock ring + core flash lying flat against the hit surface.
	var ring := _mesh(_impact_quad_mesh(), _impact_material())
	ring.position = Vector3(0.0, 0.03, 0.0)
	ring.rotation.x = -QUARTER_TURN
	var ring_size := maxf(w.impact_flash_radius * w.impact_flash_grow * 4.2, 0.28)
	ring.scale = Vector3.ONE * ring_size
	ring.set_instance_shader_parameter(&"impact_color", color)
	ring.set_instance_shader_parameter(&"age", 0.0)
	ring.set_instance_shader_parameter(&"energy", minf(w.impact_flash_energy, 3.2))
	impact.add_child(ring)

	# The GPU sparks and, off a daemon, its derezz bits (A4), when the arena has its particle pool.
	var fx := ParticleFx.of(root)
	if fx != null:
		fx.impact(point, normal, hostile, _beam_color(w))

	# Lightweight CPUParticles3D using cached mesh/material/gradient and scaled by ParticleFx.share()
	# (kept minimal when GPU ParticleFx already handles the main burst, while keeping Sparks intact for tests).
	var sparks := CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.one_shot = true
	sparks.explosiveness = 1.0
	var base_count := mini(w.spark_count, 4) if fx != null else w.spark_count
	sparks.amount = maxi(1, roundi(float(base_count) * ParticleFx.share()))
	sparks.lifetime = w.spark_lifetime
	sparks.direction = Vector3.UP
	sparks.spread = w.spark_spread_degrees
	sparks.initial_velocity_min = w.spark_speed_min
	sparks.initial_velocity_max = w.spark_speed_max
	sparks.gravity = Vector3.DOWN * w.spark_gravity
	sparks.mesh = _spark_mesh_of(w.spark_size)
	sparks.material_override = _spark_material_of(color, w.spark_energy)
	sparks.color_ramp = _spark_fade_ramp()
	sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	impact.add_child(sparks)
	sparks.emitting = true

	var tween := impact.create_tween()
	tween.tween_method(func(t: float) -> void:
		if is_instance_valid(ring):
			ring.set_instance_shader_parameter(&"age", t)
	, 0.0, 1.0, w.impact_flash_lifetime)
	var tail := maxf(w.spark_lifetime - w.impact_flash_lifetime, 0.0)
	if tail > 0.0:
		tween.tween_interval(tail)
	tween.tween_callback(impact.queue_free)


## Beam visual class: 1.0 SIGKILL rail, 2.0 scatter pellet, 0.0 pulse cannon.
static func _beam_style(w: Weapon) -> float:
	if w.beam_style >= 0.0:
		return clampf(w.beam_style, 0.0, 2.0)
	if w.beam_lifetime >= 0.4 or bool(w.get("pierce")):
		return 1.0
	var pellets = w.get("pellet_count")
	if pellets is int and pellets > 1:
		return 2.0
	return 0.0


static func _beam_material() -> ShaderMaterial:
	if _beam_mat == null:
		_beam_mat = ShaderMaterial.new()
		_beam_mat.shader = BeamShader
	return _beam_mat


static func _impact_material() -> ShaderMaterial:
	if _impact_mat == null:
		_impact_mat = ShaderMaterial.new()
		_impact_mat.shader = ImpactShader
	return _impact_mat


static func _muzzle_material() -> ShaderMaterial:
	if _muzzle_mat == null:
		_muzzle_mat = ShaderMaterial.new()
		_muzzle_mat.shader = MuzzleShader
	return _muzzle_mat


static func _impact_quad_mesh() -> QuadMesh:
	if _impact_quad == null:
		_impact_quad = QuadMesh.new()
		_impact_quad.size = Vector2.ONE
	return _impact_quad


## Cached 3-plane crossed-fin directional star mesh for crisp muzzle flashes (no white sphere blob).
static func _muzzle_star_mesh() -> ArrayMesh:
	if _muzzle_mesh != null:
		return _muzzle_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var quads := [
		[Vector3(-0.5, -0.5, 0.0), Vector3(0.5, -0.5, 0.0), Vector3(0.5, 0.5, 0.0), Vector3(-0.5, 0.5, 0.0)],
		[Vector3(-0.45, 0.0, 0.0), Vector3(0.45, 0.0, 0.0), Vector3(0.45, 0.0, -1.2), Vector3(-0.45, 0.0, -1.2)],
		[Vector3(0.0, -0.45, 0.0), Vector3(0.0, 0.45, 0.0), Vector3(0.0, 0.45, -1.2), Vector3(0.0, -0.45, -1.2)],
	]
	var uvs := [Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)]
	for q in quads:
		for idx in [0, 1, 2, 0, 2, 3]:
			st.set_uv(uvs[idx])
			st.add_vertex(q[idx])
	_muzzle_mesh = st.commit()
	return _muzzle_mesh


static func _spark_mesh_of(size: float) -> BoxMesh:
	var key := roundi(size * 1000.0)
	if not _spark_meshes.has(key):
		var m := BoxMesh.new()
		m.size = Vector3.ONE * size
		_spark_meshes[key] = m
	return _spark_meshes[key]


static func _spark_material_of(color: Color, energy: float) -> StandardMaterial3D:
	var key := "%s:%.2f" % [color.to_html(false), energy]
	if _spark_mats.has(key):
		return _spark_mats[key]
	var mat := Palette.unlit_glow(color, energy)
	mat.vertex_color_use_as_albedo = true
	if _spark_mats.size() < SPARK_MATS_CAP:
		_spark_mats[key] = mat
	return mat


static func _spark_fade_ramp() -> Gradient:
	if _spark_ramp == null:
		_spark_ramp = Palette.fade_out_ramp()
	return _spark_ramp


## The weapon's light skin colours; the cannon's for a plain WeaponTuning.
static func _beam_color(w: Weapon) -> Color:
	return w.call("skin_beam") if w.has_method("skin_beam") else Palette.MINT


static func _body_color(w: Weapon) -> Color:
	return w.call("skin_body") if w.has_method("skin_body") else Palette.TEAL


static func _effect_root(parent: Node, effect_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = effect_name
	node.add_to_group(FX_GROUP)
	parent.add_child(node)
	return node


static func _mesh(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


## Right-handed basis whose +Y is `up`; safely falls back to Vector3.UP on zero/degenerate normals.
static func _basis_with_up(up: Vector3) -> Basis:
	var y := up.normalized() if up.length_squared() > 1e-8 else Vector3.UP
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < NEAR_PARALLEL else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y)
	return Basis(x, y, z)
