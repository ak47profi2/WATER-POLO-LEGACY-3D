extends Control

const TEAMS = preload("res://scripts/team_database.gd")

var selected_team := 0

func _ready() -> void:
    _build_ui()

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#06283d")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var column := VBoxContainer.new()
    column.anchor_left = 0.12
    column.anchor_top = 0.12
    column.anchor_right = 0.88
    column.anchor_bottom = 0.88
    column.add_theme_constant_override("separation", 18)
    add_child(column)

    var title := Label.new()
    title.text = "WATER POLO\nLEGACY 3D"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 48)
    title.add_theme_color_override("font_color", Color("#e8f7ff"))
    column.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "NATIONAL TEAMS • MOBILE WATER POLO"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 16)
    subtitle.add_theme_color_override("font_color", Color("#62d7e8"))
    column.add_child(subtitle)

    var team_label := Label.new()
    team_label.name = "TeamLabel"
    team_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    team_label.add_theme_font_size_override("font_size", 24)
    column.add_child(team_label)

    var previous := Button.new()
    previous.text = "◀  PREVIOUS TEAM"
    previous.pressed.connect(func(): _change_team(-1))
    column.add_child(previous)

    var next := Button.new()
    next.text = "NEXT TEAM  ▶"
    next.pressed.connect(func(): _change_team(1))
    column.add_child(next)

    var start := Button.new()
    start.text = "START MATCH"
    start.custom_minimum_size.y = 64
    start.add_theme_font_size_override("font_size", 24)
    start.pressed.connect(_start_match)
    column.add_child(start)
    _refresh_team()

func _change_team(delta: int) -> void:
    selected_team = posmod(selected_team + delta, TEAMS.TEAMS.size())
    _refresh_team()

func _refresh_team() -> void:
    var label := get_node_or_null("VBoxContainer/TeamLabel")
    if label == null:
        label = find_child("TeamLabel", true, false)
    if label:
        var team: Dictionary = TEAMS.TEAMS[selected_team]
        label.text = "%s   •   RATING %d" % [team.name, team.rating]

func _start_match() -> void:
    get_tree().change_scene_to_file("res://scenes/Match.tscn")
