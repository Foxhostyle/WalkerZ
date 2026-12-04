extends CharacterBody3D
## Un joueur. Le joueur local lit le clavier et la souris ;
## les autres sont des "marionnettes" déplacées d'après le réseau.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Corps := preload("res://scripts/corps.gd")
const Faune := preload("res://scripts/faune.gd")

const WALK_SPEED := 3.5
const SPRINT_SPEED := 6.0
const CROUCH_SPEED := 1.0     # accroupi : assez lent pour ne pas être entendu
const CROUCH_EYE := 1.0
const BREATH_SPRINT := 5.5    # souffle dépensé par seconde de course (18 s à vide, sac léger)
const BREATH_JUMP := 6.0
const HOLD_TIMES := {"forcer": 4.0, "arracher": 3.0, "barricader": 3.0}
const BOIL_TIME := 4.0       # secondes pour faire bouillir une bouteille
const COOK_TIME := 6.0       # secondes pour cuire un morceau de viande
const BUTCHER_TIME := 4.0    # secondes pour tirer un morceau d'une carcasse
const SEARCH_TIME := 2.0     # secondes pour fouiller un meuble  # gestes longs (s)
const LIGHT_LOAD := 8.0       # kilos portés sans gêne
const HEAVY_LOAD := 30.0      # au-delà, on ne peut pas faire pire
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025
const REACH := 3.0
const EYE_HEIGHT := 1.6
const HIT_DELAY := 0.15  # temps entre le début du geste et l'impact
const GUN_REST := Vector3(-88, 0, 4)     # fusil épaulé : le canon pointe droit devant
const BAT_REST := Vector3(-60, 0, 8)     # batte tenue au repos (degrés)
const BAT_STRIKE := Vector3(-95, 55, 20)  # batte en fin de coup : elle balaie l'écran vers la gauche
const FIST_VIEW := Vector3(0.3, -0.36, -0.55)    # position du poing à l'écran
const WEAPON_VIEW := Vector3(0.45, -0.55, -0.55)  # position de la main qui tient une arme
const SKIN := Color(0.85, 0.68, 0.55)
const Personnage := preload("res://scripts/vitrine/personnage.gd")

var peer_id := 1
var is_local := false
var hud: Node = null
var tenue := {}   # vêtements choisis par ce joueur (scripts/tenue.gd)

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
var _hold := ""             # geste long en cours sur une ouverture ("forcer", "arracher", "barricader")
var _hold_id := -1
var _hold_time := 0.0
var _search_time := 0.0
var _asleep := false
var _boil_time := 0.0
var _butcher_time := 0.0
var _puppet_torch: SpotLight3D
var _vaulting := false     # en train d'enjamber une fenêtre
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
		_model.graine = int(tenue.get("corps", peer_id))
		_model.tenue = tenue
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
		if type != "batte":
			# Les autres outils sont modelés couchés : on les redresse, tenus par un bout.
			visual.rotation.x = -PI / 2.0
			visual.position.y = float(Items.TYPES[type]["taille"].z) / 2.0
		if type == "fusil":
			_hand.rotation_degrees = GUN_REST
			visual.position.y = 0.3
		_hand.add_child(visual)


## Endormi : le joueur local ne voit plus rien (voir hud.gd) ; les autres le voient couché.
func set_asleep(asleep: bool) -> void:
	if asleep == _asleep:
		return
	_asleep = asleep
	if is_local or _dead:
		return
	if asleep:
		_model.direction_coup = Vector3.ZERO
		_model.jouer("chute")
	else:
		_model.relever(global_position, rotation.y)


## La lampe torche des autres joueurs : un faisceau qui part de leur tête, visible de loin.
## (Celle du joueur local est posée sur sa caméra par decor.gd.)
func set_torch(on: bool) -> void:
	if is_local:
		return
	if _puppet_torch == null:
		if not on:
			return
		_puppet_torch = SpotLight3D.new()
		_puppet_torch.light_color = Color(1.0, 0.93, 0.8)
		_puppet_torch.light_energy = 6.0
		_puppet_torch.spot_range = 28.0
		_puppet_torch.spot_angle = 26.0
		_puppet_torch.light_volumetric_fog_energy = 2.0
		_puppet_torch.position = Vector3(0.2, -0.3, -0.25)
		_head.add_child(_puppet_torch)
	_puppet_torch.visible = on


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
	if _weapon != "fusil":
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
	elif _weapon == "fusil":
		# Le recul : le canon se cabre puis revient.
		_swing.tween_property(_hand, "rotation_degrees", GUN_REST + Vector3(14, 0, 0), 0.05)
		_swing.parallel().tween_property(_hand, "position", _hand_rest + Vector3(0, 0.03, 0.1), 0.05)
		_swing.tween_property(_hand, "rotation_degrees", GUN_REST, 0.3)
		_swing.parallel().tween_property(_hand, "position", _hand_rest, 0.3)
	elif _weapon == "couteau":
		# On plante : la lame part droit devant, puis revient.
		_swing.tween_property(_hand, "rotation_degrees", Vector3(-98, 0, 0), 0.07)
		_swing.parallel().tween_property(_hand, "position", _hand_rest + Vector3(-0.2, 0.28, -0.3), 0.09)
		_swing.tween_interval(0.08)
		_swing.tween_property(_hand, "rotation_degrees", BAT_REST, 0.25)
		_swing.parallel().tween_property(_hand, "position", _hand_rest, 0.25)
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
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4 and not _dead:
		Net.request_torch(not bool(Net.players.get(Net.my_id(), {}).get("torch", false)))
		return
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
	var now := Net.clock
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
	# Fusil vide : pas de recul, juste le clic (c'est l'hôte qui le fait entendre).
	var vide := false
	if Items.is_gun(_weapon):
		for it in Net.inventory:
			if it["slot"] == "main" and float(it.get("etat", 0.0)) < 1.0:
				vide = true
	if not vide:
		play_attack()
	await get_tree().create_timer(HIT_DELAY).timeout
	Net.request_attack()


func _physics_process(delta: float) -> void:
	if _asleep and not _dead:
		# Endormi : on ne bouge pas, on ne voit rien. Espace ou E pour se lever.
		velocity = Vector3.ZERO
		_head.position.y = lerpf(_head.position.y, 0.35, minf(1.0, 6.0 * delta))
		Net.send_state(global_position, rotation.y, _head.rotation.x, 0.0, true)
		if Input.is_action_just_pressed("sauter") or Input.is_action_just_pressed("interagir"):
			Net.request_sleep(false)
		if hud != null:
			hud.show_prompt(-1, "Tu dors.   [Espace] Te lever")
		_body_sounds()
		return
	if _vaulting:
		Net.send_state(global_position, rotation.y, _head.rotation.x, 1.5, true)
		return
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
	var opening_id := -1
	var container_id := -1
	var looked_tap := -1
	var looked_fire := -1
	var looked_carcass := -1
	var bed_prompt := ""
	if not _dead and not _inventory_open():
		var looked := _looked()
		item_id = looked[0]
		opening_id = looked[1]
		container_id = looked[2]
		looked_tap = looked[3]
		looked_fire = looked[4]
		looked_carcass = looked[6]
		if looked[5] >= 0:
			bed_prompt = "[E] Dormir"
			if Input.is_action_just_pressed("interagir"):
				Net.request_sleep(true, looked[5])
	# Faute de lit, on peut dormir par terre (B) : on récupère deux fois moins vite.
	if not _dead and not _inventory_open() and Input.is_action_just_pressed("dormir"):
		Net.request_sleep(true, -1)
	var action := _opening(opening_id, delta)
	if bed_prompt != "":
		action = bed_prompt
	if looked_fire >= 0:
		# Un feu : y faire bouillir l'eau du robinet (E maintenu), y remettre une planche (F).
		var parts: Array[String] = []
		if _has("viande_crue"):
			# La viande d'abord : elle n'attend pas.
			parts.append("[E maintenu] Cuire un morceau de viande")
			if Input.is_action_pressed("interagir"):
				_boil_time += delta
				parts[0] = "La viande cuit… %d %%" % int(100.0 * _boil_time / COOK_TIME)
				if _boil_time >= COOK_TIME:
					_boil_time = 0.0
					Net.request_fire(looked_fire, "cuire")
			else:
				_boil_time = 0.0
		elif _has("eau_robinet"):
			parts.append("[E maintenu] Faire bouillir une bouteille")
			if Input.is_action_pressed("interagir"):
				_boil_time += delta
				parts[0] = "L'eau chauffe… %d %%" % int(100.0 * _boil_time / BOIL_TIME)
				if _boil_time >= BOIL_TIME:
					_boil_time = 0.0
					Net.request_fire(looked_fire, "bouillir")
			else:
				_boil_time = 0.0
		if _has("planche"):
			parts.append("[F] Remettre une planche")
			if Input.is_action_just_pressed("action2"):
				Net.request_fire(looked_fire, "nourrir")
		action = "      ".join(parts)
	else:
		_boil_time = 0.0
	if looked_tap >= 0:
		action = "[E] Remplir une bouteille" if _has("bouteille_vide") else "[E] Boire au robinet"
		if Input.is_action_just_pressed("interagir"):
			Net.request_tap(looked_tap)
	if container_id >= 0:
		action = _search(container_id, delta)
	else:
		_search_time = 0.0
	if looked_carcass >= 0 and Net.animals.has(looked_carcass):
		# Une carcasse : on en tire la viande au couteau, morceau par morceau.
		var bete: String = Faune.ESPECES[Net.animals[looked_carcass]["espece"]]["nom"]
		if not _has("couteau"):
			action = "Un %s mort. Il faut un couteau pour le dépecer." % bete
		elif Input.is_action_pressed("interagir"):
			_butcher_time += delta
			action = "Tu dépèces… %d %%" % int(100.0 * _butcher_time / BUTCHER_TIME)
			if _butcher_time >= BUTCHER_TIME:
				_butcher_time = 0.0
				Net.request_butcher(looked_carcass)
		else:
			_butcher_time = 0.0
			action = "[E maintenu] Dépecer le %s" % bete
	else:
		_butcher_time = 0.0
	if not _dead and not _inventory_open():
		if action == "" and item_id < 0:
			action = _piste_visee()
		# Sentir le vent : il porte ton odeur vers le gibier qui est sous lui.
		if Input.is_action_just_pressed("vent"):
			Net.notice.emit(_vent_senti())
	if hud != null:
		hud.show_prompt(item_id, action)
	if item_id >= 0 and Input.is_action_just_pressed("interagir"):
		Net.request_pickup(item_id)


func _has(type: String) -> bool:
	for it in Net.inventory:
		if it["type"] == type:
			return true
	return false


## L'empreinte ou le sang qu'on regarde au sol, à ses pieds : ce qu'on y lit, ou "".
func _piste_visee() -> String:
	if Net.world == null or Net.world.pistes == null:
		return ""
	var from := _camera.global_position
	var dir := -_camera.global_transform.basis.z
	if dir.y > -0.2:
		return ""
	var t := (from.y - 0.02) / -dir.y
	if t > REACH + 1.5:
		return ""
	var trace: Dictionary = Net.world.pistes.lire(from + dir * t)
	return "" if trace.is_empty() else Net.world.pistes.texte(trace)


## Le vent, comme on le sent sur son visage : d'où il vient, et par rapport à soi.
func _vent_senti() -> String:
	var souffle := Faune.vent(Net.age)
	var regard := Vector2(-sin(rotation.y), -cos(rotation.y))
	var face := regard.dot(-souffle.normalized())      # 1 : on l'a en pleine figure
	var travers := regard.cross(-souffle.normalized())  # > 0 : il vient de la droite
	var ou := "de face"
	if face < -0.7:
		ou = "dans le dos"
	elif face < 0.7:
		ou = "de la droite" if travers > 0.0 else "de la gauche"
	var force := "Une brise" if souffle.length() < 0.5 else ("Le vent" if souffle.length() < 0.85 else "Un vent soutenu")
	var origine := Faune.cap(-souffle)
	origine = "du " + origine.trim_prefix("le ") if origine.begins_with("le ") else "de " + origine
	return "%s vient %s : tu l'as %s." % [force, origine, ou]


## Fouiller le meuble visé : garder E enfoncé. Renvoie le texte à afficher.
func _search(id: int, delta: float) -> String:
	if not Input.is_action_pressed("interagir"):
		_search_time = 0.0
		return "[E maintenu] Fouiller"
	_search_time += delta
	if _search_time >= SEARCH_TIME:
		_search_time = 0.0
		Net.request_search(id)
		return ""
	return "Tu fouilles… %d %%" % int(100.0 * _search_time / SEARCH_TIME)


## Portes et fenêtres : ce qu'on peut faire sur celle qu'on vise, et le faire.
## Un geste court part à l'appui ; un geste long (forcer, arracher, barricader) demande de
## garder la touche enfoncée sans quitter l'ouverture des yeux. Renvoie le texte à afficher.
func _opening(id: int, delta: float) -> String:
	if id < 0 or not Net.openings.has(id) or Net.world == null:
		_hold = ""
		return ""
	var spec: Dictionary = Net.world.opening_spec(id)
	var state: Dictionary = Net.openings[id]
	var inside := (global_position - Layout.centre_ouverture(spec)).dot(Layout.dehors(spec)) < 0.0
	# [texte, action sur E, E maintenu ?, texte de F, action sur F, F maintenu ?]
	var e_text := ""
	var e_action := ""
	var f_text := ""
	var f_action := ""
	if spec["type"] == "porte":
		var clouable := _has("planche") and _has("marteau") and int(state.get("planches", 0)) < Layout.PLANCHES_MAX and int(state["pv"]) > 0
		if int(state.get("planches", 0)) > 0:
			e_text = "Arracher une planche (%d)" % int(state["planches"])
			e_action = "arracher"
			if clouable:
				f_text = "Clouer une planche"
				f_action = "barricader"
		elif int(Net.moving.get(id, 0)) > Time.get_ticks_msec():
			e_text = "D'un coup (bruyant)"
			e_action = "basculer"
		elif state["ouverte"]:
			e_text = "Fermer doucement"
			e_action = "basculer"
		elif state["verrou"] and not inside:
			e_text = "Forcer la porte (verrouillée)"
			e_action = "forcer"
		else:
			e_text = "Ouvrir doucement"
			e_action = "basculer"
			if inside:
				f_text = "Déverrouiller" if state["verrou"] else "Verrouiller"
				f_action = "verrouiller"
			# Marteau en main : c'est qu'on veut clouer, pas tourner le verrou.
			if clouable and (not inside or _weapon == "marteau"):
				f_text = "Clouer une planche"
				f_action = "barricader"
	else:
		var has_plank := false
		for it in Net.inventory:
			if it["type"] == "planche":
				has_plank = true
		if int(state["planches"]) > 0:
			e_text = "Arracher une planche (%d)" % int(state["planches"])
			e_action = "arracher"
		elif state["vitre"]:
			e_text = "Casser la vitre"
			e_action = "casser"
		else:
			e_text = "Enjamber la fenêtre"
			e_action = "franchir"
		if has_plank and _has("marteau") and int(state["planches"]) < Layout.PLANCHES_MAX:
			f_text = "Clouer une planche"
			f_action = "barricader"

	# Geste long en cours : il avance tant que la touche reste enfoncée.
	for pair: Array in [[e_action, "interagir"], [f_action, "action2"]]:
		var wanted: String = pair[0]
		if not HOLD_TIMES.has(wanted):
			continue
		if Input.is_action_pressed(pair[1]):
			if _hold != wanted or _hold_id != id:
				_hold = wanted
				_hold_id = id
				_hold_time = 0.0
			_hold_time += delta
			var total: float = Items.duree_geste(wanted, _weapon, Net.inventory)
			if _hold_time >= total:
				_hold = ""
				_hold_time = 0.0
				Net.request_opening(id, wanted)
				return ""
			return "%s… %d %%" % [e_text if wanted == e_action else f_text, int(100.0 * _hold_time / total)]
		elif _hold == wanted:
			_hold = ""
	if e_action != "" and not HOLD_TIMES.has(e_action) and Input.is_action_just_pressed("interagir"):
		if e_action == "franchir":
			_vault(id, spec)
		else:
			Net.request_opening(id, e_action)
	if f_action != "" and not HOLD_TIMES.has(f_action) and Input.is_action_just_pressed("action2"):
		Net.request_opening(id, f_action)
	var text := "[E%s] %s" % [" maintenu" if HOLD_TIMES.has(e_action) else "", e_text]
	if f_text != "":
		text += "      [F%s] %s" % [" maintenu" if HOLD_TIMES.has(f_action) else "", f_text]
	return text


## Enjambe une fenêtre sans vitre ni planches : on passe l'appui et on retombe de l'autre côté.
func _vault(id: int, spec: Dictionary) -> void:
	var centre := Layout.centre_ouverture(spec)
	var out := Layout.dehors(spec)
	var side := 1.0 if (global_position - centre).dot(out) >= 0.0 else -1.0
	var sill := Vector3(centre.x, float(spec["v0"]) + 0.05, centre.z)
	var landing := Vector3(centre.x, 0.05, centre.z) - out * side * 0.95
	_vaulting = true
	velocity = Vector3.ZERO
	var mask := collision_mask
	collision_mask = 0
	Net.request_opening(id, "franchir")
	var tween := create_tween()
	tween.tween_property(self, "global_position", sill + out * side * 0.35, 0.3)
	tween.parallel().tween_property(_head, "position:y", CROUCH_EYE - 0.25, 0.3)
	tween.tween_property(self, "global_position", sill - out * side * 0.35, 0.35)
	tween.tween_property(self, "global_position", landing, 0.3)
	await tween.finished
	collision_mask = mask
	_vaulting = false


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
	var dedans := Sons.a_l_interieur(global_position)
	Sons.boucle("vent", 0.35 if dedans else 1.0)
	Sons.boucle("pluie", 0.0 if not Net.rain else (0.4 if dedans else 1.0))
	# Le feu le plus proche crépite, de plus en plus fort à mesure qu'on s'en approche.
	var feu := 0.0
	for fire_id: int in Net.fires:
		feu = maxf(feu, 1.0 - (Net.fires[fire_id]["pos"] as Vector3).distance_to(global_position) / 12.0)
	Sons.boucle("feu", feu)


func _inventory_open() -> bool:
	return hud != null and hud.inventory.visible


func _on_respawned() -> void:
	global_position = Layout.respawn_point(peer_id)
	velocity = Vector3.ZERO
	breath = 100.0
	winded = false
	rotation.y = 0.0
	_head.rotation.x = 0.0


## Ce que le joueur vise à portée de main : [id d'objet, id d'ouverture, id de meuble, id de robinet], -1 si rien.
func _looked() -> Array:
	var from := _camera.global_position
	var to := from - _camera.global_transform.basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 3)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var out := [-1, -1, -1, -1, -1, -1, -1]
	if hit.is_empty():
		return out
	var collider: Object = hit["collider"]
	var metas := ["item_id", "ouverture_id", "meuble_id", "robinet_id", "feu_id", "lit_id", "carcasse_id"]
	for k in metas.size():
		if collider.has_meta(metas[k]):
			out[k] = int(collider.get_meta(metas[k]))
			break
	return out
