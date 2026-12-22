extends Control

const TEAMS = preload("res://scripts/team_database.gd")

var selected_team := 0
var selected_mode := "QUICK MATCH"
var mode_label: Label
var team_label: Label

func _ready() -> void:
    _build_ui()

func _build_ui() -> void:
    var bg := ColorRect.new()
    bg.color = Color("#06283d")
    bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    add_child(bg)

    var column := VBoxContainer.new()
    column.name = "MenuColumn"
    column.anchor_left = 0.08
    column.anchor_top = 0.07
    column.anchor_right = 0.92
    column.anchor_bottom = 0.93
    column.add_theme_constant_override("separation", 10)
    add_child(column)

    var title := Label.new()
    title.text = "WATER POLO\nLEGACY 3D"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 44)
    title.add_theme_color_override("font_color", Color("#e8f7ff"))
    column.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "NATIONAL TEAMS  •  MOBILE WATER POLO"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 15)
    subtitle.add_theme_color_override("font_color", Color("#62d7e8"))
    column.add_child(subtitle)

    team_label = Label.new()
    team_label.name = "TeamLabel"
    team_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    team_label.add_theme_font_size_override("font_size", 23)
    column.add_child(team_label)

    var team_row := HBoxContainer.new()
    var previous := Button.new()
    previous.text = "◀ PREVIOUS"
    previous.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    previous.pressed.connect(func(): _change_team(-1))
    team_row.add_child(previous)
    var next := Button.new()
    next.text = "NEXT ▶"
    next.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    next.pressed.connect(func(): _change_team(1))
    team_row.add_child(next)
    column.add_child(team_row)

    var modes_title := Label.new()
    modes_title.text = "GAME MODES"
    modes_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    modes_title.add_theme_font_size_override("font_size", 17)
    modes_title.add_theme_color_override("font_color", Color("#9bdbe9"))
    column.add_child(modes_title)

    var modes := [
        ["QUICK MATCH", "QUICK MATCH"],
        ["TRAINING", "TRAINING"],
        ["PENALTY SHOOTOUT", "PENALTIES"],
        ["CAREER", "CAREER"],
        ["WORLD CHAMPIONSHIP", "CHAMPIONSHIP"]
    ]
    for entry in modes:
        var mode_button := Button.new()
        mode_button.text = entry[0]
        mode_button.custom_minimum_size.y = 42
        mode_button.pressed.connect(func(): _select_mode(entry[1]))
        column.add_child(mode_button)

    mode_label = Label.new()
    mode_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    mode_label.add_theme_color_override("font_color", Color("#ffe28a"))
    column.add_child(mode_label)

    var start := Button.new()
    start.text = "START"
    start.custom_minimum_size.y = 58
    start.add_theme_font_size_override("font_size", 23)
    start.pressed.connect(_start_match)
    column.add_child(start)
    _select_mode("QUICK MATCH")
    _refresh_team()

func _select_mode(mode: String) -> void:
    selected_mode = mode
    if mode_label:
        mode_label.text = "SELECTED: " + mode

func _change_team(delta: int) -> void:
    selected_team = posmod(selected_team + delta, TEAMS.TEAMS.size())
    _refresh_team()

func _refresh_team() -> void:
    if team_label:
        var team: Dictionary = TEAMS.TEAMS[selected_team]
        team_label.text = "%s  •  RATING %d" % [team.name, team.rating]

func _start_match() -> void:
    var scene_path := "res://scenes/Match.tscn"
    if not ResourceLoader.exists(scene_path):
        _show_start_error("MATCH SCENE NOT FOUND")
        return
    var packed_scene := load(scene_path) as PackedScene
    if packed_scene == null:
        _show_start_error("MATCH SCENE FAILED TO LOAD")
        return
    var selected: Dictionary = TEAMS.TEAMS[selected_team]
    get_tree().set_meta("selected_team_name", selected.name)
    get_tree().set_meta("wpl_mode", selected_mode)
    var error := get_tree().change_scene_to_packed(packed_scene)
    if error != OK:
        _show_start_error("START FAILED: " + str(error))

func _show_start_error(message: String) -> void:
    var error_label := find_child("StartError", true, false) as Label
    if error_label == null:
        error_label = Label.new()
        error_label.name = "StartError"
        error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        error_label.add_theme_color_override("font_color", Color("#ff7777"))
        var column := find_child("MenuColumn", true, false) as VBoxContainer
        if column:
            column.add_child(error_label)
    if error_label:
        error_label.text = message
