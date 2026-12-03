extends CharacterBody3D
## Un zombie. Chez l'hôte, il perçoit, se déplace et attaque.
## Chez les autres joueurs, il se contente de suivre ce que l'hôte envoie.

const Layout := preload("res://scripts/layout.gd")
const WALK_SPEED := 0.9       # quand il erre
const FAST_SPEED := 4.2       # un zombie vif : plus rapide qu'un joueur qui marche, moins qu'un joueur qui court
const SLOW_SPEED := 1.7       # un zombie ordinaire : on le distance en marchant
const BRUTE_SPEED := 2.6      # le coriace : plus vite qu'un rôdeur, moins qu'un joueur qui marche
const BRUTE_DAMAGE := 45
const BRUTE_DOOR := 34        # il défonce une porte en trois coups
const CLICKER_SPEED := 5.0    # un claqueur : presque aussi vite qu'un joueur qui court
const CLICKER_HEARING := 2.5  # ... et il entend deux fois et demie plus loin
const CLICKER_DAMAGE := 35
const RAIN_HEARING := 0.6      # sous la pluie, tout s'entend de moins loin
const NIGHT_SIGHT := 0.45      # la nuit, il voit à moins de la moitié de la distance
const TORCH_SIGHT := 32.0      # la nuit, une lampe allumée se voit de là
const TOUCH := 0.9            # à cette distance, même un aveugle vous sent
const RALLY := 14.0           # le cri d'un zombie qui repère quelqu'un ameute ceux qui sont à cette distance
const HERD := 35.0            # il rejoint un semblable s'il y en a un à moins que ça
const BALANCE := 55.0         # coups au corps encaissés avant de tomber
const DOWN_TIME := 3.5        # secondes passées à terre
const SIGHT_RANGE := 20.0
const SIGHT_DOT := 0.26       # champ de vision d'environ 150 degrés
const CLOSE_RANGE := 2.5      # à cette distance, il vous remarque même de dos
const NOISE_RUN := 12.0       # distance à laquelle il entend courir
const NOISE_WALK := 3.5       # distance à laquelle il entend marcher
const MEMORY := 6.0           # secondes pendant lesquelles il continue de chercher
const ATTACK_START := 1.5     # distance à laquelle il lance son coup
const ATTACK_REACH := 2.0     # distance à laquelle le coup touche encore
const ATTACK_WINDUP := 0.45   # temps d'armement : c'est le moment de reculer
const ATTACK_COOLDOWN := 1.1
const ATTACK_DAMAGE := 15
const DOOR_BANG_EVERY := 1.1  # secondes entre deux coups dans une porte
const DOOR_BANG_DAMAGE := 10  # une porte intacte (100) tient une douzaine de secondes face à un zombie
const EYE := Vector3(0, 1.5, 0)
const CROUCH_HEAD := Vector3(0, 0.95, 0)  # hauteur de la tête d'un joueur accroupi
const CROUCH_SIGHT := 0.6                # accroupi, on est vu de moins loin
const CHEST := Vector3(0, 1.2, 0)

var zombie_id := 0
var mode := "idle"  # idle, walk, chase, attack, stagger, dead

var _host := false
var _data: Dictionary = {}  # hôte : fiche du zombie dans la sauvegarde {pos, yaw, hp, mode}
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Trajet en cours (hôte)
var _path := PackedVector3Array()
var _path_index := 0
var _path_goal := Vector3.ZERO
var _repath := 0.0

# Comportement (hôte)
var _target := -1            # joueur poursuivi
var _goal := Vector3.ZERO    # endroit où il se rend
var _memory := 0.0
var _think := 0.0
var _windup := 0.0
var _cooldown := 0.0
var _stagger := 0.0
var _knock := Vector3.ZERO
var _wait := 2.0
var _walk_time := 0.0
var _perceives := false     # il voit ou entend quelqu'un en ce moment
var _balance := 0.0          # ce qu'il a encaissé au corps depuis sa dernière chute
var _down := 0.0             # temps restant à terre
var chase_speed := FAST_SPEED
var genre := "rodeur"
var stature := 1.0           # sa taille par rapport à un zombie ordinaire : la tête est plus haut
var _bang := 0.0             # temps avant le prochain coup dans une porte

# Animation (tout le monde) : le corps et la démarche viennent de scripts/vitrine/personnage.gd.
# Il suit la position que le jeu impose à ce noeud, sans jamais la décider lui-même.
const Personnage := preload("res://scripts/vitrine/personnage.gd")
var _perso: Node3D

# Sons (tout le monde)
var _rale := randf_range(2.0, 9.0)   # secondes avant le prochain râle
var _foulee := 0.0                    # distance parcourue depuis le dernier pas entendu
var _avant := Vector3.ZERO
var _mode_avant := "idle"


func _ready() -> void:
	_host = Net.server != null
	_data = Net.zombies[zombie_id]
	mode = _data["mode"]
	_build_body()
	# Le genre décide de tout : rôdeur (lent), vif, casqué (lent, protégé), claqueur (aveugle,
	# l'ouïe fine, rapide).
	genre = _data.get("genre", "vif" if zombie_id % 5 == 0 else "rodeur")
	chase_speed = {"rodeur": SLOW_SPEED, "vif": FAST_SPEED, "casque": SLOW_SPEED, "claqueur": CLICKER_SPEED, "coriace": BRUTE_SPEED}[genre]
	if genre == "coriace":
		stature = 1.22   # une tête de plus que les autres
		_perso.scale = Vector3.ONE * stature
	_perso.casque = genre == "casque" and int(_data.get("casque", 0)) > 0
	_perso.champignon = genre == "claqueur"
	_perso.tete_stade = head_stage(int(_data.get("hp", 100)))
	collision_layer = 8  # couche "zombies" : bloque les joueurs
	collision_mask = 1   # bloqué par le décor uniquement
	if mode == "dead":
		collision_layer = 0
		_perso.coucher()
	if not _host:
		set_physics_process(false)
	elif _data.has("but"):
		# Il sort d'un long trajet fait loin des regards : il le poursuit.
		_goal = _data["but"]
		_memory = MEMORY * 3.0
		_data.erase("but")


## Là où il se rend en ce moment, s'il a une idée en tête (sinon null).
func but() -> Variant:
	return _goal if _memory > 0.0 and mode != "dead" else null


func is_dead() -> bool:
	return mode == "dead"


# --- Hôte : comportement ---

## Les positions de tous les zombies debout, relevées une fois par pas de physique et partagées.
static var _pas_releve := -1
static var _places := PackedVector3Array()
var _loin := false        # aucun joueur à moins de 40 m
var _saute := 0.0         # temps écoulé pendant les pas sautés
var _envoye := Vector3.INF
var _envoye_yaw := 0.0
var _envoye_mode := ""
var _rappel := 0.0


func _physics_process(delta: float) -> void:
	if mode == "dead":
		return
	# Sans proie et loin de tout joueur, il n'a rien d'urgent à faire : un pas sur quatre suffit.
	var lent := _loin and _memory <= 0.0 and _down <= 0.0 and _stagger <= 0.0 and _windup <= 0.0
	if lent:
		_saute += delta
		if (Engine.get_physics_frames() + zombie_id) % 4 != 0:
			return
		delta = _saute
	_saute = 0.0
	_cooldown = maxf(0.0, _cooldown - delta)
	_repath -= delta
	var move := Vector3.ZERO
	if _down > 0.0:
		# À terre : il ne bouge pas, ne frappe pas, puis se relève.
		_down -= delta
		_balance = maxf(0.0, _balance - 10.0 * delta)
		if _down <= 0.0:
			mode = "chase"
			Net.send_zombie_event(zombie_id, "rise")
	elif _stagger > 0.0:
		# Sonné par un coup : il recule et ne fait rien d'autre.
		_stagger -= delta
		move = _knock
		_knock = _knock.move_toward(Vector3.ZERO, 8.0 * delta)
		if _stagger <= 0.0:
			mode = "chase"
	elif _windup > 0.0:
		# Il arme son coup, immobile.
		_windup -= delta
		if _target_alive():
			var target_pos: Vector3 = Net.states[_target]["pos"]
			_face(target_pos - global_position, delta)
		if _windup <= 0.0:
			_strike()
	else:
		_think -= delta
		if _think <= 0.0:
			_think = 0.15
			_perceive()
		_memory = maxf(0.0, _memory - delta)
		move = _chase(delta) if _memory > 0.0 else _wander(delta)

	# Ils se gênent : deux zombies ne tiennent pas au même endroit, encore moins dans une porte.
	if Net.world != null:
		if _pas_releve != Engine.get_physics_frames():
			_pas_releve = Engine.get_physics_frames()
			_places.clear()
			for other: Node3D in Net.world.zombie_nodes():
				if not other.is_dead():
					_places.append(other.global_position)
		var ici := global_position
		for place in _places:
			var dx := ici.x - place.x
			var dz := ici.z - place.z
			var d2 := dx * dx + dz * dz
			if d2 >= 0.5625 or (d2 == 0.0 and place.y == ici.y):    # trop loin, ou lui-même
				continue
			var ecart := Vector3(dx, 0, dz)
			var d := sqrt(d2)
			if d < 0.01:
				ecart = Vector3(cos(float(zombie_id)), 0, sin(float(zombie_id)))
				d = 1.0
			move += ecart / d * (0.75 - d) * 4.0
	if not is_on_floor():
		velocity.y -= _gravity * delta
	# Un pas sur quatre : il parcourt d'un coup ce qu'il aurait fait en quatre.
	var rattrape := delta / get_physics_process_delta_time() if lent else 1.0
	velocity.x = move.x * rattrape
	velocity.z = move.z * rattrape
	move_and_slide()
	velocity.x = move.x
	velocity.z = move.z
	_door(delta, move)

	_data["pos"] = global_position
	_data["yaw"] = rotation.y
	_data["mode"] = mode
	# On n'annonce que ce qui change (et un rappel deux fois par seconde) : un zombie immobile ne dit rien.
	_rappel -= delta
	if _rappel <= 0.0 or mode != _envoye_mode or global_position.distance_squared_to(_envoye) > 0.0001 or absf(angle_difference(rotation.y, _envoye_yaw)) > 0.01:
		_rappel = 0.5
		_envoye = global_position
		_envoye_yaw = rotation.y
		_envoye_mode = mode
		Net.send_zombie_state(zombie_id, global_position, rotation.y, mode)


## En chasse, bloqué contre une porte fermée : il cogne dessus jusqu'à ce qu'elle cède.
func _door(delta: float, move: Vector3) -> void:
	_bang = maxf(0.0, _bang - delta)
	if mode != "chase" or move == Vector3.ZERO or _bang > 0.0 or _flat(get_real_velocity()).length() > 0.6:
		return
	var door: int = Net.world.closed_door_near(global_position, 1.3)
	if door < 0:
		return
	_bang = DOOR_BANG_EVERY
	Net.server.opening_hit(door, BRUTE_DOOR if genre == "coriace" else DOOR_BANG_DAMAGE)
	Net.send_zombie_event(zombie_id, "bang")


## Cherche le joueur le plus proche qu'il voit ou entend.
func _perceive() -> void:
	if _target != -1 and not _target_alive():
		_target = -1
		_memory = 0.0
	var best := -1
	var best_dist := INF
	var forward := -global_transform.basis.z
	var plus_pres := INF
	for id in Net.players:
		if Net.players[id]["dead"] or not Net.states.has(id):
			continue
		var state: Dictionary = Net.states[id]
		var player_pos: Vector3 = state["pos"]
		var to := _flat(player_pos - global_position)
		var dist := to.length()
		plus_pres = minf(plus_pres, dist)
		var speed: float = state["speed"]
		var ouie := (CLICKER_HEARING if genre == "claqueur" else 1.0) * (RAIN_HEARING if Net.server.rain else 1.0)
		var heard := (speed > 4.5 and dist <= NOISE_RUN * ouie) or (speed > 1.0 and dist <= NOISE_WALK * ouie)
		var seen := false
		if genre == "claqueur":
			# Aveugle : il n'entend que ce qui bouge, et ne remarque un immobile qu'au contact.
			if (heard or dist <= TOUCH) and dist < best_dist:
				best = id
				best_dist = dist
			continue
		# Accroupi, on est plus bas (une voiture suffit à cacher) et on se remarque de moins loin.
		var crouched: bool = state.get("crouched", false)
		var sight := SIGHT_RANGE * (CROUCH_SIGHT if crouched else 1.0)
		# La nuit, il voit mal... sauf une lampe allumée, qui se repère de très loin.
		if Layout.nuit(Layout.heure(Net.server.age)):
			sight *= NIGHT_SIGHT
			if Net.players[id].get("torch", false):
				sight = TORCH_SIGHT
		if dist <= sight and (dist <= CLOSE_RANGE or forward.dot(to / dist) >= SIGHT_DOT):
			seen = Net.world.line_clear(global_position + EYE, player_pos + (CROUCH_HEAD if crouched else EYE))
		if (seen or heard) and dist < best_dist:
			best = id
			best_dist = dist
	_perceives = best != -1
	_loin = plus_pres > 40.0
	if best != -1:
		# Il vient de repérer quelqu'un : son cri ameute ceux qui traînent autour.
		if _memory <= 0.0 and Net.world != null:
			for other in Net.world.zombie_nodes():
				if other != self and other.global_position.distance_to(global_position) < RALLY:
					other.hear_cry(global_position)
		_target = best
		_goal = Net.states[best]["pos"]
		_memory = MEMORY


## Un bruit (un coup, par exemple) l'attire même s'il ne voit personne.
func hear(pos: Vector3, radius: float) -> void:
	if mode == "dead" or _flat(pos - global_position).length() > radius * (CLICKER_HEARING if genre == "claqueur" else 1.0) * (RAIN_HEARING if Net.server.rain else 1.0):
		return
	# Tant qu'il voit ou entend sa proie, un bruit ne le détourne pas ; s'il l'a perdue, il y va.
	if _memory <= 0.0 or not _target_alive() or not _perceives:
		_goal = pos
	_memory = MEMORY


## Le cri d'un semblable : il vient voir là où ça crie, sans savoir où est la proie.
func hear_cry(pos: Vector3) -> void:
	if mode == "dead":
		return
	if _memory <= 0.0 or not _target_alive() or not _perceives:
		_goal = pos
	_memory = MEMORY


func _chase(delta: float) -> Vector3:
	mode = "chase"
	if _target_alive():
		var target_pos: Vector3 = Net.states[_target]["pos"]
		var to := _flat(target_pos - global_position)
		if to.length() <= ATTACK_START and _can_hit(target_pos):
			_face(to, delta)
			if _cooldown <= 0.0:
				_windup = ATTACK_WINDUP
				mode = "attack"
				Net.send_zombie_event(zombie_id, "attack")
			return Vector3.ZERO
	var dir := _steer(_goal)
	if dir == Vector3.ZERO:
		# Arrivé là où il a vu ou entendu quelque chose : il abandonne vite s'il n'y a plus rien.
		_memory = minf(_memory, 1.5)
		return Vector3.ZERO
	_face(dir, delta)
	return dir * chase_speed


func _wander(delta: float) -> Vector3:
	_target = -1
	if mode == "walk":
		_walk_time += delta
		var dir := _steer(_goal)
		if dir != Vector3.ZERO and _walk_time < 15.0:
			_face(dir, delta)
			return dir * WALK_SPEED
		_wait = randf_range(3.0, 7.0)
	mode = "idle"
	_wait -= delta
	if _wait <= 0.0:
		var angle := randf() * TAU
		_goal = global_position + Vector3(cos(angle), 0, sin(angle)) * randf_range(3.0, 8.0)
		# Les zombies s'agglutinent : deux fois sur trois, il rejoint le plus proche de ses semblables.
		if randf() < 0.66 and Net.world != null:
			var voisin: Node3D = null
			var plus_pres := HERD
			for other in Net.world.zombie_nodes():
				var d: float = other.global_position.distance_to(global_position)
				if other != self and not other.is_dead() and d < plus_pres and d > 2.5:
					voisin = other
					plus_pres = d
			if voisin != null:
				_goal = voisin.global_position + Vector3(cos(angle), 0, sin(angle)) * 1.8
		_walk_time = 0.0
		mode = "walk"
	return Vector3.ZERO


## Fin de l'armement : le coup part, et touche si la cible n'a pas reculé à temps.
func _strike() -> void:
	_cooldown = ATTACK_COOLDOWN
	mode = "chase"
	if not _target_alive():
		return
	var target_pos: Vector3 = Net.states[_target]["pos"]
	if _flat(target_pos - global_position).length() <= ATTACK_REACH and _can_hit(target_pos):
		Net.server.damage_player(_target, {"claqueur": CLICKER_DAMAGE, "coriace": BRUTE_DAMAGE}.get(genre, ATTACK_DAMAGE), true)


## Il reçoit un coup (appelé par l'hôte).
## Il reçoit un coup (appelé par l'hôte). Un zombie ne meurt que par le cerveau :
##   à la tête, une arme contondante entame le crâne jusqu'à ce qu'il cède ; une lame plantée
##   tue d'un coup, sauf s'il est en train de frapper (elle ripe et ne fait qu'entailler) ;
##   au corps et aux jambes, les coups le repoussent et finissent par le faire tomber.
func hurt(arme: Dictionary, zone: String, from: Vector3, by_peer: int) -> void:
	if mode == "dead":
		return
	_target = by_peer
	_goal = from
	_memory = MEMORY
	if arme.get("feu", false):
		# Une décharge de fusil. À la tête, elle tue ; un casque arrête la première ; le coriace
		# en encaisse une et tombe à la seconde. Au corps, elle jette à terre (sauf les plus solides).
		if zone == "tete":
			if genre == "casque" and int(_data.get("casque", 0)) > 0:
				_data["casque"] = 0
				_data["hp"] = int(_data["hp"]) - 50
				Net.send_zombie_event(zombie_id, "helmet_off")
			elif genre == "coriace":
				_data["hp"] = int(_data["hp"]) - int(arme["tete"])
				if int(_data["hp"]) > 0:
					Net.send_zombie_event(zombie_id, "head%d" % head_stage(int(_data["hp"]) / 3))
			else:
				_data["hp"] = 0
			if int(_data["hp"]) <= 0:
				_die("die", by_peer)
			return
		if genre == "coriace" or genre == "claqueur":
			Net.send_zombie_event(zombie_id, "hit")
			_stagger = 0.3
			mode = "stagger"
			_knock = Vector3.ZERO
			return
		_balance = BALANCE
		zone = "corps"
	elif genre == "coriace":
		# Aucune arme blanche n'en vient à bout : les coups ne le font même pas reculer.
		Net.send_zombie_event(zombie_id, "hit")
		return
	var de_dos := (-global_transform.basis.z).dot(_flat(from - global_position).normalized()) < -0.3
	if genre == "claqueur":
		# Ni les coups ni une lame de face n'y font rien. Une lame plantée par derrière le tue.
		if zone == "tete" and arme.get("pointe", false) and de_dos:
			_die("stab", by_peer)
			return
		Net.send_zombie_event(zombie_id, "hit")
		_stagger = 0.15
		mode = "stagger"
		_knock = Vector3.ZERO
		return
	if genre == "casque" and int(_data.get("casque", 0)) > 0 and zone == "tete":
		# Le casque : les coups glissent, la lame ne passe que s'il est à terre (sous la visière).
		if arme.get("pointe", false):
			if _down > 0.0:
				_die("stab", by_peer)
			else:
				Net.send_zombie_event(zombie_id, "clang")
			return
		_data["casque"] = int(_data["casque"]) - int(arme["tete"])
		_data["hp"] = maxi(1, int(_data["hp"]) - int(float(arme["tete"]) * 0.15))
		Net.send_zombie_event(zombie_id, "helmet_off" if int(_data["casque"]) <= 0 else "clang")
		return
	if zone == "tete":
		var plante: bool = arme.get("pointe", false) and (mode != "attack" or _down > 0.0)
		var degats := float(arme["tete"]) * (1.5 if _down > 0.0 else 1.0)
		_data["hp"] = 0 if plante else int(_data["hp"]) - int(degats)
		if int(_data["hp"]) <= 0:
			_die("stab" if plante else "die", by_peer)
			return
		Net.send_zombie_event(zombie_id, "head%d" % head_stage(int(_data["hp"])))
	else:
		# Au corps : pas de mort, mais il perd l'équilibre. Aux jambes, plus vite encore.
		_balance += float(arme["degats"]) * (1.7 if zone == "jambes" else 1.0)
		if _balance >= BALANCE and _down <= 0.0:
			_balance = 0.0
			_down = DOWN_TIME
			_windup = 0.0
			_stagger = 0.0
			mode = "down"
			Net.send_zombie_event(zombie_id, "fall")
			return
		Net.send_zombie_event(zombie_id, "hit")
	var recul: float = arme["recul"]
	if recul > 0.0 and _down <= 0.0:
		_stagger = recul
		_windup = 0.0
		mode = "stagger"
		_knock = _flat(global_position - from).normalized() * 2.0


func _die(evenement: String, by_peer: int) -> void:
	_data["hp"] = 0
	mode = "dead"
	_data["mode"] = "dead"
	_data["pos"] = global_position
	Net.send_zombie_state(zombie_id, global_position, rotation.y, mode)
	Net.send_zombie_event(zombie_id, evenement)
	Net.server.zombie_killed(by_peer)


## Vrai s'il est à terre (vivant) : on peut l'achever.
func is_down() -> bool:
	return _down > 0.0 and mode != "dead"


## Stade des dégâts visibles à la tête, selon ce qu'il reste du crâne.
static func head_stage(crane: int) -> int:
	if crane <= 0:
		return 3
	if crane <= 34:
		return 2
	if crane <= 67:
		return 1
	return 0


func _target_alive() -> bool:
	return _target != -1 and Net.players.has(_target) and not Net.players[_target]["dead"] and Net.states.has(_target)


func _can_hit(target_pos: Vector3) -> bool:
	return absf(target_pos.y - global_position.y) < 2.0 and Net.world.line_clear(global_position + EYE, target_pos + CHEST)


## Direction à suivre pour rejoindre un point en contournant les murs, ou zéro s'il est arrivé.
## Le trajet est une suite de points de passage. On ne compare que les distances au sol :
## ces points flottent un peu au-dessus du terrain, et en tenir compte empêchait le zombie
## de considérer le premier comme atteint, donc d'avancer.
func _steer(goal: Vector3) -> Vector3:
	var map := get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(map) == 0:
		return Vector3.ZERO  # la carte des déplacements n'est pas encore prête
	if _path.is_empty() or (_repath <= 0.0 and _flat(goal - _path_goal).length() > 0.3):
		_path = NavigationServer3D.map_get_path(map, global_position, goal, true)
		_path_index = 0
		_path_goal = goal
		_repath = 0.2
	while _path_index < _path.size() and _flat(_path[_path_index] - global_position).length() < 0.35:
		_path_index += 1
	if _path_index >= _path.size():
		_path = PackedVector3Array()
		return Vector3.ZERO
	return _flat(_path[_path_index] - global_position).normalized()


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 10.0 * delta))


func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v


# --- Tout le monde : affichage ---

func _process(delta: float) -> void:
	if not _host and Net.zombies.has(zombie_id):
		var state: Dictionary = Net.zombies[zombie_id]
		mode = state["mode"]
		var target: Vector3 = state["pos"]
		if global_position.distance_to(target) > 5.0:
			global_position = target
		else:
			global_position = global_position.lerp(target, minf(1.0, 15.0 * delta))
		rotation.y = lerp_angle(rotation.y, state["yaw"], minf(1.0, 15.0 * delta))
	_animate(delta)
	_bruits(delta)


## Ce qu'on entend d'un zombie : ses râles, son cri quand il repère quelqu'un, ses pas.
func _bruits(delta: float) -> void:
	if mode == "dead":
		return
	var chasse := mode == "chase" or mode == "attack"
	if chasse and (_mode_avant == "idle" or _mode_avant == "walk"):
		Sons.jouer("zombie_alerte", global_position + EYE)
		_rale = randf_range(2.0, 4.0)
	_mode_avant = mode
	_rale -= delta
	if _rale <= 0.0:
		if genre == "claqueur":
			# On l'entend de loin : c'est ce qui permet de le repérer, et de savoir où il regarde.
			_rale = randf_range(1.2, 2.8)
			Sons.jouer("claqueur", global_position + EYE)
		else:
			_rale = randf_range(2.5, 5.0) if chasse else randf_range(6.0, 14.0)
			Sons.jouer("zombie_repos", global_position + EYE)
	var fait := _flat(global_position - _avant).length()
	_avant = global_position
	if fait < 1.0:   # un saut de position n'est pas un pas
		_foulee += fait
	if _foulee >= (1.0 if chasse else 0.6):
		_foulee = 0.0
		Sons.jouer(Sons.pas_ici(global_position), global_position, -6.0 if chasse else -12.0)


## Réaction visuelle à un événement annoncé par l'hôte.
func play_event(kind: String) -> void:
	var bouche := global_position + EYE
	match kind:
		"attack":
			Sons.jouer("zombie_coup", bouche)
			# Le coup du personnage touche à 0,52 s : on part un peu plus loin pour tomber sur ATTACK_WINDUP.
			_perso.jouer("frappe", 0.52 - ATTACK_WINDUP)
		"fall":
			Sons.jouer("coup_porte", global_position + CHEST)
			_perso.direction_coup = Vector3.ZERO
			_perso.jouer("chute")
		"rise":
			_perso.relever(global_position, rotation.y)
		"head1", "head2", "head3":
			_perso.tete_stade = int(kind.right(1))
			Sons.jouer("coup_porte", global_position + EYE)
			Sons.jouer("zombie_mal", bouche)
			_perso.direction_coup = Vector3.ZERO
			_perso.jouer("encaisse")
		"stab":
			# Une lame plantée dans le crâne : il s'effondre sans un cri.
			_perso.tete_stade = maxi(_perso.tete_stade, 2)
			Sons.jouer("coup_porte", global_position + EYE)
			mode = "dead"
			collision_layer = 0
			_perso.direction_coup = Vector3.ZERO
			_perso.jouer("chute")
		"clang":
			Sons.jouer("casque", global_position + EYE)
			_perso.direction_coup = Vector3.ZERO
			_perso.jouer("encaisse")
		"helmet_off":
			# Le casque saute : la tête est à nu.
			Sons.jouer("casque", global_position + EYE, 3.0)
			_perso.casque = false
			_perso.direction_coup = Vector3.ZERO
			_perso.jouer("encaisse")
		"bang":
			_perso.jouer("frappe", 0.52 - ATTACK_WINDUP)
		"hit":
			Sons.jouer("coup_porte", global_position + CHEST)
			Sons.jouer("zombie_mal", bouche)
			_perso.direction_coup = Vector3.ZERO
			_perso.jouer("encaisse")
		"die":
			_perso.tete_stade = 3
			Sons.jouer("coup_porte", global_position + CHEST)
			Sons.jouer("zombie_mort", bouche)
			mode = "dead"
			collision_layer = 0  # on peut enjamber le corps
			_perso.direction_coup = Vector3.ZERO
			_perso.jouer("chute")


func _animate(_delta: float) -> void:
	_perso.suivre(global_position, rotation.y)


func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.75
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.875
	add_child(col)

	_perso = Personnage.new()
	_perso.type = "zombie"
	_perso.graine = zombie_id
	add_child(_perso)
	_perso.suivre(global_position, rotation.y)
