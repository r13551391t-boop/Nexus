extends Camera3D

@export var target: Node3D
@export var height := 5.0
@export var distance := 7.0

func _process(_delta):
    if target == null:
        return

    global_position = target.global_position + Vector3(0, height, distance)
    look_at(target.global_position, Vector3.UP)
