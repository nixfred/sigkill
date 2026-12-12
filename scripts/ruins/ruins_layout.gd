class_name RuinsLayout
extends RefCounted
## A ruins district's plan (C36), made from its set (scripts/ruins/ruins_set.gd) and nothing else: pure data, no node,
## so the tests check every set without building one, and the same set and seed always make the same plan. RuinsWorld
## (scripts/ruins/ruins_world.gd) builds it.
##
## The floor is a grid of CELL_M cells, the start at the +z end (the player looks down -z, as in the arena) and the
## exit at the -z end. Every cell is VOID (the abyss round the district), FLOOR, BLOCK (a ruin standing on it: a rack
## cluster, a directory monolith or a fallen tower) or HOLE (the floor gone, the void showing through). Made in order:
##   the outline   corners and notches cut from the rectangle into the void
##   the route     a seeded walk from the start to the exit, kept open, and a plaza in the middle for the fight
##   the ruins     blocks and holes, each kept only if every floor cell can still be walked to from the start
##   the edges     a parapet on every floor side that meets the void or a hole: PARAPET_H tall, over what a jump
##                 reaches, so nothing walks or jumps off the district; the overlooks among them are rails to look
##                 out over the abyss through
##   the points    named places a mission uses: start, exit, plaza, log_<n>, daemon_<n>, breaker_<n>, spawn_<n>,
##                 vista_<n> (a place on an overlook, looking out)
##   the cover     pieces on the floor, never on a point, kept only while every point can be walked to (checked on a
##                 grid of WALK_M squares, everything that collides grown by a player's radius)
##   the scenery   towers in the void round the edge, giants far out, cables between towers (cut ones dangling, never
##                 lower over the floor than CABLE_LOW_M), neon signs on the towers
## and `boxes`, the district's whole collision: the floor, the parapets, the blocks and the cover, every one a box.
## A set with a breach (C37) adds, after the cover (so nothing of it changes where the cover goes):
##   the breach   its cell's floor is no part of the merged floor (its own box, kind "hatch", which a mission can open)
##   the gate     the exit's side onto the void, a portal onto a gangway out into the void (still a parapet's box)
##   the pocket   a deck breach_depth under it, a little out toward the void, closed in by parapets (kind "pocket"):
##                where the player lands when the grid splits; "breach", "below" and "gate" (just inside the gate) its
##                points
##   the remnant  a tower in the void past the pocket, a dead megacorp's sign on it facing the deck
## and keeps the void's towers out of the pocket and the gangway. A set with none is planned as it always was.
## A set with a shop (M2) adds, after the ruins (so nothing of the others' plans changes):
##   the shop     the pair of floor cells on the floor's edge nearest the plaza (their backs on the void, open floor in
##                front, off the route) made a block of kind "shop", its front to the street; "shop" (at its door, where
##                its log stands), "queue" (the head of a line beside the door), "queue_1" and "queue_2" along that line
##                and "queue_end" its points, the line running straight out from the shop as far as the floor lets it
##                (cover is kept off every one of them, so the line stands clear)
## A set with a field (M3) adds, as the route is made (so the ruins plan round it, and only its own plan changes):
##   the field    a square of field_cells by field_cells floor cells round the plaza (clamped inside the floor, off the
##                start's and the exit's rows), and a ring of floor a cell wide round it, never a ruin, a hole or cover;
##                its cells' sides are a lattice of walls (`field.walls`, built and rewritten at play by scripts/ruins/
##                cache_field.gd, never in `boxes`: they come and go), a post at every corner of the lattice (in `boxes`,
##                kind "post"); "field" (its middle cell), "field_edge" (just outside it, on the start's side) and core_0
##                to core_3 (four cells round the middle, a cell in from each corner) its points, every cell of it taken
##                from the other points. field_pattern() says which walls stand written, which are mid-rewrite and which
##                are gone on each pass of a rewrite: seeded, every cell always reachable from outside it.
## A set with a vault (M4) is planned as a guarded hall instead of ruins (no dice in its floor: the same hall every time):
##   the outline  the whole rectangle, no corner cut
##   the route    a straight aisle down the middle column from the start to the exit; the plaza the hunter's bay
##   the stacks   blocks of kind "stack" (VAULT_STACK_H tall in `boxes`): on each of three gate rows every cell but the
##                aisle's, so the way through is one cell wide (where a mission's ICE seals it), and the outer columns of
##                every bay and of the deck, so the hall is lined with records
##   the deck     the VAULT_DECK rows before the exit row: the vault, the records console (`vault.console`) at its far end
##                and the records screen (`vault.screen`) past the parapet of the exit row, facing back down the hall
##   the posts    guard posts (cover of kind "post") in pairs either side of the aisle on every bay and deck row
##   the points   gate_1, gate_2 and vault_door (the aisle cell of each gate row, from the start), post_1 to post_4 (the
##                side cells of the first bay's first row and of the deck's middle), hunter_post and hunter_post_2 (the
##                aisle in the hunter's bay and on the deck), pickup_1 to pickup_4 (the aisle before the second gate, the
##                aisle before the vault door, either side of the hunter's post), vault (the deck's middle) and records
##                (in front of the console); every cell of the gates, the deck's ends and the posts' rows kept from the
##                other points
##
## Fiction only: the folder names and sign words are the set's demo text.

const REGISTERS := ["tron", "cyberpunk", "matrix", "all"]
enum Cell { VOID, FLOOR, BLOCK, HOLE }
const CELL_M := 4.0
const CELLS_LEAST := Vector2i(6, 8)
const CELLS_MOST := Vector2i(16, 24)
## The floor's top, and how thick a slab is under it.
const FLOOR_Y := 0.0
const SLAB_M := 0.6
## A parapet's height (over the 1.22 m a jump lifts the feet) and thickness; what a block's collision stands to.
const PARAPET_H := 1.3
const PARAPET_T := 0.4
const BLOCK_H := 8.0
const BLOCK_INSET := 0.3
## Where a player's middle stands over the floor (the arena's spawns), and a player's radius, for the walk grid.
const STAND_Y := 0.95
const PLAYER_R := 0.45
## The walk grid's square, metres; what a box under this height does not block (a step).
const WALK_M := 0.5
const STEP_H := 0.3
## Nothing of a cable hangs lower than this over the floor: over the tallest cover plus a jump and a head.
const CABLE_LOW_M := 4.6
## The longest name on a monolith or a sign.
const NAME_LAST := 20
## Never on a sign or a monolith: what would give away the story's author before its mission (STORY.md section 3).
const NEVER_SHOWN := ["6666", "~", "nohup", "tilde", "pid"]
## How many of each point the plan names.
const POINTS := {"log": 4, "daemon": 6, "breaker": 6, "spawn": 5}
## The vault (M4): a hall's rows from the exit end: the exit row, VAULT_DECK rows of deck, the vault door's gate row,
## VAULT_BAY_B rows (the hunter's bay), a gate row, VAULT_BAY_A rows (the first bay), a gate row, and VAULT_START rows
## before the start; how wide it must be (an odd number: the aisle is the middle column); how tall its stacks stand; its
## screen's size (across, tall); the most characters a line of its screen may run to; a guard post's box.
const VAULT_DECK := 7
const VAULT_BAY_B := 4
const VAULT_BAY_A := 3
const VAULT_START := 2
const VAULT_WIDE_LEAST := 7
const VAULT_STACK_H := 16.0
## Decay (M5): the share of the way from the start to the exit under which a piece is built clean (a pristine set's),
## and the share past which the dice may break the floor (holes) and the giants.
const DECAY_CLEAN := 0.35
const DECAY_BROKEN := 0.5
## The sealed room (M5): the floor's least width (odd: the room is centred) and length; its walls' height.
const ROOM_WIDE_LEAST := 9
const ROOM_LONG_LEAST := 8
const ROOM_WALL_H := 9.0
## The crontab board's screen (M5): wide and tall, metres; it stands on a block two cells wide.
const BOARD_SCREEN := Vector2(7.2, 4.2)
## Terraces (M6): at most so many steps down, each between these depths (over a jump, under a ramp's slope at
## RAMP_CELLS cells long), bands of at least so many rows; the ramp's cells (the route straight down it), the lip on a
## drop edge (over a step, under a jump), the cliff's and a ramp rail's thickness, the rail's height, and the screen of a
## shell at the exit end.
const TERRACES_MOST := 3
const DROP_LEAST := 3.0
const DROP_MOST := 6.0
const BAND_ROWS_LEAST := 5
const RAMP_CELLS := 2
const LIP_H := 0.6
const LIP_T := 0.3
const CLIFF_T := 0.5
const RAIL_T := 0.2
const RAIL_H := 0.9
const SHELL_SCREEN := Vector2(6.4, 3.8)
## The most cells a clearing reaches round the plaza (M7).
const CLEARING_MOST := 4
## The folder doors (W2): at most this many a district; a door's bridge and its island, smallest to biggest share; the
## island floats this far under the floor at the most.
const DOORS_MOST := 12
const DOOR_BRIDGE := Vector2(5.0, 15.0)
const DOOR_ISLAND := Vector2(2.6, 11.0)
const DOOR_SINK := Vector2(0.2, 1.6)
const VAULT_SCREEN := Vector2(11.0, 6.4)
const VAULT_LINE_LAST := 40
const VAULT_POST := Vector3(0.6, 3.4, 0.6)
const VAULT_POST_OFF := 3.0
## Cover: [kind, collision size (x across its length, y tall, z deep)], picked by the dice.
const COVER := [["toppled", Vector3(3.2, 1.25, 1.0)], ["terminal", Vector3(1.1, 1.35, 0.8)], ["drives", Vector3(1.6, 1.0, 1.2)], ["rubble", Vector3(2.2, 0.95, 1.4)], ["shard", Vector3(1.2, 1.9, 1.0)]]
## How far out the towers and the giants stand, metres from the edge or the middle, and their heights over the floor.
const TOWER_OUT := Vector2(3.0, 14.0)
const TOWER_TALL := Vector2(12.0, 46.0)
const GIANT_OUT := Vector2(70.0, 230.0)
const GIANT_TALL := Vector2(40.0, 230.0)

var ruins: RuinsSet
var size := Vector2i.ZERO
var cells := PackedByteArray()
var start_cell := Vector2i.ZERO
var exit_cell := Vector2i.ZERO
var plaza_cell := Vector2i.ZERO
## The route kept open from the start to the exit.
var route: Array[Vector2i] = []
## [{rect: Rect2i, kind: "racks"|"monolith"|"fallen", seed}]
var blocks: Array = []
## [{rect: Rect2i, seed}]
var holes: Array = []
## [{kind, at: Vector3 (the floor under its middle), yaw (radians), size: Vector3, seed}]
var cover: Array = []
## [{cell: Vector2i, side: 0 north (-z) 1 east 2 south 3 west, hole: bool, overlook: bool, seed}]
var edges: Array = []
## [{at: Vector3 (its foot), tall (over the floor), foot (below it), width, depth, yaw, lean: Vector2 (x, z degrees), seed, inside: bool}]
var towers: Array = []
var giants: Array = []
## [{from: Vector3, to: Vector3, sag (metres at the middle), cut (0: whole, else where along it, 0 to 1), seed}]
var cables: Array = []
## [{tower: index, height (over its foot's floor level), text, slot (0 or 1), upright: bool, seed}]
var signs: Array = []
## Name -> Vector3.
var points := {}
## The breach (C37): its cell ((-1, -1) for none); the gate {cell, side, out: Vector3, at: Vector3 (its middle on the
## floor line)}; the pocket {center: Vector3 (its deck's top middle), size: Vector2}; the gangway {at, out, length,
## width}; the remnant {tower, sign} (a tower's and a sign's dictionaries, as `towers` and `signs` hold). {} for none.
var breach_cell := Vector2i(-1, -1)
## The shop (M2): {rect: Rect2i, front: side index (0 north (-z) 1 east 2 south 3 west), face: Vector3 (its front's
## middle on the floor line), out: Vector3 (the way it faces), along: Vector3 (its front's length, left to right as
## seen from the street), width (its front's length, metres)}; {} for none.
var shop := {}
## The field (M3): {rect: Rect2i, middle: Vector2i, cores: [Vector2i] (four), walls: [{at: Vector3 (its middle on the floor),
## yaw (0: along x, PI/2: along z), length, a: Vector2i, b: Vector2i (the cells either side; (-1, -1) outside it)}],
## posts: [Vector3] (the floor under each)}; {} for none.
var field := {}
## The vault (M4): {deck: Rect2i, gates: [Vector2i] (the aisle cell of each gate row, from the start), screen: {at: Vector3
## (its middle on the floor line past the exit row's parapet), out: Vector3 (the way it faces: back down the hall), size:
## Vector2}, console: {at: Vector3 (the floor under its middle), yaw}}; {} for none.
var vault := {}
## The sealed room (M5), or {}: its cells (rect), its doorway's cell (door) and the cell inside (inside, the exit's).
var room := {}
## The crontab board (M5), or {}: its block (rect), the side it faces (front), its face's middle (face), the way out
## from it (out), along its front (along) and its width, as the shop's.
var board := {}
## The shell (M6), or {}: its block (rect), the side it faces (front), its face's middle (face), the way out from it
## (out), along its front (along) and its width, as the board's.
var shell := {}
## The ramps (M6), one a step down the route: {"x", "upper": Vector2i (the cell above the step), "cells": [Vector2i] (its
## RAMP_CELLS cells on the lower band), "band" (the lower band's index), "top": Vector3 (the step line's middle on the
## upper floor), "foot": Vector3 (the lower floor where it ends)}.
var ramps: Array = []
var gate := {}
## The folder doors (W2), each {index (-1 the back door), cell, side, out: Vector3, at: Vector3 (its middle on the floor's
## edge line), share, bridge (metres out to its island), island: Vector3 (the island's top middle), island_r}.
var doors: Array = []
var pocket := {}
var gangway := {}
var remnant := {}
## [{at: Vector3, out: Vector3}] for each vista_<n>: where it stands and the way it looks.
var vistas: Array = []
## [{xform: Transform3D, size: Vector3, kind: "floor"|"parapet"|"block"|"cover"}]
var boxes: Array = []

var _rng := RandomNumberGenerator.new()
var _astar: AStarGrid2D = null


func _init(from: RuinsSet) -> void:
	ruins = from
	if ruins == null:
		return
	size = ruins.cells
	_rng.seed = ruins.seed
	_outline()
	_route()
	_vault()
	_room()
	_ruins()
	_shop()
	_board()
	_shell()
	_edges()
	_doors()
	_points()
	_floor_boxes()
	_field_lattice()
	_vault_posts()
	_cover()
	_breach()
	_scenery()


## A set's plan, made once a run and kept (the same every time).
static var _kept := {}
static func of(from: RuinsSet) -> RuinsLayout:
	if from == null:
		return null
	var key := "%s:%d" % [from.id, from.seed]
	if not _kept.has(key):
		_kept[key] = RuinsLayout.new(from)
	return _kept[key]


## Lets a kept plan go (W2: a room the filesystem map made at play, once its build is let go).
static func forget(id: String, seed: int) -> void:
	_kept.erase("%s:%d" % [id, seed])


# --- Cells. ---

func cell(c: Vector2i) -> int:
	if c.x < 0 or c.y < 0 or c.x >= size.x or c.y >= size.y:
		return Cell.VOID
	return cells[c.y * size.x + c.x]


func _put(c: Vector2i, kind: int) -> void:
	cells[c.y * size.x + c.x] = kind


## The middle of cell `c` on the floor, in the district's space (M6: at its band's height).
func center(c: Vector2i) -> Vector3:
	return Vector3((float(c.x) - (size.x - 1) * 0.5) * CELL_M, floor_y(c), (float(c.y) - (size.y - 1) * 0.5) * CELL_M)


## Which band row `row` is in (M6): 0 the start's (the highest), up to the set's terraces for the exit's (the lowest);
## 0 everywhere in a flat set. The bands are equal from the start, the exit's taking what is left.
func band(row: int) -> int:
	if ruins == null or ruins.terraces <= 0:
		return 0
	var rows := size.y / (ruins.terraces + 1)
	return clampi((size.y - 1 - row) / rows, 0, ruins.terraces)


## The floor's height at cell `c` (M6): FLOOR_Y on the start's band, a drop lower each band down.
func floor_y(c: Vector2i) -> float:
	return FLOOR_Y - float(band(c.y)) * (ruins.drop_m if ruins != null else 0.0)


## The row a step line stands over (M6): band `b`'s first row (its highest index), for b from 1; the line runs
## between it and the row before it (the band above's last).
func step_row(b: int) -> int:
	var rows := size.y / (ruins.terraces + 1)
	return size.y - 1 - b * rows


## True for a cell of the plaza's clearing (M7): open floor, nothing of the dice on it.
func in_clearing(c: Vector2i) -> bool:
	return ruins != null and ruins.clearing > 0 and absi(c.x - plaza_cell.x) <= ruins.clearing and absi(c.y - plaza_cell.y) <= ruins.clearing


## True for a cell of a ramp (M6): walked on, never built on, no point stands there.
func on_ramp(c: Vector2i) -> bool:
	for r in ramps:
		if (r["cells"] as Array).has(c):
			return true
	return false


## The cell a place on the floor is in.
func cell_at(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL_M + size.x * 0.5), floori(p.z / CELL_M + size.y * 0.5))


## Half the district's extent on x and z, metres.
func half_extent() -> Vector2:
	return Vector2(size.x, size.y) * CELL_M * 0.5


const SIDES := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]


func _outline() -> void:
	cells.resize(size.x * size.y)
	cells.fill(Cell.FLOOR)
	if ruins.vault != "":
		return  # a hall (M4): the whole rectangle
	for corner in [Vector2i(0, 0), Vector2i(size.x - 1, 0), Vector2i(0, size.y - 1), Vector2i(size.x - 1, size.y - 1)]:
		var cut := _rng.randi_range(1, 3)
		for x in size.x:
			for z in size.y:
				if absi(x - corner.x) + absi(z - corner.y) < cut:
					_put(Vector2i(x, z), Cell.VOID)
	for z in range(2, size.y - 2):
		for x in [0, size.x - 1]:
			if _rng.randf() < 0.22:
				_put(Vector2i(x, z), Cell.VOID)


func _route() -> void:
	start_cell = Vector2i(size.x / 2, size.y - 1)
	if ruins.vault != "":
		# A hall (M4): the aisle straight down the middle column, the plaza the hunter's bay.
		exit_cell = Vector2i(size.x / 2, 0)
		route = []
		for z in range(size.y - 1, -1, -1):
			route.append(Vector2i(size.x / 2, z))
		plaza_cell = Vector2i(size.x / 2, 1 + VAULT_DECK + 1 + VAULT_BAY_B / 2)
		return
	var roomed := ruins.room != ""
	# A sealed room (M5): the exit is the cell inside it, a row in from the end, and the route comes to it straight
	# down the middle through its doorway. A shell (M6): the exit a row in from the end too, the shell's block behind it.
	exit_cell = Vector2i(size.x / 2, 1) if roomed or ruins.shell != "" else Vector2i(clampi(size.x / 2 + _rng.randi_range(-2, 2), 1, size.x - 2), 0)
	for c in [start_cell, exit_cell, start_cell + Vector2i(0, -1), exit_cell + Vector2i(0, 1)]:
		_put(c, Cell.FLOOR)
	var here := start_cell
	route = [here]
	var straight := 0
	while here != exit_cell:
		var step := Vector2i(0, -1)
		if straight > 0:
			straight -= 1  # down a ramp (M6): straight on to its foot and the landing past it
		elif here.y == exit_cell.y or (roomed and here.y <= exit_cell.y + 2 and here.x != exit_cell.x):
			step = Vector2i(signi(exit_cell.x - here.x), 0)
		elif _rng.randf() < 0.35 and not (roomed and here.y <= exit_cell.y + 3):
			var side := _rng.randi_range(0, 1) * 2 - 1
			if here.x + side >= 1 and here.x + side <= size.x - 2:
				step = Vector2i(side, 0)
		var next := here + step
		if step.y < 0 and band(next.y) > band(here.y):
			# A step down (M6): the cell entered and the one after are the ramp, the one past them the landing.
			var cells: Array = []
			for k in RAMP_CELLS:
				cells.append(Vector2i(here.x, here.y - 1 - k))
			ramps.append({"x": here.x, "upper": here, "cells": cells, "band": band(next.y), "top": center(here) + Vector3(0, 0, -CELL_M * 0.5), "foot": center(Vector2i(here.x, here.y - RAMP_CELLS)) + Vector3(0, 0, -CELL_M * 0.5)})
			straight = RAMP_CELLS
		here = next
		_put(here, Cell.FLOOR)
		route.append(here)
	plaza_cell = Vector2i(clampi(size.x / 2 + _rng.randi_range(-1, 1), 1, size.x - 2), clampi(size.y / 2 + _rng.randi_range(-1, 1), 2, size.y - 3))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			_put(plaza_cell + Vector2i(dx, dz), Cell.FLOOR)
	_field_cells()
	if not ramps.is_empty():
		# Beside a ramp (M6): a cell with no way in but across the ramp is the void (the stair's sides).
		var reach := _reach_from_start()
		for c in floor_cells():
			if not reach.has(c):
				_put(c, Cell.VOID)


func _reserved(c: Vector2i) -> bool:
	if route.has(c):
		return true
	for r in ramps:
		for rc in r["cells"]:
			if absi(c.x - rc.x) <= 1 and c.y == rc.y:
				return true  # a ramp and the cells beside it (M6)
	if not vault.is_empty():
		return true  # the hall is the vault's plan (M4): no ruin or hole of the dice
	if not room.is_empty() and (room["rect"] as Rect2i).grow(1).has_point(c):
		return true  # the sealed room and the cells round it (M5)
	if not field.is_empty() and (field["rect"] as Rect2i).grow(1).has_point(c):
		return true  # the field and its ring (M3): never a ruin or a hole
	if absi(c.x - plaza_cell.x) <= maxi(1, ruins.clearing) and absi(c.y - plaza_cell.y) <= maxi(1, ruins.clearing):
		return true  # the plaza, and (M7) its clearing: open floor round whatever hangs over it
	for keep in [start_cell, exit_cell]:
		if absi(c.x - keep.x) <= 1 and absi(c.y - keep.y) <= 1:
			return true
	return false


## The rows a hall needs (M4): the exit row, the deck, three gate rows, the two bays and the start's rows.
static func vault_rows_least() -> int:
	return 1 + VAULT_DECK + 1 + VAULT_BAY_B + 1 + VAULT_BAY_A + 1 + VAULT_START


## The hall (M4, a set with a vault): the stacks' blocks, the gates, the deck, the screen and the console; nothing else of
## the plan changes for a set without one.
func _vault() -> void:
	if ruins.vault == "":
		return
	var mid := size.x / 2
	var door := 1 + VAULT_DECK
	var gate2 := door + 1 + VAULT_BAY_B
	var gate1 := gate2 + 1 + VAULT_BAY_A
	var gates: Array[Vector2i] = [Vector2i(mid, gate1), Vector2i(mid, gate2), Vector2i(mid, door)]
	var deck := Rect2i(1, 1, size.x - 2, VAULT_DECK)
	vault = {"deck": deck, "gates": gates, "screen": {}, "console": {}}
	var stacks: Array[Rect2i] = []
	for g in gates:
		stacks.append(Rect2i(0, g.y, mid, 1))
		stacks.append(Rect2i(mid + 1, g.y, size.x - mid - 1, 1))
	for rows in [[door + 1, VAULT_BAY_B], [gate2 + 1, VAULT_BAY_A], [1, VAULT_DECK]]:
		stacks.append(Rect2i(0, rows[0], 1, rows[1]))
		stacks.append(Rect2i(size.x - 1, rows[0], 1, rows[1]))
	for i in stacks.size():
		var rect: Rect2i = stacks[i]
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				_put(Vector2i(x, z), Cell.BLOCK)
		blocks.append({"rect": rect, "kind": "stack", "seed": hash("%d:stack:%d" % [ruins.seed, i])})
	var end := center(Vector2i(mid, 0)) + Vector3(0, 0, -(CELL_M * 0.5 + PARAPET_T + 0.5))
	vault["screen"] = {"at": end, "out": Vector3.BACK, "size": VAULT_SCREEN}
	vault["console"] = {"at": center(Vector2i(mid, 1)) + Vector3(0, 0, -1.2), "yaw": 0.0}


## The sealed room (M5, a set with a room): the exit cell walled in by stacks on its far side, both sides and both near
## corners, the doorway the route's cell before it; nothing else of the plan changes for a set without one.
func _room() -> void:
	if ruins.room == "":
		return
	var names := ruins.room_names.split("|", false)
	var rect := Rect2i(exit_cell.x - 1, exit_cell.y - 1, 3, 3)
	var door := exit_cell + Vector2i(0, 1)
	room = {"rect": rect, "door": door, "inside": exit_cell}
	var i := 0
	for z in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			var c := Vector2i(x, z)
			if c == exit_cell or c == door:
				continue
			_put(c, Cell.BLOCK)
			blocks.append({"rect": Rect2i(c, Vector2i.ONE), "kind": "wall", "seed": hash("%d:wall:%d" % [ruins.seed, i]), "name": names[i % names.size()].strip_edges()})
			i += 1


## The crontab board (M5, a set with a board): a block two cells wide on the floor's edge nearest the plaza, its screen
## facing the floor, placed as the shop is.
func _board() -> void:
	if ruins.board == "":
		return
	var found := []
	for c in floor_cells():
		for back in 4:
			var front: int = (back + 2) % 4
			var c2: Vector2i = c + SIDES[(back + 1) % 4]
			if cell(c + SIDES[back]) != Cell.VOID or cell(c2) != Cell.FLOOR or cell(c2 + SIDES[back]) != Cell.VOID:
				continue
			if cell(c + SIDES[front]) != Cell.FLOOR or cell(c2 + SIDES[front]) != Cell.FLOOR:
				continue
			var d := ((Vector2(c) + Vector2(c2)) * 0.5).distance_to(Vector2(plaza_cell))
			found.append([d, found.size(), c, c2, front])
	found.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for f in found:
		var c: Vector2i = f[2]
		var c2: Vector2i = f[3]
		var rect := Rect2i(Vector2i(mini(c.x, c2.x), mini(c.y, c2.y)), Vector2i(absi(c.x - c2.x) + 1, absi(c.y - c2.y) + 1))
		if not _try_mark(rect, Cell.BLOCK):
			continue
		var front: int = f[4]
		var out := Vector3(SIDES[front].x, 0, SIDES[front].y)
		var mid := (center(rect.position) + center(rect.end - Vector2i.ONE)) * 0.5
		blocks.append({"rect": rect, "kind": "board", "seed": hash("%d:board" % ruins.seed), "front": front})
		board = {"rect": rect, "front": front, "face": mid + out * (CELL_M * 0.5 - BLOCK_INSET), "out": out, "along": Vector3(out.z, 0, -out.x), "width": CELL_M * 2.0 - BLOCK_INSET * 2.0}
		return


## The shell (M6): a block of two cells on the end row behind the exit cell (the exit a row in from the end), its back
## on the void and its face to the start, with the exit cell before it: `~`'s terminal, read from the hatch.
func _shell() -> void:
	if ruins.shell == "":
		return
	var c := Vector2i(exit_cell.x, exit_cell.y - 1)
	var c2 := c + Vector2i(1 if exit_cell.x + 1 <= size.x - 2 else -1, 0)
	for cc in [c, c2]:
		_put(cc, Cell.FLOOR)
	var rect := Rect2i(Vector2i(mini(c.x, c2.x), c.y), Vector2i(2, 1))
	for x in range(rect.position.x, rect.end.x):
		_put(Vector2i(x, rect.position.y), Cell.BLOCK)
	var front := 2  # south: toward the start
	var out := Vector3(SIDES[front].x, 0, SIDES[front].y)
	var mid := (center(rect.position) + center(rect.end - Vector2i.ONE)) * 0.5
	blocks.append({"rect": rect, "kind": "shell", "seed": hash("%d:shell" % ruins.seed), "front": front})
	shell = {"rect": rect, "front": front, "face": mid + out * (CELL_M * 0.5 - BLOCK_INSET), "out": out, "along": Vector3(out.z, 0, -out.x), "width": CELL_M * 2.0 - BLOCK_INSET * 2.0}


## How far `p` (world space) is down the decay (M5): 0 at the start's row and before it, 1 at the exit's row and past
## it, eased between; 0 everywhere in a set without decay.
func decay_at(p: Vector3) -> float:
	if ruins.decay == "":
		return 0.0
	var from := center(start_cell).z
	var to := center(exit_cell).z
	if absf(from - to) < 0.001:
		return 1.0
	var k := clampf((from - p.z) / (from - to), 0.0, 1.0)
	return k * k * (3.0 - 2.0 * k)


## True where a piece at `p` is built clean (M4's pristine set everywhere; M5's decay before DECAY_CLEAN).
func pristine_at(p: Vector3) -> bool:
	return ruins.pristine or (ruins.decay != "" and decay_at(p) < DECAY_CLEAN)


## The hall's guard posts (M4): cover of kind "post" in pairs either side of the aisle on every row of the bays and the
## deck, kept off the points, their boxes in `boxes` with the rest of the cover's.
func _vault_posts() -> void:
	if vault.is_empty():
		return
	var mid := size.x / 2
	var gates: Array = vault["gates"]
	var deck: Rect2i = vault["deck"]
	for z in range(1, size.y - 1):
		var gate_row := false
		for g in gates:
			gate_row = gate_row or (g as Vector2i).y == z
		if gate_row or z == deck.position.y:
			continue
		# A pair or none: a lone post would break the colonnade's order.
		var clear := true
		for side in [-1.0, 1.0]:
			var at := center(Vector2i(mid, z)) + Vector3(side * VAULT_POST_OFF, 0, 0)
			for name in points:
				var q: Vector3 = points[name]
				if Vector2(q.x - at.x, q.z - at.z).length() < VAULT_POST.x * 0.5 + 1.4:
					clear = false
		if not clear:
			continue
		for side in [-1.0, 1.0]:
			var at := center(Vector2i(mid, z)) + Vector3(side * VAULT_POST_OFF, 0, 0)
			cover.append({"kind": "post", "at": at, "yaw": 0.0, "size": VAULT_POST, "seed": hash("%d:post:%d:%d" % [ruins.seed, z, int(side)])})


## The vault's points (M4): see the header.
func _vault_points(taken: Array[Vector2i]) -> void:
	var mid := size.x / 2
	var gates: Array = vault["gates"]
	var deck: Rect2i = vault["deck"]
	var g1: Vector2i = gates[0]
	var g2: Vector2i = gates[1]
	var door: Vector2i = gates[2]
	points["gate_1"] = center(g1)
	points["gate_2"] = center(g2)
	points["vault_door"] = center(door)
	points["post_1"] = center(Vector2i(1, g1.y - 1))
	points["post_2"] = center(Vector2i(size.x - 2, g1.y - 1))
	points["post_3"] = center(Vector2i(1, deck.position.y + deck.size.y / 2))
	points["post_4"] = center(Vector2i(size.x - 2, deck.position.y + deck.size.y / 2))
	points["hunter_post"] = center(Vector2i(mid, g2.y - VAULT_BAY_B / 2 - 1))
	points["hunter_post_2"] = center(Vector2i(mid, deck.position.y + deck.size.y - 2))
	points["pickup_1"] = center(Vector2i(mid, g2.y + 1))
	points["pickup_2"] = center(Vector2i(mid, door.y + 1))
	points["pickup_3"] = center(Vector2i(mid - 1, g2.y - 2))
	points["pickup_4"] = center(Vector2i(mid + 1, g2.y - 2))
	points["vault"] = center(Vector2i(mid, deck.position.y + deck.size.y / 2 + 1)) + Vector3(0, STAND_Y, 0)
	points["records"] = center(Vector2i(mid, deck.position.y)) + Vector3(0, STAND_Y, 0.9)
	for name in ["gate_1", "gate_2", "vault_door", "post_1", "post_2", "post_3", "post_4", "hunter_post", "hunter_post_2", "pickup_1", "pickup_2", "pickup_3", "pickup_4", "vault", "records"]:
		var c := cell_at(points[name])
		if not taken.has(c):
			taken.append(c)
	for c in [Vector2i(mid, deck.position.y + 1), Vector2i(mid, 0), Vector2i(mid - 1, 0), Vector2i(mid + 1, 0)]:
		if not taken.has(c):
			taken.append(c)


func _ruins() -> void:
	var placed := 0
	for t in ruins.blocks * 4:
		if placed >= ruins.blocks:
			break
		var w := _rng.randi_range(1, 2)
		var h := _rng.randi_range(1, 3)
		var rect := Rect2i(_rng.randi_range(0, size.x - w), _rng.randi_range(1, size.y - 1 - h), w, h)
		var kind := "racks"
		var roll := _rng.randf()
		if roll < 0.32:
			kind = "monolith"
		elif roll < 0.5 and w * h >= 2:
			kind = "fallen"
		var block_seed := _rng.randi()
		if kind == "fallen" and ruins.decay != "" and decay_at(center(rect.position)) < DECAY_BROKEN:
			kind = "racks"  # nothing has fallen yet in the clean part (M5)
		if _try_mark(rect, Cell.BLOCK):
			blocks.append({"rect": rect, "kind": kind, "seed": block_seed})
			placed += 1
	placed = 0
	for t in ruins.holes * 12:
		if placed >= ruins.holes:
			break
		var w := _rng.randi_range(1, 2)
		var h := 1 if w == 2 else _rng.randi_range(1, 2)
		var rect := Rect2i(_rng.randi_range(1, size.x - 1 - w), _rng.randi_range(2, size.y - 2 - h), w, h)
		var hole_seed := _rng.randi()
		if ruins.decay != "" and decay_at((center(rect.position) + center(rect.end - Vector2i.ONE)) * 0.5) < DECAY_BROKEN:
			continue  # the floor is whole until well down the decay (M5)
		if _try_mark(rect, Cell.HOLE):
			holes.append({"rect": rect, "seed": hole_seed})
			placed += 1


## The shop (M2): the nearest pair of edge cells to the plaza that can be built on (their backs on the void, the floor
## open in front of both, the floor still one piece), made a block of kind "shop". No dice: the same plan every time.
func _shop() -> void:
	if ruins.shop == "":
		return
	var found := []
	for c in floor_cells():
		for back in 4:
			var front: int = (back + 2) % 4
			var c2: Vector2i = c + SIDES[(back + 1) % 4]
			if cell(c + SIDES[back]) != Cell.VOID or cell(c2) != Cell.FLOOR or cell(c2 + SIDES[back]) != Cell.VOID:
				continue
			if cell(c + SIDES[front]) != Cell.FLOOR or cell(c2 + SIDES[front]) != Cell.FLOOR:
				continue
			var d := ((Vector2(c) + Vector2(c2)) * 0.5).distance_to(Vector2(plaza_cell))
			found.append([d, found.size(), c, c2, front])
	found.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	for f in found:
		var c: Vector2i = f[2]
		var c2: Vector2i = f[3]
		var rect := Rect2i(Vector2i(mini(c.x, c2.x), mini(c.y, c2.y)), Vector2i(absi(c.x - c2.x) + 1, absi(c.y - c2.y) + 1))
		if not _try_mark(rect, Cell.BLOCK):
			continue
		var front: int = f[4]
		var out := Vector3(SIDES[front].x, 0, SIDES[front].y)
		var mid := (center(rect.position) + center(rect.end - Vector2i.ONE)) * 0.5
		blocks.append({"rect": rect, "kind": "shop", "seed": hash("%d:shop" % ruins.seed), "front": front})
		# Seen from the street, its front runs from its left to its right: the way out turned a quarter to the right.
		shop = {"rect": rect, "front": front, "face": mid + out * (CELL_M * 0.5 - BLOCK_INSET), "out": out, "along": Vector3(out.z, 0, -out.x), "width": CELL_M * 2.0 - BLOCK_INSET * 2.0}
		return


## Marks `rect` as `kind` if every cell of it is open floor off the route, and the floor stays one piece; else nothing.
func _try_mark(rect: Rect2i, kind: int) -> bool:
	if band(rect.position.y) != band(rect.end.y - 1):
		return false  # never across a step line (M6)
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			var c := Vector2i(x, z)
			if cell(c) != Cell.FLOOR or _reserved(c):
				return false
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			_put(Vector2i(x, z), kind)
	if _floor_connected():
		return true
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			_put(Vector2i(x, z), Cell.FLOOR)
	return false


func _floor_connected() -> bool:
	return _reach_from_start().size() == floor_cells().size()


## Every floor cell a walk from the start reaches, cell to cell; a ramp (M6) is entered and left only along its length
## (its rails wall its sides), so a cell whose one way in is across a ramp is not reached.
func _reach_from_start() -> Dictionary:
	var seen := {start_cell: true}
	var todo: Array[Vector2i] = [start_cell]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for s in SIDES:
			var n: Vector2i = c + s
			if seen.has(n) or cell(n) != Cell.FLOOR:
				continue
			if s.x != 0 and (on_ramp(c) or on_ramp(n)):
				continue
			if band(c.y) != band(n.y) and not (on_ramp(c) or on_ramp(n)):
				continue  # a step line is crossed on a ramp alone (the cliff stands everywhere else)
			seen[n] = true
			todo.append(n)
	return seen


## Every floor cell.
func floor_cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for z in size.y:
		for x in size.x:
			if cells[z * size.x + x] == Cell.FLOOR:
				out.append(Vector2i(x, z))
	return out


func _edges() -> void:
	for c in floor_cells():
		for side in 4:
			var n := cell(c + SIDES[side])
			if n == Cell.VOID or n == Cell.HOLE:
				edges.append({"cell": c, "side": side, "hole": n == Cell.HOLE, "overlook": n == Cell.VOID and _rng.randf() < 0.45, "seed": _rng.randi()})
			elif band(c.y + SIDES[side].y) > band(c.y) and not _ramp_top(c, side):
				# A step down (M6): a lip along the upper cell's edge, the cliff of racks under it.
				edges.append({"cell": c, "side": side, "hole": false, "overlook": false, "drop": true, "seed": _rng.randi()})
	if ruins.breach != "":
		# The exit's side onto the void (the far side first) is the gate: a portal onto a gangway, no overlook.
		for side in [0, 3, 1]:
			var found := false
			for e in edges:
				if e["cell"] == exit_cell and e["side"] == side and not e["hole"]:
					e["overlook"] = false
					e["gate"] = true
					var out := Vector3(SIDES[side].x, 0, SIDES[side].y)
					gate = {"cell": exit_cell, "side": side, "out": out, "at": center(exit_cell) + out * CELL_M * 0.5}
					found = true
					break
			if found:
				break
	for e in edges:
		var along_x: bool = e["side"] % 2 == 0
		if e.get("drop", false):
			# The lip (M6): low enough to jump, high enough to stop a walker; the cliff under the edge, down to the band below.
			var out := Vector3(SIDES[e["side"]].x, 0.0, SIDES[e["side"]].y)
			var lip_at := center(e["cell"]) + out * (CELL_M * 0.5 - LIP_T * 0.5)
			var lip := Vector3(CELL_M, LIP_H, LIP_T) if along_x else Vector3(LIP_T, LIP_H, CELL_M)
			boxes.append({"xform": Transform3D(Basis.IDENTITY, lip_at + Vector3(0, LIP_H * 0.5, 0)), "size": lip, "kind": "lip"})
			var drop := floor_y(e["cell"]) - floor_y(e["cell"] + SIDES[e["side"]])
			var cliff_at := center(e["cell"]) + out * (CELL_M * 0.5 - CLIFF_T * 0.5)
			var cliff := Vector3(CELL_M + CLIFF_T, drop, CLIFF_T) if along_x else Vector3(CLIFF_T, drop, CELL_M + CLIFF_T)
			boxes.append({"xform": Transform3D(Basis.IDENTITY, cliff_at - Vector3(0, drop * 0.5, 0)), "size": cliff, "kind": "cliff"})
			continue
		var at := center(e["cell"]) + Vector3(SIDES[e["side"]].x, 0.0, SIDES[e["side"]].y) * (CELL_M * 0.5 + PARAPET_T * 0.5)
		var box := Vector3(CELL_M + PARAPET_T, PARAPET_H, PARAPET_T) if along_x else Vector3(PARAPET_T, PARAPET_H, CELL_M + PARAPET_T)
		boxes.append({"xform": Transform3D(Basis.IDENTITY, at + Vector3(0, PARAPET_H * 0.5, 0)), "size": box, "kind": "parapet"})
	for r in ramps:
		# A ramp (M6): a slab thick enough to fill the wedge under it, its top the slope from the step line to its foot;
		# a rail along each side, stopping short of the foot so the landing opens.
		var xf := ramp_xform(r)
		var top: Vector3 = r["top"]
		var foot: Vector3 = r["foot"]
		var length := top.distance_to(foot)
		var thick := ruins.drop_m + SLAB_M
		boxes.append({"xform": Transform3D(xf.basis, xf.origin - xf.basis.y * (thick * 0.5)), "size": Vector3(CELL_M, thick, length), "kind": "ramp"})
		for sx in [-1.0, 1.0]:
			var rail_at := xf.origin + xf.basis.x * float(sx) * (CELL_M * 0.5 - RAIL_T * 0.5) + xf.basis.y * (RAIL_H * 0.5) + xf.basis.z * 0.5
			boxes.append({"xform": Transform3D(xf.basis, rail_at), "size": Vector3(RAIL_T, RAIL_H, length - 1.0), "kind": "cliff"})
	for b in blocks:
		var r: Rect2i = b["rect"]
		var tall := BLOCK_H if b["kind"] != "fallen" else 4.2
		if b["kind"] == "stack":
			tall = VAULT_STACK_H  # a record stack (M4) stands twice a ruin's height
		elif b["kind"] == "wall":
			tall = ROOM_WALL_H  # the sealed room's walls (M5)
		var lo := center(r.position) - Vector3(CELL_M, 0, CELL_M) * 0.5
		var hi := center(r.end - Vector2i.ONE) + Vector3(CELL_M, 0, CELL_M) * 0.5
		var sz := Vector3(hi.x - lo.x - BLOCK_INSET * 2.0, tall, hi.z - lo.z - BLOCK_INSET * 2.0)
		boxes.append({"xform": Transform3D(Basis.IDENTITY, (lo + hi) * 0.5 + Vector3(0, tall * 0.5, 0)), "size": sz, "kind": "block"})


## True when `side` of cell `c` is the head of a ramp (M6): no lip, no cliff there.
func _ramp_top(c: Vector2i, side: int) -> bool:
	for r in ramps:
		if r["upper"] == c and side == 0:
			return true
	return false


## A ramp's frame (M6): its origin the middle of its slope, x across it, y its surface's normal, z up the slope.
static func ramp_xform(r: Dictionary) -> Transform3D:
	var top: Vector3 = r["top"]
	var foot: Vector3 = r["foot"]
	var down := (foot - top).normalized()
	var normal := Vector3.RIGHT.cross(down).normalized()
	return Transform3D(Basis(Vector3.RIGHT, normal, -down), (top + foot) * 0.5)


func _floor_boxes() -> void:
	if ruins.breach != "" and points.has(ruins.breach):
		breach_cell = cell_at(points[ruins.breach])
	for z in size.y:
		var x := 0
		while x < size.x:
			if cell(Vector2i(x, z)) != Cell.FLOOR and cell(Vector2i(x, z)) != Cell.BLOCK:
				x += 1
				continue
			if Vector2i(x, z) == breach_cell:
				# The breach (C37): its rim round the opening is floor; the opening's box is the hatch's own, which a
				# mission can open.
				var mid := center(breach_cell) - Vector3(0, SLAB_M * 0.5, 0)
				var rim := (CELL_M - BREACH_OPENING) * 0.5
				for side in 4:
					var o := Vector3(SIDES[side].x, 0, SIDES[side].y)
					var across := Vector3(absf(o.z), 0, absf(o.x))
					var size := across * (CELL_M if side % 2 == 0 else BREACH_OPENING) + o.abs() * rim + Vector3(0, SLAB_M, 0)
					boxes.append({"xform": Transform3D(Basis.IDENTITY, mid + o * (BREACH_OPENING * 0.5 + rim * 0.5)), "size": size, "kind": "floor"})
				boxes.append({"xform": Transform3D(Basis.IDENTITY, mid), "size": Vector3(BREACH_OPENING, SLAB_M, BREACH_OPENING), "kind": "hatch"})
				x += 1
				continue
			var run := 0
			while x + run < size.x and (cell(Vector2i(x + run, z)) == Cell.FLOOR or cell(Vector2i(x + run, z)) == Cell.BLOCK) and Vector2i(x + run, z) != breach_cell:
				run += 1
			var mid := (center(Vector2i(x, z)) + center(Vector2i(x + run - 1, z))) * 0.5
			boxes.append({"xform": Transform3D(Basis.IDENTITY, mid - Vector3(0, SLAB_M * 0.5, 0)), "size": Vector3(run * CELL_M, SLAB_M, CELL_M), "kind": "floor"})
			x += run


# --- Points. ---

func _points() -> void:
	points["start"] = center(start_cell) + Vector3(0, STAND_Y, 0)
	points["exit"] = center(exit_cell) + Vector3(0, STAND_Y, 0)
	points["plaza"] = center(plaza_cell) + Vector3(0, STAND_Y, 0)
	var open := floor_cells()
	var taken: Array[Vector2i] = [start_cell, exit_cell, plaza_cell]
	if not shop.is_empty():
		_shop_points(taken)
	if not field.is_empty():
		_field_points(taken)
	if not vault.is_empty():
		_vault_points(taken)
	if not room.is_empty():
		# The sealed room (M5): inside it (the exit's own cell) and its doorway; its cells and the doorway's taken.
		points["room"] = center(room["inside"]) + Vector3(0, STAND_Y, 0)
		points["room_door"] = center(room["door"])
		var rect: Rect2i = room["rect"]
		for z in range(rect.position.y, rect.end.y + 1):
			for x in range(rect.position.x, rect.end.x):
				var c := Vector2i(x, z)
				if not taken.has(c):
					taken.append(c)
	if not board.is_empty():
		# The crontab board (M5): in front of its screen, as the shop's log stands.
		points["board"] = board["face"] + board["out"] * 1.3 + Vector3(0, STAND_Y, 0)
		var front: Vector2i = SIDES[board["front"]]
		var rect: Rect2i = board["rect"]
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				var c := Vector2i(x, z) + front
				if not taken.has(c):
					taken.append(c)
	if not shell.is_empty():
		# The shell (M6): read from the exit cell, the hatch under the reader; the cells before it taken.
		points["shell"] = center(exit_cell) + Vector3(0, STAND_Y, 0)
		var front: Vector2i = SIDES[shell["front"]]
		var rect: Rect2i = shell["rect"]
		for x in range(rect.position.x, rect.end.x):
			for z in range(rect.position.y, rect.end.y):
				var c := Vector2i(x, z) + front
				if not taken.has(c):
					taken.append(c)
	if ruins.clearing > 0:
		# The clearing (M7): a point at each of its four edges, a cell in from the edge, for what a mission stands there.
		for i in 4:
			var side: Vector2i = SIDES[i]
			var c := plaza_cell + side * ruins.clearing
			points["ring_%d" % i] = center(c) + Vector3(0, STAND_Y, 0)
			if not taken.has(c):
				taken.append(c)
	for i in ramps.size():
		# The ramps (M6): the head of each on the band above, its landing on the band below; its cells never a point's.
		var r: Dictionary = ramps[i]
		points["ramp_%d" % i] = center(r["upper"]) + Vector3(0, STAND_Y, 0)
		var landing: Vector2i = Vector2i(r["x"], (r["upper"] as Vector2i).y - RAMP_CELLS - 1)
		points["foot_%d" % i] = center(landing) + Vector3(0, STAND_Y, 0)
		for c in r["cells"]:
			if not taken.has(c):
				taken.append(c)
		if not taken.has(landing):
			taken.append(landing)
	# Logs: tucked against a ruin or an edge, away from each other.
	var nooks: Array[Vector2i] = []
	for c in open:
		if taken.has(c):
			continue
		for s in SIDES:
			var n := cell(c + s)
			if n == Cell.BLOCK or n == Cell.VOID:
				nooks.append(c)
				break
	var logs := _spread(nooks, POINTS["log"], [start_cell], taken)
	for i in logs.size():
		var c: Vector2i = logs[i]
		var lean := Vector3.ZERO
		for s in SIDES:
			var n := cell(c + s)
			if n == Cell.BLOCK or n == Cell.VOID:
				lean = Vector3(s.x, 0, s.y)
				break
		points["log_%d" % i] = center(c) + lean * 0.8 + Vector3(0, STAND_Y, 0)
	# Daemons: out from the start, spread over the floor.
	var far: Array[Vector2i] = []
	for c in open:
		if absi(c.x - start_cell.x) + absi(c.y - start_cell.y) >= 4 and not taken.has(c):
			far.append(c)
	var daemons := _spread(far, POINTS["daemon"], [start_cell], taken)
	for i in daemons.size():
		points["daemon_%d" % i] = center(daemons[i])
	var breakers := _spread(open.filter(func(c): return not taken.has(c)), POINTS["breaker"], [start_cell] + daemons, taken)
	for i in breakers.size():
		points["breaker_%d" % i] = center(breakers[i])
	points["spawn_0"] = points["start"]
	var spawns := _spread(open.filter(func(c): return not taken.has(c)), POINTS["spawn"] - 1, [start_cell] + daemons, taken)
	for i in spawns.size():
		points["spawn_%d" % (i + 1)] = center(spawns[i]) + Vector3(0, STAND_Y, 0)
	# The folder doors (W2): a point just inside each threshold, so no cover stands in a door's way and every door can be
	# walked to; named folder_door_<n>, the back door 0.
	for d in doors:
		points["folder_door_%d" % (int(d["index"]) + 1)] = (d["at"] as Vector3) - (d["out"] as Vector3) * 1.2 + Vector3(0, STAND_Y, 0)
	var looks := edges.filter(func(e): return e["overlook"] and not taken.has(e["cell"]))
	for i in mini(looks.size(), 4):
		var e: Dictionary = looks[(i * 7 + 3) % looks.size()]
		var out := Vector3(SIDES[e["side"]].x, 0, SIDES[e["side"]].y)
		var at: Vector3 = center(e["cell"]) + out * (CELL_M * 0.5 - 0.9) + Vector3(0, STAND_Y, 0)
		points["vista_%d" % i] = at
		vistas.append({"at": at, "out": out})


## Where the shop's door is (M2): its front's right half, seen from the street.
const SHOP_DOOR := 0.22
## The queue: how far out from the door its head stands, its longest and shortest, metres.
const QUEUE_OUT_M := 1.3
const QUEUE_M := Vector2(4.0, 11.0)


## The shop's points (M2): its log in front of its window, the queue's head at its door and the line straight out from it
## into the street, as far as the floor goes (three cells at most); the cells they stand on taken.
func _shop_points(taken: Array[Vector2i]) -> void:
	var out: Vector3 = shop["out"]
	var face: Vector3 = shop["face"]
	var along: Vector3 = shop["along"]
	var width: float = shop["width"]
	var door := face + along * width * SHOP_DOOR
	var ahead := 0
	var c := cell_at(door + out * (CELL_M * 0.5))
	while ahead < 3 and cell(c) == Cell.FLOOR:
		ahead += 1
		c += SIDES[shop["front"]]
	var length := clampf(ahead * CELL_M - QUEUE_OUT_M - 1.0, QUEUE_M.x, QUEUE_M.y)
	var head := door + out * QUEUE_OUT_M
	points["shop"] = face - along * width * 0.25 + out * 1.2 + Vector3(0, STAND_Y, 0)
	points["queue"] = head + Vector3(0, STAND_Y, 0)
	points["queue_1"] = head + out * length / 3.0 + Vector3(0, STAND_Y, 0)
	points["queue_2"] = head + out * length * 2.0 / 3.0 + Vector3(0, STAND_Y, 0)
	points["queue_end"] = head + out * length + Vector3(0, STAND_Y, 0)
	for name in ["shop", "queue", "queue_1", "queue_2", "queue_end"]:
		var at := cell_at(points[name])
		if not taken.has(at):
			taken.append(at)


## `count` cells of `from`, each as far as can be from those `away` and those already picked (farthest-point
## sampling, its first pick seeded), added to `taken`.
func _spread(from: Array, count: int, away: Array, taken: Array[Vector2i]) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var pool: Array = from.duplicate()
	var keep: Array = away.duplicate()
	for k in count:
		if pool.is_empty():
			break
		var best := -1
		var best_d := -1.0
		var jitter := _rng.randf() * 0.9
		for i in pool.size():
			var c: Vector2i = pool[i]
			var d := INF
			for o in keep + out:
				var other: Vector2i = o
				d = minf(d, Vector2(c - other).length())
			d += jitter * fposmod(float(c.x * 7 + c.y * 13), 1.7)
			if d > best_d:
				best_d = d
				best = i
		var pick: Vector2i = pool[best]
		pool.remove_at(best)
		out.append(pick)
		taken.append(pick)
	return out


# --- The field (M3). ---

## The field's walls: how tall, how thick; its posts' side and how far over the walls they stand.
const FIELD_WALL_H := 4.0
const FIELD_WALL_T := 0.3
const FIELD_POST_M := 0.5
const FIELD_POST_OVER := 0.25
## A field wall's states on a pass of a rewrite (field_pattern()): gone (nothing but its seam on the floor), mid-rewrite
## (standing as a storm of code, no collision: walked and shot through, seen through only by code-rain vision), written
## (solid: it stops a step, a shot and a look).
enum Wall { GONE, DIRTY, WRITTEN }
## The odds of each state for a wall beside a core's cell (screening it) and for any other, as [gone, mid-rewrite]
## (written the rest).
const SCREEN_ODDS := Vector2(0.08, 0.42)
const OPEN_ODDS := Vector2(0.4, 0.22)


## The field's cells (M3), as the route is made: a square round the plaza, clamped inside the floor and off the start's
## and the exit's rows, made floor with the cell on its start's side (where "field_edge" stands).
func _field_cells() -> void:
	if ruins.field == "":
		return
	var n := ruins.field_cells
	var at := Vector2i(clampi(plaza_cell.x - n / 2, 1, size.x - 1 - n), clampi(plaza_cell.y - n / 2, 2, size.y - 2 - n))
	var rect := Rect2i(at, Vector2i(n, n))
	for x in range(rect.position.x, rect.end.x):
		for z in range(rect.position.y, rect.end.y):
			_put(Vector2i(x, z), Cell.FLOOR)
	var middle := rect.position + Vector2i(n / 2, n / 2)
	_put(Vector2i(middle.x, rect.end.y), Cell.FLOOR)
	var cores: Array[Vector2i] = [rect.position + Vector2i(1, 1), rect.position + Vector2i(n - 2, 1), rect.position + Vector2i(1, n - 2), rect.position + Vector2i(n - 2, n - 2)]
	field = {"rect": rect, "middle": middle, "cores": cores, "walls": [], "posts": []}


func _reserved_field(c: Vector2i) -> bool:
	return not field.is_empty() and (field["rect"] as Rect2i).grow(1).has_point(c)


## The field's lattice (M3): a wall on every side of every cell of it, a post at every corner (their boxes, kind "post").
func _field_lattice() -> void:
	if field.is_empty():
		return
	var rect: Rect2i = field["rect"]
	var walls: Array = []
	var length := CELL_M - FIELD_POST_M
	var none := Vector2i(-1, -1)
	# Along x (a wall between a cell and the one north of it), then along z (between a cell and the one west of it).
	for z in range(rect.position.y, rect.end.y + 1):
		for x in range(rect.position.x, rect.end.x):
			var a := Vector2i(x, z - 1) if z > rect.position.y else none
			var b := Vector2i(x, z) if z < rect.end.y else none
			walls.append({"at": center(Vector2i(x, z)) - Vector3(0, 0, CELL_M * 0.5), "yaw": 0.0, "length": length, "a": a if a != none else b, "b": b if a != none else none})
	for x in range(rect.position.x, rect.end.x + 1):
		for z in range(rect.position.y, rect.end.y):
			var a := Vector2i(x - 1, z) if x > rect.position.x else none
			var b := Vector2i(x, z) if x < rect.end.x else none
			walls.append({"at": center(Vector2i(x, z)) - Vector3(CELL_M * 0.5, 0, 0), "yaw": PI * 0.5, "length": length, "a": a if a != none else b, "b": b if a != none else none})
	field["walls"] = walls
	var posts: Array = []
	for z in range(rect.position.y, rect.end.y + 1):
		for x in range(rect.position.x, rect.end.x + 1):
			var at := center(Vector2i(x, z)) - Vector3(CELL_M * 0.5, 0, CELL_M * 0.5)
			posts.append(at)
			var tall := FIELD_WALL_H + FIELD_POST_OVER
			boxes.append({"xform": Transform3D(Basis.IDENTITY, at + Vector3(0, tall * 0.5, 0)), "size": Vector3(FIELD_POST_M, tall, FIELD_POST_M), "kind": "post"})
	field["posts"] = posts


## The field's points (M3): its middle, just outside it on the start's side, its four cores' cells; every cell of it taken.
func _field_points(taken: Array[Vector2i]) -> void:
	var rect: Rect2i = field["rect"]
	var middle: Vector2i = field["middle"]
	points["field"] = center(middle) + Vector3(0, STAND_Y, 0)
	points["field_edge"] = center(Vector2i(middle.x, rect.end.y)) + Vector3(0, STAND_Y, CELL_M * 0.1)
	for i in field["cores"].size():
		points["core_%d" % i] = center(field["cores"][i])
	for x in range(rect.position.x - 1, rect.end.x + 1):
		for z in range(rect.position.y - 1, rect.end.y + 1):
			var c := Vector2i(x, z)
			if rect.has_point(c) and not taken.has(c):
				taken.append(c)


## Which of the field's walls stand in which state on pass `turn` of a rewrite (M3), one byte each (Wall): seeded by the
## set and the pass, so every run rewrites the same, the walls beside a core's cell more often standing (screening
## it) than the rest; then any cell a written wall shuts off from outside the field opened (the first such wall in order
## turned mid-rewrite, so it still screens) until every cell can be walked to. Empty without a field.
func field_pattern(turn: int) -> PackedByteArray:
	var out := PackedByteArray()
	if field.is_empty():
		return out
	var walls: Array = field["walls"]
	var cores: Array = field["cores"]
	out.resize(walls.size())
	for i in walls.size():
		var w: Dictionary = walls[i]
		var odds := SCREEN_ODDS if cores.has(w["a"]) or cores.has(w["b"]) else OPEN_ODDS
		var roll := fposmod(sin(float(ruins.seed % 100003) * 0.0131 + float(turn) * 12.9898 + float(i) * 78.233) * 43758.5453, 1.0)
		out[i] = Wall.GONE if roll < odds.x else Wall.DIRTY if roll < odds.x + odds.y else Wall.WRITTEN
	while true:
		var reached := _field_reached(out)
		var opened := false
		for i in walls.size():
			if out[i] != Wall.WRITTEN:
				continue
			var w: Dictionary = walls[i]
			var a_in: bool = reached.has(w["a"])
			var b_in: bool = w["b"] == Vector2i(-1, -1) or reached.has(w["b"])
			if a_in != b_in:
				out[i] = Wall.DIRTY
				opened = true
				break
		if not opened:
			break
	return out


## The field's cells a player can reach from outside it, past every wall of `states` that is not written.
func _field_reached(states: PackedByteArray) -> Dictionary:
	var walls: Array = field["walls"]
	var seen := {}
	var todo: Array[Vector2i] = []
	for i in walls.size():
		var w: Dictionary = walls[i]
		if w["b"] == Vector2i(-1, -1) and states[i] != Wall.WRITTEN and not seen.has(w["a"]):
			seen[w["a"]] = true
			todo.append(w["a"])
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for i in walls.size():
			var w: Dictionary = walls[i]
			if states[i] == Wall.WRITTEN or w["b"] == Vector2i(-1, -1):
				continue
			var other: Vector2i = w["b"] if w["a"] == c else w["a"] if w["b"] == c else Vector2i(-1, -1)
			if other != Vector2i(-1, -1) and not seen.has(other):
				seen[other] = true
				todo.append(other)
	return seen


## True when every cell of the field can be reached from outside it on `states` (the checks).
func field_open(states: PackedByteArray) -> bool:
	return field.is_empty() or _field_reached(states).size() == (field["rect"] as Rect2i).get_area()


## Every point's name, sorted.
func point_names() -> PackedStringArray:
	var out := PackedStringArray(points.keys())
	out.sort()
	return out


# --- Cover. ---

func _cover() -> void:
	var open := floor_cells().filter(func(c): return c != start_cell and c != exit_cell and not _reserved_field(c) and not on_ramp(c) and not in_clearing(c))
	for t in ruins.cover * 3:
		if cover.size() >= ruins.cover or open.is_empty():
			break
		var c: Vector2i = open[_rng.randi_range(0, open.size() - 1)]
		if ruins.decay != "" and decay_at(center(c)) < DECAY_CLEAN:
			continue  # nothing lies about in the clean part (M5)
		var pick: Array = COVER[_rng.randi_range(0, COVER.size() - 1)]
		var side: Vector2i = SIDES[_rng.randi_range(0, 3)]
		var yaw := (0.0 if side.x == 0 else PI * 0.5) + _rng.randf_range(-0.25, 0.25)
		var sz: Vector3 = pick[1] * Vector3(_rng.randf_range(0.85, 1.15), _rng.randf_range(0.9, 1.1), _rng.randf_range(0.9, 1.1))
		# Along the cell's side, its long way along it, and wholly inside its cell.
		var at := center(c) + Vector3(side.y, 0, side.x) * _rng.randf_range(-0.4, 0.4) + Vector3(side.x, 0, side.y) * _rng.randf_range(0.7, 1.15)
		var reach := absf(sz.x * 0.5 * cos(yaw)) + absf(sz.z * 0.5 * sin(yaw))
		var reach_z := absf(sz.x * 0.5 * sin(yaw)) + absf(sz.z * 0.5 * cos(yaw))
		var local := at - center(c)
		if absf(local.x) + reach > CELL_M * 0.5 - 0.1 or absf(local.z) + reach_z > CELL_M * 0.5 - 0.1:
			continue
		var clear := true
		for name in points:
			var p: Vector3 = points[name]
			if Vector2(p.x - at.x, p.z - at.z).length() < maxf(reach, reach_z) + 1.4:
				clear = false
				break
		if not clear:
			continue
		cover.append({"kind": pick[0], "at": at, "yaw": yaw, "size": sz, "seed": _rng.randi()})
	# Kept only while every point can be walked to: the last placed go first.
	while not cover.is_empty() and not unreachable().is_empty():
		cover.pop_back()
	for p in cover:
		boxes.append({"xform": Transform3D(Basis(Vector3.UP, p["yaw"]), p["at"] + Vector3(0, p["size"].y * 0.5, 0)), "size": p["size"], "kind": "cover"})


## The points a player at the start cannot walk to (on the walk grid, round everything that collides); empty when
## every one can be.
func unreachable() -> PackedStringArray:
	var grid := walk_grid()
	var open: PackedByteArray = grid["open"]
	var n: Vector2i = grid["n"]
	var ext: Vector2 = grid["ext"]
	var at_of := func(p: Vector3) -> Vector2i: return Vector2i(clampi(floori((p.x + ext.x) / WALK_M), 0, n.x - 1), clampi(floori((p.z + ext.y) / WALK_M), 0, n.y - 1))
	var from: Vector2i = at_of.call(points["start"])
	var seen := PackedByteArray()
	seen.resize(n.x * n.y)
	var todo: Array[Vector2i] = []
	if open[from.y * n.x + from.x] == 1:
		seen[from.y * n.x + from.x] = 1
		todo.append(from)
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		for s in SIDES:
			var m: Vector2i = c + s
			if m.x < 0 or m.y < 0 or m.x >= n.x or m.y >= n.y:
				continue
			var k := m.y * n.x + m.x
			if open[k] == 1 and seen[k] == 0:
				seen[k] = 1
				todo.append(m)
	var out := PackedStringArray()
	for name in points:
		if name == "below":
			continue  # the pocket under a breach (C37): reached by falling, never walked to
		var g: Vector2i = at_of.call(points[name])
		if seen[g.y * n.x + g.x] == 0:
			out.append(name)
	return out


## The walk grid (C37: a scripted player's paths use it too): {"open": a byte a square, 1 where a player's middle may
## stand, "n": its squares across and along, "ext": the district's half extent}; squares of WALK_M from (-ext.x, -ext.y),
## round everything that collides grown by a player's radius.
func walk_grid() -> Dictionary:
	var ext := half_extent()
	var n := Vector2i(ceili(ext.x * 2.0 / WALK_M), ceili(ext.y * 2.0 / WALK_M))
	var open := PackedByteArray()
	open.resize(n.x * n.y)
	for j in n.y:
		for i in n.x:
			var w := Vector3(-ext.x + (i + 0.5) * WALK_M, 0, -ext.y + (j + 0.5) * WALK_M)
			open[j * n.x + i] = 1 if cell(cell_at(w)) == Cell.FLOOR else 0
	var solid: Array = boxes.filter(func(b): return not ["floor", "hatch", "pocket", "ramp"].has(b["kind"]) and b["size"].y > STEP_H)
	for p in cover:
		solid.append({"xform": Transform3D(Basis(Vector3.UP, p["yaw"]), p["at"]), "size": p["size"]})
	# Each box drawn onto the squares under it, grown by a player's radius.
	for b in solid:
		var xf: Transform3D = b["xform"]
		var h: Vector3 = b["size"] * 0.5
		var reach_x := absf(xf.basis.x.x) * h.x + absf(xf.basis.z.x) * h.z + PLAYER_R
		var reach_z := absf(xf.basis.x.z) * h.x + absf(xf.basis.z.z) * h.z + PLAYER_R
		var inv := xf.affine_inverse()
		for j in range(maxi(floori((xf.origin.z - reach_z + ext.y) / WALK_M), 0), mini(ceili((xf.origin.z + reach_z + ext.y) / WALK_M), n.y)):
			for i in range(maxi(floori((xf.origin.x - reach_x + ext.x) / WALK_M), 0), mini(ceili((xf.origin.x + reach_x + ext.x) / WALK_M), n.x)):
				var local := inv * Vector3(-ext.x + (i + 0.5) * WALK_M, xf.origin.y, -ext.y + (j + 0.5) * WALK_M)
				if absf(local.x) < h.x + PLAYER_R and absf(local.z) < h.z + PLAYER_R:
					open[j * n.x + i] = 0
	return {"open": open, "n": n, "ext": ext}


## The walk grid as an A* grid (M2), made once a run and kept with the plan: a mission's walkers that cannot see their
## prey find their way round the ruins by it (walk_route()), where steering straight at it bunched them against cover.
func walk_astar() -> AStarGrid2D:
	if _astar == null:
		var grid := walk_grid()
		var n: Vector2i = grid["n"]
		var open: PackedByteArray = grid["open"]
		_astar = AStarGrid2D.new()
		_astar.region = Rect2i(Vector2i.ZERO, n)
		_astar.cell_size = Vector2.ONE * WALK_M
		_astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		_astar.update()
		for j in n.y:
			for i in n.x:
				if open[j * n.x + i] == 0:
					_astar.set_point_solid(Vector2i(i, j))
	return _astar


## The way from `from` to `to` (the district's space) over the walk grid (M2): its squares' middles at the floor, the
## start's square left out; empty when there is none. A start or an end in a wall's margin is moved to the nearest open
## square first.
func walk_route(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := walk_astar()
	var ext := half_extent()
	var out := PackedVector3Array()
	var start := _open_near(a, Vector2i(floori((from.x + ext.x) / WALK_M), floori((from.z + ext.y) / WALK_M)))
	var end := _open_near(a, Vector2i(floori((to.x + ext.x) / WALK_M), floori((to.z + ext.y) / WALK_M)))
	if start.x < 0 or end.x < 0:
		return out
	var ids := a.get_id_path(start, end)
	for k in range(1, ids.size()):
		var w := Vector3(-ext.x + (ids[k].x + 0.5) * WALK_M, FLOOR_Y, -ext.y + (ids[k].y + 0.5) * WALK_M)
		w.y = floor_y(cell_at(w))  # its band's floor (M6)
		out.append(w)
	return out


func _open_near(a: AStarGrid2D, c: Vector2i) -> Vector2i:
	for r in 4:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var m := c + Vector2i(dx, dy)
				if a.is_in_boundsv(m) and not a.is_point_solid(m):
					return m
	return Vector2i(-1, -1)


# --- The breach (C37). ---

## The breach's opening (the hatch over it), metres square; the rest of its cell is floor round it.
const BREACH_OPENING := 3.2
## The gate's point stands this far inside the exit's side (where a wall across it stands, clear of the parapet).
const GATE_IN_M := 0.7
## The pocket's deck: so many metres square; how far out toward the void its middle stands from under the breach.
const POCKET_M := 12.0
const POCKET_OUT_M := 4.0
## The gangway out from the gate, and the remnant's tower out past the pocket's far edge.
const GANGWAY_M := Vector2(15.0, 3.2)
const REMNANT_OUT_M := 4.0


func _breach() -> void:
	if breach_cell == Vector2i(-1, -1):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d:breach" % ruins.seed)
	var top := center(breach_cell)
	var out: Vector3 = gate.get("out", Vector3(0, 0, -1)) if gate.get("cell") == breach_cell else Vector3(0, 0, -1)
	var deck := top + out * POCKET_OUT_M + Vector3(0, -ruins.breach_depth, 0)
	pocket = {"center": deck, "size": Vector2(POCKET_M, POCKET_M)}
	points["breach"] = top + Vector3(0, STAND_Y, 0)
	points["below"] = Vector3(top.x, deck.y + STAND_Y, top.z)
	if not gate.is_empty():
		points["gate"] = (gate["at"] as Vector3) - (gate["out"] as Vector3) * GATE_IN_M + Vector3(0, STAND_Y, 0)
	boxes.append({"xform": Transform3D(Basis.IDENTITY, deck - Vector3(0, SLAB_M * 0.5, 0)), "size": Vector3(POCKET_M, SLAB_M, POCKET_M), "kind": "pocket"})
	for side in 4:
		var o := Vector3(SIDES[side].x, 0, SIDES[side].y)
		var along_x: bool = side % 2 == 0
		var box := Vector3(POCKET_M + PARAPET_T * 2.0, PARAPET_H, PARAPET_T) if along_x else Vector3(PARAPET_T, PARAPET_H, POCKET_M + PARAPET_T * 2.0)
		boxes.append({"xform": Transform3D(Basis.IDENTITY, deck + o * (POCKET_M * 0.5 + PARAPET_T * 0.5) + Vector3(0, PARAPET_H * 0.5, 0)), "size": box, "kind": "pocket"})
	if not gate.is_empty():
		gangway = {"at": gate["at"], "out": gate["out"], "length": GANGWAY_M.x, "width": GANGWAY_M.y}
	var tower_at := deck + out * (POCKET_M * 0.5 + REMNANT_OUT_M)
	var tower := {"at": tower_at, "tall": ruins.breach_depth + rng.randf_range(16.0, 24.0), "foot": 70.0, "width": rng.randf_range(4.2, 5.2), "depth": rng.randf_range(2.6, 3.2), "yaw": atan2(out.x, out.z), "lean": Vector2(rng.randf_range(-1.5, 1.5), rng.randf_range(-1.5, 1.5)), "seed": rng.randi(), "inside": false}
	remnant = {"tower": tower, "sign": {"tower": -1, "height": rng.randf_range(5.6, 6.6), "text": ruins.remnant, "slot": 0, "upright": false, "seed": rng.randi()}}


## The folder doors (W2, a set with doors or a back door): the back door on the start's edge behind it; then a door a
## subfolder, the biggest straight ahead on the far edge (the one nearest the middle of it), each next on the edge onto
## the void farthest from every door already placed (so they spread round the floor), never on the start's own cell, a
## hole's or a step's edge. Each door's edge stands as a portal over its parapet (still a parapet's box: the map, not
## the floor, takes the player through), no overlook. No dice: the same doors every time.
func _doors() -> void:
	if ruins.doors.is_empty() and not ruins.back_door:
		return
	var open: Array = []
	for e in edges:
		if e["hole"] or e.get("drop", false) or e.get("gate", false) or cell(e["cell"] + SIDES[e["side"]]) != Cell.VOID:
			continue
		open.append(e)
	var taken: Array = []
	if ruins.back_door:
		for e in open:
			if e["cell"] == start_cell and e["side"] == 2:
				_door_on(e, -1, 0.35)
				taken.append(e)
				break
	for i in ruins.doors.size():
		var best: Dictionary = {}
		var best_score := -INF
		for e in open:
			if taken.has(e) or e["cell"] == start_cell:
				continue
			var at := _edge_mid(e)
			var score := 0.0
			if i == 0 and taken.size() <= 1:
				score = -at.z * 10.0 - absf(at.x)  # the biggest straight ahead, far end, middle
			else:
				score = INF
				for o in taken:
					score = minf(score, at.distance_to(_edge_mid(o)))
				score -= absf(at.x) * 0.01  # a tie to the middle
			if score > best_score:
				best_score = score
				best = e
		if best.is_empty():
			break
		_door_on(best, i, clampf(ruins.doors[i], 0.0, 1.0))
		taken.append(best)


func _edge_mid(e: Dictionary) -> Vector3:
	return center(e["cell"]) + Vector3(SIDES[e["side"]].x, 0, SIDES[e["side"]].y) * CELL_M * 0.5


func _door_on(e: Dictionary, index: int, share: float) -> void:
	e["overlook"] = false
	e["door"] = index
	var out := Vector3(SIDES[e["side"]].x, 0, SIDES[e["side"]].y)
	var at := _edge_mid(e)
	var bridge := lerpf(DOOR_BRIDGE.x, DOOR_BRIDGE.y, share)
	var r := lerpf(DOOR_ISLAND.x, DOOR_ISLAND.y, share)
	var island := at + out * (PARAPET_T + bridge + r) - Vector3(0, lerpf(DOOR_SINK.x, DOOR_SINK.y, share), 0)
	doors.append({"index": index, "cell": e["cell"], "side": e["side"], "out": out, "at": at, "share": share, "bridge": bridge, "island": island, "island_r": r})


## The door with index `index` (-1 the back door), or {}.
func door(index: int) -> Dictionary:
	for d in doors:
		if int(d["index"]) == index:
			return d
	return {}


## True when a tower `reach` metres round at `at` would stand in a folder door's bridge or on its island (W2).
func in_door_way(at: Vector3, reach: float) -> bool:
	for d in doors:
		var o: Vector3 = d["out"]
		var rel: Vector3 = at - (d["at"] as Vector3)
		var along := rel.dot(o)
		var across := absf(rel.dot(Vector3(-o.z, 0, o.x)))
		var r: float = d["island_r"]
		if along > -reach and along < float(d["bridge"]) + r * 2.0 + reach + 2.0 and across < maxf(r, CELL_M * 0.5) + reach + 1.5:
			return true
	return false


## True when a tower `reach` metres round at `at` would stand in the breach's pocket, its gangway or its remnant (C37).
func in_breach_way(at: Vector3, reach: float) -> bool:
	if pocket.is_empty():
		return false
	var deck: Vector3 = pocket["center"]
	var half := POCKET_M * 0.5 + reach + 1.5
	if absf(at.x - deck.x) < half and absf(at.z - deck.z) < half:
		return true
	if not gangway.is_empty():
		var o: Vector3 = gangway["out"]
		var rel: Vector3 = at - (gangway["at"] as Vector3)
		var along := rel.dot(o)
		var across := absf(rel.dot(Vector3(-o.z, 0, o.x)))
		if along > -reach and along < float(gangway["length"]) + reach + 2.0 and across < float(gangway["width"]) * 0.5 + reach + 1.5:
			return true
	var t: Vector3 = remnant["tower"]["at"]
	return Vector2(at.x - t.x, at.z - t.z).length() < reach + 6.0


# --- Scenery. ---

func _scenery() -> void:
	var outer := edges.filter(func(e): return not e["hole"] and not e.get("drop", false))
	var tries := 0
	while towers.size() < ruins.towers and tries < ruins.towers * 8 and not outer.is_empty():
		tries += 1
		var e: Dictionary = outer[_rng.randi_range(0, outer.size() - 1)]
		var out := Vector3(SIDES[e["side"]].x, 0, SIDES[e["side"]].y)
		var across := Vector3(-out.z, 0, out.x)
		var at: Vector3 = center(e["cell"]) + out * (CELL_M * 0.5 + _rng.randf_range(TOWER_OUT.x, TOWER_OUT.y)) + across * _rng.randf_range(-1.8, 1.8)
		var width := _rng.randf_range(2.4, 5.0)
		var depth := _rng.randf_range(1.6, 3.2)
		if not _over_void(at, maxf(width, depth) * 0.75 + 1.0):
			continue
		if in_breach_way(at, maxf(width, depth) * 0.75):
			continue
		if in_door_way(at, maxf(width, depth) * 0.75):
			continue
		var crowded := false
		for t in towers:
			if Vector2(t["at"].x - at.x, t["at"].z - at.z).length() < 3.6:
				crowded = true
				break
		if crowded:
			continue
		towers.append({"at": at, "tall": _rng.randf_range(TOWER_TALL.x, TOWER_TALL.y) * ruins.tall, "foot": _rng.randf_range(18.0, 70.0), "width": width, "depth": depth, "yaw": atan2(out.x, out.z) + _rng.randf_range(-0.35, 0.35), "lean": Vector2(_rng.randf_range(-7.0, 7.0), _rng.randf_range(-7.0, 7.0)), "seed": _rng.randi(), "inside": false})
	for b in blocks:
		if b["kind"] != "racks":
			continue
		var r: Rect2i = b["rect"]
		var lo := center(r.position) - Vector3(CELL_M, 0, CELL_M) * 0.5 + Vector3(BLOCK_INSET + 0.4, 0, BLOCK_INSET + 0.4)
		var hi := center(r.end - Vector2i.ONE) + Vector3(CELL_M, 0, CELL_M) * 0.5 - Vector3(BLOCK_INSET + 0.4, 0, BLOCK_INSET + 0.4)
		var count := clampi(r.size.x * r.size.y + _rng.randi_range(0, 1), 1, 4)
		for k in count:
			var width := _rng.randf_range(1.8, 2.6)
			var depth := _rng.randf_range(1.2, 1.6)
			var at := Vector3(_rng.randf_range(lo.x + width * 0.5, maxf(lo.x + width * 0.5, hi.x - width * 0.5)), lo.y, _rng.randf_range(lo.z + depth * 0.5, maxf(lo.z + depth * 0.5, hi.z - depth * 0.5)))
			towers.append({"at": at, "tall": _rng.randf_range(7.0, 26.0) * ruins.tall, "foot": 0.0, "width": width, "depth": depth, "yaw": float(_rng.randi_range(0, 3)) * PI * 0.5 + _rng.randf_range(-0.12, 0.12), "lean": Vector2(_rng.randf_range(-3.0, 3.0), _rng.randf_range(-3.0, 3.0)), "seed": _rng.randi(), "inside": true})
	for i in ruins.giants:
		var a := TAU * (float(i) + _rng.randf_range(0.1, 0.9)) / float(maxi(ruins.giants, 1))
		var d := _rng.randf_range(GIANT_OUT.x, GIANT_OUT.y)
		giants.append({"at": Vector3(sin(a) * d, 0, cos(a) * d), "tall": _rng.randf_range(GIANT_TALL.x, GIANT_TALL.y) * clampf(d / 140.0, 0.6, 1.4) * ruins.tall, "foot": 260.0, "width": _rng.randf_range(9.0, 26.0), "depth": _rng.randf_range(7.0, 16.0), "yaw": _rng.randf_range(0.0, TAU), "lean": Vector2(_rng.randf_range(-5.0, 5.0), _rng.randf_range(-5.0, 5.0)), "seed": _rng.randi(), "inside": false, "broken": _rng.randf() < 0.35})
	_cables()
	_signs()
	if ruins.pristine:
		# A healthy sector (M4): every tower straight and whole, every giant unbroken, every sign's letters lit.
		for t in towers + giants:
			t["lean"] = Vector2.ZERO
			t["pristine"] = true
			t["broken"] = false
		for sg in signs:
			sg["pristine"] = true
	elif ruins.decay != "":
		# Decay (M5): clean before DECAY_CLEAN, leaning more and dying as it goes, broken only well down it.
		for t in towers + giants:
			var k := decay_at(t["at"])
			t["lean"] = (t["lean"] as Vector2) * k
			t["pristine"] = k < DECAY_CLEAN
			t["broken"] = t.get("broken", false) and k >= DECAY_BROKEN
		for sg in signs:
			sg["pristine"] = decay_at(towers[sg["tower"]]["at"]) < DECAY_CLEAN
		cables = cables.filter(func(c): return decay_at(c["from"]) >= DECAY_CLEAN or decay_at(c["to"]) >= DECAY_CLEAN)


## True when nothing within `radius` of `at` (on x and z) is floor, a block or a hole.
func _over_void(at: Vector3, radius: float) -> bool:
	for dx in [-radius, 0.0, radius]:
		for dz in [-radius, 0.0, radius]:
			if cell(cell_at(at + Vector3(dx, 0, dz))) != Cell.VOID:
				return false
	return true


func _cables() -> void:
	var tries := 0
	while cables.size() < ruins.cables and tries < ruins.cables * 12 and towers.size() >= 2:
		tries += 1
		var a: Dictionary = towers[_rng.randi_range(0, towers.size() - 1)]
		var b: Dictionary = towers[_rng.randi_range(0, towers.size() - 1)]
		if a == b:
			continue
		var span := Vector2(a["at"].x - b["at"].x, a["at"].z - b["at"].z).length()
		if span < 10.0 or span > 60.0:
			continue
		var from: Vector3 = _on_tower(a, _rng.randf_range(0.45, 0.95))
		var to: Vector3 = _on_tower(b, _rng.randf_range(0.45, 0.95))
		var cut := 0.0 if _rng.randf() < 0.55 else _rng.randf_range(0.25, 0.75)
		var cable := {"from": from, "to": to, "sag": span * _rng.randf_range(0.06, 0.16), "cut": cut, "seed": _rng.randi()}
		if cable_low(cable) < CABLE_LOW_M:
			continue
		cables.append(cable)


## A place on tower `t`'s upright, `share` of the way up what stands over the floor.
func _on_tower(t: Dictionary, share: float) -> Vector3:
	return tower_xform(t) * Vector3(0, t["tall"] * share, 0)


## Tower (or giant) `t`'s own space: its origin where its upright meets the floor's level, turned by its yaw and
## leaning by its lean about that point, so it stands where it was placed at the floor and leans above and below it.
static func tower_xform(t: Dictionary) -> Transform3D:
	var lean: Vector2 = t["lean"]
	var b := Basis.from_euler(Vector3(deg_to_rad(lean.y), 0.0, deg_to_rad(lean.x))) * Basis(Vector3.UP, t["yaw"])
	return Transform3D(b, t["at"])


## A cable's points, `steps` along it: its catenary (a parabola is close enough), and for a cut one each half hanging
## from its tower down to where it was cut, then dangling straight down a third of its span. [[Vector3...], ...]
static func cable_points(c: Dictionary, steps: int = 16) -> Array:
	var from: Vector3 = c["from"]
	var to: Vector3 = c["to"]
	var sag: float = c["sag"]
	var cut: float = c["cut"]
	var along := func(t: float) -> Vector3: return from.lerp(to, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
	if cut <= 0.0:
		var whole: Array = []
		for i in steps + 1:
			whole.append(along.call(float(i) / steps))
		return [whole]
	var drop := from.distance_to(to) * 0.3
	var halves: Array = []
	for half in [[0.0, cut], [1.0, cut]]:
		var line: Array = []
		var n := maxi(steps / 2, 4)
		for i in n + 1:
			# Slack once cut: each half hangs lower than the whole did, its end the lowest.
			var t: float = lerpf(half[0], half[1], float(i) / n)
			var p: Vector3 = along.call(t)
			p.y -= drop * 0.5 * pow(float(i) / n, 2.0)
			line.append(p)
		var tip: Vector3 = line[line.size() - 1]
		line.append(tip - Vector3(0, drop * 0.5, 0))
		halves.append(line)
	return halves


## The lowest a cable hangs over the floor (a block or a hole counts as floor), INF when it never crosses it.
func cable_low(c: Dictionary) -> float:
	var low := INF
	for line in cable_points(c, 24):
		for i in line.size():
			var p: Vector3 = line[i]
			if cell(cell_at(p)) != Cell.VOID:
				low = minf(low, p.y - floor_y(cell_at(p)))
			if i > 0:
				var mid: Vector3 = (p + (line[i - 1] as Vector3)) * 0.5
				if cell(cell_at(mid)) != Cell.VOID:
					low = minf(low, mid.y - floor_y(cell_at(mid)))
	return low


func _signs() -> void:
	var ring := []
	for i in towers.size():
		if towers[i]["tall"] > (16.0 if not towers[i]["inside"] else 10.0):
			ring.append(i)
	for k in mini(ruins.signs, ring.size()):
		var i: int = ring[(k * 5 + _rng.randi_range(0, 2)) % ring.size()]
		var t: Dictionary = towers[i]
		var words := ruins.words
		var text: String = words[_rng.randi_range(0, words.size() - 1)]
		signs.append({"tower": i, "height": _rng.randf_range(0.35, 0.8) * t["tall"], "text": text, "slot": k % 2, "upright": _rng.randf() < 0.55, "seed": _rng.randi()})


## A monolith's name: one of the set's folder names, by its seed.
func folder_name(seed: int) -> String:
	return ruins.folders[posmod(seed, ruins.folders.size())]


## True when every letter of `text` is in the sign font and it is short enough to stand on a monolith.
static func legible(text: String) -> bool:
	return legible_up_to(text, NAME_LAST)


## True when `text` is 1 to `most` letters the sign font has (M4: a records screen's line, longer than a name).
static func legible_up_to(text: String, most: int) -> bool:
	return text != "" and text.length() <= most and load("res://scripts/arena/arena_font.gd").covers(text.to_upper())


## The plan as rows of letters, north (the exit) first: for a look while tuning, and a test's message.
## "." void, "#" floor, "B" block, "o" hole, "S" start, "E" exit, "P" plaza, "c" cover, digits daemons.
func ascii() -> String:
	var rows := PackedStringArray()
	for z in size.y:
		var row := ""
		for x in size.x:
			var c := Vector2i(x, z)
			var ch: String = [".", "#", "B", "o"][cell(c)]
			if on_ramp(c):
				ch = "/"
			if c == start_cell:
				ch = "S"
			elif c == exit_cell:
				ch = "E"
			elif c == plaza_cell:
				ch = "P"
			else:
				for p in cover:
					if cell_at(p["at"]) == c:
						ch = "c"
				for i in POINTS["daemon"]:
					var at = points.get("daemon_%d" % i)
					if at != null and cell_at(at) == c:
						ch = str(i)
			row += ch
		rows.append(row)
	return "\n".join(rows)
