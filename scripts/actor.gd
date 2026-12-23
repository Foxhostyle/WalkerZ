extends CharacterBody3D
## Le corps d'un personnage qui n'est pas un joueur : zombie, habitant, chien ou chat.
## Sa fiche vit dans la population (sim/population.gd). Chez l'hôte, ce corps perçoit, se
## déplace et agit, puis reporte sa position dans la fiche. Chez les autres joueurs, il suit
## simplement ce que l'hôte envoie.

const Population := preload("res://scripts/sim/population.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Layout := preload("res://scripts/layout.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Survivors := preload("res://scripts/sim/survivors.gd")
const Quotidien := preload("res://scripts/sim/quotidien.gd")
const Gens := preload("res://scripts/sim/gens.gd")
const DecorObjets := preload("res://scripts/decor_objets.gd")
const Personnage := preload("res://scripts/vitrine/personnage.gd")
const PersoMaillage := preload("res://scripts/vitrine/perso_maillage.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Chute := preload("res://scripts/chute.gd")

const WANDER_SPEED := 0.9
const SIGHT_DAY := 22.0
const SIGHT_NIGHT := 9.0
const SIGHT_DOT := 0.26       # champ de vision d'environ 150 degrés
const CLOSE_RANGE := 2.5      # à cette distance, il vous remarque même de dos
const MEMORY := 7.0           # secondes pendant lesquelles il continue de chercher
const PERSIST := 25.0         # … et pendant lesquelles il marche encore vers le dernier endroit connu
const PACK_RANGE := 16.0      # distance à laquelle il remarque un autre mort qui s'excite
const CROWD_ARRIVAL := 3.0    # serré par d'autres à cette distance du but, il se tient pour arrivé
const CLIMB_SECONDS := 2.5    # le temps d'enjamber une fenêtre
const GRID_SLACK := 3.0      # ce qu'un habitant a pu parcourir depuis que la grille des voisins a été refaite
const MASK := 1 | 32          # bloqué par le décor et par les vitres
const ATTACK_START := 1.5     # distance à laquelle il lance son coup
const ATTACK_REACH := 2.0     # distance à laquelle le coup touche encore
const ATTACK_WINDUP := 0.45   # temps d'armement : c'est le moment de reculer
const ATTACK_COOLDOWN := 1.1
const ATTACK_DAMAGE := 20.0
const DOOR_DAMAGE := 6.0       # contre une porte de bois, des mains nues
const GLASS_DAMAGE := 12.0     # contre une vitre
const EYE := Vector3(0, 1.5, 0)
const CHEST := Vector3(0, 1.2, 0)

var actor_id := 0
var kind := "zombie"
var mode := "idle"

var _host := false
var _data: Dictionary = {}
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

# Trajet en cours (hôte)
var _path := PackedVector3Array()
var _path_index := 0
var _path_goal := Vector3.INF
var _repath := 0.0
var _stuck := 0.0

# Comportement du zombie (hôte)
var _target := 0             # 0 : personne ; > 0 : joueur ; < 0 : habitant numéro -(cible + 1)
var _goal := Vector3.ZERO
var _memory := 0.0
var _think := 0.0
var _windup := 0.0
var _cooldown := 0.0
var _stagger := 0.0
var _knock := Vector3.ZERO
var _wait := 2.0
var _walk_time := 0.0
var _bash := 0.0
var _groan := 0.0
var _sees := false             # il perçoit sa proie en ce moment même
var _persist := 0.0          # temps qu'il lui reste pour atteindre le dernier endroit connu
var _alert := 0.0            # 1 : il a perçu lui-même ; moins : il suit un autre mort
var _pack := 0
var _search := 0.0           # temps qu'il passe encore à chercher sur place
var _search_goal := Vector3.ZERO
var _window := -1            # fenêtre fermée derrière laquelle il a vu sa proie
var _climb := 0.0            # il enjambe une fenêtre
var _climb_time := 1.0
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _ecart := PackedVector3Array()   # ce que pèsent sur lui ses voisins trop proches (Horde.press)
var _touche_arrive := false     # il touche un mort déjà arrivé au même endroit
var _ecart_dans := 0.0
static var separe := true      # pour les tests : faux, les morts se traversent comme avant

var _perso: Node3D           # corps animé (zombie, habitant)
var _animal: Node3D          # corps simple (chien, chat)
var _lying := false
var _door_check := 0.0
var _shape: CapsuleShape3D
var _col: CollisionShape3D
var _lie_pos := Vector3.ZERO  # où et dans quel sens il est tombé (pour traîner un rampant)
var _lie_yaw := 0.0
var coup: Dictionary = {}     # le dernier coup qui l'a abattu : {de, f, z, t (ms)} (annoncé par l'hôte)
var _chute: Node3D            # sa chute en cours ou figée (scripts/chute.gd), s'il est tombé pour de bon
var _ne := false              # vrai une fois en scène : un corps déjà mort au chargement ne retombe pas


func _ready() -> void:
	_host = Net.server != null
	_data = Net.actors[actor_id]
	kind = _data["kind"]
	mode = _data["mode"]
	_build_body()
	collision_layer = 8 if kind in ["zombie", "civil"] else 0   # bloque les joueurs
	collision_mask = MASK                                        # bloqué par le décor et les vitres
	if mode == "dead":
		_corpse()
		_lie(true)
	_ne = true
	if _host:
		_data["corps"] = true
		_goal = global_position
		_think = randf() * 0.3
		_ecart_dans = randf() * Horde.ECART_CADENCE
		_groan = randf_range(4.0, 20.0)
	else:
		set_physics_process(false)


func _exit_tree() -> void:
	if _host and _data.has("corps"):
		_data["corps"] = false
		# Il perd son corps en pleine poursuite : sa fiche continue vers le dernier endroit connu.
		if kind == "zombie" and _data.get("kind", "") == "zombie" and _data["mode"] != "dead" and (_memory > 0.0 or _persist > 0.0):
			_data["but"] = Vector3(_goal.x, 0.0, _goal.z)
			_data["mode"] = "chase"
			_data["appel"] = true


func is_dead() -> bool:
	return mode == "dead"


# --- Hôte ---

func _physics_process(delta: float) -> void:
	_place_avant = global_position
	_cap_avant = rotation.y
	if _data.get("kind", kind) != kind:
		return   # il vient de changer de nature : le monde va refaire ce corps
	mode = _data["mode"]
	if mode == "dead":
		return
	if mode == "down":
		# À terre : la population compte le temps qu'il y reste (sim/population.gd).
		_windup = 0.0
		_stagger = 0.0
		return
	if _climb > 0.0:
		_climbing(delta)
		_data["pos"] = Vector3(global_position.x, 0.0, global_position.z)
		_data["mode"] = mode
		return
	var move := Vector3.ZERO
	match kind:
		"zombie":
			move = Horde.jostle(_zombie(delta), _apart(delta))
		"civil":
			move = _civil(delta)
		_:
			move = _pet(delta)
	if not is_on_floor():
		velocity.y -= _gravity * delta
	velocity.x = move.x
	velocity.z = move.z
	move_and_slide()
	_data["pos"] = Vector3(global_position.x, 0.0, global_position.z)
	_data["yaw"] = rotation.y
	_data["mode"] = mode


# --- Zombie ---

func _zombie(delta: float) -> Vector3:
	_cooldown = maxf(0.0, _cooldown - delta)
	_groan -= delta
	if _groan <= 0.0:
		_groan = randf_range(8.0, 30.0)
		Net.broadcast_actor_event(actor_id, "rale")
	if _leve > 0.0:
		_leve -= delta    # il se relève : ni pas ni coup avant d'être debout
		return Vector3.ZERO
	if _stagger > 0.0:
		# Sonné par un coup : il recule et ne fait rien d'autre.
		_stagger -= delta
		var m := _knock
		_knock = _knock.move_toward(Vector3.ZERO, 8.0 * delta)
		if _stagger <= 0.0:
			mode = "chase"
		return m
	if Net.server.prises.holds(actor_id):
		# Il tient quelqu'un : il pèse de tout son corps, et cherche où mordre.
		mode = "attack"
		_cooldown = ATTACK_COOLDOWN
		if _target_alive():
			var a_lui := _flat(_target_pos() - global_position)
			_face(a_lui, delta)
			return a_lui.normalized() * 1.2 if a_lui.length() > 0.9 else Vector3.ZERO
		return Vector3.ZERO
	if _windup > 0.0:
		# Il arme son coup, immobile.
		_windup -= delta
		if _target_alive():
			_face(_target_pos() - global_position, delta)
		if _windup <= 0.0:
			_strike()
		return Vector3.ZERO
	_think -= delta
	if _think <= 0.0:
		_think = 0.2
		_perceive()
	_memory = maxf(0.0, _memory - delta)
	if _memory <= 0.0 and _persist > 0.0:
		_persist -= delta    # il ne perçoit plus rien, mais va jusqu'au dernier endroit connu
	if _memory > 0.0 or _persist > 0.0:
		return _chase(delta)
	_alert = 0.0
	_window = -1
	return _search_around(delta) if _search > 0.0 else _wander(delta)


func _eye() -> Vector3:
	return Vector3(0, 0.45, 0) if Horde.crawls(_data) else EYE


## Cherche la proie la plus proche qu'il voit ou entend : un joueur, ou un habitant. À défaut,
## il suit un autre mort qui s'excite près de lui.
func _perceive() -> void:
	if _target != 0 and not _target_alive():
		_target = 0
		_memory = minf(_memory, 2.0)
	var best := 0
	var best_dist := INF
	var forward := -global_transform.basis.z
	var oeil := global_position + _eye()
	var ouie := Horde.hearing_factor(_data)
	var sight := (SIGHT_NIGHT if Clock.is_night(Net.server.time) else SIGHT_DAY) * Horde.sight_factor(_data)
	if Net.meteo == "brouillard":
		sight *= 0.6
	for id in Net.players:
		if Net.players[id]["dead"] or not Net.states.has(id) or Net.server.cheat(id, "invisible"):
			continue
		var state: Dictionary = Net.states[id]
		var ppos: Vector3 = state["pos"]
		var to := _flat(ppos - global_position)
		var dist := to.length()
		var bruit: float = Net.server.move_noise(id) * ouie
		var heard: bool = dist <= bruit * 0.5 or (dist <= bruit and Net.world.line_clear(oeil, ppos + EYE))    # un mur étouffe les pas
		var seen := false
		var portee := sight * (0.6 if state.get("crouch", false) else 1.0)
		portee *= Forest.sight_factor(global_position, ppos, state.get("crouch", false))   # le sous-bois cache
		if Net.server.light_on(id) and Clock.is_night(Net.server.time):
			portee = SIGHT_DAY * 1.3 * Horde.sight_factor(_data)    # une lumière dans le noir se voit de très loin
		if dist <= portee and (dist <= CLOSE_RANGE or forward.dot(to / maxf(dist, 0.01)) >= SIGHT_DOT):
			seen = Net.world.line_clear(oeil, ppos + EYE)
		if (seen or heard) and dist < best_dist:
			best = id
			best_dist = dist
	# Les habitants : seulement ceux des cases que sa vue peut atteindre (la grille de la
	# population, refaite quatre fois par seconde : d'où la marge), et la distance d'abord. Le
	# sous-bois ne fait que raccourcir la vue ; passer en revue chaque habitant du monde et
	# sonder la forêt jusqu'à lui coûtait l'essentiel du temps d'une foule.
	for a: Dictionary in Horde.grid_near(Net.server.pop._grille, "civil", global_position, minf(sight, best_dist) + GRID_SLACK):
		if a["kind"] != "civil" or a["mode"] == "dead":
			continue
		var apos: Vector3 = a["pos"]
		var to := _flat(apos - global_position)
		var dist := to.length()
		if dist >= best_dist or dist > sight or dist > sight * Forest.sight_factor(global_position, apos):
			continue
		if dist <= CLOSE_RANGE or forward.dot(to / maxf(dist, 0.01)) >= SIGHT_DOT:
			if Net.world.line_clear(oeil, apos + EYE):
				best = -(int(a["id"]) + 1)
				best_dist = dist
	_sees = best != 0
	_touche_arrive = false
	if best != 0:
		_target = best
		_goal = _target_pos()
		_memory = MEMORY
		_persist = PERSIST
		_alert = 1.0
		_search = 0.0
		# Vu à travers une fenêtre qu'on ne peut pas enjamber : c'est sur elle qu'il s'acharnera.
		var w := Windows.between(global_position, _goal)
		_window = int(w["id"]) if not w.is_empty() and not Windows.passable(Windows.state(Net.windows, int(w["id"]))) else -1
		return
	_touche_arrive = _memory <= MEMORY - 1.0 and not _ecart.is_empty() and _beside_arrived()
	# Personne en vue. Un autre mort s'excite tout près : il le suit. Celui qui suit entraîne
	# encore les siens, mais ceux-là n'entraînent plus personne.
	_pack -= 1
	if _pack > 0 or _alert >= 1.0:
		return
	_pack = 3
	var portee_meute := PACK_RANGE * maxf(Horde.sight_factor(_data), ouie)
	for other in Net.world.actor_nodes("zombie"):
		if other == self or other.mode == "dead" or other._alert < 0.5 or other._alert * 0.6 <= _alert:
			continue
		var d := _flat(other.global_position - global_position).length()
		if d > portee_meute or (d > 6.0 and not Net.world.line_clear(oeil, other.global_position + EYE)):
			continue
		if Horde.already_there(_search > 0.0, _goal, other._goal, other._sees):
			continue    # il en vient, et n'y a rien trouvé
		_goal = other._goal
		_window = other._window
		_memory = maxf(_memory, MEMORY)
		_persist = PERSIST
		_alert = other._alert * 0.6
		_search = 0.0
		return


## Vrai s'il touche un mort déjà arrivé là où il va : une grande foule déborde de CROWD_ARRIVAL,
## et le dernier rang n'approchera pas davantage.
func _beside_arrived() -> bool:
	for v: Dictionary in Horde.grid_near(Net.server.pop._grille, "zombie", global_position, Horde.ECART):
		var autre: Node = Net.world.actor_node(int(v["id"]))
		if autre != null and autre != self and Horde.already_there(autre._search > 0.0, autre._goal, _goal, _sees):
			return true
	return false


## Un bruit l'attire même s'il ne voit personne. Chacun a son oreille.
func hear(pos: Vector3, radius: float) -> void:
	if kind != "zombie" or mode in ["dead", "down"] or _flat(pos - global_position).length() > radius * Horde.hearing_factor(_data):
		return
	# Tant qu'il voit ou entend sa proie, un bruit ne l'en détourne pas ; sinon il y va.
	if not _sees or not _target_alive():
		_goal = Vector3(pos.x, 0.0, pos.z)
		_window = -1
	_memory = maxf(_memory, MEMORY + radius * 0.3)
	_persist = PERSIST
	_alert = 1.0
	_search = 0.0


func _chase(delta: float) -> Vector3:
	mode = "chase"
	if _target_alive() and _memory > 0.0:
		var tpos := _target_pos()
		var to := _flat(tpos - global_position)
		if _reach(tpos, ATTACK_START):
			_face(to, delta)
			if _cooldown <= 0.0:
				_windup = ATTACK_WINDUP
				mode = "attack"
				Net.broadcast_actor_event(actor_id, "attaque")
			return Vector3.ZERO
	# La fenêtre derrière laquelle il a vu quelqu'un : il y va tout droit, et cogne.
	var but := _goal
	if _window >= 0:
		var w := Windows.get_window(_window)
		if w.is_empty() or Windows.passable(Windows.state(Net.windows, _window)):
			_window = -1    # elle a cédé : le chemin passe désormais par elle
		else:
			but = Windows.landing(w, Windows.side(w, global_position))
			if _flat(but - global_position).length() < 0.7:
				return _bash_window(_window, delta)
	var dir := _steer(but, delta, true)
	if dir == Vector3.ZERO:
		if _window >= 0:
			return Vector3.ZERO
		# Arrivé là où il a vu ou entendu quelque chose : s'il n'y a plus rien, il cherche sur place.
		if _flat(but - global_position).length() < 0.9 and _memory <= MEMORY - 1.0:
			_memory = 0.0
			_persist = 0.0
			_search = randf_range(8.0, 18.0)
			_wait = 0.0
		return Vector3.ZERO
	# Arrivé derrière les autres, qui occupent déjà l'endroit : pour lui aussi c'est là. Il ne
	# pousse pas sans fin pour atteindre un point que d'autres tiennent.
	if _window < 0 and not _sees and not _ecart.is_empty() and _memory <= MEMORY - 1.0 and (_touche_arrive or _flat(but - global_position).length() < CROWD_ARRIVAL):
		_memory = 0.0
		_persist = 0.0
		_search = randf_range(8.0, 18.0)
		_wait = 0.0
		return Vector3.ZERO
	# Une porte fermée sur son chemin : il cogne dessus jusqu'à ce qu'elle cède. À plusieurs,
	# ils poussent ensemble et elle cède bien plus vite.
	var devant := global_position + dir * 1.2
	var door: int = Net.server.door_between(global_position, devant)
	if door >= 0:
		_face(dir, delta)
		_bash -= delta
		if _bash <= 0.0:
			_bash = 1.3
			mode = "attack"
			Net.broadcast_actor_event(actor_id, "attaque")
			Net.server.bash_door(door, Horde.door_damage(DOOR_DAMAGE, _pressing()))
		return Vector3.ZERO
	# Un meuble poussé en travers : il pèse dessus jusqu'à le repousser, ou le briser.
	var meuble: int = Net.server.furniture_ahead(global_position, dir)
	if meuble >= 0:
		return _shove(meuble, dir, delta)
	# Une fenêtre sur son chemin : ouverte ou brisée, il l'enjambe ; sinon il cogne.
	var fenetre: int = Net.server.window_between(global_position, global_position + dir * 0.9)
	if fenetre >= 0:
		var w := Windows.get_window(fenetre)
		if Windows.passable(Windows.state(Net.windows, fenetre)):
			# Un meuble derrière la fenêtre : il ne peut pas prendre pied, il le repousse d'abord.
			var cale: int = Net.server.furniture_on(Windows.landing(w, -Windows.side(w, global_position)))
			if cale >= 0:
				return _shove(cale, -(w["n"] as Vector3) * Windows.side(w, global_position), delta)
			_start_climb(w)
			return Vector3.ZERO
		_window = fenetre
		return Vector3.ZERO
	_face(dir, delta)
	return dir * Population.zombie_speed(_data)


## Les morts ne se traversent pas : ceux qui le serrent de trop près le retiennent et le
## repoussent (Horde.press, Horde.jostle).
## Le calcul n'est refait que dix fois par seconde, sur les seuls voisins de sa case.
func _apart(delta: float) -> PackedVector3Array:
	_ecart_dans -= delta
	if _ecart_dans <= 0.0:
		_ecart_dans = Horde.ECART_CADENCE
		_ecart = PackedVector3Array()
		if separe:
			var voisins: Array = Horde.grid_near(Net.server.pop._grille, "zombie", global_position, Horde.ECART)
			if voisins.size() > 1:
				_ecart = Horde.press(_data, voisins)
	return _ecart


## Il pèse contre un meuble qui lui barre le passage. À plusieurs, ils le repoussent plus vite.
func _shove(key: int, dir: Vector3, delta: float) -> Vector3:
	_face(dir, delta)
	_bash -= delta
	if _bash <= 0.0:
		_bash = 1.3
		mode = "attack"
		Net.broadcast_actor_event(actor_id, "attaque")
		Net.server.shove_furniture(key, dir, _pressing())
		_path_goal = Vector3.INF
	return Vector3.ZERO


## Il cogne contre une fenêtre fermée ou barricadée, face à elle.
func _bash_window(id: int, delta: float) -> Vector3:
	var w := Windows.get_window(id)
	_face(-(w["n"] as Vector3) * Windows.side(w, global_position), delta)
	_bash -= delta
	if _bash <= 0.0:
		_bash = 1.3
		mode = "attack"
		Net.broadcast_actor_event(actor_id, "attaque")
		if Net.server.bash_window(id, Horde.door_damage(GLASS_DAMAGE, _pressing())):
			_window = -1
			_path_goal = Vector3.INF
	return Vector3.ZERO


## Combien de morts se pressent ici avec lui (lui compris).
func _pressing() -> int:
	var n := 0
	for other in Net.world.actor_nodes("zombie"):
		if other.mode in ["chase", "attack"] and _flat(other.global_position - global_position).length() < 2.6:
			n += 1
	return maxi(1, n)


## Il enjambe une fenêtre : lentement, sans rien pouvoir faire d'autre.
func _start_climb(w: Dictionary) -> void:
	_climb_time = CLIMB_SECONDS * (1.6 if Horde.crawls(_data) else 1.0)
	_climb = _climb_time
	_climb_from = global_position
	_climb_to = Windows.landing(w, -Windows.side(w, global_position))
	_climb_to.y = global_position.y
	collision_mask = 0
	mode = "climb"


func _climbing(delta: float) -> void:
	_climb -= delta
	var k := clampf(1.0 - _climb / _climb_time, 0.0, 1.0)
	var p := _climb_from.lerp(_climb_to, smoothstep(0.0, 1.0, k))
	p.y = _climb_from.y + sin(k * PI) * 0.75
	global_position = p
	velocity = Vector3.ZERO
	mode = "climb"
	if _climb <= 0.0:
		collision_mask = MASK
		mode = "chase"
		_path_goal = Vector3.INF
		_stuck = 0.0


## Arrivé au dernier endroit connu, il ne repart pas tout de suite : il tourne sur place, fait
## quelques pas, écoute. C'est là qu'il vaut mieux ne pas faire de bruit.
func _search_around(delta: float) -> Vector3:
	_search -= delta
	_target = 0
	_wait -= delta
	if _wait <= 0.0:
		_wait = randf_range(1.5, 3.5)
		var angle := randf() * TAU
		_search_goal = _goal + Vector3(cos(angle), 0, sin(angle)) * randf_range(0.8, 3.0)
	var dir := _steer(_search_goal, delta)
	if dir == Vector3.ZERO or Net.server.door_between(global_position, global_position + dir * 1.2) >= 0:
		mode = "idle"
		rotation.y += delta * 0.9
		return Vector3.ZERO
	mode = "walk"
	_face(dir, delta)
	return dir * minf(WANDER_SPEED, Population.zombie_speed(_data))


func _wander(delta: float) -> Vector3:
	_target = 0
	if mode == "walk":
		_walk_time += delta
		var dir := _steer(_goal, delta)
		if dir != Vector3.ZERO and _walk_time < 15.0 and Net.server.door_between(global_position, global_position + dir * 1.2) < 0:
			_face(dir, delta)
			return dir * minf(WANDER_SPEED, Population.zombie_speed(_data))
		_wait = randf_range(3.0, 9.0)
	mode = "idle"
	_wait -= delta
	if _wait <= 0.0:
		# Il traîne vers les siens, et le groupe dérive lentement (sim/horde.gd).
		var pop: RefCounted = Net.server.pop
		var voisins: Array = Horde.grid_near(pop._grille, "zombie", global_position, Horde.COHESION)
		var but: Vector3 = Horde.wander_goal(_data, voisins, int(Net.server.time / Clock.DAY), Net.server.rng)
		var pas := _flat(but - global_position).limit_length(9.0)
		_goal = Population._clamp_zone(global_position + pas)
		_walk_time = 0.0
		mode = "walk"
	return Vector3.ZERO


## Fin de l'armement : le coup part, et touche si la cible n'a pas reculé à temps.
func _strike() -> void:
	_cooldown = ATTACK_COOLDOWN
	mode = "chase"
	if not _target_alive():
		return
	var tpos := _target_pos()
	if _reach(tpos, ATTACK_REACH):
		if _target > 0 and Horde.grabs(_data, Net.server.rng) and Net.server.prises.grab(_target, actor_id):
			return
		Net.server.zombie_hits(_target, ATTACK_DAMAGE * (0.6 if Horde.crawls(_data) else 1.0), "", global_position, 0.35 if Horde.crawls(_data) else Horde.MORD_AU_VOL)


## Il reçoit un coup (appelé par l'hôte). "zone" : là où le coup porte (sim/horde.gd).
func hurt(damage: float, from: Vector3, stagger: float, by_peer: int, zone := "torse") -> void:
	if kind != "zombie" or mode == "dead":
		return
	_target = by_peer
	_goal = from
	_memory = MEMORY
	_persist = PERSIST
	_alert = 1.0
	var r: Dictionary = Net.server.pop.hit_zombie(actor_id, zone, damage)
	if r["mort"] or float(r["tombe"]) > 0.0:
		# Le coup qui l'abat : chacun verra le corps tomber dans ce sens.
		Net.broadcast_world_event("coup", global_position, {"a": actor_id, "de": from, "f": damage, "z": zone})
	if r["mort"]:
		mode = "dead"
		_corpse()
		_data["pos"] = Vector3(global_position.x, 0.0, global_position.z)
		Net.broadcast_actor_event(actor_id, "meurt")
		Net.server.zombie_killed(by_peer)
		return
	Net.broadcast_actor_event(actor_id, "touche")
	if float(r["tombe"]) > 0.0:
		# Jeté à terre : il se relèvera (ou rampera, si ses jambes ne le portent plus).
		_windup = 0.0
		_stagger = 0.0
		mode = "down"
		return
	if stagger > 0.0:
		_stagger = stagger * (1.5 if zone == "tete" else 1.0)
		_windup = 0.0
		mode = "stagger"
		_knock = _flat(global_position - from).normalized() * 2.0


## On le repousse à deux mains : il recule d'un bon pas, ou tombe à la renverse.
func pushed(de: Vector3, tombe: bool) -> void:
	_windup = 0.0
	if tombe:
		Net.broadcast_world_event("coup", global_position, {"a": actor_id, "de": de, "f": 12.0, "z": "torse"})
		Net.server.pop.knock_down(actor_id, Net.server.rng.randf_range(2.0, 3.5))
		_stagger = 0.0
		mode = "down"
		return
	_stagger = 0.75
	mode = "stagger"
	_knock = _flat(global_position - de).normalized() * Horde.POUSSE_RECUL


## Vrai s'il est à terre : sonné, ou rampant. Un coup ne l'atteint que porté vers le bas.
func is_lying() -> bool:
	return mode == "down" or Horde.crawls(_data)


func _target_alive() -> bool:
	if _target > 0:
		return Net.players.has(_target) and not Net.players[_target]["dead"] and Net.states.has(_target)
	if _target < 0:
		var id := -_target - 1
		return Net.actors.has(id) and Net.actors[id]["kind"] == "civil" and Net.actors[id]["mode"] != "dead"
	return false


func _target_pos() -> Vector3:
	if _target > 0:
		return Net.states[_target]["pos"]
	return Net.actors[-_target - 1]["pos"]


## Vrai si son coup peut partir : la cible est à portée et rien ne l'en sépare. Assise dans une
## voiture, c'est contre la carrosserie qu'il doit être : il s'en prend aux vitres, puis à ceux
## qui sont dedans (Vehicles.assailable et assault, chez l'hôte).
func _reach(tpos: Vector3, portee: float) -> bool:
	if _target > 0 and Net.server.seated(_target):
		return Net.server.car_assault(_target, global_position)
	return _flat(tpos - global_position).length() <= portee and _can_hit(tpos)


## Vrai si son coup peut atteindre la cible : rien entre eux, pas même une vitre entière.
func _can_hit(target_pos: Vector3) -> bool:
	return absf(target_pos.y - global_position.y) < 2.0 and Net.world.line_clear(global_position + _eye(), target_pos + CHEST, true)


# --- Habitant ---

## La population décide où il va et à quelle allure ; son corps s'y rend en contournant les murs.
func _civil(delta: float) -> Vector3:
	_door_check -= delta
	_cooldown = maxf(0.0, _cooldown - delta)
	if _stagger > 0.0:
		# Un coup reçu le pousse d'un pas.
		_stagger -= delta
		_windup = 0.0
		_knock = _knock.move_toward(Vector3.ZERO, 6.0 * delta)
		return _knock
	if mode != "flee":
		if _data.get("etat", "") == "agresse":
			return _bagarre(delta)
		if float(_data.get("parle", 0.0)) > 0.0 or float(_data.get("recule", 0.0)) > 0.0:
			return _ecoute(delta)
		if float(_data.get("cause", 0.0)) > 0.0 and Net.actors.has(_data.get("avec", -1)):
			mode = "idle"     # il discute : tourné vers l'autre
			_face(_flat((Net.actors[_data["avec"]]["pos"] as Vector3) - global_position), delta * 0.6)
			return Vector3.ZERO
	if mode in ["idle", "sleep", "hide", "sick", "sit", "terre", "oeuvre"] or (mode == "walk" and _data.has("cap") and _flat((_data["but"] as Vector3) - global_position).length() < 0.9):
		if _door_check <= 0.0:
			_door_check = 2.0
			_close_home_door()
		return _prend_place(delta)
	return _avance(_data["but"], delta)


## Devant son canapé, son évier, sa fenêtre : les derniers centimètres, puis il se tourne comme il faut.
func _prend_place(delta: float) -> Vector3:
	if not _data.has("cap") or mode in ["sleep", "hide", "sick", "terre"]:
		_place_t = 0.0
		return Vector3.ZERO
	if _data["cap"] != _place_cap:
		_place_cap = _data["cap"]
		_place_t = 0.0
	var reste := _flat((_data["but"] as Vector3) - global_position)
	if reste.length() > 0.1 and reste.length() < 0.9 and _place_t < 2.0:
		_place_t += delta
		mode = "walk"
		_face(reste, delta)
		return reste.normalized() * minf(0.8, reste.length() / delta)
	rotation.y = lerp_angle(rotation.y, float(_data["cap"]), minf(1.0, 6.0 * delta))
	# Il se tourne avant de s'asseoir.
	mode = str(_data.get("poste", {}).get("mode", "idle")) if absf(angle_difference(rotation.y, float(_data["cap"]))) < 0.4 else "idle"
	return Vector3.ZERO


## Il s'est arrêté pour quelqu'un : tourné vers lui, et s'écartant de son arme s'il la pointe.
func _ecoute(delta: float) -> Vector3:
	mode = "idle"
	var peer: int = Net.server.habitants._peer_of(_data.get("parle_a", ""))
	if peer == 0:
		return Vector3.ZERO
	var vers := _flat(Net.states[peer]["pos"] - global_position)
	_face(vers, delta * 0.6)
	if float(_data.get("recule", 0.0)) > 0.0 and vers.length() > 0.1:
		return -vers.normalized() * 0.9
	return Vector3.ZERO


## Il se bat contre un joueur, à coups de poing. Le bras s'arme d'abord : on a le temps de reculer.
func _bagarre(delta: float) -> Vector3:
	var peer: int = Net.server.habitants._peer_of(_data.get("proie", ""))
	if peer == 0:
		mode = "idle"
		_windup = 0.0
		return Vector3.ZERO
	var vers := _flat(Net.states[peer]["pos"] - global_position)
	if _windup > 0.0:
		mode = "idle"
		_face(vers, delta)
		_windup -= delta
		if _windup <= 0.0:
			Net.server.habitants.strike(_data, peer)
		return Vector3.ZERO
	if vers.length() <= Survivors.COUP_PORTEE * 0.85 and Net.world.line_clear(global_position + EYE, global_position + EYE + vers):
		mode = "idle"
		_face(vers, delta)
		if _cooldown <= 0.0:
			_cooldown = Survivors.COUP_DELAI
			_windup = Gens.ELAN
			Net.broadcast_actor_event(actor_id, "cogne")
		return Vector3.ZERO
	mode = "walk"
	return _avance(Net.states[peer]["pos"], delta)


## Un coup reçu : il est poussé, et le geste qu'il préparait est perdu.
func flinch(de: Vector3) -> void:
	_stagger = 0.35
	_windup = 0.0
	_cooldown = maxf(_cooldown, 0.5)
	_knock = _flat(global_position - de).normalized() * 1.8


func _avance(but: Vector3, delta: float) -> Vector3:
	var dir := _steer(but, delta)
	if dir == Vector3.ZERO:
		return Vector3.ZERO
	var door: int = Net.server.door_between(global_position, global_position + dir * 1.2)
	if door >= 0:
		if int(Net.doors[door]["planches"]) > 0:
			return Vector3.ZERO
		if Locks.locked(Net.doors[door]):
			# Fermée à clé : il a la clé de chez lui, et de l'intérieur un verrou se tourne. Un
			# pillard fait sauter la serrure. Devant celle des autres, il renonce.
			if door == int(_data.get("home", -1)) or Layout.inside(Layout.building(door), global_position, -0.2):
				Net.server.unlock_door(door)
			elif _data.get("etat", "") == "pille":
				Net.server.break_in(door)
			else:
				_data["but"] = global_position
				return Vector3.ZERO
		Net.server.set_door(door, true)
	_face(dir, delta)
	return dir * (Population.RUN if _data["allure"] == "course" else Population.WALK * Quotidien.pace(actor_id))


## Rentré chez lui pour la nuit ou pour se cacher, il ferme derrière lui.
func _close_home_door() -> void:
	var home := int(_data.get("home", -1))
	if home < 0 or home == Layout.PLAYER_HOME or not Net.doors.has(home) or not Net.doors[home]["open"]:
		return
	if mode in ["sleep", "hide", "sick", "terre"] and Layout.inside(Layout.building(home), global_position, -0.5) and not Net.server.habitants.welcoming(home):
		Net.server.set_door(home, false)


# --- Animal ---

func _pet(delta: float) -> Vector3:
	if mode != "follow":
		return Vector3.ZERO
	var but: Vector3 = _data["but"]
	var dir := _steer(but, delta)
	if dir == Vector3.ZERO:
		return Vector3.ZERO
	_face(dir, delta)
	return dir * (5.2 if _data["allure"] == "course" else 1.8)


# --- Déplacement ---

## Direction à suivre pour rejoindre un point en contournant les murs, ou zéro s'il est arrivé.
func _steer(goal: Vector3, delta: float, par_fenetres := false) -> Vector3:
	_repath -= delta
	if _path_goal == Vector3.INF or (_repath <= 0.0 and (_flat(goal - _path_goal).length() > 0.4 or _path.is_empty())):
		if _flat(goal - global_position).length() < 0.35:
			return Vector3.ZERO
		_path = Net.world.find_path(global_position, goal, par_fenetres)
		_path_index = 0
		_path_goal = goal
		_repath = 0.35
	while _path_index < _path.size() and _flat(_path[_path_index] - global_position).length() < 0.35:
		_path_index += 1
	if _path_index >= _path.size():
		_path = PackedVector3Array()
		if _flat(goal - global_position).length() < 0.6:
			return Vector3.ZERO
		_path_goal = Vector3.INF
		return Vector3.ZERO
	# Coincé contre quelque chose : on recalcule.
	if get_real_velocity().length() < 0.1:
		_stuck += delta
		if _stuck > 1.5:
			_stuck = 0.0
			_path_goal = Vector3.INF
	else:
		_stuck = 0.0
	# Hors des lieux habités, rien ne trace de chemin : on contourne les troncs à vue.
	return Forest.steer(global_position, _flat(_path[_path_index] - global_position).normalized())


func _face(dir: Vector3, delta: float) -> void:
	if dir.length_squared() < 0.0001:
		return
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), minf(1.0, 10.0 * delta))


func _flat(v: Vector3) -> Vector3:
	v.y = 0.0
	return v


# --- Tout le monde : affichage ---

func _process(delta: float) -> void:
	if not _host:
		mode = _data["mode"]
		var target: Vector3 = _data["pos"]
		if global_position.distance_to(target) > 5.0:
			global_position = target
		else:
			global_position = global_position.lerp(target, minf(1.0, 12.0 * delta))
		rotation.y = lerp_angle(rotation.y, _data["yaw"], minf(1.0, 12.0 * delta))
	if kind == "civil":
		_lie(mode == "dead" or mode == "sleep")
	elif kind == "zombie" and _perso != null:
		_posture()
	if _perso != null:
		if kind == "civil":
			_attitude(delta)
		if _host and mode != "dead" and global_position.distance_squared_to(_place_avant) < 1.0:
			# Entre deux pas de calcul, on le montre là où il passe (écrans de plus de 60 Hz).
			var f := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
			_perso.suivre(_place_avant.lerp(global_position, f), lerp_angle(_cap_avant, rotation.y, f))
		else:
			_perso.suivre(global_position, rotation.y)
		if _perso.assis > 0.0 and mode != "dead":
			# Les pieds touchent presque le siège : le corps, lui, s'est arrêté devant.
			_perso.suivre(global_position + global_transform.basis.z * RECUL_ASSIS * _perso.assis, rotation.y)
		elif _perso.couche and not _lit.is_empty():
			_perso.suivre(_lit["lit"]["place"], float(_lit["lit"]["cap"]))
		_bruit_de_pas()
	elif _animal != null:
		_animate_pet(delta)


var _place_cap := INF
var _place_t := 0.0     # temps passé à se mettre bien en place
var _oeuvre_t := 0.0    # avant son prochain geste
var _mains_t := 0.0     # temps qu'il garde encore les mains levées
var _regard_t := 0.0
const RECUL_ASSIS := 0.2
var _lit := {}           # le lit où il dort, ou {} : par terre
var _parle_t := 0.0      # il parle, ou écoute : il ne quitte pas l'autre des yeux
var _curieux := 0.0

## Ce que fait un habitant de sa tête et de ses bras : il regarde qui lui parle, jette un œil à
## qui passe, se tasse quand il a peur, lève les mains devant une arme.
func _attitude(delta: float) -> void:
	_mains_t = maxf(0.0, _mains_t - delta)
	_parle_t = maxf(0.0, _parle_t - delta)
	_perso.mains_levees = move_toward(_perso.mains_levees, 1.0 if _mains_t > 0.0 and mode != "dead" else 0.0, 4.0 * delta)
	_perso.accroupi = 1.0 if mode == "terre" else 0.0
	_perso.mains = "cuisses"
	_perso.assis = move_toward(_perso.assis, 1.0 if mode == "sit" else 0.0, 2.2 * delta)
	if mode == "oeuvre":
		_oeuvre_t -= delta
		if _oeuvre_t <= 0.0:
			_oeuvre_t = randf_range(2.5, 6.5)
			_perso.jouer(["bricole", "saisit"][randi() % 2])
	_regard_t -= delta
	_curieux -= delta
	if _regard_t > 0.0:
		return
	_regard_t = 0.1
	if mode in ["dead", "sleep", "flee", "terre"]:
		_perso.regarder_devant()
		return
	var qui := 0
	var au_plus := 6.0
	for peer in Net.states:
		if not Net.players.has(peer) or Net.players[peer]["dead"]:
			continue
		var d := global_position.distance_to(Net.states[peer]["pos"])
		if d < au_plus:
			au_plus = d
			qui = peer
	if qui == 0:
		_curieux = 3.0
		_perso.regarder_devant()
		return
	if _curieux < -6.0:
		_curieux = randf_range(1.5, 4.0)    # un coup d'œil, puis il retourne à ce qu'il faisait
	var vers := _flat(Net.states[qui]["pos"] - global_position)
	var devant := (-global_transform.basis.z).dot(vers.normalized()) > -0.2
	if devant and (_parle_t > 0.0 or _curieux > 0.0 or au_plus < 1.8):
		_perso.regarder((Net.states[qui]["pos"] as Vector3) + Vector3(0, 1.0 if Net.states[qui].get("crouch", false) else 1.55, 0))
	else:
		_perso.regarder_devant()


## Réaction visuelle et sonore à un événement annoncé par l'hôte.
func play_event(what: String) -> void:
	match what:
		"attaque":
			if _perso != null:
				# Le coup du personnage touche à 0,52 s : on part un peu plus loin pour tomber sur ATTACK_WINDUP.
				_perso.jouer("frappe", 0.52 - ATTACK_WINDUP)
			Net.world.sound("grogne_zombie", global_position)
		"parle":
			_parle_t = 6.0
			if _perso != null:
				_perso.jouer("parle")
		"cause":
			if _perso != null and mode == "idle":
				_perso.jouer("parle")
		"salue":
			_curieux = 2.5
			if _perso != null and mode in ["idle", "sit"]:
				_perso.jouer("salue")
		"cogne":
			if _perso != null:
				_perso.jouer("cogne")
		"mains":
			_mains_t = 4.5
			_parle_t = 4.5
		"touche", "blesse":
			if _perso != null:
				_perso.direction_coup = Vector3.ZERO
				_perso.jouer("encaisse")
			_impact(false)
		"meurt":
			if mode != "dead" or not coup.is_empty():
				_impact(true)
			mode = "dead"
			_corpse()
			if _perso != null and not _lying:
				_lying = true
				_tomber()
			Net.world.sound("chute", global_position)
		"rale":
			Net.world.sound("rale", global_position)
		"cri":
			Net.world.sound("cri", global_position)
		"toux":
			Net.world.sound("toux", global_position)
		"aboie":
			Net.world.sound("aboie", global_position)
		"grogne":
			Net.world.sound("grogne_chien", global_position)
		"miaule", "reclame":
			Net.world.sound("miaule" if kind == "chat" else "couine", global_position)


## Le coup s'entend, et celui qui l'a donné le sent (scripts/player.gd). "fatal" : il l'a abattu.
func _impact(fatal: bool) -> void:
	if fatal and (coup.is_empty() or Time.get_ticks_msec() - int(coup["t"]) > 1500):
		return    # mort d'autre chose que d'un coup
	Net.world.sound("coup", global_position + Vector3(0, 1.2, 0), 3.0 if fatal else 0.0)
	var moi := get_tree().get_first_node_in_group("local_player")
	if moi != null and moi.has_method("coup_porte"):
		moi.coup_porte(global_position, fatal)


var _pas_entendus := 0
var _place_avant := Vector3.ZERO    # où il était, et tourné vers où, au pas de calcul précédent
var _cap_avant := 0.0
var _leve := 0.0      # temps qu'il lui faut encore pour se remettre debout

## Ses pas, quand il est assez près pour qu'on les entende.
func _bruit_de_pas() -> void:
	if _perso.pas_faits == _pas_entendus:
		return
	_pas_entendus = _perso.pas_faits
	if not _lying:
		Net.world.footstep(global_position, -9.0 if kind == "zombie" else -12.0)


## Un mort à terre se voit : sonné, il gît ; rampant, il se traîne à plat ventre, la tête en avant.
func _posture() -> void:
	var rampe: bool = Horde.crawls(_data) if _host else bool(_data.get("rampe", false))
	if mode != "dead":
		var a_terre := mode == "down" or rampe
		if a_terre != _lying:
			_lying = a_terre
			_low(a_terre)
			if a_terre:
				_lie_pos = global_position
				_lie_yaw = rotation.y
				if rampe and mode != "down" and _perso.clips_actifs():
					pass    # il se met à ramper là où il est (plus bas)
				elif rampe and mode != "down":
					_perso.direction_coup = Vector3.ZERO
					_perso.jouer("chute")    # un rampant se couche d'un bloc : on le traîne dans cette pose
				else:
					_tomber()
			else:
				_debout()
				_perso.rampe = 0.0
				_perso.relever(global_position, rotation.y)
				_perso.jouer("leve")
				_leve = 0.9
	if _lying and rampe and mode != "dead" and mode != "down" and _perso.clips_actifs():
		if _perso.rampe <= 0.0:
			_debout()
			_perso.relever(global_position, rotation.y)
			_perso.rampe = 1.0
	elif _lying and rampe and mode != "dead" and mode != "down":
		if _chute != null:
			# Tombé pour de bon, il se met à ramper : on reprend la pose couchée qu'on sait traîner.
			_debout()
			_perso.relever(_lie_pos, _lie_yaw)
			_perso.coucher()
		# Le corps tombé à la renverse est retourné et traîné là où va le mort.
		var bascule := Transform3D(Basis(Vector3.RIGHT, PI), Vector3(0.0, 0.24, 0.9))
		var roulis := Basis(Vector3.FORWARD, sin(Time.get_ticks_msec() / 260.0 + float(actor_id)) * 0.1 * clampf(get_real_velocity().length() * 3.0, 0.0, 1.0))
		_perso.trainer(Transform3D(Basis(Vector3.UP, rotation.y) * roulis, global_position) * bascule * Transform3D(Basis(Vector3.UP, _lie_yaw), _lie_pos).affine_inverse())


## Un corps au sol : on l'enjambe, il n'arrête ni les pas ni les coups, mais le regard le
## trouve (couche des objets) : on peut le fouiller.
func _corpse() -> void:
	collision_layer = 2
	_low(true)


## À terre, il n'arrête plus personne à hauteur d'homme.
func _low(bas: bool) -> void:
	if _shape == null:
		return
	_shape.height = 0.7 if bas else 1.75
	_col.position.y = 0.35 if bas else 0.875


func _lie(couche: bool) -> void:
	if _perso == null or couche == _lying:
		return
	_lying = couche
	if couche:
		if mode == "dead" and _ne:
			_tomber()    # il vient de mourir sous nos yeux
		else:
			_lit = Quotidien.bed_at(global_position, actor_id) if mode == "sleep" else {}
			if mode == "sleep" and _perso.clips_actifs():
				_perso.couche = true
			else:
				_perso.coucher()
	else:
		_perso.couche = false
		_debout()
		_perso.relever(global_position, rotation.y)


## Le corps tombe pour de bon, dans le sens du coup qui l'a abattu (scripts/chute.gd). Si trop
## de corps tombent déjà, ou s'il est loin, il se couche comme avant, d'un bloc.
func _tomber() -> void:
	var dir := global_transform.basis.z    # à la renverse
	var degats := 10.0
	var zone := "torse"
	if not coup.is_empty() and Time.get_ticks_msec() - int(coup["t"]) < 1500:
		var d := _flat(global_position - (coup["de"] as Vector3))
		if d.length() > 0.05:
			dir = d.normalized()
		degats = float(coup["f"])
		zone = str(coup["z"])
	_chute = Chute.demarrer(_perso, Net.world, global_position, dir, degats, zone)
	if _chute == null:
		_perso.direction_coup = Vector3.ZERO
		_perso.jouer("chute")


## Avant de le relever : sa chute, s'il en a une, n'a plus lieu d'être.
func _debout() -> void:
	if _chute != null and is_instance_valid(_chute):
		_chute.arreter()
	_chute = null


## Où gît son corps tel qu'on le voit (son bassin), pour les tests : près de là où l'hôte l'a dit.
func corps_vu() -> Vector3:
	if _chute != null and is_instance_valid(_chute):
		return _chute.bassin()
	return global_position


func _build_body() -> void:
	var shape := CapsuleShape3D.new()
	var col := CollisionShape3D.new()
	if kind in ["chien", "chat"]:
		shape.radius = 0.2
		shape.height = 0.5
		col.position.y = 0.25
	else:
		shape.radius = 0.3
		shape.height = 1.75
		col.position.y = 0.875
	col.shape = shape
	add_child(col)
	_shape = shape
	_col = col
	if kind in ["chien", "chat"]:
		_build_pet()
		return
	_perso = Personnage.new()
	_perso.type = "zombie" if kind == "zombie" else "survivant"
	_perso.graine = actor_id + 1
	_perso.batte_visible = false
	_perso.avec_sac = kind != "civil"     # chez soi ou au coin de la rue, on n'a pas son barda sur le dos
	add_child(_perso)
	_perso.suivre(global_position, rotation.y)


# --- Corps d'un animal : quelques volumes, qui trottinent ---

var _pattes: Array[MeshInstance3D] = []
var _queue: MeshInstance3D
var _trot := 0.0
var _prev := Vector3.ZERO
var _os_animal: Skeleton3D      # l'animal souple (modèle libre), ou null : les pièces rigides

const OS_ANIMAL := PersoMaillage.OS_ANIMAL
const OS_TETE := 1
const OS_QUEUE := 6

func _build_pet() -> void:
	_animal = Node3D.new()
	add_child(_animal)
	var chien := kind == "chien"
	var robe := actor_id % ROBES.size()
	_prev = global_position
	# Le modèle souple : un maillage qui plie aux hanches, au cou et à la queue.
	var robe_c: Color = ROBES[robe]
	var cle := "souple:%s:%d" % [kind, robe]
	if not _pet_meshes.has(cle):
		_pet_meshes[cle] = PersoMaillage.maillage_anime("chien" if chien else "chat", OS_ANIMAL, {
			"poil": robe_c / 0.5, "poil_long": robe_c.lerp(Color(0.92, 0.9, 0.86), 0.8) / 0.62})
	var anime: Dictionary = _pet_meshes[cle]
	if not anime.is_empty():
		_os_animal = Skeleton3D.new()
		var pv: Array[Vector3] = anime["pivots"]
		for k in OS_ANIMAL.size():
			_os_animal.add_bone(OS_ANIMAL[k])
			_os_animal.set_bone_rest(k, Transform3D(Basis.IDENTITY, pv[k]))
			_os_animal.set_bone_pose_position(k, pv[k])
		_animal.add_child(_os_animal)
		var mi := MeshInstance3D.new()
		mi.mesh = anime["mesh"]
		(mi.mesh as ArrayMesh).custom_aabb = AABB(Vector3(-0.8, -0.3, -0.8), Vector3(1.6, 1.3, 1.6))   # les os bougent
		_os_animal.add_child(mi)
		mi.skin = _os_animal.create_skin_from_rest_transforms()
		mi.skeleton = NodePath("..")
		return
	var l := 0.7 if chien else 0.42
	var h := 0.5 if chien else 0.26
	var e := 0.24 if chien else 0.14
	var corps := MeshInstance3D.new()
	corps.mesh = _pet_mesh("corps", chien, robe)
	_animal.add_child(corps)
	for cote: float in [-1.0, 1.0]:
		for bout: float in [-1.0, 1.0]:
			# Chaque patte tourne autour de sa hanche.
			var patte := MeshInstance3D.new()
			patte.mesh = _pet_mesh("patte", chien, robe)
			patte.position = Vector3(cote * e * 0.3, h - e * 0.1, bout * l * 0.34 - l * 0.03)
			_animal.add_child(patte)
			_pattes.append(patte)
	_queue = MeshInstance3D.new()
	_queue.mesh = _pet_mesh("queue", chien, robe)
	_queue.position = Vector3(0, h + e * 0.22, l * 0.46)
	_animal.add_child(_queue)


const ROBES := [Color(0.45, 0.3, 0.18), Color(0.15, 0.13, 0.12), Color(0.75, 0.68, 0.55), Color(0.5, 0.5, 0.52)]
static var _pet_meshes: Dictionary = {}    # "piece:chien:robe" -> ArrayMesh, partagé par tous les animaux pareils

## Une pièce du corps d'un chien ou d'un chat ("corps", "patte", "queue") : des volumes ronds
## (tronc, poitrail, cou, tête, museau, oreilles en pointe), l'avant vers -z. Un seul maillage
## par pièce, par espèce et par robe ; la matière est celle des objets.
static func _pet_mesh(piece: String, chien: bool, robe: int) -> ArrayMesh:
	var cle := "%s:%s:%d" % [piece, chien, robe]
	if _pet_meshes.has(cle):
		return _pet_meshes[cle]
	# Le modèle fait avec Blender (modeles/anim_<espèce>_<pièce>.glb), pelage gris teint à la robe.
	var gris := 0.5
	var robe_c: Color = ROBES[robe]
	var fait_blender := PersoMaillage.maillage_rigide("%s_%s" % ["chien" if chien else "chat", piece], {
		"poil": robe_c / gris, "poil_long": robe_c.lightened(0.3) / 0.62})
	if fait_blender != null:
		_pet_meshes[cle] = fait_blender
		return fait_blender
	var k: Color = ROBES[robe]
	var clair := k.lightened(0.25)
	var noir := Color(0.06, 0.05, 0.05)
	var l := 0.7 if chien else 0.42
	var h := 0.5 if chien else 0.26
	var e := 0.24 if chien else 0.14
	var f := DecorObjets.Forme.new()
	match piece:
		"corps":
			f.s(Vector3(0, h - e * 0.08, l * 0.04), Vector3(e * 0.6, e * 0.58, l * 0.5), k, "mat", 9)
			f.s(Vector3(0, h - e * 0.04, -l * 0.25), Vector3(e * 0.64, e * 0.68, l * 0.27), k, "mat", 9)
			f.s(Vector3(0, h - e * 0.42, -l * 0.3), Vector3(e * 0.4, e * 0.32, l * 0.16), clair, "mat", 7)    # le poitrail
			# Le cou part vers l'avant plus que vers le haut ; la tête au bout.
			var nuque := Vector3(0, h + e * (0.62 if chien else 0.45), -l * (0.6 if chien else 0.56))
			f.c(Vector3(0, h + e * 0.05, -l * 0.36), nuque, e * 0.46, k, "mat", 8, e * 0.36)
			f.s(nuque + Vector3(0, e * 0.06, -e * 0.14), Vector3(e * 0.46, e * 0.43, e * 0.5), k, "mat", 8)
			# Le museau : long chez le chien, court chez le chat ; la truffe, les yeux.
			var nez := nuque + Vector3(0, -e * 0.1, -e * (1.1 if chien else 0.66))
			f.c(nuque + Vector3(0, -e * 0.04, -e * 0.4), nez, e * 0.27, clair if chien else k, "mat", 7, e * 0.16)
			f.s(nez + Vector3(0, e * 0.03, -e * 0.02), Vector3(e * 0.09, e * 0.08, e * 0.08), noir, "lisse", 5)
			for cote: float in [-1.0, 1.0]:
				f.s(nuque + Vector3(cote * e * 0.25, e * 0.18, -e * 0.5), Vector3(e * 0.06, e * 0.065, e * 0.05), noir if chien else Color(0.55, 0.6, 0.2), "lisse", 5)
				# L'oreille : une pointe, un peu couchée chez le chien.
				var pied := nuque + Vector3(cote * e * 0.28, e * 0.34, e * 0.04)
				f.c(pied, pied + Vector3(cote * e * (0.16 if chien else 0.06), e * (0.34 if chien else 0.46), e * 0.06), e * 0.18, k.darkened(0.15), "mat", 5, e * 0.02)
		"patte":
			var long := h - e * 0.1
			f.c(Vector3.ZERO, Vector3(0, -long * 0.55, e * 0.03), e * 0.25, k, "mat", 6, e * 0.16)
			f.c(Vector3(0, -long * 0.55, e * 0.03), Vector3(0, -long + e * 0.08, 0), e * 0.16, k, "mat", 6, e * 0.13)
			f.s(Vector3(0, -long + e * 0.09, -e * 0.07), Vector3(e * 0.17, e * 0.1, e * 0.24), clair, "mat", 6)
		"queue":
			if chien:
				f.fil([Vector3.ZERO, Vector3(0, e * 0.25, l * 0.16), Vector3(0, e * 0.7, l * 0.24), Vector3(0, e * 1.05, l * 0.24)], e * 0.09, k, "mat", 5)
			else:
				f.fil([Vector3.ZERO, Vector3(0, -e * 0.1, l * 0.25), Vector3(0, e * 0.2, l * 0.5), Vector3(0, e * 0.9, l * 0.6), Vector3(0, e * 1.3, l * 0.55)], e * 0.1, k, "mat", 5)
	var fait := f.maillage(Transform3D.IDENTITY)
	var mesh: ArrayMesh = fait[0]
	for i in (fait[1] as Array).size():
		mesh.surface_set_material(i, DecorObjets.matiere(fait[1][i]))
	_pet_meshes[cle] = mesh
	return mesh


func _animate_pet(delta: float) -> void:
	var v := _flat(global_position - _prev).length() / maxf(delta, 0.001)
	_prev = global_position
	_trot += v * delta * 9.0
	for i in _pattes.size():
		var signe := 1.0 if i % 3 == 0 else -1.0
		_pattes[i].rotation.x = sin(_trot) * 0.5 * signe * clampf(v, 0.0, 1.0)
	if _os_animal != null:
		# Assis : le corps bascule en arrière (plus bas), les pattes avant restent droites, les
		# pattes arrière se replient vers l'avant sous la croupe.
		var assis := clampf(_animal.rotation.x / 0.35, 0.0, 1.0)
		# Pattes en diagonale (avant gauche avec arrière droite), la tête qui suit le pas.
		for i in 4:
			var signe := 1.0 if i % 3 == 0 else -1.0
			var a := sin(_trot) * 0.45 * signe * clampf(v, 0.0, 1.0)
			a += (-0.35 if i % 2 == 0 else 0.71) * assis
			_os_animal.set_bone_pose_rotation(2 + i, Quaternion(Vector3.RIGHT, a))
		var hoche := sin(_trot * 2.0) * 0.05 * clampf(v, 0.0, 1.0)
		var baisse := -0.25 if mode == "hide" else 0.0
		_os_animal.set_bone_pose_rotation(OS_TETE, Quaternion(Vector3.RIGHT, baisse + hoche - 0.2 * assis))
	# Assis quand il attend, tapi quand il a peur.
	var cible := 0.0
	if mode == "hide":
		cible = -0.12
	elif _os_animal != null:
		cible = -0.035 * clampf(_animal.rotation.x / 0.35, 0.0, 1.0)
	_animal.position.y = lerpf(_animal.position.y, cible, minf(1.0, 6.0 * delta))
	_animal.rotation.x = lerpf(_animal.rotation.x, 0.35 if mode == "sit" and v < 0.1 else 0.0, minf(1.0, 6.0 * delta))
	var remue := sin(Time.get_ticks_msec() / 90.0) * (0.5 if mode != "hide" and kind == "chien" else 0.05)
	if _os_animal != null:
		_os_animal.set_bone_pose_rotation(OS_QUEUE, Quaternion(Vector3.UP, remue))
	else:
		_queue.rotation.y = remue
