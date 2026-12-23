extends Node3D

# =====================================
# NEXUS ALPHA 0.1
# First playable Android prototype
# =====================================

const PLAYER_SPEED = 7.0
const JUMP_SPEED = 7.0
const WORLD_SIZE = 100.0

var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var mission_label: Label

var collected := 0
var total_crystals := 8
var game_finished := false

var move_actions = [
    "move_left",
    "move_right",
    "move_forward",
    "move_back",
    "jump"
]

# =====================================
# START
# =====================================

func _ready():
    setup_input()
    create_environment()
    create_world()
    create_player()
    create_camera()
    create_crystals()
    create_hud()

    update_hud()


# =====================================
# INPUT
# =====================================

func setup_input():
    for action in move_actions:
        if not InputMap.has_action(action):
            InputMap.add_action(action)

    add_key("move_left", KEY_A)
    add_key("move_left", KEY_LEFT)

    add_key("move_right", KEY_D)
    add_key("move_right", KEY_RIGHT)

    add_key("move_forward", KEY_W)
    add_key("move_forward", KEY_UP)

    add_key("move_back", KEY_S)
    add_key("move_back", KEY_DOWN)

    add_key("jump", KEY_SPACE)


func add_key(action: String, key: Key):
    var event = InputEventKey.new()
    event.physical_keycode = key
    InputMap.action_add_event(action, event)


# =====================================
# ENVIRONMENT
# =====================================

func create_environment():
    var world_env = WorldEnvironment.new()
    var environment = Environment.new()

    environment.background_mode = Environment.BG_SKY

    var sky = Sky.new()
    sky.sky_material = ProceduralSkyMaterial.new()

    environment.sky = sky
    environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
    environment.ambient_light_color = Color(0.65, 0.75, 0.9)
    environment.ambient_light_energy = 0.8

    world_env.environment = environment
    add_child(world_env)

    var sun = DirectionalLight3D.new()
    sun.rotation_degrees = Vector3(-50, -35, 0)
    sun.light_energy = 1.3
    sun.shadow_enabled = true

    add_child(sun)


# =====================================
# WORLD
# =====================================

func create_world():
    var ground = StaticBody3D.new()
    ground.name = "Ground"
    add_child(ground)

    var mesh = BoxMesh.new()
    mesh.size = Vector3(WORLD_SIZE, 1, WORLD_SIZE)

    var ground_mesh = MeshInstance3D.new()
    ground_mesh.mesh = mesh
    ground_mesh.position.y = -0.5

    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.19, 0.48, 0.22)
    ground_mesh.material_override = material

    ground.add_child(ground_mesh)

    var collision = CollisionShape3D.new()
    var shape = BoxShape3D.new()
    shape.size = Vector3(WORLD_SIZE, 1, WORLD_SIZE)

    collision.shape = shape
    collision.position.y = -0.5

    ground.add_child(collision)

    create_trees()
    create_rocks()


# =====================================
# TREES
# =====================================

func create_trees():
    for i in range(30):
        var x = randf_range(-45, 45)
        var z = randf_range(-45, 45)

        if abs(x) < 7 and abs(z) < 7:
            continue

        var tree = Node3D.new()
        tree.position = Vector3(x, 0, z)
        add_child(tree)

        var trunk = MeshInstance3D.new()
        var trunk_mesh = CylinderMesh.new()
        trunk_mesh.top_radius = 0.2
        trunk_mesh.bottom_radius = 0.35
        trunk_mesh.height = 2.0
        trunk.mesh = trunk_mesh

        var trunk_mat = StandardMaterial3D.new()
        trunk_mat.albedo_color = Color(0.32, 0.17, 0.08)
        trunk.material_override = trunk_mat

        trunk.position.y = 1.0
        tree.add_child(trunk)

        var leaves = MeshInstance3D.new()
        var leaves_mesh = SphereMesh.new()
        leaves_mesh.radius = 1.2
        leaves_mesh.height = 2.4
        leaves.mesh = leaves_mesh
        var leaves_mat = StandardMaterial3D.new()
        leaves_mat.albedo_color = Color(0.08, 0.35, 0.12)
        leaves.material_override = leaves_mat

        leaves.position.y = 2.5
        tree.add_child(leaves)


# =====================================
# ROCKS
# =====================================

func create_rocks():
    for i in range(18):
        var rock = MeshInstance3D.new()
        var rock_mesh = SphereMesh.new()

        rock_mesh.radius = randf_range(0.5, 1.2)
        rock_mesh.height = rock_mesh.radius * 1.5

        rock.mesh = rock_mesh

        var mat = StandardMaterial3D.new()
        mat.albedo_color = Color(0.35, 0.37, 0.4)
        rock.material_override = mat

        rock.position = Vector3(
            randf_range(-45, 45),
            0.4,
            randf_range(-45, 45)
        )

        add_child(rock)


# =====================================
# PLAYER
# =====================================

func create_player():
    player = CharacterBody3D.new()
    player.name = "Player"
    player.position = Vector3(0, 1.5, 0)

    add_child(player)

    var body_mesh = MeshInstance3D.new()
    var capsule = CapsuleMesh.new()

    capsule.radius = 0.45
    capsule.height = 1.8

    body_mesh.mesh = capsule

    var player_material = StandardMaterial3D.new()
    player_material.albedo_color = Color(0.1, 0.35, 0.95)
    body_mesh.material_override = player_material

    player.add_child(body_mesh)

    var collision = CollisionShape3D.new()
    var shape = CapsuleShape3D.new()

    shape.radius = 0.45
    shape.height = 1.8

    collision.shape = shape
    player.add_child(collision)


# =====================================
# CAMERA
# =====================================

func create_camera():
    camera = Camera3D.new()
    camera.name = "Camera"

    camera.position = Vector3(0, 5, 8)
    camera.current = true
    camera.fov = 75

    add_child(camera)

    camera.look_at(player.global_position, Vector3.UP)


func _process(delta):
    if player == null or camera == null:
        return

    var target_position = player.global_position + Vector3(0, 5, 8)

    camera.global_position = camera.global_position.lerp(
        target_position,
        min(delta * 5.0, 1.0)
    )

    camera.look_at(player.global_position + Vector3(0, 1, 0))


# =====================================
# PLAYER MOVEMENT
# =====================================

func _physics_process(delta):
    if player == null:
        return

    if not player.is_on_floor():
        player.velocity.y -= 9.8 * delta

    var input_dir = Input.get_vector(
        "move_left",
        "move_right",
        "move_forward",
        "move_back"
    )

    var direction = Vector3(input_dir.x, 0, input_dir.y)

    if direction.length() > 0:
        direction = direction.normalized()

        player.velocity.x = direction.x * PLAYER_SPEED
        player.velocity.z = direction.z * PLAYER_SPEED

        player.rotation.y = atan2(-direction.x, -direction.z)
    else:
        player.velocity.x = move_toward(
            player.velocity.x, 0, PLAYER_SPEED * delta * 3
        )

        player.velocity.z = move_toward(
            player.velocity.z, 0, PLAYER_SPEED * delta * 3
        )

    if Input.is_action_just_pressed("jump"):
        if player.is_on_floor():
            player.velocity.y = JUMP_SPEED

    player.move_and_slide()


# =====================================
# CRYSTALS
# =====================================

func create_crystals():
    var positions = [
        Vector3(8, 1, 8),
        Vector3(-10, 1, 12),
        Vector3(15, 1, -12),
        Vector3(-18, 1, -15),
        Vector3(25, 1, 10),
        Vector3(-25, 1, 25),
        Vector3(30, 1, -25),
        Vector3(-32, 1, -30)
    ]

    for position in positions:
        create_crystal(position)


func create_crystal(pos: Vector3):
    var crystal = Area3D.new()
    crystal.position = pos
    crystal.name = "Crystal"

    add_child(crystal)

    var mesh_instance = MeshInstance3D.new()
    var mesh = PrismMesh.new()
    mesh.size = Vector3(0.8, 1.4, 0.8)
    mesh_instance.mesh = mesh

    var material = StandardMaterial3D.new()
    material.albedo_color = Color(0.0, 0.9, 1.0)
    material.emission_enabled = true
    material.emission = Color(0.0, 0.8, 1.0)

    mesh_instance.material_override = material

    crystal.add_child(mesh_instance)

    var collision = CollisionShape3D.new()
    var sphere = SphereShape3D.new()

    sphere.radius = 1.5
    collision.shape = sphere

    crystal.add_child(collision)

    crystal.body_entered.connect(
        _on_crystal_collected.bind(crystal)
    )


func _on_crystal_collected(body: Node3D, crystal: Area3D):
    if body != player:
        return

    if not is_instance_valid(crystal):
        return

    collected += 1

    crystal.queue_free()

    update_hud()

    if collected >= total_crystals:
        game_finished = true
        mission_label.text = "MISSION COMPLETE!"


# =====================================
# HUD
# =====================================

func create_hud():
    var layer = CanvasLayer.new()
    add_child(layer)

    var root = Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    layer.add_child(root)

    hud = Label.new()
    hud.position = Vector2(25, 20)
    hud.add_theme_font_size_override("font_size", 25)
    hud.add_theme_color_override(
        "font_color", Color.WHITE
    )
    root.add_child(hud)

    mission_label = Label.new()
    mission_label.position = Vector2(25, 65)
    mission_label.add_theme_font_size_override("font_size", 20)
    mission_label.add_theme_color_override(
        "font_color", Color(0.2, 1.0, 1.0)
    )
    root.add_child(mission_label)

    create_control_button(root, "UP", 0.08, 0.70, "move_forward")
    create_control_button(root, "DOWN", 0.08, 0.86, "move_back")
    create_control_button(root, "LEFT", 0.01, 0.78, "move_left")
    create_control_button(root, "RIGHT", 0.15, 0.78, "move_right")

    create_control_button(root, "JUMP", 0.84, 0.80, "jump")


func create_control_button(
    root: Control,
    button_text: String,
    anchor_x: float,
    anchor_y: float,
    action: String
):
    var button = Button.new()

    button.text = button_text
    button.set_anchors_preset(Control.PRESET_TOP_LEFT)

    button.anchor_left = anchor_x
    button.anchor_top = anchor_y
    button.anchor_right = anchor_x
    button.anchor_bottom = anchor_y

    button.offset_left = 0
    button.offset_top = 0
    button.offset_right = 85
    button.offset_bottom = 65

    button.add_theme_font_size_override("font_size", 17)

    root.add_child(button)

    button.button_down.connect(
        _press_action.bind(action)
    )

    button.button_up.connect(
        _release_action.bind(action)
    )


func _press_action(action: String):
    Input.action_press(action)


func _release_action(action: String):
    Input.action_release(action)


# =====================================
# HUD UPDATE
# =====================================

func update_hud():
    if hud == null or mission_label == null:
        return

    hud.text = "NEXUS  |  ALPHA 0.1"

    if game_finished:
        mission_label.text = "MISSION COMPLETE!"
    else:
        mission_label.text = (
            "Collect Crystals: %d / %d"
            % [collected, total_crystals]
        )
