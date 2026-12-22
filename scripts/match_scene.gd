extends Node3D

const SwipeShotControllerScript = preload("res://scripts/swipe_shot_controller.gd")

const POOL_LENGTH := 30.0
const POOL_WIDTH := 20.0
const WATER_Y := 0.0

var elapsed := 0.0
var score_home := 0
var score_away := 0
var status_label: Label
var action_label: Label
var swipe_controller
var controlled_player: Node3D
var match_ball: MeshInstance3D
var ball_velocity := Vector3.ZERO
var ball_in_flight := false
var has_ball := true
var home_players: Array[Node3D] = []
var away_players: Array[Node3D] = []
var home_goalie: Node3D
var away_goalie: Node3D
var pass_target: Node3D
var shoot_button_tracking := false
var shoot_button_start := Vector2.ZERO
var broadcast_camera: Camera3D
var camera_mode := 0
var settings_panel: PanelContainer
var camera_mode_button: Button
var move_sensitivity := 85.0
var match_time := 0.0
var move_touch_active := false
var move_touch_index := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var move_speed := 4.0
var sprint_active := false
var joystick_base: Panel
var joystick_knob: Panel
var pass_button_ref: Button
var shoot_button_ref: Button
var sprint_button_ref: Button
var pickup_button_ref: Button
var control_scale := 1.0
var control_opacity := 0.88
var home_team_name := "SERBIA"
var away_team_name := "SPAIN"
var home_colors: Array = [Color("#d92735"), Color("#174b9b"), Color("#f4f4f4")]
var away_colors: Array = [Color("#e52d38"), Color("#f2c230"), Color("#f4f4f4")]
var shot_meter: ProgressBar
var shot_meter_label: Label
var shot_meter_phase := 0.0
var perfect_shot := false
var block_active := false
var block_button_ref: Button
var switch_button_ref: Button
var difficulty := 2
var difficulty_names := ["ROOKIE", "AMATEUR", "PRO", "ALL-STAR", "CHAMPION"]
var ai_clock := 0.0
var shot_windup := false
var shot_windup_timer := 0.0
var queued_shot_type := "normal"
var player_action_lock := false

func _ready() -> void:
    if get_tree().has_meta("selected_team_name"):
        home_team_name = str(get_tree().get_meta("selected_team_name"))
    home_colors = _team_colors(home_team_name)
    away_colors = _team_colors(away_team_name)
    # Create the camera and HUD first so a later arena-building error cannot leave a blank screen.
    _create_broadcast_camera()
    _build_hud()
    _build_olympic_venue()
    _build_players()
    _build_ball()
    _build_pass_button()
    _build_settings_ui()
    swipe_controller = SwipeShotControllerScript.new()
    add_child(swipe_controller)
    swipe_controller.shot_requested.connect(_on_shot_requested)

func _process(delta: float) -> void:
    elapsed += delta
    if status_label:
        status_label.text = "%s  %02d:%02d  %d — %d  %s" % [
            home_team_name, int(elapsed) / 60, int(elapsed) % 60,
            score_home, score_away, away_team_name
        ]
    match_time += delta
    shot_meter_phase = fposmod(match_time * 0.82, 1.0)
    if shot_meter:
        shot_meter.value = shot_meter_phase * 100.0
        var in_green := shot_meter_phase >= 0.72 and shot_meter_phase <= 0.84
        var in_yellow := shot_meter_phase >= 0.48 and shot_meter_phase < 0.72
        shot_meter.modulate = Color("#58f09a") if in_green else (Color("#f4d45a") if in_yellow else Color("#e66b6b"))
    _update_match_ai(delta)
    if shot_windup:
        shot_windup_timer -= delta
        if shot_windup_timer <= 0.0:
            shot_windup = false
            _release_queued_shot()
    _animate_players()
    _update_camera()
    _try_pick_up_ball()
    if has_ball and controlled_player and match_ball:
        # Head-up dribble: ball tracks just ahead of the eyes, centered between
        # the wide, short alternating strokes; upright possession uses the raised palm.
        var carrying_offset := Vector3(0.0, 0.34, -1.62) if move_vector.length() > 0.12 else Vector3(0.62, 1.12, -0.22)
        if move_vector.length() > 0.12:
            carrying_offset.x = 0.07 * sin(match_time * 7.0)
            carrying_offset.y += 0.035 * sin(match_time * 7.0)
        match_ball.global_position = controlled_player.to_global(carrying_offset)
    elif ball_in_flight and match_ball:
        match_ball.position += ball_velocity * delta
        if pass_target and match_ball.position.distance_to(pass_target.position + Vector3(0, 0.55, -0.12)) < 0.9:
            controlled_player = pass_target
            pass_target = null
            ball_in_flight = false
            has_ball = true
            ball_velocity = Vector3.ZERO
            if action_label:
                action_label.text = "POSSESSION"
        ball_velocity.y -= 5.5 * delta
        if away_goalie and match_ball.position.z < -10.5 and match_ball.position.z > -14.5:
            var keeper_target := clampf(match_ball.position.x, -2.0, 2.0)
            away_goalie.position.x = move_toward(away_goalie.position.x, keeper_target, 5.0 * delta)
            if not perfect_shot and absf(match_ball.position.x - away_goalie.position.x) < 1.15 and match_ball.position.y < 2.8:
                ball_velocity = Vector3(-ball_velocity.x * 0.45, 2.8, 5.0)
                match_ball.position.z = -10.4
                if action_label:
                    action_label.text = "GOALKEEPER SAVE!"
        if match_ball.position.z <= -14.45:
            var goal_mouth := absf(match_ball.position.x) <= 2.2 and match_ball.position.y <= 1.75
            var yellow_release := shot_meter_phase >= 0.48 and shot_meter_phase < 0.72
            var wide_release_miss := not perfect_shot and not yellow_release and randf() < 0.38
            if goal_mouth and not wide_release_miss:
                score_home += 1
                if status_label:
                    status_label.text = "GOAL!  %s  %d — %d  %s" % [home_team_name, score_home, score_away, away_team_name]
            else:
                if action_label:
                    action_label.text = "SHOT WIDE / SAVED"
            ball_in_flight = false
            has_ball = false
        elif match_ball.position.z >= 14.45:
            if absf(match_ball.position.x) <= 2.2:
                score_away += 1
                if status_label:
                    status_label.text = "GOAL!  %s  %d — %d  %s" % [home_team_name, score_home, score_away, away_team_name]
            ball_in_flight = false
            has_ball = false
        if match_ball.position.y <= 0.30:
            match_ball.position.y = 0.30
            if absf(ball_velocity.y) > 1.0:
                ball_velocity.y = absf(ball_velocity.y) * 0.28
            else:
                ball_velocity.y = 0.0
                ball_velocity.x *= 0.96
                ball_velocity.z *= 0.96
            if Vector2(ball_velocity.x, ball_velocity.z).length() < 0.25:
                ball_in_flight = false
        if absf(match_ball.position.x) > 10.0 or absf(match_ball.position.z) > 15.0:
            ball_in_flight = false
    if controlled_player and move_vector.length() > 0.05:
        var camera_right := broadcast_camera.global_transform.basis.x
        var camera_forward := -broadcast_camera.global_transform.basis.z
        camera_right.y = 0.0
        camera_forward.y = 0.0
        camera_right = camera_right.normalized()
        camera_forward = camera_forward.normalized()
        var world_move := (camera_right * move_vector.x + camera_forward * -move_vector.y).limit_length(1.0)
        var speed := move_speed * (1.55 if sprint_active else 1.0)
        controlled_player.position += world_move * speed * delta
        controlled_player.position.x = clampf(controlled_player.position.x, -9.2, 9.2)
        controlled_player.position.z = clampf(controlled_player.position.z, -14.0, 14.0)
        if world_move.length() > 0.05:
            # Character's face is modeled toward local -Z; rotate that direction into travel.
            controlled_player.rotation.y = lerp_angle(controlled_player.rotation.y, atan2(world_move.x, world_move.z), 8.0 * delta)

func _input(event: InputEvent) -> void:
    var screen_width := get_viewport().get_visible_rect().size.x
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < screen_width * 0.5 and not _touch_over_control(event.position):
            move_touch_active = true
            move_touch_index = event.index
            move_origin = event.position
            move_vector = Vector2.ZERO
            _show_joystick(event.position)
            get_viewport().set_input_as_handled()
        elif not event.pressed and move_touch_active and event.index == move_touch_index:
            move_touch_active = false
            move_touch_index = -1
            move_vector = Vector2.ZERO
            _hide_joystick()
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and move_touch_active and event.index == move_touch_index:
        move_vector = ((event.position - move_origin) / move_sensitivity).limit_length(1.0)
        _update_joystick_knob()
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and event.position.x < screen_width * 0.5 and not _touch_over_control(event.position):
            move_touch_active = true
            move_origin = event.position
            move_vector = Vector2.ZERO
            _show_joystick(event.position)
            get_viewport().set_input_as_handled()
        elif not event.pressed and move_touch_active:
            move_touch_active = false
            move_vector = Vector2.ZERO
            _hide_joystick()
            get_viewport().set_input_as_handled()
    elif event is InputEventMouseMotion and move_touch_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        move_vector = ((event.position - move_origin) / move_sensitivity).limit_length(1.0)
        _update_joystick_knob()
        get_viewport().set_input_as_handled()

func _team_colors(team_name: String) -> Array:
    match team_name:
        "SERBIA": return [Color("#d92735"), Color("#174b9b"), Color.WHITE]
        "SPAIN": return [Color("#d92735"), Color("#f2c230"), Color.WHITE]
        "ITALY": return [Color("#1689c9"), Color.WHITE, Color("#23965b")]
        "CROATIA": return [Color("#d92735"), Color.WHITE, Color("#174b9b")]
        "TURKEY": return [Color("#d92735"), Color.WHITE, Color("#d92735")]
        "SLOVENIA": return [Color.WHITE, Color("#174b9b"), Color("#d92735")]
        "SLOVAKIA": return [Color.WHITE, Color("#174b9b"), Color("#d92735")]
        "RUSSIA": return [Color.WHITE, Color("#174b9b"), Color("#d92735")]
        "BULGARIA": return [Color.WHITE, Color("#23965b"), Color("#d92735")]
        "UKRAINE": return [Color("#1689c9"), Color("#f2c230"), Color.WHITE]
        _: return [Color("#d92735"), Color("#174b9b"), Color.WHITE]

func _mat(color: Color, roughness := 0.45, metallic := 0.0) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness
    material.metallic = metallic
    return material

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    var mesh := BoxMesh.new()
    mesh.size = size
    mesh.material = _mat(color)
    item.mesh = mesh
    item.position = pos
    parent.add_child(item)
    return item

func _cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color) -> MeshInstance3D:
    var item := MeshInstance3D.new()
    var mesh := CylinderMesh.new()
    mesh.top_radius = radius
    mesh.bottom_radius = radius
    mesh.height = height
    mesh.radial_segments = 12
    mesh.material = _mat(color)
    item.mesh = mesh
    item.position = pos
    parent.add_child(item)
    return item

func _build_olympic_venue() -> void:
    var deck := _box(self, Vector3(24, 0.7, 34), Vector3(0, -0.75, 0), Color("#dce4e8"))
    deck.name = "OlympicPoolDeck"
    _box(self, Vector3(20.8, 0.22, 30.8), Vector3(0, -0.27, 0), Color("#087eaa"))
    var water := _box(self, Vector3(20.0, 0.12, 30.0), Vector3(0, -0.12, 0), Color("#079bc4"))
    water.name = "PoolWaterSurface"

    # Competition markings: goal lines, 2 m, 5 m and halfway.
    for z in [-15.0, -13.0, -10.0, 0.0, 10.0, 13.0, 15.0]:
        var line_color := Color.WHITE
        if absf(z) == 10.0:
            line_color = Color("#f3d23b")
        elif absf(z) == 13.0:
            line_color = Color("#e34a4a")
        _box(self, Vector3(20.0, 0.025, 0.055), Vector3(0, 0.0, z), line_color)
    for x in [-10.0, 10.0]:
        _box(self, Vector3(0.055, 0.025, 30.0), Vector3(x, 0.0, 0), Color.WHITE)

    # Floating lane ropes along the long sides, with alternating floats.
    for x in [-10.2, 10.2]:
        for i in range(61):
            var z := -15.0 + float(i) * 0.5
            var buoy_color := Color("#e34a4a") if i < 5 or i > 55 else Color("#f2f4f5")
            if i >= 20 and i <= 40:
                buoy_color = Color("#f2d13d")
            _cylinder(self, 0.075, 0.16, Vector3(x, 0.12, z), buoy_color).rotation_degrees.x = 90

    # End goals with white frames and visible net crossbars.
    _make_goal(Vector3(0, 0.05, -14.7))
    _make_goal(Vector3(0, 0.05, 14.7))

    # Olympic indoor arena seating, lights and roof trusses.
    for side in [-1.0, 1.0]:
        for tier in range(3):
            _box(self, Vector3(3.2, 0.55, 33.0),
                Vector3(side * (12.2 + tier * 1.05), 0.45 + tier * 0.62, 0),
                [Color("#174b72"), Color("#1b5b82"), Color("#287398")][tier])
        for i in range(18):
            var z := -15.5 + float(i) * 1.82
            var crowd_color: Color = [Color("#f0f3f5"), Color("#e3b94d"), Color("#d85a59"), Color("#4c91b4")][i % 4]
            _box(self, Vector3(0.22, 0.32, 0.22), Vector3(side * 12.0, 2.45, z), crowd_color)

    for x in [-13.5, 13.5]:
        var lamp := OmniLight3D.new()
        lamp.position = Vector3(x, 8.0, 0)
        lamp.light_energy = 2.0
        lamp.omni_range = 22.0
        add_child(lamp)

    var ambient := WorldEnvironment.new()
    var env := Environment.new()
    env.background_mode = Environment.BG_COLOR
    env.background_color = Color("#071a2b")
    env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    env.ambient_light_color = Color("#9fc9df")
    env.ambient_light_energy = 0.75
    ambient.environment = env
    add_child(ambient)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -25, 0)
    sun.light_energy = 1.0
    add_child(sun)

    # Camera is created before the arena in _ready().

func _create_broadcast_camera() -> void:
    broadcast_camera = Camera3D.new()
    broadcast_camera.name = "BroadcastCamera"
    broadcast_camera.position = Vector3(19.0, 10.5, 0.0)
    broadcast_camera.fov = 43.0
    broadcast_camera.near = 0.1
    broadcast_camera.far = 200.0
    add_child(broadcast_camera)
    broadcast_camera.look_at(Vector3.ZERO, Vector3.UP)
    broadcast_camera.make_current()

func _update_camera() -> void:
    if broadcast_camera == null:
        return
    match camera_mode:
        0:
            # Broadcast: tactical view from the long side.
            var broadcast_target := Vector3(0.0, 0.25, 0.0)
            broadcast_camera.position = Vector3(19.0, 10.5, 0.0)
            broadcast_camera.look_at(broadcast_target, Vector3.UP)
        1:
            # Behind our own goal, looking toward the opposite end.
            broadcast_camera.position = Vector3(0.0, 9.0, 23.5)
            broadcast_camera.look_at(Vector3(0.0, 0.5, -2.0), Vector3.UP)
        2:
            # Low sideline angle for a broadcast-style close-up.
            broadcast_camera.position = Vector3(17.5, 5.2, 7.0)
            broadcast_camera.look_at(Vector3(0.0, 0.55, -1.5), Vector3.UP)
        3:
            # Dynamic diagonal sideline-follow camera: tracks the swimmer smoothly
            # from behind and to the side, without inheriting the swimmer's rotation.
            # The fixed world-space offset keeps joystick directions stable.
            if controlled_player:
                var follow_target := controlled_player.global_position + Vector3(0.0, 0.55, -0.8)
                var follow_offset := Vector3(7.5, 5.2, 7.5)
                var follow_position := controlled_player.global_position + follow_offset
                broadcast_camera.position = broadcast_camera.position.lerp(follow_position, 0.12)
                broadcast_camera.look_at(follow_target, Vector3.UP)
    if not broadcast_camera.current:
        broadcast_camera.make_current()

func _set_camera_mode(mode: int) -> void:
    camera_mode = posmod(mode, 4)
    if camera_mode_button:
        var names := ["BROADCAST", "OWN GOAL", "SIDELINE", "DYNAMIC SIDE"]
        camera_mode_button.text = "CAMERA: " + names[camera_mode]
    _update_camera()

func _cycle_camera() -> void:
    var expansion := get_node_or_null("LegacyExpansion")
    if expansion and expansion.has_method("_cycle_camera"):
        expansion.call("_cycle_camera")
    else:
        _set_camera_mode(camera_mode + 1)

func _toggle_settings() -> void:
    if settings_panel:
        settings_panel.visible = not settings_panel.visible

func _build_settings_ui() -> void:
    var layer := get_node_or_null("HUD") as CanvasLayer
    if layer == null:
        return
    var gear := Button.new()
    gear.name = "SettingsButton"
    gear.text = "⚙"
    gear.add_theme_font_size_override("font_size", 24)
    gear.set_anchors_preset(Control.PRESET_TOP_RIGHT)
    gear.offset_left = -76
    gear.offset_top = 18
    gear.offset_right = -20
    gear.offset_bottom = 74
    _style_round_button(gear, Color("#244c63"))
    gear.pressed.connect(_toggle_settings)
    layer.add_child(gear)

    settings_panel = PanelContainer.new()
    settings_panel.name = "SettingsPanel"
    settings_panel.visible = false
    settings_panel.set_anchors_preset(Control.PRESET_CENTER)
    settings_panel.offset_left = -190
    settings_panel.offset_top = -190
    settings_panel.offset_right = 190
    settings_panel.offset_bottom = 190
    layer.add_child(settings_panel)

    var contents := VBoxContainer.new()
    contents.add_theme_constant_override("separation", 12)
    settings_panel.add_child(contents)
    var heading := Label.new()
    heading.text = "MATCH SETTINGS"
    heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    heading.add_theme_font_size_override("font_size", 22)
    contents.add_child(heading)

    camera_mode_button = Button.new()
    camera_mode_button.name = "CameraModeButton"
    camera_mode_button.text = "CAMERA: BROADCAST"
    camera_mode_button.pressed.connect(_cycle_camera)
    contents.add_child(camera_mode_button)

    var sensitivity_label := Label.new()
    sensitivity_label.text = "MOVEMENT SENSITIVITY"
    sensitivity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    contents.add_child(sensitivity_label)
    var sensitivity := HSlider.new()
    sensitivity.name = "MovementSensitivity"
    sensitivity.min_value = 55.0
    sensitivity.max_value = 140.0
    sensitivity.step = 5.0
    sensitivity.value = move_sensitivity
    sensitivity.value_changed.connect(func(value: float): move_sensitivity = value)
    contents.add_child(sensitivity)

    var scale_label := Label.new()
    scale_label.text = "BUTTON SIZE"
    scale_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    contents.add_child(scale_label)
    var scale_slider := HSlider.new()
    scale_slider.min_value = 0.75
    scale_slider.max_value = 1.35
    scale_slider.step = 0.05
    scale_slider.value = control_scale
    scale_slider.value_changed.connect(_set_control_scale)
    contents.add_child(scale_slider)

    var opacity_label := Label.new()
    opacity_label.text = "BUTTON OPACITY"
    opacity_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    contents.add_child(opacity_label)
    var opacity_slider := HSlider.new()
    opacity_slider.min_value = 0.35
    opacity_slider.max_value = 1.0
    opacity_slider.step = 0.05
    opacity_slider.value = control_opacity
    opacity_slider.value_changed.connect(_set_control_opacity)
    contents.add_child(opacity_slider)

    var close := Button.new()
    close.text = "RESUME MATCH"
    close.pressed.connect(_toggle_settings)
    contents.add_child(close)

func _make_goal(pos: Vector3) -> void:
    var frame_color := Color("#f5f7f8")
    var z_sign := signf(pos.z)
    var goal_root := Node3D.new()
    goal_root.position = pos
    add_child(goal_root)
    # Larger, regulation-proportioned floating goal frame (approx. 3 m wide).
    _box(goal_root, Vector3(4.5, 0.18, 0.18), Vector3(0, 1.55, 0), frame_color)
    _box(goal_root, Vector3(0.18, 1.55, 0.18), Vector3(-2.16, 0.78, 0), frame_color)
    _box(goal_root, Vector3(0.18, 1.55, 0.18), Vector3(2.16, 0.78, 0), frame_color)
    for x in range(-4, 5):
        _box(goal_root, Vector3(0.025, 1.48, 0.025), Vector3(float(x) * 0.52, 0.78, -0.62 * z_sign), Color("#d7e1e6"))
    for y in [0.25, 0.55, 0.85, 1.15, 1.45]:
        _box(goal_root, Vector3(4.3, 0.025, 0.025), Vector3(0, y, -0.62 * z_sign), Color("#d7e1e6"))

func _build_players() -> void:
    var home_positions := [
        Vector3(-7.0, 0, 10.0), Vector3(-3.8, 0, 11.0), Vector3(0, 0, 10.5),
        Vector3(3.8, 0, 11.0), Vector3(7.0, 0, 10.0), Vector3(-1.0, 0, 7.0),
        Vector3(0, 0, 13.4)
    ]
    var away_positions := [
        Vector3(-7.0, 0, -10.0), Vector3(-3.8, 0, -11.0), Vector3(0, 0, -10.5),
        Vector3(3.8, 0, -11.0), Vector3(7.0, 0, -10.0), Vector3(1.0, 0, -7.0),
        Vector3(0, 0, -13.4)
    ]
    for i in range(7):
        var is_goalie := i == 6
        var home_player := _make_player(home_positions[i], home_colors, i == 5, i + 1, is_goalie)
        home_players.append(home_player)
        if i == 5:
            controlled_player = home_player
        if is_goalie:
            home_goalie = home_player
        var away_player := _make_player(away_positions[i], away_colors, false, i + 1, is_goalie)
        away_players.append(away_player)
        if is_goalie:
            away_goalie = away_player

func _make_player(pos: Vector3, colors: Array, is_controlled: bool, number: int, is_goalie: bool) -> Node3D:
    var root := Node3D.new()
    root.position = pos
    root.rotation.y = 0.0 if pos.z > 0.0 else PI
    root.scale = Vector3.ONE * (0.90 if not is_goalie else 0.88)
    add_child(root)

    var skin := Color("#b97855")
    var skin_light := Color("#d0916d")
    var skin_dark := Color("#92583f")
    var suit: Color = colors[0]
    var trim: Color = colors[1]

    # Anatomical swimmer silhouette: broad chest, tapered waist and submerged hips.
    _organic_part(root, "Torso", Vector3(0, 0.59, 0), Vector3(0.39, 0.62, 0.235), skin)
    _organic_part(root, "Chest", Vector3(0, 0.91, -0.015), Vector3(0.51, 0.34, 0.255), skin_light)
    _organic_part(root, "PectoralLeft", Vector3(-0.22, 0.93, -0.19), Vector3(0.25, 0.17, 0.095), skin_light)
    _organic_part(root, "PectoralRight", Vector3(0.22, 0.93, -0.19), Vector3(0.25, 0.17, 0.095), skin_light)
    _organic_part(root, "Abdomen", Vector3(0, 0.51, -0.015), Vector3(0.32, 0.34, 0.19), skin)
    _organic_part(root, "ShoulderLeft", Vector3(-0.48, 0.91, 0), Vector3(0.205, 0.22, 0.205), skin)
    _organic_part(root, "ShoulderRight", Vector3(0.48, 0.91, 0), Vector3(0.205, 0.22, 0.205), skin)

    # Team suit with contrasting side panels and waistband.
    _organic_part(root, "SwimBriefs", Vector3(0, 0.17, 0.01), Vector3(0.38, 0.19, 0.235), suit)
    _organic_part(root, "SuitSideLeft", Vector3(-0.345, 0.19, -0.005), Vector3(0.055, 0.17, 0.19), trim)
    _organic_part(root, "SuitSideRight", Vector3(0.345, 0.19, -0.005), Vector3(0.055, 0.17, 0.19), trim)
    _organic_part(root, "Waistband", Vector3(0, 0.285, -0.005), Vector3(0.365, 0.045, 0.23), Color("#e8edf0"))
    _organic_part(root, "HipLeft", Vector3(-0.19, -0.06, 0.01), Vector3(0.17, 0.28, 0.16), skin_dark)
    _organic_part(root, "HipRight", Vector3(0.19, -0.06, 0.01), Vector3(0.17, 0.28, 0.16), skin_dark)

    # Legs sit mostly below the surface and kick alternately to keep the swimmer moving.
    var left_leg := Node3D.new()
    left_leg.name = "LegLeft"
    left_leg.position = Vector3(-0.19, -0.12, 0.02)
    root.add_child(left_leg)
    _capsule_part(left_leg, "Thigh", 0.105, 0.46, Vector3(0, -0.22, 0.0), skin)
    _capsule_part(left_leg, "Shin", 0.075, 0.42, Vector3(0, -0.55, -0.04), skin_light)
    var left_foot := _organic_part(left_leg, "Foot", Vector3(0, -0.77, -0.12), Vector3(0.12, 0.07, 0.23), skin)
    var right_leg := Node3D.new()
    right_leg.name = "LegRight"
    right_leg.position = Vector3(0.19, -0.12, 0.02)
    root.add_child(right_leg)
    _capsule_part(right_leg, "Thigh", 0.105, 0.46, Vector3(0, -0.22, 0.0), skin)
    _capsule_part(right_leg, "Shin", 0.075, 0.42, Vector3(0, -0.55, -0.04), skin_light)
    _organic_part(right_leg, "Foot", Vector3(0, -0.77, -0.12), Vector3(0.12, 0.07, 0.23), skin)

    # Neck, head and facial landmarks oriented toward the front (-Z).
    _organic_part(root, "Neck", Vector3(0, 1.18, 0), Vector3(0.145, 0.20, 0.145), skin)
    _organic_part(root, "Head", Vector3(0, 1.42, -0.012), Vector3(0.225, 0.29, 0.195), skin_light)
    _organic_part(root, "EarLeft", Vector3(-0.225, 1.42, 0.005), Vector3(0.052, 0.085, 0.06), skin)
    _organic_part(root, "EarRight", Vector3(0.225, 1.42, 0.005), Vector3(0.052, 0.085, 0.06), skin)
    _organic_part(root, "Nose", Vector3(0, 1.39, -0.196), Vector3(0.04, 0.065, 0.045), skin_dark)
    _organic_part(root, "EyeLeft", Vector3(-0.078, 1.475, -0.183), Vector3(0.022, 0.016, 0.012), Color("#29221f"))
    _organic_part(root, "EyeRight", Vector3(0.078, 1.475, -0.183), Vector3(0.022, 0.016, 0.012), Color("#29221f"))
    _organic_part(root, "BrowLeft", Vector3(-0.078, 1.51, -0.18), Vector3(0.052, 0.012, 0.016), skin_dark)
    _organic_part(root, "BrowRight", Vector3(0.078, 1.51, -0.18), Vector3(0.052, 0.012, 0.016), skin_dark)
    _organic_part(root, "Mouth", Vector3(0, 1.315, -0.188), Vector3(0.055, 0.012, 0.012), skin_dark)

    # Shoulder pivots and two-segment arms make swimming strokes less rigid.
    var left_pivot := Node3D.new()
    left_pivot.name = "ArmLeft"
    left_pivot.position = Vector3(-0.49, 0.91, 0)
    root.add_child(left_pivot)
    _capsule_part(left_pivot, "UpperArm", 0.125, 0.43, Vector3(-0.015, -0.22, 0), skin)
    var left_elbow := Node3D.new()
    left_elbow.name = "Elbow"
    left_elbow.position = Vector3(-0.015, -0.43, 0)
    left_pivot.add_child(left_elbow)
    _capsule_part(left_elbow, "Forearm", 0.105, 0.38, Vector3(-0.015, -0.19, -0.01), skin_light)
    _organic_part(left_elbow, "Hand", Vector3(-0.015, -0.40, -0.025), Vector3(0.105, 0.13, 0.055), skin)

    var right_pivot := Node3D.new()
    right_pivot.name = "ArmRight"
    right_pivot.position = Vector3(0.49, 0.91, 0)
    root.add_child(right_pivot)
    _capsule_part(right_pivot, "UpperArm", 0.125, 0.43, Vector3(0.015, -0.22, 0), skin)
    var right_elbow := Node3D.new()
    right_elbow.name = "Elbow"
    right_elbow.position = Vector3(0.015, -0.43, 0)
    right_pivot.add_child(right_elbow)
    _capsule_part(right_elbow, "Forearm", 0.105, 0.38, Vector3(0.015, -0.19, -0.01), skin_light)
    _organic_part(right_elbow, "Hand", Vector3(0.015, -0.40, -0.025), Vector3(0.105, 0.13, 0.055), skin)

    # Numbered water-polo cap with ear guards, chin strap and contrast crown.
    var cap_color: Color = Color("#f2f4f5") if is_goalie else trim
    var cap := _cylinder(root, 0.245, 0.15, Vector3(0, 1.665, 0.005), cap_color)
    cap.name = "NumberedWaterPoloCap"
    _organic_part(root, "CapCrown", Vector3(0, 1.735, 0.005), Vector3(0.23, 0.065, 0.19), cap_color.lightened(0.08))
    _organic_part(root, "CapEarLeft", Vector3(-0.245, 1.57, 0), Vector3(0.07, 0.13, 0.105), cap_color)
    _organic_part(root, "CapEarRight", Vector3(0.245, 1.57, 0), Vector3(0.07, 0.13, 0.105), cap_color)
    _box(root, Vector3(0.035, 0.22, 0.025), Vector3(0, 1.31, -0.17), Color("#e8e1d2"))
    var cap_number := Label3D.new()
    cap_number.text = str(number + (10 if is_goalie else 0))
    cap_number.font_size = 48
    cap_number.pixel_size = 0.006
    cap_number.position = Vector3(0, 1.69, -0.245)
    cap_number.billboard = BaseMaterial3D.BILLBOARD_ENABLED
    cap_number.modulate = Color("#132638")
    root.add_child(cap_number)

    if is_goalie:
        _cylinder(root, 0.28, 0.055, Vector3(0, 1.78, 0.005), Color("#f0c43a"))
    if is_controlled:
        var marker := MeshInstance3D.new()
        var ring := TorusMesh.new()
        ring.inner_radius = 0.5
        ring.outer_radius = 0.56
        ring.material = _mat(Color("#f4df58"), 0.3, 0.2)
        marker.name = "ControlMarker"
        marker.mesh = ring
        marker.position.y = 0.05
        marker.rotation.x = PI * 0.5
        root.add_child(marker)

    # Rotate the complete swimmer rig onto the water surface. Local +Y (head)
    # becomes world +Z, while the face (-Z) points upward out of the water.
    var swimmer_visual := Node3D.new()
    swimmer_visual.name = "SwimmerVisual"
    root.add_child(swimmer_visual)
    var visual_children := root.get_children()
    for child in visual_children:
        if child == swimmer_visual or child.name == "ControlMarker":
            continue
        root.remove_child(child)
        swimmer_visual.add_child(child)
    swimmer_visual.rotation.x = -PI * 0.5
    return root

func _capsule_part(parent: Node3D, part_name: String, radius: float, height: float, local_pos: Vector3, color: Color) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    var mesh := CapsuleMesh.new()
    mesh.radius = radius
    mesh.height = height
    mesh.radial_segments = 20
    mesh.rings = 12
    part.mesh = mesh
    part.name = part_name
    part.position = local_pos
    part.material_override = _mat(color, 0.48)
    parent.add_child(part)
    return part

func _organic_part(parent: Node3D, part_name: String, local_pos: Vector3, dimensions: Vector3, color: Color) -> MeshInstance3D:
    var part := MeshInstance3D.new()
    var mesh := SphereMesh.new()
    mesh.radius = 0.5
    mesh.height = 1.0
    mesh.radial_segments = 24
    mesh.rings = 16
    part.mesh = mesh
    part.name = part_name
    part.position = local_pos
    part.scale = dimensions * 2.0
    part.material_override = _mat(color)
    parent.add_child(part)
    return part

func _animate_players() -> void:
    # All characters use the same rig hierarchy: SwimmerVisual contains the body,
    # limbs and head. Horizontal = head-up front crawl; vertical = eggbeater tread.
    for i in range(home_players.size()):
        var player := home_players[i]
        _animate_single_player(player, i, player == controlled_player, true)

    for i in range(away_players.size()):
        var player := away_players[i]
        _animate_single_player(player, i, false, false)

func _animate_single_player(player: Node3D, index: int, is_controlled: bool, is_home: bool) -> void:
    var swimming := is_controlled and move_vector.length() > 0.12
    var carrying := is_controlled and has_ball
    var throwing := carrying and shot_windup
    var visual := player.get_node_or_null("SwimmerVisual") as Node3D
    if visual == null:
        return

    # A player with no forward input treads water upright. On movement the
    # complete swimmer smoothly rolls onto the chest into the horizontal crawl.
    var target_tilt := -1.34 if swimming or not (is_controlled and has_ball) else 0.0
    if is_controlled and not swimming:
        target_tilt = 0.0
    visual.rotation.x = lerp_angle(visual.rotation.x, target_tilt, 7.0 * get_process_delta_time())

    var target_root_y := -0.05 if swimming else -0.72
    player.position.y = lerpf(player.position.y, target_root_y, 5.0 * get_process_delta_time())
    if not is_controlled:
        player.position.y = -0.04 + 0.025 * sin(match_time * 2.0 + float(index))

    var phase := match_time * 7.2 + float(index) * 0.35
    var left_arm := player.get_node_or_null("SwimmerVisual/ArmLeft") as Node3D
    var right_arm := player.get_node_or_null("SwimmerVisual/ArmRight") as Node3D
    var left_elbow := player.get_node_or_null("SwimmerVisual/ArmLeft/Elbow") as Node3D
    var right_elbow := player.get_node_or_null("SwimmerVisual/ArmRight/Elbow") as Node3D
    var left_leg := player.get_node_or_null("SwimmerVisual/LegLeft") as Node3D
    var right_leg := player.get_node_or_null("SwimmerVisual/LegRight") as Node3D

    if swimming:
        # Alternating head-up freestyle: one arm recovers over the surface while
        # the opposite arm catches and pulls underwater; legs flutter continuously.
        if left_arm:
            left_arm.rotation.z = 0.18 + 0.92 * sin(phase)
            left_arm.rotation.x = 0.38 * cos(phase)
        if right_arm:
            right_arm.rotation.z = 0.18 + 0.92 * sin(phase + PI)
            right_arm.rotation.x = 0.38 * cos(phase + PI)
        if left_elbow:
            left_elbow.rotation.z = -0.22 - 0.48 * maxf(0.0, sin(phase + 0.35))
        if right_elbow:
            right_elbow.rotation.z = -0.22 - 0.48 * maxf(0.0, sin(phase + PI + 0.35))
        if left_leg:
            left_leg.rotation.x = 0.36 * sin(phase * 1.7 + PI)
        if right_leg:
            right_leg.rotation.x = 0.36 * sin(phase * 1.7)
        player.rotation.z = 0.035 * sin(phase)
    elif carrying:
        # Vertical eggbeater stance. Left arm balances at the surface; right
        # elbow stays bent and the palm presents the ball above the water.
        if left_arm:
            left_arm.rotation.z = -0.12 + 0.08 * sin(match_time * 2.0)
            left_arm.rotation.x = 0.10 * sin(match_time * 1.8)
        if right_arm:
            right_arm.rotation.z = 1.02 if not throwing else 1.55
            right_arm.rotation.x = -0.10 if not throwing else -0.72
        if left_elbow:
            left_elbow.rotation.z = -0.16
        if right_elbow:
            right_elbow.rotation.z = -0.52 if not throwing else -1.05
        if left_leg:
            left_leg.rotation.x = 0.28 * sin(match_time * 4.0 + float(index))
        if right_leg:
            right_leg.rotation.x = 0.28 * sin(match_time * 4.0 + float(index) + PI)
        player.rotation.z = -0.035 * sin(match_time * 1.6)
    else:
        # Idle players tread water with their heads up and hands sculling.
        if left_arm:
            left_arm.rotation.z = -0.20 + 0.13 * sin(match_time * 2.3 + float(index))
            left_arm.rotation.x = 0.12 * sin(match_time * 2.0 + float(index))
        if right_arm:
            right_arm.rotation.z = 0.20 + 0.13 * sin(match_time * 2.3 + float(index) + PI)
            right_arm.rotation.x = 0.12 * sin(match_time * 2.0 + float(index) + PI)
        if left_elbow:
            left_elbow.rotation.z = -0.14
        if right_elbow:
            right_elbow.rotation.z = -0.14
        if left_leg:
            left_leg.rotation.x = 0.30 * sin(match_time * 3.8 + float(index))
        if right_leg:
            right_leg.rotation.x = 0.30 * sin(match_time * 3.8 + float(index) + PI)
        player.rotation.z = 0.0

    # Face the actual swimming direction. The prone chest-down rig's forward axis
    # is local -Z; when treading water upright, the face also points along local -Z.
    if not is_controlled:
        var previous_pos: Vector3 = player.get_meta("last_facing_position", player.position)
        var travel := player.position - previous_pos
        if travel.length() > 0.015:
            player.rotation.y = lerp_angle(player.rotation.y, atan2(-travel.x, -travel.z), 6.0 * get_process_delta_time())
        else:
            var idle_heading := 0.0 if is_home else PI
            player.rotation.y = lerp_angle(player.rotation.y, idle_heading, 2.5 * get_process_delta_time())
        player.set_meta("last_facing_position", player.position)
    elif not swimming:
        # In the upright ready-to-pass stance the face is local -Z.
        var ready_heading := 0.0 if is_home else PI
        player.rotation.y = lerp_angle(player.rotation.y, ready_heading, 5.0 * get_process_delta_time())

func _build_pass_button() -> void:
    var pass_button := Button.new()
    pass_button_ref = pass_button
    pass_button.name = "PassButton"
    pass_button.text = "PASS"
    pass_button.add_theme_font_size_override("font_size", 15)
    pass_button.custom_minimum_size = Vector2(78, 78)
    pass_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    pass_button.offset_left = -96
    pass_button.offset_top = -190
    pass_button.offset_right = -18
    pass_button.offset_bottom = -112
    _style_round_button(pass_button, Color("#176b83"))
    pass_button.pressed.connect(_pass_ball)
    var layer := get_node_or_null("HUD")
    if layer == null:
        layer = get_child(0)
    layer.add_child(pass_button)

    var shoot_button := Button.new()
    shoot_button_ref = shoot_button
    shoot_button.name = "ShootButton"
    shoot_button.text = "SHOOT"
    shoot_button.add_theme_font_size_override("font_size", 16)
    shoot_button.custom_minimum_size = Vector2(94, 94)
    shoot_button.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    shoot_button.offset_left = -104
    shoot_button.offset_top = -104
    shoot_button.offset_right = -10
    shoot_button.offset_bottom = -10
    _style_round_button(shoot_button, Color("#a83a42"))
    shoot_button.mouse_filter = Control.MOUSE_FILTER_STOP
    shoot_button.gui_input.connect(_on_shoot_button_gui_input)
    layer.add_child(shoot_button)

    sprint_button_ref = Button.new()
    sprint_button_ref.name = "SprintButton"
    sprint_button_ref.text = "SPRINT"
    sprint_button_ref.add_theme_font_size_override("font_size", 13)
    sprint_button_ref.custom_minimum_size = Vector2(78, 78)
    sprint_button_ref.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    sprint_button_ref.offset_left = -96
    sprint_button_ref.offset_top = -282
    sprint_button_ref.offset_right = -18
    sprint_button_ref.offset_bottom = -204
    _style_round_button(sprint_button_ref, Color("#286a4d"))
    sprint_button_ref.button_down.connect(func(): sprint_active = true)
    sprint_button_ref.button_up.connect(func(): sprint_active = false)
    layer.add_child(sprint_button_ref)

    pickup_button_ref = Button.new()
    pickup_button_ref.name = "PickupButton"
    pickup_button_ref.text = "PICK"
    pickup_button_ref.add_theme_font_size_override("font_size", 14)
    pickup_button_ref.custom_minimum_size = Vector2(78, 78)
    pickup_button_ref.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    pickup_button_ref.offset_left = -96
    pickup_button_ref.offset_top = -374
    pickup_button_ref.offset_right = -18
    pickup_button_ref.offset_bottom = -296
    _style_round_button(pickup_button_ref, Color("#8a6a2c"))
    pickup_button_ref.pressed.connect(_try_pick_up_ball)
    layer.add_child(pickup_button_ref)

    _build_virtual_joystick(layer)
    _build_shot_meter(layer)
    _build_extra_action_buttons(layer)

func _build_shot_meter(layer: CanvasLayer) -> void:
    shot_meter_label = Label.new()
    shot_meter_label.name = "ShotTimingLabel"
    shot_meter_label.text = "SHOT TIMING  •  RELEASE ON GREEN"
    shot_meter_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    shot_meter_label.add_theme_font_size_override("font_size", 13)
    shot_meter_label.add_theme_color_override("font_color", Color("#ffffff"))
    shot_meter_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    shot_meter_label.offset_left = -330
    shot_meter_label.offset_top = -126
    shot_meter_label.offset_right = -118
    shot_meter_label.offset_bottom = -104
    layer.add_child(shot_meter_label)

    shot_meter = ProgressBar.new()
    shot_meter.name = "ShotTimingMeter"
    shot_meter.min_value = 0
    shot_meter.max_value = 100
    shot_meter.value = 0
    shot_meter.show_percentage = false
    shot_meter.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    shot_meter.offset_left = -330
    shot_meter.offset_top = -100
    shot_meter.offset_right = -118
    shot_meter.offset_bottom = -82
    var bg := StyleBoxFlat.new()
    bg.bg_color = Color("#7d3139")
    bg.set_corner_radius_all(7)
    shot_meter.add_theme_stylebox_override("background", bg)
    var fill := StyleBoxFlat.new()
    fill.bg_color = Color("#f0d44b")
    fill.set_corner_radius_all(7)
    shot_meter.add_theme_stylebox_override("fill", fill)
    layer.add_child(shot_meter)

func _build_extra_action_buttons(layer: CanvasLayer) -> void:
    switch_button_ref = Button.new()
    switch_button_ref.name = "SwitchButton"
    switch_button_ref.text = "SWITCH"
    switch_button_ref.custom_minimum_size = Vector2(76, 76)
    switch_button_ref.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
    switch_button_ref.offset_left = 22
    switch_button_ref.offset_top = -174
    switch_button_ref.offset_right = 98
    switch_button_ref.offset_bottom = -98
    _style_round_button(switch_button_ref, Color("#426b9b"))
    switch_button_ref.pressed.connect(_switch_player)
    layer.add_child(switch_button_ref)

    block_button_ref = Button.new()
    block_button_ref.name = "BlockButton"
    block_button_ref.text = "BLOCK"
    block_button_ref.custom_minimum_size = Vector2(78, 78)
    block_button_ref.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    block_button_ref.offset_left = -194
    block_button_ref.offset_top = -104
    block_button_ref.offset_right = -116
    block_button_ref.offset_bottom = -26
    _style_round_button(block_button_ref, Color("#3d7291"))
    block_button_ref.button_down.connect(func(): block_active = true)
    block_button_ref.button_up.connect(func(): block_active = false)
    layer.add_child(block_button_ref)

    var difficulty_button := Button.new()
    difficulty_button.name = "DifficultyButton"
    difficulty_button.text = "AI: " + difficulty_names[difficulty]
    difficulty_button.set_anchors_preset(Control.PRESET_TOP_LEFT)
    difficulty_button.offset_left = 24
    difficulty_button.offset_top = 142
    difficulty_button.offset_right = 170
    difficulty_button.offset_bottom = 180
    difficulty_button.pressed.connect(_cycle_difficulty.bind(difficulty_button))
    layer.add_child(difficulty_button)

func _cycle_difficulty(button: Button) -> void:
    difficulty = posmod(difficulty + 1, difficulty_names.size())
    button.text = "AI: " + difficulty_names[difficulty]

func _switch_player() -> void:
    if home_players.is_empty():
        return
    var candidates: Array[Node3D] = []
    for p in home_players:
        if p != home_goalie:
            candidates.append(p)
    var current_index := candidates.find(controlled_player)
    var next_index := (current_index + 1) % candidates.size()
    controlled_player = candidates[next_index]
    if action_label:
        action_label.text = "CONTROL: PLAYER %d" % (home_players.find(controlled_player) + 1)

func _update_match_ai(delta: float) -> void:
    ai_clock += delta
    var ball_pos := match_ball.position if match_ball else Vector3.ZERO
    var home_attacking := has_ball or (ball_in_flight and ball_velocity.z < 0.0)
    var skill := float(difficulty + 1) / 5.0
    for i in range(home_players.size() - 1):
        var p := home_players[i]
        if p == controlled_player:
            continue
        var lane := float(i - 2) * 2.5
        var target := Vector3(lane, 0.0, -5.0 + absf(lane) * 0.35) if home_attacking else Vector3(lane, 0.0, 5.0 + absf(lane) * 0.25)
        if has_ball and p.global_position.distance_to(ball_pos) < 4.0:
            target = Vector3(lane, 0.0, -7.0)
        p.position = p.position.move_toward(target, (1.0 + skill * 1.7) * delta)
    for i in range(away_players.size() - 1):
        var p := away_players[i]
        var lane := float(i - 2) * 2.4
        var target := Vector3(lane, 0.0, -5.5 - absf(lane) * 0.25) if home_attacking else Vector3(lane, 0.0, 6.0 + absf(lane) * 0.3)
        if home_attacking:
            # Compact 3-2 defensive shell between the ball and the goal, tracking passing lanes.
            var defend_line := Vector3(ball_pos.x * 0.45, 0.0, minf(-2.0, ball_pos.z + 3.2))
            var row_offset := -1.1 if i < 3 else 1.15
            target = Vector3(lerpf(lane, defend_line.x, 0.62), 0.0, defend_line.z + row_offset + absf(lane) * 0.10)
        else:
            # Spread into a five-player perimeter, then drive a centre forward toward the 2 m line.
            target = Vector3(lane, 0.0, minf(11.5, ball_pos.z + 1.8))
            if i == 2:
                target = Vector3(lerpf(ball_pos.x, 0.0, 0.45), 0.0, minf(11.8, ball_pos.z + 4.0))
        var ai_speed := 0.75 + skill * 2.5
        p.position = p.position.move_toward(target, ai_speed * delta)
        if p.position.distance_to(ball_pos) < (1.2 + skill * 0.8) and not home_attacking and not ball_in_flight:
            if randf() < (0.04 + skill * 0.08) * delta:
                has_ball = false
                ball_in_flight = true
                match_ball.position = p.position + Vector3(0.5, 1.1, -0.2)
                ball_velocity = Vector3(0.0, 2.0, 9.0)
    if block_active and match_ball and ball_in_flight and ball_velocity.z < 0.0:
        if controlled_player and controlled_player.position.distance_to(match_ball.position) < 2.2 and match_ball.position.y < 2.6:
            var block_side := signf(match_ball.position.x - controlled_player.position.x)
            ball_velocity = Vector3(block_side * 3.8, 2.5, 5.5)
            ball_in_flight = true
            if action_label:
                action_label.text = "BLOCKED!"

func _on_shoot_button_gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            shoot_button_tracking = true
            perfect_shot = false
            shoot_button_start = event.position
            get_viewport().set_input_as_handled()
        elif shoot_button_tracking:
            shoot_button_tracking = false
            perfect_shot = shot_meter_phase >= 0.72 and shot_meter_phase <= 0.84
            _emit_shot_from_swipe(event.position - shoot_button_start)
            get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            shoot_button_tracking = true
            perfect_shot = false
            shoot_button_start = event.position
            get_viewport().set_input_as_handled()
        elif shoot_button_tracking:
            shoot_button_tracking = false
            perfect_shot = shot_meter_phase >= 0.72 and shot_meter_phase <= 0.84
            _emit_shot_from_swipe(event.position - shoot_button_start)
            get_viewport().set_input_as_handled()

func _emit_shot_from_swipe(swipe: Vector2) -> void:
    if swipe.length() < 45.0:
        _on_shot_requested("normal")
    elif absf(swipe.x) > absf(swipe.y):
        _on_shot_requested("back_shot" if swipe.x > 0.0 else "feint")
    else:
        _on_shot_requested("lob" if swipe.y < 0.0 else "water_skip")

func _pass_ball() -> void:
    if not has_ball or not controlled_player or not match_ball:
        return
    var target: Node3D = null
    var best_distance := INF
    for player in home_players:
        if player == controlled_player or player == home_goalie:
            continue
        var distance := controlled_player.position.distance_to(player.position)
        if distance < best_distance:
            best_distance = distance
            target = player
    if target == null:
        return
    has_ball = false
    ball_in_flight = true
    pass_target = target
    match_ball.global_position = controlled_player.to_global(Vector3(0.64, 1.12, -0.24))
    var direction := (target.position + Vector3(0, 0.55, 0) - match_ball.position).normalized()
    ball_velocity = direction * 11.0
    ball_velocity.y += 2.0
    if action_label:
        action_label.text = "PASS"

func _try_pick_up_ball() -> void:
    if has_ball or ball_in_flight or match_ball == null or controlled_player == null:
        return
    var player_flat := Vector2(controlled_player.position.x, controlled_player.position.z)
    var ball_flat := Vector2(match_ball.position.x, match_ball.position.z)
    if player_flat.distance_to(ball_flat) <= 1.45 and match_ball.position.y <= 0.75:
        has_ball = true
        controlled_player.position.y = 0.0
        if action_label:
            action_label.text = "BALL CONTROL"

func _build_ball() -> void:
    match_ball = MeshInstance3D.new()
    match_ball.name = "WaterPoloBall"
    var sphere := SphereMesh.new()
    sphere.radius = 0.25
    sphere.height = 0.50
    sphere.radial_segments = 24
    sphere.rings = 12
    var ball_material := _mat(Color("#f5a623"), 0.28)
    ball_material.emission_enabled = true
    ball_material.emission = Color("#8a3c08")
    sphere.material = ball_material
    match_ball.mesh = sphere
    match_ball.position = Vector3(-0.48, 0.55, 6.88)
    add_child(match_ball)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    layer.name = "HUD"
    add_child(layer)
    status_label = Label.new()
    status_label.position = Vector2(24, 18)
    status_label.add_theme_font_size_override("font_size", 25)
    status_label.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(status_label)

    var hint := Label.new()
    hint.text = "OLYMPIC AQUATICS ARENA   •   BROADCAST CAMERA"
    hint.position = Vector2(24, 62)
    hint.add_theme_font_size_override("font_size", 15)
    hint.add_theme_color_override("font_color", Color("#bdefff"))
    layer.add_child(hint)

    action_label = Label.new()
    action_label.position = Vector2(24, 88)
    action_label.add_theme_font_size_override("font_size", 18)
    action_label.add_theme_color_override("font_color", Color("#ffe28a"))
    layer.add_child(action_label)


func _touch_over_control(screen_position: Vector2) -> bool:
    for control in [pass_button_ref, shoot_button_ref, sprint_button_ref, pickup_button_ref, switch_button_ref, block_button_ref]:
        if control and control.is_visible_in_tree() and control.get_global_rect().has_point(screen_position):
            return true
    if settings_panel and settings_panel.visible and settings_panel.get_global_rect().has_point(screen_position):
        return true
    return false

func _build_virtual_joystick(layer: CanvasLayer) -> void:
    joystick_base = Panel.new()
    joystick_base.name = "VirtualJoystickBase"
    joystick_base.visible = false
    joystick_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var base_style := StyleBoxFlat.new()
    base_style.bg_color = Color(0.75, 0.88, 0.96, 0.22)
    base_style.border_color = Color(0.85, 0.95, 1.0, 0.65)
    base_style.set_border_width_all(2)
    base_style.set_corner_radius_all(64)
    joystick_base.add_theme_stylebox_override("panel", base_style)
    joystick_base.size = Vector2(132, 132)
    layer.add_child(joystick_base)

    joystick_knob = Panel.new()
    joystick_knob.name = "VirtualJoystickKnob"
    joystick_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
    var knob_style := StyleBoxFlat.new()
    knob_style.bg_color = Color(0.88, 0.96, 1.0, 0.78)
    knob_style.set_corner_radius_all(40)
    joystick_knob.add_theme_stylebox_override("panel", knob_style)
    joystick_knob.size = Vector2(58, 58)
    layer.add_child(joystick_knob)
    joystick_knob.visible = false

func _show_joystick(screen_position: Vector2) -> void:
    if joystick_base == null or joystick_knob == null:
        return
    joystick_base.position = screen_position - joystick_base.size * 0.5
    joystick_knob.position = screen_position - joystick_knob.size * 0.5
    joystick_base.visible = true
    joystick_knob.visible = true

func _update_joystick_knob() -> void:
    if joystick_knob == null:
        return
    joystick_knob.position = move_origin + move_vector * 48.0 - joystick_knob.size * 0.5

func _hide_joystick() -> void:
    if joystick_base:
        joystick_base.visible = false
    if joystick_knob:
        joystick_knob.visible = false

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

func _set_control_scale(value: float) -> void:
    control_scale = value
    if pass_button_ref:
        pass_button_ref.scale = Vector2.ONE * value
    if shoot_button_ref:
        shoot_button_ref.scale = Vector2.ONE * value
    if sprint_button_ref:
        sprint_button_ref.scale = Vector2.ONE * value
    if pickup_button_ref:
        pickup_button_ref.scale = Vector2.ONE * value

func _set_control_opacity(value: float) -> void:
    control_opacity = value
    for control in [pass_button_ref, shoot_button_ref, sprint_button_ref, pickup_button_ref]:
        if control:
            control.modulate.a = value

func _on_shot_requested(shot_type: String) -> void:
    if not match_ball or shot_windup:
        return
    if not has_ball:
        if action_label:
            action_label.text = "NO BALL — WIN POSSESSION"
        return
    # Hold the ball high and show a readable throwing wind-up before release.
    shot_windup = true
    shot_windup_timer = 0.24
    queued_shot_type = shot_type
    if action_label:
        action_label.text = "WIND-UP: " + shot_type.to_upper()

func _release_queued_shot() -> void:
    var shot_type := queued_shot_type
    if not has_ball or not controlled_player or not match_ball:
        return
    has_ball = false
    pass_target = null
    ball_in_flight = true
    match_ball.global_position = controlled_player.to_global(Vector3(0.64, 1.12, -0.24))
    var shot_height := 2.4
    var shot_speed := 13.0
    if perfect_shot:
        shot_speed = 17.0
        shot_height = 2.0
        if action_label:
            action_label.text = "PERFECT RELEASE! POST-GOAL"
    match shot_type:
        "lob":
            shot_height = 5.5
            shot_speed = 10.0
        "water_skip":
            shot_height = 1.2
            shot_speed = 15.0
        "back_shot":
            shot_height = 3.2
            shot_speed = 9.0
        "feint":
            shot_height = 1.8
            shot_speed = 7.0
    var lateral := 0.0
    if shot_type == "back_shot":
        lateral = -4.0
    elif shot_type == "feint":
        lateral = 3.0
    # Aim toward the goal mouth, with small deliberate variation on non-perfect releases.
    var shot_origin := match_ball.position
    var aim_x := randf_range(-0.65, 0.65) if not perfect_shot else randf_range(-0.12, 0.12)
    var aim := (Vector3(aim_x, 1.0, -14.7) - shot_origin).normalized()
    ball_velocity = Vector3(aim.x * shot_speed + lateral, shot_height, aim.z * shot_speed)
