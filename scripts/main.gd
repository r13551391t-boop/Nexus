extends Node3D

class NEXUSMiniMap extends Control:
	var tracked_player: Node3D
	var tracked_bots: Array = []
	var redraw_clock := 0.0
	func _process(delta: float) -> void:
		redraw_clock -= delta
		if redraw_clock <= 0.0:
			redraw_clock = 0.18
			queue_redraw()
	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, 67.0, Color(0.015, 0.045, 0.075, 0.88))
		draw_arc(center, 67.0, 0.0, TAU, 48, Color(0.18, 0.72, 0.9, 0.9), 2.0)
		if not is_instance_valid(tracked_player):
			return
		for enemy in tracked_bots:
			if not is_instance_valid(enemy):
				continue
			var relative: Vector3 = enemy.global_position - tracked_player.global_position
			var point := center + Vector2(relative.x, relative.z) * 1.25
			if point.distance_to(center) < 61.0:
				draw_circle(point, 6.0 if enemy.get_meta("is_boss", false) else 3.6, Color(1.0, 0.22, 0.16))
		draw_colored_polygon(PackedVector2Array([center + Vector2(0, -7), center + Vector2(5, 5), center + Vector2(0, 2), center + Vector2(-5, 5)]), Color(0.25, 0.95, 1.0))

# NEXUS - 3D exploration build
# Procedural assets keep the project self-contained and avoid missing-resource errors.

const PLAYER_SPEED := 7.0
const SPRINT_SPEED := 10.5
const JUMP_SPEED := 7.5
const GRAVITY := 22.0
const WORLD_SIZE := 280.0
const TOTAL_CRYSTALS := 8
const TOTAL_SUPPLIES := 6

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
var supply_pickups: Array[Area3D] = []
var supplies_collected := 0
var enemies_defeated := 0
var combat_wave := 0
var wave_intermission := 0.0
var wave_label: Label
var boss_health_label: Label
var minimap: NEXUSMiniMap
var mission_stage := 1
var boss_defeated := false
var menu_open := true
var credits := 250
var health := 100
var armor_level := 0
var weapon_upgrade_levels: Array[int] = [0, 0, 0]
var unlocked_skins: Array[bool] = [true, false, false, false, false]
var menu_panel: PanelContainer
var credits_label: Label
var rng := RandomNumberGenerator.new()
var player_body_mesh: MeshInstance3D
var player_head_mesh: MeshInstance3D
var player_visor_mesh: MeshInstance3D
var skin_accent_meshes: Array[MeshInstance3D] = []
var player_animation: AnimationPlayer
var punch_arm: Node3D
var punch_cooldown := 0.0
var camera_yaw := 0.0
var camera_pitch := 0.48
var camera_look_sensitivity := 0.006
var crosshair_label: Label
var hit_flash_timer := 0.0
var startup_complete := false
var startup_elapsed := 0.0
var startup_stage := "Starting script"
var startup_overlay: Label
var city_environment: Environment
var city_sun: DirectionalLight3D
var city_sky_material: ProceduralSkyMaterial
var day_clock := 0.28
var day_cycle_enabled := true
var pedestrians: Array[Node3D] = []
var ambient_traffic: Array[Node3D] = []
var pedestrian_rethink := 0.0
var wanted_level := 0
var wanted_decay_timer := 0.0
var crime_cooldown := 0.0
var police_car: Node3D
var police_damage_timer := 0.0
var police_siren_timer := 0.0
var wanted_label: Label
var police_red_lamp: MeshInstance3D
var police_blue_lamp: MeshInstance3D
var weather_particles: GPUParticles3D
var weather_label: Label
var wet_road_materials: Array[StandardMaterial3D] = []
var weather_clock := 0.0
var weather_intensity := 0.0
var weather_target := 0.0
var weather_is_raining := false
var hero_asset_checked := false
var hero_asset_scene: PackedScene


func _create_startup_diagnostic() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StartupDiagnostic"
	layer.layer = 100
	add_child(layer)
	startup_overlay = Label.new()
	startup_overlay.position = Vector2(18.0, 18.0)
	startup_overlay.size = Vector2(900.0, 150.0)
	startup_overlay.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	startup_overlay.add_theme_font_size_override("font_size", 22)
	startup_overlay.add_theme_color_override("font_color", Color(1.0, 0.82, 0.32))
	startup_overlay.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 1.0))
	startup_overlay.add_theme_constant_override("shadow_offset_x", 2)
	startup_overlay.add_theme_constant_override("shadow_offset_y", 2)
	startup_overlay.text = "NEXUS STARTUP CHECK\\n" + startup_stage
	startup_overlay.visible = true
	layer.add_child(startup_overlay)


func _startup_checkpoint(stage: String) -> void:
	startup_stage = stage
	if startup_overlay != null:
		startup_overlay.text = "NEXUS STARTUP CHECK\\nExecuting: " + startup_stage
		startup_overlay.visible = true
	await get_tree().process_frame


const HERO_MODEL_PATH := "res://assets/characters/male_casual.glb"
const SPORT_CAR_PATHS := [
	"res://assets/vehicles/sports_car.glb",
	"res://assets/vehicles/sports_car_2.glb",
	"res://assets/vehicles/normal_car_1.glb",
	"res://assets/vehicles/suv.glb"
]
const CITY_BUILDING_PATHS := [
	"res://assets/buildings/building_2_large.glb",
	"res://assets/buildings/building_3_big.glb",
	"res://assets/buildings/building_3_small.glb",
	"res://assets/buildings/building_4.glb",
	"res://assets/buildings/house_1.glb",
	"res://assets/buildings/house_2.glb"
]
const CITY_BUILDING_SOURCE_HEIGHTS := [5.9176, 5.6774, 5.6774, 5.4865, 3.1794, 2.9260]
const CITY_BUILDING_SOURCE_WIDTHS := [5.7165, 4.7052, 3.0522, 4.6438, 2.5569, 3.6436]
const CITY_BUILDING_SOURCE_DEPTHS := [2.2195, 4.3906, 4.3960, 3.8558, 3.8696, 3.0843]


func _ready() -> void:
	_create_startup_diagnostic()
	await _startup_checkpoint("Loading saved progress")
	_load_progress()
	rng.randomize()
	_load_character_asset()
	await _startup_checkpoint("Preparing controls")
	_setup_input_map()
	await _startup_checkpoint("Creating environment")
	_create_environment()
	_create_weather_system()
	await _startup_checkpoint("Creating world")
	_create_world()
	await _startup_checkpoint("Creating city")
	_create_city()
	await _startup_checkpoint("Creating vehicles")
	_create_cars()
	await _startup_checkpoint("Creating bots")
	_create_bots()
	await _startup_checkpoint("Creating player")
	_create_player()
	await _startup_checkpoint("Creating weapon")
	_create_weapon()
	await _startup_checkpoint("Creating camera")
	_create_camera()
	await _startup_checkpoint("Creating mission objects")
	_create_crystals()
	await _startup_checkpoint("Building interface")
	_create_hud()
	_apply_skin(selected_skin)
	_update_hud()
	_update_combat_hud()
	combat_wave = 1
	_update_wave_hud()
	_apply_weapon_upgrades()
	startup_complete = true
	startup_elapsed = 0.0
	print("NEXUS_STARTUP_COMPLETE")
	if startup_overlay != null:
		startup_overlay.text = "NEXUS DIAGNOSTIC // STARTUP COMPLETE\\n3D scene initialized. If you can read this, the game script and 2D display are running; report whether the 3D world is visible behind it."
		startup_overlay.visible = true


func _setup_input_map() -> void:
	_add_key_action("move_left", [KEY_A, KEY_LEFT])
	_add_key_action("move_right", [KEY_D, KEY_RIGHT])
	_add_key_action("move_forward", [KEY_W, KEY_UP])
	_add_key_action("move_back", [KEY_S, KEY_DOWN])
	_add_key_action("jump", [KEY_SPACE])
	_add_key_action("sprint", [KEY_SHIFT])
	_add_key_action("interact", [KEY_E])
	_add_key_action("fire", [KEY_F])
	_add_key_action("punch", [KEY_G])
	_add_key_action("reload", [KEY_R])
	_add_key_action("weapon_1", [KEY_1])
	_add_key_action("weapon_2", [KEY_2])
	_add_key_action("weapon_3", [KEY_3])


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
	city_environment = environment
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	city_sky_material = sky_mat
	sky_mat.sky_top_color = Color(0.035, 0.075, 0.16)
	sky_mat.sky_horizon_color = Color(0.28, 0.48, 0.62)
	sky_mat.ground_bottom_color = Color(0.035, 0.055, 0.07)
	sky_mat.ground_horizon_color = Color(0.20, 0.30, 0.28)
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.55, 0.68, 0.82)
	environment.ambient_light_energy = 0.82
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	# Subtle HDR bloom and color grading improve emissive signs, windows and vehicle lights.
	environment.glow_enabled = not OS.has_feature("mobile")
	environment.glow_intensity = 0.42
	environment.glow_strength = 0.72
	environment.glow_bloom = 0.06
	environment.glow_hdr_threshold = 1.25
	environment.adjustment_enabled = true
	environment.adjustment_brightness = 1.02
	environment.adjustment_contrast = 1.08
	environment.adjustment_saturation = 1.12
	environment.fog_enabled = not OS.has_feature("mobile")
	environment.fog_light_color = Color(0.36, 0.49, 0.57)
	environment.fog_density = 0.0011
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	city_sun = sun
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.35
	# A single cascaded sun shadow gives buildings, cars and characters grounded depth.
	sun.shadow_enabled = not OS.has_feature("mobile")
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 110.0
	sun.directional_shadow_fade_start = 0.82
	sun.shadow_bias = 0.045
	sun.shadow_normal_bias = 0.8
	add_child(sun)
	_update_day_night(0.0)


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

	var imported_character := false
	if ResourceLoader.exists(HERO_MODEL_PATH):
		_attach_animated_character(player, 1.0, "idle")
		imported_character = player.get_node_or_null("ImportedCharacter") != null
		if imported_character:
			var imported_animators := player.get_node("ImportedCharacter").find_children("*", "AnimationPlayer", true, false)
			if not imported_animators.is_empty():
				player_animation = imported_animators[0] as AnimationPlayer
	if imported_character:
		player_body_mesh.visible = false
		player_head_mesh.visible = false
		player_visor_mesh.visible = false
		backpack.visible = false
	else:
		# Layered sci-fi armor makes the fallback read as a designed hero, not a capsule.
		for side in [-1.0, 1.0]:
			var shoulder := MeshInstance3D.new()
			var shoulder_mesh := SphereMesh.new()
			shoulder_mesh.radius = 0.27
			shoulder_mesh.height = 0.34
			shoulder.mesh = shoulder_mesh
			shoulder.position = Vector3(side * 0.43, 1.48, 0.0)
			shoulder.material_override = _material(Color(0.055, 0.19, 0.27), 0.28, 0.72)
			player.add_child(shoulder)
			var forearm := MeshInstance3D.new()
			var forearm_mesh := BoxMesh.new()
			forearm_mesh.size = Vector3(0.19, 0.48, 0.22)
			forearm.mesh = forearm_mesh
			forearm.position = Vector3(side * 0.43, 0.92, -0.02)
			forearm.material_override = _material(Color(0.08, 0.13, 0.19), 0.34, 0.6)
			player.add_child(forearm)
		for foot_side in [-1.0, 1.0]:
			var boot := MeshInstance3D.new()
			var boot_mesh := BoxMesh.new()
			boot_mesh.size = Vector3(0.34, 0.22, 0.48)
			boot.mesh = boot_mesh
			boot.position = Vector3(foot_side * 0.22, 0.12, -0.12)
			boot.material_override = _material(Color(0.025, 0.04, 0.055), 0.62, 0.32)
			player.add_child(boot)

	# Color-coded shoulder light bars keep every unlocked suit visibly distinct,
	# including when the animated GLB hero model is active.
	skin_accent_meshes.clear()
	for side in [-1.0, 1.0]:
		var accent := MeshInstance3D.new()
		var accent_mesh := BoxMesh.new()
		accent_mesh.size = Vector3(0.25, 0.075, 0.34)
		accent.mesh = accent_mesh
		accent.position = Vector3(side * 0.34, 1.43, -0.035)
		accent.rotation.z = side * -0.12
		accent.material_override = _glow_material(SKIN_COLORS[selected_skin])
		player.add_child(accent)
		skin_accent_meshes.append(accent)

	# A dedicated right-arm rig gives melee combat a visible wind-up and follow-through.
	punch_arm = Node3D.new()
	punch_arm.name = "MeleeArmRig"
	punch_arm.position = Vector3(0.43, 1.42, -0.10)
	player.add_child(punch_arm)
	var forearm_mesh := CapsuleMesh.new()
	forearm_mesh.radius = 0.13
	forearm_mesh.height = 0.62
	var forearm := MeshInstance3D.new()
	forearm.name = "PunchForearm"
	forearm.mesh = forearm_mesh
	forearm.position = Vector3(0.0, -0.23, -0.04)
	forearm.rotation.x = -0.22
	forearm.material_override = _material(Color(0.12, 0.18, 0.24), 0.42, 0.38)
	punch_arm.add_child(forearm)
	var glove := MeshInstance3D.new()
	glove.name = "PunchGlove"
	var glove_mesh := SphereMesh.new()
	glove_mesh.radius = 0.19
	glove_mesh.height = 0.34
	glove.mesh = glove_mesh
	glove.position = Vector3(0.0, -0.49, -0.16)
	glove.material_override = _material(Color(0.035, 0.055, 0.075), 0.28, 0.58)
	punch_arm.add_child(glove)
	add_child(player)


func _load_character_asset() -> void:
	if hero_asset_checked:
		return
	hero_asset_checked = true
	if not ResourceLoader.exists(HERO_MODEL_PATH):
		push_warning("NEXUS character asset missing; using procedural fallback.")
		return
	var loaded_resource := ResourceLoader.load(HERO_MODEL_PATH, "PackedScene", ResourceLoader.CACHE_MODE_REUSE)
	if loaded_resource is PackedScene:
		hero_asset_scene = loaded_resource as PackedScene
	else:
		push_warning("NEXUS character asset import failed; using procedural fallback.")


func _attach_animated_character(parent: Node3D, model_scale: float, initial_animation: String) -> AnimationPlayer:
	if hero_asset_scene == null:
		return null
	var instance := hero_asset_scene.instantiate()
	instance.name = "ImportedCharacter"
	instance.scale = Vector3.ONE * model_scale
	parent.add_child(instance)
	var animation_nodes := instance.find_children("*", "AnimationPlayer", true, false)
	if animation_nodes.size() > 0:
		var animator := animation_nodes[0] as AnimationPlayer
		var idle_animation := _resolve_character_animation(animator, initial_animation)
		if not idle_animation.is_empty():
			animator.play(idle_animation)
		else:
			push_warning("NEXUS hero model has no usable idle animation.")
		return animator
	push_warning("NEXUS hero model has no AnimationPlayer; character will remain static.")
	return null


func _resolve_character_animation(animator: AnimationPlayer, requested: String) -> String:
	if animator == null:
		return ""
	if animator.has_animation(requested):
		return requested
	var keyword := "idle"
	if requested.to_lower().contains("walk"):
		keyword = "walk"
	elif requested.to_lower().contains("run"):
		keyword = "run"
	for animation_name in animator.get_animation_list():
		if animation_name.to_lower().contains(keyword):
			return animation_name
	# Some GLB exporters use generic names such as Idle, Walk, or Run.
	for animation_name in animator.get_animation_list():
		if animation_name.to_lower().contains("idle"):
			return animation_name
	return ""


func _set_player_animation(animation_name: String) -> void:
	if player_animation == null:
		return
	var resolved := _resolve_character_animation(player_animation, animation_name)
	if resolved.is_empty() and animation_name.to_lower().contains("run"):
		resolved = _resolve_character_animation(player_animation, "Man_Walk")
	if not resolved.is_empty() and player_animation.current_animation != resolved:
		player_animation.play(resolved, 0.18)

func _create_camera() -> void:
	camera = Camera3D.new()
	camera.name = "FollowCamera"
	camera.position = Vector3(0.0, 6.5, 10.5)
	camera.current = true
	camera.fov = 72.0
	add_child(camera)
	# Set the active camera only after it belongs to the scene tree.
	# This avoids Android devices opening with the default flat grey viewport.
	camera.global_position = player.global_position + Vector3(0.0, 6.5, 10.5)
	camera.look_at(player.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
	camera.make_current()
	camera.current = true


func _process(delta: float) -> void:
	startup_elapsed += delta
	if not startup_complete and startup_elapsed >= 2.0 and startup_overlay != null:
		startup_overlay.visible = true
		startup_overlay.text = "NEXUS STARTUP CHECK\\nLast completed step: " + startup_stage + "\\nIf this remains visible, startup stopped here."
	_update_day_night(delta)
	_update_weather(delta)
	if player == null or camera == null:
		return
	var follow_target := active_vehicle if driving and active_vehicle != null else player
	var camera_distance := 10.5 if not driving else 14.0
	var horizontal_distance := cos(camera_pitch) * camera_distance
	var camera_offset := Vector3(sin(camera_yaw) * horizontal_distance, sin(camera_pitch) * camera_distance + 1.5, cos(camera_yaw) * horizontal_distance)
	var target_position := follow_target.global_position + camera_offset
	camera.global_position = camera.global_position.lerp(target_position, clampf(delta * 5.5, 0.0, 1.0))
	camera.look_at(follow_target.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)
		if crosshair_label != null:
			crosshair_label.add_theme_color_override("font_color", Color(1.0, 0.22, 0.18) if hit_flash_timer > 0.0 else Color(0.85, 0.96, 1.0))
	for crystal in crystals:
		if is_instance_valid(crystal):
			crystal.rotate_y(delta * 1.4)
	for pickup in supply_pickups:
		if is_instance_valid(pickup):
			pickup.rotate_y(delta * 1.8)
	_update_pedestrians(delta)
	_update_ambient_traffic(delta)
	_update_police_response(delta)




func _input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel") and not event.is_echo():
		if menu_open:
			_close_menu()
		else:
			_open_menu()
	# Drag on the open right side of the screen to orbit the third-person camera.
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		var viewport_size := get_viewport().get_visible_rect().size
		if drag.position.x > viewport_size.x * 0.38 and drag.position.y < viewport_size.y * 0.78 and not (drag.position.x > viewport_size.x * 0.62 and drag.position.y < viewport_size.y * 0.24):
			camera_yaw -= drag.relative.x * camera_look_sensitivity
			camera_pitch = clampf(camera_pitch + drag.relative.y * 0.0025, 0.20, 0.78)
	elif event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		var motion := event as InputEventMouseMotion
		camera_yaw -= motion.relative.x * camera_look_sensitivity
		camera_pitch = clampf(camera_pitch + motion.relative.y * 0.0025, 0.20, 0.78)


func _physics_process(delta: float) -> void:
	if player == null or game_finished or menu_open:
		return
	if Input.is_action_just_pressed("interact"):
		if driving:
			_try_garage_repair()
		else:
			_toggle_vehicle()
	if driving:
		_drive_vehicle(delta)
		_update_bots(delta)
		return
	if Input.is_action_just_pressed("weapon_1"):
		_select_weapon(0)
	if Input.is_action_just_pressed("weapon_2"):
		_select_weapon(1)
	if Input.is_action_just_pressed("weapon_3"):
		_select_weapon(2)
	if Input.is_action_just_pressed("reload"):
		_reload_weapon()
	if Input.is_action_just_pressed("fire"):
		_fire_weapon()
	if Input.is_action_just_pressed("punch"):
		_punch()
	if punch_cooldown > 0.0:
		punch_cooldown = maxf(0.0, punch_cooldown - delta)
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
		_set_player_animation("Man_Run" if Input.is_action_pressed("sprint") else "Man_Walk")
		player.velocity.x = direction.x * speed
		player.velocity.z = direction.z * speed
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-direction.x, -direction.z), clampf(delta * 9.0, 0.0, 1.0))
	else:
		_set_player_animation("Man_Idle")
		player.velocity.x = move_toward(player.velocity.x, 0.0, speed * delta * 4.0)
		player.velocity.z = move_toward(player.velocity.z, 0.0, speed * delta * 4.0)

	if Input.is_action_just_pressed("jump") and player.is_on_floor():
		player.velocity.y = JUMP_SPEED
	player.move_and_slide()
	_update_bots(delta)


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
	if collected >= TOTAL_CRYSTALS and mission_stage == 1:
		mission_stage = 2
		mission_label.text = "STORY 02 // SIGNAL FOUND - SURVIVE UNTIL WAVE 05"


func _create_hud() -> void:
	var layer := CanvasLayer.new()
	layer.name = "GameHUD"
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	layer.add_child(root)

	# Layered glass panels keep the combat HUD readable over bright city scenes.
	var left_card := _make_hud_glass_panel(Vector2(12.0, 8.0), Vector2(330.0, 106.0), Color(0.18, 0.82, 1.0))
	root.add_child(left_card)
	var map_card := _make_hud_glass_panel(Vector2(10.0, 110.0), Vector2(158.0, 158.0), Color(0.20, 0.92, 0.78))
	root.add_child(map_card)
	var right_card := Panel.new()
	right_card.anchor_left = 1.0
	right_card.anchor_right = 1.0
	right_card.offset_left = -286.0
	right_card.offset_right = -10.0
	right_card.offset_top = 8.0
	right_card.offset_bottom = 116.0
	var right_style := StyleBoxFlat.new()
	right_style.bg_color = Color(0.012, 0.035, 0.060, 0.78)
	right_style.border_color = Color(0.18, 0.76, 0.96, 0.72)
	right_style.set_border_width_all(1)
	right_style.set_corner_radius_all(16)
	right_style.shadow_color = Color(0.0, 0.55, 0.9, 0.18)
	right_style.shadow_size = 10
	right_card.add_theme_stylebox_override("panel", right_style)
	root.add_child(right_card)

	var title := Label.new()
	title.text = "N E X U S"
	title.position = Vector2(26.0, 15.0)
	title.add_theme_font_size_override("font_size", 29)
	title.add_theme_color_override("font_color", Color(0.40, 0.91, 1.0))
	title.add_theme_color_override("font_shadow_color", Color(0.05, 0.65, 1.0, 0.85))
	title.add_theme_constant_override("shadow_offset_x", 0)
	title.add_theme_constant_override("shadow_offset_y", 3)
	title.add_theme_constant_override("outline_size", 2)
	title.add_theme_color_override("font_outline_color", Color(0.01, 0.04, 0.08))
	root.add_child(title)

	hud = Label.new()
	hud.position = Vector2(26.0, 52.0)
	hud.add_theme_font_size_override("font_size", 20)
	hud.add_theme_color_override("font_color", Color.WHITE)
	root.add_child(hud)

	vehicle_damage_label = Label.new()
	vehicle_damage_label.position = Vector2(26.0, 112.0)
	vehicle_damage_label.add_theme_font_size_override("font_size", 14)
	vehicle_damage_label.add_theme_color_override("font_color", Color(0.35, 1.0, 0.72))
	vehicle_damage_label.text = "VEHICLE // --"
	root.add_child(vehicle_damage_label)
	garage_hint_label = Label.new()
	garage_hint_label.position = Vector2(26.0, 270.0)
	garage_hint_label.add_theme_font_size_override("font_size", 13)
	garage_hint_label.add_theme_color_override("font_color", Color(0.25, 0.9, 1.0))
	garage_hint_label.text = "NEXUS GARAGE // PRESS INTERACT TO REPAIR NEAR THE BLUE BAY"
	root.add_child(garage_hint_label)
	mission_label = Label.new()
	mission_label.position = Vector2(26.0, 82.0)
	mission_label.add_theme_font_size_override("font_size", 15)
	mission_label.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0))
	root.add_child(mission_label)
	mission_label.text = "STORY 01 // RECOVER ENERGY CORES  %02d/%02d" % [collected, TOTAL_CRYSTALS]
	wanted_label = Label.new()
	wanted_label.anchor_left = 1.0
	wanted_label.anchor_right = 1.0
	wanted_label.offset_left = -210.0
	wanted_label.offset_right = -22.0
	wanted_label.offset_top = 54.0
	wanted_label.offset_bottom = 84.0
	wanted_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wanted_label.add_theme_font_size_override("font_size", 22)
	wanted_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.28))
	wanted_label.text = "WANTED  ☆☆☆☆☆"
	root.add_child(wanted_label)
	minimap = NEXUSMiniMap.new()
	minimap.position = Vector2(18.0, 118.0)
	minimap.size = Vector2(140.0, 140.0)
	minimap.tracked_player = player
	minimap.tracked_bots = bots
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(minimap)
	boss_health_label = Label.new()
	boss_health_label.anchor_left = 0.5
	boss_health_label.anchor_right = 0.5
	boss_health_label.offset_left = -155.0
	boss_health_label.offset_right = 155.0
	boss_health_label.offset_top = 55.0
	boss_health_label.offset_bottom = 82.0
	boss_health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boss_health_label.add_theme_font_size_override("font_size", 17)
	boss_health_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.25))
	boss_health_label.visible = false
	root.add_child(boss_health_label)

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

	# Floating glass-style touch controls: a compact D-pad on the left and
	# large action buttons on the right, with centers kept inside the screen.
	_create_button(root, "▲", 0.18, 0.72, "move_forward")
	_create_button(root, "▼", 0.18, 0.92, "move_back")
	_create_button(root, "◀", 0.10, 0.82, "move_left")
	_create_button(root, "▶", 0.26, 0.82, "move_right")
	_create_button(root, "JUMP", 0.86, 0.73, "jump")
	_create_button(root, "PUNCH", 0.72, 0.73, "punch")
	_create_button(root, "RUN", 0.86, 0.59, "sprint")
	_create_button(root, "FIRE", 0.86, 0.89, "fire")
	_create_button(root, "CAR", 0.72, 0.89, "interact")
	_create_combat_button(root, "WEAPON", 0.69, 0.16, _cycle_weapon)
	_create_combat_button(root, "RELOAD", 0.82, 0.16, _reload_weapon)
	weapon_label = Label.new()
	weapon_label.anchor_left = 1.0
	weapon_label.anchor_right = 1.0
	weapon_label.offset_left = -260.0
	weapon_label.offset_right = -20.0
	weapon_label.offset_top = 18.0
	weapon_label.offset_bottom = 45.0
	weapon_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_label.text = "ASSAULT RIFLE  //  AMMO %02d" % weapon_ammo[0]
	weapon_label.add_theme_font_size_override("font_size", 15)
	weapon_label.add_theme_color_override("font_color", Color(0.5, 0.9, 1.0))
	root.add_child(weapon_label)
	health_label = Label.new()
	health_label.anchor_left = 1.0
	health_label.anchor_right = 1.0
	health_label.offset_left = -260.0
	health_label.offset_right = -20.0
	health_label.offset_top = 48.0
	health_label.offset_bottom = 74.0
	health_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	health_label.add_theme_font_size_override("font_size", 16)
	health_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.36))
	root.add_child(health_label)
	health_bar = ProgressBar.new()
	health_bar.anchor_left = 1.0
	health_bar.anchor_right = 1.0
	health_bar.offset_left = -260.0
	health_bar.offset_right = -20.0
	health_bar.offset_top = 78.0
	health_bar.offset_bottom = 88.0
	health_bar.min_value = 0.0
	health_bar.max_value = 100.0
	health_bar.value = health
	health_bar.show_percentage = false
	var health_track := StyleBoxFlat.new()
	health_track.bg_color = Color(0.10, 0.15, 0.20, 0.95)
	health_track.set_corner_radius_all(5)
	health_bar.add_theme_stylebox_override("background", health_track)
	var health_fill := StyleBoxFlat.new()
	health_fill.bg_color = Color(0.12, 0.88, 0.64, 0.98)
	health_fill.set_corner_radius_all(5)
	health_bar.add_theme_stylebox_override("fill", health_fill)
	root.add_child(health_bar)
	wave_label = Label.new()
	wave_label.anchor_left = 0.5
	wave_label.anchor_right = 0.5
	wave_label.offset_left = -120.0
	wave_label.offset_right = 120.0
	wave_label.offset_top = 54.0
	wave_label.offset_bottom = 80.0
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wave_label.add_theme_font_size_override("font_size", 15)
	wave_label.add_theme_color_override("font_color", Color(1.0, 0.72, 0.35))
	root.add_child(wave_label)
	crosshair_label = Label.new()
	crosshair_label.text = "+"
	crosshair_label.anchor_left = 0.5
	crosshair_label.anchor_right = 0.5
	crosshair_label.anchor_top = 0.5
	crosshair_label.anchor_bottom = 0.5
	crosshair_label.offset_left = -12.0
	crosshair_label.offset_right = 12.0
	crosshair_label.offset_top = -20.0
	crosshair_label.offset_bottom = 20.0
	crosshair_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	crosshair_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	crosshair_label.add_theme_font_size_override("font_size", 32)
	crosshair_label.add_theme_color_override("font_color", Color(0.85, 0.96, 1.0))
	root.add_child(crosshair_label)
	_create_skin_button(root, "SKIN  ◀", 0.5, -118.0, -60.0, -20.0, -5.0)
	_create_skin_button(root, "SKIN  ▶", 0.5, 60.0, 118.0, -20.0, -5.0)
	credits_label = Label.new()
	credits_label.anchor_left = 1.0
	credits_label.anchor_right = 1.0
	credits_label.offset_left = -230.0
	credits_label.offset_right = -20.0
	credits_label.offset_top = 80.0
	credits_label.offset_bottom = 108.0
	credits_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	credits_label.add_theme_font_size_override("font_size", 17)
	credits_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	root.add_child(credits_label)
	_create_main_menu(root)
	_create_combat_button(root, "MENU", 0.5, 0.13, _open_menu)
	_update_economy_hud()


func _create_main_menu(root: Control) -> void:
	menu_panel = PanelContainer.new()
	menu_panel.anchor_left = 0.5
	menu_panel.anchor_top = 0.5
	menu_panel.anchor_right = 0.5
	menu_panel.anchor_bottom = 0.5
	menu_panel.offset_left = -190.0
	menu_panel.offset_top = -275.0
	menu_panel.offset_right = 190.0
	menu_panel.offset_bottom = 275.0
	menu_panel.custom_minimum_size = Vector2(380.0, 550.0)
	menu_panel.add_theme_stylebox_override("panel", _menu_panel_style())
	root.add_child(menu_panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 6)
	menu_panel.add_child(layout)
	var heading := Label.new()
	heading.text = "N E X U S"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 30)
	heading.add_theme_color_override("font_color", Color(0.38, 0.92, 1.0))
	heading.add_theme_color_override("font_shadow_color", Color(0.0, 0.55, 1.0, 0.9))
	heading.add_theme_constant_override("shadow_offset_y", 3)
	layout.add_child(heading)
	var brand_line := Label.new()
	brand_line.text = "━━━━━━━━  NEXUS OPERATIONS  ━━━━━━━━"
	brand_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	brand_line.add_theme_font_size_override("font_size", 10)
	brand_line.add_theme_color_override("font_color", Color(0.22, 0.72, 0.92))
	layout.add_child(brand_line)
	var subtitle := Label.new()
	subtitle.text = "CITY OPERATIONS  /  SURVIVAL PROTOCOL"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.add_theme_color_override("font_color", Color(0.55, 0.72, 0.84))
	layout.add_child(subtitle)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 4)
	layout.add_child(spacer)
	_add_menu_button(layout, "START MISSION", _start_mission)
	_add_menu_button(layout, "NEXT CHARACTER", _cycle_unlocked_skin)
	_add_menu_button(layout, "UNLOCK NEXT SUIT  //  150 CR", _unlock_next_skin)
	_add_menu_button(layout, "ARMORY // PUMP SHOTGUN  -  250 CR", _buy_shotgun)
	_add_menu_button(layout, "ARMORY // SMG  -  350 CR", _buy_smg)
	_add_menu_button(layout, "AMMO SUPPLY  //  100 CR", _buy_ammo)
	_add_menu_button(layout, "UPGRADE CURRENT WEAPON  //  120 CR", _upgrade_weapon)
	_add_menu_button(layout, "UPGRADE ARMOR  //  180 CR", _upgrade_armor)
	_add_menu_button(layout, "MEDKIT  //  80 CR", _buy_medkit)
	_add_menu_button(layout, "RESUME", _close_menu)

func _menu_panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.008, 0.022, 0.045, 0.97)
	style.border_color = Color(0.10, 0.78, 1.0, 0.96)
	style.set_border_width_all(2)
	style.set_corner_radius_all(22)
	style.shadow_color = Color(0.0, 0.52, 0.95, 0.42)
	style.shadow_size = 22
	style.shadow_offset = Vector2(0, 7)
	style.content_margin_left = 20.0
	style.content_margin_right = 20.0
	style.content_margin_top = 18.0
	style.content_margin_bottom = 18.0
	return style

func _add_menu_button(parent: VBoxContainer, caption: String, action: Callable) -> void:
	var button := Button.new()
	button.text = "  " + caption
	button.custom_minimum_size = Vector2(310.0, 39.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_skin_button_appearance(button, Color(0.12, 0.76, 0.96), false)
	button.add_theme_font_size_override("font_size", 13)
	button.pressed.connect(action)
	parent.add_child(button)

func _open_menu() -> void:
	if game_finished:
		return
	menu_open = true
	if menu_panel != null:
		menu_panel.visible = true
	_save_progress()

func _start_mission() -> void:
	menu_open = false
	if menu_panel != null:
		menu_panel.visible = false
	_save_progress()

func _close_menu() -> void:
	_start_mission()

func _cycle_unlocked_skin() -> void:
	for step in range(1, SKIN_NAMES.size() + 1):
		var candidate := (selected_skin + step) % SKIN_NAMES.size()
		if unlocked_skins[candidate]:
			selected_skin = candidate
			_apply_skin(selected_skin)
			return

func _unlock_next_skin() -> void:
	for i in range(unlocked_skins.size()):
		if not unlocked_skins[i]:
			if credits < 150:
				mission_label.text = "NOT ENOUGH CREDITS // NEED 150"
				return
			credits -= 150
			unlocked_skins[i] = true
			selected_skin = i
			_apply_skin(selected_skin)
			mission_label.text = "SUIT UNLOCKED // " + SKIN_NAMES[i]
			_update_economy_hud()
			_save_progress()
			return
	mission_label.text = "ALL CHARACTER SUITS UNLOCKED"

func _buy_shotgun() -> void:
	_buy_weapon(1, 250)

func _buy_smg() -> void:
	_buy_weapon(2, 350)

func _buy_weapon(index: int, price: int) -> void:
	if index < 0 or index >= unlocked_weapons.size():
		return
	if unlocked_weapons[index]:
		_select_weapon(index)
		if mission_label != null:
			mission_label.text = "%s ALREADY OWNED" % weapon_names[index]
		return
	if credits < price:
		if mission_label != null:
			mission_label.text = "NOT ENOUGH CREDITS // NEED %d" % price
		return
	credits -= price
	unlocked_weapons[index] = true
	selected_weapon = index
	_update_combat_hud()
	_update_economy_hud()
	_save_progress()
	if mission_label != null:
		mission_label.text = "ARMORY PURCHASE // %s UNLOCKED" % weapon_names[index]

func _buy_ammo() -> void:
	if credits < 100:
		mission_label.text = "NOT ENOUGH CREDITS // NEED 100"
		return
	credits -= 100
	for i in range(weapon_reserve.size()):
		weapon_reserve[i] += [60, 20, 100][i]
	_update_combat_hud()
	_update_economy_hud()
	_save_progress()
	mission_label.text = "AMMO SUPPLY PURCHASED"

func _upgrade_weapon() -> void:
	var level := weapon_upgrade_levels[selected_weapon]
	if level >= 5:
		mission_label.text = "WEAPON UPGRADE MAXED"
		return
	if credits < 120:
		mission_label.text = "NOT ENOUGH CREDITS // NEED 120"
		return
	credits -= 120
	weapon_upgrade_levels[selected_weapon] += 1
	_apply_weapon_upgrades()
	_update_economy_hud()
	_save_progress()
	mission_label.text = "%s UPGRADED // LV %d" % [weapon_names[selected_weapon], weapon_upgrade_levels[selected_weapon]]

func _upgrade_armor() -> void:
	if armor_level >= 5:
		mission_label.text = "ARMOR UPGRADE MAXED"
		return
	if credits < 180:
		mission_label.text = "NOT ENOUGH CREDITS // NEED 180"
		return
	credits -= 180
	armor_level += 1
	_update_economy_hud()
	_save_progress()
	mission_label.text = "ARMOR UPGRADED // LV %d" % armor_level

func _buy_medkit() -> void:
	if credits < 80:
		mission_label.text = "NOT ENOUGH CREDITS // NEED 80"
		return
	if health >= 100:
		mission_label.text = "HEALTH ALREADY FULL"
		return
	credits -= 80
	health = mini(100, health + 50)
	_update_combat_hud()
	_update_economy_hud()
	_save_progress()
	mission_label.text = "MEDKIT USED // +50 HEALTH"

func _apply_weapon_upgrades() -> void:
	weapon_damage = [34, 75, 14]
	for i in range(weapon_damage.size()):
		weapon_damage[i] = int(round(float(weapon_damage[i]) * (1.0 + 0.15 * float(weapon_upgrade_levels[i]))))

func _load_progress() -> void:
	var config := ConfigFile.new()
	if config.load("user://nexus_progress.cfg") != OK:
		return
	credits = int(config.get_value("player", "credits", credits))
	health = clampi(int(config.get_value("player", "health", 100)), 1, 100)
	armor_level = clampi(int(config.get_value("player", "armor_level", 0)), 0, 5)
	var saved_skins: Array = config.get_value("player", "unlocked_skins", [true, false, false, false, false])
	for i in range(mini(saved_skins.size(), unlocked_skins.size())):
		unlocked_skins[i] = bool(saved_skins[i])
	var saved_weapons: Array = config.get_value("player", "unlocked_weapons", [true, false, false])
	for i in range(mini(saved_weapons.size(), unlocked_weapons.size())):
		unlocked_weapons[i] = bool(saved_weapons[i])
	var saved_upgrades: Array = config.get_value("player", "weapon_upgrades", [0, 0, 0])
	for i in range(mini(saved_upgrades.size(), weapon_upgrade_levels.size())):
		weapon_upgrade_levels[i] = clampi(int(saved_upgrades[i]), 0, 5)
	selected_skin = clampi(int(config.get_value("player", "selected_skin", 0)), 0, SKIN_NAMES.size() - 1)
	if not unlocked_skins[selected_skin]:
		selected_skin = 0

func _save_progress() -> void:
	var config := ConfigFile.new()
	config.set_value("player", "credits", credits)
	config.set_value("player", "health", health)
	config.set_value("player", "armor_level", armor_level)
	config.set_value("player", "unlocked_skins", unlocked_skins)
	config.set_value("player", "weapon_upgrades", weapon_upgrade_levels)
	config.set_value("player", "unlocked_weapons", unlocked_weapons)
	config.set_value("player", "selected_skin", selected_skin)
	var error := config.save("user://nexus_progress.cfg")
	if error != OK:
		push_warning("NEXUS progress could not be saved: %s" % error)

func _update_economy_hud() -> void:
	if credits_label != null:
		credits_label.text = "CREDITS  %04d" % credits

func _button_style(background: Color, border: Color, raised: bool = true) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(17)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.34)
	style.shadow_size = 7 if raised else 2
	style.shadow_offset = Vector2(0.0, 3.0) if raised else Vector2.ZERO
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	style.content_margin_top = 5.0
	style.content_margin_bottom = 5.0
	return style


func _skin_button_appearance(button: Button, accent: Color, primary: bool = false) -> void:
	var base := Color(0.018, 0.065, 0.105, 0.94)
	var hover := Color(0.035, 0.19, 0.25, 0.98)
	var down := accent.darkened(0.24)
	var normal_style := _button_style(base, accent.darkened(0.12), true)
	normal_style.set_corner_radius_all(13)
	normal_style.set_border_width_all(1)
	var hover_style := _button_style(hover, accent.lightened(0.12), false)
	hover_style.set_corner_radius_all(13)
	hover_style.set_border_width_all(2)
	var pressed_style := _button_style(down, accent.lightened(0.28), false)
	pressed_style.set_corner_radius_all(13)
	button.add_theme_stylebox_override("normal", normal_style)
	button.add_theme_stylebox_override("hover", hover_style)
	button.add_theme_stylebox_override("pressed", pressed_style)
	button.add_theme_stylebox_override("disabled", _button_style(Color(0.035, 0.045, 0.055, 0.55), Color(0.25, 0.30, 0.34, 0.45), false))
	button.add_theme_stylebox_override("focus", hover_style)
	button.add_theme_color_override("font_color", Color(0.78, 0.91, 1.0))
	button.add_theme_color_override("font_hover_color", Color.WHITE)
	button.add_theme_color_override("font_pressed_color", Color.WHITE)
	button.add_theme_font_size_override("font_size", 16 if primary else 13)
	button.add_theme_color_override("font_outline_color", Color(0.0, 0.025, 0.045, 0.95))
	button.add_theme_constant_override("outline_size", 2)



func _make_hud_glass_panel(panel_position: Vector2, panel_size: Vector2, accent: Color) -> Panel:
	var panel := Panel.new()
	panel.position = panel_position
	panel.size = panel_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.012, 0.035, 0.060, 0.76)
	style.border_color = Color(accent.r, accent.g, accent.b, 0.72)
	style.set_border_width_all(1)
	style.set_corner_radius_all(16)
	style.shadow_color = Color(accent.r, accent.g, accent.b, 0.16)
	style.shadow_size = 9
	style.shadow_offset = Vector2(0.0, 3.0)
	panel.add_theme_stylebox_override("panel", style)
	return panel


func _create_button(root: Control, text_value: String, anchor_x: float, anchor_y: float, action: String) -> void:
	var button := Button.new()
	button.text = text_value
	button.anchor_left = anchor_x
	button.anchor_top = anchor_y
	button.anchor_right = anchor_x
	button.anchor_bottom = anchor_y
	var is_direction := text_value in ["▲", "▼", "◀", "▶"]
	var is_primary := action == "fire" or action == "punch"
	var button_size := Vector2(68.0, 60.0) if is_direction else (Vector2(90.0, 76.0) if is_primary else Vector2(78.0, 66.0))
	button.offset_left = -button_size.x * 0.5
	button.offset_right = button_size.x * 0.5
	button.offset_top = -button_size.y * 0.5
	button.offset_bottom = button_size.y * 0.5
	button.custom_minimum_size = button_size
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	var accent := Color(0.12, 0.78, 0.96)
	if action == "fire":
		accent = Color(1.0, 0.30, 0.22)
	elif action == "punch":
		accent = Color(1.0, 0.58, 0.16)
	elif action == "jump":
		accent = Color(0.12, 0.88, 0.92)
	elif action == "sprint":
		accent = Color(1.0, 0.68, 0.20)
	elif action == "interact":
		accent = Color(0.20, 0.88, 0.62)
	_skin_button_appearance(button, accent, is_primary or is_direction)
	button.add_theme_font_size_override("font_size", 17 if is_primary else (18 if is_direction else 13))
	for state_name in ["normal", "hover", "pressed"]:
		var state_style := button.get_theme_stylebox(state_name).duplicate() as StyleBoxFlat
		state_style.set_corner_radius_all(24 if is_direction else 19)
		button.add_theme_stylebox_override(state_name, state_style)
	button.button_down.connect(_on_control_down.bind(action))
	button.button_up.connect(_on_control_up.bind(action))
	root.add_child(button)


func _create_combat_button(root: Control, label_text: String, anchor_x: float, anchor_y: float, callback: Callable) -> void:
	var button := Button.new()
	button.text = label_text
	button.anchor_left = anchor_x
	button.anchor_right = anchor_x
	button.anchor_top = anchor_y
	button.anchor_bottom = anchor_y
	button.offset_left = -43.0
	button.offset_right = 43.0
	button.offset_top = -23.0
	button.offset_bottom = 23.0
	button.custom_minimum_size = Vector2(86.0, 46.0)
	button.focus_mode = Control.FOCUS_NONE
	_skin_button_appearance(button, Color(0.12, 0.78, 0.88), false)
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(callback)
	root.add_child(button)


func _create_skin_button(root: Control, label_text: String, anchor_x: float, left: float, right: float, top: float, bottom: float) -> void:
	var button := Button.new()
	button.text = label_text
	button.anchor_left = anchor_x
	button.anchor_right = anchor_x
	button.anchor_top = 0.5
	button.anchor_bottom = 0.5
	button.offset_left = left
	button.offset_right = right
	button.offset_top = top
	button.offset_bottom = bottom
	button.custom_minimum_size = Vector2(58.0, 42.0)
	button.focus_mode = Control.FOCUS_NONE
	_skin_button_appearance(button, Color(0.92, 0.66, 0.20), false)
	button.add_theme_font_size_override("font_size", 12)
	button.pressed.connect(_change_skin.bind(-1 if label_text.contains("◀") else 1))
	root.add_child(button)


func _on_control_down(action: String) -> void:
	Input.action_press(action)


func _on_control_up(action: String) -> void:
	Input.action_release(action)


func _change_skin(direction: int) -> void:
	for step in range(1, SKIN_NAMES.size() + 1):
		var candidate := wrapi(selected_skin + direction * step, 0, SKIN_NAMES.size())
		if unlocked_skins[candidate]:
			selected_skin = candidate
			_apply_skin(selected_skin)
			return


func _apply_skin(index: int) -> void:
	var safe_index := posmod(index, SKIN_COLORS.size())
	var color: Color = SKIN_COLORS[safe_index]
	if player_body_mesh != null:
		player_body_mesh.material_override = _material(color, 0.3, 0.15)
	if player_head_mesh != null:
		player_head_mesh.material_override = _material(color.lightened(0.18), 0.28, 0.1)
	for accent in skin_accent_meshes:
		if is_instance_valid(accent):
			accent.material_override = _glow_material(color)
	if skin_label != null:
		skin_label.text = "SUIT: " + SKIN_NAMES[safe_index]
	_save_progress()


func _update_hud() -> void:
	if hud != null:
		hud.text = "CORES %d/%d   SUPPLIES %d/%d" % [collected, TOTAL_CRYSTALS, supplies_collected, TOTAL_SUPPLIES]
	if mission_label != null and not game_finished and mission_stage == 1:
		mission_label.text = "STORY 01 // RECOVER ENERGY CORES  %02d/%02d" % [collected, TOTAL_CRYSTALS]


# --- NEXUS CITY COMBAT & VEHICLES UPDATE ---
# Lightweight stylized city kit designed for mobile GL Compatibility.

var buildings: Array[Node3D] = []
var bots: Array[CharacterBody3D] = []
var vehicles: Array[Node3D] = []
var active_vehicle: Node3D
var driving := false
var vehicle_speed := 0.0
var vehicle_steer := 0.0
var vehicle_impact_cooldown := 0.0
var vehicle_smoke: CPUParticles3D
var vehicle_fire: CPUParticles3D
var vehicle_damage_label
var garage_marker: Node3D
var garage_hint_label: Label
var weapon_cooldown := 0.0
var player_damage_cooldown := 0.0
var selected_weapon := 0
var weapon_ammo: Array[int] = [30, 8, 60]
var weapon_reserve: Array[int] = [150, 40, 240]
var weapon_names := ["ASSAULT RIFLE", "PUMP SHOTGUN", "SMG"]
var unlocked_weapons: Array[bool] = [true, false, false]
var weapon_damage: Array[int] = [34, 75, 14]
var weapon_fire_delay: Array[float] = [0.16, 0.72, 0.075]
var weapon_label: Label
var health_label: Label
var health_bar: ProgressBar


func _create_city() -> void:
	# Main avenues and a compact downtown block around the spawn area.
	_create_road(Vector3(0.0, 0.035, 0.0), Vector2(18.0, 250.0))
	_create_road(Vector3(0.0, 0.04, 0.0), Vector2(250.0, 18.0))
	for i in range(-4, 5):
		if i == 0:
			continue
		_create_road(Vector3(float(i) * 34.0, 0.035, 0.0), Vector2(10.0, 250.0))
		_create_road(Vector3(0.0, 0.04, float(i) * 34.0), Vector2(250.0, 10.0))
	for x in range(-2, 3):
		for z in range(-2, 3):
			if abs(x) < 2 and abs(z) < 2:
				continue
			var pos := Vector3(float(x) * 34.0 + 15.0, 0.0, float(z) * 34.0 + 15.0)
			_create_building(pos, rng.randi_range(9, 19), rng.randi_range(12, 34), rng.randi_range(9, 18), rng.randi_range(0, 3))
	_create_city_details()
	_create_street_surface_details()
	_create_repair_garage()
	_create_traffic_signals()
	_create_outer_district()
	_create_neighborhood_parks()
	_create_service_landmarks()
	_create_shopfronts()
	_create_supply_pickups()
	_create_pedestrians()
	_create_ambient_traffic()


func _create_park_tree(parent: Node3D, position: Vector3, variant: int) -> void:
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.16
	trunk_mesh.bottom_radius = 0.24
	trunk_mesh.height = 2.0
	trunk.mesh = trunk_mesh
	trunk.position = position + Vector3(0.0, 1.0, 0.0)
	trunk.material_override = _material(Color(0.24, 0.13, 0.075), 0.92)
	parent.add_child(trunk)
	var crown := MeshInstance3D.new()
	var crown_mesh := SphereMesh.new()
	crown_mesh.radius = 1.15 if variant % 2 == 0 else 0.92
	crown_mesh.height = 2.0
	crown.mesh = crown_mesh
	crown.position = position + Vector3(0.0, 2.65, 0.0)
	crown.material_override = _material(Color(0.08, 0.30, 0.16) if variant % 2 == 0 else Color(0.12, 0.38, 0.20), 0.98)
	parent.add_child(crown)


func _create_neighborhood_parks() -> void:
	# Four compact green pockets occupy the open central blocks.
	for spot in [Vector3(-15.0, 0.0, -15.0), Vector3(15.0, 0.0, -15.0), Vector3(-15.0, 0.0, 15.0), Vector3(15.0, 0.0, 15.0)]:
		var park := Node3D.new()
		park.name = "NEXUS_Pocket_Park"
		park.position = spot
		var lawn := MeshInstance3D.new()
		var lawn_mesh := BoxMesh.new()
		lawn_mesh.size = Vector3(12.0, 0.12, 12.0)
		lawn.mesh = lawn_mesh
		lawn.position.y = 0.08
		lawn.material_override = _material(Color(0.075, 0.25, 0.13), 0.98)
		park.add_child(lawn)
		var path_material := _material(Color(0.48, 0.49, 0.43), 0.98)
		for axis in [0, 1]:
			var path := MeshInstance3D.new()
			var path_mesh := BoxMesh.new()
			path_mesh.size = Vector3(1.25, 0.035, 10.0) if axis == 0 else Vector3(10.0, 0.035, 1.25)
			path.mesh = path_mesh
			path.position.y = 0.16
			path.material_override = path_material
			park.add_child(path)
		for tree_index in range(4):
			var tx := -4.2 if tree_index % 2 == 0 else 4.2
			var tz := -4.2 if tree_index < 2 else 4.2
			_create_park_tree(park, Vector3(tx, 0.0, tz), tree_index)
		for side in [-1.0, 1.0]:
			var bench := Node3D.new()
			bench.position = Vector3(side * 4.0, 0.0, 0.0)
			var seat := MeshInstance3D.new()
			var seat_mesh := BoxMesh.new()
			seat_mesh.size = Vector3(2.0, 0.16, 0.58)
			seat.mesh = seat_mesh
			seat.position.y = 0.62
			seat.material_override = _material(Color(0.38, 0.22, 0.12), 0.88)
			bench.add_child(seat)
			for leg_side in [-1.0, 1.0]:
				var leg := MeshInstance3D.new()
				var leg_mesh := BoxMesh.new()
				leg_mesh.size = Vector3(0.12, 0.58, 0.12)
				leg.mesh = leg_mesh
				leg.position = Vector3(0.0, 0.29, leg_side * 0.2)
				leg.material_override = _material(Color(0.12, 0.15, 0.17), 0.55)
				bench.add_child(leg)
			park.add_child(bench)
		var lamp_post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.045
		post_mesh.bottom_radius = 0.075
		post_mesh.height = 2.8
		lamp_post.mesh = post_mesh
		lamp_post.position = Vector3(0.0, 1.4, -5.2)
		lamp_post.material_override = _material(Color(0.12, 0.16, 0.19), 0.4)
		park.add_child(lamp_post)
		var lamp_head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.22
		head_mesh.height = 0.34
		lamp_head.mesh = head_mesh
		lamp_head.position = Vector3(0.0, 2.82, -5.2)
		lamp_head.material_override = _glow_material(Color(1.0, 0.78, 0.46))
		park.add_child(lamp_head)
		add_child(park)


func _create_outer_district() -> void:
	# A second ring of roads opens up the edges of the larger map.
	for offset in [-102.0, 102.0]:
		_create_road(Vector3(offset, 0.035, 0.0), Vector2(9.0, 250.0))
		_create_road(Vector3(0.0, 0.04, offset), Vector2(250.0, 9.0))
	for x in [-2, 2]:
		for z in [-2, 2]:
			var block_pos := Vector3(float(x) * 43.0, 0.0, float(z) * 43.0)
			_create_building(block_pos, rng.randf_range(10.0, 16.0), rng.randf_range(10.0, 22.0), rng.randf_range(10.0, 16.0), rng.randi_range(0, 3))


func _create_service_landmarks() -> void:
	_create_landmark_building(Vector3(78.0, 0.0, -72.0), "NEXUS HOSPITAL", Color(0.12, 0.62, 0.72), true)
	_create_landmark_building(Vector3(-78.0, 0.0, 72.0), "CITY MARKET", Color(0.88, 0.52, 0.12), false)
	_create_landmark_building(Vector3(78.0, 0.0, 72.0), "AMMO DEPOT", Color(0.72, 0.22, 0.18), false)


func _create_landmark_building(pos: Vector3, title: String, accent: Color, hospital: bool) -> void:
	var building := StaticBody3D.new()
	building.name = title.replace(" ", "_")
	building.position = pos
	var shell := MeshInstance3D.new()
	var shell_mesh := BoxMesh.new()
	shell_mesh.size = Vector3(18.0, 9.0, 13.0)
	shell.mesh = shell_mesh
	shell.position.y = 4.5
	shell.material_override = _material(Color(0.16, 0.22, 0.29), 0.7, 0.15)
	building.add_child(shell)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(18.8, 0.45, 13.8)
	roof.mesh = roof_mesh
	roof.position.y = 9.2
	roof.material_override = _material(Color(0.055, 0.085, 0.12), 0.42, 0.35)
	building.add_child(roof)
	var entrance := MeshInstance3D.new()
	var entrance_mesh := BoxMesh.new()
	entrance_mesh.size = Vector3(3.0, 4.2, 0.18)
	entrance.mesh = entrance_mesh
	entrance.position = Vector3(0.0, 2.1, 6.58)
	entrance.material_override = _glow_material(accent.darkened(0.18))
	building.add_child(entrance)
	for side in [-1.0, 1.0]:
		var window := MeshInstance3D.new()
		var window_mesh := BoxMesh.new()
		window_mesh.size = Vector3(3.2, 2.0, 0.12)
		window.mesh = window_mesh
		window.position = Vector3(side * 5.0, 5.0, 6.58)
		window.material_override = _glow_material(Color(0.18, 0.68, 0.9))
		building.add_child(window)
	var sign_mesh := MeshInstance3D.new()
	var sign_box := BoxMesh.new()
	sign_box.size = Vector3(12.0, 1.6, 0.28)
	sign_mesh.mesh = sign_box
	sign_mesh.position = Vector3(0.0, 8.0, 6.7)
	sign_mesh.material_override = _glow_material(accent)
	building.add_child(sign_mesh)
	var sign_text := Label3D.new()
	sign_text.text = title
	sign_text.font_size = 48
	sign_text.position = Vector3(0.0, 8.0, 6.9)
	sign_text.pixel_size = 0.012
	sign_text.modulate = Color.WHITE
	building.add_child(sign_text)
	if hospital:
		var cross_vertical := MeshInstance3D.new()
		var cross_v_mesh := BoxMesh.new()
		cross_v_mesh.size = Vector3(0.55, 2.4, 0.18)
		cross_vertical.mesh = cross_v_mesh
		cross_vertical.position = Vector3(6.5, 7.0, 6.75)
		cross_vertical.material_override = _glow_material(Color(0.9, 0.98, 1.0))
		building.add_child(cross_vertical)
		var cross_horizontal := MeshInstance3D.new()
		var cross_h_mesh := BoxMesh.new()
		cross_h_mesh.size = Vector3(2.4, 0.55, 0.18)
		cross_horizontal.mesh = cross_h_mesh
		cross_horizontal.position = Vector3(6.5, 7.0, 6.75)
		cross_horizontal.material_override = cross_vertical.material_override
		building.add_child(cross_horizontal)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(18.0, 9.0, 13.0)
	collision.shape = shape
	collision.position.y = 4.5
	building.add_child(collision)
	add_child(building)


func _create_shopfronts() -> void:
	# A compact pedestrian retail strip beside the central avenue.
	var shop_data := [
		["NEXUS CAFE", Color(0.08, 0.56, 0.62), Color(0.95, 0.58, 0.22)],
		["TECH HUB", Color(0.16, 0.34, 0.68), Color(0.12, 0.82, 0.94)],
		["CITY STYLE", Color(0.52, 0.18, 0.38), Color(0.96, 0.42, 0.66)]
	]
	for i in range(shop_data.size()):
		var data: Array = shop_data[i]
		_create_shopfront(Vector3(15.0 + float(i) * 9.0, 0.0, -17.0), str(data[0]), data[1], data[2])


func _create_shopfront(pos: Vector3, title: String, facade_color: Color, accent: Color) -> void:
	var shop := StaticBody3D.new()
	shop.name = "Shop_" + title.replace(" ", "_")
	shop.position = pos

	var shell := MeshInstance3D.new()
	var shell_mesh := BoxMesh.new()
	shell_mesh.size = Vector3(8.2, 5.8, 6.8)
	shell.mesh = shell_mesh
	shell.position.y = 2.9
	shell.material_override = _material(facade_color, 0.62, 0.12)
	shop.add_child(shell)

	var canopy := MeshInstance3D.new()
	var canopy_mesh := BoxMesh.new()
	canopy_mesh.size = Vector3(8.45, 0.28, 1.25)
	canopy.mesh = canopy_mesh
	canopy.position = Vector3(0.0, 3.45, 3.72)
	canopy.material_override = _material(accent, 0.34, 0.38)
	shop.add_child(canopy)

	# Full-width shop glazing and a clearly framed entrance.
	var glass := MeshInstance3D.new()
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(6.5, 2.45, 0.12)
	glass.mesh = glass_mesh
	glass.position = Vector3(-0.55, 1.95, 3.48)
	glass.material_override = _material(Color(0.035, 0.18, 0.24), 0.12, 0.82)
	shop.add_child(glass)

	var door := MeshInstance3D.new()
	var door_mesh := BoxMesh.new()
	door_mesh.size = Vector3(1.05, 2.5, 0.14)
	door.mesh = door_mesh
	door.position = Vector3(3.05, 1.95, 3.5)
	door.material_override = _material(Color(0.06, 0.13, 0.18), 0.18, 0.7)
	shop.add_child(door)

	var sign := MeshInstance3D.new()
	var sign_mesh := BoxMesh.new()
	sign_mesh.size = Vector3(6.8, 0.92, 0.2)
	sign.mesh = sign_mesh
	sign.position = Vector3(0.0, 4.65, 3.52)
	sign.material_override = _glow_material(accent)
	shop.add_child(sign)

	var lettering := Label3D.new()
	lettering.text = title
	lettering.font_size = 42
	lettering.position = Vector3(0.0, 4.58, 3.66)
	lettering.pixel_size = 0.009
	lettering.modulate = Color.WHITE
	shop.add_child(lettering)

	# Warm display windows make the retail strip readable at night.
	for x in [-2.2, 1.0]:
		var display := MeshInstance3D.new()
		var display_mesh := BoxMesh.new()
		display_mesh.size = Vector3(0.12, 0.12, 0.16)
		display.mesh = display_mesh
		display.position = Vector3(x, 0.68, 3.58)
		display.material_override = _glow_material(Color(1.0, 0.72, 0.38))
		shop.add_child(display)

	var collision := CollisionShape3D.new()
	var collision_mesh := BoxShape3D.new()
	collision_mesh.size = Vector3(8.2, 5.8, 6.8)
	collision.shape = collision_mesh
	collision.position.y = 2.9
	shop.add_child(collision)
	add_child(shop)


func _create_supply_pickups() -> void:
	var locations := [
		Vector3(72.0, 0.9, -56.0), Vector3(84.0, 0.9, -56.0),
		Vector3(-72.0, 0.9, 58.0), Vector3(-84.0, 0.9, 58.0),
		Vector3(72.0, 0.9, 58.0), Vector3(84.0, 0.9, 58.0)
	]
	for i in range(locations.size()):
		_create_supply_pickup(locations[i], "health" if i % 2 == 0 else "ammo")


func _create_supply_pickup(pos: Vector3, kind: String) -> void:
	var pickup := Area3D.new()
	pickup.name = "HealthKit" if kind == "health" else "AmmoCrate"
	pickup.position = pos
	pickup.collision_layer = 0
	pickup.collision_mask = 1
	pickup.set_meta("kind", kind)
	var box := MeshInstance3D.new()
	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.9, 0.75, 0.9)
	box.mesh = box_mesh
	box.material_override = _glow_material(Color(0.12, 0.9, 0.42) if kind == "health" else Color(1.0, 0.62, 0.12))
	pickup.add_child(box)
	var mark := MeshInstance3D.new()
	var mark_mesh := BoxMesh.new()
	mark_mesh.size = Vector3(0.18, 0.82, 0.12) if kind == "health" else Vector3(0.58, 0.12, 0.12)
	mark.mesh = mark_mesh
	mark.material_override = _material(Color.WHITE, 0.45)
	pickup.add_child(mark)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 0.72
	ring_mesh.outer_radius = 0.82
	ring.mesh = ring_mesh
	ring.rotation.x = PI * 0.5
	ring.material_override = _glow_material(Color(0.12, 0.9, 0.42) if kind == "health" else Color(1.0, 0.62, 0.12))
	pickup.add_child(ring)
	var collision := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.5
	collision.shape = sphere
	pickup.add_child(collision)
	pickup.body_entered.connect(_on_supply_collected.bind(pickup))
	add_child(pickup)
	supply_pickups.append(pickup)


func _on_supply_collected(body: Node3D, pickup: Area3D) -> void:
	if body != player or not is_instance_valid(pickup):
		return
	var kind: String = str(pickup.get_meta("kind", "ammo"))
	if kind == "health":
		health = mini(100, health + 40)
	else:
		for i in range(weapon_reserve.size()):
			weapon_reserve[i] += [45, 12, 75][i]
	supplies_collected += 1
	supply_pickups.erase(pickup)
	pickup.queue_free()
	_update_combat_hud()
	_update_hud()


func _create_city_details() -> void:
	# Crosswalks at the central intersections make the downtown streets readable.
	for lane in [-1, 0, 1]:
		for axis in [0, 1]:
			var center := Vector3(float(lane) * 34.0, 0.09, 0.0) if axis == 0 else Vector3(0.0, 0.09, float(lane) * 34.0)
			for stripe in range(7):
				var mark := MeshInstance3D.new()
				var mark_mesh := BoxMesh.new()
				mark_mesh.size = Vector3(0.72, 0.035, 2.2) if axis == 0 else Vector3(2.2, 0.035, 0.72)
				mark.mesh = mark_mesh
				var offset := (float(stripe) - 3.0) * 1.15
				mark.position = center + (Vector3(offset, 0.0, 10.0) if axis == 0 else Vector3(10.0, 0.0, offset))
				mark.material_override = _material(Color(0.82, 0.88, 0.88), 0.9)
				add_child(mark)

	# Low-poly streetlights with emissive heads; no expensive real-time lights on mobile.
	for side in [-1.0, 1.0]:
		for step in range(-3, 4):
			var pole := Node3D.new()
			var px: float = side * 11.4 if step % 2 == 0 else float(step) * 34.0
			var pz: float = float(step) * 30.0 if step % 2 == 0 else side * 11.4
			pole.position = Vector3(px, 0.0, pz)
			var stem := MeshInstance3D.new()
			var stem_mesh := CylinderMesh.new()
			stem_mesh.top_radius = 0.075
			stem_mesh.bottom_radius = 0.12
			stem_mesh.height = 5.8
			stem.mesh = stem_mesh
			stem.position.y = 2.9
			stem.material_override = _material(Color(0.12, 0.17, 0.22), 0.35, 0.75)
			pole.add_child(stem)
			var arm := MeshInstance3D.new()
			var arm_mesh := BoxMesh.new()
			arm_mesh.size = Vector3(1.1, 0.09, 0.09)
			arm.mesh = arm_mesh
			arm.position = Vector3(0.48, 5.65, 0.0)
			arm.material_override = stem.material_override
			pole.add_child(arm)
			var lamp := MeshInstance3D.new()
			var lamp_mesh := BoxMesh.new()
			lamp_mesh.size = Vector3(0.48, 0.14, 0.34)
			lamp.mesh = lamp_mesh
			lamp.position = Vector3(0.95, 5.58, 0.0)
			lamp.material_override = _glow_material(Color(1.0, 0.78, 0.42))
			pole.add_child(lamp)
			add_child(pole)

	# Small green traffic islands and benches create a few visual landmarks.
	for spot in [Vector3(12.0, 0.0, 12.0), Vector3(-12.0, 0.0, -12.0)]:
		var planter := MeshInstance3D.new()
		var planter_mesh := BoxMesh.new()
		planter_mesh.size = Vector3(3.2, 0.55, 2.0)
		planter.mesh = planter_mesh
		planter.position = spot + Vector3(0.0, 0.28, 0.0)
		planter.material_override = _material(Color(0.12, 0.22, 0.18), 0.9)
		add_child(planter)
		var shrub := MeshInstance3D.new()
		var shrub_mesh := SphereMesh.new()
		shrub_mesh.radius = 0.78
		shrub_mesh.height = 1.2
		shrub.mesh = shrub_mesh
		shrub.position = spot + Vector3(0.0, 1.0, 0.0)
		shrub.material_override = _material(Color(0.08, 0.34, 0.22), 0.95)
		add_child(shrub)


	# Bus shelters, route pylons and litter bins make the outer avenues feel lived-in.
	_create_bus_stop(Vector3(13.2, 0.0, 45.0), 0.0, "NORTH LOOP")
	_create_bus_stop(Vector3(-45.0, 0.0, -13.2), PI * 0.5, "DOWNTOWN")
	_create_bus_stop(Vector3(45.0, 0.0, 81.0), 0.0, "MARKET ST")
	_create_bus_stop(Vector3(-81.0, 0.0, 45.0), PI * 0.5, "HOSPITAL")


func _create_street_surface_details() -> void:
	# Raised, metallic manhole covers and drainage grates add close-up street depth.
	var iron_material := _material(Color(0.12, 0.16, 0.19), 0.72, 0.78)
	var inset_material := _material(Color(0.035, 0.05, 0.06), 0.88, 0.28)
	var grate_material := _material(Color(0.20, 0.25, 0.27), 0.58, 0.82)
	for ix in [-1, 0, 1]:
		for iz in [-1, 0, 1]:
			var junction := Vector3(float(ix) * 34.0, 0.0, float(iz) * 34.0)
			if ix == 0 and iz == 0:
				continue
			var cover := Node3D.new()
			cover.name = "StreetManhole"
			cover.position = junction + Vector3(6.2, 0.075, 6.2)
			var rim := MeshInstance3D.new()
			var rim_mesh := TorusMesh.new()
			rim_mesh.inner_radius = 0.48
			rim_mesh.outer_radius = 0.58
			rim.mesh = rim_mesh
			rim.material_override = iron_material
			cover.add_child(rim)
			var plate := MeshInstance3D.new()
			var plate_mesh := CylinderMesh.new()
			plate_mesh.top_radius = 0.47
			plate_mesh.bottom_radius = 0.47
			plate_mesh.height = 0.055
			plate.mesh = plate_mesh
			plate.material_override = inset_material
			cover.add_child(plate)
			for slot in range(5):
				var groove := MeshInstance3D.new()
				var groove_mesh := BoxMesh.new()
				groove_mesh.size = Vector3(0.055, 0.018, 0.58)
				groove.mesh = groove_mesh
				groove.position = Vector3((float(slot) - 2.0) * 0.14, 0.04, 0.0)
				groove.material_override = grate_material
				cover.add_child(groove)
			add_child(cover)

	# Drainage channels sit beside the curbs rather than floating on the road.
	for side in [-1.0, 1.0]:
		for segment in range(-3, 4):
			var drain := MeshInstance3D.new()
			var drain_mesh := BoxMesh.new()
			drain_mesh.size = Vector3(0.72, 0.045, 0.24)
			drain.mesh = drain_mesh
			drain.position = Vector3(float(segment) * 34.0, 0.095, side * 9.18)
			drain.material_override = grate_material
			add_child(drain)
			for bar in range(4):
				var slot := MeshInstance3D.new()
				var slot_mesh := BoxMesh.new()
				slot_mesh.size = Vector3(0.045, 0.018, 0.19)
				slot.mesh = slot_mesh
				slot.position = drain.position + Vector3((float(bar) - 1.5) * 0.16, 0.03, 0.0)
				slot.material_override = inset_material
				add_child(slot)

	# Short reflective bollards protect the pedestrian corners.
	for corner in [Vector3(-9.6, 0.0, -9.6), Vector3(9.6, 0.0, -9.6), Vector3(-9.6, 0.0, 9.6), Vector3(9.6, 0.0, 9.6)]:
		for offset in [-1.0, 1.0]:
			var bollard := MeshInstance3D.new()
			var bollard_mesh := CylinderMesh.new()
			bollard_mesh.top_radius = 0.10
			bollard_mesh.bottom_radius = 0.14
			bollard_mesh.height = 0.82
			bollard.mesh = bollard_mesh
			bollard.position = corner + Vector3(offset * 0.42, 0.41, 0.0)
			bollard.material_override = iron_material
			add_child(bollard)
			var reflective_band := MeshInstance3D.new()
			var band_mesh := CylinderMesh.new()
			band_mesh.top_radius = 0.105
			band_mesh.bottom_radius = 0.105
			band_mesh.height = 0.12
			reflective_band.mesh = band_mesh
			reflective_band.position = bollard.position + Vector3(0.0, 0.16, 0.0)
			reflective_band.material_override = _glow_material(Color(0.16, 0.72, 0.9))
			add_child(reflective_band)


func _create_bus_stop(pos: Vector3, facing: float, route_name: String) -> void:
	var stop := Node3D.new()
	stop.name = "BusStop_" + route_name.replace(" ", "_")
	stop.position = pos
	stop.rotation.y = facing

	var frame_material := _material(Color(0.075, 0.12, 0.16), 0.38, 0.7)
	var glass_material := _material(Color(0.12, 0.42, 0.52, 0.42), 0.12, 0.15)
	glass_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(4.8, 0.18, 2.0)
	roof.mesh = roof_mesh
	roof.position = Vector3(0.0, 2.75, 0.0)
	roof.material_override = frame_material
	stop.add_child(roof)

	for x in [-2.25, 2.25]:
		for z in [-0.82, 0.82]:
			var support := MeshInstance3D.new()
			var support_mesh := BoxMesh.new()
			support_mesh.size = Vector3(0.12, 2.7, 0.12)
			support.mesh = support_mesh
			support.position = Vector3(x, 1.35, z)
			support.material_override = frame_material
			stop.add_child(support)

	for x in [-2.18, 2.18]:
		var panel := MeshInstance3D.new()
		var panel_mesh := BoxMesh.new()
		panel_mesh.size = Vector3(0.045, 2.35, 1.55)
		panel.mesh = panel_mesh
		panel.position = Vector3(x, 1.35, 0.0)
		panel.material_override = glass_material
		stop.add_child(panel)

	var bench := MeshInstance3D.new()
	var bench_mesh := BoxMesh.new()
	bench_mesh.size = Vector3(2.8, 0.14, 0.48)
	bench.mesh = bench_mesh
	bench.position = Vector3(0.0, 0.72, 0.28)
	bench.material_override = _material(Color(0.22, 0.34, 0.39), 0.72)
	stop.add_child(bench)

	var route_board := MeshInstance3D.new()
	var board_mesh := BoxMesh.new()
	board_mesh.size = Vector3(1.45, 0.72, 0.12)
	route_board.mesh = board_mesh
	route_board.position = Vector3(0.0, 2.0, -0.9)
	route_board.material_override = _glow_material(Color(0.04, 0.48, 0.62))
	stop.add_child(route_board)

	var route_text := Label3D.new()
	route_text.text = route_name
	route_text.font_size = 32
	route_text.position = Vector3(0.0, 2.0, -0.82)
	route_text.pixel_size = 0.006
	route_text.modulate = Color.WHITE
	stop.add_child(route_text)

	var bin := MeshInstance3D.new()
	var bin_mesh := CylinderMesh.new()
	bin_mesh.top_radius = 0.25
	bin_mesh.bottom_radius = 0.3
	bin_mesh.height = 0.72
	bin.mesh = bin_mesh
	bin.position = Vector3(2.9, 0.36, 0.55)
	bin.material_override = _material(Color(0.12, 0.2, 0.22), 0.85)
	stop.add_child(bin)
	add_child(stop)


func _create_traffic_signals() -> void:
	# Decorative, low-cost traffic signal props at the downtown junctions.
	# Emissive meshes provide readability without adding real-time point lights.
	var signal_positions := [
		Vector3(-10.2, 0.0, -10.2), Vector3(10.2, 0.0, -10.2),
		Vector3(-10.2, 0.0, 10.2), Vector3(10.2, 0.0, 10.2)
	]
	for i in range(signal_positions.size()):
		var traffic_signal := Node3D.new()
		traffic_signal.name = "Downtown_TrafficSignal_%02d" % i
		traffic_signal.position = signal_positions[i]
		var post := MeshInstance3D.new()
		var post_mesh := CylinderMesh.new()
		post_mesh.top_radius = 0.075
		post_mesh.bottom_radius = 0.11
		post_mesh.height = 4.4
		post.mesh = post_mesh
		post.position.y = 2.2
		post.material_override = _material(Color(0.12, 0.16, 0.20), 0.38, 0.72)
		traffic_signal.add_child(post)
		var housing := MeshInstance3D.new()
		var housing_mesh := BoxMesh.new()
		housing_mesh.size = Vector3(0.72, 1.72, 0.48)
		housing.mesh = housing_mesh
		housing.position = Vector3(0.0, 4.35, 0.0)
		housing.material_override = _material(Color(0.025, 0.035, 0.045), 0.28, 0.82)
		traffic_signal.add_child(housing)
		var lamp_colors := [
			Color(1.0, 0.12, 0.08),
			Color(1.0, 0.68, 0.12),
			Color(0.12, 0.92, 0.38)
		]
		for lamp_index in range(lamp_colors.size()):
			var lamp := MeshInstance3D.new()
			var lamp_mesh := SphereMesh.new()
			lamp_mesh.radius = 0.19
			lamp_mesh.height = 0.38
			lamp.mesh = lamp_mesh
			lamp.position = Vector3(0.0, 4.88 - float(lamp_index) * 0.53, 0.255)
			lamp.material_override = _glow_material(lamp_colors[lamp_index] if lamp_index == (i % 3) else lamp_colors[lamp_index].darkened(0.72))
			traffic_signal.add_child(lamp)
		add_child(traffic_signal)


	# A slow, continuous day/night cycle changes the sky, ambient fill and sun tint.
func _create_weather_system() -> void:
	# A compact GPU rain emitter keeps the weather effect affordable on phones.
	var rain := GPUParticles3D.new()
	rain.name = "DynamicRain"
	rain.amount = 420 if OS.has_feature("mobile") else 900
	rain.lifetime = 1.35
	rain.emitting = false
	rain.visibility_aabb = AABB(Vector3(-32.0, -24.0, -32.0), Vector3(64.0, 48.0, 64.0))
	var process_material := ParticleProcessMaterial.new()
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(24.0, 10.0, 24.0)
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.gravity = Vector3(0.0, -24.0, 0.0)
	process_material.initial_velocity_min = 22.0
	process_material.initial_velocity_max = 30.0
	process_material.scale_min = 0.035
	process_material.scale_max = 0.055
	rain.process_material = process_material
	var streak := BoxMesh.new()
	streak.size = Vector3(0.025, 0.42, 0.025)
	var streak_material := StandardMaterial3D.new()
	streak_material.albedo_color = Color(0.48, 0.68, 0.82, 0.72)
	streak_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	streak_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	streak.material = streak_material
	rain.draw_pass_1 = streak
	add_child(rain)
	weather_particles = rain
	var layer := CanvasLayer.new()
	layer.name = "WeatherHUD"
	layer.layer = 8
	add_child(layer)
	weather_label = Label.new()
	weather_label.position = Vector2(22.0, 170.0)
	weather_label.add_theme_font_size_override("font_size", 18)
	weather_label.add_theme_color_override("font_color", Color(0.72, 0.88, 1.0))
	weather_label.text = "WEATHER // CLEAR"
	layer.add_child(weather_label)


func _update_weather(delta: float) -> void:
	weather_clock += delta
	# Rotate between clear skies and rain on a predictable, lightweight cycle.
	if weather_clock >= 95.0:
		weather_clock = 0.0
		weather_is_raining = not weather_is_raining
		weather_target = 1.0 if weather_is_raining else 0.0
	weather_intensity = move_toward(weather_intensity, weather_target, delta * 0.12)
	if weather_particles != null:
		weather_particles.emitting = weather_intensity > 0.03
		if is_instance_valid(player):
			weather_particles.global_position = player.global_position + Vector3(0.0, 13.0, 0.0)
	if city_environment != null:
		# Blend rain into the day/night lighting instead of overwriting its current brightness.
		var daylight := clampf(sin(day_clock * TAU - PI * 0.5) * 0.82 + 0.28, 0.08, 1.0)
		var clear_ambient := lerpf(0.28, 0.82, daylight)
		var rainy_ambient := lerpf(0.20, 0.58, daylight)
		city_environment.ambient_light_energy = lerpf(clear_ambient, rainy_ambient, weather_intensity)
		city_environment.fog_enabled = not OS.has_feature("mobile") and weather_intensity > 0.12
		city_environment.fog_density = lerpf(0.0011, 0.0032, weather_intensity)
	if city_sun != null:
		var sun_daylight := clampf(sin(day_clock * TAU - PI * 0.5) * 0.82 + 0.28, 0.08, 1.0)
		city_sun.light_energy = lerpf(0.12, 1.45, sun_daylight) * (1.0 - weather_intensity * 0.12)
	for road_material in wet_road_materials:
		if road_material != null:
			road_material.roughness = lerpf(0.94, 0.24, weather_intensity)
			road_material.metallic = lerpf(0.0, 0.22, weather_intensity)
			road_material.albedo_color = Color(0.055, 0.075, 0.09).lerp(Color(0.035, 0.055, 0.075), weather_intensity)
	if weather_label != null:
		weather_label.text = "WEATHER // " + ("RAIN" if weather_intensity > 0.35 else "CLEAR")


func _update_day_night(delta: float) -> void:
	if day_cycle_enabled:
		day_clock = fposmod(day_clock + delta / 420.0, 1.0)
	var sun_angle := day_clock * TAU - PI * 0.5
	var daylight := clampf(sin(sun_angle) * 0.82 + 0.28, 0.08, 1.0)
	if city_sun != null:
		city_sun.rotation_degrees = Vector3(-rad_to_deg(sun_angle), -32.0, 0.0)
		city_sun.light_energy = lerpf(0.12, 1.45, daylight)
		city_sun.light_color = Color(1.0, 0.72, 0.52).lerp(Color(1.0, 0.96, 0.86), daylight)
	if city_environment != null:
		city_environment.ambient_light_color = Color(0.055, 0.09, 0.18).lerp(Color(0.56, 0.68, 0.82), daylight)
		city_environment.ambient_light_energy = lerpf(0.28, 0.82, daylight)
	if city_sky_material != null:
		city_sky_material.sky_top_color = Color(0.008, 0.018, 0.07).lerp(Color(0.10, 0.34, 0.62), daylight)
		city_sky_material.sky_horizon_color = Color(0.18, 0.12, 0.22).lerp(Color(0.60, 0.72, 0.78), daylight)
		city_sky_material.ground_bottom_color = Color(0.012, 0.018, 0.035).lerp(Color(0.08, 0.12, 0.12), daylight)
		city_sky_material.ground_horizon_color = Color(0.12, 0.10, 0.16).lerp(Color(0.28, 0.36, 0.32), daylight)


func _create_pedestrians() -> void:
	# Ambient city residents use lightweight procedural characters for mobile performance.
	var outfits := [Color(0.16, 0.48, 0.72), Color(0.72, 0.28, 0.18), Color(0.22, 0.58, 0.34), Color(0.52, 0.34, 0.68), Color(0.72, 0.58, 0.22)]
	for i in range(10):
		var npc := Node3D.new()
		npc.name = "CityPedestrian_%02d" % i
		var side := -1.0 if i % 2 == 0 else 1.0
		var street := float((i % 5) - 2) * 34.0
		npc.position = Vector3(side * 12.7, 0.0, street + rng.randf_range(-7.0, 7.0))
		npc.set_meta("walk_axis", Vector3(0.0, 0.0, 1.0) if i % 2 == 0 else Vector3(1.0, 0.0, 0.0))
		npc.set_meta("walk_sign", 1.0 if i % 3 == 0 else -1.0)
		npc.set_meta("walk_speed", rng.randf_range(1.0, 1.65))
		npc.set_meta("walk_limit", 13.0)
		npc.set_meta("walk_origin", npc.position)
		npc.set_meta("walk_phase", rng.randf_range(0.0, TAU))
		var torso := MeshInstance3D.new()
		var torso_mesh := CapsuleMesh.new()
		torso_mesh.radius = 0.32
		torso_mesh.height = 1.25
		torso.mesh = torso_mesh
		torso.position.y = 0.95
		torso.material_override = _material(outfits[i % outfits.size()], 0.62)
		npc.add_child(torso)
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.23
		head.mesh = head_mesh
		head.position.y = 1.72
		head.material_override = _material(Color(0.68, 0.48, 0.34), 0.82)
		npc.add_child(head)
		var legs := MeshInstance3D.new()
		legs.name = "LegsMesh"
		var leg_mesh := BoxMesh.new()
		leg_mesh.size = Vector3(0.48, 0.62, 0.25)
		legs.mesh = leg_mesh
		legs.position = Vector3(0.0, 0.34, 0.0)
		legs.material_override = _material(Color(0.10, 0.14, 0.20), 0.9)
		npc.add_child(legs)
		# Use the imported animated character asset for half the crowd; retain
		# lightweight procedural pedestrians for the remaining mobile-friendly mix.
		if i % 3 == 0 and ResourceLoader.exists(HERO_MODEL_PATH):
			var crowd_animator := _attach_animated_character(npc, rng.randf_range(0.82, 0.90), "walk")
			if crowd_animator != null:
				torso.visible = false
				head.visible = false
				legs.visible = false
				npc.set_meta("animated_crowd_member", true)
		add_child(npc)
		pedestrians.append(npc)


func _update_pedestrians(delta: float) -> void:
	for npc in pedestrians:
		if not is_instance_valid(npc):
			continue
		var axis: Vector3 = npc.get_meta("walk_axis", Vector3.FORWARD)
		var sign_value: float = float(npc.get_meta("walk_sign", 1.0))
		var speed: float = float(npc.get_meta("walk_speed", 1.2))
		var origin: Vector3 = npc.get_meta("walk_origin", npc.position)
		var limit: float = float(npc.get_meta("walk_limit", 13.0))
		npc.position += axis * sign_value * speed * delta
		var travelled := (npc.position - origin).dot(axis)
		if absf(travelled) >= limit:
			npc.set_meta("walk_sign", -sign_value)
			npc.rotation.y = PI if sign_value > 0.0 else 0.0
		var phase := float(npc.get_meta("walk_phase", 0.0)) + delta * speed * 5.0
		npc.set_meta("walk_phase", phase)
		var legs := npc.get_node_or_null("LegsMesh") as MeshInstance3D
		if legs != null:
			legs.rotation.x = sin(phase) * 0.12


func _create_ambient_traffic() -> void:
	# Cars circulate on the outer avenues; they are visual traffic, separate from player vehicles.
	for i in range(6):
		var car := _make_car(i + 1)
		var axis := Vector3.RIGHT if i % 2 == 0 else Vector3.FORWARD
		var lane := -5.0 if i % 3 == 0 else 5.0
		if axis.x != 0.0:
			car.position = Vector3(rng.randf_range(-112.0, 112.0), 0.0, lane)
		else:
			car.position = Vector3(lane, 0.0, rng.randf_range(-112.0, 112.0))
		var direction := 1.0 if i % 3 == 0 else -1.0
		car.set_meta("traffic_axis", axis)
		car.set_meta("traffic_direction", direction)
		car.set_meta("traffic_speed", rng.randf_range(5.0, 8.0))
		car.rotation.y = (PI * 0.5 if direction > 0.0 else -PI * 0.5) if axis.x != 0.0 else (0.0 if direction > 0.0 else PI)
		add_child(car)
		ambient_traffic.append(car)


func _update_ambient_traffic(delta: float) -> void:
	for car in ambient_traffic:
		if not is_instance_valid(car):
			continue
		var axis: Vector3 = car.get_meta("traffic_axis", Vector3.FORWARD)
		var direction: float = float(car.get_meta("traffic_direction", 1.0))
		var speed: float = float(car.get_meta("traffic_speed", 6.0))
		car.position += axis * direction * speed * delta
		var coordinate := car.position.x if axis.x != 0.0 else car.position.z
		if absf(coordinate) > 124.0:
			if axis.x != 0.0:
				car.position.x = -signf(coordinate) * 122.0
			else:
				car.position.z = -signf(coordinate) * 122.0


func _create_road(pos: Vector3, size: Vector2) -> void:
	# Raised sidewalks and concrete curbs give every avenue a readable street profile.
	var horizontal := size.x > size.y
	for side in [-1.0, 1.0]:
		var sidewalk := MeshInstance3D.new()
		var sidewalk_mesh := BoxMesh.new()
		sidewalk_mesh.size = Vector3(size.x + (5.2 if horizontal else 0.0), 0.16, 2.6) if horizontal else Vector3(2.6, 0.16, size.y + 5.2)
		sidewalk.mesh = sidewalk_mesh
		sidewalk.position = pos + (Vector3(0.0, 0.02, side * (size.y * 0.5 + 1.3)) if horizontal else Vector3(side * (size.x * 0.5 + 1.3), 0.02, 0.0))
		sidewalk.material_override = _material(Color(0.30, 0.34, 0.36), 0.96)
		add_child(sidewalk)
		var curb := MeshInstance3D.new()
		var curb_mesh := BoxMesh.new()
		curb_mesh.size = Vector3(size.x + (0.35 if horizontal else 0.0), 0.28, 0.22) if horizontal else Vector3(0.22, 0.28, size.y + 0.35)
		curb.mesh = curb_mesh
		curb.position = pos + (Vector3(0.0, 0.12, side * (size.y * 0.5 + 0.08)) if horizontal else Vector3(side * (size.x * 0.5 + 0.08), 0.12, 0.0))
		curb.material_override = _material(Color(0.52, 0.56, 0.57), 0.9)
		add_child(curb)
	var road := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(size.x, 0.06, size.y)
	road.mesh = mesh
	road.position = pos
	var road_material := _material(Color(0.055, 0.075, 0.09), 0.94)
	road.material_override = road_material
	wet_road_materials.append(road_material)
	add_child(road)
	# Broken lane markers, kept as few meshes for mobile rendering.
	if size.x < size.y:
		for z in range(-8, 9):
			var dash := MeshInstance3D.new()
			var dash_mesh := BoxMesh.new()
			dash_mesh.size = Vector3(0.16, 0.025, 3.0)
			dash.mesh = dash_mesh
			dash.position = pos + Vector3(0.0, 0.05, float(z) * 10.0)
			dash.material_override = _material(Color(0.82, 0.78, 0.55))
			add_child(dash)
	else:
		for x in range(-8, 9):
			var dash := MeshInstance3D.new()
			var dash_mesh := BoxMesh.new()
			dash_mesh.size = Vector3(3.0, 0.025, 0.16)
			dash.mesh = dash_mesh
			dash.position = pos + Vector3(float(x) * 10.0, 0.05, 0.0)
			dash.material_override = _material(Color(0.82, 0.78, 0.55))
			add_child(dash)


func _add_rooftop_architecture(building: Node3D, width: float, height: float, depth: float) -> void:
	# Lightweight rooftop silhouettes add recognizable detail to both GLB and fallback buildings.
	var roof_material := _material(Color(0.055, 0.085, 0.12), 0.48, 0.42)
	var trim_material := _material(Color(0.20, 0.29, 0.36), 0.38, 0.62)
	for side in [-1.0, 1.0]:
		var parapet := MeshInstance3D.new()
		var parapet_mesh := BoxMesh.new()
		parapet_mesh.size = Vector3(width + 0.24, 0.34, 0.18)
		parapet.mesh = parapet_mesh
		parapet.position = Vector3(0.0, height + 0.18, side * depth * 0.5)
		parapet.material_override = trim_material
		building.add_child(parapet)
	for unit in range(2):
		var hvac := MeshInstance3D.new()
		var hvac_mesh := BoxMesh.new()
		hvac_mesh.size = Vector3(minf(width * 0.24, 2.6), 0.72, minf(depth * 0.30, 2.0))
		hvac.mesh = hvac_mesh
		hvac.position = Vector3((float(unit) - 0.5) * minf(width * 0.42, 4.0), height + 0.52, 0.0)
		hvac.material_override = roof_material
		building.add_child(hvac)
		var vent := MeshInstance3D.new()
		var vent_mesh := BoxMesh.new()
		vent_mesh.size = Vector3(hvac_mesh.size.x * 0.72, 0.06, hvac_mesh.size.z * 0.72)
		vent.mesh = vent_mesh
		vent.position = hvac.position + Vector3(0.0, 0.39, 0.0)
		vent.material_override = trim_material
		building.add_child(vent)
	var antenna := MeshInstance3D.new()
	var antenna_mesh := CylinderMesh.new()
	antenna_mesh.top_radius = 0.025
	antenna_mesh.bottom_radius = 0.045
	antenna_mesh.height = 1.8
	antenna.mesh = antenna_mesh
	antenna.position = Vector3(width * 0.28, height + 1.0, depth * 0.24)
	antenna.material_override = trim_material
	building.add_child(antenna)


func _add_imported_building_facade_details(building: Node3D, width: float, height: float, depth: float) -> void:
	# Add a restrained architectural glazing grid to imported building meshes.
	# MultiMesh keeps the extra facade detail inexpensive on Android.
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.055, 0.16, 0.23, 0.92)
	glass.metallic = 0.38
	glass.roughness = 0.16
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var frame := _material(Color(0.12, 0.18, 0.22), 0.42, 0.48)
	var columns := clampi(int(width / 3.2), 2, 5)
	var floors := clampi(int(height / 3.3), 2, 9)
	var pane := BoxMesh.new()
	pane.size = Vector3(minf(1.35, width / float(columns) * 0.62), 1.55, 0.075)
	var frame_mesh := BoxMesh.new()
	frame_mesh.size = Vector3(pane.size.x + 0.12, pane.size.y + 0.12, 0.10)
	var glass_multi := MultiMesh.new()
	glass_multi.transform_format = MultiMesh.TRANSFORM_3D
	glass_multi.mesh = pane
	var frame_multi := MultiMesh.new()
	frame_multi.transform_format = MultiMesh.TRANSFORM_3D
	frame_multi.mesh = frame_mesh
	var transforms: Array[Transform3D] = []
	for floor_index in range(floors):
		var y := 2.0 + float(floor_index) * ((height - 3.0) / float(maxi(1, floors - 1)))
		if y > height - 1.0:
			continue
		for column_index in range(columns):
			var x := (float(column_index) - float(columns - 1) * 0.5) * (width / float(columns))
			for face in [-1.0, 1.0]:
				var front_pos := Vector3(x, y, face * (depth * 0.5 + 0.055))
				transforms.append(Transform3D(Basis.IDENTITY, front_pos))
				var side_pos := Vector3(face * (width * 0.5 + 0.055), y, x * depth / width)
				transforms.append(Transform3D(Basis(Vector3.UP, PI * 0.5), side_pos))
	glass_multi.instance_count = transforms.size()
	frame_multi.instance_count = transforms.size()
	for index in range(transforms.size()):
		glass_multi.set_instance_transform(index, transforms[index])
		frame_multi.set_instance_transform(index, transforms[index])
	var glass_instance := MultiMeshInstance3D.new()
	glass_instance.name = "FacadeGlass"
	glass_instance.multimesh = glass_multi
	glass_instance.material_override = glass
	building.add_child(glass_instance)
	var frame_instance := MultiMeshInstance3D.new()
	frame_instance.name = "FacadeWindowFrames"
	frame_instance.multimesh = frame_multi
	frame_instance.material_override = frame
	building.add_child(frame_instance)
	# Continuous floor bands and corner piers make the facade read as architecture.
	for floor_index in range(floors + 1):
		var band := MeshInstance3D.new()
		var band_mesh := BoxMesh.new()
		band_mesh.size = Vector3(width + 0.10, 0.10, depth + 0.10)
		band.mesh = band_mesh
		band.position.y = minf(height - 0.08, 1.1 + float(floor_index) * (height / float(maxi(1, floors))))
		band.material_override = frame
		building.add_child(band)


func _create_building(pos: Vector3, width: float, height: float, depth: float, style: int) -> void:
	var building := Node3D.new()
	building.position = pos
	building.name = "CityBuilding"
	var model_index := rng.randi_range(0, CITY_BUILDING_PATHS.size() - 1)
	var model_path: String = CITY_BUILDING_PATHS[model_index]
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			var model := packed.instantiate() as Node3D
			if model != null:
				var scale_factor: float = height / CITY_BUILDING_SOURCE_HEIGHTS[model_index]
				model.scale = Vector3.ONE * scale_factor
				building.add_child(model)
				var collision := StaticBody3D.new()
				var shape := CollisionShape3D.new()
				var box_shape := BoxShape3D.new()
				box_shape.size = Vector3(
					CITY_BUILDING_SOURCE_WIDTHS[model_index] * scale_factor,
					height,
					CITY_BUILDING_SOURCE_DEPTHS[model_index] * scale_factor
				)
				shape.shape = box_shape
				shape.position.y = height * 0.5
				collision.add_child(shape)
				building.add_child(collision)
				building.set_meta("vehicle_half_extents", Vector2(CITY_BUILDING_SOURCE_WIDTHS[model_index] * scale_factor * 0.5, CITY_BUILDING_SOURCE_DEPTHS[model_index] * scale_factor * 0.5))
				var actual_width: float = CITY_BUILDING_SOURCE_WIDTHS[model_index] * scale_factor
				var actual_depth: float = CITY_BUILDING_SOURCE_DEPTHS[model_index] * scale_factor
				_add_imported_building_facade_details(building, actual_width, height, actual_depth)
				_add_rooftop_architecture(building, actual_width, height, actual_depth)
				add_child(building)
				buildings.append(building)
				return

	# Procedural fallback keeps the city playable if an optional model is missing.
	building.set_meta("vehicle_half_extents", Vector2(width * 0.5, depth * 0.5))
	var palettes := [Color(0.20, 0.29, 0.38), Color(0.38, 0.31, 0.25), Color(0.24, 0.36, 0.36), Color(0.34, 0.34, 0.43)]
	var facade := _material(palettes[style], 0.58, 0.18)
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(width, height, depth)
	body.mesh = box
	body.position.y = height * 0.5
	body.material_override = facade
	building.add_child(body)
	var roof := MeshInstance3D.new()
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(width + 0.5, 0.35, depth + 0.5)
	roof.mesh = roof_mesh
	roof.position.y = height + 0.17
	roof.material_override = _material(Color(0.07, 0.11, 0.16), 0.4, 0.35)
	building.add_child(roof)
	var window_mat := _glow_material(Color(0.28, 0.72, 0.92))
	var rows := int(height / 3.2)
	var columns := int(width / 2.4)
	for row in range(rows):
		for col in range(columns):
			for side in [-1.0, 1.0]:
				var window := MeshInstance3D.new()
				var win_mesh := BoxMesh.new()
				win_mesh.size = Vector3(0.9, 1.25, 0.07)
				window.mesh = win_mesh
				window.position = Vector3((float(col) - float(columns - 1) * 0.5) * 2.0, 2.0 + float(row) * 3.0, side * (depth * 0.5 + 0.045))
				window.material_override = window_mat if rng.randf() > 0.22 else _material(Color(0.055, 0.09, 0.13))
				building.add_child(window)
			# Matching glass panels on the perpendicular facades add depth to each block.
			for side in [-1.0, 1.0]:
				var side_window := MeshInstance3D.new()
				var side_mesh := BoxMesh.new()
				side_mesh.size = Vector3(0.07, 1.25, 0.9)
				side_window.mesh = side_mesh
				side_window.position = Vector3(side * (width * 0.5 + 0.045), 2.0 + float(row) * 3.0, (float(col) - float(columns - 1) * 0.5) * 2.0)
				side_window.material_override = window_mat if rng.randf() > 0.22 else _material(Color(0.055, 0.09, 0.13))
				building.add_child(side_window)
	# Architectural corner fins and rooftop service units break up the flat silhouettes.
	for side_x in [-1.0, 1.0]:
		for side_z in [-1.0, 1.0]:
			var fin := MeshInstance3D.new()
			var fin_mesh := BoxMesh.new()
			fin_mesh.size = Vector3(0.22, height, 0.22)
			fin.mesh = fin_mesh
			fin.position = Vector3(side_x * (width * 0.5 - 0.12), height * 0.5, side_z * (depth * 0.5 - 0.12))
			fin.material_override = _material(Color(0.09, 0.14, 0.19), 0.46, 0.28)
			building.add_child(fin)
	for unit in range(2):
		var rooftop_unit := MeshInstance3D.new()
		var unit_mesh := BoxMesh.new()
		unit_mesh.size = Vector3(1.35, 0.72, 1.0)
		rooftop_unit.mesh = unit_mesh
		rooftop_unit.position = Vector3((float(unit) - 0.5) * minf(width * 0.45, 2.4), height + 0.52, 0.0)
		rooftop_unit.material_override = _material(Color(0.12, 0.17, 0.21), 0.72)
		building.add_child(rooftop_unit)
	_add_rooftop_architecture(building, width, height, depth)
	var collision := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(width, height, depth)
	shape.shape = box_shape
	shape.position.y = height * 0.5
	collision.add_child(shape)
	building.add_child(collision)
	add_child(building)
	buildings.append(building)

func _create_cars() -> void:
	var car_positions := [Vector3(5.5, 0.0, 16.0), Vector3(-5.5, 0.0, -17.0), Vector3(17.0, 0.0, 5.5), Vector3(-17.0, 0.0, -5.5)]
	for i in range(car_positions.size()):
		var car := _make_car(i)
		car.position = car_positions[i]
		car.rotation.y = 0.0 if i < 2 else PI * 0.5
		add_child(car)
		vehicles.append(car)
	active_vehicle = vehicles[0]


func _make_car(index: int) -> Node3D:
	var car := Node3D.new()
	var vehicle_classes := ["SUPERCAR", "SPORT_COUPE", "SEDAN", "SUV"]
	var vehicle_class: String = vehicle_classes[posmod(index, vehicle_classes.size())]
	car.name = "NEXUS_%s_%d" % [vehicle_class, index]
	car.set_meta("vehicle_class", vehicle_class)
	var model_path: String = SPORT_CAR_PATHS[posmod(index, SPORT_CAR_PATHS.size())]
	if ResourceLoader.exists(model_path):
		var packed := load(model_path) as PackedScene
		if packed != null:
			var model := packed.instantiate() as Node3D
			if model != null:
				model.scale = Vector3.ONE
				car.add_child(model)
				return car

	# Procedural fallback remains available when an optional vehicle asset is missing.
	var colors := [Color(0.82, 0.12, 0.12), Color(0.06, 0.34, 0.78), Color(0.12, 0.58, 0.42), Color(0.82, 0.58, 0.10)]
	var paint := _material(colors[index % colors.size()], 0.24, 0.62)
	var chassis := MeshInstance3D.new()
	var chassis_mesh := BoxMesh.new()
	chassis_mesh.size = Vector3(2.0, 0.62, 4.1)
	chassis.mesh = chassis_mesh
	chassis.position.y = 0.72
	chassis.material_override = paint
	car.add_child(chassis)
	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.55, 0.72, 2.0)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0.0, 1.36, -0.12)
	cabin.material_override = _material(Color(0.055, 0.16, 0.23), 0.16, 0.35)
	car.add_child(cabin)
	for side in [-1.0, 1.0]:
		for axle in [-1.35, 1.35]:
			var wheel := MeshInstance3D.new()
			var wheel_mesh := CylinderMesh.new()
			wheel_mesh.top_radius = 0.43
			wheel_mesh.bottom_radius = 0.43
			wheel_mesh.height = 0.28
			wheel.mesh = wheel_mesh
			wheel.rotation.z = PI * 0.5
			wheel.position = Vector3(side * 1.02, 0.48, axle)
			wheel.material_override = _material(Color(0.018, 0.022, 0.028), 0.92)
			car.add_child(wheel)
			var rim := MeshInstance3D.new()
			var rim_mesh := CylinderMesh.new()
			rim_mesh.top_radius = 0.22
			rim_mesh.bottom_radius = 0.22
			rim_mesh.height = 0.30
			rim.mesh = rim_mesh
			rim.rotation.z = PI * 0.5
			rim.position = Vector3(side * 1.18, 0.48, axle)
			rim.material_override = _material(Color(0.42, 0.52, 0.58), 0.22, 0.82)
			car.add_child(rim)
	# Glass roof, front/rear bumpers, bright LED headlamps and red tail lamps.
	var windshield := MeshInstance3D.new()
	var glass_mesh := BoxMesh.new()
	glass_mesh.size = Vector3(1.38, 0.48, 0.08)
	windshield.mesh = glass_mesh
	windshield.position = Vector3(0.0, 1.48, -0.91)
	windshield.rotation.x = -0.34
	windshield.material_override = _material(Color(0.025, 0.11, 0.16), 0.12, 0.88)
	car.add_child(windshield)
	var rear_glass := MeshInstance3D.new()
	rear_glass.mesh = glass_mesh
	rear_glass.position = Vector3(0.0, 1.48, 0.70)
	rear_glass.rotation.x = 0.34
	rear_glass.material_override = windshield.material_override
	car.add_child(rear_glass)
	for side in [-1.0, 1.0]:
		var headlamp := MeshInstance3D.new()
		var lamp_mesh := BoxMesh.new()
		lamp_mesh.size = Vector3(0.42, 0.13, 0.08)
		headlamp.mesh = lamp_mesh
		headlamp.position = Vector3(side * 0.62, 0.78, -2.08)
		headlamp.material_override = _glow_material(Color(0.72, 0.92, 1.0))
		car.add_child(headlamp)
		var tail_lamp := MeshInstance3D.new()
		tail_lamp.mesh = lamp_mesh
		tail_lamp.position = Vector3(side * 0.66, 0.78, 2.08)
		tail_lamp.material_override = _glow_material(Color(1.0, 0.055, 0.035))
		car.add_child(tail_lamp)
	# Sport trim: mirrors, side skirts, grille, hood accents and rear aero.
	for side in [-1.0, 1.0]:
		var mirror := MeshInstance3D.new()
		var mirror_mesh := BoxMesh.new()
		mirror_mesh.size = Vector3(0.34, 0.16, 0.28)
		mirror.mesh = mirror_mesh
		mirror.position = Vector3(side * 0.91, 1.42, -0.72)
		mirror.material_override = paint
		car.add_child(mirror)

		var side_skirt := MeshInstance3D.new()
		var skirt_mesh := BoxMesh.new()
		skirt_mesh.size = Vector3(0.12, 0.18, 2.35)
		side_skirt.mesh = skirt_mesh
		side_skirt.position = Vector3(side * 0.98, 0.48, 0.0)
		side_skirt.material_override = _material(Color(0.045, 0.065, 0.08), 0.38, 0.55)
		car.add_child(side_skirt)

		var handle := MeshInstance3D.new()
		var handle_mesh := BoxMesh.new()
		handle_mesh.size = Vector3(0.045, 0.075, 0.34)
		handle.mesh = handle_mesh
		handle.position = Vector3(side * 0.79, 1.05, 0.12)
		handle.material_override = _material(Color(0.68, 0.76, 0.8), 0.2, 0.85)
		car.add_child(handle)

	var grille := MeshInstance3D.new()
	var grille_mesh := BoxMesh.new()
	grille_mesh.size = Vector3(0.92, 0.24, 0.055)
	grille.mesh = grille_mesh
	grille.position = Vector3(0.0, 0.66, -2.105)
	grille.material_override = _material(Color(0.012, 0.02, 0.028), 0.8, 0.3)
	car.add_child(grille)

	var hood_accent := MeshInstance3D.new()
	var hood_mesh := BoxMesh.new()
	hood_mesh.size = Vector3(0.12, 0.025, 1.12)
	hood_accent.mesh = hood_mesh
	hood_accent.position = Vector3(0.0, 1.045, -1.35)
	hood_accent.material_override = _glow_material(colors[index % colors.size()].lightened(0.28))
	car.add_child(hood_accent)

	var spoiler := MeshInstance3D.new()
	var spoiler_mesh := BoxMesh.new()
	spoiler_mesh.size = Vector3(1.65, 0.12, 0.32)
	spoiler.mesh = spoiler_mesh
	spoiler.position = Vector3(0.0, 1.82, 1.72)
	spoiler.material_override = _material(Color(0.035, 0.045, 0.055), 0.3, 0.65)
	car.add_child(spoiler)

	for side in [-1.0, 1.0]:
		var spoiler_support := MeshInstance3D.new()
		var support_mesh := BoxMesh.new()
		support_mesh.size = Vector3(0.08, 0.28, 0.1)
		spoiler_support.mesh = support_mesh
		spoiler_support.position = Vector3(side * 0.52, 1.66, 1.68)
		spoiler_support.material_override = spoiler.material_override
		car.add_child(spoiler_support)

	var front_plate := MeshInstance3D.new()
	var plate_mesh := BoxMesh.new()
	plate_mesh.size = Vector3(0.62, 0.16, 0.035)
	front_plate.mesh = plate_mesh
	front_plate.position = Vector3(0.0, 0.49, -2.13)
	front_plate.material_override = _material(Color(0.78, 0.86, 0.88), 0.42)
	car.add_child(front_plate)

	var front_bumper := MeshInstance3D.new()
	var bumper_mesh := BoxMesh.new()
	bumper_mesh.size = Vector3(1.9, 0.16, 0.18)
	front_bumper.mesh = bumper_mesh
	front_bumper.position = Vector3(0.0, 0.48, -2.08)
	front_bumper.material_override = _material(Color(0.12, 0.15, 0.18), 0.28, 0.7)
	car.add_child(front_bumper)
	var rear_bumper := MeshInstance3D.new()
	rear_bumper.mesh = bumper_mesh
	rear_bumper.position = Vector3(0.0, 0.48, 2.08)
	rear_bumper.material_override = front_bumper.material_override
	car.add_child(rear_bumper)
	return car


func _update_wanted_hud() -> void:
	if wanted_label == null:
		return
	var stars := "★".repeat(wanted_level) + "☆".repeat(5 - wanted_level)
	wanted_label.text = "WANTED  " + stars
	wanted_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.18) if wanted_level >= 3 else Color(1.0, 0.78, 0.28))


func _create_police_car() -> void:
	police_car = _make_car(1)
	police_car.name = "NEXUS_POLICE_PURSUIT"
	police_car.scale = Vector3.ONE * 1.02
	var pursuit_target: Node3D = active_vehicle if driving and active_vehicle != null else player
	if pursuit_target != null:
		police_car.position = pursuit_target.global_position + Vector3(42.0, 0.0, 42.0)
	var lightbar := Node3D.new()
	lightbar.name = "PoliceLightbar"
	lightbar.position = Vector3(0.0, 1.92, -0.12)
	police_car.add_child(lightbar)
	var red_mesh := BoxMesh.new()
	red_mesh.size = Vector3(0.48, 0.16, 0.30)
	police_red_lamp = MeshInstance3D.new()
	police_red_lamp.mesh = red_mesh
	police_red_lamp.position.x = -0.30
	police_red_lamp.material_override = _glow_material(Color(1.0, 0.035, 0.025))
	lightbar.add_child(police_red_lamp)
	var blue_mesh := BoxMesh.new()
	blue_mesh.size = Vector3(0.48, 0.16, 0.30)
	police_blue_lamp = MeshInstance3D.new()
	police_blue_lamp.mesh = blue_mesh
	police_blue_lamp.position.x = 0.30
	police_blue_lamp.material_override = _glow_material(Color(0.025, 0.22, 1.0))
	lightbar.add_child(police_blue_lamp)
	var badge := MeshInstance3D.new()
	var badge_mesh := BoxMesh.new()
	badge_mesh.size = Vector3(0.62, 0.30, 0.06)
	badge.mesh = badge_mesh
	badge.position = Vector3(0.0, 1.05, -2.10)
	badge.material_override = _material(Color(0.78, 0.82, 0.88), 0.28, 0.72)
	police_car.add_child(badge)
	# High-contrast pursuit livery, kept as lightweight meshes for mobile.
	var police_white := _material(Color(0.88, 0.93, 0.97), 0.32, 0.55)
	var police_navy := _material(Color(0.018, 0.075, 0.16), 0.28, 0.62)
	for side in [-1.0, 1.0]:
		var door_stripe := MeshInstance3D.new()
		var stripe_mesh := BoxMesh.new()
		stripe_mesh.size = Vector3(0.045, 0.25, 1.55)
		door_stripe.mesh = stripe_mesh
		door_stripe.position = Vector3(side * 1.005, 0.91, 0.10)
		door_stripe.material_override = police_navy
		police_car.add_child(door_stripe)
		var door_panel := MeshInstance3D.new()
		var panel_mesh := BoxMesh.new()
		panel_mesh.size = Vector3(0.055, 0.34, 0.72)
		door_panel.mesh = panel_mesh
		door_panel.position = Vector3(side * 1.018, 0.94, 0.10)
		door_panel.material_override = police_white
		police_car.add_child(door_panel)
	var hood_marking := MeshInstance3D.new()
	var hood_mesh := BoxMesh.new()
	hood_mesh.size = Vector3(0.48, 0.025, 0.92)
	hood_marking.mesh = hood_mesh
	hood_marking.position = Vector3(0.0, 1.045, -1.38)
	hood_marking.material_override = police_navy
	police_car.add_child(hood_marking)
	police_car.visible = false
	add_child(police_car)


func _update_police_response(delta: float) -> void:
	if crime_cooldown > 0.0:
		crime_cooldown = maxf(0.0, crime_cooldown - delta)
	if wanted_level > 0:
		wanted_decay_timer -= delta
		if wanted_decay_timer <= 0.0:
			wanted_level = maxi(0, wanted_level - 1)
			wanted_decay_timer = 15.0
			_update_wanted_hud()
		if police_car == null or not is_instance_valid(police_car):
			_create_police_car()
		police_car.visible = true
		var target: Node3D = active_vehicle if driving and active_vehicle != null else player
		var to_target := target.global_position - police_car.global_position
		to_target.y = 0.0
		var distance := to_target.length()
		if distance > 0.1:
			var desired_yaw := atan2(-to_target.x, -to_target.z)
			police_car.rotation.y = lerp_angle(police_car.rotation.y, desired_yaw, clampf(delta * (1.8 + float(wanted_level) * 0.22), 0.0, 1.0))
			var chase_speed := 9.0 + float(wanted_level) * 2.0
			if distance > 2.8:
				police_car.global_position += -police_car.global_transform.basis.z * minf(distance, chase_speed * delta)
			police_car.global_position.y = 0.0
		police_siren_timer += delta
		var flash_red := fposmod(police_siren_timer, 0.42) < 0.21
		if police_red_lamp != null:
			police_red_lamp.visible = flash_red
		if police_blue_lamp != null:
			police_blue_lamp.visible = not flash_red
		if distance < 3.6:
			police_damage_timer -= delta
			if police_damage_timer <= 0.0:
				_damage_player(7 + wanted_level)
				police_damage_timer = 1.25
	else:
		if police_car != null and is_instance_valid(police_car):
			police_car.visible = false
		police_damage_timer = 0.0


func _create_bots() -> void:
	for i in range(5):
		var bot := CharacterBody3D.new()
		bot.name = "RogueBot_%d" % i
		bot.set_meta("health", 100)
		bot.set_meta("attack_timer", 0.8 + float(i) * 0.18)
		bot.position = Vector3(float(i % 3) * 12.0 - 12.0, 1.0, -25.0 - float(i / 3) * 12.0)
		var capsule := CollisionShape3D.new()
		var shape := CapsuleShape3D.new()
		shape.radius = 0.42
		shape.height = 1.8
		capsule.shape = shape
		capsule.position.y = 0.9
		bot.add_child(capsule)
		var body := MeshInstance3D.new()
		var body_mesh := CapsuleMesh.new()
		body_mesh.radius = 0.42
		body_mesh.height = 1.8
		body.name = "BodyMesh"
		body.mesh = body_mesh
		body.position.y = 0.9
		body.material_override = _material(Color(0.62, 0.12, 0.10), 0.34, 0.18)
		bot.add_child(body)
		var head := MeshInstance3D.new()
		var head_mesh := SphereMesh.new()
		head_mesh.radius = 0.3
		head.mesh = head_mesh
		head.position.y = 1.88
		head.material_override = _material(Color(0.15, 0.18, 0.22))
		bot.add_child(head)
		var imported_bot := false
		if ResourceLoader.exists(HERO_MODEL_PATH):
			var bot_animator := _attach_animated_character(bot, 0.96, "idle")
			imported_bot = bot.get_node_or_null("ImportedCharacter") != null
			if bot_animator != null:
				bot.set_meta("animation_player", bot_animator)
		body.visible = not imported_bot
		head.visible = not imported_bot
		if not imported_bot:
			# Distinct armor silhouette and colored shoulder plates for fallback enemies.
			for side in [-1.0, 1.0]:
				var armor_pad := MeshInstance3D.new()
				var pad_mesh := SphereMesh.new()
				pad_mesh.radius = 0.25
				pad_mesh.height = 0.28
				armor_pad.mesh = pad_mesh
				armor_pad.position = Vector3(side * 0.4, 1.35, 0.0)
				armor_pad.material_override = _material(Color(0.18, 0.045, 0.04), 0.3, 0.5)
				bot.add_child(armor_pad)
		add_child(bot)
		bots.append(bot)


func _create_weapon() -> void:
	var weapon := MeshInstance3D.new()
	weapon.name = "PulseRifle"
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.16, 0.18, 0.8)
	weapon.mesh = mesh
	weapon.position = Vector3(0.38, 1.38, -0.55)
	weapon.material_override = _material(Color(0.035, 0.075, 0.10), 0.25, 0.82)
	player.add_child(weapon)
	var barrel := MeshInstance3D.new()
	var barrel_mesh := CylinderMesh.new()
	barrel_mesh.top_radius = 0.055
	barrel_mesh.bottom_radius = 0.055
	barrel_mesh.height = 0.45
	barrel.mesh = barrel_mesh
	barrel.rotation.x = PI * 0.5
	barrel.position = Vector3(0.38, 1.4, -1.0)
	barrel.material_override = _glow_material(Color(0.0, 0.75, 1.0))
	player.add_child(barrel)


func _fire_weapon() -> void:
	if driving or weapon_cooldown > 0.0:
		return
	if weapon_ammo[selected_weapon] <= 0:
		_reload_weapon()
		return
	weapon_cooldown = weapon_fire_delay[selected_weapon]
	weapon_ammo[selected_weapon] -= 1
	if crime_cooldown <= 0.0:
		wanted_level = mini(5, wanted_level + 1)
		wanted_decay_timer = 18.0
		crime_cooldown = 3.5
		_update_wanted_hud()
	var origin := camera.global_position
	var direction := -camera.global_transform.basis.z
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 65.0)
	query.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var endpoint: Vector3 = hit.get("position", origin + direction * 65.0)
	_spawn_shot_tracer(origin, endpoint)
	if not hit.is_empty():
		var target: Object = hit.get("collider")
		if target is CharacterBody3D and bots.has(target):
			_damage_bot(target as CharacterBody3D, weapon_damage[selected_weapon])
			hit_flash_timer = 0.16
			if crosshair_label != null:
				crosshair_label.add_theme_color_override("font_color", Color(1.0, 0.2, 0.14))
	_update_combat_hud()


func _punch() -> void:
	if driving or player == null or punch_cooldown > 0.0:
		return
	punch_cooldown = 0.62
	if punch_arm != null and is_instance_valid(punch_arm):
		punch_arm.rotation = Vector3.ZERO
		var arm_tween := create_tween()
		arm_tween.tween_property(punch_arm, "rotation:x", -1.18, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		arm_tween.tween_property(punch_arm, "rotation:x", 0.12, 0.13).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		arm_tween.tween_property(punch_arm, "rotation:x", 0.0, 0.18).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var forward := -player.global_transform.basis.z
	var best_target: CharacterBody3D
	var best_distance := 2.65
	for bot in bots:
		if not is_instance_valid(bot):
			continue
		var offset := bot.global_position + Vector3.UP * 0.9 - (player.global_position + Vector3.UP * 1.0)
		var distance := offset.length()
		if distance > best_distance or distance < 0.01:
			continue
		var facing := forward.dot(offset.normalized())
		if facing > 0.35:
			best_distance = distance
			best_target = bot
	if best_target != null:
		_damage_bot(best_target, 38)
		var knockback := (best_target.global_position - player.global_position).normalized()
		best_target.velocity.x = knockback.x * 5.5
		best_target.velocity.z = knockback.z * 5.5
		hit_flash_timer = 0.22
		if crosshair_label != null:
			crosshair_label.text = "✦"
			crosshair_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.12))
		if crime_cooldown <= 0.0:
			wanted_level = mini(5, wanted_level + 1)
			wanted_decay_timer = 18.0
			crime_cooldown = 3.5
			_update_wanted_hud()


func _spawn_shot_tracer(start: Vector3, finish: Vector3) -> void:
	var distance := start.distance_to(finish)
	if distance < 0.1:
		return
	var tracer := MeshInstance3D.new()
	var beam := BoxMesh.new()
	beam.size = Vector3(0.035, 0.035, distance)
	tracer.mesh = beam
	tracer.material_override = _glow_material(Color(0.22, 0.82, 1.0))
	add_child(tracer)
	tracer.global_position = (start + finish) * 0.5
	tracer.look_at(finish, Vector3.UP)
	get_tree().create_timer(0.075).timeout.connect(tracer.queue_free)

func _damage_bot(bot: CharacterBody3D, amount: int) -> void:
	var remaining: int = int(bot.get_meta("health", 100)) - amount
	bot.set_meta("health", remaining)
	if bot.get_meta("is_boss", false) and boss_health_label != null:
		boss_health_label.text = "NEXUS WARDEN  //  %04d HP" % maxi(0, remaining)
	if remaining <= 0:
		bots.erase(bot)
		enemies_defeated += 1
		credits += 25 if not bot.get_meta("is_boss", false) else 500
		_update_economy_hud()
		_save_progress()
		if bot.get_meta("is_boss", false):
			boss_defeated = true
			game_finished = true
			mission_stage = 3
			mission_label.text = "STORY COMPLETE // NEXUS WARDEN DEFEATED"
			if boss_health_label != null:
				boss_health_label.text = "WARDEN ELIMINATED"
		_update_wave_hud()
		_play_bot_animation(bot, "Man_Death")
		get_tree().create_timer(0.9).timeout.connect(bot.queue_free)
	else:
		# Brief red flash communicates a confirmed hit without costly particle effects.
		bot.set_meta("hit_flash", 0.12)
		for child in bot.get_children():
			if child is MeshInstance3D and child.name == "BodyMesh":
				if not child.has_meta("base_material"):
					child.set_meta("base_material", child.material_override)
				child.set_meta("flash_time", 0.12)
				child.material_override = _glow_material(Color(1.0, 0.12, 0.08))


func _select_weapon(index: int) -> void:
	var safe_index := clampi(index, 0, weapon_names.size() - 1)
	if not unlocked_weapons[safe_index]:
		if mission_label != null:
			mission_label.text = "ARMORY LOCKED // BUY THIS WEAPON FIRST"
		return
	selected_weapon = safe_index
	_update_combat_hud()


func _cycle_weapon() -> void:
	for step in range(1, weapon_names.size() + 1):
		var candidate := (selected_weapon + step) % weapon_names.size()
		if unlocked_weapons[candidate]:
			_select_weapon(candidate)
			return


func _reload_weapon() -> void:
	var capacity: Array[int] = [30, 8, 60]
	var needed: int = capacity[selected_weapon] - weapon_ammo[selected_weapon]
	var loaded: int = mini(needed, weapon_reserve[selected_weapon])
	if loaded <= 0:
		_update_combat_hud()
		return
	weapon_ammo[selected_weapon] += loaded
	weapon_reserve[selected_weapon] -= loaded
	_update_combat_hud()


func _damage_player(amount: int) -> void:
	if player_damage_cooldown > 0.0 or game_finished:
		return
	player_damage_cooldown = 0.55
	var reduced_damage := maxi(1, int(round(float(amount) * (1.0 - 0.08 * float(armor_level)))))
	health = maxi(0, health - reduced_damage)
	if health <= 0:
		health = 100
		player.global_position = Vector3(0.0, 1.0, 0.0)
		for bot in bots:
			if is_instance_valid(bot):
				bot.global_position += Vector3(0.0, 0.0, -8.0)
		_save_progress()
	_update_combat_hud()


func _update_combat_hud() -> void:
	if weapon_label != null:
		weapon_label.text = "%s  LV.%d  %02d / %03d" % [weapon_names[selected_weapon], weapon_upgrade_levels[selected_weapon], weapon_ammo[selected_weapon], weapon_reserve[selected_weapon]]
	if health_label != null:
		health_label.text = "HEALTH  %03d / 100" % health
	if health_bar != null:
		health_bar.value = clampf(float(health), 0.0, 100.0)
		if health <= 30:
			var danger_fill := StyleBoxFlat.new()
			danger_fill.bg_color = Color(1.0, 0.20, 0.18, 0.98)
			danger_fill.set_corner_radius_all(5)
			health_bar.add_theme_stylebox_override("fill", danger_fill)
		else:
			var safe_fill := StyleBoxFlat.new()
			safe_fill.bg_color = Color(0.12, 0.88, 0.64, 0.98)
			safe_fill.set_corner_radius_all(5)
			health_bar.add_theme_stylebox_override("fill", safe_fill)


func _update_wave_hud() -> void:
	if wave_label != null:
		wave_label.text = "WAVE %02d   //   ELIMINATED %03d" % [combat_wave, enemies_defeated]


func _spawn_wave_bot(index: int, wave_number: int) -> void:
	var bot := CharacterBody3D.new()
	var is_boss := wave_number == 5 and index == 0
	bot.name = "NEXUS_WARDEN" if is_boss else "RogueBot_W%d_%d" % [wave_number, index]
	bot.set_meta("is_boss", is_boss)
	var is_elite := (wave_number % 3 == 0 and index == 0) or is_boss
	var enemy_health := 900 if is_boss else 100 + (wave_number - 1) * 22 + (100 if is_elite else 0)
	bot.set_meta("health", enemy_health)
	bot.set_meta("attack_timer", 1.0 + float(index) * 0.12)
	bot.set_meta("move_speed", 1.85 if is_boss else 2.0 + minf(float(wave_number - 1) * 0.16, 1.4) + (0.35 if is_elite else 0.0))
	var angle := TAU * float(index) / float(maxi(1, 3 + wave_number))
	var spawn_distance := 23.0 + float(index % 3) * 4.0
	bot.position = player.global_position + Vector3(cos(angle) * spawn_distance, 0.0, sin(angle) * spawn_distance)
	var capsule := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 1.05 if is_boss else (0.42 if not is_elite else 0.58)
	shape.height = 3.8 if is_boss else (1.8 if not is_elite else 2.3)
	capsule.shape = shape
	capsule.position.y = shape.height * 0.5
	bot.add_child(capsule)
	var body := MeshInstance3D.new()
	var body_mesh := CapsuleMesh.new()
	body_mesh.radius = shape.radius
	body_mesh.height = shape.height
	body.name = "BodyMesh"
	body.mesh = body_mesh
	body.position.y = shape.height * 0.5
	body.material_override = _glow_material(Color(0.55, 0.12, 0.95)) if is_boss else _material(Color(0.78, 0.16, 0.08) if is_elite else Color(0.62, 0.12, 0.10), 0.34, 0.18)
	body.set_meta("base_material", body.material_override)
	bot.add_child(body)
	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.62 if is_boss else (0.3 if not is_elite else 0.38)
	head.mesh = head_mesh
	head.position.y = shape.height + 0.08
	head.material_override = _material(Color(0.15, 0.18, 0.22))
	bot.add_child(head)
	if is_boss:
		if boss_health_label != null:
			boss_health_label.visible = true
			boss_health_label.text = "NEXUS WARDEN  //  %04d HP" % enemy_health
	elif ResourceLoader.exists(HERO_MODEL_PATH) and not is_elite:
		body.visible = false
		head.visible = false
		var animator := _attach_animated_character(bot, 0.38, "Man_Idle")
		if animator != null:
			bot.set_meta("animation_player", animator)
	add_child(bot)
	bots.append(bot)


func _update_bots(delta: float) -> void:
	if weapon_cooldown > 0.0:
		weapon_cooldown = maxf(0.0, weapon_cooldown - delta)
	if player_damage_cooldown > 0.0:
		player_damage_cooldown = maxf(0.0, player_damage_cooldown - delta)
	for bot in bots:
		if not is_instance_valid(bot):
			continue
		for child in bot.get_children():
			if child is MeshInstance3D and child.name == "BodyMesh" and child.has_meta("flash_time"):
				var flash_time := float(child.get_meta("flash_time")) - delta
				if flash_time <= 0.0:
					child.material_override = child.get_meta("base_material")
					child.remove_meta("flash_time")
				else:
					child.set_meta("flash_time", flash_time)
		var to_player := player.global_position - bot.global_position
		to_player.y = 0.0
		if to_player.length() < 28.0 and to_player.length() > 2.2:
			var direction := to_player.normalized()
			_play_bot_animation(bot, "Man_Run")
			var bot_speed := float(bot.get_meta("move_speed", 2.0))
			bot.velocity.x = direction.x * bot_speed
			bot.velocity.z = direction.z * bot_speed
			bot.rotation.y = atan2(-direction.x, -direction.z)
			if not bot.is_on_floor():
				bot.velocity.y -= GRAVITY * delta
			else:
				bot.velocity.y = 0.0
			bot.move_and_slide()
		elif to_player.length() <= 2.2:
			_play_bot_animation(bot, "Man_Idle")
			bot.velocity.x = 0.0
			bot.velocity.z = 0.0
			var attack_timer: float = float(bot.get_meta("attack_timer", 0.0)) - delta
			if attack_timer <= 0.0:
				_damage_player(8)
				attack_timer = 1.1
			bot.set_meta("attack_timer", attack_timer)
		else:
			_play_bot_animation(bot, "Man_Idle")
			bot.velocity.x = move_toward(bot.velocity.x, 0.0, delta * 2.0)
			bot.velocity.z = move_toward(bot.velocity.z, 0.0, delta * 2.0)
	if bots.is_empty() and not game_finished:
		wave_intermission -= delta
		if wave_intermission <= 0.0:
			combat_wave += 1
			if combat_wave == 5 and mission_stage >= 2:
				mission_label.text = "STORY 03 // DEFEAT THE NEXUS WARDEN"
			var enemy_count := mini(3 + combat_wave, 10)
			for i in range(enemy_count):
				_spawn_wave_bot(i, combat_wave)
			wave_intermission = 3.0
			_update_wave_hud()


func _play_bot_animation(bot: CharacterBody3D, animation_name: String) -> void:
	if not bot.has_meta("animation_player"):
		return
	var animator := bot.get_meta("animation_player") as AnimationPlayer
	if animator != null and animator.has_animation(animation_name):
		if animator.current_animation != animation_name:
			animator.play(animation_name, 0.15)

func _toggle_vehicle() -> void:
	if vehicles.is_empty():
		return
	if driving:
		driving = false
		vehicle_speed = 0.0
		vehicle_steer = 0.0
		player.visible = true
		player.global_position = active_vehicle.global_position + active_vehicle.global_transform.basis.x * 2.2 + Vector3.UP
		player.velocity = Vector3.ZERO
		return
	var nearest: Node3D
	var nearest_distance := 999.0
	for vehicle in vehicles:
		var distance := player.global_position.distance_to(vehicle.global_position)
		if distance < nearest_distance:
			nearest_distance = distance
			nearest = vehicle
	if nearest != null and nearest_distance < 5.0:
		active_vehicle = nearest
		vehicle_smoke = null
		vehicle_fire = null
		if vehicle_damage_label != null:
			vehicle_damage_label.text = "VEHICLE // 100%"
		driving = true
		vehicle_speed = 0.0
		vehicle_steer = 0.0
		player.visible = false


func _ensure_vehicle_damage_effects() -> void:
	if active_vehicle == null:
		return
	if not active_vehicle.has_meta("vehicle_health"):
		active_vehicle.set_meta("vehicle_health", 100)
		vehicle_smoke = CPUParticles3D.new()
		vehicle_smoke.name = "EngineDamageSmoke"
		vehicle_smoke.position = Vector3(0.0, 1.7, 1.25)
		vehicle_smoke.amount = 28
		vehicle_smoke.lifetime = 1.35
		vehicle_smoke.emitting = false
		vehicle_smoke.one_shot = false
		vehicle_smoke.direction = Vector3(0.0, 1.0, 0.0)
		vehicle_smoke.spread = 22.0
		vehicle_smoke.gravity = Vector3(0.0, 1.8, 0.0)
		vehicle_smoke.initial_velocity_min = 0.4
		vehicle_smoke.initial_velocity_max = 1.4
		vehicle_smoke.scale_amount_min = 0.18
		vehicle_smoke.scale_amount_max = 0.42
		var smoke_mat := ParticleProcessMaterial.new()
		smoke_mat.color = Color(0.16, 0.18, 0.2, 0.68)
		vehicle_smoke.process_material = smoke_mat
		var puff := SphereMesh.new()
		puff.radius = 0.22
		puff.height = 0.44
		vehicle_smoke.draw_pass_1 = puff
		active_vehicle.add_child(vehicle_smoke)


func _apply_vehicle_impact(damage: int) -> void:
	if active_vehicle == null:
		return
	var hp := maxi(0, int(active_vehicle.get_meta("vehicle_health", 100)) - damage)
	active_vehicle.set_meta("vehicle_health", hp)
	vehicle_speed *= -0.22
	if vehicle_smoke != null and is_instance_valid(vehicle_smoke):
		vehicle_smoke.emitting = hp <= 65
	if vehicle_damage_label != null:
		vehicle_damage_label.text = "VEHICLE // %d%%" % hp
		vehicle_damage_label.modulate = Color(0.35, 1.0, 0.55) if hp > 65 else (Color(1.0, 0.65, 0.2) if hp > 30 else Color(1.0, 0.2, 0.16))
	if hp == 0:
		vehicle_speed = 0.0
		if vehicle_smoke != null and is_instance_valid(vehicle_smoke):
			vehicle_smoke.emitting = true
		if vehicle_fire == null or not is_instance_valid(vehicle_fire):
			vehicle_fire = CPUParticles3D.new()
			vehicle_fire.name = "VehicleEngineFire"
			vehicle_fire.position = Vector3(0.0, 1.0, 0.8)
			vehicle_fire.amount = 36
			vehicle_fire.lifetime = 0.75
			vehicle_fire.emitting = true
			vehicle_fire.direction = Vector3(0.0, 1.0, 0.0)
			vehicle_fire.spread = 24.0
			vehicle_fire.gravity = Vector3(0.0, -0.8, 0.0)
			vehicle_fire.initial_velocity_min = 0.5
			vehicle_fire.initial_velocity_max = 2.2
			vehicle_fire.scale_amount_min = 0.16
			vehicle_fire.scale_amount_max = 0.5
			var flame_mat := ParticleProcessMaterial.new()
			flame_mat.color = Color(1.0, 0.28, 0.025, 0.9)
			vehicle_fire.process_material = flame_mat
			var flame_mesh := SphereMesh.new()
			flame_mesh.radius = 0.18
			flame_mesh.height = 0.36
			vehicle_fire.draw_pass_1 = flame_mesh
			active_vehicle.add_child(vehicle_fire)
		_create_vehicle_explosion(active_vehicle)
		if vehicle_damage_label != null:
			vehicle_damage_label.text = "VEHICLE // DESTROYED - EXIT TO CONTINUE"


func _check_vehicle_collision(next_position: Vector3) -> bool:
	if active_vehicle == null:
		return false
	for building in buildings:
		if not is_instance_valid(building):
			continue
		var extents: Vector2 = building.get_meta("vehicle_half_extents", Vector2(5.0, 5.0))
		var local_pos := Vector3(next_position.x - building.global_position.x, 0.0, next_position.z - building.global_position.z)
		var margin := 1.25
		if absf(local_pos.x) < extents.x + margin and absf(local_pos.z) < extents.y + margin:
			return true
	for other in vehicles:
		if other == active_vehicle or not is_instance_valid(other):
			continue
		if Vector2(next_position.x, next_position.z).distance_to(Vector2(other.global_position.x, other.global_position.z)) < 2.2:
			return true
	for other in ambient_traffic:
		if not is_instance_valid(other):
			continue
		if Vector2(next_position.x, next_position.z).distance_to(Vector2(other.global_position.x, other.global_position.z)) < 2.3:
			return true
	return false


func _create_repair_garage() -> void:
	garage_marker = Node3D.new()
	garage_marker.name = "NEXUS_REPAIR_GARAGE"
	garage_marker.position = Vector3(-23.0, 0.0, -23.0)
	add_child(garage_marker)
	var pad := MeshInstance3D.new()
	var pad_mesh := CylinderMesh.new()
	pad_mesh.top_radius = 5.2
	pad_mesh.bottom_radius = 5.2
	pad_mesh.height = 0.12
	pad.mesh = pad_mesh
	pad.position.y = 0.08
	pad.material_override = _material(Color(0.035, 0.13, 0.18), 0.42, 0.62)
	garage_marker.add_child(pad)
	var ring := MeshInstance3D.new()
	var ring_mesh := TorusMesh.new()
	ring_mesh.inner_radius = 4.25
	ring_mesh.outer_radius = 4.55
	ring.mesh = ring_mesh
	ring.position.y = 0.22
	ring.material_override = _glow_material(Color(0.12, 0.92, 1.0))
	garage_marker.add_child(ring)
	for side in range(4):
		var post := MeshInstance3D.new()
		var post_mesh := BoxMesh.new()
		post_mesh.size = Vector3(0.18, 3.2, 0.18)
		post.mesh = post_mesh
		var angle := float(side) * PI * 0.5
		post.position = Vector3(cos(angle) * 4.0, 1.6, sin(angle) * 4.0)
		post.material_override = _glow_material(Color(0.1, 0.75, 1.0))
		garage_marker.add_child(post)


func _try_garage_repair() -> bool:
	if garage_marker == null or player == null:
		return false
	var subject: Node3D = active_vehicle if driving and active_vehicle != null else player
	if subject.global_position.distance_to(garage_marker.global_position) > 7.0:
		return false
	if not driving or active_vehicle == null:
		if garage_hint_label != null:
			garage_hint_label.text = "GARAGE // ENTER A VEHICLE TO REPAIR"
		return true
	var hp := int(active_vehicle.get_meta("vehicle_health", 100))
	if hp >= 100:
		if garage_hint_label != null:
			garage_hint_label.text = "GARAGE // VEHICLE CONDITION: 100%"
		return true
	var repair_cost := 50
	if credits < repair_cost:
		if garage_hint_label != null:
			garage_hint_label.text = "GARAGE // REPAIR COST: 50 CREDITS"
		return true
	credits -= repair_cost
	active_vehicle.set_meta("vehicle_health", 100)
	active_vehicle.set_meta("exploded", false)
	vehicle_speed = 0.0
	if vehicle_smoke != null and is_instance_valid(vehicle_smoke):
		vehicle_smoke.emitting = false
	if vehicle_fire != null and is_instance_valid(vehicle_fire):
		vehicle_fire.emitting = false
	if vehicle_damage_label != null:
		vehicle_damage_label.text = "VEHICLE // 100%  - REPAIRED"
		vehicle_damage_label.modulate = Color(0.35, 1.0, 0.55)
	if credits_label != null:
		credits_label.text = "CREDITS // %d" % credits
	if garage_hint_label != null:
		garage_hint_label.text = "GARAGE // REPAIRS COMPLETE  -50 CR"
	return true


func _create_vehicle_explosion(vehicle: Node3D) -> void:
	if vehicle.get_meta("exploded", false):
		return
	vehicle.set_meta("exploded", true)
	var blast := Node3D.new()
	blast.name = "VehicleExplosion"
	blast.global_position = vehicle.global_position + Vector3.UP * 0.9
	add_child(blast)
	var flash := MeshInstance3D.new()
	var flash_mesh := SphereMesh.new()
	flash_mesh.radius = 1.8
	flash_mesh.height = 3.6
	flash.mesh = flash_mesh
	flash.material_override = _glow_material(Color(1.0, 0.42, 0.08, 0.88))
	blast.add_child(flash)
	var particles := CPUParticles3D.new()
	particles.amount = 72
	particles.lifetime = 1.1
	particles.one_shot = true
	particles.explosiveness = 0.96
	particles.emitting = true
	particles.direction = Vector3.UP
	particles.spread = 180.0
	particles.gravity = Vector3(0.0, -5.5, 0.0)
	particles.initial_velocity_min = 3.0
	particles.initial_velocity_max = 9.0
	particles.scale_amount_min = 0.12
	particles.scale_amount_max = 0.42
	var fire_mat := ParticleProcessMaterial.new()
	fire_mat.color = Color(1.0, 0.34, 0.045, 0.95)
	particles.process_material = fire_mat
	var ember_mesh := SphereMesh.new()
	ember_mesh.radius = 0.16
	ember_mesh.height = 0.32
	particles.draw_pass_1 = ember_mesh
	blast.add_child(particles)
	var cleanup := Timer.new()
	cleanup.one_shot = true
	cleanup.wait_time = 2.0
	blast.add_child(cleanup)
	cleanup.timeout.connect(blast.queue_free)
	cleanup.start()


func _drive_vehicle(delta: float) -> void:
	if active_vehicle == null or not is_instance_valid(active_vehicle):
		driving = false
		return
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var throttle := -input_dir.y
	var vehicle_disabled := int(active_vehicle.get_meta("vehicle_health", 100)) <= 0
	var handbrake := Input.is_action_pressed("jump")
	var target_speed := 0.0 if vehicle_disabled else throttle * (32.0 if throttle >= 0.0 else 11.0)
	var acceleration := 30.0 if vehicle_disabled else (21.0 if absf(throttle) > 0.05 else 6.0)
	if handbrake or vehicle_disabled:
		acceleration = 31.0
		target_speed = 0.0
	vehicle_speed = move_toward(vehicle_speed, target_speed, acceleration * delta)
	vehicle_steer = move_toward(vehicle_steer, input_dir.x, delta * (5.2 if handbrake else 3.8))
	var speed_factor := clampf(absf(vehicle_speed) / 8.0, 0.12, 1.0)
	var drift_factor := 1.55 if handbrake else 1.0
	active_vehicle.rotate_y(-vehicle_steer * delta * 1.72 * speed_factor * drift_factor * signf(vehicle_speed if absf(vehicle_speed) > 0.1 else 1.0))
	var forward := -active_vehicle.global_transform.basis.z
	var proposed_position := active_vehicle.global_position + forward * vehicle_speed * delta
	if vehicle_impact_cooldown > 0.0:
		vehicle_impact_cooldown = maxf(0.0, vehicle_impact_cooldown - delta)
	if absf(vehicle_speed) > 7.0 and vehicle_impact_cooldown <= 0.0 and _check_vehicle_collision(proposed_position):
		_ensure_vehicle_damage_effects()
		_apply_vehicle_impact(clampi(int(absf(vehicle_speed) * 1.8), 12, 55))
		vehicle_impact_cooldown = 0.85
	else:
		active_vehicle.global_position = proposed_position
		if not active_vehicle.has_meta("vehicle_health"):
			_ensure_vehicle_damage_effects()
	if handbrake and absf(vehicle_speed) > 5.0:
		active_vehicle.global_position += active_vehicle.global_transform.basis.x * vehicle_steer * 2.2 * delta
	var camera_offset := active_vehicle.global_transform.basis.z * 10.5 + Vector3.UP * 5.2
	var desired_camera := active_vehicle.global_position + camera_offset
	camera.global_position = camera.global_position.lerp(desired_camera, clampf(delta * 3.6, 0.0, 1.0))
	camera.look_at(active_vehicle.global_position + Vector3(0.0, 1.1, 0.0), Vector3.UP)
