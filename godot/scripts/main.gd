extends Node3D

# SHOHIN CITY DRIVE — Godot 4 racing arena prototype.
# Procedural stadium circuit + force-based four-wheel vehicle physics.
# Optimized for the Mobile renderer and Android touch controls.

const TRACK_WIDTH := 18.0
const TRACK_SEGMENTS := 96
const WHEEL_REST := 0.72
const SPRING_RATE := 32000.0
const SUSPENSION_DAMPING := 2600.0
const TYRE_GRIP := 1.35
const MAX_ENGINE_FORCE := 15000.0
const MAX_BRAKE_FORCE := 19000.0

var car: RigidBody3D
var camera: Camera3D
var wheel_rays: Array[RayCast3D] = []
var wheel_meshes: Array[MeshInstance3D] = []
var wheel_offsets: Array[Vector3] = []
var start_lights: Array[MeshInstance3D] = []
var hud_speed: Label
var hud_countdown: Label
var race_started := false
var countdown := 4.0
var touch := {"left": false, "right": false, "gas": false, "brake": false}
var steering_input := 0.0
var throttle_input := 0.0
var brake_input := 0.0
var track_points: Array[Vector3] = []

func _ready() -> void:
	_build_environment()
	_build_arena()
	_build_car()
	_build_camera()
	_build_hud()
	_update_start_lights(0)

func _process(delta: float) -> void:
	if not race_started:
		countdown -= delta
		var stage := int(ceil(countdown))
		if stage > 0:
			hud_countdown.text = str(stage)
			_update_start_lights(4 - stage)
		else:
			race_started = true
			hud_countdown.text = "GO!"
			_update_start_lights(4)
			await get_tree().create_timer(1.0).timeout
			if is_instance_valid(hud_countdown):
				hud_countdown.text = ""
	else:
		hud_countdown.text = ""

func _physics_process(delta: float) -> void:
	if car == null:
		return
	_read_controls()
	_apply_vehicle_physics(delta)
	_update_wheels()
	_update_camera(delta)
	hud_speed.text = str(roundi(car.linear_velocity.length() * 3.6)).pad_zeros(3) + " KM/H"

func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.58, 0.72)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

func _build_arena() -> void:
	var grass := _mat(Color(0.12, 0.25, 0.17), 0.95)
	var asphalt := _mat(Color(0.075, 0.085, 0.10), 0.92)
	var white := _mat(Color(0.92, 0.93, 0.88), 0.8)
	var red := _mat(Color(0.85, 0.08, 0.045), 0.75)
	var blue := _mat(Color(0.035, 0.16, 0.25), 0.7)
	_add_box("ArenaGround", Vector3(390, 1, 270), Vector3(0, -1.0, 0), grass, true)

	# A real circuit-like rounded oval, with a wide racing surface.
	track_points.clear()
	for i in range(TRACK_SEGMENTS):
		var a := -PI * 0.5 + TAU * float(i) / float(TRACK_SEGMENTS)
		track_points.append(Vector3(140.0 * cos(a), 0.0, 80.0 * sin(a)))
	_build_track_mesh(asphalt)

	# Painted edge stripes, kerbs and center-line markers.
	for i in range(TRACK_SEGMENTS):
		var p := track_points[i]
		var n := track_points[(i + 1) % TRACK_SEGMENTS]
		var tangent := (n - p).normalized()
		var middle := (p + n) * 0.5
		var length := p.distance_to(n) + 0.6
		var yaw := atan2(-tangent.z, tangent.x)
		for side in [-1.0, 1.0]:
			var edge := _add_box("TrackEdge", Vector3(length, 0.12, 0.42), middle + Vector3(0, 0.16, 0) + Vector3(-tangent.z, 0, tangent.x) * side * (TRACK_WIDTH * 0.5 - 0.25), white if i % 2 == 0 else red, false)
			edge.rotation.y = yaw
			if i % 2 == 0:
				var kerb := _add_box("Kerb", Vector3(length, 0.18, 1.0), middle + Vector3(0, 0.18, 0) + Vector3(-tangent.z, 0, tangent.x) * side * (TRACK_WIDTH * 0.5 + 0.45), red if (i // 2) % 2 == 0 else white, false)
				kerb.rotation.y = yaw

	# Start / finish stripe and grid boxes on the main straight.
	_add_box("StartFinish", Vector3(0.8, 0.035, TRACK_WIDTH - 0.8), Vector3(-30, 0.24, -80), white, false)
	for row in range(4):
		for col in range(4):
			var gx := -48.0 + float(row) * 8.0
			var gz := -86.0 + float(col) * 3.8
			_add_box("GridMark", Vector3(3.5, 0.025, 2.0), Vector3(gx, 0.245, gz), white, false)

	# Pit lane, pit wall, garages and paddock.
	_add_box("PitLane", Vector3(112, 0.12, 12), Vector3(-12, 0.12, -96), _mat(Color(0.13, 0.15, 0.17)), true)
	_add_box("PitWall", Vector3(112, 1.2, 0.7), Vector3(-12, 0.8, -88.5), white, true)
	for i in range(10):
		var x := -62.0 + float(i) * 11.0
		_add_box("Garage", Vector3(9.5, 6.5, 12), Vector3(x, 3.25, -111), blue if i % 2 == 0 else _mat(Color(0.12, 0.19, 0.25)), true)
		_add_box("GarageDoor", Vector3(6.5, 4.2, 0.16), Vector3(x, 2.5, -104.85), _mat(Color(0.38, 0.48, 0.53)), false)
		_add_box("GarageRoof", Vector3(10.2, 0.45, 13), Vector3(x, 6.7, -111), red, true)

	# Large grandstands, roof canopies and thousands-of-seat impression.
	for side in [-1.0, 1.0]:
		for section in range(3):
			var x := side * (105.0 + float(section) * 34.0)
			var z := -10.0 + float(section) * 42.0
			var stand := _add_box("Grandstand", Vector3(25, 13, 58), Vector3(x, 6.5, z), _mat(Color(0.16, 0.20, 0.25)), true)
			stand.rotation.z = -side * 0.12
			_add_box("StandRoof", Vector3(30, 1.0, 64), Vector3(x, 14.5, z), _mat(Color(0.055, 0.09, 0.13)), true)
			_add_spectators(x, z, side)
	_add_box("MainTower", Vector3(18, 28, 15), Vector3(-12, 14, -126), _mat(Color(0.18, 0.26, 0.33)), true)
	_add_box("TowerGlass", Vector3(18.2, 8, 0.2), Vector3(-12, 20, -118.3), _mat(Color(0.16, 0.45, 0.58), 0.2, 0.35), false)

	# Floodlight poles and bright stadium lamps.
	for i in range(8):
		var x := -145.0 + float(i) * 41.0
		for z in [-112.0, 112.0]:
			_add_box("FloodlightPole", Vector3(0.7, 22, 0.7), Vector3(x, 11, z), _mat(Color(0.22, 0.25, 0.28)), true)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(x, 22, z)
			lamp.light_color = Color(0.78, 0.87, 1.0)
			lamp.light_energy = 1.5
			lamp.omni_range = 45
			add_child(lamp)

	# Three overhead start gantries with red start lamps.
	_add_box("StartGantries", Vector3(1.0, 9, 24), Vector3(-31, 10, -80), _mat(Color(0.07, 0.08, 0.10)), true)
	_add_box("StartGantryBeam", Vector3(2.0, 1.0, 28), Vector3(-31, 14.5, -80), _mat(Color(0.045, 0.055, 0.07)), true)
	for i in range(5):
		var light := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 0.9
		sphere.height = 1.8
		light.mesh = sphere
		light.position = Vector3(-31, 13.5, -90.0 + float(i) * 5.0)
		var material := StandardMaterial3D.new()
		material.albedo_color = Color(0.18, 0.015, 0.01)
		material.emission_enabled = true
		material.emission = Color(0.8, 0.01, 0.005)
		material.emission_energy_multiplier = 0.2
		light.material_override = material
		add_child(light)
		start_lights.append(light)

	# Trackside safety barriers and sponsor boards.
	for i in range(18):
		var x := -145.0 + float(i) * 17.0
		_add_box("SafetyBarrier", Vector3(12, 1.3, 1.0), Vector3(x, 0.7, -104), _mat(Color(0.82, 0.84, 0.83)), true)
		var board := _add_box("SponsorBoard", Vector3(10, 2.1, 0.35), Vector3(x, 3.0, -103.2), blue if i % 2 == 0 else red, false)

func _build_track_mesh(material: Material) -> void:
	var vertices := PackedVector3Array()
	var faces := PackedVector3Array()
	for i in range(TRACK_SEGMENTS):
		var p := track_points[i]
		var n := track_points[(i + 1) % TRACK_SEGMENTS]
		var tangent := (n - p).normalized()
		var side := Vector3(-tangent.z, 0, tangent.x)
		var a := p + side * TRACK_WIDTH * 0.5 + Vector3(0, 0.18, 0)
		var b := p - side * TRACK_WIDTH * 0.5 + Vector3(0, 0.18, 0)
		var c := n - side * TRACK_WIDTH * 0.5 + Vector3(0, 0.18, 0)
		var d := n + side * TRACK_WIDTH * 0.5 + Vector3(0, 0.18, 0)
		vertices.append_array([a, c, b, a, d, c])
		faces.append_array([a, c, b, a, d, c])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var road := MeshInstance3D.new()
	road.name = "ContinuousAsphaltCircuit"
	road.mesh = mesh
	road.material_override = material
	add_child(road)
	var body := StaticBody3D.new()
	body.name = "TrackCollision"
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(faces)
	var collision := CollisionShape3D.new()
	collision.shape = shape
	body.add_child(collision)
	add_child(body)

func _add_spectators(center_x: float, center_z: float, side: float) -> void:
	var colors := [Color(0.9, 0.28, 0.12), Color(0.95, 0.78, 0.25), Color(0.18, 0.48, 0.75), Color(0.82, 0.86, 0.9), Color(0.2, 0.65, 0.42)]
	for row in range(4):
		for col in range(17):
			var person := MeshInstance3D.new()
			var mesh := CapsuleMesh.new()
			mesh.radius = 0.28
			mesh.height = 1.2
			person.mesh = mesh
			person.position = Vector3(center_x + side * (float(row) * 1.0 - 1.5), 1.0 + float(row) * 1.6, center_z - 25.0 + float(col) * 3.0)
			person.material_override = _mat(colors[(row * 17 + col) % colors.size()])
			add_child(person)

func _build_car() -> void:
	car = RigidBody3D.new()
	car.name = "PlayerRacingCar"
	car.mass = 1280.0
	car.linear_damp = 0.08
	car.angular_damp = 1.4
	car.continuous_cd = true
	car.position = Vector3(-47, 0.72, -80)
	car.rotation.y = -PI * 0.5
	add_child(car)

	var chassis := CollisionShape3D.new()
	var chassis_shape := BoxShape3D.new()
	chassis_shape.size = Vector3(1.9, 0.58, 4.1)
	chassis.shape = chassis_shape
	chassis.position.y = 0.25
	car.add_child(chassis)

	# Load the supplied Porsche model when it is present in res://assets.
	var porsche_resource := load("res://assets/porsche_911_gt3-1.glb")
	if porsche_resource is PackedScene:
		var porsche := (porsche_resource as PackedScene).instantiate()
		porsche.name = "Porsche911GT3"
		porsche.position = Vector3(0, 0, 0)
		porsche.rotation.y = PI
		car.add_child(porsche)
	else:
		_add_car_mesh(Vector3(2.0, 0.48, 4.4), Vector3(0, 0.35, 0), Color(0.78, 0.035, 0.025))
		_add_car_mesh(Vector3(1.58, 0.64, 1.95), Vector3(0, 0.86, -0.25), Color(0.055, 0.13, 0.19))
		_add_car_mesh(Vector3(1.92, 0.12, 1.05), Vector3(0, 0.57, -1.55), Color(0.88, 0.10, 0.035))
		_add_car_mesh(Vector3(2.05, 0.12, 0.34), Vector3(0, 1.0, 2.0), Color(0.08, 0.09, 0.11))

	var offsets := [
		Vector3(-0.92, -0.12, -1.38), Vector3(0.92, -0.12, -1.38),
		Vector3(-0.92, -0.12, 1.38), Vector3(0.92, -0.12, 1.38)
	]
	for offset in offsets:
		wheel_offsets.append(offset)
		var ray := RayCast3D.new()
		ray.position = offset
		ray.target_position = Vector3(0, -1.15, 0)
		ray.enabled = true
		ray.exclude_parent = true
		car.add_child(ray)
		wheel_rays.append(ray)
		var wheel := MeshInstance3D.new()
		var cylinder := CylinderMesh.new()
		cylinder.top_radius = 0.39
		cylinder.bottom_radius = 0.39
		cylinder.height = 0.28
		cylinder.radial_segments = 16
		wheel.mesh = cylinder
		wheel.visible = not (load("res://assets/porsche_911_gt3-1.glb") is PackedScene)
		wheel.rotation.z = PI * 0.5
		wheel.material_override = _mat(Color(0.025, 0.03, 0.035))
		car.add_child(wheel)
		wheel_meshes.append(wheel)

func _add_car_mesh(size: Vector3, offset: Vector3, color: Color) -> void:
	var mesh := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	mesh.mesh = shape
	mesh.position = offset
	mesh.material_override = _mat(color, 0.3, 0.25)
	car.add_child(mesh)

func _apply_vehicle_physics(delta: float) -> void:
	var speed := car.linear_velocity.length()
	var forward := -car.global_basis.z
	var right := car.global_basis.x
	var engine := throttle_input * MAX_ENGINE_FORCE * clampf(1.0 - speed / 95.0, 0.2, 1.0)
	for i in range(wheel_rays.size()):
		var ray := wheel_rays[i]
		ray.force_raycast_update()
		if not ray.is_colliding():
			continue
		var contact := ray.get_collision_point()
		var normal := ray.get_collision_normal().normalized()
		var offset := contact - car.global_position
		var point_velocity := car.linear_velocity + car.angular_velocity.cross(offset)
		var spring_length := ray.global_position.distance_to(contact)
		var compression := clampf(WHEEL_REST - spring_length, 0.0, WHEEL_REST)
		var suspension_velocity := point_velocity.dot(normal)
		var spring_force := maxf(0.0, compression * SPRING_RATE - suspension_velocity * SUSPENSION_DAMPING)
		car.apply_force(normal * spring_force, offset)
		var load := maxf(500.0, spring_force)
		var wheel_forward := forward
		if i < 2:
			wheel_forward = forward.rotated(Vector3.UP, -steering_input * 0.48)
		var wheel_right := wheel_forward.cross(Vector3.UP).normalized()
		var lateral_speed := point_velocity.dot(wheel_right)
		var lateral_force := clampf(-lateral_speed * 2600.0, -load * TYRE_GRIP, load * TYRE_GRIP)
		car.apply_force(wheel_right * lateral_force, offset)
		if i >= 2 and race_started:
			car.apply_force(wheel_forward * engine * 0.5, offset)
		if brake_input > 0.0:
			var longitudinal_speed := point_velocity.dot(wheel_forward)
			var brake_force := clampf(-longitudinal_speed * 4200.0, -MAX_BRAKE_FORCE * 0.5, MAX_BRAKE_FORCE * 0.5)
			car.apply_force(wheel_forward * brake_force * brake_input, offset)
	# Aerodynamic drag and rolling resistance are calculated from velocity.
	car.apply_central_force(-car.linear_velocity * (18.0 + speed * 1.15))
	if not race_started:
		car.apply_central_force(-car.linear_velocity * 120.0)

func _update_wheels() -> void:
	for i in range(wheel_rays.size()):
		var ray := wheel_rays[i]
		if ray.is_colliding():
			wheel_meshes[i].global_position = ray.get_collision_point() + Vector3.UP * 0.34
		else:
			wheel_meshes[i].global_position = ray.global_position + Vector3.DOWN * 0.72
		if i < 2:
			wheel_meshes[i].rotation.y = -steering_input * 0.48

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.fov = 76.0
	add_child(camera)
	camera.current = true
	camera.global_position = car.global_position + Vector3(-12, 7, 0)
	camera.look_at(car.global_position, Vector3.UP)

func _update_camera(delta: float) -> void:
	var behind := car.global_basis.z * 12.0
	var target := car.global_position + Vector3(0, 5.0, 0) + behind
	camera.global_position = camera.global_position.lerp(target, 1.0 - exp(-4.5 * delta))
	camera.look_at(car.global_position + Vector3(0, 1.0, 0), Vector3.UP)

func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(230, 68)
	layer.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var title := Label.new()
	title.text = "SHOHIN RACING  •  GODOT 4"
	title.add_theme_font_size_override("font_size", 18)
	stack.add_child(title)
	hud_speed = Label.new()
	hud_speed.text = "000 KM/H"
	hud_speed.add_theme_font_size_override("font_size", 24)
	stack.add_child(hud_speed)
	hud_countdown = Label.new()
	hud_countdown.set_anchors_preset(Control.PRESET_CENTER)
	hud_countdown.position = Vector2(-100, -70)
	hud_countdown.size = Vector2(200, 140)
	hud_countdown.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_countdown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_countdown.add_theme_font_size_override("font_size", 72)
	hud_countdown.add_theme_color_override("font_color", Color(1.0, 0.78, 0.22))
	layer.add_child(hud_countdown)

	# Large touch buttons positioned for thumbs on a phone screen.
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(root)
	_add_touch_button(root, "◀", Vector2(22, -112), "left")
	_add_touch_button(root, "▶", Vector2(112, -112), "right")
	_add_touch_button(root, "BRAKE", Vector2(-190, -102), "brake", true)
	_add_touch_button(root, "GAS", Vector2(-98, -102), "gas", true)

func _add_touch_button(root: Control, caption: String, offset: Vector2, action: String, right_side := false) -> void:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(82, 76)
	button.add_theme_font_size_override("font_size", 18)
	button.modulate = Color(1, 1, 1, 0.86)
	if right_side:
		button.anchor_left = 1.0
		button.anchor_right = 1.0
		button.offset_left = offset.x
		button.offset_right = offset.x + 82
	else:
		button.anchor_left = 0.0
		button.anchor_right = 0.0
		button.offset_left = offset.x
		button.offset_right = offset.x + 82
	button.anchor_top = 1.0
	button.anchor_bottom = 1.0
	button.offset_top = offset.y
	button.offset_bottom = offset.y + 76
	root.add_child(button)
	button.button_down.connect(func(): touch[action] = true)
	button.button_up.connect(func(): touch[action] = false)
	button.mouse_exited.connect(func(): touch[action] = false)

func _read_controls() -> void:
	var left := Input.get_action_strength("steer_left") > 0.0 or touch["left"]
	var right := Input.get_action_strength("steer_right") > 0.0 or touch["right"]
	steering_input = (1.0 if right else 0.0) - (1.0 if left else 0.0)
	var gas := Input.get_action_strength("accelerate") > 0.0 or touch["gas"]
	var brake := Input.get_action_strength("brake") > 0.0 or touch["brake"]
	throttle_input = 1.0 if gas else 0.0
	brake_input = 1.0 if brake else 0.0

func _update_start_lights(stage: int) -> void:
	for i in range(start_lights.size()):
		var material := start_lights[i].material_override as StandardMaterial3D
		if stage >= 4:
			material.albedo_color = Color(0.02, 0.7, 0.12)
			material.emission = Color(0.02, 1.0, 0.08)
			material.emission_energy_multiplier = 2.0
		elif i < stage:
			material.albedo_color = Color(0.75, 0.015, 0.005)
			material.emission = Color(1.0, 0.01, 0.005)
			material.emission_energy_multiplier = 2.0
		else:
			material.albedo_color = Color(0.18, 0.015, 0.01)
			material.emission_energy_multiplier = 0.15

func _add_box(label: String, size: Vector3, pos: Vector3, material: Material, collision: bool) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.name = label
	var box := BoxMesh.new()
	box.size = size
	mesh.mesh = box
	mesh.position = pos
	mesh.material_override = material
	add_child(mesh)
	if collision:
		var body := StaticBody3D.new()
		body.name = label + "Body"
		var shape := CollisionShape3D.new()
		var box_shape := BoxShape3D.new()
		box_shape.size = size
		shape.shape = box_shape
		body.position = pos
		body.add_child(shape)
		add_child(body)
	return mesh

func _mat(color: Color, roughness := 0.82, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
