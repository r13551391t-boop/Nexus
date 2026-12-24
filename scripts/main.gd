extends Node3D

# =========================================
# NEXUS - ALPHA 0.1
# Realistic Third-Person Foundation
# =========================================

const PLAYER_SPEED := 7.0
const SPRINT_SPEED := 11.0
const JUMP_SPEED := 7.0
const GRAVITY := 20.0
const WORLD_SIZE := 200.0
const TOTAL_CRYSTALS := 8

var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var mission_label: Label
var collected := 0
var game_finished := false
var sprinting := false

var rng := RandomNumberGenerator.new()

# =========================================
# START
# =========================================

func _ready() -> void:
    rng.randomize()
    setup_input()
    create_environment()
    create_world()
    create_player()
    create_camera()
    create_crystals()
    create_hud()
    update_hud()


# =========================================
# INPUT
# =========================================

func setup_input() -> void:
    var actions := [
        "move_left",
        "move_right",
        "move_forward",
        "move_back",
        "jump",
        "sprint"
    ]

    for action in actions:
        if not InputMap.has_action(action):
            InputMap.add_action(action)

    add_key("move_forward", KEY_W)
    add_key("move_back", KEY_S)
    add_key("move_left", KEY_A)
    add_key("move_right", KEY_D)
    add_key("jump", KEY_SPACE)
    add_key("sprint", KEY_SHIFT)

    add_key("move_forward", KEY_UP)
    add_key("move_back", KEY_DOWN)
    add_key("move_left", KEY_LEFT)
    add_key("move_right", KEY_RIGHT)


func add_key(action: String, key: Key) -> void:
    var event := InputEventKey.new()
    event.physical_keycode = key
    InputMap.action_add_event(action, event)


# =========================================
# ENVIRONMENT
# =========================================

func create_environment() -> void:
    var world := WorldEnvironment.new()
    var environment := Environment.new()

    environment.background_mode = Environment.BG_SKY

    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()

    sky_material.sky_top_color = Color(0.12, 0.25, 0.42)
    sky_material.sky_horizon_color = Color(0.65, 0.76, 0.86)
    sky_material.ground_bottom_color = Color(0.12, 0.15, 0.12)
    sky_material.ground_horizon_color = Color(0.55, 0.61, 0.56)

    sky.sky_material = sky_material
    environment.background_sky = sky

    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.55, 0.62, 0.72)
    environment.ambient_light_energy = 0.65

    environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC

    environment.fog_enabled = true
    environment.fog_light_color = Color(0.58, 0.68, 0.76)
    environment.fog_density = 0.0015

    world.environment = environment
    add_child(world)

    var sun := DirectionalLight3D.new()
    sun.name = "Sun"
    sun.rotation_degrees = Vector3(-48, -35, 0)
    sun.light_energy = 1.25
    sun.shadow_enabled = true
    sun.directional_shadow_max_distance = 120.0
    add_child(sun)


# =========================================
# MATERIAL HELPER
# =========================================

func make_material(
    color: Color,
    roughness_value: float = 0.9
) -> StandardMaterial3D:
    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness_value
    return material


# =========================================
# WORLD
# =========================================

func create_world() -> void:
    var ground := StaticBody3D.new()
    ground.name = "Ground"
    add_child(ground)

    var ground_mesh := MeshInstance3D.new()
    var plane := BoxMesh.new()

    plane.size = Vector3(WORLD_SIZE, 1.0, WORLD_SIZE)
    ground_mesh.mesh = plane
    ground_mesh.position.y = -0.5
    ground_mesh.material_override = make_material(
        Color(0.18, 0.28, 0.16)
    )
    ground.add_child(ground_mesh)

    var ground_collision := CollisionShape3D.new()
    var ground_shape := BoxShape3D.new()
    ground_shape.size = Vector3(WORLD_SIZE, 1.0, WORLD_SIZE)
    ground_collision.shape = ground_shape
    ground_collision.position.y = -0.5
    ground.add_child(ground_collision)

    create_trees()
    create_rocks()


# =========================================
# TREES
# =========================================

func create_trees() -> void:
    for i in range(55):
        var tree := Node3D.new()

        var x := rng.randf_range(-85.0, 85.0)
        var z := rng.randf_range(-85.0, 85.0)

        if Vector2(x, z).length() < 13.0:
            continue

        tree.position = Vector3(x, 0, z)
        add_child(tree)

        var trunk := MeshInstance3D.new()
        var trunk_mesh := CylinderMesh.new()

        trunk_mesh.top_radius = 0.18
        trunk_mesh.bottom_radius = 0.32
        trunk_mesh.height = 3.0

        trunk.mesh = trunk_mesh
        trunk.position.y = 1.5
        trunk.material_override = make_material(
            Color(0.25, 0.13, 0.07)
        )
        tree.add_child(trunk)

        var leaves := MeshInstance3D.new()
        var leaves_mesh := SphereMesh.new()

        leaves_mesh.radius = rng.randf_range(1.1, 1.6)
        leaves_mesh.height = rng.randf_range(2.2, 3.2)

        leaves.mesh = leaves_mesh
        leaves.position.y = 3.4
        leaves.material_override = make_material(
            Color(0.07, rng.randf_range(0.22, 0.34), 0.09)
        )
        tree.add_child(leaves)


# =========================================
# ROCKS
# =========================================

func create_rocks() -> void:
    for i in range(45):
        var rock := MeshInstance3D.new()
        var mesh := SphereMesh.new()

        var scale_value := rng.randf_range(0.5, 1.5)

        mesh.radius = scale_value
        mesh.height = scale_value * 1.4

        rock.mesh = mesh
        rock.position = Vector3(
            rng.randf_range(-90.0, 90.0),
            scale_value * 0.35,
            rng.randf_range(-90.0, 90.0)
        )

        rock.scale = Vector3(
            rng.randf_range(0.8, 1.4),
            rng.randf_range(0.6, 1.0),
            rng.randf_range(0.8, 1.3)
        )

        rock.material_override = make_material(
            Color(0.30, 0.32, 0.34)
        )

        add_child(rock)


# =========================================
# PLAYER
# =========================================

func create_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0, 1.2, 0)

    add_child(player)

    var body := MeshInstance3D.new()
    var capsule := CapsuleMesh.new()

    capsule.radius = 0.45
    capsule.height = 1.8

    body.mesh = capsule
    body.material_override = make_material(
        Color(0.12, 0.28, 0.48),
        0.55
    )

    player.add_child(body)

    var collision := CollisionShape3D.new()
    var shape := CapsuleShape3D.new()

    shape.radius = 0.45
    shape.height = 1.8

    collision.shape = shape
    player.add_child(collision)


# =========================================
# CAMERA
# =========================================

func create_camera() -> void:
    camera = Camera3D.new()
    camera.name = "ThirdPersonCamera"
    camera.current = true
    camera.fov = 75.0
    camera.position = Vector3(0, 5, 8)

    add_child(camera)
    update_camera(1.0)


func update_camera(weight: float) -> void:
    if player == null or camera == null:
        return

    var target := player.global_position + Vector3(0, 1.1, 0)
    var desired := player.global_position + Vector3(0, 5.0, 8.0)

    camera.global_position = camera.global_position.lerp(
        desired,
        weight
    )

    camera.look_at(target, Vector3.UP)


func _process(delta: float) -> void:
    if player == null or camera == null:
        return

    update_camera(min(delta * 5.0, 1.0))


# =========================================
# PLAYER MOVEMENT
# =========================================

func _physics_process(delta: float) -> void:
    if player == null or game_finished:
        return

    if not player.is_on_floor():
        player.velocity.y -= GRAVITY * delta
        var input_dir := Input.get_vector(
        "move_left",
        "move_right",
        "move_forward",
        "move_back"
    )

    var forward := -camera.global_transform.basis.z
    var right := camera.global_transform.basis.x

    forward.y = 0
    right.y = 0

    forward = forward.normalized()
    right = right.normalized()

    var direction := (
        right * input_dir.x
        - forward * input_dir.y
    ).normalized()

    var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else PLAYER_SPEED

    if direction.length() > 0.1:
        player.velocity.x = direction.x * speed
        player.velocity.z = direction.z * speed

        player.rotation.y = lerp_angle(
            player.rotation.y,
            atan2(-direction.x, -direction.z),
            min(delta * 10.0, 1.0)
        )
    else:
        player.velocity.x = move_toward(
            player.velocity.x, 0, speed * delta * 4.0
        )
        player.velocity.z = move_toward(
            player.velocity.z, 0, speed * delta * 4.0
        )

    if Input.is_action_just_pressed("jump") and player.is_on_floor():
        player.velocity.y = JUMP_SPEED

    player.move_and_slide()


# =========================================
# CRYSTALS
# =========================================

func create_crystals() -> void:
    var positions := [
        Vector3(8, 1, 8),
        Vector3(-10, 1, 12),
        Vector3(15, 1, -12),
        Vector3(-18, 1, -15),
        Vector3(25, 1, 10),
        Vector3(-25, 1, 25),
        Vector3(30, 1, -25),
        Vector3(-32, 1, -30)
    ]

    for crystal_position in positions:
        create_crystal(crystal_position)


func create_crystal(pos: Vector3) -> void:
    var crystal := Area3D.new()
    crystal.position = pos
    crystal.name = "Crystal"

    add_child(crystal)

    var mesh_instance := MeshInstance3D.new()
    var prism := PrismMesh.new()

    prism.size = Vector3(0.8, 1.4, 0.8)
    mesh_instance.mesh = prism

    var material := make_material(Color(0.0, 0.8, 1.0), 0.25)
    material.emission_enabled = true
    material.emission = Color(0.0, 0.7, 1.0)
    material.emission_energy_multiplier = 1.5

    mesh_instance.material_override = material
    crystal.add_child(mesh_instance)

    var collision := CollisionShape3D.new()
    var sphere := SphereShape3D.new()

    sphere.radius = 1.5
    collision.shape = sphere
    crystal.add_child(collision)

    crystal.body_entered.connect(
        _on_crystal_collected.bind(crystal)
    )


func _on_crystal_collected(
    body: Node3D,
    crystal: Area3D
) -> void:
    if body != player:
        return

    if not is_instance_valid(crystal):
        return

    collected += 1
    crystal.queue_free()

    update_hud()

    if collected >= TOTAL_CRYSTALS:
        game_finished = true
        mission_label.text = "MISSION COMPLETE!"


# =========================================
# MOBILE HUD
# =========================================

func create_hud() -> void:
    var layer := CanvasLayer.new()
    add_child(layer)

    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_PASS
    layer.add_child(root)

    hud = Label.new()
    hud.position = Vector2(24, 18)
    hud.add_theme_font_size_override("font_size", 24)
    hud.add_theme_color_override("font_color", Color.WHITE)
    root.add_child(hud)

    mission_label = Label.new()
    mission_label.position = Vector2(24, 55)
    mission_label.add_theme_font_size_override("font_size", 18)
    mission_label.add_theme_color_override(
        "font_color",
        Color(0.2, 0.9, 1.0)
    )
    root.add_child(mission_label)

    create_control_button(root, "UP", 0.08, 0.70, "move_forward")
    create_control_button(root, "DOWN", 0.08, 0.86, "move_back")
    create_control_button(root, "LEFT", 0.01, 0.78, "move_left")
    create_control_button(root, "RIGHT", 0.15, 0.78, "move_right")
    create_control_button(root, "JUMP", 0.84, 0.78, "jump")
    create_control_button(root, "RUN", 0.84, 0.62, "sprint")
    func create_control_button(
    root: Control,
    button_text: String,
    anchor_x: float,
    anchor_y: float,
    action: String
) -> void:
    var button := Button.new()

    button.text = button_text
    button.anchor_left = anchor_x
    button.anchor_top = anchor_y
    button.anchor_right = anchor_x
    button.anchor_bottom = anchor_y

    button.offset_left = 0
    button.offset_top = 0
    button.offset_right = 82
    button.offset_bottom = 62

    button.add_theme_font_size_override("font_size", 16)
    button.focus_mode = Control.FOCUS_NONE
    root.add_child(button)

    button.button_down.connect(_press_action.bind(action))
    button.button_up.connect(_release_action.bind(action))


func _press_action(action: String) -> void:
    Input.action_press(action)


func _release_action(action: String) -> void:
    Input.action_release(action)


# =========================================
# HUD UPDATE
# =========================================

func update_hud() -> void:
    if hud == null or mission_label == null:
        return

    hud.text = "NEXUS  |  ALPHA 0.1"

    if game_finished:
        mission_label.text = "MISSION COMPLETE!"
    else:
        mission_label.text = (
            "Collect Crystals: %d / %d"
            % [collected, TOTAL_CRYSTALS]
        )
