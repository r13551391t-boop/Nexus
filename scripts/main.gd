extends Node3D

# =========================================
# NEXUS - MAIN GAME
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

var crystals: Array[Area3D] = []

var rng := RandomNumberGenerator.new()


# =========================================
# GAME START
# =========================================

func _ready() -> void:
    rng.randomize()

    setup_input_map()
    create_world()
    create_player()
    create_camera()
    create_crystals()
    create_hud()

    update_hud()


# =========================================
# INPUT MAP
# =========================================

func setup_input_map() -> void:
    add_key_action("move_left", [KEY_A, KEY_LEFT])
    add_key_action("move_right", [KEY_D, KEY_RIGHT])
    add_key_action("move_forward", [KEY_W, KEY_UP])
    add_key_action("move_back", [KEY_S, KEY_DOWN])
    add_key_action("jump", [KEY_SPACE])
    add_key_action("sprint", [KEY_SHIFT])


func add_key_action(action: String, keys: Array) -> void:
    if not InputMap.has_action(action):
        InputMap.add_action(action)

    for key in keys:
        var event := InputEventKey.new()
        event.physical_keycode = key

        var already_exists := false

        for existing in InputMap.action_get_events(action):
            if existing is InputEventKey:
                if existing.physical_keycode == key:
                    already_exists = true
                    break

        if not already_exists:
            InputMap.action_add_event(action, event)


# =========================================
# MATERIALS
# =========================================

func make_material(
    color: Color,
    roughness: float = 0.8
) -> StandardMaterial3D:

    var material := StandardMaterial3D.new()
    material.albedo_color = color
    material.roughness = roughness

    return material


# =========================================
# WORLD
# =========================================

func create_world() -> void:
    var environment_node := WorldEnvironment.new()
    var environment := Environment.new()

    environment.background_mode = Environment.BG_SKY

    var sky := Sky.new()
    var sky_material := ProceduralSkyMaterial.new()

    sky_material.sky_top_color = Color(0.12, 0.24, 0.42)
    sky_material.sky_horizon_color = Color(0.55, 0.68, 0.78)
    sky_material.ground_bottom_color = Color(0.12, 0.15, 0.12)
    sky_material.ground_horizon_color = Color(0.48, 0.55, 0.42)

    sky.sky_material = sky_material
    environment.sky = sky

    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.65, 0.72, 0.85)
    environment.ambient_light_energy = 0.65

    environment.fog_enabled = true
    environment.fog_light_color = Color(0.65, 0.72, 0.78)
    environment.fog_density = 0.0015

    environment_node.environment = environment
    add_child(environment_node)

    var sun := DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-45, -30, 0)
    sun.light_energy = 1.2
    sun.shadow_enabled = true

    add_child(sun)

    create_ground()
    create_trees()
    create_rocks()


func create_ground() -> void:
    var ground := StaticBody3D.new()
    ground.name = "Ground"

    var mesh_instance := MeshInstance3D.new()
    var plane := PlaneMesh.new()

    plane.size = Vector2(WORLD_SIZE, WORLD_SIZE)

    mesh_instance.mesh = plane
    mesh_instance.material_override = make_material(
        Color(0.19, 0.30, 0.16)
    )

    ground.add_child(mesh_instance)

    var collision := CollisionShape3D.new()
    var shape := BoxShape3D.new()

    shape.size = Vector3(WORLD_SIZE, 1, WORLD_SIZE)

    collision.shape = shape
    collision.position.y = -0.5

    ground.add_child(collision)

    add_child(ground)
    # =========================================
# TREES
# =========================================

func create_trees() -> void:
    for i in range(55):
        var tree := Node3D.new()

        var x := rng.randf_range(-85, 85)
        var z := rng.randf_range(-85, 85)

        if Vector2(x, z).length() < 12:
            continue

        tree.position = Vector3(x, 0, z)

        var trunk := MeshInstance3D.new()
        var trunk_mesh := CylinderMesh.new()

        trunk_mesh.top_radius = 0.22
        trunk_mesh.bottom_radius = 0.35
        trunk_mesh.height = 3.0

        trunk.mesh = trunk_mesh
        trunk.position.y = 1.5
        trunk.material_override = make_material(
            Color(0.25, 0.13, 0.07)
        )

        tree.add_child(trunk)

        var leaves := MeshInstance3D.new()
        var leaves_mesh := SphereMesh.new()

        leaves_mesh.radius = 1.5
        leaves_mesh.height = 3.0

        leaves.mesh = leaves_mesh
        leaves.position.y = 3.6
        leaves.scale = Vector3(1.0, 1.3, 1.0)

        leaves.material_override = make_material(
            Color(0.10, 0.27, 0.10)
        )

        tree.add_child(leaves)

        add_child(tree)


# =========================================
# ROCKS
# =========================================

func create_rocks() -> void:
    for i in range(45):
        var rock := MeshInstance3D.new()
        var mesh := SphereMesh.new()

        mesh.radius = rng.randf_range(0.4, 1.0)
        mesh.height = rng.randf_range(0.7, 1.5)

        rock.mesh = mesh

        rock.position = Vector3(
            rng.randf_range(-90, 90),
            0.3,
            rng.randf_range(-90, 90)
        )

        rock.scale = Vector3(
            rng.randf_range(0.7, 1.4),
            rng.randf_range(0.6, 1.0),
            rng.randf_range(0.7, 1.4)
        )

        rock.material_override = make_material(
            Color(0.30, 0.32, 0.31)
        )

        add_child(rock)


# =========================================
# PLAYER
# =========================================

func create_player() -> void:
    player = CharacterBody3D.new()
    player.name = "Player"

    player.position = Vector3(0, 1.2, 0)

    var collision := CollisionShape3D.new()
    var capsule := CapsuleShape3D.new()

    capsule.radius = 0.45
    capsule.height = 1.8

    collision.shape = capsule
    collision.position.y = 0.9

    player.add_child(collision)

    var body_mesh := MeshInstance3D.new()
    var capsule_mesh := CapsuleMesh.new()

    capsule_mesh.radius = 0.45
    capsule_mesh.height = 1.8

    body_mesh.mesh = capsule_mesh
    body_mesh.position.y = 0.9

    body_mesh.material_override = make_material(
        Color(0.12, 0.35, 0.75)
    )

    player.add_child(body_mesh)

    add_child(player)


# =========================================
# THIRD PERSON CAMERA
# =========================================

func create_camera() -> void:
    camera = Camera3D.new()

    camera.name = "ThirdPersonCamera"
    camera.position = Vector3(0, 5, 9)
    camera.current = true

    add_child(camera)

    camera.look_at(
        player.global_position + Vector3(0, 1, 0),
        Vector3.UP
    )


func _process(delta: float) -> void:
    if player == null or camera == null:
        return

    var target := player.global_position + Vector3(0, 5, 9)

    camera.global_position = camera.global_position.lerp(
        target,
        min(delta * 5.0, 1.0)
    )

    camera.look_at(
        player.global_position + Vector3(0, 1.2, 0),
        Vector3.UP
    )

    for crystal in crystals:
        if is_instance_valid(crystal):
            crystal.rotate_y(delta * 1.5)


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

    crystals.append(crystal)


func _on_crystal_collected(
    body: Node3D,
    crystal: Area3D
) -> void:

    if body != player:
        return

    if not is_instance_valid(crystal):
        return

    collected += 1
    crystals.erase(crystal)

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

    root.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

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
    button.offset_bottom = 65

    button.custom_minimum_size = Vector2(82, 65)

    button.focus_mode = Control.FOCUS_NONE

    button.add_theme_font_size_override(
        "font_size",
        16
    )

    button.button_down.connect(
        _on_control_button_down.bind(action)
    )

    button.button_up.connect(
        _on_control_button_up.bind(action)
    )

    root.add_child(button)


func _on_control_button_down(action: String) -> void:
    Input.action_press(action)


func _on_control_button_up(action: String) -> void:
    Input.action_release(action)


# =========================================
# HUD UPDATE
# =========================================

func update_hud() -> void:
    if hud != null:
        hud.text = "CRYSTALS: %d / %d" % [
            collected,
            TOTAL_CRYSTALS
        ]

    if mission_label != null and not game_finished:
        mission_label.text = "MISSION: COLLECT CRYSTALS"
