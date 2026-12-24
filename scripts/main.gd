extends Node3D

# NEXUS - 3D exploration build
# Procedural assets keep the project self-contained and avoid missing-resource errors.

const PLAYER_SPEED := 7.0
const SPRINT_SPEED := 10.5
const JUMP_SPEED := 7.5
const GRAVITY := 22.0
const WORLD_SIZE := 200.0
const TOTAL_CRYSTALS := 8

const SKIN_NAMES := ["AZURE", "EMBER", "LIME", "VIOLET", "GOLD"]
const SKIN_COLORS := [
	Color(0.10, 0.48, 1.0),
	Color(1.0, 0.24, 0.10),
	Color(0.25, 0.88, 0.34),
	Color(0.62, 0.28, 1.0),
	Color(1.0, 0.72, 0.12)
]

var player: CharacterBody3D
var camera: Camera3D
var hud: Label
var mission_label: Label
var skin_label: Label
var collected := 0
var game_finished := false
var selected_skin := 0
var crystals: Array[Area3D] = []
var rng := RandomNumberGenerator.new()
var player_body_mesh: MeshInstance3D
var player_head_mesh: MeshInstance3D
var player_visor_mesh: MeshInstance3D


func _ready() -> void:
	rng.randomize()
	_setup_input_map()
	_create_environment()
	_create_world()
	_create_player()
	_create_camera()
	_create_crystals()
	_create_hud()
	_apply_skin(0)
	_update_hud()


func _setup_input_map() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("move_forward", [KEY_W, KEY_UP])
	_add_key_action("move_back", [KEY_S, KEY_DOWN])
	_add_key_action("jump", [KEY_SPACE])
	_add_key_action("sprint", [KEY_SHIFT])


func _add_key_action(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for keycode in keys:
		var found := false
		for event in InputMap.action_get_events(action):
			if event is InputEventKey and event.physical_keycode == keycode:
				found = true
				break
		if not found:
			var key_event := InputEventKey.new()
			key_event.physical_keycode = keycode
			InputMap.action_add_event(action, key_event)


func _material(color: Color, roughness: float = 0.72, metallic: float = 0.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	return mat


func _glow_material(color: Color) -> StandardMaterial3D:
	var mat := _material(color, 0.22, 0.25)
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.35
	return mat


func _create_environment() -> void:
	var world_environment := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.035, 0.075, 0.16)
	sky_mat.sky_horizon_color = Color(0.28, 0.48, 0.62)
	sky_mat.ground_bottom_color = Color(0.035, 0.055, 0.07)
	sky_mat.ground_horizon_color = Color(0.20, 0.30, 0.28)
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.68, 0.82)
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.36, 0.49, 0.57)
	environment.fog_density = 0.0011
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)


func _create_world() -> void:
	var ground := StaticBody3D.new()
	ground.name = "Ground"
	var ground_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(WORLD_SIZE, WORLD_SIZE)
	ground_mesh.mesh = plane
	ground_mesh.material_override = _material(Color(0.12, 0.22, 0.19))
	ground.add_child(ground_mesh)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(WORLD_SIZE, 1.0, WORLD_SIZE)
	ground_collision.shape = ground_shape
	ground_collision.position.y = -0.5
	ground.add_child(ground_collision)
	add_child(ground)

	_create_landmarks()
	_create_trees()
	_create_rocks()


func _create_landmarks() -> void:
	for i in range(4):
		var angle := TAU * float(i) / 4.0
		var pillar := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.65
		cylinder.bottom_radius = 0.9
		cylinder.height = 5.0
		pillar.mesh = cylinder
		pillar.position = Vector3(cos(angle) * 42.0, 2.5, sin(angle) * 42.0)
		pillar.material_override = _material(Color(0.12, 0.20, 0.28), 0.3, 0.55)
		add_child(pillar)

		var beacon := MeshInstance3D.new()
		var orb := SphereMesh.new()
		orb.radius = 0.75
		orb.height = 1.5
		beacon.mesh = orb
		beacon.position = pillar.position + Vector3(0, 3.0, 0)
		beacon.material_override = _glow_material(Color(0.0, 0.72, 1.0))
		add_child(beacon)


func _create_trees() -> void:
	for i in range(42):
		var x := rng.randf_range(-88.0, 88.0)
		var z := rng.randf_range(-88.0, 88.0)
		if Vector2(x, z).length() < 15.0:
			continue
		var tree := Node3D.new()
		tree.position = Vector3(x, 0.0, z)
		tree.rotation.y = rng.randf_range(0.0, TAU)

		var trunk := MeshInstance3D.new()
		var trunk_mesh := CylinderMesh.new()
		trunk_mesh.top_radius = 0.20
		trunk_mesh.bottom_radius = 0.34
		trunk_mesh.height = 3.2
		trunk.mesh = trunk_mesh
		trunk.position.y = 1.6
		trunk.material_override = _material(Color(0.25, 0.13, 0.075))
		tree.add_child(trunk)

		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = 1.55
		crown_mesh.height = 3.1
		crown.mesh = crown_mesh
		crown.position.y = 3.7
		crown.scale = Vector3(1.0, 1.25, 1.0)
		crown.material_override = _material(Color(0.075, 0.29, 0.19))
		tree.add_child(crown)
		add_child(tree)


func _create_rocks() -> void:
	for i in range(36):
		var rock := MeshInstance3D.new()
		var mesh := SphereMesh.new()
		var radius := rng.randf_range(0.35, 0.95)
		mesh.radius = radius
		mesh.height = radius * 1.6
		rock.mesh = mesh
		rock.position = Vector3(rng.randf_range(-92.0, 92.0), radius * 0.45, rng.randf_range(-92.0, 92.0))
		rock.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.0, TAU), rng.randf_range(-0.3, 0.3))
		rock.scale = Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.65, 1.0), rng.randf_range(0.8, 1.4))
		rock.material_override = _material(Color(0.25, 0.31, 0.34), 0.95)
		add_child(rock)


func _create_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Player"
	player.position = Vector3(0.0, 1.1, 0.0)
	player.floor_snap_length = 0.25

	var collision := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.43
	capsule.height = 1.9
	collision.shape = capsule
	collision.position.y = 0.95
	player.add_child(collision)

	player_body_mesh = MeshInstance3D.new()
	var body := CapsuleMesh.new()
	body.radius = 0.43
	body.height = 1.9
	player_body_mesh.mesh = body
	player_body_mesh.position.y = 0.95
	player.add_child(player_body_mesh)

	player_head_mesh = MeshInstance3D.new()
	var head := SphereMesh.new()
	head.radius = 0.34
	head.height = 0.68
	player_head_mesh.mesh = head
	player_head_mesh.position = Vector3(0.0, 1.95, 0.0)
	player.add_child(player_head_mesh)

	player_visor_mesh = MeshInstance3D.new()
	var visor := BoxMesh.new()
	visor.size = Vector3(0.43, 0.13, 0.12)
	player_visor_mesh.mesh = visor
	player_visor_mesh.position = Vector3(0.0, 1.98, -0.29)
	player_visor_mesh.material_override = _glow_material(Color(0.35, 0.9, 1.0))
	player.add_child(player_visor_mesh)

	var backpack := MeshInstance3D.new()
	var pack_mesh := BoxMesh.new()
	pack_mesh.size = Vector3(0.52, 0.68, 0.25)
	backpack.mesh = pack_mesh
	backpack.position = Vector3(0.0, 1.05, 0.38)
	backpack.material_override = _material(Color(0.055, 0.09, 0.15), 0.35, 0.45)
	player.add_child(backpack)

	add_child(player)


func _create_camera() -> void:
	camera = Camera3D.new()
	camera.name = "FollowCamera"
	camera.position = Vector3(0.0, 6.5, 10.5)
	camera.current = true
	camera.fov = 72.0
	add_child(camera)
	camera.global_position = player.global_position + Vector3(0.0, 6.5, 10.5)
	camera.look_at(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)


func _process(delta: float) -> void:
	if player == null or camera == null:
		return
	var target_position := player.global_position + Vector3(0.0, 6.5, 10.5)
	camera.global_position = camera.global_position.lerp(target_position, clampf(delta * 4.5, 0.0, 1.0))
	camera.look_at(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	for crystal in crystals:
		if is_instance_valid(crystal):
			crystal.rotate_y(delta * 1.4)


func _physics_process(delta: float) -> void:
	if player == null or game_finished:
		return
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	else:
		if player.velocity.y < 0.0:
			player.velocity.y = 0.0

	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var forward := -camera.global_transform.basis.z
	var right := camera.global_transform.basis.x
	forward.y = 0.0
	right.y = 0.0
	forward = forward.normalized()
	right = right.normalized()
	var direction := (right * input_dir.x + forward * -input_dir.y).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("sprint") else PLAYER_SPEED

	if direction.length_squared() > 0.001:
		player.velocity.x = direction.x * speed
		player.velocity.z = direction.z * speed
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-direction.x, -direction.z), clampf(delta * 9.0, 0.0, 1.0))
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, speed * delta * 4.0)
		player.velocity.z = move_toward(player.velocity.z, 0.0, speed * delta * 4.0)

	if Input.is_action_just_pressed("jump") and player.is_on_floor():
		player.velocity.y = JUMP_SPEED
	player.move_and_slide()


func _create_crystals() -> void:
	var positions := [
		Vector3(8, 1.1, 8), Vector3(-10, 1.1, 12),
		Vector3(15, 1.1, -12), Vector3(-18, 1.1, -15),
		Vector3(25, 1.1, 10), Vector3(-25, 1.1, 25),
		Vector3(30, 1.1, -25), Vector3(-32, 1.1, -30)
	]
	for crystal_position in positions:
		_create_crystal(crystal_position)


func _create_crystal(pos: Vector3) -> void:
	var crystal := Area3D.new()
	crystal.name = "EnergyCrystal"
	crystal.position = pos
	crystal.collision_layer = 0
	crystal.collision_mask = 1
	var mesh_instance := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.85, 1.5, 0.85)
	mesh_instance.mesh = prism
	mesh_instance.material_override = _glow_material(Color(0.0, 0.78, 1.0))
	crystal.add_child(mesh_instance)

	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.72
	torus.outer_radius = 0.82
	ring.mesh = torus
	ring.rotation.x = deg_to_rad(90.0)
	ring.material_override = _glow_material(Color(0.2, 0.95, 1.0))
	crystal.add_child(ring)

	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.6
	collision.shape = sphere
	crystal.add_child(collision)
	crystal.body_entered.connect(_on_crystal_collected.bind(crystal))
	add_child(crystal)
	crystals.append(crystal)


func _on_crystal_collected(body: Node3D, crystal: Area3D) -> void:
	if body != player or not is_instance_valid(crystal):
		return
	collected += 1
	crystals.erase(crystal)
	crystal.queue_free()
	_update_hud()
	if collected >= TOTAL_CRYSTALS:
		game_finished = true
		mission_label.text = "MISSION COMPLETE  //  ALL CRYSTALS FOUND"


func _create_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "GameHUD"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	var title := Label.new()
	title.text = "N E X U S"
	title.position = Vector2(24.0, 16.0)
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	root.add_child(title)

	hud = Label.new()
	hud.position = Vector2(26.0, 52.0)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(hud)

	mission_label = Label.new()
	mission_label.position = Vector2(26.0, 82.0)
	mission_label.add_theme_font_size_override("font_size", 15)
	mission_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	root.add_child(mission_label)

	skin_label = Label.new()
	skin_label.anchor_left = 0.5
	skin_label.anchor_right = 0.5
	skin_label.offset_left = -100.0
	skin_label.offset_right = 100.0
	skin_label.offset_top = 18.0
	skin_label.offset_bottom = 48.0
	skin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	skin_label.add_theme_font_size_override("font_size", 16)
	skin_label.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45))
	root.add_child(skin_label)

	_create_button(root, "UP", 0.08, 0.70, "move_forward")
	_create_button(root, "DOWN", 0.08, 0.86, "move_back")
	_create_button(root, "LEFT", 0.01, 0.78, "move_left")
	_create_button(root, "RIGHT", 0.15, 0.78, "move_right")
	_create_button(root, "JUMP", 0.86, 0.78, "jump")
	_create_button(root, "RUN", 0.86, 0.62, "sprint")
	_create_skin_button(root, "SKIN  ◀", 0.5, -118.0, -60.0, -20.0, -5.0)
	_create_skin_button(root, "SKIN  ▶", 0.5, 60.0, 118.0, -20.0, -5.0)


func _create_button(root: Control, text_value: String, anchor_x: float, anchor_y: float, action: String) -> void:
	var button := Button.new()
	button.text = text_value
	button.anchor_left = anchor_x
	button.anchor_top = anchor_y
	button.anchor_right = anchor_x
	button.anchor_bottom = anchor_y
	button.offset_right = 76.0
	button.offset_bottom = 58.0
	button.custom_minimum_size = Vector2(76.0, 58.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 14)
	button.modulate = Color(0.75, 0.92, 1.0, 0.92)
	button.button_down.connect(_on_control_down.bind(action))
	button.button_up.connect(_on_control_up.bind(action))
	root.add_child(button)


func _create_skin_button(root: Control, label_text: String, anchor_x: float, left: float, right: float, top: float, bottom: float) -> void:
	var button := Button.new()
	button.text = label_text
	button.anchor_left = anchor_x
	button.anchor_right = anchor_x
	button.offset_left = left
	button.offset_right = right
	button.offset_top = top
	button.offset_bottom = bottom
	button.custom_minimum_size = Vector2(58.0, 42.0)
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(_change_skin.bind(-1 if label_text.contains("◀") else 1))
	root.add_child(button)


func _on_control_down(action: String) -> void:
	Input.action_press(action)


func _on_control_up(action: String) -> void:
	Input.action_release(action)


func _change_skin(direction: int) -> void:
	selected_skin = wrapi(selected_skin + direction, 0, SKIN_COLORS.size())
	_apply_skin(selected_skin)


func _apply_skin(index: int) -> void:
	if player_body_mesh == null:
		return
	var color: Color = SKIN_COLORS[index]
	player_body_mesh.material_override = _material(color, 0.3, 0.15)
	player_head_mesh.material_override = _material(color.lightened(0.18), 0.28, 0.1)
	if skin_label != null:
		skin_label.text = "SUIT: " + SKIN_NAMES[index]


func _update_hud() -> void:
	if hud != null:
		hud.text = "ENERGY CORES: %d / %d" % [collected, TOTAL_CRYSTALS]
	if mission_label != null and not game_finished:
		mission_label.text = "MISSION  //  COLLECT EVERY ENERGY CORE"
