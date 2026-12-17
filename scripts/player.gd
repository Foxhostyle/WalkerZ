extends CharacterBody3D
## Un joueur. Le joueur local lit le clavier et la souris ;
## les autres sont des "marionnettes" déplacées d'après le réseau.

const Items := preload("res://scripts/items.gd")
const Chute := preload("res://scripts/chute.gd")
const Traits := preload("res://scripts/traits.gd")
const Layout := preload("res://scripts/layout.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Grid := preload("res://scripts/grid.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")
const Firearms := preload("res://scripts/sim/firearms.gd")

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
const GUN_REST := Vector3(-86, 0, 3)     # arme à feu : le canon vers l'avant
const FIST_VIEW := Vector3(0.3, -0.36, -0.55)    # position du poing à l'écran
const WEAPON_VIEW := Vector3(0.45, -0.55, -0.55)  # position de la main qui tient une arme
const GUN_VIEW := Vector3(0.27, -0.3, -0.5)      # une arme à feu se tient plus haut : on la voit devant soi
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
var _hand_rot := BAT_REST
var _weapon := "?"  # valeur impossible : force le premier affichage
var _dead := false
var _chute: Node3D        # la chute du corps d'un autre joueur qui vient de mourir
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
		_model.avec_sac = false    # son vrai sac, s'il en porte un : voir set_look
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
		return    # ce que tient une marionnette vient de set_look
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
		# Une arme à feu se tient par la poignée, le canon vers l'avant ; le reste par le bas du manche.
		var info: Dictionary = Items.TYPES.get(type, {})
		_hand_rot = GUN_REST if info.has("feu") else BAT_REST
		_hand.rotation_degrees = _hand_rot
		if info.has("feu"):
			_hand_rest = GUN_VIEW
			_hand.position = _hand_rest
		var visual := Items.make_mesh(type, true)
		if info.has("feu"):
			visual.position.y = 0.16 if info.has("allonge") else 0.03
		else:
			visual.position.y = 0.28
		_hand.add_child(visual)


## Marionnette : ce que les autres voient de ce joueur (voir server.look_of) : ce qu'il tient
## dans chaque main, le sac sur son dos, sa lampe allumée, s'il boite, s'il fouille.
var _look: Dictionary = {}
var _porte: Dictionary = {}      # "main", "main2", "sac" -> le modèle accroché au corps
var _lampe: SpotLight3D
var _halo: MeshInstance3D

func set_look(vu: Dictionary) -> void:
	if is_local or _model == null or vu == _look:
		return
	_look = vu.duplicate()
	var main: String = vu.get("main", "")
	# La batte du personnage est sculptée avec lui ; tout le reste est un objet du jeu qu'on accroche.
	_model.batte_visible = main in ["batte", "batte_cloutee"]
	_model.boiterie = float(vu.get("boite", 0.0))
	_model.penche = 1.0 if int(vu.get("fouille", -1)) >= 0 else 0.0
	for quoi: String in ["main", "main2", "sac"]:
		var type: String = vu.get(quoi, "")
		if quoi == "main" and _model.batte_visible:
			type = ""
		var tenu: Node3D = _porte.get(quoi)
		if tenu != null and tenu.get_meta("type", "") == type:
			continue
		if tenu != null:
			tenu.queue_free()
			_porte.erase(quoi)
		if type == "" or not Items.TYPES.has(type):
			continue
		var pivot := Node3D.new()
		pivot.set_meta("type", type)
		pivot.top_level = true
		var visual := Items.make_mesh(type, quoi != "sac")
		var taille: Vector3 = Items.TYPES[type]["taille"]
		if quoi == "sac":
			visual.position = Vector3(0.0, 0.02, 0.13 + taille.z / 2.0)    # contre le dos
			if taille.x > 0.5:
				visual.rotation.z = 0.5    # un sac de sport se porte en travers
		elif Items.TYPES[type].has("feu"):
			pivot.set_meta("feu", true)
			visual.position.y = 0.16 if Items.TYPES[type].has("allonge") else 0.03    # tenue par la poignée
		elif Items.TYPES[type].has("allonge"):
			visual.position.y = maxf(taille.x, maxf(taille.y, taille.z)) / 2.0 - 0.1    # tenu par le bas du manche
		add_child(pivot)
		pivot.add_child(visual)
		_porte[quoi] = pivot
	var allumee: bool = vu.get("lampe", false)
	if allumee and _lampe == null:
		# Le faisceau éclaire ce qu'il regarde ; le point de lumière se voit de très loin la nuit.
		_lampe = SpotLight3D.new()
		_lampe.position = Vector3(0.2, -0.35, -0.3)
		_lampe.light_color = Color(1.0, 0.93, 0.8)
		_lampe.light_energy = 6.0
		_lampe.spot_range = 28.0
		_lampe.spot_angle = 26.0
		_lampe.spot_angle_attenuation = 0.7
		_lampe.spot_attenuation = 1.3
		_lampe.light_volumetric_fog_energy = 2.0
		_head.add_child(_lampe)
		var boule := SphereMesh.new()
		boule.radius = 0.045
		boule.height = 0.09
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(1.0, 0.95, 0.8)
		mat.emission_enabled = true
		mat.emission = Color(1.0, 0.93, 0.8)
		mat.emission_energy_multiplier = 8.0
		mat.disable_fog = true
		boule.material = mat
		_halo = MeshInstance3D.new()
		_halo.mesh = boule
		_halo.position = Vector3(0.2, -0.35, -0.42)
		_head.add_child(_halo)
	if _lampe != null:
		_lampe.visible = allumee
		_halo.visible = allumee


## Marionnette : vrai si les autres voient ceci ("main", "main2", "sac", "lampe") sur ce joueur.
func shows(quoi: String) -> String:
	if quoi == "lampe":
		return "oui" if _lampe != null and _lampe.visible else ""
	if quoi == "main" and _model != null and _model.batte_visible:
		return str(_look.get("main", ""))
	var tenu: Node3D = _porte.get(quoi)
	return str(tenu.get_meta("type", "")) if tenu != null else ""


## Les objets portés suivent la main ou le dos du personnage.
## Où se tient ce qu'on a en main, d'après l'os de la main. Une arme à feu ne se porte pas
## dressée comme une batte : le canon part vers l'avant et vers le sol.
static func held_pose(os: Transform3D, avant: Vector3, feu: bool) -> Transform3D:
	if not feu:
		return Transform3D(os.basis.orthonormalized(), os.origin)
	var canon := (avant * 0.8 + Vector3.DOWN * 0.6).normalized()
	var cote := avant.cross(Vector3.UP).normalized()
	return Transform3D(Basis(cote, canon, cote.cross(canon)), os.origin)


func _carry() -> void:
	for quoi: String in _porte:
		var os: String = {"main": "batte", "main2": "main_g", "sac": "poitrine"}[quoi]
		var t: Transform3D = _model.os_monde(os)
		(_porte[quoi] as Node3D).global_transform = held_pose(t, -global_transform.basis.z, (_porte[quoi] as Node3D).has_meta("feu"))
		(_porte[quoi] as Node3D).visible = quoi == "sac" or _model.assis <= 0.0    # assis, ce qu'on tient ne traverse pas le toit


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
			# Il tombe pour de bon, à la renverse (scripts/chute.gd) ; sinon, d'un bloc.
			_chute = Chute.demarrer(_model, Net.world, global_position, global_transform.basis.z, 12.0, "torse")
			if _chute == null:
				_model.direction_coup = Vector3.ZERO
				_model.jouer("chute")
		else:
			if _chute != null and is_instance_valid(_chute):
				_chute.arreter()
			_chute = null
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
		_swing.tween_property(_hand, "rotation_degrees", _hand_rot, 0.35)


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
	# Assis dans une voiture : le corps est tourné comme elle, les pieds devant le siège, quel
	# que soit le côté où l'on regarde.
	var auto: Node3D = Net.world.car_node(int(_look.get("voiture", -1))) if Net.world != null and int(_look.get("voiture", -1)) >= 0 else null
	_model.assis = 1.0 if auto != null else 0.0
	if auto != null:
		_model.suivre(global_position - auto.global_transform.basis.z * 0.3, auto.rotation.y)
	else:
		_model.suivre(global_position, rotation.y)
	var pitch: float = state["pitch"]
	var devant := -global_transform.basis.z
	_model.regarder(global_position + Vector3(0, EYE_HEIGHT, 0) + (devant * cos(pitch) + Vector3.UP * sin(pitch)) * 6.0)
	_carry()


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
	elif event.is_action_pressed("echanger") and not _dead and not _asleep():
		Net.request("swap_hands")
	elif _dead and event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		Net.request_respawn()


var _push := 0.0
var _ouvrage := 0.0            # délai avant de redemander un coup de marteau, touche tenue
var _ouvrage_geste := ""       # le geste de barricade commencé ("clouer", "arracher")

## Lance ce qu'on tient : la main droite d'abord. Une arme à feu ne se lance pas : le même
## geste la recharge, ou la dégage.
func throw_held() -> void:
	var arme := Grid.striking(Net.inventory)
	if not arme.is_empty() and Firearms.is_gun(arme["type"]):
		Net.request("reload")
		return
	for main: String in ["main", "main2"]:
		for it: Dictionary in Net.inventory:
			if it["slot"] == main:
				play_attack()
				Net.request("throw_item", [int(it["uid"])])
				return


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
	if Firearms.is_gun(_weapon):
		# Presser la détente n'essouffle pas : l'hôte dit si le coup part.
		Net.request_attack()
		return
	if not Net.seat_of(peer_id).is_empty():
		return    # assis dans une voiture, on n'a pas la place de frapper : l'hôte le refuserait, ni geste ni souffle perdu
	# Qui a l'habitude de frapper s'y essouffle moins (clé "souffle_coup" : voir sim/skills.gd).
	stamina = maxf(0.0, stamina - (3.0 + 8.0 * float(weapon["delai"])) * Traits.factor(profil, "combat") * float((Net.status.get("effets", {}) as Dictionary).get("souffle_coup", 1.0)))
	if stamina <= 0.0:
		_winded = true
	play_attack()
	await get_tree().create_timer(HIT_DELAY).timeout
	Net.request_attack()


func _physics_process(delta: float) -> void:
	if _climb > 0.0:
		_climbing(delta)
		return
	var siege: Dictionary = Net.seat_of(peer_id)
	if not siege.is_empty() and not _dead:
		_seated(delta, siege)
		return
	_seat_key = -1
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
	# Clouer, arracher les clous : tant qu'on tient la touche, le geste commencé se répète ;
	# c'est l'hôte qui donne la cadence.
	_ouvrage -= delta
	if not Input.is_action_pressed("interagir2"):
		_ouvrage_geste = ""
	elif libre and not _ui_open() and _ouvrage <= 0.0 and _ouvrage_geste != "" and target.get("kind", "") in ["door", "window"]:
		if target["kind"] == "door":
			_barricade_work("porte", int(target["id"]), Net.doors.get(target["id"], {}), true)
		elif _inside_window(int(target["id"])):
			_barricade_work("fenetre", int(target["id"]), Windows.state(Net.windows, int(target["id"])), true)
	elif libre and not _ui_open() and _ouvrage <= 0.0 and _ouvrage_geste == "forcer" and target.get("kind", "") == "furniture":
		_lever_work(int(target.get("cle", -1)))
	elif libre and not _ui_open() and _ouvrage <= 0.0 and _ouvrage_geste == "forcer_porte" and target.get("kind", "") == "door":
		_lock_work(int(target["id"]), true)
	# Pousser ou tirer le meuble qu'on regarde, tant qu'on tient la touche : l'hôte le déplace.
	_push -= delta
	if libre and not _ui_open() and _push <= 0.0 and target.get("kind", "") == "furniture" and int(target.get("meuble", -1)) >= 0 \
			and (Input.is_action_pressed("pousser") or Input.is_action_pressed("tirer")):
		_push = 0.1
		Net.request("push_furniture", [int(target["cle"]), not Input.is_action_pressed("pousser")])
	# Lancer ce qu'on tient, là où l'on regarde.
	if libre and not _ui_open() and Input.is_action_just_pressed("lancer"):
		throw_held()


## La lumière tenue en main : il faut une pile qui marche, et l'hôte sait si elle est allumée.
var _light_sent := false

func _light() -> void:
	if Net.world == null or Net.world.decor == null:
		return
	var charge := false
	for it: Dictionary in Net.inventory:
		# Dans une main ou dans l'autre : on éclaire de la gauche en tenant la batte de la droite.
		if it["slot"] in ["main", "main2"] and Items.TYPES.get(it["type"], {}).has("lumiere"):
			charge = charge or float((it.get("etat", {}) as Dictionary).get("pile", 1.0)) > 0.0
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
		# "cle" : le numéro de ce qu'on fouille (meuble d'un bâtiment, ou voiture) ; "accroupi" :
		# c'est en se baissant qu'on regarde sous un lit ou sous un évier.
		var vise := {"kind": "furniture", "type": str(collider.get_meta("furniture")), "building": int(collider.get_meta("building")),
			"meuble": int(collider.get_meta("meuble", -1)), "accroupi": _crouch}
		vise["cle"] = int(collider.get_meta("store")) if collider.has_meta("store") else Layout.store_key(int(vise["building"]), int(vise["meuble"]))
		vise["point"] = hit["position"]    # l'endroit du meuble qu'on regarde : là qu'on pose ce qu'on tient
		return vise
	if collider.get("actor_id") != null:
		return {"kind": "actor", "id": int(collider.get("actor_id"))}
	return {}


## Vrai si une main tient quelque chose.
func _holds() -> bool:
	return not Grid.held(Net.inventory, "main").is_empty() or not Grid.held(Net.inventory, "main2").is_empty()


## Le geste de barricade que permet ce qu'on tient, devant cette porte ou cette fenêtre : la
## demande part chez l'hôte. Renvoie faux s'il n'y a rien à y faire. "repete" : la touche est
## tenue ; seuls clouer et arracher se répètent, et seulement le geste commencé.
func _barricade_work(quoi: String, id: int, etat: Dictionary, repete := false) -> bool:
	if etat.is_empty() or (quoi == "porte" and (etat.get("open", false) or float(etat.get("hp", 0.0)) <= 0.0)):
		return false
	var geste := Windows.work(etat, Net.inventory)
	if geste == "" or (repete and (geste != _ouvrage_geste or not geste in ["clouer", "arracher"])):
		return false
	_ouvrage_geste = geste
	_ouvrage = 0.2
	Net.request({"poser": "board", "clouer": "nail"}.get(geste, "unboard"), [quoi, id])
	return true


## Forcer la portière de la voiture qu'on regarde, un levier en main : la demande part chez
## l'hôte, qui donne la cadence. Renvoie faux s'il n'y a rien à forcer avec ce qu'on tient.
func _lever_work(cle: int) -> bool:
	var m: Dictionary = Layout.store_at(cle)
	if m.is_empty() or Containers.lever_prompt(m["genre"], Net.inventory) == "" or Net.autos.get(cle, {}).get("ouverte", false):
		return false
	_ouvrage_geste = "forcer"
	_ouvrage = 0.2
	Net.request("force_car", [cle])
	return true


## Le geste de serrure que permet ce qu'on tient, devant cette porte : forcer (un levier en
## main, touche tenue), verrouiller ou déverrouiller (de l'intérieur, ou avec la clé). La
## demande part chez l'hôte. Renvoie faux s'il n'y a rien à y faire.
func _lock_work(id: int, repete := false) -> bool:
	var d: Dictionary = Net.doors.get(id, {})
	var geste := Locks.work(d, Net.inventory, int(Layout.building_at(global_position).get("id", -1)) == id, id)
	if geste == "" or (repete and geste != "forcer"):
		return false
	if geste == "forcer":
		_ouvrage_geste = "forcer_porte"
		_ouvrage = 0.2
		Net.request("force_door", [id])
	else:
		Net.request("lock_door", [id])
	return true


# --- À bord d'une voiture ---

var _seat_key := -1            # la voiture où l'on est assis
var _seat_yaw := 0.0           # son cap à l'image d'avant : le regard tourne avec elle
var _seat_send := 0.0

## Assis : on ne marche plus, on va où va la voiture. E : descendre. Au volant, F met ou coupe
## le contact (tenu : on insiste) et les touches de marche conduisent ; l'hôte décide du reste.
func _seated(delta: float, siege: Dictionary) -> void:
	var key := int(siege["key"])
	var car: Dictionary = Net.autos[key]
	# Là où on la voit : chez ceux qui ont rejoint, son volume suit l'hôte en douceur.
	var ou := {"pos": car["pos"], "yaw": float(car["yaw"])}
	var body: Node3D = Net.world.car_node(key) if Net.world != null else null
	if body != null:
		ou = {"pos": body.position, "yaw": body.rotation.y}
	if _seat_key != key:
		_seat_key = key
		_seat_yaw = float(ou["yaw"])
	rotation.y += angle_difference(_seat_yaw, float(ou["yaw"]))
	_seat_yaw = float(ou["yaw"])
	global_position = Vehicles.seat_pos(ou, int(siege["siege"]))
	velocity = Vector3.ZERO
	_crouch = true
	stamina = minf(100.0, stamina + STAMINA_GAIN * delta)
	if stamina > 30.0:
		_winded = false
	Net.send_state(global_position, rotation.y, _head.rotation.x, 0.0, true)
	_view(delta, Net.status.get("effets", {}), 0.0)
	var libre := not _asleep() and not _ui_open()
	if hud != null:
		hud.show_target({"kind": "siege", "key": key, "siege": int(siege["siege"])} if libre else {}, _asleep())
		hud.set_stamina(stamina, _winded)
	_ouvrage -= delta
	_seat_send -= delta
	if not libre:
		return
	if Input.is_action_just_pressed("interagir"):
		Net.request("car_leave")
		return
	# Passager ou conducteur : le geste qui lance recharge l'arme qu'on tient (on tire de son siège).
	if Input.is_action_just_pressed("lancer"):
		throw_held()
	if int(siege["siege"]) != 0:
		return
	if Input.is_action_just_pressed("interagir2"):
		_ouvrage = 0.4
		Net.request("car_ignite")
	elif Input.is_action_pressed("interagir2") and _ouvrage <= 0.0 and not car.get("marche", false):
		_ouvrage = 0.4
		Net.request("car_ignite")
	if _seat_send <= 0.0:
		_seat_send = 0.1
		var input := Input.get_vector("gauche", "droite", "avancer", "reculer")
		Net.request("car_drive", [-input.y, input.x, Input.is_action_pressed("sauter")])


func _inside_window(id: int) -> bool:
	var w := Windows.get_window(id)
	return not w.is_empty() and Windows.side(w, global_position) < 0.0


## E : l'action évidente. F : l'autre (remplir une bouteille, dire à son animal de rester).
func _interact(target: Dictionary, second: bool) -> void:
	match target["kind"]:
		"item":
			var id: int = target["id"]
			if not Net.world_items.has(id):
				return
			if second and Net.world_items[id]["type"] == "pompe_main":
				Net.request("wash")    # à la pompe : F pour se laver
			elif Items.TYPES[Net.world_items[id]["type"]].has("fixe"):
				Net.request("use_placed", [id])
			elif not second:
				Net.request_pickup(id)
				Net.world.sound("ramasse")
			else:
				Net.request("use_placed", [id])   # ce qui se manie sans se ramasser (lancer un groupe électrogène)
		"door":
			# E : ouvrir, fermer. F : la barricade (poser la planche, clouer, reprendre, arracher).
			var porte: Dictionary = Net.doors.get(target["id"], {})
			if not second:
				Net.request("toggle_door", [target["id"]])
			elif _barricade_work("porte", int(target["id"]), porte):
				pass
			elif int(porte.get("planches", 0)) > 0:
				Net.request("unboard", ["porte", target["id"]])    # sans outil en main : l'hôte dit ce qui manque
			else:
				_lock_work(int(target["id"]))    # la serrure : la forcer, la fermer, l'ouvrir
		"window":
			# E : ouvrir, fermer, dégager le verre. F : la barricade ; sinon l'enjamber si on
			# peut, sinon le rideau.
			var fen: Dictionary = Windows.state(Net.windows, int(target["id"]))
			if not second:
				Net.request("toggle_window", [target["id"], "ouvrir"])
			elif _inside_window(int(target["id"])) and _barricade_work("fenetre", int(target["id"]), fen):
				pass    # les planches sont du côté intérieur : du dehors, F garde son sens ordinaire
			elif Windows.passable(fen):
				Net.request("climb_window", [target["id"]])
			else:
				Net.request("toggle_window", [target["id"], "rideau"])
		"furniture":
			match target["type"]:
				"lit":
					if not second and target.get("accroupi", false):
						Net.request("open_store", [int(target.get("cle", -1))])    # sous le lit
					elif not second:
						Net.request("sleep", [true])
				"evier", "riviere":
					if not second and target["type"] == "evier" and target.get("accroupi", false):
						Net.request("open_store", [int(target.get("cle", -1))])    # le placard sous l'évier
						return
					var uid := -1
					if second:
						for it: Dictionary in Net.inventory:
							if it["type"] in ["bouteille", "casserole", "jerrican"] or (it["type"] in ["eau", "casserole_eau", "jerrican_eau"] and Items.quantity(it["type"], it["etat"]) < int(Items.TYPES[it["type"]]["q"])) \
									or (it["type"] in ["soupe", "ragout"] and Items.is_spoiled(it["etat"], Net.time)):    # un plat tourné : on rince la casserole
								uid = int(it["uid"])
								break
						if uid < 0:
							Net.request("wash")    # rien à remplir : on se lave (l'hôte dit s'il y a de l'eau)
							if Net.flags.get("eau", true) or target["type"] == "riviere":
								Net.world.sound("robinet")
							return
					Net.request("tap", [uid])
					if Net.flags.get("eau", true) or target["type"] == "riviere":
						Net.world.sound("robinet" if second else "boit")
				"cuve", "generateur":
					if not second:
						Net.request("use_furniture", [target["type"]])
				_:
					# Un meuble qui s'ouvre : l'hôte dit ce qu'on y découvre, peu à peu.
					var cle := int(target.get("cle", Layout.store_key(int(target["building"]), int(target.get("meuble", -1)))))
					if second and Layout.store_at(cle).get("genre", "") == "voiture" and Grid.holds(Net.inventory, "essence"):
						Net.request("car_refuel", [cle])    # le bidon en main : on fait le plein
					elif second and _lever_work(cle):
						pass    # un levier en main devant une voiture : on force la portière
					elif second and Layout.store_at(cle).get("genre", "") == "voiture":
						Net.request("car_enter", [cle])
					elif not second and not Layout.store_at(cle).is_empty():
						Net.request("open_store", [cle])
					elif second and int(target.get("meuble", -1)) >= 0 and _holds() and Containers.has_top(Net.furniture_now(cle).get("f", {})):
						# Poser ce qu'on tient sur la table (ou le comptoir, le bureau…), là où l'on regarde.
						Net.request("put_on", [cle, target.get("point", Vector3.ZERO)])
		"actor":
			var perso: Dictionary = Net.actors.get(target["id"], {})
			if perso.get("mode", "") == "dead":
				if not second:
					Net.request("open_store", [Layout.CORPS + int(target["id"])])    # fouiller le corps
			elif second:
				Net.request("pet_stay")
			else:
				Net.request("talk", [target["id"]])
