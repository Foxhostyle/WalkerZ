extends CharacterBody3D
## Un joueur. Le joueur local lit le clavier et la souris ;
## les autres sont des "marionnettes" déplacées d'après le réseau.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Corps := preload("res://scripts/corps.gd")

const WALK_SPEED := 3.5
const SPRINT_SPEED := 6.0
const CROUCH_SPEED := 1.0     # accroupi : assez lent pour ne pas être entendu
const CROUCH_EYE := 1.0
const BREATH_SPRINT := 5.5    # souffle dépensé par seconde de course (18 s à vide, sac léger)
const BREATH_JUMP := 6.0
const LIGHT_LOAD := 8.0       # kilos portés sans gêne
const HEAVY_LOAD := 30.0      # au-delà, on ne peut pas faire pire
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025
const REACH := 3.0
const EYE_HEIGHT := 1.6
const HIT_DELAY := 0.15  # temps entre le début du geste et l'impact
const BAT_REST := Vector3(-60, 0, 8)     # batte tenue au repos (degrés)
const BAT_STRIKE := Vector3(-95, 55, 20)  # batte en fin de coup : elle balaie l'écran vers la gauche
const FIST_VIEW := Vector3(0.3, -0.36, -0.55)    # position du poing à l'écran
const WEAPON_VIEW := Vector3(0.45, -0.55, -0.55)  # position de la main qui tient une arme
const SKIN := Color(0.85, 0.68, 0.55)
const Personnage := preload("res://scripts/vitrine/personnage.gd")

var peer_id := 1
var is_local := false
var hud: Node = null

var _head: Node3D
var _camera: Camera3D
var _model: Node3D  # corps visible des autres joueurs (personnage animé, piloté par le réseau)
var _label: Label3D
var _hand: Node3D   # ce que le joueur tient
var _hand_rest := Vector3.ZERO
var _weapon := "?"  # valeur impossible : force le premier affichage
var _dead := false
var breath := 100.0        # souffle : la course et les coups le dépensent
var winded := false        # à bout de souffle : plus de course tant qu'on n'a pas récupéré
var crouched := false
var _fall_speed := 0.0
var _stride := 0.0          # distance parcourue depuis le dernier pas entendu
var _next_attack := 0.0
var _swing: Tween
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
	_hand = Node3D.new()

	if is_local:
		add_to_group("local_player")
		collision_layer = 4     # couche "joueurs"
		collision_mask = 1 | 8  # bloqué par le décor et par les zombies
		_camera = Camera3D.new()
		_head.add_child(_camera)
		_camera.make_current()
		_camera.add_child(_hand)
		Net.respawned.connect(_on_respawned)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		# Les marionnettes ne bloquent ni les joueurs ni le regard.
		collision_layer = 0
		collision_mask = 0
		set_physics_process(false)
		_model = Personnage.new()
		_model.type = "survivant"
		_model.graine = peer_id
		add_child(_model)
		_model.suivre(global_position, rotation.y)
		_hand.free()
		_hand = null
		_label = Label3D.new()
		_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_label.position.y = 2.1
		_label.font_size = 48
		_label.pixel_size = 0.004
		add_child(_label)
	set_weapon("")


func set_display_name(pname: String) -> void:
	if _label != null:
		_label.text = pname


## Affiche ce que le joueur tient : une arme, ou son poing s'il n'a rien.
func set_weapon(type: String) -> void:
	if type == _weapon:
		return
	_weapon = type
	if not is_local:
		_model.batte_visible = type != ""
		return
	if _swing != null:
		_swing.kill()
	for child in _hand.get_children():
		child.queue_free()
	if is_local:
		_hand_rest = FIST_VIEW if type == "" else WEAPON_VIEW
	_hand.position = _hand_rest
	if type == "":
		_hand.rotation_degrees = Vector3.ZERO
		var mat := StandardMaterial3D.new()
		mat.albedo_color = SKIN
		var forearm := BoxMesh.new()
		forearm.size = Vector3(0.09, 0.09, 0.45)
		forearm.material = mat
		var fist := MeshInstance3D.new()
		fist.mesh = forearm
		fist.position.z = 0.1
		_hand.add_child(fist)
	else:
		_hand.rotation_degrees = BAT_REST
		var visual := Items.make_mesh(type)
		visual.position.y = 0.28  # tenue par le bas du manche
		_hand.add_child(visual)


func set_dead(dead: bool) -> void:
	if dead == _dead:
		return
	_dead = dead
	if is_local:
		# La vue tombe au sol. Un mort ne gêne plus les zombies : ils ne poussent pas son corps.
		collision_mask = 1 if dead else 1 | 8
		_hand.visible = not dead
		var fall := create_tween().set_parallel()
		fall.tween_property(_head, "position:y", 0.3 if dead else EYE_HEIGHT, 0.4)
		fall.tween_property(_head, "rotation:z", 1.1 if dead else 0.0, 0.4)
	else:
		if dead:
			_model.direction_coup = Vector3.ZERO
			_model.jouer("chute")
		else:
			_model.relever(global_position, rotation.y)
		_label.visible = not dead


## Geste d'attaque (coup de batte ou coup de poing).
func play_attack() -> void:
	Sons.jouer("coup_vide", null if is_local else global_position + Vector3(0, 1.3, 0))
	if not is_local:
		# L'annonce arrive au moment de l'impact : on prend le geste juste avant qu'il fouette.
		_model.jouer("frappe", 0.42)
		return
	if _swing != null:
		_swing.kill()
	_swing = create_tween()
	if _weapon == "":
		_swing.tween_property(_hand, "position", _hand_rest + Vector3(-0.08, 0.06, -0.35), 0.1)
		_swing.tween_property(_hand, "position", _hand_rest, 0.25)
	else:
		_swing.tween_property(_hand, "rotation_degrees", BAT_STRIKE, 0.13)
		_swing.tween_property(_hand, "rotation_degrees", BAT_REST, 0.35)


## Marionnette : se rapproche en douceur de la dernière position reçue.
func apply_state(state: Dictionary, delta: float) -> void:
	var target: Vector3 = state["pos"]
	if global_position.distance_to(target) > 5.0:
		global_position = target
	else:
		global_position = global_position.lerp(target, minf(1.0, 15.0 * delta))
	rotation.y = lerp_angle(rotation.y, state["yaw"], minf(1.0, 15.0 * delta))
	_head.rotation.x = state["pitch"]
	if not _dead:
		_footsteps(delta, float(state["speed"]), bool(state.get("crouched", false)))
	_model.suivre(global_position, rotation.y)
	var pitch: float = state["pitch"]
	var devant := -global_transform.basis.z
	_model.regarder(global_position + Vector3(0, EYE_HEIGHT, 0) + (devant * cos(pitch) + Vector3.UP * sin(pitch)) * 6.0)


func _unhandled_input(event: InputEvent) -> void:
	if not is_local:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if captured and not _dead:
			rotate_y(-event.relative.x * MOUSE_SENSITIVITY)
			_head.rotation.x = clampf(_head.rotation.x - event.relative.y * MOUSE_SENSITIVITY, -1.5, 1.5)
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if captured:
			_try_attack()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif _dead and event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		Net.request_respawn()


func _try_attack() -> void:
	if _dead:
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_attack:
		return
	var weapon: Dictionary = Items.arme(_weapon)
	# Un coup coûte du souffle. Essoufflé ou blessé au bras, on frappe moins souvent.
	var cost := 9.0 if _weapon != "" else 5.0
	var delay := float(weapon["delai"]) / float(Corps.capacites(Net.body)["force"])
	if breath < cost:
		delay *= 1.6
	breath = maxf(0.0, breath - cost)
	_next_attack = now + delay
	play_attack()
	await get_tree().create_timer(HIT_DELAY).timeout
	Net.request_attack()


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var dir := Vector3.ZERO
	var speed := WALK_SPEED
	var can: Dictionary = Corps.capacites(Net.body)
	# Le sac : jusqu'à 8 kg on ne sent rien, ensuite on ralentit et on s'essouffle plus vite.
	var charge := clampf((Items.poids(Net.inventory) - LIGHT_LOAD) / (HEAVY_LOAD - LIGHT_LOAD), 0.0, 1.0)
	var sprinting := false
	if not _dead:
		crouched = Input.is_action_pressed("accroupir")
		if is_on_floor() and Input.is_action_just_pressed("sauter") and not crouched and breath >= BREATH_JUMP:
			velocity.y = JUMP_SPEED
			breath -= BREATH_JUMP
		var input := Input.get_vector("gauche", "droite", "avancer", "reculer")
		dir = (transform.basis * Vector3(input.x, 0, input.y)).normalized()
		speed *= float(can["vitesse"]) * (1.0 - 0.3 * charge)
		if crouched:
			speed = minf(speed, CROUCH_SPEED)
		elif Input.is_action_pressed("courir") and can["course"] and not winded and dir != Vector3.ZERO:
			speed = SPRINT_SPEED * float(can["vitesse"]) * (1.0 - 0.3 * charge)
			sprinting = true
	else:
		crouched = false
	# Souffle : la course le vide, le repos le rend (plus vite immobile).
	var top: float = can["souffle"]
	if sprinting:
		breath -= BREATH_SPRINT * (1.0 + charge) * delta
		if breath <= 0.0:
			breath = 0.0
			winded = true
	else:
		breath = minf(top, breath + (7.0 if dir == Vector3.ZERO else 4.0) * delta)
		if breath > minf(25.0, top * 0.6):
			winded = false
	breath = minf(breath, top)
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	var falling := -velocity.y if not is_on_floor() else 0.0
	move_and_slide()
	# Atterrissage : au-delà d'une certaine vitesse, on se fait mal.
	if is_on_floor() and _fall_speed > 7.0 and not _dead:
		Net.request_fall(_fall_speed)
	_fall_speed = falling if not is_on_floor() else 0.0
	if not _dead:
		_head.position.y = lerpf(_head.position.y, CROUCH_EYE if crouched else EYE_HEIGHT, minf(1.0, 10.0 * delta))

	var ground_speed := Vector2(velocity.x, velocity.z).length()
	Net.send_state(global_position, rotation.y, _head.rotation.x, ground_speed, crouched)
	if is_on_floor() and not _dead:
		_footsteps(delta, ground_speed, crouched)
	_body_sounds()

	var item_id := -1
	if not _dead and not _inventory_open():
		item_id = _looked_item()
	if hud != null:
		hud.show_prompt(item_id)
	if item_id >= 0 and Input.is_action_just_pressed("interagir"):
		Net.request_pickup(item_id)


## Les pas : un par foulée, plus forts en courant, presque muets accroupi. Ce sont les mêmes
## seuils que l'ouïe des zombies : ce qu'on entend de soi, ils l'entendent aussi.
func _footsteps(delta: float, speed: float, low: bool) -> void:
	if speed < 0.3:
		_stride = 0.5
		return
	_stride += speed * delta
	var running := speed > 4.5
	if _stride < (1.05 if running else 0.72):
		return
	_stride = 0.0
	var gain := -18.0 if low else (0.0 if running else -6.0)
	Sons.jouer(Sons.pas_ici(global_position), null if is_local else global_position, gain)


## Ce que le joueur entend de son propre corps, et le vent autour de lui.
func _body_sounds() -> void:
	var bleeding := 0.0
	if not Net.body.is_empty():
		for p: Dictionary in Net.body["plaies"]:
			if not p["bandee"]:
				bleeding += float(p["saigne"])
	if _dead:
		Sons.boucle("souffle", 0.0)
		Sons.boucle("coeur", 0.0)
	else:
		Sons.boucle("souffle", clampf(1.0 - breath / 55.0, 0.0, 1.0))
		Sons.boucle("coeur", maxf(clampf(bleeding / 6.0, 0.0, 1.0), clampf((50.0 - Net.health) / 40.0, 0.0, 1.0)))
	Sons.boucle("vent", 0.35 if Sons.a_l_interieur(global_position) else 1.0)


func _inventory_open() -> bool:
	return hud != null and hud.inventory.visible


func _on_respawned() -> void:
	global_position = Layout.player_spawn(peer_id)
	velocity = Vector3.ZERO
	breath = 100.0
	winded = false
	rotation.y = 0.0
	_head.rotation.x = 0.0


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
