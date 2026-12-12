extends Node3D
## Another player, as seen on this machine (C13): a placeholder body in the player side's
## neon, built in code from the palette, with a name tag. It never reads input and never
## collides; the session (scripts/net/net_session.gd) feeds it the positions it receives.
##
## Movement is smoothed by snapshot interpolation: every received position is kept with
## the local time it arrived, and the avatar is drawn `interp_delay_ms` behind the newest
## one, gliding between the two samples around that moment. When positions stop coming
## it keeps going on the last velocity for at most `extrapolate_max_ms`, then holds still.
## Hidden until the first position arrives.
##
## Combat (C14): a hit volume on the targets layer, which rays hit and nothing walks into
## (players collide with the world layer only), carrying the player's id for the host's
## raycast. die() plays the derezz effect (the dummies' own) and hides the avatar; revive()
## brings it back at the spawn. While protected, the body's edges glow mint instead of teal.
##
## chmod 000 (C29): the host's word on this player's freeze meter (take_frost()) shows as a frost crust
## creeping up the body, whole and bright with "PERMISSION DENIED" over it while frozen
## (scripts/fx/frost_look.gd); its freeze beam, when it runs one, is drawn from its body along its aim to
## where the host's beam ticks end (beam_to(), scripts/weapons/freeze_beam.gd).
##
## pipe | (C30): its chains, when it runs any, are drawn from its body along its aim, link to link through
## the points the host's shot message gives (pipe_to(), scripts/weapons/pipe_arc.gd), made once.

const Palette = preload("res://scripts/palette.gd")
const DerezzFx = preload("res://scripts/derezz_fx.gd")
const DerezzTuning = preload("res://scripts/derezz_tuning.gd")
const DEREZZ_PATH := "res://resources/derezz.tres"
const WeaponDefScript = preload("res://scripts/weapons/weapon_def.gd")
## The targets physics layer (3), the dummies' layer: hit by the cannon, walked through.
const HIT_LAYER := 4
const HIT_RADIUS := 0.4
const HIT_HEIGHT := 1.8

const BODY_RADIUS := 0.4
const BODY_HEIGHT := 1.5
const VISOR_SIZE := Vector3(0.5, 0.12, 0.3)
const VISOR_SLIT_SIZE := Vector3(0.52, 0.065, 0.12)
const VISOR_COWL_SIZE := Vector3(0.54, 0.16, 0.24)
const VISOR_HEIGHT := 0.55
const VISOR_FORWARD := -0.28
const VISOR_ENERGY := 3.2
const WEAPON_OFFSET := Vector3(0.36, -0.22, -0.34)
const WEAPON_ENERGY := 2.8
const WEAPON_ROOT_ENERGY := 4.0
const HIT_FLASH_S := 0.14
const HIT_FLASH_ENERGY := 6.0
const TAG_HEIGHT := 1.25
const FEET := 0.9
## The tag's mark for a player who is root (C22).
const ROOT_TAG := "  root#"
## Samples are kept back to the one just before the drawn moment, whatever the delay and
## the rate; this cap only bounds memory against a flood.
const SAMPLES_LAST := 256
## The most a sequence number may jump past the last one accepted: packets lost for over
## eight minutes at 20 a second. A bigger jump is one bad packet, dropped, so it can never
## put the real stream behind it. The first sample sets the baseline, whatever its number.
const SEQ_JUMP_LAST := 10000
## Sequence numbers are counted up from 1 and never reach this; anything at or past it is
## no sequence number at all, and the session refuses it before it gets here.
const SEQ_LAST := 2147483647
## A sample's shape: {t, pos, yaw, pitch, vel}.

## The id the host knows this player by; the hit volume carries it for the raycast.
var player_id := 0:
	set(value):
		player_id = value
		if _hit != null:
			_hit.set_meta("player_id", value)
## Shown above the body, with the health.
var player_name := "player":
	set(value):
		player_name = value
		_retag()
var health := 100.0:
	set(value):
		var prev := health
		health = value
		_retag()
		if visible and not dead and _body != null and value < prev and value > 0.0:
			flash_hit()
var dead := false
## Root (C22), from the host's word: the visor glows root's red and the tag says "root#".
var root := false
var protected := false:
	set(value):
		protected = value
		_sync_body_edge()
## Seconds the avatar is drawn behind the newest sample.
var interp_delay_s := 0.1
## Longest it moves on its last velocity with no new sample.
var extrapolate_max_s := 0.2
## Samples received, oldest first.
var samples: Array = []
## Received samples, and samples dropped as older than one already here.
var received := 0
var dropped := 0

var _clock := 0.0
var _last_seq := -1
var _body: MeshInstance3D
var _head: Node3D
var _visor: MeshInstance3D
var _crest_mat: StandardMaterial3D
var _weapon: Node3D
var _weapon_mat: StandardMaterial3D
var _weapon_color: Color = Palette.TEAL
var _hit_flash := 0.0
var _freeze_skin := ""
var _chain_skin := ""
var _tag: Label3D
var _hit: StaticBody3D
var _hit_shape: CollisionShape3D
## Its freeze meter, the host's word (C29), its frost on screen and its beam once it has run one.
var frost: Frost = Frost.new(Frost.Kind.PLAYER)
var _frost_look: FrostLook
var _beam: Node3D
var _pipe: PipeArc


func _ready() -> void:
	var hex := CylinderMesh.new()
	hex.radial_segments = 6
	hex.top_radius = BODY_RADIUS
	hex.bottom_radius = BODY_RADIUS
	hex.height = BODY_HEIGHT
	_body = MeshInstance3D.new()
	_body.name = "Body"
	_body.mesh = hex
	_body.material_override = Palette.ally_material(BODY_RADIUS, BODY_HEIGHT)
	# The avatar's origin is the other player's: the centre of a 1.8 m capsule. Feet at -0.9.
	_body.position.y = BODY_HEIGHT * 0.5 - FEET
	add_child(_body)
	var metal_dark := StandardMaterial3D.new()
	metal_dark.albedo_color = Palette.GUNMETAL
	metal_dark.metallic = Palette.VIEWMODEL_METALLIC
	metal_dark.roughness = Palette.VIEWMODEL_ROUGHNESS
	var metal_plate := StandardMaterial3D.new()
	metal_plate.albedo_color = Palette.GUNMETAL_LIGHT
	metal_plate.metallic = Palette.VIEWMODEL_METALLIC
	metal_plate.roughness = Palette.VIEWMODEL_PLATE_ROUGHNESS
	_crest_mat = Palette.glow(Palette.TEAL, 2.4)
	# Subtle shoulder yoke and glowing chest core stripe so silhouettes pop in fast firefights.
	var collar := MeshInstance3D.new()
	collar.name = "Collar"
	var collar_box := BoxMesh.new()
	collar_box.size = Vector3(BODY_RADIUS * 1.9, 0.10, BODY_RADIUS * 1.05)
	collar.mesh = collar_box
	collar.material_override = metal_plate
	collar.position = Vector3(0.0, BODY_HEIGHT * 0.42, 0.0)
	collar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(collar)
	var stripe := MeshInstance3D.new()
	stripe.name = "CoreStripe"
	var stripe_box := BoxMesh.new()
	stripe_box.size = Vector3(0.09, 0.52, 0.04)
	stripe.mesh = stripe_box
	stripe.material_override = _crest_mat
	stripe.position = Vector3(0.0, 0.14, -BODY_RADIUS * 0.87)
	stripe.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(stripe)
	_head = Node3D.new()
	_head.name = "Head"
	_head.position.y = VISOR_HEIGHT
	add_child(_head)
	# Armored dark visor cowl framing a razor-sharp neon visor slit and helmet crest.
	var cowl := MeshInstance3D.new()
	cowl.name = "VisorCowl"
	var cowl_box := BoxMesh.new()
	cowl_box.size = VISOR_COWL_SIZE
	cowl.mesh = cowl_box
	cowl.material_override = metal_dark
	cowl.position = Vector3(0.0, 0.0, VISOR_FORWARD + 0.03)
	cowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(cowl)
	var box := BoxMesh.new()
	box.size = VISOR_SLIT_SIZE
	_visor = MeshInstance3D.new()
	_visor.name = "Visor"
	_visor.mesh = box
	_visor.material_override = Palette.glow(Palette.MINT, VISOR_ENERGY)
	_visor.position = Vector3(0.0, 0.0, VISOR_FORWARD - 0.06)
	_visor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(_visor)
	var crest := MeshInstance3D.new()
	crest.name = "Crest"
	var crest_box := BoxMesh.new()
	crest_box.size = Vector3(0.36, 0.025, 0.14)
	crest.mesh = crest_box
	crest.material_override = _crest_mat
	crest.position = Vector3(0.0, 0.095, VISOR_FORWARD + 0.01)
	crest.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_head.add_child(crest)
	# Distinct right-side weapon-barrel indicator pitching with the opponent's aim.
	_weapon = Node3D.new()
	_weapon.name = "Weapon"
	_weapon.position = WEAPON_OFFSET
	_head.add_child(_weapon)
	_weapon_mat = Palette.glow(_weapon_color, WEAPON_ENERGY)
	var receiver := MeshInstance3D.new()
	receiver.name = "Receiver"
	var receiver_box := BoxMesh.new()
	receiver_box.size = Vector3(0.10, 0.12, 0.42)
	receiver.mesh = receiver_box
	receiver.material_override = metal_plate
	receiver.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon.add_child(receiver)
	var barrel := MeshInstance3D.new()
	barrel.name = "Barrel"
	var barrel_cyl := CylinderMesh.new()
	barrel_cyl.radial_segments = 8
	barrel_cyl.top_radius = 0.028
	barrel_cyl.bottom_radius = 0.028
	barrel_cyl.height = 0.38
	barrel.mesh = barrel_cyl
	barrel.material_override = metal_dark
	barrel.position = Vector3(0.0, 0.015, -0.34)
	barrel.rotation.x = PI * 0.5
	barrel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon.add_child(barrel)
	var rail := MeshInstance3D.new()
	rail.name = "WeaponRail"
	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(0.036, 0.026, 0.40)
	rail.mesh = rail_box
	rail.material_override = _weapon_mat
	rail.position = Vector3(0.0, 0.072, -0.02)
	rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon.add_child(rail)
	var muzzle := MeshInstance3D.new()
	muzzle.name = "WeaponMuzzle"
	var muzzle_box := BoxMesh.new()
	muzzle_box.size = Vector3(0.068, 0.068, 0.055)
	muzzle.mesh = muzzle_box
	muzzle.material_override = _weapon_mat
	muzzle.position = Vector3(0.0, 0.015, -0.52)
	muzzle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_weapon.add_child(muzzle)
	_tag = Label3D.new()
	_tag.name = "Tag"
	_tag.text = player_name
	_tag.font = Palette.mono_font()
	_tag.font_size = 40
	_tag.pixel_size = 0.006
	_tag.outline_size = 10
	_tag.modulate = Palette.MINT
	_tag.outline_modulate = Palette.VOID
	_tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tag.position.y = TAG_HEIGHT
	add_child(_tag)
	_retag()
	_hit = StaticBody3D.new()
	_hit.name = "Hit"
	_hit.collision_layer = HIT_LAYER
	_hit.collision_mask = 0
	_hit.set_meta("player_id", player_id)
	var capsule := CapsuleShape3D.new()
	capsule.radius = HIT_RADIUS
	capsule.height = HIT_HEIGHT
	_hit_shape = CollisionShape3D.new()
	_hit_shape.shape = capsule
	_hit_shape.disabled = true  # nothing to hit until the player's first position is known
	_hit.add_child(_hit_shape)
	add_child(_hit)
	if frost == null:
		frost = Frost.new(Frost.Kind.PLAYER)
	# Its freeze beam made now, not at its first tick (its hiss is synthesised once, C29).
	_beam = FreezeBeam.new()
	add_child(_beam)
	_pipe = PipeArc.new()
	add_child(_pipe)
	if _freeze_skin != "" or _chain_skin != "":
		paint_weapons(_freeze_skin, _chain_skin)
	if frost.chill > 0.0 or frost.frozen():
		_frost_look = FrostLook.of_body(self, frost, FEET)
	# Sync any flags set before _ready() (protected, root, dead).
	_sync_body_edge()
	set_root(root)
	if dead:
		_body.visible = false
		_head.visible = false
		_tag.visible = false
		_hit_shape.set_deferred("disabled", true)
	else:
		_hit_shape.set_deferred("disabled", samples.is_empty())
	visible = not samples.is_empty()


func _physics_process(delta: float) -> void:
	if frost != null:
		frost.tick(delta)  # between the host's words (C29)


## The host's word on this player's freeze meter (C29): the bits Frost packs; its frost shown from the
## first word with any.
func take_frost(bits: int) -> void:
	if frost == null:
		frost = Frost.new(Frost.Kind.PLAYER)
	frost.take_bits(bits)
	if _frost_look == null and _body != null and (frost.chill > 0.0 or frost.frozen()):
		_frost_look = FrostLook.of_body(self, frost, FEET)


## The frost on it now (C29), or null before any.
func frost_look() -> FrostLook:
	return _frost_look


## Its freeze beam from `from` to `to` (world space), one beam tick's worth (C29): drawn on this screen,
## judging nothing.
func beam_to(from: Vector3, to: Vector3, struck: bool) -> void:
	if _beam != null:
		_beam.aim(from, to, struck)


## One of its chains from `from` through `points` (world space), the first `linked` of them links (C30):
## drawn on this screen, judging nothing.
func pipe_to(from: Vector3, points: PackedVector3Array, linked: int) -> void:
	if _pipe != null:
		_pipe.fire(from, points, linked)


## Its chains' look (C30), for the checks.
func pipe_arc() -> PipeArc:
	return _pipe


## Its freeze beam and its chains in the skins this player wears (C33: the look the host's roster carries).
func paint_weapons(freeze_skin: String, chain_skin: String) -> void:
	_freeze_skin = freeze_skin
	_chain_skin = chain_skin
	if _beam != null:
		_beam.paint(freeze_skin)
	if _pipe != null:
		_pipe.paint(chain_skin)


## Tints the opponent's held weapon-barrel indicator to a palette color (e.g. currently drawn weapon).
func set_weapon_color(color: Color) -> void:
	_weapon_color = color
	_sync_weapon_look()


## Tints the opponent's held weapon-barrel indicator by a Palette light-skin name.
func set_weapon_skin(skin: String) -> void:
	set_weapon_color(Palette.skin_body(skin))


## Triggers a brief hostile-red hit flash across the avatar's neon edges and visor on damage.
func flash_hit(duration_s: float = HIT_FLASH_S) -> void:
	_hit_flash = maxf(_hit_flash, maxf(duration_s, 0.0))
	_sync_body_edge()


## Seconds remaining on the active hit flash, or 0 when clear.
func hit_flash_left() -> float:
	return _hit_flash


## Its freeze beam (C29), for the checks.
func freeze_beam() -> FreezeBeam:
	return _beam


## A received position: `seq` orders them; an older one, or one too far ahead, is dropped.
func push_sample(seq: int, pos: Vector3, yaw: float, pitch: float, vel: Vector3) -> void:
	received += 1
	if not seq_ok(seq, _last_seq):
		dropped += 1
		return
	_last_seq = seq
	samples.append({"t": _clock, "pos": pos, "yaw": yaw, "pitch": pitch, "vel": vel})
	_trim()
	if not visible:
		visible = true
		_apply(pos, yaw, pitch)
		if not dead and _hit_shape != null:
			_hit_shape.set_deferred("disabled", false)


func _process(delta: float) -> void:
	_clock += delta
	if _hit_flash > 0.0:
		_hit_flash = maxf(_hit_flash - delta, 0.0)
		_sync_body_edge()
	if samples.is_empty():
		return
	_trim()
	var at := _clock - interp_delay_s
	var newest: Dictionary = samples[-1]
	if at >= newest["t"]:
		var ahead := minf(at - newest["t"], extrapolate_max_s)
		_apply(newest["pos"] + newest["vel"] * ahead, newest["yaw"], newest["pitch"])
		return
	var later: Dictionary = newest
	var earlier: Dictionary = samples[0]
	for i in range(samples.size() - 1, 0, -1):
		if samples[i - 1]["t"] <= at:
			earlier = samples[i - 1]
			later = samples[i]
			break
	if at <= earlier["t"] or later["t"] <= earlier["t"]:
		_apply(earlier["pos"], earlier["yaw"], earlier["pitch"])
		return
	var w := clampf((at - earlier["t"]) / (later["t"] - earlier["t"]), 0.0, 1.0)
	_apply(earlier["pos"].lerp(later["pos"], w), lerp_angle(earlier["yaw"], later["yaw"], w), lerpf(earlier["pitch"], later["pitch"], w))


func _apply(pos: Vector3, yaw: float, pitch: float) -> void:
	position = pos
	rotation = Vector3(0.0, yaw, 0.0)
	if _head != null:
		_head.rotation = Vector3(pitch, 0.0, 0.0)


func view_pitch() -> float:
	return _head.rotation.x if _head != null else 0.0


## The newest received position, or where the avatar stands.
## True when `point` is in this avatar's head zone (C17): the top of its hit capsule,
## WeaponDef's HEAD_ZONE_M deep.
func is_head_hit(point: Vector3) -> bool:
	var hit_y := _hit.global_position.y if _hit != null else global_position.y
	return point.y >= hit_y + HIT_HEIGHT * 0.5 - WeaponDefScript.HEAD_ZONE_M


func latest_position() -> Vector3:
	return samples[-1]["pos"] if not samples.is_empty() else position


## Where the player looked in the newest sample, a unit vector in arena space (body yaw, view
## pitch), or ZERO when nothing has come yet (C19: the host judges a throw's aim by it).
func latest_view() -> Vector3:
	if samples.is_empty():
		return Vector3.ZERO
	var newest: Dictionary = samples[-1]
	return (Basis(Vector3.UP, newest["yaw"]) * Basis(Vector3.RIGHT, newest["pitch"]) * Vector3.FORWARD).normalized()


func hit_rid() -> RID:
	return _hit.get_rid() if _hit != null else RID()


## Down: the derezz plays where the body stood, pushed along the killing shot, and the
## avatar hides until revive(). The effect lives beside the avatar, so it outlives nothing
## it should not.
func die(shot_dir: Vector3) -> void:
	if dead:
		return
	dead = true
	_hit_flash = 0.0
	if frost != null:
		frost.clear()
	if _body != null:
		_body.visible = false
	if _head != null:
		_head.visible = false
	if _tag != null:
		_tag.visible = false
	if _hit_shape != null:
		_hit_shape.set_deferred("disabled", true)
	if get_parent() != null:
		var d = load(DEREZZ_PATH)
		if not (d is DerezzTuning) or not d.problems().is_empty():
			d = DerezzTuning.new()
		var fx := DerezzFx.new()
		get_parent().add_child(fx)
		var along := Vector3(shot_dir.x, 0.0, shot_dir.z)
		fx.start(global_position + Vector3(0.0, -FEET, 0.0), BODY_RADIUS, BODY_HEIGHT, along.normalized() if not along.is_zero_approx() else Vector3.FORWARD, d)


## Down as far as this side knows, with no shot to show: hidden, no effect.
func hide_dead() -> void:
	if dead:
		return
	dead = true
	_hit_flash = 0.0
	if frost != null:
		frost.clear()
	if _body != null:
		_body.visible = false
	if _head != null:
		_head.visible = false
	if _tag != null:
		_tag.visible = false
	if _hit_shape != null:
		_hit_shape.set_deferred("disabled", true)


## Back at `pos`: shown, hittable, with no stale positions to glide from.
func revive(pos: Vector3) -> void:
	dead = false
	_last_seq = -1
	_hit_flash = 0.0
	samples.clear()
	_apply(pos, rotation.y, 0.0)
	if _body != null:
		_body.visible = true
	if _head != null:
		_head.visible = true
	if _tag != null:
		_tag.visible = true
	if _hit_shape != null:
		_hit_shape.set_deferred("disabled", false)
	_sync_body_edge()
	visible = true


func _retag() -> void:
	if _tag != null:
		_tag.text = "%s  %d%s" % [player_name, roundi(health), ROOT_TAG if root else ""]


## Root's look on this avatar (C22): a red visor and "root#" on its tag while on.
func set_root(on: bool) -> void:
	root = on
	_sync_visor_look()
	_retag()


func _sync_body_edge() -> void:
	if _body == null:
		return
	var mat := _body.material_override as ShaderMaterial
	if mat == null:
		return
	var base_color := Palette.MINT if protected else Palette.TEAL
	if _hit_flash > 0.0:
		var k := clampf(_hit_flash / HIT_FLASH_S, 0.0, 1.0)
		mat.set_shader_parameter("edge_color", base_color.lerp(Palette.HOSTILE_RED, k))
		mat.set_shader_parameter("edge_energy", lerpf(Palette.ACCENT_EDGE_ENERGY, HIT_FLASH_ENERGY, k))
	else:
		mat.set_shader_parameter("edge_color", base_color)
		mat.set_shader_parameter("edge_energy", Palette.ACCENT_EDGE_ENERGY)
	_sync_visor_look()


func _sync_visor_look() -> void:
	var k := clampf(_hit_flash / HIT_FLASH_S, 0.0, 1.0) if _hit_flash > 0.0 else 0.0
	var visor_base := Palette.HOSTILE_RED if root else Palette.MINT
	var visor_col := visor_base.lerp(Palette.FLASH if root else Palette.HOSTILE_RED, k) if k > 0.0 else visor_base
	if _visor != null:
		var glow := _visor.material_override as StandardMaterial3D
		if glow != null:
			glow.emission = visor_col
			glow.albedo_color = visor_col.darkened(0.65)
			glow.emission_energy_multiplier = lerpf(VISOR_ENERGY, HIT_FLASH_ENERGY, k)
	if _crest_mat != null:
		var crest_col := Palette.HOSTILE_RED if root else (Palette.MINT if protected else Palette.TEAL)
		if k > 0.0:
			crest_col = crest_col.lerp(Palette.HOSTILE_RED, k)
		_crest_mat.emission = crest_col
		_crest_mat.albedo_color = crest_col.darkened(0.65)
	_sync_weapon_look()


func _sync_weapon_look() -> void:
	if _weapon_mat == null:
		return
	var col := Palette.HOSTILE_RED if root else _weapon_color
	_weapon_mat.emission = col
	_weapon_mat.albedo_color = col.darkened(0.65)
	_weapon_mat.emission_energy_multiplier = WEAPON_ROOT_ENERGY if root else WEAPON_ENERGY


## Drops samples older than the one just before the drawn moment, and bounds the buffer.
func _trim() -> void:
	var at := _clock - interp_delay_s
	while samples.size() > 2 and samples[1]["t"] <= at:
		samples.pop_front()
	while samples.size() > SAMPLES_LAST:
		samples.pop_front()


## True for a sequence number to accept after `last`: any first one, else newer and not
## absurdly far ahead. `seq` is in range already (the session refuses the rest).
static func seq_ok(seq: int, last: int) -> bool:
	if seq < 0 or seq >= SEQ_LAST:
		return false
	if last < 0:
		return true
	return seq > last and seq - last <= SEQ_JUMP_LAST
