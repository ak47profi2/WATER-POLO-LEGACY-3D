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

    var ball := match_root.get_node_or_null("WaterPoloBall") as MeshInstance3D
    if ball == null or ball.mesh == null:
        push_error("SMOKE TEST FAILED: water polo ball is missing")
        quit(1)
        return

    var meshes := match_root.find_children("*", "MeshInstance3D", true, false)
    if meshes.size() < 10:
        push_error("SMOKE TEST FAILED: arena/player meshes were not created")
        quit(1)
        return

    print("MATCH SMOKE TEST PASSED: closer sideline camera, HUD, pass and swipe-shoot controls, arena meshes and water polo ball created")
    quit(0)
