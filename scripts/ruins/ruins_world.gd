class_name RuinsWorld
extends Node3D
## A ruins district, built (C36, PRD 5.6): a set's plan (scripts/ruins/ruins_layout.gd) made into a playable space
## from the kit's pieces (scripts/ruins/ruins_pieces.gd), and put in a register (scripts/ruins/ruins_register.gd).
##
## Built once a run per set into merged meshes, one per chunk of the district (CHUNK_M square, so what is behind the
## camera is not drawn) and one per sector of the void round it, a surface per material (bodies and the floor throw
## shadows; lights, the far giants and the haze do not), and its collision: one static body of boxes, the plan's whole
## `boxes` (the floor, the parapets, the blocks, the cover). Kept for the next arena with the same set, so a retry or an
## R reload builds nothing. Nothing is rebuilt while it is drawn: its lights blink, the cables swing, the rain runs and
## the code falls in its shaders and its particles, on the arena's clock (stepped here at the game's pace, as the
## arena's dressing steps it).
##
## The register (set_register()): the shader global ruins_mix (every ruins shader blends by it), and, mixed the same
## way, the place's environment (fog, sky, ambient), the sun, its lamps' colours and its weather: rain in the ruins,
## motes of data rising over the clean grid, glyphs falling where memory is thin. A change of register runs over
## SHIFT_S with a tear through it (the shader global ruins_tear), so a mission's register shift changes the world.
##
## Its lamps: an OmniLight by each sign in the sign's colour, a small one at each terminal and in each hole; its
## cut cables spark now and then, each with a flash of light. The daemons' code rain (scripts/code_rain_driver.gd's
## slots, the nearest daemons) is fed to its bodies' shader, so the walls bleed code where daemons are near.
## Its places: point() (the plan's, in world space). Visual and collision only: it reads nothing, runs nothing.
##
## A breach (C37, a set's `breach`): its cell built as a shaft under a hatch (scripts/ruins/ruins_vent.gd, made here,
## breach()), the exit's side a gate onto a gangway out into the void, and below, the pocket the player drops into:
## its deck and parapets, a dead terminal, and the remnant, a tower with a dead megacorp's sign facing the deck, dark
## (its light surface a material of its own, `power` 0) until a mission lights it (light_remnant(): it flickers on).

const Palette = preload("res://scripts/palette.gd")
const BODY_SHADER := preload("res://shaders/ruins_body.gdshader")
const LIGHT_SHADER := preload("res://shaders/ruins_light.gdshader")
const FLOOR_SHADER := preload("res://shaders/ruins_floor.gdshader")
const HAZE_SHADER := preload("res://shaders/ruins_haze.gdshader")
const WATER_SHADER := preload("res://shaders/ruins_water.gdshader")
const CORE_SHADER := preload("res://shaders/ruins_core.gdshader")

const GROUP := &"ruins_world"
const NODE_NAME := "Ruins"
## Bumped whenever the pieces or the build change, so a kept build is never reused for a different one.
const BUILD_VERSION := 5
const CHUNK_M := 16.0
## Seconds a register shift takes.
const SHIFT_S := 1.4
## Budgets, checked by tests/ruins_test.gd at every set: triangles drawn and draw calls (a surface each, a particle
## system each, the haze).
const BUDGET_TRIANGLES := 520000
const BUDGET_DRAW_CALLS := 190
## Debris drifting round the district in the void: two rings turning opposite ways, degrees a second.
const DRIFT_PIECES := 26
const DRIFT_TURN := [0.55, -0.32]
## How many lamps of each kind, at most.
const SIGN_LAMPS := 12
const TERMINAL_LAMPS := 6
const SPARKS := 8
## The weather's particles at the high particle level (the settings' level takes a share of them).
const RAIN_AMOUNT := 3200
const MOTE_AMOUNT := 600
const GLYPH_AMOUNT := 900
const SPARK_AMOUNT := 28
## The globals.
const MIX_GLOBAL := &"ruins_mix"
const TEAR_GLOBAL := &"ruins_tear"

signal register_changed(register: String)

## The set it is, and its plan.
var ruins: RuinsSet = null
var layout: RuinsLayout = null
## The place's environment and sun, when it stands in an arena (RuinsStage hands them in); null standing alone.
var environment: Environment = null
var sun: DirectionalLight3D = null
## The register it is in (or going to), and how much of each it shows now.
var register := ""
var mix := Vector4(1, 0, 0, 0)
var tear := 0.0
var _tearing := true
## What it last pushed to the shader globals (ruins_mix, ruins_tear): the tests' view, as a headless run keeps no globals.
var pushed_mix := Vector4(-1, -1, -1, -1)
var pushed_tear := -1.0

var _from := Vector4(1, 0, 0, 0)
var _to := Vector4(1, 0, 0, 0)
var _shift_t := 0.0
var _shift_s := 0.0
var _built := {}
var _giants: Array[MeshInstance3D] = []
var _drift: Array[Node3D] = []
var _rain: GPUParticles3D = null
var _motes: GPUParticles3D = null
var _glyphs: GPUParticles3D = null
var _sparks: Array = []
var _lamps: Array = []
var _spark_rng := RandomNumberGenerator.new()
var _driver: Node = null
var _driver_uploads := -1
var _env_dirty := true
## The breach (C37): its hatch, the remnant sign's own light material and lamp, how far its lighting has gone (-1 not
## yet, then seconds).
var _hatch: RuinsVent = null
var _remnant_light: ShaderMaterial = null
var _remnant_lamp: OmniLight3D = null
var _remnant_t := -1.0
var _remnant_power := 0.0
## The seconds a remnant's sign takes to flicker on.
const REMNANT_S := 1.9
## The shop's light (M2): its timer's turn, its last stutter's seconds, its lamp's energy.
const SHOP_TIMER_S := 9.0
const SHOP_DARK_S := 1.4
const SHOP_LAMP := 5.0
var _shop_light: ShaderMaterial = null
var _shop_lamp: OmniLight3D = null
var _shop_t := -1.0
var _shop_dark_t := -1.0
var _shop_power := 0.0
## The cache field (M3), or null; and how long the weather holds still (the rain stopping for a second).
var _field: CacheField = null
## The records screen (M4): its light's and its redaction mark's own materials, its lamp, how far its lighting has gone
## (-1 not yet, then seconds) and how lit it is now; the lamps' last light level (ArenaArt.light_level), so they follow it.
const VAULT_S := 1.7
const VAULT_LAMP := 7.0
## The redaction bar's brightness lit (over 1.0: it glows) and dark.
const VAULT_MARK := 2.6
const VAULT_MARK_OFF := 0.03
var _vault_light: ShaderMaterial = null
var _vault_mark: StandardMaterial3D = null
var _vault_lamp: OmniLight3D = null
## The crontab board's lamp (M5), and its light.
const BOARD_LAMP := 5.0
var _board_lamp: OmniLight3D = null
## The shell (M6): its screen waking over SHELL_S as the vault's does, its lamp; the water, a plane as wide as the
## void it drowns, holding the lamps' light (WATER_LAMPS of them, the brightest); the core's heat under a breach.
const SHELL_S := 1.6
const SHELL_LAMP := 6.0
const WATER_SIZE := 720.0
const WATER_LAMPS := 16
const CORE_LAMP := 9.0
const CORE_GLOW := 0.9
var _shell_light: ShaderMaterial = null
var _shell_lamp: OmniLight3D = null
var _shell_t := -1.0
var _shell_power := 0.0
var _water: MeshInstance3D = null
var _water_mat: ShaderMaterial = null
var _core_mat: ShaderMaterial = null
var _core_lamp: OmniLight3D = null
var _core_heat_scale := 1.0
## The materials dressed in a palette (M6), once a run each, shared by every set with it.
static var _palette_materials := {}
var _vault_t := -1.0
var _vault_power := 0.0
var _lamp_level := 1.0
var _hush_left := 0.0

static var _kept := {}
static var _materials := {}
static var _atlas: ImageTexture = null


func _init(from: RuinsSet = null) -> void:
	ruins = from
	name = NODE_NAME


## The ruins `node` stands in, or null.
static func of(node: Node) -> RuinsWorld:
	if node == null or not node.is_inside_tree():
		return null
	for w in node.get_tree().get_nodes_in_group(GROUP):
		return w
	return null


func _ready() -> void:
	add_to_group(GROUP)
	if ruins == null:
		push_error("ruins: no set to build")
		return
	layout = RuinsLayout.of(ruins)
	var key := "%s:%d:%d" % [ruins.id, ruins.seed, BUILD_VERSION]
	if not _kept.has(key):
		_forget_made_at_play(key)
		_kept[key] = _build()
	_built = _kept[key]
	layout.walk_astar()  # its walkers' grid (M2), made with the district's first build, behind the same black
	_show()
	_spark_rng.seed = ruins.seed
	set_register(ruins.register, 0.0)


func _exit_tree() -> void:
	_hush_left = 0.0
	ArenaArt.hold_clock(0.0)


## Sets made at play (W2, the filesystem map's rooms, ids "fs_..."): only the last MADE_KEPT builds are kept, so walking a
## big home never grows the kept builds without end. The book's sets are always kept.
const MADE_PREFIX := "fs_"
const MADE_KEPT := 3
static var _made_order: Array = []


static func _forget_made_at_play(key: String) -> void:
	if not key.begins_with(MADE_PREFIX):
		return
	_made_order.append(key)
	while _made_order.size() > MADE_KEPT:
		var old: String = _made_order.pop_front()
		_kept.erase(old)
		RuinsLayout.forget(old.get_slice(":", 0), int(old.get_slice(":", 1)))


static func kept_count() -> int:
	return _kept.size()


# --- Places. ---

## The plan's point `name` in world space; Vector3.INF for a name it has not.
func point(name: String) -> Vector3:
	if layout == null or not layout.points.has(name):
		return Vector3.INF
	return global_transform * (layout.points[name] as Vector3)


func has_point(name: String) -> bool:
	return layout != null and layout.points.has(name)


## The floor's height under `at` (world space; M6: its band's), or the district's floor where there is no plan.
func floor_y_at(at: Vector3) -> float:
	if layout == null:
		return global_position.y + RuinsLayout.FLOOR_Y
	var local := to_local(at)
	return global_position.y + layout.floor_y(layout.cell_at(local))


## Every point whose name begins with `prefix` + "_", in order, in world space.
func points_of(prefix: String) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var i := 0
	while has_point("%s_%d" % [prefix, i]):
		out.append(point("%s_%d" % [prefix, i]))
		i += 1
	return out


# --- The register. ---

## Puts it in `name` ("tron", "cyberpunk", "matrix" or "all") over `seconds` (0 at once), tearing as it goes unless
## `tearing` is off (M5: a slow decay, the place quietly going the other way over a minute).
func set_register(name: String, seconds: float = SHIFT_S, tearing: bool = true) -> void:
	if not RuinsRegister.NAMES.has(name):
		name = "tron"
	register = name
	_from = mix
	_to = RuinsRegister.weights(name)
	_shift_s = maxf(seconds, 0.0)
	_shift_t = 0.0
	_tearing = tearing
	if _shift_s <= 0.0:
		mix = _to
		tear = 0.0
		_push()
	register_changed.emit(name)


## True while a shift is still running.
func shifting() -> bool:
	return _shift_s > 0.0 and _shift_t < _shift_s


## The register the place reads as now: the one weighing most in its mix (M5: through a slow decay the old name holds
## until the blend is past half, so the HUD's chip says what the eye sees).
func register_now() -> String:
	var best := "tron"
	var most := mix.x
	for pair in [["cyberpunk", mix.y], ["matrix", mix.z], ["all", mix.w]]:
		if float(pair[1]) > most:
			most = float(pair[1])
			best = str(pair[0])
	return best


func _process(delta: float) -> void:
	ArenaArt.step_clock(delta)
	if _shift_s > 0.0:
		_shift_t += delta
		var k := clampf(_shift_t / _shift_s, 0.0, 1.0)
		mix = _from.lerp(_to, k * k * (3.0 - 2.0 * k))
		tear = sin(PI * k) if _tearing else 0.0
		if k >= 1.0:
			_shift_s = 0.0
			mix = _to
			tear = 0.0
		_push()
	for i in _drift.size():
		_drift[i].rotate_y(deg_to_rad(DRIFT_TURN[i % DRIFT_TURN.size()]) * delta)
	_follow_camera()
	_step_sparks(delta)
	_step_remnant(delta)
	_step_shop(delta)
	_step_vault(delta)
	_step_shell(delta)
	_step_hush(delta)
	if ArenaArt.light_level != _lamp_level:
		_lamp_level = ArenaArt.light_level
		_push_lamps()  # the lamps follow the arena's light level (M4: the end beat's stutter; I3's darkness)
	_feed_rain()


func _push() -> void:
	RenderingServer.global_shader_parameter_set(MIX_GLOBAL, mix)
	RenderingServer.global_shader_parameter_set(TEAR_GLOBAL, tear)
	pushed_mix = mix
	pushed_tear = tear
	var env := RuinsRegister.env_at(mix, ruins.palette if ruins != null else "")
	if environment != null:
		environment.fog_light_color = env["fog"]
		environment.fog_density = env["fog_density"]
		environment.fog_depth_end = env["fog_end"]
		environment.ambient_light_color = env["ambient"]
		var amb_energy: float = float(env["ambient_energy"])
		environment.set_meta(&"blackout_ambient", amb_energy)
		environment.ambient_light_energy = amb_energy * ArenaArt.light_level
		if environment.sky != null and environment.sky.sky_material is ShaderMaterial:
			var sky := environment.sky.sky_material as ShaderMaterial
			sky.set_shader_parameter("horizon_color", env["horizon"])
			sky.set_shader_parameter("abyss_color", env["abyss"])
			sky.set_shader_parameter("glow_color", env["glow"])
			sky.set_shader_parameter("point_color", env["points"])
			sky.set_shader_parameter("glow_energy", env["glow_energy"])
	if sun != null and is_instance_valid(sun):
		sun.light_color = env["sun"]
		# Black ICE (I3) dims the sun from its own base; the base follows the register.
		sun.set_meta(&"blackout_base", env["sun_energy"])
		sun.light_energy = env["sun_energy"] * ArenaArt.light_level
	_push_lamps()
	if _rain != null:
		_rain.amount_ratio = clampf(env["rain"], 0.0, 1.0)
		_rain.emitting = env["rain"] > 0.01
	if _motes != null:
		_motes.amount_ratio = clampf(env["motes"], 0.0, 1.0)
		_motes.emitting = env["motes"] > 0.01
	if _glyphs != null:
		_glyphs.amount_ratio = clampf(env["glyphs"], 0.0, 1.0)
		_glyphs.emitting = env["glyphs"] > 0.01


func _push_lamps() -> void:
	var s := RuinsRegister.shares(mix)
	for lamp in _lamps:
		var light: OmniLight3D = lamp["light"]
		var col := _slot_colour(lamp["slot"], s)
		var base: float = lamp["energy"] * (1.0 - 0.75 * s.x * float(lamp["slot"] == RuinsPieces.Slot.SIGN_A or lamp["slot"] == RuinsPieces.Slot.SIGN_B))
		lamp["base_energy"] = base
		light.light_color = col
		light.light_energy = base * ArenaArt.light_level
	_push_water()


func _slot_colour(slot: int, s: Vector3) -> Color:
	var a: Color = RuinsRegister.SLOTS["tron"][slot]
	var b: Color = RuinsRegister.slot_of("cyberpunk", slot, ruins.palette if ruins != null else "")
	var c: Color = RuinsRegister.SLOTS["matrix"][slot]
	return Color(a.r * s.x + b.r * s.y + c.r * s.z, a.g * s.x + b.g * s.y + c.g * s.z, a.b * s.x + b.b * s.y + c.b * s.z)


## The water's lamps (M6): the brightest of the district's, their places, linear colours and base energies, so its
## surface holds their light and blackout dims it smoothly without popping; pushed whenever the lamps change.
func _push_water() -> void:
	if _water_mat == null:
		return
	var lit: Array = _lamps.filter(func(l): return float(l.get("base_energy", (l["light"] as OmniLight3D).light_energy)) > 0.5)
	lit.sort_custom(func(a, b): return float(a.get("base_energy", (a["light"] as OmniLight3D).light_energy)) > float(b.get("base_energy", (b["light"] as OmniLight3D).light_energy)))
	var at := PackedVector4Array()
	var colours := PackedVector4Array()
	for i in mini(lit.size(), WATER_LAMPS):
		var light: OmniLight3D = lit[i]["light"]
		var p := light.global_position
		var energy := float(lit[i].get("base_energy", light.light_energy))
		var lin := light.light_color.srgb_to_linear()
		at.append(Vector4(p.x, p.y, p.z, energy))
		colours.append(Vector4(lin.r, lin.g, lin.b, 1.0))
	while at.size() < WATER_LAMPS:
		at.append(Vector4.ZERO)
		colours.append(Vector4.ZERO)
	_water_mat.set_shader_parameter("lamps", at)
	_water_mat.set_shader_parameter("lamp_colors", colours)
	_water_mat.set_shader_parameter("lamp_count", mini(lit.size(), WATER_LAMPS))


# --- The settings. ---

## The graphics settings (scripts/main.gd's apply_quality()): the full skyline or the plain (the giants hidden).
func apply_quality(g: Dictionary) -> void:
	var high_skyline: bool = g.get("skyline", true) != false
	for giant in _giants:
		giant.visible = high_skyline
	_core_heat_scale = 1.0 if high_skyline else 0.72
	if _core_mat != null and _remnant_power > 0.0:
		_core_mat.set_shader_parameter("heat", _remnant_power * _core_heat_scale)


# --- Building. ---

## The materials, made once a run and shared by every set.
static func materials() -> Dictionary:
	if _materials.is_empty():
		for pair in [["body", BODY_SHADER], ["light", LIGHT_SHADER], ["floor", FLOOR_SHADER], ["haze", HAZE_SHADER]]:
			var m := ShaderMaterial.new()
			m.shader = pair[1]
			_materials[pair[0]] = m
		RuinsRegister.dress(_materials["body"], _materials["light"], _materials["floor"], _materials["haze"])
	return _materials


## This set's materials: the shared ones, or (M6) copies dressed in its palette, made once a run a palette.
func _mats() -> Dictionary:
	var name := ruins.palette if ruins != null else ""
	if name == "" or not RuinsRegister.PALETTES.has(name):
		return materials()
	if not _palette_materials.has(name):
		var own := {}
		for key in materials():
			own[key] = (materials()[key] as ShaderMaterial).duplicate() as ShaderMaterial
		RuinsRegister.dress_palette(name, own["body"], own["light"], own["floor"], own["haze"])
		_palette_materials[name] = own
	return _palette_materials[name]


func _build() -> Dictionary:
	var started := Time.get_ticks_msec()
	var chunks := {}
	var near_kit := func(p: Vector3) -> Array:
		var key := Vector2i(floori(p.x / CHUNK_M), floori(p.z / CHUNK_M))
		if not chunks.has(key):
			var kit := ShapeKit.new()
			chunks[key] = [kit, {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true)}, false]
		return chunks[key]
	var far_kit := func(p: Vector3) -> Array:
		var key := "far:%d" % posmod(floori((atan2(p.x, p.z) + PI) / TAU * 8.0), 8)
		if not chunks.has(key):
			var kit := ShapeKit.new()
			chunks[key] = [kit, {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true)}, true]
		return chunks[key]
	var rng := RandomNumberGenerator.new()
	var dice := func(kind: String, index: int) -> RandomNumberGenerator:
		rng.seed = hash("%d:%s:%d" % [ruins.seed, kind, index])
		return rng
	var out := {"signs": [], "terminals": [], "tips": [], "holes": []}
	# The floor: a slab a cell, its damage worst by the holes and the edges.
	for z in layout.size.y:
		for x in layout.size.x:
			var c := Vector2i(x, z)
			var kind := layout.cell(c)
			if kind != RuinsLayout.Cell.FLOOR and kind != RuinsLayout.Cell.BLOCK:
				continue
			var rims := 0
			var near_void := 0
			for side in 4:
				var n := layout.cell(c + RuinsLayout.SIDES[side])
				if n == RuinsLayout.Cell.VOID or n == RuinsLayout.Cell.HOLE:
					rims |= 1 << side
					near_void += 1
			var r: RandomNumberGenerator = dice.call("slab", z * 64 + x)
			var damage := clampf(r.randf_range(0.05, 0.45) + near_void * 0.22, 0.0, 1.0) if not ruins.pristine else 0.0
			if ruins.decay != "":
				damage *= layout.decay_at(layout.center(c))  # whole at the start, the ruins' by the exit (M5)
			var at: Array = near_kit.call(layout.center(c))
			if c == layout.breach_cell:
				RuinsPieces.shaft(at[0], at[1], layout.center(c), RuinsLayout.BREACH_OPENING, 3.6, r)  # its hatch is breach()'s (C37)
				continue
			RuinsPieces.slab(at[0], at[1], layout, c, damage, rims if kind == RuinsLayout.Cell.FLOOR else 0)
	for i in layout.edges.size():
		var e: Dictionary = layout.edges[i]
		var at: Array = near_kit.call(layout.center(e["cell"]))
		if e.get("gate", false):
			RuinsPieces.gate(at[0], at[1], layout.gate, dice.call("edge", i))
			continue
		if e.has("door"):
			var d := layout.door(int(e["door"]))
			RuinsPieces.door(at[0], at[1], layout, e, d, dice.call("edge", i))  # a folder door (W2)
			var by: Array = near_kit.call(d["island"])
			RuinsPieces.door_island(by[0], by[1], d, dice.call("door", i))
			continue
		RuinsPieces.edge(at[0], at[1], layout, e, dice.call("edge", i))
		if e.get("drop", false):
			RuinsPieces.cliff(at[0], at[1], layout, e, dice.call("cliff", i))  # the step's racks under the lip (M6)
	for i in layout.ramps.size():
		var r: Dictionary = layout.ramps[i]
		var at: Array = near_kit.call((r["top"] + r["foot"]) * 0.5)
		RuinsPieces.ramp(at[0], at[1], layout, r, dice.call("ramp", i))
	for i in layout.holes.size():
		var h: Dictionary = layout.holes[i]
		var mid := (layout.center(h["rect"].position) + layout.center(h["rect"].end - Vector2i.ONE)) * 0.5
		var at: Array = near_kit.call(mid)
		RuinsPieces.hole(at[0], at[1], layout, h, dice.call("hole", i))
		out["holes"].append(mid)
	for i in layout.blocks.size():
		var bl: Dictionary = layout.blocks[i]
		var r: Rect2i = bl["rect"]
		var lo := layout.center(r.position) - Vector3(RuinsLayout.CELL_M, 0, RuinsLayout.CELL_M) * 0.5 + Vector3.ONE * RuinsLayout.BLOCK_INSET
		var hi := layout.center(r.end - Vector2i.ONE) + Vector3(RuinsLayout.CELL_M, 0, RuinsLayout.CELL_M) * 0.5 - Vector3.ONE * RuinsLayout.BLOCK_INSET
		lo.y = layout.floor_y(r.position)
		hi.y = lo.y
		var at: Array = near_kit.call((lo + hi) * 0.5)
		match bl["kind"]:
			"monolith":
				RuinsPieces.monolith(at[0], at[1], lo, hi, layout.folder_name(bl["seed"]), dice.call("monolith", i))
			"fallen":
				RuinsPieces.fallen(at[0], at[1], lo, hi, dice.call("fallen", i))
			"shop":
				_build_shop(dice.call("shop", i), out)
			"stack":
				RuinsPieces.stack(at[0], at[1], lo, hi, layout.folder_name(bl["seed"]), RuinsLayout.VAULT_STACK_H, dice.call("stack", i))
			"wall":
				RuinsPieces.stack(at[0], at[1], lo, hi, str(bl.get("name", "")), RuinsLayout.ROOM_WALL_H, dice.call("wall", i))  # the sealed room's (M5)
			"board":
				_build_board(dice.call("board", i), out)
			"shell":
				_build_shell(dice.call("shell", i), out)
	for i in layout.cover.size():
		var p: Dictionary = layout.cover[i]
		var at: Array = near_kit.call(p["at"])
		RuinsPieces.cover(at[0], at[1], p, dice.call("cover", i))
		if p["kind"] == "terminal":
			out["terminals"].append(Transform3D(Basis(Vector3.UP, p["yaw"]), p["at"]) * Vector3(0, 1.1, -0.5))
	for i in layout.towers.size():
		var t: Dictionary = layout.towers[i]
		var at: Array = near_kit.call(t["at"])
		RuinsPieces.rack_tower(at[0], at[1], t, dice.call("tower", i))
	# The district stands on pylons of racks going down into the abyss, under its edges.
	var pylons := 0
	for i in layout.edges.size():
		var e: Dictionary = layout.edges[i]
		if e["hole"] or e.get("drop", false) or i % 3 != 0:
			continue
		var side: Vector2i = RuinsLayout.SIDES[e["side"]]
		var r: RandomNumberGenerator = dice.call("pylon", i)
		var t := {"at": layout.center(e["cell"]) + Vector3(side.x, 0, side.y) * 0.6, "tall": -RuinsLayout.SLAB_M - 0.05, "foot": r.randf_range(90.0, 170.0), "width": r.randf_range(2.2, 3.4), "depth": r.randf_range(1.6, 2.4), "yaw": atan2(side.x, side.y), "lean": Vector2(r.randf_range(-2.0, 2.0), r.randf_range(-2.0, 2.0)), "inside": false}
		if layout.in_breach_way(t["at"], maxf(float(t["width"]), float(t["depth"])) * 0.75):
			continue  # never down through a breach's pocket (C37)
		var at: Array = near_kit.call(t["at"])
		RuinsPieces.rack_tower(at[0], at[1], t, r, false)
		pylons += 1
	for i in layout.giants.size():
		var g: Dictionary = layout.giants[i]
		var at: Array = far_kit.call(g["at"])
		RuinsPieces.giant(at[0], at[1], g, dice.call("giant", i))
	for i in layout.cables.size():
		var c: Dictionary = layout.cables[i]
		var at: Array = near_kit.call((c["from"] + c["to"]) * 0.5)
		RuinsPieces.cable(at[0], at[1], c, dice.call("cable", i))
		out["tips"].append_array(RuinsPieces.cable_tips(c))
	for i in layout.signs.size():
		var s: Dictionary = layout.signs[i]
		var t: Dictionary = layout.towers[s["tower"]]
		var at: Array = near_kit.call(t["at"])
		var lamp := RuinsPieces.sign(at[0], at[1], t, s, dice.call("sign", i))
		out["signs"].append([lamp, RuinsPieces.Slot.SIGN_A if s["slot"] == 0 else RuinsPieces.Slot.SIGN_B])
	_build_breach(near_kit, dice, out)
	_build_vault(dice, out)
	_build_water(out)
	# Commit: per chunk, a solid mesh (bodies and the floor, throwing shadows unless far) and a light mesh.
	var mats := _mats()
	var meshes := []
	var triangles := 0
	var surfaces := 0
	for key in chunks:
		var kit: ShapeKit = chunks[key][0]
		var b: Dictionary = chunks[key][1]
		var far: bool = chunks[key][2]
		var solid := ArrayMesh.new()
		for part in ["body", "floor"]:
			if kit.count(b[part]) > 0:
				kit.commit(b[part], solid)
				solid.surface_set_material(solid.get_surface_count() - 1, mats[part])
				triangles += kit.count(b[part]) / 3
		var light := ArrayMesh.new()
		if kit.count(b["light"]) > 0:
			kit.commit(b["light"], light)
			light.surface_set_material(0, mats["light"])
			triangles += kit.count(b["light"]) / 3
		if solid.get_surface_count() > 0:
			meshes.append({"mesh": solid, "shadow": not far, "far": far, "name": "Solid %s" % str(key)})
			surfaces += solid.get_surface_count()
		if light.get_surface_count() > 0:
			meshes.append({"mesh": light, "shadow": false, "far": far, "name": "Light %s" % str(key)})
			surfaces += 1
	if out.has("shop"):
		triangles += int(out["shop"]["triangles"])  # the storefront's own mesh (M2)
		surfaces += 2
	if out.has("vault"):
		triangles += int(out["vault"]["triangles"])  # the records screen's and console's own mesh (M4)
		surfaces += 3
	if out.has("board"):
		triangles += int(out["board"]["triangles"])  # the crontab board's own mesh (M5)
		surfaces += 2
	if out.has("shell"):
		triangles += int(out["shell"]["triangles"])  # the shell's own mesh (M6)
		surfaces += 2
	if out.has("water"):
		triangles += int(out["water"]["triangles"])
		surfaces += 1
	if out.has("core"):
		triangles += 2
		surfaces += 1
	var haze := _haze_mesh()
	surfaces += 2 * DRIFT_TURN.size()
	triangles += 2 * int(haze.get_meta(&"cards", 0))
	out["meshes"] = meshes
	out["haze"] = haze
	out["drift"] = _drift_meshes()
	for m in out["drift"]:
		triangles += m.get_meta(&"triangles", 0)
	var shapes := []
	for box in layout.boxes:
		if box["kind"] == "hatch":
			continue  # the breach's hatch stands on a box of its own (C37)
		var shape := BoxShape3D.new()
		shape.size = box["size"]
		shapes.append([box["xform"], shape])
	out["shapes"] = shapes
	out["triangles"] = triangles
	out["surfaces"] = surfaces
	out["pylons"] = pylons
	out["ms"] = Time.get_ticks_msec() - started
	return out


## The shop (M2): its storefront a mesh of its own (out["shop"]: its body and its light, the light given a material of its
## own as it is shown, on its timer) with its lamp's place.
func _build_shop(rng: RandomNumberGenerator, out: Dictionary) -> void:
	var kit := ShapeKit.new()
	var b := {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true)}
	var lamp := RuinsPieces.storefront(kit, b, layout.shop, ruins.shop_sign, ruins.shop_screen, rng)
	var mesh := ArrayMesh.new()
	var mats := _mats()
	kit.commit(b["body"], mesh)
	mesh.surface_set_material(0, mats["body"])
	kit.commit(b["light"], mesh)
	mesh.surface_set_material(1, mats["light"])
	out["shop"] = {"mesh": mesh, "lamp": lamp, "triangles": (kit.count(b["body"]) + kit.count(b["light"])) / 3}


## The vault's pieces (M4), when the plan has one: the records screen past the exit row's parapet and the console on the
## deck, a mesh of their own (out["vault"]: its body, its light and its redaction mark, the light and the mark given
## materials of their own as it is shown, dark until a mission lights them) with its lamp's place.
func _build_vault(dice: Callable, out: Dictionary) -> void:
	if layout.vault.is_empty():
		return
	var kit := ShapeKit.new()
	var b := {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true), "mark": kit.bucket(Vector3.ZERO, false, false)}
	var rng: RandomNumberGenerator = dice.call("vault", 0)
	var lamp := RuinsPieces.records_screen(kit, b, layout.vault["screen"], ruins.vault_lines, rng)
	var console: Dictionary = layout.vault["console"]
	RuinsPieces.cover(kit, b, {"kind": "console", "at": console["at"], "yaw": float(console["yaw"]), "size": Vector3(1.7, 1.2, 1.0), "seed": 0}, rng)
	var mesh := ArrayMesh.new()
	var mats := _mats()
	kit.commit(b["body"], mesh)
	mesh.surface_set_material(0, mats["body"])
	kit.commit(b["light"], mesh)
	mesh.surface_set_material(1, mats["light"])
	kit.commit(b["mark"], mesh)
	out["vault"] = {"mesh": mesh, "lamp": lamp, "triangles": (kit.count(b["body"]) + kit.count(b["light"]) + kit.count(b["mark"])) / 3}


## The crontab board (M5), when the plan has one: a screen on its block's face, lit from the start (its light the shared
## material's), a mesh of its own (out["board"]: its body and its light) with its lamp's place.
func _build_board(rng: RandomNumberGenerator, out: Dictionary) -> void:
	if layout.board.is_empty():
		return
	var kit := ShapeKit.new()
	var b := {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true), "mark": kit.bucket(Vector3.ZERO, false, false)}
	var face: Vector3 = layout.board["face"]
	var screen := {"at": face - layout.board["out"] * 0.35, "out": layout.board["out"], "size": RuinsLayout.BOARD_SCREEN}
	var lamp := RuinsPieces.records_screen(kit, b, screen, ruins.board_lines, rng)
	var mesh := ArrayMesh.new()
	var mats := _mats()
	kit.commit(b["body"], mesh)
	mesh.surface_set_material(0, mats["body"])
	kit.commit(b["light"], mesh)
	mesh.surface_set_material(1, mats["light"])
	out["board"] = {"mesh": mesh, "lamp": lamp, "screen": screen, "triangles": (kit.count(b["body"]) + kit.count(b["light"])) / 3}


## The shell (M6), when the plan has one: a screen on its block's face toward the exit cell, dark until a mission wakes
## it (its light a material of its own, as the vault's), a mesh of its own (out["shell"]) with its lamp's place and
## its screen (where `~`'s lines type).
func _build_shell(rng: RandomNumberGenerator, out: Dictionary) -> void:
	if layout.shell.is_empty():
		return
	var kit := ShapeKit.new()
	var b := {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true), "mark": kit.bucket(Vector3.ZERO, false, false)}
	var face: Vector3 = layout.shell["face"]
	var screen := {"at": face - layout.shell["out"] * 0.35, "out": layout.shell["out"], "size": RuinsLayout.SHELL_SCREEN}
	var lamp := RuinsPieces.records_screen(kit, b, screen, ruins.shell_lines, rng)
	var mesh := ArrayMesh.new()
	var mats := _mats()
	kit.commit(b["body"], mesh)
	mesh.surface_set_material(0, mats["body"])
	kit.commit(b["light"], mesh)
	mesh.surface_set_material(1, mats["light"])
	out["shell"] = {"mesh": mesh, "lamp": lamp, "screen": screen, "triangles": (kit.count(b["body"]) + kit.count(b["light"])) / 3}


## The water (M6), when the set has it: a watertight tensor-product grid under the lowest floor, denser across the
## playable district so swells resolve cleanly and cut out around any breach shaft/pocket below the water surface.
func _build_water(out: Dictionary) -> void:
	if ruins.water <= 0.0:
		return
	var wy := layout.floor_y(layout.exit_cell) - ruins.water
	var half := WATER_SIZE * 0.5
	var has_cut := false
	var cut_min := Vector2.ZERO
	var cut_max := Vector2.ZERO
	if not layout.pocket.is_empty():
		var deck: Vector3 = layout.pocket["center"]
		if wy > deck.y - 0.5:
			has_cut = true
			var ph := RuinsLayout.POCKET_M * 0.5 + 1.0
			cut_min = Vector2(deck.x - ph, deck.z - ph)
			cut_max = Vector2(deck.x + ph, deck.z + ph)
			if layout.breach_cell != Vector2i(-1, -1):
				var bc := layout.center(layout.breach_cell)
				var bh := RuinsLayout.BREACH_OPENING * 0.5 + 1.0
				cut_min = Vector2(minf(cut_min.x, bc.x - bh), minf(cut_min.y, bc.z - bh))
				cut_max = Vector2(maxf(cut_max.x, bc.x + bh), maxf(cut_max.y, bc.z + bh))
	var raw_x: Array[float] = [-half, -240.0, -140.0, 140.0, 240.0, half]
	var raw_z: Array[float] = [-half, -240.0, -140.0, 140.0, 240.0, half]
	const INNER := 80.0
	const STEPS := 48
	for i in STEPS + 1:
		var v := lerpf(-INNER, INNER, float(i) / float(STEPS))
		raw_x.append(v)
		raw_z.append(v)
	if has_cut:
		raw_x.append(cut_min.x)
		raw_x.append(cut_max.x)
		raw_z.append(cut_min.y)
		raw_z.append(cut_max.y)
	var xs := _water_stops(raw_x)
	var zs := _water_stops(raw_z)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tris := 0
	for iz in zs.size() - 1:
		var z0 := zs[iz]
		var z1 := zs[iz + 1]
		var cz := (z0 + z1) * 0.5
		for ix in xs.size() - 1:
			var x0 := xs[ix]
			var x1 := xs[ix + 1]
			var cx := (x0 + x1) * 0.5
			if has_cut and cx > cut_min.x and cx < cut_max.x and cz > cut_min.y and cz < cut_max.y:
				continue
			var p00 := Vector3(x0, 0.0, z0)
			var p10 := Vector3(x1, 0.0, z0)
			var p11 := Vector3(x1, 0.0, z1)
			var p01 := Vector3(x0, 0.0, z1)
			for p in [p00, p10, p11, p00, p11, p01]:
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2(p.x / WATER_SIZE + 0.5, p.z / WATER_SIZE + 0.5))
				st.add_vertex(p)
			tris += 2
	out["water"] = {"mesh": st.commit(), "y": wy, "triangles": tris}


static func _water_stops(raw: Array[float]) -> PackedFloat32Array:
	raw.sort()
	var stops := PackedFloat32Array()
	for v in raw:
		if stops.is_empty() or v - stops[stops.size() - 1] > 0.05:
			stops.append(v)
	return stops


## The breach's pieces (C37), when the plan has one: the gangway out from the gate; the pocket's deck (its slabs on the
## district's grid), its parapets, a dead terminal and drives on it, the void's glow far under it; the remnant's tower
## (in its chunk) and its sign, a mesh of its own (out["remnant"]: its body and its light, the light given a material
## of its own as it is shown) with its lamp's place.
func _build_breach(near_kit: Callable, dice: Callable, out: Dictionary) -> void:
	if not layout.gangway.is_empty():
		var at: Array = near_kit.call(layout.gangway["at"])
		RuinsPieces.gangway(at[0], at[1], layout.gangway, dice.call("gangway", 0))
	if layout.pocket.is_empty():
		return
	var deck: Vector3 = layout.pocket["center"]
	var cells := int(RuinsLayout.POCKET_M / RuinsLayout.CELL_M)
	for z in cells:
		for x in cells:
			var mid := deck + Vector3((x - (cells - 1) * 0.5) * RuinsLayout.CELL_M, 0, (z - (cells - 1) * 0.5) * RuinsLayout.CELL_M)
			var rims := (1 if z == 0 else 0) | (2 if x == cells - 1 else 0) | (4 if z == cells - 1 else 0) | (8 if x == 0 else 0)
			var r: RandomNumberGenerator = dice.call("deck", z * 8 + x)
			var at: Array = near_kit.call(mid)
			RuinsPieces.slab_at(at[0], at[1], mid, clampf(r.randf_range(0.35, 0.8), 0.0, 1.0), rims)
			for side in 4:
				if rims & (1 << side) == 0:
					continue
				var o := Vector3(RuinsLayout.SIDES[side].x, 0, RuinsLayout.SIDES[side].y)
				RuinsPieces.edge_at(at[0], at[1], mid + o * RuinsLayout.CELL_M * 0.5, o, false, false, dice.call("deck_edge", z * 32 + x * 4 + side))
	var gr: RandomNumberGenerator = dice.call("deck_gear", 0)
	var out_way := (deck - layout.center(layout.breach_cell)) * Vector3(1, 0, 1)
	out_way = out_way.normalized() if out_way.length() > 0.1 else Vector3(0, 0, -1)
	var side_way := Vector3(-out_way.z, 0, out_way.x)
	var terminal := {"kind": "terminal", "at": deck + out_way * 3.6 + side_way * 3.2, "yaw": atan2(out_way.x, out_way.z) + PI, "size": RuinsLayout.COVER[1][1], "seed": gr.randi()}
	var drives := {"kind": "drives", "at": deck + out_way * 4.2 - side_way * 3.6, "yaw": gr.randf_range(-0.4, 0.4), "size": RuinsLayout.COVER[2][1], "seed": gr.randi()}
	var rubble := {"kind": "rubble", "at": deck - side_way * 3.8 - out_way * 2.0, "yaw": gr.randf_range(-0.3, 0.3) + PI * 0.5, "size": RuinsLayout.COVER[3][1], "seed": gr.randi()}
	for p in [terminal, drives, rubble]:
		var at: Array = near_kit.call(p["at"])
		RuinsPieces.cover(at[0], at[1], p, dice.call("deck_cover", int(p["seed"]) & 0xffff))
	out["terminals"].append(Transform3D(Basis(Vector3.UP, terminal["yaw"]), terminal["at"]) * Vector3(0, 1.1, -0.5))
	var void_at: Array = near_kit.call(deck)
	var vk: ShapeKit = void_at[0]
	vk.pose = Transform3D(Basis.IDENTITY, deck + Vector3(0, -30.0, 0))
	RuinsPieces.paint_light(vk, gr.randf(), 1.0, RuinsPieces.Slot.VOID, 1.4)
	RuinsPieces.light_quad(vk, void_at[1]["light"], Vector3.ZERO, Vector2.ONE * RuinsLayout.POCKET_M * 2.0, Vector3.UP)
	if ruins.breach_core:
		# The core's heat (M6): a red glow far under the deck in place of a remnant, dark until a mission lights it.
		var glow := PlaneMesh.new()
		glow.size = Vector2.ONE * RuinsLayout.POCKET_M * 5.0
		out["core"] = {"mesh": glow, "at": deck + Vector3(0, -8.0, 0)}
		return
	var t: Dictionary = layout.remnant["tower"]
	var tower_at: Array = near_kit.call(t["at"])
	RuinsPieces.rack_tower(tower_at[0], tower_at[1], t, dice.call("remnant", 0), false)
	var kit := ShapeKit.new()
	var b := {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true)}
	var lamp := RuinsPieces.sign(kit, b, t, layout.remnant["sign"], dice.call("remnant_sign", 0))
	var mesh := ArrayMesh.new()
	var mats := _mats()
	kit.commit(b["body"], mesh)
	mesh.surface_set_material(0, mats["body"])
	kit.commit(b["light"], mesh)
	mesh.surface_set_material(1, mats["light"])
	out["remnant"] = {"mesh": mesh, "lamp": lamp}


## The debris drifting in the void round the district: broken slabs and torn-off rack modules, two rings of them, each
## a mesh turned about the district's middle as it is drawn (nothing rebuilt).
func _drift_meshes() -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:drift" % ruins.seed)
	var ext := layout.half_extent()
	var mats := _mats()
	for ring in DRIFT_TURN.size():
		var kit := ShapeKit.new()
		var b := {"body": kit.bucket(Vector3.ZERO, true, true), "light": kit.bucket(Vector3.ZERO, false, true), "floor": kit.bucket(Vector3.ZERO, false, true)}
		for i in DRIFT_PIECES / DRIFT_TURN.size():
			var a := rng.randf() * TAU
			var d := rng.randf_range(maxf(ext.x, ext.y) + 22.0, maxf(ext.x, ext.y) + 95.0)
			var at := Vector3(sin(a) * d, rng.randf_range(-36.0, 30.0), cos(a) * d)
			var turn := Basis.from_euler(Vector3(rng.randf_range(-1.2, 1.2), rng.randf() * TAU, rng.randf_range(-1.2, 1.2)))
			kit.pose = Transform3D(turn, at)
			if rng.randf() < 0.5:
				RuinsPieces.paint_body(kit, 0.6, 0.8)
				kit.box(b["body"], Vector3.ZERO, Vector3(rng.randf_range(2.0, 6.0), rng.randf_range(0.4, 0.7), rng.randf_range(1.5, 4.0)))
				RuinsPieces.paint_light(kit, rng.randf(), rng.randf_range(0.4, 1.0), RuinsPieces.Slot.STRIP, 1.6)
				kit.box(b["light"], Vector3(0, 0.36, 0), Vector3(rng.randf_range(0.8, 2.0), 0.04, 0.05))
			else:
				var w := rng.randf_range(1.8, 3.0)
				RuinsPieces._rack_module(kit, b, w, w * 0.6, rng.randf_range(1.8, 2.6), rng, rng.randf_range(0.3, 0.9), true, false, rng.randf())
		var mesh := ArrayMesh.new()
		for part in ["body", "light"]:
			if kit.count(b[part]) > 0:
				kit.commit(b[part], mesh)
				mesh.surface_set_material(mesh.get_surface_count() - 1, mats[part])
		mesh.set_meta(&"triangles", (kit.count(b["body"]) + kit.count(b["light"])) / 3)
		out.append(mesh)
	return out


## The haze: soft cards in the void round the district and up through its holes (steam, in the rain).
func _haze_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:haze" % ruins.seed)
	var ext := layout.half_extent()
	var card := func(at: Vector3, size: Vector2, facing: Vector3, slot: float, rise: float) -> void:
		var right := Vector3.UP.cross(facing).normalized()
		var up := Vector3.UP
		var c := [at - right * size.x * 0.5, at + right * size.x * 0.5, at + right * size.x * 0.5 + up * size.y, at - right * size.x * 0.5 + up * size.y]
		var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
		var colour := Color(rng.randf(), rise, slot, 1.0)
		for i in [0, 1, 2, 0, 2, 3]:
			st.set_color(colour)
			st.set_uv(uv[i])
			st.set_normal(facing)
			st.add_vertex(c[i])
	for i in 34:
		var a := rng.randf() * TAU
		var d := rng.randf_range(maxf(ext.x, ext.y) + 8.0, maxf(ext.x, ext.y) + 120.0)
		var at := Vector3(sin(a) * d, rng.randf_range(-40.0, 18.0), cos(a) * d)
		card.call(at, Vector2(rng.randf_range(24.0, 70.0), rng.randf_range(10.0, 34.0)), -at.normalized() * Vector3(1, 0, 1), 0.0, rng.randf_range(0.0, 0.3))
	for h in layout.holes:
		var mid := (layout.center(h["rect"].position) + layout.center(h["rect"].end - Vector2i.ONE)) * 0.5
		for k in 3:
			var facing := Vector3(sin(k * 1.05), 0, cos(k * 1.05))
			card.call(mid + Vector3(0, -2.0, 0), Vector2(3.4, 9.0), facing, 1.0, 1.0)
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _mats()["haze"])
	mesh.set_meta(&"cards", 34 + 3 * layout.holes.size())
	return mesh


func _show() -> void:
	for m in _built["meshes"]:
		var node := MeshInstance3D.new()
		node.name = m["name"]
		node.mesh = m["mesh"]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if m["shadow"] else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
		if m["far"]:
			_giants.append(node)
	for i in _built["drift"].size():
		var ring := MeshInstance3D.new()
		ring.name = "Drift%d" % i
		ring.mesh = _built["drift"][i]
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		_drift.append(ring)
	var haze := MeshInstance3D.new()
	haze.name = "Haze"
	haze.mesh = _built["haze"]
	haze.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(haze)
	var body := StaticBody3D.new()
	body.name = "Collision"
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	for s in _built["shapes"]:
		var shape := CollisionShape3D.new()
		shape.transform = s[0]
		shape.shape = s[1]
		body.add_child(shape)
	_lamps.clear()
	for i in mini(_built["signs"].size(), SIGN_LAMPS):
		var s: Array = _built["signs"][i]
		_lamp(s[0], s[1], 7.0, 26.0)
	for i in mini(_built["terminals"].size(), TERMINAL_LAMPS):
		_lamp(_built["terminals"][i], RuinsPieces.Slot.SCREEN, 0.9, 4.5)
	for mid in _built["holes"]:
		_lamp(mid + Vector3(0, -2.5, 0), RuinsPieces.Slot.VOID, 2.5, 9.0)
	_weather()
	var tips: Array = _built["tips"]
	for i in mini(tips.size(), SPARKS):
		_spark_at(tips[(i * 5) % tips.size()])
	_show_breach()
	_show_shop()
	_show_vault()
	_show_board()
	_show_shell()
	_show_water()
	if not layout.field.is_empty():
		_field = CacheField.new()
		_field.layout = layout
		add_child(_field)


## The shop's storefront (M2), its light on its timer.
func _show_shop() -> void:
	if not _built.has("shop"):
		return
	var front := MeshInstance3D.new()
	front.name = "Shop"
	front.mesh = _built["shop"]["mesh"]
	_shop_light = (_mats()["light"] as ShaderMaterial).duplicate() as ShaderMaterial
	front.set_surface_override_material(1, _shop_light)
	add_child(front)
	_shop_lamp = OmniLight3D.new()
	_shop_lamp.name = "ShopLamp"
	_shop_lamp.position = _built["shop"]["lamp"]
	_shop_lamp.omni_range = 11.0
	_shop_lamp.omni_attenuation = 1.3
	_shop_lamp.shadow_enabled = false
	add_child(_shop_lamp)
	_lamps.append({"light": _shop_lamp, "slot": RuinsPieces.Slot.SIGN_B, "energy": SHOP_LAMP, "shop": true})
	_shop_t = 0.0
	_step_shop(0.0)


## The crontab board (M5), lit: its screen's lamp on from the start.
func _show_board() -> void:
	if not _built.has("board"):
		return
	var node := MeshInstance3D.new()
	node.name = "Board"
	node.mesh = _built["board"]["mesh"]
	add_child(node)
	_board_lamp = OmniLight3D.new()
	_board_lamp.name = "BoardLamp"
	_board_lamp.position = _built["board"]["lamp"]
	_board_lamp.omni_range = 12.0
	_board_lamp.omni_attenuation = 1.2
	_board_lamp.shadow_enabled = false
	_board_lamp.light_energy = BOARD_LAMP
	add_child(_board_lamp)
	_lamps.append({"light": _board_lamp, "slot": RuinsPieces.Slot.SCREEN, "energy": BOARD_LAMP})
	_push_lamps()


## The shell's screen (M6), dark: its light at power 0 until a mission wakes it (wake_shell()).
func _show_shell() -> void:
	if not _built.has("shell"):
		return
	var node := MeshInstance3D.new()
	node.name = "Shell"
	node.mesh = _built["shell"]["mesh"]
	_shell_light = (_mats()["light"] as ShaderMaterial).duplicate() as ShaderMaterial
	_shell_light.set_shader_parameter("power", 0.0)
	node.set_surface_override_material(1, _shell_light)
	add_child(node)
	_shell_lamp = OmniLight3D.new()
	_shell_lamp.name = "ShellLamp"
	_shell_lamp.position = _built["shell"]["lamp"]
	_shell_lamp.omni_range = 14.0
	_shell_lamp.omni_attenuation = 1.2
	_shell_lamp.shadow_enabled = false
	_shell_lamp.light_energy = 0.0
	add_child(_shell_lamp)
	_lamps.append({"light": _shell_lamp, "slot": RuinsPieces.Slot.SCREEN, "energy": 0.0, "shell": true})


## The water (M6): its plane under the lowest floor, its lamps pushed with the district's.
func _show_water() -> void:
	if not _built.has("water"):
		return
	_water = MeshInstance3D.new()
	_water.name = "Water"
	_water.mesh = _built["water"]["mesh"]
	_water.position = Vector3(0, float(_built["water"]["y"]), 0)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER_SHADER
	var pal: Dictionary = RuinsRegister.PALETTES.get(ruins.palette, {})
	_water_mat.set_shader_parameter("deep_color", pal.get("water", Color(0.008, 0.012, 0.03)))
	_water_mat.set_shader_parameter("rim_color", pal.get("water_rim", RuinsRegister.RAIN_INDIGO))
	_water_mat.set_shader_parameter("glow_color", pal.get("water_glow", Color(0.0, 0.0, 0.0)))  # M7: a sea of heat
	_water_mat.set_shader_parameter("lamps_undimmed", true)
	_water.material_override = _water_mat
	add_child(_water)
	_push_water()


## True for a district with a shell (M6); its screen (world space, as the board's); where its light falls.
func has_shell() -> bool:
	return _built.has("shell")


func shell_screen() -> Dictionary:
	return _built["shell"]["screen"] if _built.has("shell") else {}


func shell_at() -> Vector3:
	return _shell_lamp.global_position if _shell_lamp != null else Vector3.INF


## The shell's screen wakes (M6): lit over SHELL_S as the vault's is; nothing without one, or once it is lit.
func wake_shell() -> bool:
	if _shell_light == null or _shell_t >= 0.0:
		return false
	_shell_t = 0.0
	return true


## How lit the shell's screen is, 0 to 1.
func shell_power() -> float:
	return _shell_power


func _step_shell(delta: float) -> void:
	if _shell_t < 0.0 or _shell_light == null:
		return
	_shell_t += delta
	var k := clampf(_shell_t / SHELL_S, 0.0, 1.0)
	var tick := int(floor(_shell_t * 24.0))
	var dice := fposmod(sin(float(tick) * 12.9898 + 3.0) * 43758.5453, 1.0)
	var on := 0.0
	if k < 1.0:
		on = 1.0 if dice < k * k * 1.3 else 0.05
	else:
		on = 0.5 if dice < 0.02 else 1.0
	if is_equal_approx(on, _shell_power):
		return
	_shell_power = on
	_shell_light.set_shader_parameter("power", on)
	for lamp in _lamps:
		if lamp.get("shell", false):
			lamp["energy"] = SHELL_LAMP * on
	_push_lamps()


## True for a district with water (M6), and its surface's height (world space), or -INF.
func has_water() -> bool:
	return _water != null


func water_y() -> float:
	return _water.global_position.y if _water != null else -INF


## True for a district with a crontab board (M5); where its screen stands (world space: its foot's middle, the way it
## faces and its size), or {}; and where its light falls, or Vector3.INF.
func has_board() -> bool:
	return _built.has("board")


func board_screen() -> Dictionary:
	return _built["board"]["screen"] if _built.has("board") else {}


func board_at() -> Vector3:
	return _board_lamp.global_position if _board_lamp != null else Vector3.INF


## The records screen and the console (M4), the screen dark: its light at power 0 and its redaction mark unlit until a
## mission lights it (light_vault()).
func _show_vault() -> void:
	if not _built.has("vault"):
		return
	var node := MeshInstance3D.new()
	node.name = "Vault"
	node.mesh = _built["vault"]["mesh"]
	_vault_light = (_mats()["light"] as ShaderMaterial).duplicate() as ShaderMaterial
	_vault_light.set_shader_parameter("power", 0.0)
	node.set_surface_override_material(1, _vault_light)
	# The redaction bar: unshaded, so its colour is its albedo alone (an unshaded material draws no emission), driven
	# over 1.0 as the screen wakes so the glow pass takes it.
	_vault_mark = StandardMaterial3D.new()
	_vault_mark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_vault_mark.albedo_color = Palette.HOSTILE_RED * VAULT_MARK_OFF
	_vault_mark.disable_fog = true
	node.set_surface_override_material(2, _vault_mark)
	add_child(node)
	_vault_lamp = OmniLight3D.new()
	_vault_lamp.name = "VaultLamp"
	_vault_lamp.position = _built["vault"]["lamp"]
	_vault_lamp.omni_range = 16.0
	_vault_lamp.omni_attenuation = 1.2
	_vault_lamp.shadow_enabled = false
	_vault_lamp.light_energy = 0.0
	add_child(_vault_lamp)
	_lamps.append({"light": _vault_lamp, "slot": RuinsPieces.Slot.SCREEN, "energy": 0.0, "vault": true})


## The breach's hatch over its shaft, and the remnant's sign, dark (C37).
func _show_breach() -> void:
	if layout.breach_cell == Vector2i(-1, -1):
		return
	_hatch = RuinsVent.new()
	_hatch.name = "Breach"
	_hatch.hatch = true
	_hatch.size = RuinsLayout.BREACH_OPENING
	_hatch.position = layout.center(layout.breach_cell)
	add_child(_hatch)
	if _built.has("core"):
		# The core's heat (M6): a procedural convecting magma sea under the deck and a red lamp, both dark until lit (light_remnant()).
		var glow := MeshInstance3D.new()
		glow.name = "Core"
		glow.mesh = _built["core"]["mesh"]
		var core_at: Vector3 = _built["core"]["at"]
		glow.position = core_at
		glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var core_world: Vector3 = global_transform * core_at
		_core_mat = ShaderMaterial.new()
		_core_mat.shader = CORE_SHADER
		_core_mat.set_shader_parameter("core_color", Palette.CRIMSON)
		_core_mat.set_shader_parameter("heat", 0.0)
		_core_mat.set_shader_parameter("core_center", Vector2(core_world.x, core_world.z))
		_core_mat.set_shader_parameter("core_radius", RuinsLayout.POCKET_M * 1.4)
		glow.material_override = _core_mat
		add_child(glow)
		_core_lamp = OmniLight3D.new()
		_core_lamp.name = "CoreLamp"
		_core_lamp.position = (_built["core"]["at"] as Vector3) + Vector3(0, 11.5, 0)  # over the deck: the heat on everything
		_core_lamp.omni_range = 34.0
		_core_lamp.omni_attenuation = 1.1
		_core_lamp.light_color = Palette.HOSTILE_RED
		_core_lamp.shadow_enabled = false
		_core_lamp.light_energy = 0.0
		add_child(_core_lamp)
	if not _built.has("remnant"):
		return
	var sign := MeshInstance3D.new()
	sign.name = "Remnant"
	sign.mesh = _built["remnant"]["mesh"]
	_remnant_light = (_mats()["light"] as ShaderMaterial).duplicate() as ShaderMaterial
	_remnant_light.set_shader_parameter("power", 0.0)
	sign.set_surface_override_material(1, _remnant_light)
	add_child(sign)
	_remnant_lamp = OmniLight3D.new()
	_remnant_lamp.name = "RemnantLamp"
	_remnant_lamp.position = _built["remnant"]["lamp"]
	_remnant_lamp.omni_range = 30.0
	_remnant_lamp.omni_attenuation = 1.2
	_remnant_lamp.shadow_enabled = false
	_remnant_lamp.light_energy = 0.0
	add_child(_remnant_lamp)
	_lamps.append({"light": _remnant_lamp, "slot": RuinsPieces.Slot.SIGN_A, "energy": 0.0, "remnant": true})


# --- The breach (C37). ---

## The breach's hatch (a RuinsVent), or null in a district without one.
func breach() -> RuinsVent:
	return _hatch


## The grid splits: the breach's hatch swings open over its shaft (nothing, without one). True when it opened now.
func open_breach() -> bool:
	if _hatch == null or _hatch.is_open():
		return false
	_hatch.open()
	return true


## The remnant's sign flickers on in the dark, over REMNANT_S (nothing, without one, or when it is already lit); in a
## district whose pocket is the core's (M6), the core's heat comes up instead.
func light_remnant() -> bool:
	if (_remnant_light == null and _core_mat == null) or _remnant_t >= 0.0:
		return false
	_remnant_t = 0.0
	return true


## How lit the remnant's sign is, 0 to 1 (0 without one).
func remnant_power() -> float:
	return _remnant_power


## Where the remnant's sign is (the place in front of its face, world space), or Vector3.INF without one.
func remnant_at() -> Vector3:
	return _remnant_lamp.global_position if _remnant_lamp != null else Vector3.INF


# --- The vault (M4). ---

## The records screen lights (STORY.md mission 4: the records read), over VAULT_S, catching as the remnant's sign does;
## nothing in a district without one, or once it is lit. True when it began now.
func light_vault() -> bool:
	if _vault_light == null or _vault_t >= 0.0:
		return false
	_vault_t = 0.0
	return true


## How lit the records screen is, 0 to 1 (0 without one).
func vault_power() -> float:
	return _vault_power


## Where the records screen's light falls (in front of it, world space), or Vector3.INF without one.
func vault_at() -> Vector3:
	return _vault_lamp.global_position if _vault_lamp != null else Vector3.INF


## True for a district with a records screen.
func has_vault() -> bool:
	return _vault_light != null


func _step_vault(delta: float) -> void:
	if _vault_t < 0.0 or _vault_light == null:
		return
	_vault_t += delta
	var k := clampf(_vault_t / VAULT_S, 0.0, 1.0)
	# A screen waking: dark, lines of it flashing in and dropping out, then steady, a rare flicker after.
	var tick := int(floor(_vault_t * 26.0))
	var dice := fposmod(sin(float(tick) * 12.9898 + 7.0) * 43758.5453, 1.0)
	var on := 0.0
	if k < 1.0:
		on = 1.0 if dice < k * k * 1.3 else 0.05
		if k > 0.5 and k < 0.58:
			on = 0.05
	else:
		on = 0.4 if dice < 0.01 else 1.0
	if is_equal_approx(on, _vault_power):
		return  # nothing touched while it holds (lit, that is nearly every frame)
	_vault_power = on
	_vault_light.set_shader_parameter("power", on)
	if _vault_mark != null:
		_vault_mark.albedo_color = Palette.HOSTILE_RED * maxf(VAULT_MARK_OFF, VAULT_MARK * on)
	for lamp in _lamps:
		if lamp.get("vault", false):
			lamp["energy"] = VAULT_LAMP * on
	_push_lamps()


# --- The walkers' way (M2). ---

## The way from `from` to `to` (world space) round the ruins for a walker (RuinsLayout.walk_route()), keeping each
## waypoint on its terrace's floor plus `from`'s lift over its own floor.
func walk_route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var out := layout.walk_route(to_local(from), to_local(to)) if layout != null else PackedVector3Array()
	var lift := from.y - floor_y_at(from)
	for k in out.size():
		out[k] = to_global(out[k])
		out[k].y += lift
	return out


# --- The cache field (M3). ---

## Its cache field (scripts/ruins/cache_field.gd), or null for a district without one.
func field() -> CacheField:
	return _field if _field != null and is_instance_valid(_field) else null


## The rain stops for `seconds` (M3, docs/STORY.md mission 3's end beat: "the last core dies and the rain stops for one
## second"): every drop and glyph of its weather held where it hangs, and the arena's shader clock held with it, so the code
## in its walls stops falling too; then all of it runs on.
func hush(seconds: float) -> void:
	_hush_left = maxf(_hush_left, seconds)
	ArenaArt.hold_clock(seconds)
	for p in [_rain, _motes, _glyphs]:
		if p != null:
			(p as GPUParticles3D).speed_scale = 0.0


## True while its weather holds still.
func hushed() -> bool:
	return _hush_left > 0.0


func _step_hush(delta: float) -> void:
	if _hush_left <= 0.0:
		return
	_hush_left -= delta
	if _hush_left <= 0.0:
		for p in [_rain, _motes, _glyphs]:
			if p != null:
				(p as GPUParticles3D).speed_scale = 1.0


# --- The shop (M2). ---

## The shop's lights go out for good (its timer stopped: init owns it now): a last stutter, then dark. True when they
## were lit; nothing in a district without a shop.
func shop_dark() -> bool:
	if _shop_light == null or _shop_dark_t >= 0.0:
		return false
	_shop_dark_t = 0.0
	return true


## How lit the shop is now, 0 to 1 (0 without one).
func shop_power() -> float:
	return _shop_power


## Where the shop's light falls (in front of its door, world space), or Vector3.INF without one.
func shop_at() -> Vector3:
	return _shop_lamp.global_position if _shop_lamp != null else Vector3.INF


## The shop's timer (M2): lit most of each SHOP_TIMER_S, stuttering out, dark a moment, stuttering back; once dark, a last
## stutter over SHOP_DARK_S and out.
func _step_shop(delta: float) -> void:
	if _shop_light == null:
		return
	var tick := int(floor((_shop_t + _shop_dark_t) * 24.0))
	var dice := fposmod(sin(float(tick) * 78.233) * 43758.5453, 1.0)
	var on := 1.0
	if _shop_dark_t >= 0.0:
		_shop_dark_t += delta
		var k := clampf(_shop_dark_t / SHOP_DARK_S, 0.0, 1.0)
		on = (0.0 if dice < 0.25 + k else 1.0 - k) if k < 1.0 else 0.0
	else:
		_shop_t = fmod(_shop_t + delta, SHOP_TIMER_S)
		var u := _shop_t / SHOP_TIMER_S
		if u > 0.8 and u < 0.86:
			on = 1.0 if dice < 0.5 else 0.1
		elif u >= 0.86 and u < 0.93:
			on = 0.06
		elif u >= 0.93:
			on = 1.0 if dice < 0.7 else 0.1
		elif dice < 0.012:
			on = 0.4
	if on == _shop_power and delta > 0.0:
		return
	_shop_power = on
	_shop_light.set_shader_parameter("power", on)
	for lamp in _lamps:
		if lamp.get("shop", false):
			lamp["energy"] = SHOP_LAMP * on
	_push_lamps()


func _step_remnant(delta: float) -> void:
	if _remnant_t < 0.0 or (_remnant_light == null and _core_mat == null):
		return
	_remnant_t += delta
	var k := clampf(_remnant_t / REMNANT_S, 0.0, 1.0)
	# A dead tube catching: dark, a stutter of flashes coming quicker, a drop out, then lit, a last flicker now and then.
	var tick := int(floor(_remnant_t * 22.0))
	var dice := fposmod(sin(float(tick) * 12.9898) * 43758.5453, 1.0)
	var on := 0.0
	if k < 1.0:
		on = 1.0 if dice < k * k * 1.2 else 0.04
		if k > 0.62 and k < 0.7:
			on = 0.04
	else:
		on = 0.35 if dice < 0.015 else 1.0
	if _core_mat != null:
		# The core (M6): a slow swell of heat under the flicker, never quite steady.
		var heat: float = on * (0.85 + 0.15 * sin(_remnant_t * 2.3))
		_core_mat.set_shader_parameter("heat", heat * _core_heat_scale)
		if _core_lamp != null:
			_core_lamp.light_energy = CORE_LAMP * heat * ArenaArt.light_level
	if is_equal_approx(on, _remnant_power):
		return
	_remnant_power = on
	if _remnant_light != null:
		_remnant_light.set_shader_parameter("power", on)
		for lamp in _lamps:
			if lamp.get("remnant", false):
				lamp["energy"] = 9.0 * on
		_push_lamps()


func _lamp(at: Vector3, slot: int, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.omni_range = reach
	light.omni_attenuation = 1.4
	light.shadow_enabled = false
	add_child(light)
	_lamps.append({"light": light, "slot": slot, "energy": energy})


# --- Weather and sparks. ---

func _weather() -> void:
	var share := ParticleFx.share()
	_rain = _emitter("Rain", int(RAIN_AMOUNT * share), 0.85, _rain_process(), _quad(Vector2(0.012, 0.75)), _particle_material(Color(0.6, 0.55, 1.0, 0.32), BaseMaterial3D.BILLBOARD_FIXED_Y, null))
	_motes = _emitter("Motes", int(MOTE_AMOUNT * share), 9.0, _mote_process(), _quad(Vector2(0.05, 0.05)), _particle_material(Color(Palette.MINT, 0.8), BaseMaterial3D.BILLBOARD_PARTICLES, null))
	var glyph_mat := _particle_material(Color(Palette.MATRIX_GREEN, 0.9), BaseMaterial3D.BILLBOARD_PARTICLES, _glyph_atlas())
	glyph_mat.particles_anim_h_frames = 8
	glyph_mat.particles_anim_v_frames = 8
	glyph_mat.particles_anim_loop = false
	_glyphs = _emitter("Glyphs", int(GLYPH_AMOUNT * share), 4.5, _glyph_process(), _quad(Vector2(0.13, 0.16)), glyph_mat)


func _emitter(label: String, amount: int, life: float, process: ParticleProcessMaterial, mesh: Mesh, mat: Material) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = label
	p.amount = maxi(amount, 1)
	p.lifetime = life
	p.local_coords = false
	p.process_material = process
	p.draw_pass_1 = mesh
	p.material_override = mat
	p.visibility_aabb = AABB(Vector3(-60, -40, -60), Vector3(120, 80, 120))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.preprocess = minf(life, 3.0)
	add_child(p)
	return p


static func _quad(size: Vector2) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = size
	return q


static func _particle_material(colour: Color, billboard: int, texture: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode = billboard
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(colour.r * 2.2, colour.g * 2.2, colour.b * 2.2, colour.a)
	m.disable_receive_shadows = true
	# Faded out close to the eye, so nothing of the weather fills the view.
	m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA
	m.distance_fade_min_distance = 1.2
	m.distance_fade_max_distance = 4.5
	if texture != null:
		m.albedo_texture = texture
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return m


func _rain_process() -> ParticleProcessMaterial:
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(26, 1, 26)
	p.direction = Vector3(0.08, -1, 0.04)
	p.spread = 2.0
	p.initial_velocity_min = 24.0
	p.initial_velocity_max = 30.0
	p.gravity = Vector3.ZERO
	p.color = Color(1, 1, 1, 0.55)
	return p


func _mote_process() -> ParticleProcessMaterial:
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(30, 9, 30)
	p.direction = Vector3(0, 1, 0)
	p.spread = 25.0
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.7
	p.gravity = Vector3.ZERO
	p.scale_min = 0.5
	p.scale_max = 1.6
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.2, Color(1, 1, 1, 1))
	fade.add_point(0.8, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	p.color_ramp = ramp
	return p


func _glyph_process() -> ParticleProcessMaterial:
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(28, 6, 28)
	p.direction = Vector3(0, -1, 0)
	p.spread = 0.0
	p.initial_velocity_min = 2.5
	p.initial_velocity_max = 7.0
	p.gravity = Vector3.ZERO
	p.anim_offset_min = 0.0
	p.anim_offset_max = 1.0
	p.scale_min = 0.7
	p.scale_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	p.color_ramp = ramp
	return p


## 64 code-rain glyphs, made here from seeded bits (the code rain's 4 by 6 grid, mirrored), never a font file; made
## once a run (the weather's and the vents' glyphs, C37).
static func _glyph_atlas() -> ImageTexture:
	if _atlas != null:
		return _atlas
	var image := Image.create(64, 80, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 0xC0DE
	for g in 64:
		var ox := (g % 8) * 8
		var oy := (g / 8) * 10
		for y in 6:
			for x in 2:
				if rng.randf() < 0.5:
					image.set_pixel(ox + 2 + x, oy + 2 + y, Color.WHITE)
					image.set_pixel(ox + 5 - x, oy + 2 + y, Color.WHITE)
	_atlas = ImageTexture.create_from_image(image)
	return _atlas


func _spark_at(tip: Vector3) -> void:
	var p := ParticleProcessMaterial.new()
	p.direction = Vector3(0, -1, 0)
	p.spread = 70.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 5.0
	p.gravity = Vector3(0, -9.8, 0)
	p.scale_min = 0.6
	p.scale_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.95, 0.8, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1.0, 0.5, 0.15, 0))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	p.color_ramp = ramp
	var e := _emitter("Spark", maxi(int(SPARK_AMOUNT * ParticleFx.share()), 4), 0.7, p, _quad(Vector2(0.025, 0.12)), _particle_material(Color(1.0, 0.9, 0.7, 1.0), BaseMaterial3D.BILLBOARD_FIXED_Y, null))
	e.one_shot = true
	e.explosiveness = 0.9
	e.emitting = false
	e.preprocess = 0.0
	e.position = tip
	e.visibility_aabb = AABB(Vector3(-6, -8, -6), Vector3(12, 12, 12))
	var light := OmniLight3D.new()
	light.position = tip
	light.omni_range = 6.0
	light.light_color = RuinsRegister.HOT_WHITE
	light.light_energy = 0.0
	light.shadow_enabled = false
	add_child(light)
	_sparks.append({"emitter": e, "light": light, "wait": _spark_rng.randf_range(0.2, 2.5), "flash": 0.0})


func _step_sparks(delta: float) -> void:
	for s in _sparks:
		s["wait"] -= delta
		if s["wait"] <= 0.0:
			s["wait"] = _spark_rng.randf_range(0.5, 3.6)
			s["flash"] = 1.0
			(s["emitter"] as GPUParticles3D).restart()
		s["flash"] = maxf(float(s["flash"]) - delta * 7.0, 0.0)
		(s["light"] as OmniLight3D).light_energy = 3.5 * float(s["flash"]) * ArenaArt.light_level


func _follow_camera() -> void:
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	if camera == null:
		return
	var at := camera.global_position
	if _rain != null:
		_rain.global_position = at + Vector3(0, 14, 0)
	if _motes != null:
		_motes.global_position = at
	if _glyphs != null:
		_glyphs.global_position = at + Vector3(0, 12, 0)


## The daemons' code rain (the arena's driver's nearest daemons) on the walls, and (C37) the floor's water kept clear of
## neon under them.
func _feed_rain() -> void:
	if _driver == null or not is_instance_valid(_driver):
		_driver = null
		for d in get_tree().get_nodes_in_group(&"code_rain_driver"):
			_driver = d
			break
		if _driver == null:
			return
	var uploads: int = _driver.upload_count()
	if uploads == _driver_uploads:
		return
	_driver_uploads = uploads
	for part in ["body", "floor"]:
		var mat: ShaderMaterial = _mats()[part]
		mat.set_shader_parameter("enemies", _driver.slots())
		mat.set_shader_parameter("enemy_count", _driver.slot_count() if _driver.is_enabled() else 0)


# --- For the tests. ---

## What it is made of: triangles, draw calls, collision boxes, lamps, emitters, how long its build took (ms).
func stats() -> Dictionary:
	var emitters := 0
	for child in get_children():
		if child is GPUParticles3D:
			emitters += 1
	return {"triangles": _built.get("triangles", 0), "draw_calls": int(_built.get("surfaces", 0)) + emitters + 1, "boxes": _built.get("shapes", []).size(), "lamps": _lamps.size(), "emitters": emitters, "sparks": _sparks.size(), "ms": _built.get("ms", 0), "pylons": _built.get("pylons", 0)}


## Every material it draws with: the four shared ones.
func shader_materials() -> Array:
	return materials().values()
