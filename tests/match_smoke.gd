extends SceneTree

func _initialize() -> void:
    call_deferred("_run_match_smoke_test")

func _run_match_smoke_test() -> void:
    var packed := load("res://scenes/Match.tscn") as PackedScene
    if packed == null:
        push_error("SMOKE TEST FAILED: Match.tscn could not be loaded")
        quit(1)
        return

    var match_root := packed.instantiate()
    root.add_child(match_root)
    await process_frame
    await process_frame

    var camera := match_root.get_node_or_null("BroadcastCamera") as Camera3D
    if camera == null or not camera.current:
        push_error("SMOKE TEST FAILED: broadcast camera is missing or not current")
        quit(1)
        return

    if match_root.get("status_label") == null:
        push_error("SMOKE TEST FAILED: match HUD was not created")
        quit(1)
        return

    var pass_button := match_root.get_node_or_null("HUD/PassButton") as Button
    if pass_button == null:
        push_error("SMOKE TEST FAILED: pass button is missing")
        quit(1)
        return

    var shoot_button := match_root.get_node_or_null("HUD/ShootButton") as Button
    if shoot_button == null:
        push_error("SMOKE TEST FAILED: dedicated shoot button is missing")
        quit(1)
        return

    var settings := match_root.get_node_or_null("HUD/SettingsPanel") as PanelContainer
    var camera_button := match_root.get_node_or_null("HUD/SettingsPanel/VBoxContainer/CameraModeButton") as Button
    if settings == null or camera_button == null:
        push_error("SMOKE TEST FAILED: settings panel or camera mode control is missing")
        quit(1)
        return
    match_root.call("_set_camera_mode", 1)
    if int(match_root.get("camera_mode")) != 1:
        push_error("SMOKE TEST FAILED: player camera mode did not activate")
        quit(1)
        return

    var ball := match_root.get_node_or_null("WaterPoloBall") as MeshInstance3D
    if ball == null or ball.mesh == null:
        push_error("SMOKE TEST FAILED: water polo ball is missing")
        quit(1)
        return

    match_root.set("has_ball", false)
    match_root.set("ball_in_flight", false)
    var player := match_root.get("controlled_player") as Node3D
    ball.position = player.position + Vector3(0.5, 0.3, 0.0)
    match_root.call("_try_pick_up_ball")
    if not bool(match_root.get("has_ball")):
        push_error("SMOKE TEST FAILED: player could not pick up a loose ball")
        quit(1)
        return

    var meshes := match_root.find_children("*", "MeshInstance3D", true, false)
    if meshes.size() < 10:
        push_error("SMOKE TEST FAILED: arena/player meshes were not created")
        quit(1)
        return

    print("MATCH SMOKE TEST PASSED: broadcast and player cameras, settings panel, pass/shoot controls, loose-ball pickup, player models and pool created")
    quit(0)
