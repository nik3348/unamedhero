extends Node3D

# ── Modes ─────────────────────────────────────────────────────────────────────
enum Mode {
	SIDE_SCROLL,   # Classic 2-D platformer — camera locked to XY plane
	QUARTER_VIEW,  # 2.5-D isometric/quarter-view — fixed diagonal angle
	TOP_DOWN       # Bird's-eye — camera directly overhead
}

const MODE_NAMES := {
	Mode.SIDE_SCROLL:   "Side-Scroll (2D)",
	Mode.QUARTER_VIEW:  "Quarter View (2.5D)",
	Mode.TOP_DOWN:      "Top-Down",
}

# Per-mode camera configuration
# offset       – where the camera sits relative to the target
# rotation_deg – Euler rotation in degrees (applied as YXZ)
# fov          – field of view in degrees
# ortho        – switch to orthographic projection?
# ortho_size   – orthographic frustum half-size
const MODE_CONFIGS := {
	Mode.SIDE_SCROLL: {
		"offset":       Vector3(0.0, 2.5, 12.0),
		"rotation_deg": Vector3(-8.0, 0.0, 0.0),
		"fov":          50.0,
		"ortho":        false,
		"ortho_size":   8.0,
		# In side-scroll the camera only tracks X and Y, not Z
		"lock_z":       true,
	},
	Mode.QUARTER_VIEW: {
		"offset":       Vector3(10.0, 11.0, 10.0),
		"rotation_deg": Vector3(-38.0, 45.0, 0.0),
		"fov":          45.0,
		"ortho":        false,
		"ortho_size":   9.0,
		"lock_z":       false,
	},
	Mode.TOP_DOWN: {
		"offset":       Vector3(0.0, 20.0, 0.01),   # tiny Z so rotation is defined
		"rotation_deg": Vector3(-90.0, 0.0, 0.0),
		"fov":          55.0,
		"ortho":        true,
		"ortho_size":   10.0,
		"lock_z":       false,
	},
}

# ── Exports ───────────────────────────────────────────────────────────────────
@export var target_path: NodePath = NodePath("../Player")
@export var current_mode: Mode    = Mode.SIDE_SCROLL
@export var transition_speed: float = 5.0

# ── Signals ───────────────────────────────────────────────────────────────────
signal mode_changed(new_mode: Mode, mode_name: String)

# ── Internal ──────────────────────────────────────────────────────────────────
@onready var _camera: Camera3D = $Camera3D

var _target: Node3D = null

# We keep a "virtual" camera transform that we lerp toward each frame.
# This lets transitions feel weighty rather than snapping.
var _desired_pos: Vector3     = Vector3.ZERO
var _desired_rot: Vector3     = Vector3.ZERO   # radians
var _desired_fov: float       = 50.0
var _desired_ortho_size: float = 8.0

# The Z position of the target when we entered side-scroll mode —
# kept constant so the camera doesn't drift forward/back in that mode.
var _side_scroll_z: float = 0.0

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	_target = get_node_or_null(target_path)
	if _target == null:
		push_warning("CameraController: target not found at path '%s'" % target_path)

	# Apply the starting mode instantly (no lerp on first frame)
	_apply_mode_instant(current_mode)


func _process(delta: float) -> void:
	# Input: Tab cycles through camera modes
	if Input.is_action_just_pressed("cycle_camera"):
		cycle_mode()

	if _target == null:
		return

	_update_desired(delta)
	_lerp_camera(delta)


# ── Public API ────────────────────────────────────────────────────────────────

func cycle_mode() -> void:
	var next := (current_mode + 1) % 3 as Mode
	set_mode(next)


func set_mode(mode: Mode) -> void:
	current_mode = mode

	# Store the target's Z at the moment we enter side-scroll
	# so the camera doesn't drift when the player moves in Z.
	if mode == Mode.SIDE_SCROLL and _target:
		_side_scroll_z = _target.global_position.z

	_notify_player(mode)
	emit_signal("mode_changed", mode, MODE_NAMES[mode])


func get_mode_name() -> String:
	return MODE_NAMES[current_mode]


# ── Private helpers ───────────────────────────────────────────────────────────

# Calculate where we *want* the camera to be this frame.
func _update_desired(_delta: float) -> void:
	if _target == null:
		return

	var cfg: Dictionary = MODE_CONFIGS[current_mode]
	var offset: Vector3  = cfg["offset"]
	var rot_deg: Vector3 = cfg["rotation_deg"]
	var tp: Vector3      = _target.global_position

	match current_mode:
		Mode.SIDE_SCROLL:
			# Follow X and Y; keep Z fixed to the snapshot taken on mode-enter.
			_desired_pos = Vector3(
				tp.x + offset.x,
				tp.y + offset.y,
				_side_scroll_z + offset.z
			)

		Mode.QUARTER_VIEW:
			# Follow all three axes at an isometric diagonal.
			_desired_pos = tp + offset

		Mode.TOP_DOWN:
			# Follow X and Z; Y is the fixed height.
			_desired_pos = Vector3(
				tp.x + offset.x,
				tp.y + offset.y,
				tp.z + offset.z
			)

	_desired_rot = Vector3(
		deg_to_rad(rot_deg.x),
		deg_to_rad(rot_deg.y),
		deg_to_rad(rot_deg.z)
	)
	_desired_fov        = cfg["fov"]
	_desired_ortho_size = cfg["ortho_size"]


# Smoothly lerp the actual camera toward the desired values.
func _lerp_camera(delta: float) -> void:
	var t: float = clamp(transition_speed * delta, 0.0, 1.0)

	global_position = global_position.lerp(_desired_pos, t)

	rotation.x = lerp_angle(rotation.x, _desired_rot.x, t)
	rotation.y = lerp_angle(rotation.y, _desired_rot.y, t)
	rotation.z = lerp_angle(rotation.z, _desired_rot.z, t)

	_camera.fov              = lerp(_camera.fov,              _desired_fov,        t)
	_camera.size             = lerp(_camera.size,             _desired_ortho_size, t)

	# Smoothly toggle projection type
	var cfg: Dictionary = MODE_CONFIGS[current_mode]
	var want_ortho: bool = cfg["ortho"]
	# Only switch projection when we're close enough to the target rotation
	var rot_err: float = abs(rotation.x - _desired_rot.x) + abs(rotation.y - _desired_rot.y)
	if rot_err < 0.05:
		_camera.projection = (
			Camera3D.PROJECTION_ORTHOGONAL if want_ortho
			else Camera3D.PROJECTION_PERSPECTIVE
		)


# Snap everything instantly — used on _ready and when you want no transition.
func _apply_mode_instant(mode: Mode) -> void:
	if _target:
		if mode == Mode.SIDE_SCROLL:
			_side_scroll_z = _target.global_position.z
		_update_desired(0.0)
		global_position = _desired_pos

	var rot_deg: Vector3 = MODE_CONFIGS[mode]["rotation_deg"]
	rotation = Vector3(
		deg_to_rad(rot_deg.x),
		deg_to_rad(rot_deg.y),
		deg_to_rad(rot_deg.z)
	)

	_camera.fov  = MODE_CONFIGS[mode]["fov"]
	_camera.size = MODE_CONFIGS[mode]["ortho_size"]
	_camera.projection = (
		Camera3D.PROJECTION_ORTHOGONAL if MODE_CONFIGS[mode]["ortho"]
		else Camera3D.PROJECTION_PERSPECTIVE
	)

	_notify_player(mode)


# Tell the player which camera mode is active so movement adapts.
func _notify_player(mode: Mode) -> void:
	if _target == null:
		return
	if not "camera_mode" in _target:
		return

	match mode:
		Mode.SIDE_SCROLL:   _target.camera_mode = "side_scroll"
		Mode.QUARTER_VIEW:  _target.camera_mode = "quarter_view"
		Mode.TOP_DOWN:      _target.camera_mode = "top_down"
