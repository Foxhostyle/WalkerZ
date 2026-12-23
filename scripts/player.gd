extends CharacterBody3D
## Un joueur. Le joueur local lit le clavier et la souris ;
## les autres sont des "marionnettes" déplacées d'après le réseau.

const Items := preload("res://scripts/items.gd")
const Reglages := preload("res://scripts/reglages.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Chute := preload("res://scripts/chute.gd")
const Traits := preload("res://scripts/traits.gd")
const Layout := preload("res://scripts/layout.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Lampes := preload("res://scripts/sim/lampes.gd")
const Grid := preload("res://scripts/grid.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")
const Firearms := preload("res://scripts/sim/firearms.gd")

const WALK_SPEED := 2.1
const TROT_SPEED := 3.6      # le petit trot : une touche le prend et le quitte ; on le tient longtemps
const SPRINT_SPEED := 6.0
const CROUCH_SPEED := 1.6
const JUMP_SPEED := 4.5
const MOUSE_SENSITIVITY := 0.0025
const REACH := 3.0
const EYE_HEIGHT := 1.6
const CROUCH_EYE := 1.0
const STAMINA_DRAIN := 11.0   # souffle perdu par seconde de course (sur 100)
const STAMINA_TROT := 0.6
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
const Hands := preload("res://scripts/decor_mains.gd")
const FIST_REST := Vector3(0.2, -0.21, -0.46)    # le poing levé, à l'écran (celui de gauche : x opposé)
const FISTS_UP := 2.5                            # secondes pendant lesquelles les poings restent levés après un coup
const ELBOW_VIEW := Vector3(0.44, -0.72, 0.22)   # d'où vient l'avant-bras, hors de l'écran

var peer_id := 1
var is_local := false
var hud: Node = null
var stamina := 100.0

var _head: Node3D
var _camera: Camera3D
var _model: Node3D  # corps visible des autres joueurs (personnage animé, piloté par le réseau)
var _label: Label3D
var _hand: Node3D   # ce que le joueur tient (main droite)
var _hand2: Node3D  # … et dans la main gauche (joueur local)
var _arms: Array = []           # joueur local : [[main, avant-bras] de droite, [main, avant-bras] de gauche]
var _grips: Array = [{}, {}]    # où chaque main se pose : {node, pos, axis, r, flat} ; {} : main baissée, hors de vue
var _rests: Array = [[Vector3.ZERO, Vector3.ZERO], [Vector3.ZERO, Vector3.ZERO]]    # place et angles de repos de ce que tient chaque main
var _shown: Array = ["?", "?", "?"]    # ce que montrent les mains : objet de droite, de gauche, manche et gant
var _fists := 0.0               # temps pendant lequel les poings restent levés
var _punch_left := false        # le prochain coup de poing part de la gauche
var _hand_rest := Vector3.ZERO
var _hand_rot := BAT_REST
var _weapon := "?"  # valeur impossible : force le premier affichage
var _dead := false
var _chute: Node3D        # la chute du corps d'un autre joueur qui vient de mourir
var _crouch := false
var _trot := false
var _winded := false          # à bout de souffle : il faut récupérer avant de recourir
var _next_attack := 0.0
var _swing: Tween
var _stride := 0.0
var _limp := 0.0              # phase du pas, quand on boite
var _shake := 0.0
# Sensation à la première personne (joueur local) : rien de ceci ne compte pour la partie.
const ACCELERATION := 26.0     # m/s² au sol : on atteint la marche en un huitième de seconde
const FREINAGE := 30.0
const EN_L_AIR := 5.0          # en l'air, on infléchit à peine sa course
var _vue: Node3D               # porte les mains : balance avec le pas et traîne derrière le regard
var _oeil := EYE_HEIGHT        # hauteur des yeux
var _place_avant := Vector3.ZERO    # où était le corps au pas de calcul précédent
var _vue_effets: Dictionary = {}    # ce dont la vue a besoin, noté à chaque pas de calcul
var _vue_allure := 0.0
var _souris := Vector2.ZERO    # déplacement de la souris depuis la dernière image
var _traine := Vector2.ZERO    # vitesse de la souris, lissée : les mains suivent le regard avec retard
var _pas_n := 0                # nombre de pas faits : la vue penche d'un côté puis de l'autre
var _pas_long := 1.5
var _balance := 0.0            # de 0 (immobile) à 1 et plus (course) : ampleur du balancement
var _atterri := 0.0            # la vue s'enfonce en retombant
var _recul := Vector3.ZERO     # à-coup de la vue (tangage, lacet) quand on frappe ou qu'on touche
var _coup_a := -10.0           # instant du dernier coup donné
const COUCHE_AUTRE := 128      # les autres joueurs, pour le regard seulement
var _shape_autre: CollisionShape3D
var _gisant := false           # un autre joueur est à terre
var _gisant_ou := Vector3.ZERO
var _gisant_cap := 0.0
const MASQUE_COLLISION := 1 | 8 | 32 | 64    # 64 : ce que l'armée a posé (autorites_view.gd)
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
		collision_mask = MASQUE_COLLISION  # bloqué par le décor, les zombies, les habitants et les vitres
		_camera = Camera3D.new()
		_camera.far = 1200.0
		_head.add_child(_camera)
		_camera.make_current()
		_camera.fov = float(Reglages.lire("champ"))
		# Les mains et ce qu'elles tiennent pendent à un même nœud : c'est lui qui balance.
		_vue = Node3D.new()
		_camera.add_child(_vue)
		_vue.add_child(_hand)
		_hand2 = Node3D.new()
		_vue.add_child(_hand2)
		for k in 2:
			var paire := [MeshInstance3D.new(), MeshInstance3D.new()]
			for mi: MeshInstance3D in paire:
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				mi.visible = false
				_camera.add_child(mi)
			_arms.append(paire)
		Net.inventory_changed.connect(_refresh_hands)
		Net.respawned.connect(_on_respawned)
		Net.climbed.connect(_on_climbed)
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		# Les marionnettes ne bloquent ni les joueurs ni les coups.
		collision_layer = COUCHE_AUTRE    # le regard les trouve (leur tendre un objet, les relever), rien d'autre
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
		_label.visibility_range_end = 9.0    # un nom ne se lit pas sur une silhouette, au loin
		_shape_autre = col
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
	_refresh_hands()


## Joueur local : ce qu'on voit de ses propres mains, d'après ce qu'elles tiennent
## (Net.inventory), la manche du vêtement porté et les gants.
func _refresh_hands() -> void:
	if not is_local or _hand2 == null or has_meta("mains_figees"):
		return    # (une image de test fige ce qu'on montre)
	var right := str(Grid.held(Net.inventory, "main").get("type", ""))
	var left := str(Grid.held(Net.inventory, "main2").get("type", ""))
	if _weapon != "" and _weapon != "?" and _weapon != right and _weapon != left:
		# Une image de test impose ce qu'on tient sans passer par l'inventaire.
		right = _weapon
		left = ""
	var dress := ""
	for it: Dictionary in Net.inventory:
		if it["slot"] == "porte" and it["type"] in ["impermeable", "blouson_cuir", "veste", "pull", "gants"]:
			dress += str(it["type"]) + " "
	_show_hands(right, left, dress)


## … "dress" : les vêtements portés qui se voient sur le bras, chacun suivi d'une espace.
func _show_hands(right: String, left: String, dress: String) -> void:
	if [right, left, dress] == _shown:
		return
	_shown = [right, left, dress]
	if _swing != null:
		_swing.kill()
	# La manche : le vêtement du dessus ; la main : nue ou gantée.
	var sleeve := Color(0, 0, 0, 0)
	for type: String in ["pull", "veste", "blouson_cuir", "impermeable"]:
		if dress.contains(type + " "):
			sleeve = Items.TYPES[type]["couleur"]
	var skin: Color = Items.TYPES["gants"]["couleur"] if dress.contains("gants ") else Hands.PEAU
	for k in 2:
		(_arms[k][0] as MeshInstance3D).set_meta("skin", skin)
		(_arms[k][1] as MeshInstance3D).mesh = Hands.avant_bras(sleeve)
	_grips = [{}, {}]
	_hold(0, right)
	_hold(1, left)
	# Ce qui se tient à deux mains : la gauche vient se poser plus loin sur l'objet de droite.
	if right != "" and left == "" and _grips[0].has("second"):
		_grips[1] = _grips[0]["second"]
	elif left != "" and right == "" and _grips[1].has("second"):
		_grips[0] = _grips[1]["second"]
	_hand_rest = _rests[0][0]
	_hand_rot = _rests[0][1]
	_raise_fists(_fists > 0.0)


## Met dans cette main (0 : droite, 1 : gauche) le modèle de ce qu'elle tient, à sa place de
## repos à l'écran, et note où les doigts se referment.
func _hold(k: int, type: String) -> void:
	var holder: Node3D = _hand if k == 0 else _hand2
	var side := 1.0 if k == 0 else -1.0
	for child in holder.get_children():
		child.queue_free()
	var pos := FIST_REST
	var rot := Vector3(-25.0, 0.0, 22.0)
	if type != "" and Items.TYPES.has(type):
		var info: Dictionary = Items.TYPES[type]
		var size: Vector3 = info["taille"]
		var visual := Items.make_mesh(type, true)
		var grip := {"node": holder, "pos": Vector3.ZERO, "axis": Vector3.UP, "r": 0.018}
		if info.has("feu") and info.has("allonge"):
			# Un fusil : la main forte au col de la crosse, l'autre sous le fût.
			pos = GUN_VIEW
			rot = GUN_REST
			visual.position.y = 0.16
			grip["pos"] = Vector3(0.0, -0.065, -0.004)
			grip["r"] = 0.022
			grip["second"] = {"node": holder, "pos": Vector3(0.0, 0.27, 0.0), "axis": Vector3.UP, "r": 0.024}
		elif info.has("feu"):
			# Un pistolet : la main sur la crosse, qui descend sous le canon.
			pos = GUN_VIEW
			rot = GUN_REST
			visual.position.y = 0.03
			grip["pos"] = Vector3(0.0, 0.004, -0.078)
			grip["axis"] = Vector3(0.0, 0.2, 1.0).normalized()
			grip["r"] = 0.016
		elif info.has("lumiere") and size.z < 0.3:
			# Une lampe : tenue par le corps, le verre vers l'avant.
			pos = Vector3(0.3, -0.3, -0.48)
			rot = Vector3(-80.0, 0.0, 6.0)
			visual.position.y = size.z / 2.0 - 0.07
			grip["r"] = 0.02
		elif info.has("allonge"):
			# Un manche : tenu par le bas ; à deux mains s'il est lourd.
			var long := maxf(size.x, maxf(size.y, size.z))
			# Plus l'objet est court, plus la main monte : on doit voir ce qu'on tient.
			pos = WEAPON_VIEW.lerp(Vector3(0.34, -0.33, -0.5), clampf((0.9 - long) / 0.6, 0.0, 1.0))
			rot = BAT_REST
			visual.position.y = long / 2.0 - clampf(long * 0.17, 0.05, 0.14)
			if Items.two_handed(type):
				grip["second"] = {"node": holder, "pos": Vector3(0.0, 0.15, 0.0), "axis": Vector3.UP, "r": 0.018}
		elif Items.two_handed(type):
			# Une charge : portée devant soi, les deux mains dessous.
			# (au milieu de l'écran, quelle que soit la main qui la tient ; une main sur chaque flanc)
			pos = Vector3(0.0, -0.22 - size.y / 2.0, -0.58 - size.z / 2.0)
			rot = Vector3(6.0, 0.0, 0.0)
			var flanc := Vector3(side * size.x / 2.0, -size.y * 0.15, size.z * 0.2)
			grip = {"node": holder, "pos": flanc, "axis": Vector3(-side, 0.0, 0.0), "flat": true}
			grip["second"] = {"node": holder, "pos": flanc * Vector3(-1.0, 1.0, 1.0), "axis": Vector3(side, 0.0, 0.0), "flat": true}
		elif minf(size.x, size.z) > 0.11:
			# Trop large pour être empoigné : posé sur la main.
			pos = Vector3(0.3, -0.34 - size.y / 2.0, -0.52)
			rot = Vector3(4.0, 0.0, 0.0)
			grip = {"node": holder, "pos": Vector3(0.0, -size.y / 2.0, 0.0), "axis": Vector3.UP, "flat": true}
		else:
			# Un petit objet : debout dans la main fermée.
			pos = Vector3(0.3, -0.31, -0.5)
			rot = Vector3(-12.0, 0.0, -6.0)
			grip["r"] = maxf(minf(size.x, size.z) / 2.0, 0.015)
			if size.y < 0.05:
				grip["pos"] = Vector3(0.0, -0.02, 0.0)    # une chose plate dépasse du poing
			else:
				visual.position.y = maxf(0.0, size.y / 2.0 - 0.07)    # tenu par le bas (une bouteille, une radio et son antenne)
		holder.add_child(visual)
		_grips[k] = grip
	if k == 1 and not (type != "" and _grips[k].has("second") and _grips[k].get("flat", false)):
		pos.x = -pos.x
		rot = Vector3(rot.x, -rot.y, -rot.z)
	_rests[k] = [pos, rot]
	holder.position = pos
	holder.rotation_degrees = rot


## Les poings nus : levés devant soi quand on frappe, baissés hors de vue sinon. Une main qui
## tient quelque chose ne bouge pas.
func _raise_fists(up: bool) -> void:
	for k in 2:
		if _shown[k] != "" or (_grips[k].has("node") and not _grips[k].has("fist")):
			continue
		var holder: Node3D = _hand if k == 0 else _hand2
		_grips[k] = {"node": holder, "pos": Vector3.ZERO, "axis": Vector3.UP, "r": 0.015, "fist": true} if up else {}
		holder.position = _rests[k][0]


## L'endroit d'où part le coup de feu, à l'écran : le bout du canon de l'arme tenue.
func muzzle() -> Vector3:
	if not is_local or _camera == null:
		return global_position + Vector3(0, 1.4, 0)
	for k in 2:
		if Firearms.is_gun(str(_shown[k])):
			var long: bool = Items.TYPES[_shown[k]].has("allonge")
			return (_hand if k == 0 else _hand2).global_transform * Vector3(0.0, 0.78 if long else 0.18, 0.0)
	return _camera.global_transform * Vector3(0.0, -0.1, -0.7)


func _process(delta: float) -> void:
	if not is_local:
		return
	if _fists > 0.0:
		_fists -= delta
		if _fists <= 0.0:
			_raise_fists(false)
	if _climb <= 0.0:
		_view(delta, _vue_effets, _vue_allure)
	_lisser()
	_balancer_mains(delta)
	_pose_arms()


## Les mains traînent un peu derrière le regard, montent et descendent avec le pas, et
## s'enfoncent quand on retombe.
func _balancer_mains(delta: float) -> void:
	if _vue == null or delta <= 0.0:
		return
	_traine = _traine.lerp(_souris / delta, minf(1.0, 10.0 * delta))
	_souris = Vector2.ZERO
	var t := (_traine * 0.00005).limit_length(0.07)
	var phase := (float(_pas_n) + clampf(_stride / _pas_long, 0.0, 1.0)) * PI
	_vue.rotation = Vector3(t.y - _recul.x * 0.5, t.x - _recul.y * 0.5, t.x * 0.5)
	_vue.position = Vector3(sin(phase) * 0.009, (0.5 - absf(cos(phase))) * -0.012, 0.0) * _balance + Vector3(0.0, -_atterri * 0.09, 0.0)


## L'hôte vient de dire qu'un coup a porté, là : si c'est le mien, la vue et le geste le marquent.
func coup_porte(ou: Vector3, fatal := false) -> void:
	if not is_local or _dead:
		return
	var depuis := Time.get_ticks_msec() / 1000.0 - _coup_a
	if depuis > 0.7 or ou.distance_to(global_position) > 4.0:
		return
	_recul += Vector3(0.035, randf_range(-0.02, 0.02), 0.0) * (1.6 if fatal else 1.0)
	_shake = maxf(_shake, 0.35 if fatal else 0.22)
	if _swing != null and _swing.is_valid() and _swing.is_running():
		# Le geste bute un instant sur ce qu'il touche.
		_swing.pause()
		var geste := _swing
		get_tree().create_timer(0.11 if fatal else 0.07).timeout.connect(func() -> void:
			if geste == _swing and geste.is_valid():
				geste.play())
	if hud != null and hud.has_method("coup_porte"):
		hud.coup_porte()


## Un mort vient de le toucher, depuis "de" : la vue est jetée de l'autre côté et le bord de
## l'écran rougit par là. Chez les autres, on le voit encaisser.
func blesse(de: Vector3) -> void:
	if _dead:
		return
	if Net.world != null:
		Net.world.sound("coup", null if is_local else global_position + Vector3(0, 1.2, 0), -4.0)
	if not is_local:
		_model.direction_coup = global_position - de
		_model.jouer("encaisse")
		return
	var vers := global_transform.basis.inverse() * (de - global_position)
	var angle := atan2(vers.x, -vers.z)    # 0 : devant, positif : à droite
	_recul += Vector3(0.05 * cos(angle), 0.07 * sin(angle), 0.0)
	_shake = maxf(_shake, 0.4)
	if hud != null and hud.has_method("blesse"):
		hud.blesse(angle)


## Pose chaque main là où elle tient (un manche, le volant) et tire l'avant-bras vers le coude.
func _pose_arms() -> void:
	var cam := _camera.global_transform
	var car: Node3D = null
	var seat: Dictionary = Net.seat_of(peer_id)
	if not seat.is_empty() and int(seat["siege"]) == 0 and Net.world != null:
		car = Net.world.car_node(int(seat["key"]))
	# Au volant, les mains quittent ce qu'elles tenaient, sauf une arme à feu dans la droite.
	var armed := Firearms.is_gun(str(_shown[0]))
	_hand.visible = not _dead and (car == null or armed)
	_hand2.visible = not _dead and car == null
	for k in 2:
		var side := 1.0 if k == 0 else -1.0
		var hand: MeshInstance3D = _arms[k][0]
		var fore: MeshInstance3D = _arms[k][1]
		var grip: Dictionary = _grips[k]
		var at := Vector3.ZERO
		var axis := Vector3.UP
		var elbow := cam * (ELBOW_VIEW * Vector3(side, 1.0, 1.0))
		var r := 0.016
		var flat := false
		if car != null and not (armed and (k == 0 or grip.get("node") == _hand)):
			var wheel := Hands.volant_de(car)
			at = wheel * Vector3(side * 0.15, 0.075, 0.0)
			axis = wheel.basis * Vector3(-side * 0.45, 0.89, 0.0).normalized()
			elbow = wheel * Hands.volant().affine_inverse() * (Vehicles.SIEGES[0] + Vector3(side * 0.36, 0.74, 0.0))
		elif grip.is_empty() or _dead or not is_instance_valid(grip["node"]):
			hand.visible = false
			fore.visible = false
			continue
		else:
			var xf: Transform3D = (grip["node"] as Node3D).global_transform
			at = xf * (grip["pos"] as Vector3)
			axis = (xf.basis * (grip["axis"] as Vector3)).normalized()
			r = float(grip.get("r", 0.016))
			flat = grip.get("flat", false)
		var z := elbow - at
		z -= axis * z.dot(axis)
		if z.length() < 0.001:
			z = cam.basis.z
		z = z.normalized()
		var skin: Color = hand.get_meta("skin", Hands.PEAU)
		hand.mesh = Hands.plate(skin) if flat else (Hands.poing(skin) if grip.has("fist") else Hands.fermee(r, skin))
		hand.global_transform = Transform3D(Basis(axis.cross(z) * side, axis, z), at)
		var wrist: Vector3 = hand.global_transform * (Hands.poignet_plat() if flat else Hands.poignet_ferme(Hands.RAYON_POING if grip.has("fist") else snappedf(clampf(r, 0.015, 0.05), 0.005)))
		var along := (elbow - wrist).normalized()
		var across := Vector3.UP.cross(along).normalized()
		fore.global_transform = Transform3D(Basis(across, along.cross(across), along), wrist)
		hand.visible = true
		fore.visible = true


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
	_set_down(bool(vu.get("terre", false)))
	var main: String = vu.get("main", "")
	# La batte du personnage est sculptée avec lui ; tout le reste est un objet du jeu qu'on accroche.
	_model.batte_visible = main in ["batte", "batte_cloutee"]
	# Ce qu'il tient décide du geste : un objet se balance, les mains vides donnent un coup de poing.
	_model.arme = "feu" if main != "" and Items.TYPES.has(main) and Items.TYPES[main].has("feu") else ("objet" if main != "" else "")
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
		var fall := create_tween().set_parallel()
		fall.tween_property(_head, "position:y", 0.3 if dead else EYE_HEIGHT, 0.4)
		fall.tween_property(_head, "rotation:z", 1.1 if dead else 0.0, 0.4)
	else:
		if dead:
			# Il tombe pour de bon, à la renverse (scripts/chute.gd) ; sinon, d'un bloc.
			_chute = null if _gisant else Chute.demarrer(_model, Net.world, global_position, global_transform.basis.z, 12.0, "torse")
			if _chute == null and not _gisant:
				_model.direction_coup = Vector3.ZERO
				_model.jouer("chute")
		else:
			if _chute != null and is_instance_valid(_chute):
				_chute.arreter()
			_chute = null
			_gisant = false
			_model.relever(global_position, rotation.y)
		_label.visible = not dead
		collision_layer = 0 if dead else COUCHE_AUTRE


## Un geste vu de l'extérieur : ramasser, boire, ouvrir, lancer, tirer, recharger.
func play_geste(nom: String) -> void:
	if not is_local and not _dead:
		if nom in ["lance", "tire", "pousse"] and not _model.clips_actifs():
			nom = "frappe"    # sans les clips, seul ce geste-là est dessiné
		_model.jouer(nom)


## Geste d'attaque (coup de batte ou coup de poing).
func play_attack() -> void:
	if not is_local:
		# L'annonce arrive au moment de l'impact : on prend le geste juste avant qu'il fouette.
		_model.jouer("frappe", 0.42)
		return
	if _swing != null:
		_swing.kill()
		for k in 2:
			# Un geste coupé repart de sa place de repos.
			(_hand if k == 0 else _hand2).position = _rests[k][0]
			(_hand if k == 0 else _hand2).rotation_degrees = _rests[k][1]
	_swing = create_tween()
	_coup_a = Time.get_ticks_msec() / 1000.0
	if _weapon == "":
		# Les poings se lèvent, et l'un part : la main libre d'abord, l'une puis l'autre si les deux le sont.
		_fists = FISTS_UP
		_raise_fists(true)
		var k := 0
		if _shown[0] == "" and _shown[1] == "":
			k = 1 if _punch_left else 0
			_punch_left = not _punch_left
		elif _shown[0] != "" and _shown[1] == "":
			k = 1
		var holder: Node3D = _hand if k == 0 else _hand2
		var rest: Vector3 = _rests[k][0]
		var cote := -1.0 if k == 0 else 1.0
		# Le poing recule d'abord, part droit devant en se recentrant, puis revient.
		_swing.tween_property(holder, "position", rest + Vector3(-cote * 0.03, -0.01, 0.07), 0.06).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_swing.tween_property(holder, "position", rest + Vector3(cote * 0.11, 0.07, -0.4), 0.09).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		_swing.tween_property(holder, "position", rest + Vector3(cote * 0.09, 0.05, -0.33), 0.05)
		_swing.tween_property(holder, "position", rest, 0.24).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_recul += Vector3(0.006, cote * 0.012, 0.0)
	else:
		# L'arme est dans la main droite, ou dans la gauche si la droite tient autre chose.
		var k := 1 if _shown[0] != _weapon and _shown[1] == _weapon else 0
		var holder: Node3D = _hand if k == 0 else _hand2
		var cote := 1.0 if k == 0 else -1.0
		var repos: Vector3 = _rests[k][1]
		var place: Vector3 = _rests[k][0]
		var fin := BAT_STRIKE if k == 0 else Vector3(BAT_STRIKE.x, -BAT_STRIKE.y, -BAT_STRIKE.z)
		# On arme en arrière, le coup fouette en travers de l'écran, dépasse un peu, puis l'arme revient.
		_swing.set_parallel(true)
		_swing.tween_property(holder, "rotation_degrees", repos + (repos - fin) * 0.22, 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_swing.tween_property(holder, "position", place + Vector3(cote * 0.05, 0.04, 0.05), 0.07).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_swing.chain().tween_property(holder, "rotation_degrees", fin, 0.09).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		_swing.tween_property(holder, "position", place + Vector3(-cote * 0.24, -0.06, -0.16), 0.09).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_IN)
		_swing.chain().tween_property(holder, "rotation_degrees", fin + (fin - repos) * 0.08, 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_swing.tween_property(holder, "position", place + Vector3(-cote * 0.28, -0.1, -0.12), 0.08).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_swing.chain().tween_property(holder, "rotation_degrees", repos, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_swing.tween_property(holder, "position", place, 0.36).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		# La vue accompagne : un rien à contre-sens pendant l'armé, puis dans le sens du coup.
		_recul += Vector3(0.008, -cote * 0.018, 0.0)
		get_tree().create_timer(0.1).timeout.connect(func() -> void: _recul += Vector3(-0.012, cote * 0.04, 0.0))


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
	_model.accroupi = 1.0 if bool(state.get("crouch", false)) else 0.0
	# Assis dans une voiture : le corps est tourné comme elle, les pieds devant le siège, quel
	# que soit le côté où l'on regarde.
	var auto: Node3D = Net.world.car_node(int(_look.get("voiture", -1))) if Net.world != null and int(_look.get("voiture", -1)) >= 0 else null
	_model.assis = 1.0 if auto != null else 0.0
	_model.mains = ""
	if auto != null:
		# Le conducteur tient le volant (sauf la main qui tient une arme à feu : elle est
		# cachée avec elle) ; les passagers ont les mains sur les cuisses.
		var seat: Dictionary = Net.seat_of(peer_id)
		_model.mains = "volant" if not seat.is_empty() and int(seat["siege"]) == 0 else "cuisses"
		_model.volant = Hands.volant_de(auto)
		_model.batte_visible = false
		_model.suivre(global_position - auto.global_transform.basis.z * 0.5, auto.rotation.y)
	elif _gisant:
		# On le traîne : le corps couché suit.
		_model.trainer(Transform3D(Basis(Vector3.UP, rotation.y), global_position) * Transform3D(Basis(Vector3.UP, _gisant_cap), _gisant_ou).affine_inverse())
	else:
		_model.suivre(global_position, rotation.y)
	collision_layer = 0 if _dead or auto != null else COUCHE_AUTRE
	if _model.pas_faits != _pas_entendus:
		_pas_entendus = _model.pas_faits
		if not _dead and auto == null and not _gisant:
			Net.world.footstep(global_position, -20.0 if bool(state.get("crouch", false)) else (-5.0 if float(state.get("speed", 0.0)) > 4.5 else -10.0))
	var pitch: float = state["pitch"]
	var devant := -global_transform.basis.z
	_model.regarder(global_position + Vector3(0, EYE_HEIGHT, 0) + (devant * cos(pitch) + Vector3.UP * sin(pitch)) * 6.0)
	_carry()


## À terre : on ne peut plus rien, que regarder et attendre.
func _down() -> bool:
	return bool(Net.status.get("terre", false))


## Un autre joueur s'effondre, ou se relève.
func _set_down(bas: bool) -> void:
	if bas == _gisant:
		return
	_gisant = bas
	if _shape_autre != null:
		_shape_autre.rotation.x = PI / 2.0 if bas else 0.0
		_shape_autre.position.y = 0.35 if bas else 0.9
	if _dead:
		return
	if bas:
		_gisant_ou = global_position
		_gisant_cap = rotation.y
		_model.direction_coup = Vector3.ZERO
		_model.jouer("chute")
	else:
		_model.relever(global_position, rotation.y)
		_model.jouer("leve")


func _asleep() -> bool:
	return bool(Net.status.get("dort", false))


func _unhandled_input(event: InputEvent) -> void:
	if not is_local:
		return
	var captured := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	if event is InputEventMouseMotion:
		if captured and not _dead and not _asleep():
			var vif := MOUSE_SENSITIVITY * float(Reglages.lire("souris"))
			var sens := -1.0 if Reglages.lire("souris_inversee") else 1.0
			rotate_y(-event.relative.x * vif)
			_souris += event.relative
			_head.rotation.x = clampf(_head.rotation.x - event.relative.y * vif * sens, -1.5, 1.5)
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if captured:
			_try_attack()
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and captured:
		_try_shove()
	elif event.is_action_pressed("repousser"):
		_try_shove()
	elif event.is_action_pressed("echanger") and not _dead and not _asleep():
		Net.request("swap_hands")
	elif _dead and event is InputEventKey and event.pressed and not event.echo \
			and (event.keycode == KEY_ENTER or event.keycode == KEY_KP_ENTER):
		Net.request_respawn()


var _pas_entendus := 0
var _push := 0.0
var _sprint := false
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


var _battement := 0.0

var _souffle := 0.0

## Le souffle ne se lit nulle part : on s'entend haleter, de plus en plus court.
func _haleter(delta: float) -> void:
	_souffle -= delta
	if _souffle > 0.0 or _dead or Net.world == null or stamina > 72.0:
		return
	var manque := clampf((72.0 - stamina) / 72.0, 0.0, 1.0)
	_souffle = lerpf(2.2, 0.98, manque)
	Net.world.sound("essouffle", null, lerpf(-24.0, -7.0, manque))


## Le cœur s'entend quand le corps est à bout : peu de sang, la panique, le souffle perdu.
func _heartbeat(delta: float) -> void:
	_haleter(delta)
	_battement -= delta
	if _battement > 0.0 or Net.world == null:
		return
	var corps: Dictionary = Net.status.get("corps", {})
	var force := maxf(clampf((40.0 - float(Net.health)) / 40.0, 0.0, 1.0), clampf((float(corps.get("panique", 0.0)) - 45.0) / 55.0, 0.0, 1.0))
	force = maxf(force, clampf((25.0 - stamina) / 25.0, 0.0, 0.8))
	_battement = lerpf(1.0, 0.45, force)
	if force > 0.05:
		Net.world.sound("battement", null, lerpf(-22.0, -5.0, force))


## Repousser à deux mains ce qui est trop près. Cela coûte du souffle ; à bout, on n'a plus la force.
func _try_shove() -> void:
	if _dead or _asleep() or _down() or _ui_open() or not Net.seat_of(peer_id).is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now < _next_attack or stamina < 6.0:
		return
	_next_attack = now + Horde.POUSSE_DELAI
	stamina = maxf(0.0, stamina - 12.0)
	if stamina <= 0.0:
		_winded = true
	_shove_gesture()
	Net.request("shove")


## Les deux mains partent ensemble droit devant.
func _shove_gesture() -> void:
	if _swing != null:
		_swing.kill()
		for k in 2:
			(_hand if k == 0 else _hand2).position = _rests[k][0]
			(_hand if k == 0 else _hand2).rotation_degrees = _rests[k][1]
	_swing = create_tween()
	_swing.set_parallel(true)
	for k in 2:
		var holder: Node3D = _hand if k == 0 else _hand2
		var rest: Vector3 = _rests[k][0]
		_swing.tween_property(holder, "position", rest + Vector3(0, 0.1, -0.34), 0.1).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_swing.tween_property(holder, "position", rest, 0.3).set_delay(0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_recul += Vector3(-0.015, 0.0, 0.0)


func _try_attack() -> void:
	if _dead or _asleep() or _down():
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
	if Firearms.is_gun(_weapon) and not (Grid.striking(Net.inventory).get("etat", {}) as Dictionary).get("clic", false):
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
	if Net.world != null:
		Net.world.sound("frappe_air", null, -7.0)    # pendant l'élan, pas à l'impact
	await get_tree().create_timer(HIT_DELAY).timeout
	Net.request_attack()


func _physics_process(delta: float) -> void:
	_place_avant = global_position
	if _climb > 0.0:
		_climbing(delta)
		return
	var siege: Dictionary = Net.seat_of(peer_id)
	if not siege.is_empty() and not _dead:
		_seated(delta, siege)
		return
	_seat_key = -1
	var effets: Dictionary = Net.status.get("effets", {})
	var tape: bool = Reglages.menu_ouvert or (hud != null and hud.console_open())    # le menu, ou la console du mode test
	var libre: bool = not _dead and not _asleep() and not _down() and not tape
	var vol := not _dead and not _asleep() and _cheat("vol")
	if vol != _vol:
		_vol = vol
		collision_mask = 0 if vol else MASQUE_COLLISION    # en vol, on passe à travers tout
	if vol:
		_fly(tape)
	else:
		if not is_on_floor():
			velocity.y -= _gravity * delta
		var dir := Vector3.ZERO
		var speed := WALK_SPEED
		var sprinting := false
		var trotte := false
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
			elif _trot and not _winded and dir != Vector3.ZERO and float(effets.get("course", 1.0)) > 0.05:
				speed = lerpf(WALK_SPEED, TROT_SPEED, float(effets.get("course", 1.0)))
				trotte = true
			if Input.is_action_just_pressed("trotter"):
				_trot = not _trot
		elif _down() and int(Net.status.get("traine_par", 0)) != 0:
			# On le tire sous les bras : il suit celui qui le tient, à un pas derrière.
			_crouch = false
			var tireur: Dictionary = Net.states.get(int(Net.status["traine_par"]), {})
			if not tireur.is_empty():
				var ecart: Vector3 = (tireur["pos"] as Vector3) - global_position
				ecart.y = 0.0
				if ecart.length() > 1.0:
					dir = ecart.normalized()
					speed = minf(4.0, (ecart.length() - 1.0) * 5.0)
		else:
			_crouch = false
		if not _down():
			speed *= float(effets.get("vitesse", 1.0)) * Forest.wade(global_position)   # dans la rivière, on patauge
		# Le souffle : courir l'épuise, d'autant plus vite que le corps va mal.
		var endurance := maxf(0.2, float(effets.get("endurance", 1.0)))
		if sprinting:
			stamina = maxf(0.0, stamina - STAMINA_DRAIN / endurance * delta)
			if stamina <= 0.0:
				_winded = true
		elif trotte:
			stamina = maxf(0.0, stamina - STAMINA_TROT / endurance * delta)
			if stamina <= 0.0:
				_winded = true
		else:
			stamina = minf(100.0, stamina + STAMINA_GAIN * endurance * delta)
			if stamina > 30.0:
				_winded = false
		# On ne part ni ne s'arrête d'un bloc.
		var plat := Vector2(velocity.x, velocity.z)
		var voulu := Vector2(dir.x, dir.z) * speed
		var taux := EN_L_AIR if not is_on_floor() else (ACCELERATION if voulu.length() > 0.01 else FREINAGE)
		plat = plat.move_toward(voulu, taux * delta)
		velocity.x = plat.x
		velocity.z = plat.y
		var en_l_air := not is_on_floor()
		var tombe := -velocity.y
		move_and_slide()
		if en_l_air and is_on_floor() and tombe > 2.0:
			_atterri = clampf(tombe * 0.07, 0.0, 0.6)
			if Net.world != null:
				Net.world.sound(Net.world.step_sound(global_position), null, clampf(-12.0 + tombe * 1.5, -12.0, 0.0))
		_sprint = sprinting

	_heartbeat(delta)
	var flat_speed := Vector2(velocity.x, velocity.z).length()
	Net.send_state(global_position, rotation.y, _head.rotation.x, flat_speed, _crouch)
	_vue_effets = effets
	_vue_allure = 0.0 if vol else flat_speed

	var target := {}
	if libre and not _ui_open():
		target = _looked()
	if hud != null:
		if _down() and not _dead:
			target = {"kind": "terre", "traine": int(Net.status.get("traine_par", 0)) != 0}
		elif int(effets.get("traine", 0)) != 0:
			target = {"kind": "traine"}
		hud.show_target(target, _asleep())
	if _asleep():
		if Input.is_action_just_pressed("interagir"):
			Net.request("sleep", [false])
	elif not target.is_empty():
		if Input.is_action_just_pressed("interagir"):
			_interact(target, false)
		elif Input.is_action_just_pressed("interagir2"):
			_interact(target, true)
	elif libre and _crouch and not _ui_open() and Input.is_action_just_pressed("interagir"):
		Net.request("sleep", [true])    # accroupi, rien sous la main : on s'allonge là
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
	# Appuyer sur la plaie de quelqu'un, tant qu'on tient la touche.
	if libre and target.get("kind", "") == "player" and target.get("terre", false) and _ouvrage <= 0.0 and Input.is_action_pressed("interagir"):
		_ouvrage = 0.3
		Net.request("relever", [int(target["id"])])
	# Pousser ou tirer le meuble qu'on regarde, tant qu'on tient la touche : l'hôte le déplace.
	_push -= delta
	if libre and not _ui_open() and _push <= 0.0 and target.get("kind", "") == "furniture" and int(target.get("meuble", -1)) >= 0 \
			and (Input.is_action_pressed("pousser") or Input.is_action_pressed("tirer")):
		_push = 0.1
		Net.request("push_furniture", [int(target["cle"]), not Input.is_action_pressed("pousser")])
	# Lancer ce qu'on tient, là où l'on regarde.
	if libre and not _ui_open() and Input.is_action_just_pressed("lancer"):
		throw_held()


## Le mode test (triches.gd) : l'hôte dit ce qui est ouvert pour ce joueur.
func _cheat(quoi: String) -> bool:
	return bool(Net.flags.get("triche", false)) and bool(Net.status.get("triche", {}).get(quoi, false))


const VOL_VITESSE := 8.0
var _vol := false

## Voler : on va où l'on regarde ; espace monte, Ctrl descend, Maj va quatre fois plus vite.
func _fly(tape: bool) -> void:
	_crouch = false
	if tape:
		velocity = Vector3.ZERO
		return
	var input := Input.get_vector("gauche", "droite", "avancer", "reculer")
	var dir := _head.global_transform.basis * Vector3(input.x, 0, input.y)
	var monte := (1.0 if Input.is_action_pressed("sauter") else 0.0) - (1.0 if Input.is_action_pressed("accroupi") else 0.0)
	var vitesse := VOL_VITESSE * (4.0 if Input.is_action_pressed("courir") else 1.0)
	velocity = (dir.normalized() + Vector3.UP * monte).limit_length(1.0) * vitesse
	move_and_slide()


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


## Le corps avance soixante fois par seconde, l'écran peut aller plus vite : entre deux pas de
## calcul, la tête est placée là où le corps passe. Sans cela, la vue saccade au-delà de 60 Hz.
func _lisser() -> void:
	var ecart := _place_avant - global_position
	if _dead or ecart.length_squared() > 1.0:
		ecart = Vector3.ZERO    # mort, ou déplacé d'un coup
	ecart *= 1.0 - clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	var ici := global_transform.basis.inverse() * ecart
	_head.position.x = ici.x
	_head.position.z = ici.z
	if not _dead:
		_head.position.y = _oeil + ici.y


## Hauteur des yeux, tremblements, secousses, bruits de pas.
func _view(delta: float, effets: Dictionary, flat_speed: float) -> void:
	if _dead:
		return
	var hauteur := CROUCH_EYE if _crouch else EYE_HEIGHT
	if _asleep():
		hauteur = 0.6
	if _down():
		hauteur = 0.32
	_head.rotation.z = lerpf(_head.rotation.z, 0.55 if _down() else 0.0, minf(1.0, 6.0 * delta))
	_oeil = lerpf(_oeil, hauteur, minf(1.0, 10.0 * delta))
	_head.position.y = _oeil
	var tremble := float(effets.get("tremble", 0.0)) * 0.006 + _shake * 0.05
	_light()
	_myopia(effets.get("myope", false))
	_shake = maxf(0.0, _shake - delta * 1.5)
	_camera.h_offset = randf_range(-1.0, 1.0) * tremble
	_camera.v_offset = randf_range(-1.0, 1.0) * tremble
	# Le pas : la vue descend quand le pied se pose et va d'un côté puis de l'autre.
	_pas_long = 2.2 if flat_speed > 4.5 else (1.6 if flat_speed > 2.6 else 1.25)
	_balance = lerpf(_balance, clampf(flat_speed / TROT_SPEED, 0.0, 1.7) if is_on_floor() else 0.0, minf(1.0, 8.0 * delta))
	var phase := (float(_pas_n) + clampf(_stride / _pas_long, 0.0, 1.0)) * PI
	if Reglages.lire("balancement"):
		_camera.v_offset += (0.5 - absf(cos(phase))) * 0.026 * _balance
		_camera.h_offset += sin(phase) * 0.011 * _balance
	# Retomber enfonce la vue, qui remonte aussitôt.
	_atterri = lerpf(_atterri, 0.0, minf(1.0, 7.0 * delta))
	_camera.v_offset -= _atterri * 0.4
	# Courir élargit un peu le champ.
	_camera.fov = lerpf(_camera.fov, float(Reglages.lire("champ")) + (5.0 if _sprint and flat_speed > 4.5 else 0.0), minf(1.0, 6.0 * delta))
	# L'à-coup d'un coup donné ou reçu.
	_recul = _recul.lerp(Vector3.ZERO, minf(1.0, 9.0 * delta))
	_camera.rotation.x = _recul.x
	_camera.rotation.y = _recul.y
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
		if _stride > _pas_long:
			_stride = 0.0
			_pas_n += 1
			if Net.world != null:
				Net.world.sound(Net.world.step_sound(global_position), null, -18.0 if _crouch else (-6.0 if flat_speed > 4.5 else -11.0))


func _ui_open() -> bool:
	return Reglages.menu_ouvert or (hud != null and hud.inventory.visible)


func _on_respawned(pos: Vector3) -> void:
	global_position = pos
	velocity = Vector3.ZERO
	rotation.y = PI / 2.0 if pos.x > 0.0 else -PI / 2.0
	_head.rotation.x = 0.0
	stamina = 100.0
	_oeil = EYE_HEIGHT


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
	_oeil = lerpf(_oeil, CROUCH_EYE, minf(1.0, 8.0 * delta))
	_head.position.y = _oeil   # on passe courbé
	Net.send_state(global_position, rotation.y, _head.rotation.x, 0.6, true)
	if hud != null:
		hud.show_target({}, false)


## Ce que le joueur regarde et peut toucher : {kind, …} ou {}.
##   item (id)  ·  door (id)  ·  furniture (type, building)  ·  actor (id)
func _looked() -> Dictionary:
	var from := _camera.global_position
	var to := from - _camera.global_transform.basis.z * REACH
	var query := PhysicsRayQueryParameters3D.create(from, to, 1 | 2 | 8 | 16 | COUCHE_AUTRE)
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
	if collider.get("peer_id") != null:
		var autre := int(collider.get("peer_id"))
		return {"kind": "player", "id": autre, "terre": bool((Net.players.get(autre, {}).get("vu", {}) as Dictionary).get("terre", false))}
	if collider.get("actor_id") != null:
		return {"kind": "actor", "id": int(collider.get("actor_id"))}
	var bouton := Lampes.switch_at(hit["position"])    # une plaque au mur, sans corps à elle
	if bouton >= 0:
		return {"kind": "lamp", "id": bouton}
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
	_vue_effets = Net.status.get("effets", {})
	_vue_allure = 0.0
	_sprint = false
	_place_avant = global_position    # la voiture n'est pas lissée : la tête doit bouger avec elle
	var libre := not _asleep() and not _ui_open()
	if hud != null:
		hud.show_target({"kind": "siege", "key": key, "siege": int(siege["siege"])} if libre else {}, _asleep())
	_ouvrage -= delta
	_seat_send -= delta
	if _asleep() and Input.is_action_just_pressed("interagir"):
		Net.request("sleep", [false])
	if not libre:
		return
	if Input.is_action_just_pressed("accroupi"):
		Net.request("sleep", [true])    # on se laisse glisser sur le siège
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
		"traine":
			if second:
				Net.request("trainer", [int((Net.status.get("effets", {}) as Dictionary).get("traine", 0))])
		"player":
			if second:
				Net.request("trainer" if target.get("terre", false) else "tendre", [target["id"]])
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
		"lamp":
			if not second:
				Net.request("switch_lamp", [target["id"]])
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
				"canape":
					if not second:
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
			elif second and perso.get("kind", "") == "civil":
				Net.request("offer", [target["id"]])    # lui tendre ce qu'on tient ; les mains vides, lui faire signe
			elif second:
				Net.request("pet_stay")
			else:
				Net.request("talk", [target["id"]])
