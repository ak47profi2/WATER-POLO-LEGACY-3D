extends Node3D

const SwipeShotControllerScript = preload("res://scripts/swipe_shot_controller.gd")

var elapsed := 0.0
var score_home := 0
var score_away := 0
var status_label: Label
var swipe_controller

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
    _make_player(Vector3(-3, 0, 1.5), Color("#e7e9ed"))
    _make_player(Vector3(3, 0, -1.5), Color("#e84d42"))

func _make_goal(pos: Vector3) -> void:
    var goal := MeshInstance3D.new()
    var box := BoxMesh.new()
    box.size = Vector3(2.4, 1.1, 0.12)
    box.material = StandardMaterial3D.new()
    box.material.albedo_color = Color("#f4f4f4")
    goal.mesh = box
    goal.position = pos + Vector3(0, 0.6, 0)
    add_child(goal)

func _make_player(pos: Vector3, color: Color) -> void:
    var player := MeshInstance3D.new()
    var sphere := SphereMesh.new()
    sphere.radius = 0.42
    sphere.height = 0.84
    sphere.material = StandardMaterial3D.new()
    sphere.material.albedo_color = color
    player.mesh = sphere
    player.position = pos + Vector3(0, 0.35, 0)
    add_child(player)

func _build_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)
    status_label = Label.new()
    status_label.position = Vector2(24, 18)
    status_label.add_theme_font_size_override("font_size", 26)
    status_label.add_theme_color_override("font_color", Color.WHITE)
    layer.add_child(status_label)

    var hint := Label.new()
    hint.text = "SHOT: TAP   |   SWIPE ↑ LOB   ↓ SKIP   ← FEINT   → BACKSHOT"
    hint.position = Vector2(24, 64)
    hint.add_theme_font_size_override("font_size", 15)
    hint.add_theme_color_override("font_color", Color("#bdefff"))
    layer.add_child(hint)

func _on_shot_requested(shot_type: String) -> void:
    if status_label:
        status_label.text = "SHOT: " + shot_type.to_upper()
