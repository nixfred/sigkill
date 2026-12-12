class_name ShaderWarmup
extends Node3D
## Unified Zero-Hitch Pipeline Warmup v2 (PERF-02 + CRAFT-03): compiles combat spatial shaders,
## MultiMesh instanced variants, GPUParticles3D compute+draw pairs (including FreezeBeam._spray and
## ParticleFx variants), CanvasItem screen/post/ability shaders, and shared StandardMaterial3D feature
## combinations on arena load so first weapon/ability use never stalls the main thread.
##
## On the first frame with a camera it hangs one tiny under-a-pixel quad per material in materials()
## (exposed via quads() for tests/shader_warmup_test.gd) PLUS lightweight extra warmup nodes for
## MultiMesh, GPUParticles3D, CanvasItem, and extra StandardMaterial3D variants (all freed cleanly on
## finish or _exit_tree with zero orphan nodes). Headless, or with no camera after GIVE_UP_FRAMES, it
## frees itself and draws nothing. Uses preload() exclusively (zero runtime load(), zero Time.get).

## Every combat/ability/mode spatial shader drawn mid-gameplay, preloaded (nothing loaded at run time).
## tests/shader_warmup_test.gd checks that each is a spatial shader and that every shader under
## scripts/weapons/ and scripts/fx/frost_look.gd is listed.
const SHADERS: Array[Shader] = [
	preload("res://shaders/freeze_beam.gdshader"),
	preload("res://shaders/frost_crust.gdshader"),
	preload("res://shaders/pipe_arc.gdshader"),
	preload("res://shaders/ping_wave.gdshader"),
	preload("res://shaders/ping_reveal.gdshader"),
	preload("res://shaders/dev_null_lens.gdshader"),
	preload("res://shaders/dev_null_disc.gdshader"),
	preload("res://shaders/dev_null_debris.gdshader"),
	preload("res://shaders/dev_null_floor.gdshader"),
	preload("res://shaders/sighup_wave.gdshader"),
	preload("res://shaders/sighup_curtain.gdshader"),
	preload("res://shaders/derezz_voxel.gdshader"),
	preload("res://shaders/breaker_mark.gdshader"),
	preload("res://shaders/ice_field.gdshader"),
	preload("res://shaders/vision_glyphs.gdshader"),
	preload("res://shaders/refused_ripple.gdshader"),
	preload("res://shaders/ice_crystal.gdshader"),
	preload("res://shaders/visor_line.gdshader"),
	preload("res://shaders/visor_node.gdshader"),
	preload("res://shaders/visor_pillar.gdshader"),
	preload("res://shaders/light_outline.gdshader"),
	preload("res://shaders/conceal_cell.gdshader"),
	preload("res://shaders/key_window.gdshader"),
	preload("res://shaders/parent_thread.gdshader"),
	preload("res://shaders/neon_edge.gdshader"),
	preload("res://shaders/daemon_armor.gdshader"),
	preload("res://shaders/daemon_shell.gdshader"),
	preload("res://shaders/daemon_core.gdshader"),
	preload("res://shaders/daemon_split.gdshader"),
	preload("res://shaders/weapon_beam.gdshader"),
	preload("res://shaders/weapon_impact.gdshader"),
	preload("res://shaders/weapon_muzzle.gdshader"),
	preload("res://shaders/ruins_core.gdshader"),
]

## Spatial shaders drawn via MultiMeshInstance3D in-game (distinct Forward+ instanced Vulkan pipelines).
const MULTIMESH_SHADERS: Array[Shader] = [
	preload("res://shaders/frost_crust.gdshader"),
	preload("res://shaders/derezz_voxel.gdshader"),
	preload("res://shaders/light_outline.gdshader"),
	preload("res://shaders/daemon_armor.gdshader"),
	preload("res://shaders/daemon_shell.gdshader"),
	preload("res://shaders/daemon_core.gdshader"),
	preload("res://shaders/ice_crystal.gdshader"),
	preload("res://shaders/ping_reveal.gdshader"),
]

## Hidden CanvasItem post/ability/mode screen shaders compiled via tiny invisible 2x2 ColorRects.
const CANVAS_SHADERS: Array[Shader] = [
	preload("res://shaders/sigstop_look.gdshader"),
	preload("res://shaders/sighup_glitch.gdshader"),
	preload("res://shaders/damage_vignette.gdshader"),
	preload("res://shaders/screen_post.gdshader"),
	preload("res://shaders/colorblind_safe.gdshader"),
	preload("res://shaders/scene_tear.gdshader"),
	preload("res://shaders/workspace_slide.gdshader"),
	preload("res://shaders/net_speed.gdshader"),
]

const DevNullLook = preload("res://scripts/weapons/dev_null_look.gd")
const Palette = preload("res://scripts/palette.gd")
const NODE_NAME := "ShaderWarmup"
## The quads' side and how far in front of the camera they hang, metres: a fifth of a millimetre at half a metre is
## well under a pixel at any field of view the settings allow.
const QUAD_M := 0.0002
const AHEAD_M := 0.5
## Drawn frames the quads are held for, and frames waited for a camera before giving up.
const HOLD_FRAMES := 2
const GIVE_UP_FRAMES := 30

## True when nothing is drawn (a headless run), so it frees itself at once; the checks turn it off to see the quads.
var headless := DisplayServer.get_name() == "headless"

var _quads: Array[MeshInstance3D] = []
var _extras: Array[Node] = []
var _held := 0
var _waited := 0


func _init() -> void:
	name = NODE_NAME


func _process(_delta: float) -> void:
	if not _quads.is_empty():
		_held += 1
		if _held >= HOLD_FRAMES:
			queue_free()
		return
	var camera := get_viewport().get_camera_3d() if not headless else null
	if camera == null:
		_waited += 1
		if headless or _waited >= GIVE_UP_FRAMES:
			queue_free()
		return
	var quad := QuadMesh.new()
	quad.size = Vector2(QUAD_M, QUAD_M)
	for material in materials():
		var m := MeshInstance3D.new()
		m.mesh = quad
		m.material_override = material
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(0.0, 0.0, -AHEAD_M)
		camera.add_child(m)
		_quads.append(m)
	_warm_extra_standard_materials(camera, quad)
	_warm_multimeshes(camera, quad)
	_warm_gpu_particles(camera, quad)
	_warm_canvas_shaders()


## A material per listed shader, plus /dev/null's two and GlitchBolt's two (exact SHADERS.size() + 4 pinned by tests).
static func materials() -> Array[Material]:
	var all: Array[Material] = []
	for shader in SHADERS:
		var material := ShaderMaterial.new()
		material.shader = shader
		all.append(material)
	all.append(DevNullLook.glass_material())
	all.append(DevNullLook.nothing_material())
	all.append_array(GlitchBolt.materials())
	return all


## Extra StandardMaterial3D feature combinations used mid-combat (DerezzFx additive flash, CannonFx
## vertex-colored sparks, LightTrails unshaded double-sided alpha, FreezeBeam/ForkVolley glow).
func _warm_extra_standard_materials(camera: Camera3D, quad: QuadMesh) -> void:
	var derezz_flash := Palette.unlit_glow(Palette.FLASH, 2.0)
	derezz_flash.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var spark_mat := Palette.unlit_glow(Palette.MINT, 2.0)
	spark_mat.vertex_color_use_as_albedo = true
	var frost_glow := Palette.glow(Palette.FROST, 2.0)
	var extra_mats: Array[Material] = [derezz_flash, spark_mat, Palette.trail_material(), frost_glow]
	for mat in extra_mats:
		var m := MeshInstance3D.new()
		m.mesh = quad
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.position = Vector3(0.0, 0.0, -AHEAD_M)
		camera.add_child(m)
		_extras.append(m)


## 1-instance MultiMeshInstance3D warmup for instanced spatial shaders (distinct Forward+ pipeline vs MeshInstance3D).
func _warm_multimeshes(camera: Camera3D, quad: QuadMesh) -> void:
	for shader in MULTIMESH_SHADERS:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		mm.mesh = quad
		mm.instance_count = 1
		mm.set_instance_transform(0, Transform3D.IDENTITY)
		mm.set_instance_custom_data(0, Color(0.25, 0.5, 1.0, 0.0))
		mm.set_instance_color(0, Color(1.0, 1.0, 1.0, 1.0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(0.0, 0.0, -AHEAD_M)
		camera.add_child(mi)
		_extras.append(mi)


## 1-particle GPUParticles3D warmup covering FreezeBeam._spray (opaque PBR glow + BoxMesh + 3D rotation)
## and ParticleFx billboard streak / tumbling cube compute+draw variants.
func _warm_gpu_particles(camera: Camera3D, quad: QuadMesh) -> void:
	var box := BoxMesh.new()
	box.size = Vector3.ONE * QUAD_M
	# 1) FreezeBeam._spray feature pair: opaque PBR glow + BoxMesh + 3D rotation.
	var spray_proc := ParticleProcessMaterial.new()
	spray_proc.use_rotation_3d = true
	spray_proc.rotation_3d_min = -Vector3.ONE * 180.0
	spray_proc.rotation_3d_max = Vector3.ONE * 180.0
	spray_proc.damping_min = 1.0
	spray_proc.damping_max = 2.0
	_spawn_warmup_particles(camera, spray_proc, box, Palette.glow(Palette.FROST, 2.0), GPUParticles3D.TRANSFORM_ALIGN_DISABLED)
	# 2) ParticleFx billboard streak feature pair: additive vertex-color quad + velocity billboard.
	var add_draw := StandardMaterial3D.new()
	add_draw.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	add_draw.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_draw.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	add_draw.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	add_draw.cull_mode = BaseMaterial3D.CULL_DISABLED
	add_draw.vertex_color_use_as_albedo = true
	var streak_proc := ParticleProcessMaterial.new()
	streak_proc.damping_min = 1.0
	streak_proc.damping_max = 2.0
	_spawn_warmup_particles(camera, streak_proc, quad, add_draw, GPUParticles3D.TRANSFORM_ALIGN_Z_BILLBOARD_Y_TO_VELOCITY)
	# 3) ParticleFx 3D tumbling cube feature pair: BoxMesh + 3D rotation + angular velocity.
	var cube_proc := ParticleProcessMaterial.new()
	cube_proc.use_rotation_3d = true
	cube_proc.use_rotation_velocity_3d = true
	_spawn_warmup_particles(camera, cube_proc, box, add_draw, GPUParticles3D.TRANSFORM_ALIGN_DISABLED)


func _spawn_warmup_particles(camera: Camera3D, proc: ParticleProcessMaterial, draw_mesh: Mesh, draw_mat: Material, align: GPUParticles3D.TransformAlign) -> void:
	var p := GPUParticles3D.new()
	p.amount = 1
	p.lifetime = 0.2
	p.one_shot = true
	p.explosiveness = 1.0
	p.local_coords = true
	p.process_material = proc
	p.draw_pass_1 = draw_mesh
	p.material_override = draw_mat
	p.transform_align = align
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(-Vector3.ONE, Vector3.ONE * 2.0)
	p.position = Vector3(0.0, 0.0, -AHEAD_M)
	p.emitting = true
	camera.add_child(p)
	_extras.append(p)


## Tiny 2x2 near-transparent ColorRects on a temporary CanvasLayer to compile CanvasItem post/ability shaders.
func _warm_canvas_shaders() -> void:
	var layer := CanvasLayer.new()
	layer.name = "CanvasWarmup"
	layer.layer = -10
	for shader in CANVAS_SHADERS:
		var rect := ColorRect.new()
		rect.position = Vector2.ZERO
		rect.size = Vector2(2.0, 2.0)
		rect.modulate = Color(1.0, 1.0, 1.0, 0.004)
		rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = shader
		rect.material = mat
		layer.add_child(rect)
	add_child(layer)
	_extras.append(layer)


## The quads and extra warmup nodes go with it, wherever they hang.
func _exit_tree() -> void:
	for m in _quads:
		if is_instance_valid(m):
			m.queue_free()
	_quads.clear()
	for node in _extras:
		if is_instance_valid(node):
			node.queue_free()
	_extras.clear()


## The quads it holds now, for the checks (exact SHADERS.size() + 4).
func quads() -> Array[MeshInstance3D]:
	return _quads


## The extra MultiMesh/GPUParticles3D/CanvasItem/StandardMaterial3D warmup nodes, for diagnostics/checks.
func extras() -> Array[Node]:
	return _extras
