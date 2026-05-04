extends CharacterBody3D

# ── Movement constants ────────────────────────────────────────────────────────
const SPEED         := 6.0    # Maximum horizontal speed (m/s)
const JUMP_VELOCITY := 9.5    # Vertical impulse on jump
const GRAVITY       := -26.0  # Downward acceleration (m/s²)
const ACCEL         := 22.0   # How fast we reach target speed
const DECEL         := 18.0   # How fast we stop when no input
const FALL_GRAVITY_MULT := 1.6 # Extra gravity while falling (snappier arcs)

# ── Camera mode ───────────────────────────────────────────────────────────────
# Set by CameraController; drives which axes the player can move on.
var camera_mode: String = "side_scroll"

# ── Coyote time + jump buffer ─────────────────────────────────────────────────
const COYOTE_TIME   := 0.12   # Seconds after walking off a ledge you can still jump
const JUMP_BUFFER   := 0.12   # Seconds before landing that a jump press is remembered

var _coyote_timer  : float = 0.0
var _jump_buffer   : float = 0.0
var _was_on_floor  : bool  = false

# ── Internal ──────────────────────────────────────────────────────────────────
var _mesh_root     : Node3D   # Rotated separately so physics body stays upright
var _y_rot_target  : float = 0.0

# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	# The first MeshInstance3D child acts as our visual root for rotation.
	# If your scene has a dedicated "Visual" node, point _mesh_root there.
	_mesh_root = get_node_or_null("Visual")
	if _mesh_root == null:
		# Fallback: rotate the whole body (less ideal but functional)
		_mesh_root = self

# ─────────────────────────────────────────────────────────────────────────────
func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_apply_gravity(delta)
	_handle_jump()
	_handle_movement(delta)
	_update_visual_rotation(delta)
	move_and_slide()

# ── Timers ────────────────────────────────────────────────────────────────────
func _update_timers(delta: float) -> void:
	# Coyote time: stays hot while on floor, counts down after leaving
	if is_on_floor():
		_coyote_timer = COYOTE_TIME
		_was_on_floor = true
	else:
		_coyote_timer = max(_coyote_timer - delta, 0.0)

	# Jump buffer: remembers a jump press for a short window
	if Input.is_action_just_pressed("jump"):
		_jump_buffer = JUMP_BUFFER
	else:
		_jump_buffer = max(_jump_buffer - delta, 0.0)

# ── Gravity ───────────────────────────────────────────────────────────────────
func _apply_gravity(delta: float) -> void:
	if is_on_floor():
		# Reset vertical speed only if moving downward (prevent sticking)
		if velocity.y < 0.0:
			velocity.y = 0.0
		return

	# Apply extra gravity on the way down for a tighter, more game-feel arc
	var grav_mult := FALL_GRAVITY_MULT if velocity.y < 0.0 else 1.0
	velocity.y += GRAVITY * grav_mult * delta

	# Terminal velocity
	velocity.y = max(velocity.y, GRAVITY * 3.0)

# ── Jump ──────────────────────────────────────────────────────────────────────
func _handle_jump() -> void:
	var can_jump := is_on_floor() or _coyote_timer > 0.0
	if _jump_buffer > 0.0 and can_jump:
		velocity.y   = JUMP_VELOCITY
		_jump_buffer = 0.0
		_coyote_timer = 0.0  # consume coyote

	# Variable-height jump: release early to cut apex height
	if Input.is_action_just_released("jump") and velocity.y > 0.0:
		velocity.y *= 0.45

# ── Horizontal movement ───────────────────────────────────────────────────────
func _handle_movement(delta: float) -> void:
	var input_x := Input.get_axis("move_left",    "move_right")
	var input_z := Input.get_axis("move_forward",  "move_back")

	var target := Vector3.ZERO

	match camera_mode:
		"side_scroll":
			# Classic 2-D platformer: only left / right
			target.x = input_x * SPEED
			target.z = 0.0

		"quarter_view", "top_down":
			# Free XZ movement in world space
			target.x = input_x * SPEED
			target.z = input_z * SPEED
			# Clamp diagonal so you don't move faster at 45°
			if target.length() > SPEED:
				target = target.normalized() * SPEED

	# Smooth acceleration / deceleration
	var rate := ACCEL if target.length() > 0.01 else DECEL
	velocity.x = move_toward(velocity.x, target.x, rate * delta)
	velocity.z = move_toward(velocity.z, target.z, rate * delta)

# ── Visual rotation (faces movement direction) ────────────────────────────────
func _update_visual_rotation(delta: float) -> void:
	var flat_vel := Vector3(velocity.x, 0.0, velocity.z)

	match camera_mode:
		"side_scroll":
			# In side-scroll the camera is at +Z looking toward -Z.
			# We keep the Visual facing +Z (toward the camera) and simply
			# flip scale.x to mirror the mesh left/right — the classic
			# 2-D sprite flip so eyes always face the camera.
			if flat_vel.x > 0.2:
				_mesh_root.scale.x = 1.0   # running right → normal facing
			elif flat_vel.x < -0.2:
				_mesh_root.scale.x = -1.0  # running left  → mirrored
			# Keep y-rotation neutral in this mode
			_y_rot_target = 0.0
			_mesh_root.rotation.y = lerp_angle(
				_mesh_root.rotation.y, _y_rot_target, 12.0 * delta
			)

		"quarter_view", "top_down":
			# Restore any scale flip that may have been set in side-scroll
			_mesh_root.scale.x = 1.0
			# Smoothly face the movement direction in world space
			if flat_vel.length() > 0.3:
				_y_rot_target = atan2(flat_vel.x, flat_vel.z)
			_mesh_root.rotation.y = lerp_angle(
				_mesh_root.rotation.y, _y_rot_target, 12.0 * delta
			)

# ── Public helpers ────────────────────────────────────────────────────────────

## Returns true if the player is airborne (useful for animation state machines).
func is_jumping() -> bool:
	return not is_on_floor() and velocity.y > 0.1

func is_falling() -> bool:
	return not is_on_floor() and velocity.y < -0.1

## Called by CameraController when the cinematic mode changes.
func set_camera_mode(mode: String) -> void:
	camera_mode = mode
	# In side-scroll, lock depth position so the character stays on the Z plane
	if mode == "side_scroll":
		velocity.z = 0.0
