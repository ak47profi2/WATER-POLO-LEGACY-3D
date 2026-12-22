extends Node

const CAREER_PATH := "user://wpl3d_career.cfg"
const CAMERA_NAMES := ["BROADCAST", "OWN GOAL", "SIDELINE", "FOLLOW ATTACK"]

var host: Node3D
var camera_button: Button
var stamina_bar: ProgressBar
var stamina_label: Label
var camera_index := 0
var stamina := 100.0
var last_goals := 0
var career_xp := 0
var career_level := 1
var career_mode := false
var mode_name := "QUICK MATCH"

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
    if host.has_method("_set_camera_mode"):
        host.call("_set_camera_mode", 0)

func _process(delta: float) -> void:
    if host == null:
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
    _apply_camera()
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
    camera_button.text = "CAM: BROADCAST"
    camera_button.add_theme_font_size_override("font_size", 15)
    camera_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    camera_button.offset_left = -190
    camera_button.offset_top = 18
    camera_button.offset_right = -86
    camera_button.offset_bottom = 66
    camera_button.pressed.connect(_cycle_camera)
    layer.add_child(camera_button)

    stamina_label = Label.new()
    stamina_label.name = "StaminaLabel"
    stamina_label.text = "STAMINA  100%"
    stamina_label.add_theme_font_size_override("font_size", 14)
    stamina_label.add_theme_color_override("font_color", Color("#e8f7ff"))
    stamina_label.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    stamina_label.offset_left = 22
    stamina_label.offset_top = -218
    stamina_label.offset_right = 190
    stamina_label.offset_bottom = -194
    layer.add_child(stamina_label)

    stamina_bar = ProgressBar.new()
    stamina_bar.name = "StaminaBar"
    stamina_bar.min_value = 0
    stamina_bar.max_value = 100
    stamina_bar.value = 100
    stamina_bar.show_percentage = false
    stamina_bar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    stamina_bar.offset_left = 22
    stamina_bar.offset_top = -192
    stamina_bar.offset_right = 190
    stamina_bar.offset_bottom = -180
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

func _cycle_camera() -> void:
    camera_index = (camera_index + 1) % CAMERA_NAMES.size()
    if camera_button:
        camera_button.text = "CAM: " + CAMERA_NAMES[camera_index]
    _apply_camera()

func _apply_camera() -> void:
    var camera := host.get_node_or_null("BroadcastCamera") as Camera3D
    if camera == null:
        return
    if camera_index == 0:
        host.set("camera_mode", 0)
        camera.position = Vector3(16.5, 9.2, 0.0)
        camera.look_at(Vector3(0.0, 0.25, 0.0), Vector3.UP)
    elif camera_index == 1:
        host.set("camera_mode", 1)
        camera.position = camera.position.lerp(Vector3(0.0, 11.5, 22.0), 0.22)
        camera.look_at(Vector3(0.0, 0.45, 1.0), Vector3.UP)
    elif camera_index == 2:
        host.set("camera_mode", 0)
        camera.position = Vector3(19.0, 8.5, 17.0)
        camera.look_at(Vector3(0.0, 0.2, 0.0), Vector3.UP)
    else:
        host.set("camera_mode", 0)
        var player := host.get("controlled_player") as Node3D
        if player:
            var target := player.global_position
            camera.position = camera.position.lerp(target + Vector3(12.0, 8.0, 5.0), 0.12)
            camera.look_at(target + Vector3(0.0, 0.4, 0.0), Vector3.UP)
    if not camera.current:
        camera.make_current()

func _layout_hud() -> void:
    if host == null:
        return
    var viewport_size := get_viewport().get_visible_rect().size
    var scale_factor := clampf(viewport_size.y / 720.0, 0.72, 1.18)
    for node_name in ["PassButton", "ShootButton", "SprintButton", "PickupButton"]:
        var control := host.get_node_or_null("HUD/" + node_name) as Control
        if control:
            control.scale = Vector2.ONE * scale_factor
    if camera_button:
        camera_button.scale = Vector2.ONE * scale_factor
    if stamina_bar:
        stamina_bar.scale = Vector2.ONE * scale_factor
    if stamina_label:
        stamina_label.scale = Vector2.ONE * scale_factor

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
