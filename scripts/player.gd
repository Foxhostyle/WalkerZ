extends CharacterBody3D
## Un joueur. Le joueur local lit le clavier et la souris ;
## les autres sont des "marionnettes" déplacées d'après le réseau.

const Items := preload("res://scripts/items.gd")
const Traits := preload("res://scripts/traits.gd")
const Layout := preload("res://scripts/layout.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Windows := preload("res://scripts/sim/windows.gd")

const WALK_SPEED := 3.5
const SPRINT_SPEED := 6.0
const CROUCH_SPEED := 1.6
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025
const REACH := 3.0
const EYE_HEIGHT := 1.6
const CROUCH_EYE := 1.0
const STAMINA_DRAIN := 11.0   # souffle perdu par seconde de course (sur 100)
const STAMINA_GAIN := 7.0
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
var stamina := 100.0

var _head: Node3D
var _camera: Camera3D
var _model: Node3D  # corps visible des autres joueurs (personnage animé, piloté par le réseau)
var _label: Label3D
var _hand: Node3D   # ce que le joueur tient
var _hand_rest := Vector3.ZERO
var _weapon := "?"  # valeur impossible : force le premier affichage
var _dead := false
var _crouch := false
var _winded := false          # à bout de souffle : il faut récupérer avant de recourir
var _next_attack := 0.0
var _swing: Tween
var _stride := 0.0
var _limp := 0.0              # phase du pas, quand on boite
var _shake := 0.0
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
		collision_mask = 1 | 8 | 32  # bloqué par le décor, les zombies, les habitants et les vitres
		_camera = Camera3D.new()
		_camera.far = 1200.0
		_head.add_child(_camera)
		_camera.make_current()
		_camera.add_child(_hand)
		Net.respawned.connect(_on_respawned)
		Net.climbed.connect(_on_climbed)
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


## Affiche ce que le joueur tient : une arme, une lampe, ou son poing s'il n'a rien.
func set_weapon(type: String) -> void:
	if type == _weapon:
		return
	_weapon = type
	if not is_local:
		_model.batte_visible = type != ""
		return
	if Net.world != null and Net.world.decor != null:
		Net.world.decor.lampe_permise = Items.TYPES.get(type, {}).has("lumiere")
	if _swing != null:
		_swing.kill()
	for child in _hand.get_children():
		child.queue_free()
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
		# La vue tombe au sol.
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


## Une explosion proche secoue la vue.
func shake(force: float) -> void:
	_shake = maxf(_shake, force)


## Marionnette : se rapproche en douceur de la dernière position reçue.
func apply_state(state: Dictionary, delta: float) -> void:
	var target: Vector3 = state["pos"]
	if global_position.distance_to(target) > 5.0:
		global_position = target
	else:
		global_position = global_position.lerp(target, minf(1.0, 15.0 * delta))
	rotation.y = lerp_angle(rotation.y, state["yaw"], minf(1.0, 15.0 * delta))
	_head.rotation.x = state["pitch"]
	_model.suivre(global_position, rotation.y)
	var pitch: float = state["pitch"]
	var devant := -global_transform.basis.z
	_model.regarder(global_position + Vector3(0, EYE_HEIGHT, 0) + (devant * cos(pitch) + Vector3.UP * sin(pitch)) * 6.0)


func _asleep() -> bool:
	return bool(Net.status.get("dort", false))


func _unhandled_input(event: InputEvent) -> void:
	if not is_local:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if captured and not _dead and not _asleep():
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
	if _dead or _asleep():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_attack:
		return
	var weapon: Dictionary = Items.arme(_weapon)
	# Frapper essouffle, d'autant plus que l'arme est lourde ; à bout de souffle, les coups sont lents.
	var profil: Dictionary = Net.status.get("profil", {})
	# Un bras blessé arme lentement (l'hôte applique la même règle).
	var lent := float((Net.status.get("effets", {}) as Dictionary).get("coup_lent", 1.0))
	_next_attack = now + float(weapon["delai"]) * (1.6 if _winded else 1.0) * lent
	stamina = maxf(0.0, stamina - (3.0 + 8.0 * float(weapon["delai"])) * Traits.factor(profil, "combat"))
	if stamina <= 0.0:
		_winded = true
	play_attack()
	await get_tree().create_timer(HIT_DELAY).timeout
	Net.request_attack()


func _physics_process(delta: float) -> void:
	if _climb > 0.0:
		_climbing(delta)
		return
	if not is_on_floor():
		velocity.y -= _gravity * delta
	var effets: Dictionary = Net.status.get("effets", {})
	var dir := Vector3.ZERO
	var speed := WALK_SPEED
	var sprinting := false
	var libre := not _dead and not _asleep()
	if libre:
		if is_on_floor() and Input.is_action_just_pressed("sauter") and stamina > 8.0:
			# Chargé, on saute moins haut et ça coûte plus de souffle.
			var charge := float(effets.get("charge", 0.0))
			velocity.y = JUMP_SPEED * (1.0 - 0.3 * minf(charge, 1.0))
			stamina -= 6.0 * (1.0 + charge)
		var input := Input.get_vector("gauche", "droite", "avancer", "reculer")
		dir = (transform.basis * Vector3(input.x, 0, input.y)).normalized()
		_crouch = Input.is_action_pressed("accroupi")
		if _crouch:
			speed = CROUCH_SPEED
		elif Input.is_action_pressed("courir") and not _winded and dir != Vector3.ZERO and float(effets.get("course", 1.0)) > 0.05:
			# Une jambe blessée ne court plus qu'à moitié, ou plus du tout.
			speed = lerpf(WALK_SPEED, SPRINT_SPEED, float(effets.get("course", 1.0)))
			sprinting = true
	else:
		_crouch = false
	speed *= float(effets.get("vitesse", 1.0)) * Forest.wade(global_position)   # dans la rivière, on patauge
	# Le souffle : courir l'épuise, d'autant plus vite que le corps va mal.
	var endurance := maxf(0.2, float(effets.get("endurance", 1.0)))
	if sprinting:
		stamina = maxf(0.0, stamina - STAMINA_DRAIN / endurance * delta)
		if stamina <= 0.0:
			_winded = true
	else:
		stamina = minf(100.0, stamina + STAMINA_GAIN * endurance * delta)
		if stamina > 30.0:
			_winded = false
	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	move_and_slide()

	var flat_speed := Vector2(velocity.x, velocity.z).length()
	Net.send_state(global_position, rotation.y, _head.rotation.x, flat_speed, _crouch)
	_view(delta, effets, flat_speed)

	var target := {}
	if libre and not _ui_open():
		target = _looked()
	if hud != null:
		hud.show_target(target, _asleep())
		hud.set_stamina(stamina, _winded)
	if _asleep():
		if Input.is_action_just_pressed("interagir"):
			Net.request("sleep", [false])
	elif not target.is_empty():
		if Input.is_action_just_pressed("interagir"):
			_interact(target, false)
		elif Input.is_action_just_pressed("interagir2"):
			_interact(target, true)


## La lumière tenue en main : il faut une pile qui marche, et l'hôte sait si elle est allumée.
var _light_sent := false

func _light() -> void:
	if Net.world == null or Net.world.decor == null:
		return
	var charge := false
	for it: Dictionary in Net.inventory:
		if it["slot"] == "main" and Items.TYPES.get(it["type"], {}).has("lumiere"):
			charge = float((it.get("etat", {}) as Dictionary).get("pile", 1.0)) > 0.0
	Net.world.decor.lampe_permise = charge
	var on: bool = Net.world.decor.lampe_allumee()
	if on != _light_sent:
		_light_sent = on
		Net.request("light", [on])


## Le myope sans ses lunettes : tout ce qui est à plus de quelques mètres est flou.
func _myopia(on: bool) -> void:
	if on == (_camera.attributes != null):
		return
	if not on:
		_camera.attributes = null
		return
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = 5.0
	attr.dof_blur_far_transition = 12.0
	attr.dof_blur_amount = 0.14
	_camera.attributes = attr


## Hauteur des yeux, tremblements, secousses, bruits de pas.
func _view(delta: float, effets: Dictionary, flat_speed: float) -> void:
	if _dead:
		return
	var hauteur := CROUCH_EYE if _crouch else EYE_HEIGHT
	if _asleep():
		hauteur = 0.6
	_head.position.y = lerpf(_head.position.y, hauteur, minf(1.0, 10.0 * delta))
	var tremble := float(effets.get("tremble", 0.0)) * 0.006 + _shake * 0.05
	_light()
	_myopia(effets.get("myope", false))
	_shake = maxf(0.0, _shake - delta * 1.5)
	_camera.h_offset = randf_range(-1.0, 1.0) * tremble
	_camera.v_offset = randf_range(-1.0, 1.0) * tremble
	# La boiterie : à chaque pas sur la jambe blessée, la vue plonge et penche.
	var boite := float(effets.get("boite", 0.0))
	var appui := 0.0
	if boite > 0.02 and is_on_floor() and flat_speed > 0.3:
		_limp += flat_speed * delta * 2.2
		appui = pow(maxf(0.0, sin(_limp)), 2.0) * boite
	_camera.v_offset -= appui * 0.09
	_camera.rotation.z = lerpf(_camera.rotation.z, -appui * 0.07, minf(1.0, 12.0 * delta))
	if is_on_floor() and flat_speed > 0.5:
		_stride += flat_speed * delta
		if _stride > (2.2 if flat_speed > 4.5 else 1.5):
			_stride = 0.0
			if Net.world != null:
				var dehors := Layout.building_at(global_position).is_empty() and absf(global_position.z) > 3.2
				var pas: String = {"eau": "pas_eau", "feuilles": "pas_feuilles"}.get(Forest.ground(global_position), "pas_herbe" if dehors else "pas")
				Net.world.sound(pas, null, -18.0 if _crouch else (-6.0 if flat_speed > 4.5 else -11.0))


func _ui_open() -> bool:
	return hud != null and hud.inventory.visible


func _on_respawned(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	rotation.y = PI / 2.0 if pos.x > 0.0 else -PI / 2.0
	_head.rotation.x = 0.0
	stamina = 100.0


## L'hôte nous fait enjamber une fenêtre : on passe lentement, sans pouvoir rien faire d'autre.
var _climb := 0.0
var _climb_time := 1.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO

func _on_climbed(to: Vector3, seconds: float) -> void:
	_climb_time = maxf(0.1, seconds)
	_climb = _climb_time
	_climb_from = global_position
	_climb_to = Vector3(to.x, global_position.y, to.z)
	velocity = Vector3.ZERO


func _climbing(delta: float) -> void:
	_climb -= delta
	var k := clampf(1.0 - _climb / _climb_time, 0.0, 1.0)
	var p := _climb_from.lerp(_climb_to, smoothstep(0.0, 1.0, k))
	p.y = _climb_from.y + sin(k * PI) * 0.55
	global_position = p
	_head.position.y = lerpf(_head.position.y, CROUCH_EYE, minf(1.0, 8.0 * delta))   # on passe courbé
	Net.send_state(global_position, rotation.y, _head.rotation.x, 0.6, true)
	if hud != null:
		hud.show_target({}, false)


## Ce que le joueur regarde et peut toucher : {kind, …} ou {}.
##   item (id)  ·  door (id)  ·  furniture (type, building)  ·  actor (id)
func _looked() -> Dictionary:
	var from := _camera.global_position
	var to := from - _camera.global_transform.basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 8 | 16)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}
	var collider: Object = hit["collider"]
	if collider.has_meta("item_id"):
		return {"kind": "item", "id": int(collider.get_meta("item_id"))}
	if collider.has_meta("door_id"):
		return {"kind": "door", "id": int(collider.get_meta("door_id"))}
	if collider.has_meta("window_id"):
		return {"kind": "window", "id": int(collider.get_meta("window_id"))}
	if collider.has_meta("furniture"):
		return {"kind": "furniture", "type": str(collider.get_meta("furniture")), "building": int(collider.get_meta("building")),
			"meuble": int(collider.get_meta("meuble", -1))}
	if collider.get("actor_id") != null:
		return {"kind": "actor", "id": int(collider.get("actor_id"))}
	return {}


## E : l'action évidente. F : l'autre (remplir une bouteille, dire à son animal de rester).
func _interact(target: Dictionary, second: bool) -> void:
	match target["kind"]:
		"item":
			var id: int = target["id"]
			if not Net.world_items.has(id):
				return
			if Items.TYPES[Net.world_items[id]["type"]].has("fixe"):
				Net.request("use_placed", [id])
			elif not second:
				Net.request_pickup(id)
				Net.world.sound("ramasse")
		"door":
			if not second:
				Net.request("toggle_door", [target["id"]])
		"window":
			# E : ouvrir, fermer, dégager le verre. F : l'enjamber si on peut, sinon le rideau.
			var fen: Dictionary = Windows.state(Net.windows, int(target["id"]))
			if not second:
				Net.request("toggle_window", [target["id"], "ouvrir"])
			elif Windows.passable(fen):
				Net.request("climb_window", [target["id"]])
			else:
				Net.request("toggle_window", [target["id"], "rideau"])
		"furniture":
			match target["type"]:
				"lit":
					if not second:
						Net.request("sleep", [true])
				"evier", "riviere":
					var uid := -1
					if second:
						for it: Dictionary in Net.inventory:
							if it["type"] in ["bouteille", "casserole"] or (it["type"] in ["eau", "casserole_eau"] and Items.quantity(it["type"], it["etat"]) < int(Items.TYPES[it["type"]]["q"])):
								uid = int(it["uid"])
								break
						if uid < 0:
							Net.notice.emit("Rien à remplir.")
							return
					Net.request("tap", [uid])
					if Net.flags.get("eau", true) or target["type"] == "riviere":
						Net.world.sound("robinet" if second else "boit")
				"cuve", "generateur":
					if not second:
						Net.request("use_furniture", [target["type"]])
				_:
					# Un meuble qui s'ouvre : l'hôte dit ce qu'on y découvre, peu à peu.
					var cle := Layout.store_key(int(target["building"]), int(target.get("meuble", -1)))
					if not second and not Layout.store_at(cle).is_empty():
						Net.request("open_store", [cle])
		"actor":
			if second:
				Net.request("pet_stay")
			else:
				Net.request("talk", [target["id"]])
