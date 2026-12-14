extends Node3D

# First Godot 4 driving foundation. Real OSM city GLB is loaded when placed at
# res://assets/dushanbe.glb. The simple test street remains as a fallback.

var car: CharacterBody3D
var camera: Camera3D
var speed := 0.0
var steering := 0.0
var world_environment: WorldEnvironment

const MAX_SPEED := 42.0
const ACCELERATION := 22.0
const BRAKING := 34.0
const DRAG := 9.0
const TURN_RATE := 1.65

func _ready() -> void:
	_build_environment()
	_load_city_or_test_road()
	_build_car()
	_build_camera()
	_build_hud()

func _physics_process(delta: float) -> void:
	if car == null:
		return

	var throttle := Input.get_action_strength("accelerate")
	var brake := Input.get_action_strength("brake")
	var steer := Input.get_action_strength("steer_left") - Input.get_action_strength("steer_right")

	if throttle > 0.0:
		speed = move_toward(speed, MAX_SPEED, ACCELERATION * throttle * delta)
	elif brake > 0.0:
		speed = move_toward(speed, -MAX_SPEED * 0.28, BRAKING * brake * delta)
	else:
		speed = move_toward(speed, 0.0, DRAG * delta)

	var steering_factor := clamp(absf(speed) / 10.0, 0.0, 1.0)
	car.rotate_y(steer * TURN_RATE * steering_factor * delta * signf(speed if absf(speed) > 0.1 else 1.0))
	var forward := -car.global_transform.basis.z
	car.velocity.x = forward.x * speed
	car.velocity.z = forward.z * speed
	car.velocity.y -= 22.0 * delta
	car.move_and_slide()

	if camera:
		var target := car.global_position + Vector3(0.0, 5.2, 0.0) + car.global_transform.basis.z * 10.5
		camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-5.0 * delta))
		camera.look_at(car.global_position + Vector3(0.0, 1.1, 0.0), Vector3.UP)

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.52, 0.62, 0.78)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_environment = WorldEnvironment.new()
	world_environment.environment = env
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	sun.light_energy = 1.25
	sun.shadow_enabled = true
	add_child(sun)

func _load_city_or_test_road() -> void:
	var asset_path := "res://assets/dushanbe.glb"
	if ResourceLoader.exists(asset_path):
		var packed := load(asset_path) as PackedScene
		if packed:
			var city := packed.instantiate()
			city.name = "OSM_Dushanbe_City"
			add_child(city)
			return

	# Temporary fallback so the driving scene is testable before the map asset
	# is copied into godot/assets/dushanbe.glb.
	var ground_body := StaticBody3D.new()
	ground_body.position.y = -0.12
	add_child(ground_body)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(180.0, 180.0)
	ground.mesh = plane
	ground.material_override = _material(Color(0.13, 0.22, 0.19))
	ground_body.add_child(ground)
	var ground_collision := CollisionShape3D.new()
	var ground_shape := BoxShape3D.new()
	ground_shape.size = Vector3(180.0, 0.2, 180.0)
	ground_collision.shape = ground_shape
	ground_body.add_child(ground_collision)

	var road_body := StaticBody3D.new()
	add_child(road_body)
	var road := MeshInstance3D.new()
	var road_mesh := BoxMesh.new()
	road_mesh.size = Vector3(13.0, 0.12, 150.0)
	road.mesh = road_mesh
	road.material_override = _material(Color(0.105, 0.12, 0.15))
	road_body.add_child(road)
	var road_collision := CollisionShape3D.new()
	var road_shape := BoxShape3D.new()
	road_shape.size = Vector3(13.0, 0.12, 150.0)
	road_collision.shape = road_shape
	road_body.add_child(road_collision)

	for z in range(-70, 71, 12):
		var line := MeshInstance3D.new()
		var line_mesh := BoxMesh.new()
		line_mesh.size = Vector3(0.22, 0.025, 5.0)
		line.mesh = line_mesh
		line.position = Vector3(0.0, 0.075, float(z))
		line.material_override = _material(Color(0.92, 0.82, 0.52))
		add_child(line)

	for side in [-1.0, 1.0]:
		for i in range(9):
			var building := MeshInstance3D.new()
			var mesh := BoxMesh.new()
			var h := 7.0 + float((i * 7) % 17)
			mesh.size = Vector3(7.0 + float(i % 3) * 2.0, h, 8.0)
			building.mesh = mesh
			building.position = Vector3(side * (13.0 + float(i % 2) * 5.0), h * 0.5, -62.0 + float(i) * 15.0)
			building.material_override = _material(Color(0.22 + float(i % 3) * 0.035, 0.27, 0.34))
			add_child(building)

func _build_car() -> void:
	car = CharacterBody3D.new()
	car.name = "PlayerCar"
	car.position = Vector3(0.0, 1.0, 25.0)
	add_child(car)

	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.9, 1.0, 4.0)
	collision.shape = shape
	collision.position.y = 0.65
	car.add_child(collision)

	var body := MeshInstance3D.new()
	var body_mesh := BoxMesh.new()
	body_mesh.size = Vector3(1.9, 0.65, 4.0)
	body.mesh = body_mesh
	body.position.y = 0.62
	body.material_override = _material(Color(0.72, 0.075, 0.045))
	car.add_child(body)

	var cabin := MeshInstance3D.new()
	var cabin_mesh := BoxMesh.new()
	cabin_mesh.size = Vector3(1.48, 0.72, 1.85)
	cabin.mesh = cabin_mesh
	cabin.position = Vector3(0.0, 1.25, -0.2)
	cabin.material_override = _material(Color(0.055, 0.12, 0.18))
	car.add_child(cabin)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "ChaseCamera"
	camera.fov = 72.0
	camera.position = Vector3(0.0, 6.0, 11.0)
	add_child(camera)
	camera.current = true

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var label := Label.new()
	label.text = "SHOHIN CITY DRIVE  •  GODOT 4\nWASD / стрелки — управление"
	label.position = Vector2(24.0, 20.0)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	layer.add_child(label)

func _material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.78
	return mat
