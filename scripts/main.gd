extends Node

# ─────────────────────────────────────────────────────────────────────────────
# Node references (resolved in _ready)
# ─────────────────────────────────────────────────────────────────────────────
@onready var _viewport_container : SubViewportContainer = $SubViewportContainer
@onready var _hud                : CanvasLayer           = $HUD

var _camera_controller  : Node          = null
var _shader_material    : ShaderMaterial = null

# HUD widgets (built at runtime so we don't need a complex tscn)
var _camera_mode_label  : Label  = null
var _pixel_size_label   : Label  = null
var _pixel_slider       : HSlider = null
var _fps_label          : Label  = null

# Shader effect toggles (mapped to CheckButton widgets)
var _toggle_quantize    : CheckButton = null
var _toggle_scanlines   : CheckButton = null
var _toggle_vignette    : CheckButton = null
var _toggle_crt         : CheckButton = null
var _toggle_dither      : CheckButton = null
var _toggle_aberration  : CheckButton = null
var _toggle_cel         : CheckButton = null


# ─────────────────────────────────────────────────────────────────────────────
func _ready() -> void:
	_build_hud()

	# Grab the ShaderMaterial that lives on the SubViewportContainer
	_shader_material = _viewport_container.material as ShaderMaterial

	# Connect to the CameraController that lives inside the SubViewport
	_camera_controller = get_node_or_null(
		"SubViewportContainer/GameViewport/CameraController"
	)
	if _camera_controller and _camera_controller.has_signal("mode_changed"):
		_camera_controller.mode_changed.connect(_on_camera_mode_changed)

	# Auto-compute pixel_size so the effective render resolution is always
	# ~320×180 regardless of the physical display size.
	# Formula: pixel_size = screen_width / 320  →  1280p → 4.0, 1920p → 6.0
	var screen_w  := float(DisplayServer.window_get_size().x)
	var auto_px   := screen_w / 320.0

	# Keep slider range proportional so the user can go ½× to 4× of the
	# "natural" pixel size in both directions.
	_pixel_slider.min_value = max(1.0, auto_px * 0.25)
	_pixel_slider.max_value = auto_px * 4.0
	_pixel_slider.step      = max(0.5, snappedf(auto_px * 0.125, 0.5))
	_pixel_slider.value     = auto_px

	_on_pixel_size_changed(auto_px)

	# Show first camera mode name
	if _camera_controller and _camera_controller.has_method("get_mode_name"):
		_camera_mode_label.text = "Camera: " + _camera_controller.get_mode_name()


# ─────────────────────────────────────────────────────────────────────────────
func _process(_delta : float) -> void:
	if _fps_label:
		_fps_label.text = "FPS: %d" % Engine.get_frames_per_second()


# ─────────────────────────────────────────────────────────────────────────────
# HUD construction
# ─────────────────────────────────────────────────────────────────────────────
func _build_hud() -> void:
	# ── Outer panel anchored to the top-left corner ───────────────────────────
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	panel.custom_minimum_size = Vector2(260.0, 0.0)

	# Make the panel semi-transparent via a StyleBoxFlat
	var style := StyleBoxFlat.new()
	style.bg_color        = Color(0.0, 0.0, 0.0, 0.55)
	style.corner_radius_bottom_right = 8
	style.corner_radius_bottom_left  = 0
	style.set_corner_radius_all(6)
	style.content_margin_left   = 10.0
	style.content_margin_right  = 10.0
	style.content_margin_top    = 8.0
	style.content_margin_bottom = 10.0
	panel.add_theme_stylebox_override("panel", style)

	# ── Inner layout ──────────────────────────────────────────────────────────
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",   8)
	margin.add_theme_constant_override("margin_right",  8)
	margin.add_theme_constant_override("margin_top",    6)
	margin.add_theme_constant_override("margin_bottom", 6)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 4)

	# ── Title ─────────────────────────────────────────────────────────────────
	var title := Label.new()
	title.text = "── Pixel World ──"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_label(title, true)
	vbox.add_child(title)

	_add_separator(vbox)

	# ── FPS ───────────────────────────────────────────────────────────────────
	_fps_label = Label.new()
	_fps_label.text = "FPS: --"
	_style_label(_fps_label)
	vbox.add_child(_fps_label)

	# ── Camera mode ───────────────────────────────────────────────────────────
	_camera_mode_label = Label.new()
	_camera_mode_label.text = "Camera: Side-Scroll"
	_style_label(_camera_mode_label)
	vbox.add_child(_camera_mode_label)

	_add_separator(vbox)

	# ── Pixel size slider ─────────────────────────────────────────────────────
	_pixel_size_label = Label.new()
	_pixel_size_label.text = "Pixel Size: 4.0"
	_style_label(_pixel_size_label)
	vbox.add_child(_pixel_size_label)

	_pixel_slider = HSlider.new()
	_pixel_slider.min_value   = 1.0
	_pixel_slider.max_value   = 24.0
	_pixel_slider.step        = 0.5
	_pixel_slider.value       = 4.0
	_pixel_slider.custom_minimum_size = Vector2(230.0, 20.0)
	_pixel_slider.value_changed.connect(_on_pixel_size_changed)
	vbox.add_child(_pixel_slider)

	_add_separator(vbox)

	# ── Effect toggles ────────────────────────────────────────────────────────
	var fx_label := Label.new()
	fx_label.text = "Effects"
	_style_label(fx_label, true)
	vbox.add_child(fx_label)

	_toggle_quantize   = _add_toggle(vbox, "Color Quantize",  "quantize_colors",   false)
	_toggle_scanlines  = _add_toggle(vbox, "Scanlines",       "scanlines",         false)
	_toggle_vignette   = _add_toggle(vbox, "Vignette",        "vignette",          true)
	_toggle_crt        = _add_toggle(vbox, "CRT Curve",       "crt_curve",         false)
	_toggle_dither     = _add_toggle(vbox, "Dithering",       "dithering",         false)
	_toggle_aberration = _add_toggle(vbox, "Chromatic Aber.", "chromatic_aberration", false)

	_add_separator(vbox)

	# ── Controls hint ─────────────────────────────────────────────────────────
	var controls := Label.new()
	controls.text       = "WASD / Arrows  — Move\nSpace          — Jump\nTab            — Next Camera"
	controls.autowrap_mode = TextServer.AUTOWRAP_OFF
	_style_label(controls)
	vbox.add_child(controls)

	# ── Assemble ──────────────────────────────────────────────────────────────
	margin.add_child(vbox)
	panel.add_child(margin)
	_hud.add_child(panel)


# ─────────────────────────────────────────────────────────────────────────────
# HUD helpers
# ─────────────────────────────────────────────────────────────────────────────
func _style_label(lbl : Label, bold : bool = false) -> void:
	lbl.add_theme_color_override("font_color",        Color(0.95, 0.95, 0.90))
	lbl.add_theme_color_override("font_shadow_color", Color(0.0,  0.0,  0.0, 0.8))
	lbl.add_theme_constant_override("shadow_offset_x", 1)
	lbl.add_theme_constant_override("shadow_offset_y", 1)
	if bold:
		lbl.add_theme_font_size_override("font_size", 14)


func _add_separator(parent : VBoxContainer) -> void:
	var sep := HSeparator.new()
	sep.add_theme_color_override("color", Color(1.0, 1.0, 1.0, 0.15))
	parent.add_child(sep)


func _add_toggle(parent: VBoxContainer, label_text: String,
		param_name: String, default_val: bool) -> CheckButton:
	var row := HBoxContainer.new()
	var lbl := Label.new()
	lbl.text                        = label_text
	lbl.size_flags_horizontal       = Control.SIZE_EXPAND_FILL
	_style_label(lbl)

	var btn := CheckButton.new()
	btn.button_pressed = default_val
	btn.toggled.connect(func(pressed: bool) -> void:
		if _shader_material:
			_shader_material.set_shader_parameter(param_name, pressed)
	)
	row.add_child(lbl)
	row.add_child(btn)
	parent.add_child(row)
	return btn


# ─────────────────────────────────────────────────────────────────────────────
# Signal callbacks
# ─────────────────────────────────────────────────────────────────────────────
func _on_camera_mode_changed(_mode : int, mode_name : String) -> void:
	if _camera_mode_label:
		_camera_mode_label.text = "Camera: " + mode_name


func _on_pixel_size_changed(value : float) -> void:
	if _pixel_size_label:
		_pixel_size_label.text = "Pixel Size: %.1f" % value
	if _shader_material:
		_shader_material.set_shader_parameter("pixel_size", value)
