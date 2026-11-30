extends CharacterBody3D
## Un joueur. Le joueur local lit le clavier et la souris ;
## les autres sont des "marionnettes" déplacées d'après le réseau.

const WALK_SPEED := 3.5
const SPRINT_SPEED := 6.0
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025
const REACH := 3.0
const EYE_HEIGHT := 1.6

var peer_id := 1
var is_local := false
var hud: Node = null

var _head: Node3D
var _camera: Camera3D
var _label: Label3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.9
	add_child(col)

	_head = Node3D.new()
	_head.position.y = EYE_HEIGHT
	add_child(_head)

	if is_local:
		add_to_group("local_player")
		_camera = Camera3D.new()
		_head.add_child(_camera)
		_camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		# Les marionnettes ne bloquent ni les joueurs ni le regard.
		collision_layer = 0
		collision_mask = 0
		set_physics_process(false)
		var mesh := CapsuleMesh.new()
		mesh.radius = 0.35
		mesh.height = 1.8
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.25, 0.4, 0.6)
		mesh.material = mat
		var body := MeshInstance3D.new()
		body.mesh = mesh
		body.position.y = 0.9
		add_child(body)
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.position.y = 2.1
		_label.font_size = 48
		_label.pixel_size = 0.004
		add_child(_label)


func set_display_name(pname: String) -> void:
	if _label != null:
		_label.text = pname


## Marionnette : se rapproche en douceur de la dernière position reçue.
func apply_state(state: Dictionary, delta: float) -> void:
	var target: Vector3 = state["pos"]
	if global_position.distance_to(target) > 5.0:
		global_position = target
	else:
		global_position = global_position.lerp(target, minf(1.0, 15.0 * delta))
	rotation.y = lerp_angle(rotation.y, state["yaw"], minf(1.0, 15.0 * delta))
	_head.rotation.x = state["pitch"]


func _unhandled_input(event: InputEvent) -> void:
	if not is_local:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion and captured:
		rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
		_head.rotation.x = clampf(_head.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.5, 1.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and not captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	elif Input.is_action_just_pressed("sauter"):
		velocity.y = JUMP_SPEED

	var input := Input.get_vector("gauche", "droite", "avancer", "reculer")
	var dir := (transform.basis * Vector3(input.x, 0, input.y)).normalized()
	var speed := SPRINT_SPEED if Input.is_action_pressed("courir") else WALK_SPEED
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()

	Net.send_state(global_position, rotation.y, _head.rotation.x)

	var item_id := _looked_item()
	if hud != null:
		hud.show_prompt(item_id)
	if item_id >= 0 and Input.is_action_just_pressed("interagir"):
		Net.request_pickup(item_id)


## Renvoie l'id de l'objet visé, ou -1.
func _looked_item() -> int:
	var from := _camera.global_position
	var to := from - _camera.global_transform.basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 3)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return -1
	var collider: Object = hit["collider"]
	if collider.has_meta("item_id"):
		return int(collider.get_meta("item_id"))
	return -1
