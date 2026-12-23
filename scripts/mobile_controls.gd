extends CanvasLayer

var move_direction := Vector2.ZERO

func _input(event):
    if event is InputEventScreenTouch:
        move_direction = Vector2.ZERO

    elif event is InputEventScreenDrag:
        move_direction = event.relative.normalized()

func get_movement() -> Vector2:
    return move_direction.limit_length(1.0)
