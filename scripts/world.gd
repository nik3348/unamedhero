extends Node3D

## World – procedurally builds all static geometry at runtime.
## Everything is StaticBody3D + BoxMesh so it works with the 3-D pixel style.

# ─── Cel-shade shader (optional – assign in the Inspector or leave null) ──────
@export var cel_shader : Shader = null

# ─── Visual style ─────────────────────────────────────────────────────────────
@export var use_cel_shading : bool = false   # flip to true when shader assigned

# ─────────────────────────────────────────────────────────────────────────────
#  Palette
# ─────────────────────────────────────────────────────────────────────────────
const C_GRASS       := Color(0.30, 0.52, 0.22)
const C_DIRT        := Color(0.45, 0.33, 0.20)
const C_STONE_DARK  := Color(0.38, 0.36, 0.34)
const C_STONE_MID   := Color(0.55, 0.52, 0.48)
const C_STONE_LIGHT := Color(0.70, 0.67, 0.62)
const C_WOOD        := Color(0.50, 0.35, 0.18)
const C_PLANKS      := Color(0.62, 0.48, 0.28)
const C_PLANKS_LIGHT:= Color(0.74, 0.60, 0.38)
const C_LEAVES_DARK := Color(0.15, 0.40, 0.10)
const C_LEAVES_MID  := Color(0.22, 0.52, 0.14)
const C_LEAVES_LIGHT:= Color(0.28, 0.60, 0.18)
const C_SNOW        := Color(0.92, 0.95, 1.00)
const C_WATER       := Color(0.18, 0.45, 0.78)
const C_SAND        := Color(0.82, 0.72, 0.50)
const C_ROCK        := Color(0.48, 0.46, 0.42)


func _ready() -> void:
	_build_ground()
	_build_outer_walls()
	_build_platforms()
	_build_towers()
	_build_ruins()
	_build_trees()
	_build_rocks()
	_build_river()
	_build_bridge()
	_build_checkpoint_arch()


# ═══════════════════════════════════════════════════════════════════════════════
#  GROUND & WALLS
# ═══════════════════════════════════════════════════════════════════════════════

func _build_ground() -> void:
	# Main grass field
	_box(Vector3(0, -0.5, 0),   Vector3(80, 1, 80), C_GRASS,      "Ground")
	# Dirt layer peeking below the grass on the sides
	_box(Vector3(0, -1.25, 0),  Vector3(80, 0.5, 80), C_DIRT,     "Dirt")
	# Small sand pit area (near the river)
	_box(Vector3(18, -0.45, -8), Vector3(10, 0.1, 6), C_SAND,     "Sand")


func _build_outer_walls() -> void:
	# Low border walls to keep the player on the map
	var hw := 40.5
	var wall_h := 3.0
	var wall_t := 1.0
	_box(Vector3( hw, wall_h * 0.5, 0),   Vector3(wall_t, wall_h, 80), C_STONE_DARK, "WallE")
	_box(Vector3(-hw, wall_h * 0.5, 0),   Vector3(wall_t, wall_h, 80), C_STONE_DARK, "WallW")
	_box(Vector3(0, wall_h * 0.5,  hw),   Vector3(80, wall_h, wall_t), C_STONE_DARK, "WallS")
	_box(Vector3(0, wall_h * 0.5, -hw),   Vector3(80, wall_h, wall_t), C_STONE_DARK, "WallN")


# ═══════════════════════════════════════════════════════════════════════════════
#  PLATFORMS  (the main traversal challenge)
# ═══════════════════════════════════════════════════════════════════════════════

func _build_platforms() -> void:
	# ── Layer 0: ground-level pads ────────────────────────────────────────────
	var l0 := [
		[Vector3(-9,  0.25,  0),  Vector3(5, 0.5, 4), C_PLANKS],
		[Vector3( 9,  0.25,  0),  Vector3(5, 0.5, 4), C_PLANKS],
		[Vector3( 0,  0.25, -7),  Vector3(8, 0.5, 3), C_PLANKS_LIGHT],
		[Vector3(-14, 0.25,  6),  Vector3(4, 0.5, 4), C_WOOD],
		[Vector3( 14, 0.25,  6),  Vector3(4, 0.5, 4), C_WOOD],
	]
	for d in l0:
		_box(d[0], d[1], d[2])

	# ── Layer 1: mid-height (y ≈ 2–3) ────────────────────────────────────────
	var l1 := [
		[Vector3(-6,  2.25,  0),  Vector3(4, 0.5, 3), C_PLANKS_LIGHT],
		[Vector3( 6,  2.25,  0),  Vector3(4, 0.5, 3), C_PLANKS_LIGHT],
		[Vector3( 0,  3.25, -7),  Vector3(6, 0.5, 3), C_STONE_MID],
		[Vector3(-12, 3.25,  0),  Vector3(3, 0.5, 3), C_STONE_MID],
		[Vector3( 12, 3.25,  0),  Vector3(3, 0.5, 3), C_STONE_MID],
		[Vector3(-10, 2.25, -10), Vector3(4, 0.5, 4), C_PLANKS],
		[Vector3( 10, 2.25, -10), Vector3(4, 0.5, 4), C_PLANKS],
	]
	for d in l1:
		_box(d[0], d[1], d[2])

	# ── Layer 2: high (y ≈ 5–6) ──────────────────────────────────────────────
	var l2 := [
		[Vector3(-4,  5.25,  0),  Vector3(3, 0.5, 2.5), C_STONE_LIGHT],
		[Vector3( 4,  5.25,  0),  Vector3(3, 0.5, 2.5), C_STONE_LIGHT],
		[Vector3( 0,  6.25, -7),  Vector3(5, 0.5, 2.5), C_STONE_LIGHT],
		[Vector3(-14, 5.25,  0),  Vector3(3, 0.5, 3),   C_STONE_MID],
		[Vector3( 14, 5.25,  0),  Vector3(3, 0.5, 3),   C_STONE_MID],
	]
	for d in l2:
		_box(d[0], d[1], d[2])

	# ── Layer 3: sky (y ≈ 8–9) ───────────────────────────────────────────────
	var l3 := [
		[Vector3(-2,  8.25,  0),  Vector3(3, 0.5, 2), C_SNOW],
		[Vector3( 2,  8.25,  0),  Vector3(3, 0.5, 2), C_SNOW],
		[Vector3( 0,  9.75,  0),  Vector3(4, 0.5, 3), C_SNOW],   # summit
		[Vector3( 0,  9.75, -7),  Vector3(4, 0.5, 2), C_STONE_LIGHT],
	]
	for d in l3:
		_box(d[0], d[1], d[2])

	# ── Floating stepping-stones ──────────────────────────────────────────────
	var steps := [
		[Vector3(-2.5, 1.5,  0),  Vector3(1, 0.3, 1), C_STONE_MID],
		[Vector3( 2.5, 1.5,  0),  Vector3(1, 0.3, 1), C_STONE_MID],
		[Vector3(-3.5, 3.5,  0),  Vector3(1, 0.3, 1), C_STONE_MID],
		[Vector3( 3.5, 3.5,  0),  Vector3(1, 0.3, 1), C_STONE_MID],
		[Vector3(-2.0, 6.5,  0),  Vector3(1, 0.3, 1), C_STONE_LIGHT],
		[Vector3( 2.0, 6.5,  0),  Vector3(1, 0.3, 1), C_STONE_LIGHT],
		[Vector3(-1.0, 7.5,  0),  Vector3(1, 0.3, 1), C_SNOW],
		[Vector3( 1.0, 7.5,  0),  Vector3(1, 0.3, 1), C_SNOW],
	]
	for d in steps:
		_box(d[0], d[1], d[2])


# ═══════════════════════════════════════════════════════════════════════════════
#  TOWERS
# ═══════════════════════════════════════════════════════════════════════════════

func _build_towers() -> void:
	_make_tower(Vector3(-22,  0, -14), Vector2(5, 5),  9,  C_STONE_DARK,  C_STONE_MID)
	_make_tower(Vector3( 22,  0, -14), Vector2(5, 5),  8,  C_STONE_DARK,  C_STONE_MID)
	_make_tower(Vector3(-22,  0,  14), Vector2(4, 4),  6,  C_STONE_MID,   C_STONE_LIGHT)
	_make_tower(Vector3( 22,  0,  14), Vector2(4, 4),  6,  C_STONE_MID,   C_STONE_LIGHT)
	# Central keep
	_make_tower(Vector3(  0,  0, -22), Vector2(8, 8), 12,  C_STONE_DARK,  C_STONE_DARK)
	_box(Vector3(0, 12.5, -22), Vector3(10, 2, 10), C_STONE_MID, "KeepBattlement")


func _make_tower(pos: Vector3, footprint: Vector2, height: float,
				 col_base: Color, col_top: Color) -> void:
	# Body
	_box(pos + Vector3(0, height * 0.5, 0),
		 Vector3(footprint.x, height, footprint.y), col_base)
	# Battlements (4 corner merlons)
	var ox := footprint.x * 0.5 - 0.4
	var oz := footprint.y * 0.5 - 0.4
	var merlon_size := Vector3(1.2, 1.2, 1.2)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(pos + Vector3(sx * ox, height + 0.6, sz * oz),
				 merlon_size, col_top)


# ═══════════════════════════════════════════════════════════════════════════════
#  RUINS  (broken walls, scattered stones)
# ═══════════════════════════════════════════════════════════════════════════════

func _build_ruins() -> void:
	# Broken arch / collapsed wall on the west side
	_box(Vector3(-28,  2.0, 0), Vector3(1.5, 4, 6), C_STONE_DARK)
	_box(Vector3(-28,  0.5, 4), Vector3(4, 1.5, 1.5), C_STONE_DARK)
	_box(Vector3(-28,  1.5, -4), Vector3(3, 3, 1.5), C_STONE_DARK)
	_box(Vector3(-26,  0.3, 2), Vector3(1.5, 0.8, 1.5), C_STONE_MID)
	_box(Vector3(-24,  0.3, -2), Vector3(2, 0.6, 2), C_STONE_MID)

	# Scattered rubble blocks
	var rubble := [
		[Vector3(-18,  0.25, 12), Vector3(2.0, 0.5, 1.5), C_STONE_DARK],
		[Vector3(-15,  0.15, 14), Vector3(1.0, 0.3, 1.0), C_STONE_MID],
		[Vector3( 20,  0.20, 12), Vector3(1.5, 0.4, 2.0), C_STONE_DARK],
		[Vector3( 17,  0.15,  9), Vector3(0.8, 0.3, 0.8), C_STONE_MID],
		[Vector3(-5,   0.20, 14), Vector3(1.2, 0.4, 0.8), C_STONE_DARK],
	]
	for d in rubble:
		_box(d[0], d[1], d[2])


# ═══════════════════════════════════════════════════════════════════════════════
#  TREES
# ═══════════════════════════════════════════════════════════════════════════════

func _build_trees() -> void:
	# Forest clusters
	var positions := [
		# West forest
		Vector3(-30,  0,  0),  Vector3(-28,  0, -5), Vector3(-32,  0,  6),
		Vector3(-26,  0, 10), Vector3(-34,  0, -10),
		# East forest
		Vector3( 30,  0,  0),  Vector3( 28,  0, -5), Vector3( 32,  0,  6),
		Vector3( 26,  0, 10),
		# Near the keep
		Vector3(-10,  0, -18), Vector3( 10,  0, -18), Vector3(-8, 0, -15),
		Vector3(  8,  0, -15),
		# Scattered
		Vector3(-18,  0,  0),  Vector3( 18,  0,  0),
		Vector3(  0,  0,  18), Vector3(-6,  0,  12), Vector3( 6,  0, 12),
	]
	for pos in positions:
		_make_tree(pos)


func _make_tree(base: Vector3) -> void:
	# Randomise a bit using the position as seed
	var rng := RandomNumberGenerator.new()
	rng.seed = int(base.x * 100.0 + base.z * 13.0) & 0xFFFFFFFF

	var trunk_h  : float = rng.randf_range(3.0, 5.5)
	var trunk_r  : float = rng.randf_range(0.3, 0.55)
	var leaf_r   : float = rng.randf_range(2.0, 3.2)
	var leaf_h   : float = rng.randf_range(1.8, 3.0)

	# Trunk
	_box(base + Vector3(0, trunk_h * 0.5, 0),
		 Vector3(trunk_r * 2, trunk_h, trunk_r * 2), C_WOOD)

	# 3-layer foliage pyramid
	_box(base + Vector3(0, trunk_h + leaf_h * 0.4, 0),
		 Vector3(leaf_r * 2, leaf_h, leaf_r * 2), C_LEAVES_DARK)
	_box(base + Vector3(0, trunk_h + leaf_h * 0.85, 0),
		 Vector3(leaf_r * 1.4, leaf_h * 0.75, leaf_r * 1.4), C_LEAVES_MID)
	_box(base + Vector3(0, trunk_h + leaf_h * 1.3, 0),
		 Vector3(leaf_r * 0.8, leaf_h * 0.5, leaf_r * 0.8), C_LEAVES_LIGHT)


# ═══════════════════════════════════════════════════════════════════════════════
#  ROCKS
# ═══════════════════════════════════════════════════════════════════════════════

func _build_rocks() -> void:
	var rock_data := [
		[Vector3(-4,   0.3,  8),  Vector3(1.6, 0.9, 1.2)],
		[Vector3( 5,   0.2,  9),  Vector3(1.0, 0.6, 0.8)],
		[Vector3(-8,   0.3, -3),  Vector3(2.0, 1.0, 1.5)],
		[Vector3( 8,   0.2, -4),  Vector3(1.4, 0.8, 1.0)],
		[Vector3(-16,  0.3,  4),  Vector3(2.5, 1.2, 2.0)],
		[Vector3( 16,  0.3, -6),  Vector3(1.8, 0.9, 1.4)],
		[Vector3( 0,   0.2, 14),  Vector3(1.2, 0.7, 0.9)],
		[Vector3(-20,  0.2, 20),  Vector3(3.0, 1.5, 2.2)],
		[Vector3( 20,  0.2, 20),  Vector3(2.0, 1.0, 1.6)],
	]
	for d in rock_data:
		_box(d[0], d[1], C_ROCK)


# ═══════════════════════════════════════════════════════════════════════════════
#  RIVER
# ═══════════════════════════════════════════════════════════════════════════════

func _build_river() -> void:
	# Visual-only river — a translucent plane floating just above the ground.
	# The ground box is unbroken underneath; the water sits on top of it.
	var water := MeshInstance3D.new()
	var plane  := PlaneMesh.new()
	plane.size = Vector2(10, 70)
	var mat    := StandardMaterial3D.new()
	mat.albedo_color           = C_WATER
	mat.roughness              = 0.05
	mat.metallic               = 0.15
	mat.transparency           = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color.a         = 0.72
	mat.shading_mode           = BaseMaterial3D.SHADING_MODE_UNSHADED
	plane.material             = mat
	water.mesh                 = plane
	# y = 0.08 puts the plane just above the grass surface (y = 0)
	water.position             = Vector3(20.0, 0.08, 0.0)
	add_child(water)

	# Raised sand banks on each side of the river (above ground level)
	_box(Vector3(15.0, 0.06, 0.0), Vector3(1.2, 0.12, 70.0), C_SAND)
	_box(Vector3(25.0, 0.06, 0.0), Vector3(1.2, 0.12, 70.0), C_SAND)


# ═══════════════════════════════════════════════════════════════════════════════
#  BRIDGE
# ═══════════════════════════════════════════════════════════════════════════════

func _build_bridge() -> void:
	# Wooden plank bridge crossing the river (at z = 0).
	# Deck sits at y = 0.45 (top face) so it clears the water at y = 0.08.
	var deck_y   := 0.30   # centre of the deck box
	var deck_h   := 0.30   # deck thickness  → top face at 0.30 + 0.15 = 0.45
	_box(Vector3(20.0, deck_y, 0.0),   Vector3(10.0, deck_h, 4.2), C_PLANKS, "BridgeDeck")

	# Railings sit on top of the deck (top of deck = 0.45)
	var rail_y := deck_y + deck_h * 0.5 + 0.25   # 0.45 + 0.25 = 0.70
	_box(Vector3(20.0, rail_y, -1.85), Vector3(10.0, 0.50, 0.25), C_WOOD, "RailL")
	_box(Vector3(20.0, rail_y,  1.85), Vector3(10.0, 0.50, 0.25), C_WOOD, "RailR")

	# Support pillars: rise from y = 0 up to just below the deck underside (y = 0.15)
	var pillar_h := deck_y - deck_h * 0.5   # 0.30 - 0.15 = 0.15
	for x in [-4, 0, 4]:
		_box(
			Vector3(20.0 + x, pillar_h * 0.5, 0.0),
			Vector3(0.6, pillar_h, 4.5),
			C_STONE_MID
		)


# ═══════════════════════════════════════════════════════════════════════════════
#  CHECKPOINT ARCH  (goal / landmark at the top)
# ═══════════════════════════════════════════════════════════════════════════════

func _build_checkpoint_arch() -> void:
	# Two pillars + lintel over the summit platform
	var cx := 0.0
	var cy := 10.0   # sits on the snow summit
	var cz := 0.0
	_box(Vector3(cx - 2.0, cy + 2.0, cz), Vector3(0.6, 4.0, 0.6), C_STONE_LIGHT, "ArchL")
	_box(Vector3(cx + 2.0, cy + 2.0, cz), Vector3(0.6, 4.0, 0.6), C_STONE_LIGHT, "ArchR")
	_box(Vector3(cx,       cy + 4.2, cz), Vector3(5.0, 0.6, 0.6), C_SNOW,        "ArchTop")


# ═══════════════════════════════════════════════════════════════════════════════
#  CORE BUILDER HELPER
# ═══════════════════════════════════════════════════════════════════════════════

func _box(pos: Vector3, size: Vector3, color: Color, node_name: String = "") -> StaticBody3D:
	var body := StaticBody3D.new()
	if node_name != "":
		body.name = node_name

	# ── Mesh ─────────────────────────────────────────────────────────────────
	var mesh_inst := MeshInstance3D.new()
	var box_mesh  := BoxMesh.new()
	box_mesh.size = size

	var mat : Material
	if use_cel_shading and cel_shader != null:
		var smat := ShaderMaterial.new()
		smat.shader = cel_shader
		smat.set_shader_parameter("albedo", color)
		smat.set_shader_parameter("shade_levels",  3.0)
		smat.set_shader_parameter("shadow_mix",    0.55)
		mat = smat
	else:
		var smat := StandardMaterial3D.new()
		smat.albedo_color        = color
		smat.roughness           = 0.88
		smat.metallic            = 0.0
		smat.metallic_specular   = 0.0
		mat = smat

	box_mesh.material = mat
	mesh_inst.mesh    = box_mesh
	body.add_child(mesh_inst)

	# ── Collision ─────────────────────────────────────────────────────────────
	var col       := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	col.shape     = box_shape
	body.add_child(col)

	body.position = pos
	add_child(body)
	return body
