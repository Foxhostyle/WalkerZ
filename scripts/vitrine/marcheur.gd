extends CharacterBody3D
## La marche libre de la vitrine : on se promène dans le tableau à hauteur d'œil.
## Touches physiques (ZQSD sur un clavier français, flèches aussi), Maj pour presser le pas.

const MARCHE := 1.9
const TROT := 4.2
const YEUX := 1.65

var camera: Camera3D
var lampe: SpotLight3D
var actif := false

var _tangage := 0.0
var _pas := 0.0
var _gravite: float = ProjectSettings.get_setting("physics/3d/default_gravity")


func _ready() -> void:
	collision_layer = 0
	collision_mask = 1
	var forme := CapsuleShape3D.new()
	forme.radius = 0.28
	forme.height = 1.75
	var col := CollisionShape3D.new()
	col.shape = forme
	col.position.y = 0.875
	add_child(col)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	camera = Camera3D.new()
	camera.position.y = YEUX
	camera.fov = 68.0
	camera.near = 0.06
	camera.far = 2500.0
	add_child(camera)
	lampe = SpotLight3D.new()
	lampe.position = Vector3(0.18, -0.22, -0.1)
	lampe.light_color = Color(1.0, 0.93, 0.8)
	lampe.light_energy = 7.0
	lampe.spot_range = 32.0
	lampe.spot_angle = 26.0
	lampe.spot_angle_attenuation = 0.7
	lampe.spot_attenuation = 1.3
	lampe.shadow_enabled = true
	lampe.shadow_bias = 0.04
	lampe.light_volumetric_fog_energy = 2.2
	lampe.visible = false
	camera.add_child(lampe)


func tourner(relatif: Vector2) -> void:
	rotation.y -= relatif.x * 0.0022
	_tangage = clampf(_tangage - relatif.y * 0.0022, -1.45, 1.45)


func _physics_process(delta: float) -> void:
	if not actif:
		return
	var avant := 0.0
	var cote := 0.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		avant += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		avant -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		cote += 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		cote -= 1.0
	var voulu := (global_basis * Vector3(cote, 0, -avant))
	voulu.y = 0.0
	if voulu.length() > 0.01:
		voulu = voulu.normalized() * (TROT if Input.is_key_pressed(KEY_SHIFT) else MARCHE)
	# Un peu d'inertie au départ et à l'arrêt : le corps a un poids.
	var plan := Vector3(velocity.x, 0, velocity.z).move_toward(voulu, delta * 9.0)
	velocity.x = plan.x
	velocity.z = plan.z
	if is_on_floor():
		velocity.y = -0.5
	else:
		velocity.y -= _gravite * delta
	move_and_slide()
	# Balancement de la vue au rythme des pas.
	var vitesse := plan.length()
	_pas += vitesse * delta * 1.9
	var ampli := clampf(vitesse / MARCHE, 0.0, 1.4)
	camera.position = Vector3(sin(_pas * PI) * 0.012 * ampli, YEUX + absf(sin(_pas * PI)) * -0.022 * ampli, 0)
	camera.rotation = Vector3(_tangage, 0, sin(_pas * PI) * 0.004 * ampli)
