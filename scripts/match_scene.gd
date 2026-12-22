extends Node3D

const SwipeShotControllerScript = preload("res://scripts/swipe_shot_controller.gd")

var elapsed := 0.0
var score_home := 0
var score_away := 0
var status_label: Label
var action_label: Label
var swipe_controller
var controlled_player: MeshInstance3D
var move_touch_active := false
var move_touch_index := -1
var move_origin := Vector2.ZERO
var move_vector := Vector2.ZERO
var move_speed := 4.0

func _ready() -> void:
    _build_prototype_pool()
    _build_hud()
    swipe_controller = SwipeShotControllerScript.new()
    add_child(swipe_controller)
    swipe_controller.shot_requested.connect(_on_shot_requested)

func _process(delta: float) -> void:
    elapsed += delta
    if status_label:
        status_label.text = "WPL 3D   |   %02d:%02d   |   %d  —  %d" % [
            int(elapsed) / 60, int(elapsed) % 60, score_home, score_away
        ]
    if controlled_player and move_vector.length() > 0.05:
        controlled_player.position.x += move_vector.x * move_speed * delta
        controlled_player.position.z += move_vector.y * move_speed * delta
        controlled_player.position.x = clampf(controlled_player.position.x, -9.0, 9.0)
        controlled_player.position.z = clampf(controlled_player.position.z, -4.7, 4.7)

func _input(event: InputEvent) -> void:
    var screen_width := get_viewport().get_visible_rect().size.x
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x < screen_width * 0.5:
            move_touch_active = true
            move_touch_index = event.index
            move_origin = event.position
            move_vector = Vector2.ZERO
            get_viewport().set_input_as_handled()
        elif not event.pressed and move_touch_active and event.index == move_touch_index:
            move_touch_active = false
            move_touch_index = -1
            move_vector = Vector2.ZERO
            get_viewport().set_input_as_handled()
    elif event is InputEventScreenDrag and move_touch_active and event.index == move_touch_index:
        move_vector = ((event.position - move_origin) / 85.0).limit_length(1.0)
        get_viewport().set_input_as_handled()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and event.position.x < screen_width * 0.5:
            move_touch_active = true
            move_origin = event.position
            move_vector = Vector2.ZERO
            get_viewport().set_input_as_handled()
        elif not event.pressed and move_touch_active:
            move_touch_active = false
            move_vector = Vector2.ZERO
            get_viewport().set_input_as_handled()
    elif event is InputEventMouseMotion and move_touch_active and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
        move_vector = ((event.position - move_origin) / 85.0).limit_length(1.0)
        get_viewport().set_input_as_handled()

func _build_prototype_pool() -> void:
    var water := MeshInstance3D.new()
    var plane := PlaneMesh.new()
    plane.size = Vector2(22, 12)
    var mat := StandardMaterial3D.new()
    mat.albedo_color = Color("#087eaa")
    mat.roughness = 0.22
    mat.metallic = 0.12
    plane.material = mat
    water.mesh = plane
    water.position.y = -0.5
    add_child(water)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-55, -25, 0)
    sun.light_energy = 1.5
    add_child(sun)

    var camera := Camera3D.new()
    camera.position = Vector3(0, 10, 13)
    camera.rotation_degrees = Vector3(-32, 0, 0)
    camera.current = true
    add_child(camera)

    _make_goal(Vector3(0, 0, -5.2))
    _make_goal(Vector3(0, 0, 5.2))
    _make_player(Vector3(-3, 0, 1.5), Color("#e7e9ed"), true)
    _make_player(Vector3(3, 0, -1.5), Color("#e84d42"), false)

func _make_goal(pos: Vector3) -> void:
    var goal := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(2.4, 1.1, 0.12)
    box.material = StandardMaterial3D.new()
    box.material.albedo_color = Color("#f4f4f4")
    goal.mesh = box
    goal.position = pos + Vector3(0, 0.6, 0)
    add_child(goal)

func _make_player(pos: Vector3, color: Color, is_controlled: bool) -> void:
    var player := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.42
    sphere.height = 0.84
    sphere.material = StandardMaterial3D.new()
    sphere.material.albedo_color = color
    player.mesh = sphere
    player.position = pos + Vector3(0, 0.35, 0)
    add_child(player)
    if is_controlled:
        controlled_player = player

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    status_label = Label.new()
    status_label.position = Vector2(24, 18)
    status_label.add_theme_font_size_override("font_size", 26)
    status_label.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(status_label)

    var hint := Label.new()
    hint.text = "MOVE: DRAG LEFT HALF     SHOOT: TAP / SWIPE RIGHT HALF"
    hint.position = Vector2(24, 64)
    hint.add_theme_font_size_override("font_size", 15)
    hint.add_theme_color_override("font_color", Color("#bdefff"))
    layer.add_child(hint)

    action_label = Label.new()
    action_label.position = Vector2(24, 92)
    action_label.add_theme_font_size_override("font_size", 18)
    action_label.add_theme_color_override("font_color", Color("#ffe28a"))
    layer.add_child(action_label)

func _on_shot_requested(shot_type: String) -> void:
    if action_label:
        action_label.text = "SHOT: " + shot_type.to_upper()
