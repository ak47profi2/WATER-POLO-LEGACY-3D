extends Node

const CAREER_PATH := "user://wpl3d_career.cfg"
const CAMERA_NAMES := ["BROADCAST", "OWN GOAL", "SIDELINE", "PLAYER FOLLOW"]

var host: Node3D
var camera_button: Button
var stamina_bar: ProgressBar
var stamina_label: Label
var pause_button: Button
var pause_panel: PanelContainer
var camera_index := 0
var stamina := 100.0
var last_goals := 0
var career_xp := 0
var career_level := 1
var career_mode := false
var mode_name := "QUICK MATCH"
var paused := false

func _ready() -> void:
    process_priority = 10
    host = get_parent() as Node3D
    if host == null:
        return
    mode_name = str(get_tree().get_meta("wpl_mode", "QUICK MATCH"))
    career_mode = mode_name == "CAREER"
    _load_career()
    _build_expansion_hud()
    _layout_hud()
    get_viewport().size_changed.connect(_layout_hud)
    _set_camera(0)

func _process(delta: float) -> void:
    if host == null or paused:
        return
    var sprinting := bool(host.get("sprint_active"))
    if sprinting and stamina > 0.0:
        stamina = maxf(0.0, stamina - 34.0 * delta)
        if stamina <= 0.0:
            host.set("sprint_active", false)
    else:
        stamina = minf(100.0, stamina + 19.0 * delta)
    if stamina_bar:
        stamina_bar.value = stamina
    if stamina_label:
        stamina_label.text = "STAMINA  %d%%" % int(stamina)
    if career_mode:
        var goals := int(host.get("score_home"))
        if goals > last_goals:
            career_xp += 50 * (goals - last_goals)
            _save_career()
        last_goals = goals

func _build_expansion_hud() -> void:
    var layer := host.get_node_or_null("HUD") as CanvasLayer
    if layer == null:
        return
    camera_button = Button.new()
    camera_button.name = "CameraModesButton"
    camera_button.text = "CAM"
    camera_button.add_theme_font_size_override("font_size", 13)
    camera_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    camera_button.offset_left = -208
    camera_button.offset_top = 18
    camera_button.offset_right = -152
    camera_button.offset_bottom = 74
    _style_round_button(camera_button, Color("#244c63"))
    camera_button.pressed.connect(_cycle_camera)
    layer.add_child(camera_button)

    pause_button = Button.new()
    pause_button.name = "PauseButton"
    pause_button.text = "Ⅱ"
    pause_button.add_theme_font_size_override("font_size", 20)
    pause_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    pause_button.offset_left = -142
    pause_button.offset_top = 18
    pause_button.offset_right = -86
    pause_button.offset_bottom = 74
    _style_round_button(pause_button, Color("#244c63"))
    pause_button.pressed.connect(_toggle_pause)
    layer.add_child(pause_button)

    stamina_label = Label.new()
    stamina_label.name = "StaminaLabel"
    stamina_label.text = "STAMINA  100%"
    stamina_label.add_theme_font_size_override("font_size", 14)
    stamina_label.add_theme_color_override("font_color", Color("#e8f7ff"))
    stamina_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    stamina_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    stamina_label.offset_left = -310
    stamina_label.offset_top = -76
    stamina_label.offset_right = -120
    stamina_label.offset_bottom = -52
    layer.add_child(stamina_label)

    stamina_bar = ProgressBar.new()
    stamina_bar.name = "StaminaBar"
    stamina_bar.min_value = 0
    stamina_bar.max_value = 100
    stamina_bar.value = 100
    stamina_bar.show_percentage = false
    stamina_bar.custom_minimum_size = Vector2(190, 18)
    stamina_bar.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    stamina_bar.offset_left = -310
    stamina_bar.offset_top = -50
    stamina_bar.offset_right = -120
    stamina_bar.offset_bottom = -30
    var stamina_bg := StyleBoxFlat.new()
    stamina_bg.bg_color = Color("#18364a")
    stamina_bg.set_corner_radius_all(8)
    stamina_bar.add_theme_stylebox_override("background", stamina_bg)
    var stamina_fill := StyleBoxFlat.new()
    stamina_fill.bg_color = Color("#42d68b")
    stamina_fill.set_corner_radius_all(8)
    stamina_bar.add_theme_stylebox_override("fill", stamina_fill)
    layer.add_child(stamina_bar)

    var mode_label := Label.new()
    mode_label.name = "GameModeLabel"
    mode_label.text = mode_name
    mode_label.add_theme_font_size_override("font_size", 14)
    mode_label.add_theme_color_override("font_color", Color("#ffe28a"))
    mode_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
    mode_label.offset_left = 24
    mode_label.offset_top = 112
    mode_label.offset_right = 280
    mode_label.offset_bottom = 136
    layer.add_child(mode_label)

    if career_mode:
        var career_label := Label.new()
        career_label.name = "CareerProgressLabel"
        career_label.text = "CAREER  •  LEVEL %d  •  %d XP" % [career_level, career_xp]
        career_label.add_theme_font_size_override("font_size", 14)
        career_label.add_theme_color_override("font_color", Color("#9ff0d0"))
        career_label.set_anchors_preset(Control.PRESET_TOP_LEFT)
        career_label.offset_left = 24
        career_label.offset_top = 138
        career_label.offset_right = 330
        career_label.offset_bottom = 162
        layer.add_child(career_label)

    pause_panel = PanelContainer.new()
    pause_panel.name = "PausePanel"
    pause_panel.visible = false
    pause_panel.set_anchors_preset(Control.PRESET_CENTER)
    pause_panel.offset_left = -190
    pause_panel.offset_top = -135
    pause_panel.offset_right = 190
    pause_panel.offset_bottom = 135
    layer.add_child(pause_panel)
    var pause_contents := VBoxContainer.new()
    pause_contents.add_theme_constant_override("separation", 14)
    pause_panel.add_child(pause_contents)
    var pause_title := Label.new()
    pause_title.text = "MATCH PAUSED"
    pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    pause_title.add_theme_font_size_override("font_size", 24)
    pause_contents.add_child(pause_title)
    var resume := Button.new()
    resume.text = "RESUME"
    resume.custom_minimum_size.y = 48
    resume.pressed.connect(_toggle_pause)
    pause_contents.add_child(resume)
    var menu := Button.new()
    menu.text = "EXIT TO MENU"
    menu.custom_minimum_size.y = 48
    menu.pressed.connect(_exit_to_menu)
    pause_contents.add_child(menu)

func _style_round_button(button: Button, color: Color) -> void:
    for state in ["normal", "hover", "pressed", "focus", "disabled"]:
        var style := StyleBoxFlat.new()
        style.bg_color = color if state != "disabled" else color.darkened(0.45)
        if state == "hover":
            style.bg_color = color.lightened(0.16)
        elif state == "pressed":
            style.bg_color = color.darkened(0.18)
        style.border_color = Color(0.82, 0.94, 1.0, 0.8)
        style.set_border_width_all(2)
        style.set_corner_radius_all(64)
        button.add_theme_stylebox_override(state, style)
    button.add_theme_color_override("font_color", Color.WHITE)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", Color.WHITE)

func _cycle_camera() -> void:
    _set_camera(camera_index + 1)

func _set_camera(index: int) -> void:
    camera_index = posmod(index, CAMERA_NAMES.size())
    if camera_button:
        camera_button.tooltip_text = "CAMERA: " + CAMERA_NAMES[camera_index]
    if host:
        host.set("camera_mode", camera_index)
        var camera := host.get_node_or_null("BroadcastCamera") as Camera3D
        if camera:
            camera.make_current()
        if host.has_method("_update_camera"):
            host.call("_update_camera")

func _toggle_pause() -> void:
    paused = not paused
    get_tree().paused = paused
    if pause_panel:
        pause_panel.visible = paused
    if pause_button:
        pause_button.text = "▶" if paused else "Ⅱ"

func _exit_to_menu() -> void:
    get_tree().paused = false
    get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")

func _layout_hud() -> void:
    if host == null:
        return
    var viewport_size := get_viewport().get_visible_rect().size
    var scale_factor := clampf(minf(viewport_size.x / 900.0, viewport_size.y / 520.0), 0.72, 1.12)
    for node_name in ["PassButton", "ShootButton", "SprintButton", "PickupButton"]:
        var control := host.get_node_or_null("HUD/" + node_name) as Control
        if control:
            control.scale = Vector2.ONE * scale_factor
    for control in [camera_button, pause_button, stamina_bar, stamina_label, pause_panel]:
        if control:
            control.scale = Vector2.ONE * scale_factor
    var status := host.get_node_or_null("HUD/StatusLabel") as Label
    if status:
        status.add_theme_font_size_override("font_size", int(25 * scale_factor))

func _load_career() -> void:
    var config := ConfigFile.new()
    if config.load(CAREER_PATH) == OK:
        career_xp = int(config.get_value("career", "xp", 0))
        career_level = int(config.get_value("career", "level", 1))
    career_level = 1 + int(career_xp / 500)

func _save_career() -> void:
    career_level = 1 + int(career_xp / 500)
    var config := ConfigFile.new()
    config.set_value("career", "xp", career_xp)
    config.set_value("career", "level", career_level)
    config.save(CAREER_PATH)
    var label := host.get_node_or_null("HUD/CareerProgressLabel") as Label
    if label:
        label.text = "CAREER  •  LEVEL %d  •  %d XP" % [career_level, career_xp]
