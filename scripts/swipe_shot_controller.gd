class_name SwipeShotController
extends Node

signal shot_requested(shot_type: String)

@export var swipe_threshold := 55.0
var touch_start := Vector2.ZERO
var tracking := false

func _unhandled_input(event: InputEvent) -> void:
    var screen_width := get_viewport().get_visible_rect().size.x
    if event is InputEventScreenTouch:
        if event.pressed and event.position.x >= screen_width * 0.5:
            touch_start = event.position
            tracking = true
        elif not event.pressed and tracking:
            _finish_swipe(event.position)
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed and event.position.x >= screen_width * 0.5:
            touch_start = event.position
            tracking = true
        elif not event.pressed and tracking:
            _finish_swipe(event.position)

func _finish_swipe(end_pos: Vector2) -> void:
    tracking = false
    var delta := end_pos - touch_start
    if delta.length() < swipe_threshold:
        shot_requested.emit("normal")
        return
    if abs(delta.x) > abs(delta.y):
        shot_requested.emit("back_shot" if delta.x > 0 else "feint")
    else:
        shot_requested.emit("lob" if delta.y < 0 else "water_skip")
