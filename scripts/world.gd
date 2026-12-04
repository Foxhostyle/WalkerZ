extends Node3D
## Le monde : le quartier (identique chez tous les joueurs), les objets posés,
## les joueurs et les zombies.

const Player := preload("res://scripts/player.gd")
const Zombie := preload("res://scripts/zombie.gd")
const Hud := preload("res://scripts/hud.gd")
const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Decor := preload("res://scripts/decor.gd")
const Animal := preload("res://scripts/animal.gd")
const Pistes := preload("res://scripts/pistes.gd")

var hud: CanvasLayer

var _decor: Node3D
var _players: Dictionary = {}     # id réseau -> noeud joueur
var _zombies: Dictionary = {}     # id de zombie -> noeud zombie
var _animaux: Dictionary = {}     # id d'animal -> son corps visible
var pistes: Node3D                # les empreintes et le sang que le gibier laisse
var _item_nodes: Dictionary = {}  # id d'objet -> noeud
var _ouvrants: Node3D             # battants et planches : hors des trajets des zombies
var _feux: Dictionary = {}        # id de feu -> la zone qu'on vise
var _meubles: Dictionary = {}     # id de meuble à fouiller -> la zone qu'on vise
var _ouvertures: Dictionary = {}  # id d'ouverture -> {spec, plein, vise, repere, centre}

# Le monde est trop grand pour tout garder en mémoire : les bâtiments ne sont montés qu'autour
# des joueurs, dalle par dalle. L'hôte garde en plus le village, où vivent les zombies.
const PORTEE_CHARGE := 130.0      # on monte les dalles à moins de cette distance d'un joueur
const PORTEE_GARDE := 190.0       # on les démonte au-delà de celle-ci
const PORTEE_HOTE := 35.0         # l'hôte voit plus large : les zombies éveillés ont besoin de murs
var _troncs: Dictionary = {}      # dalle -> le corps qui porte les troncs de ses arbres (null : aucun)
var _trajets: Dictionary = {}     # dalle -> la région où les zombies trouvent leur chemin (null : en calcul)
var _calculs: Dictionary = {}     # dalle -> [numéro de tâche, la carte en cours de calcul]
var trajets_prets := 0            # nombre de dalles dont les trajets sont calculés
var _trajets_voulus: Array = []   # [distance, dalle] : celles qui attendent leur calcul, les plus proches d'abord
var _batis: Dictionary = {}       # numéro de bâtiment -> [ses murs et meubles, ses ouvrants]
var _dalles: Dictionary = {}      # dalle chargée -> vrai
var _a_monter: Array[int] = []    # bâtiments qui attendent leur tour
var _chrono_dalles := 0.0
var _murs_ici: Node3D             # où va ce qu'on est en train de monter
var _ouvrants_ici: Node3D


func _ready() -> void:
	Net.world = self
	_build_environment()
	_decor = Node3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	_ouvrants = Node3D.new()
	_ouvrants.name = "Ouvrants"
	add_child(_ouvrants)
	NavigationServer3D.map_set_edge_connection_margin(get_world_3d().navigation_map, 0.6)
	_build_block()

	hud = Hud.new()
	add_child(hud)

	for id in Net.world_items:
		_spawn_item(id)
	for id in Net.zombies:
		_spawn_zombie(id)

	Net.item_added.connect(_spawn_item)
	Net.item_removed.connect(_remove_item)
	Net.opening_changed.connect(_refresh_opening)
	Net.container_changed.connect(_refresh_container)
	Net.fire_changed.connect(_refresh_fire)
	for fire_id: int in Net.fires:
		_refresh_fire(fire_id)
	Net.players_changed.connect(_sync_players)
	Net.player_attacked.connect(_on_player_attacked)
	Net.zombie_event.connect(_on_zombie_event)
	Net.zombie_added.connect(_spawn_zombie)
	Net.zombie_removed.connect(_remove_zombie)
	pistes = Pistes.new()
	add_child(pistes)
	Net.animal_added.connect(_spawn_animal)
	Net.animal_removed.connect(_remove_animal)
	Net.animal_event.connect(func(id: int, kind: String) -> void:
		if _animaux.has(id):
			_animaux[id].evenement(kind))
	for id: int in Net.animals:
		_spawn_animal(id)
	_sync_players()


func _exit_tree() -> void:
	for dalle: Vector2i in _calculs:
		WorkerThreadPool.wait_for_task_completion(_calculs[dalle][0])
	_calculs.clear()
	if Net.world == self:
		Net.world = null
	for ev: String in Sons.BOUCLES:
		Sons.boucle(ev, 0.0)


func _process(delta: float) -> void:
	for id in _players:
		if id != Net.my_id() and Net.states.has(id):
			_players[id].apply_state(Net.states[id], delta)
	_chrono_dalles -= delta
	if _chrono_dalles <= 0.0:
		_chrono_dalles = 0.4
		_suivre_dalles()
	# Les trajets : on relève les calculs finis, et on lance les suivants, les plus proches d'abord.
	if not _calculs.is_empty() or not _trajets_voulus.is_empty():
		_relever_trajets()
		while not _trajets_voulus.is_empty() and _calculs.size() < maxi(1, OS.get_processor_count() - 2):
			var dalle: Vector2i = (_trajets_voulus.pop_front() as Array)[1]
			if not _trajets.has(dalle):
				_calculer_trajets(dalle, false)
	# Les bâtiments en attente : quelques-uns par image, pour ne pas faire sauter l'affichage.
	var debut := Time.get_ticks_usec()
	while not _a_monter.is_empty() and Time.get_ticks_usec() - debut < 1500:
		_monter(_a_monter.pop_front())


# --- Les dalles ---

## Là où il faut que le monde existe : autour de chaque joueur pour l'hôte (c'est lui qui juge
## les coups et les fouilles), autour de soi pour les autres.
func _foyers() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var moi := Net.my_id()
	if _players.has(moi):
		out.append((_players[moi] as Node3D).global_position)
	else:
		out.append(Layout.player_spawn(moi))
	if Net.server != null:
		for id: int in Net.states:
			if id != moi and Net.states[id].has("pos"):
				out.append(Net.states[id]["pos"])
	return out


## L'hôte calcule les trajets des zombies ; un robot de test, ceux de son personnage.
func _calcule_trajets() -> bool:
	return Net.server != null or Net.robot


## Monte les dalles qui entrent à portée d'un joueur, démonte celles qui en sortent.
## "tout_de_suite" : sans attendre (au lancement, ou quand un joueur est déjà sur place).
func _suivre_dalles(tout_de_suite := false) -> void:
	var foyers := _foyers()
	var plus := PORTEE_HOTE if Net.server != null else 0.0
	var voulus: Array = []
	# La carte compte des centaines de dalles : on ne regarde que celles d'alentour, et celles
	# qui sont montées (pour les démonter une fois loin).
	var a_voir := Layout.dalles_autour(foyers, PORTEE_GARDE + plus + 10.0)
	for dalle: Vector2i in _trajets:
		a_voir[dalle] = true
	for dalle: Vector2i in _dalles:
		a_voir[dalle] = true
	for dalle: Vector2i in a_voir:
		var d := 1e9
		for f in foyers:
			d = minf(d, Layout.distance_dalle(dalle, f))
		if _calcule_trajets():
			if _trajets.has(dalle):
				if d > PORTEE_GARDE + plus:
					_oublier_trajets(dalle)
			elif d < PORTEE_CHARGE + plus:
				if tout_de_suite and d < 45.0:
					_calculer_trajets(dalle, true)
				else:
					voulus.append([d, dalle])
		if Layout.batiments_dalle(dalle).is_empty():
			continue
		if _dalles.has(dalle):
			if d > PORTEE_GARDE + plus:
				_dalles.erase(dalle)
				for index: int in Layout.batiments_dalle(dalle):
					_demonter(index)
		elif d < PORTEE_CHARGE + plus:
			_dalles[dalle] = true
			for index: int in Layout.batiments_dalle(dalle):
				if tout_de_suite or d < 45.0:
					_monter(index)
				elif not _a_monter.has(index):
					_a_monter.append(index)
	voulus.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_trajets_voulus = voulus
	# Les troncs des bois et des haies : un seul corps par dalle.
	for dalle: Vector2i in _troncs.keys():
		var d := 1e9
		for f in foyers:
			d = minf(d, Layout.distance_dalle(dalle, f))
		if d > PORTEE_GARDE + plus:
			if _troncs[dalle] != null:
				(_troncs[dalle] as Node).queue_free()
			_troncs.erase(dalle)
	for dalle: Vector2i in a_voir:
		if _troncs.has(dalle):
			continue
		var d := 1e9
		for f in foyers:
			d = minf(d, Layout.distance_dalle(dalle, f))
		if d < PORTEE_CHARGE + plus:
			_troncs[dalle] = _monter_troncs(dalle)


## Les troncs d'une dalle (null si elle n'a pas d'arbre).
func _monter_troncs(dalle: Vector2i) -> StaticBody3D:
	var corps: StaticBody3D = null
	for arbre: Array in Layout.arbres_dalle(dalle):
		var tronc := Layout.tronc(arbre)
		if tronc.is_empty():
			continue
		if corps == null:
			corps = StaticBody3D.new()
			corps.name = "Troncs_%d_%d" % [dalle.x, dalle.y]
		var forme := BoxShape3D.new()
		forme.size = tronc[0]
		var col := CollisionShape3D.new()
		col.shape = forme
		col.position = tronc[1]
		corps.add_child(col)
	if corps != null:
		_decor.add_child(corps)
	return corps


# --- Les trajets des zombies, dalle par dalle ---

static var _fixes: Array = []


## Les volumes fixes hors des bâtiments : épaves, poteaux, troncs, mobilier de la place.
static func volumes_fixes() -> Array:
	if _fixes.is_empty():
		for epave: Array in Layout.epaves():
			_fixes.append(Layout.volume_epave(epave))
		for solide: Array in Decor.solides():
			_fixes.append([solide[0], Transform3D(Basis.IDENTITY, solide[1])])
	return _fixes


## (fil de travail) Calcule où l'on peut marcher dans une dalle. Le calcul déborde d'un mètre
## sur les voisines puis rogne ce mètre : ainsi deux dalles voisines se rejoignent bord à bord.
static func _tache_trajets(dalle: Vector2i, nav: NavigationMesh) -> void:
	var r := Layout.rect_dalle(dalle)
	var source := NavigationMeshSourceGeometryData3D.new()
	var large := r.grow(3.0)
	source.add_faces(PackedVector3Array([
		Vector3(large.position.x, 0, large.position.y), Vector3(large.end.x, 0, large.position.y), Vector3(large.end.x, 0, large.end.y),
		Vector3(large.position.x, 0, large.position.y), Vector3(large.end.x, 0, large.end.y), Vector3(large.position.x, 0, large.end.y)]), Transform3D.IDENTITY)
	var boites: Array = []
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			for index: int in Layout.batiments_dalle(dalle + Vector2i(dx, dz)):
				boites.append_array(volumes(index))
			for arbre: Array in Layout.arbres_dalle(dalle + Vector2i(dx, dz)):
				var tronc := Layout.tronc(arbre)
				if not tronc.is_empty():
					boites.append([tronc[0], Transform3D(Basis.IDENTITY, tronc[1])])
	boites.append_array(volumes_fixes())
	for boite: Array in boites:
		var t: Vector3 = boite[0]
		var xf: Transform3D = boite[1]
		if not large.grow(t.length()).has_point(Vector2(xf.origin.x, xf.origin.z)):
			continue
		var c: Array[Vector3] = []
		for i in 8:
			c.append(Vector3(t.x * (0.5 if i & 1 else -0.5), t.y * (0.5 if i & 2 else -0.5), t.z * (0.5 if i & 4 else -0.5)))
		var faces := PackedVector3Array()
		for q: Array in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]]:
			for k: int in [0, 1, 2, 0, 2, 3]:
				faces.append(c[q[k]])
		source.add_faces(faces, xf)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)


func _calculer_trajets(dalle: Vector2i, attendre: bool) -> void:
	var nav := NavigationMesh.new()
	nav.cell_size = 0.1
	nav.agent_radius = 0.3
	nav.agent_height = 1.75
	nav.border_size = 1.2
	var r := Layout.rect_dalle(dalle)
	# Sous le niveau des toits, pour qu'ils ne comptent pas comme un sol.
	nav.filter_baking_aabb = AABB(Vector3(r.position.x - 1.2, -1, r.position.y - 1.2), Vector3(r.size.x + 2.4, 3.4, r.size.y + 2.4))
	_trajets[dalle] = null
	_calculs[dalle] = [WorkerThreadPool.add_task(_tache_trajets.bind(dalle, nav)), nav]
	if attendre:
		_relever_trajets(dalle)


## Met en service les dalles dont le calcul est fini ("attendue" : sans attendre son tour).
func _relever_trajets(attendue := Vector2i(9999, 9999)) -> void:
	for dalle: Vector2i in _calculs.keys():
		var calcul: Array = _calculs[dalle]
		if dalle != attendue and not WorkerThreadPool.is_task_completed(calcul[0]):
			continue
		WorkerThreadPool.wait_for_task_completion(calcul[0])
		_calculs.erase(dalle)
		if not _trajets.has(dalle):
			continue   # on s'est éloigné entre-temps
		var region := NavigationRegion3D.new()
		region.name = "Trajets_%d_%d" % [dalle.x, dalle.y]
		region.navigation_mesh = calcul[1]
		add_child(region)
		_trajets[dalle] = region
		trajets_prets += 1


func _oublier_trajets(dalle: Vector2i) -> void:
	if _trajets[dalle] != null:
		(_trajets[dalle] as Node).queue_free()
		trajets_prets -= 1
	_trajets.erase(dalle)


## Vrai si les zombies savent déjà trouver leur chemin dans la dalle de ce point.
func trajets_ici(p: Vector3) -> bool:
	return _trajets.get(Layout.dalle_de(p.x, p.z)) != null


func _monter(index: int) -> void:
	if _batis.has(index) or not _dalles.has(Layout.dalle_de(Layout.batiments()[index]["c"].x, Layout.batiments()[index]["c"].z)):
		return
	# Tous les murs d'un bâtiment forment un seul corps : en ville, des centaines de bâtiments
	# sont montés à la fois, et un corps par pan de mur en ferait des dizaines de milliers.
	_murs_ici = StaticBody3D.new()
	_murs_ici.name = "Bati%d" % index
	_decor.add_child(_murs_ici)
	_ouvrants_ici = Node3D.new()
	_ouvrants_ici.name = "Bati%d" % index
	_ouvrants.add_child(_ouvrants_ici)
	_batis[index] = [_murs_ici, _ouvrants_ici]
	_build_house(index)


func _demonter(index: int) -> void:
	_a_monter.erase(index)
	if not _batis.has(index):
		return
	for noeud: Node in _batis[index]:
		noeud.queue_free()
	_batis.erase(index)
	for o: Dictionary in Layout.ouvertures(index):
		_ouvertures.erase(int(o["id"]))
	for m: Dictionary in Layout.meubles(index):
		_meubles.erase(int(m["id"]))


## Vrai si ce bâtiment est monté (ses murs arrêtent les pas et les regards).
func bati(index: int) -> bool:
	return _batis.has(index)


# --- Outils pour la logique de l'hôte ---

func zombie_nodes() -> Array:
	return _zombies.values()


## Là où ce zombie se rend, s'il a une idée en tête (sinon null).
func zombie_goal(id: int) -> Variant:
	return (_zombies[id] as Node).but() if _zombies.has(id) else null


## Vrai si rien du décor ne se trouve entre les deux points.
func line_clear(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Vrai si on peut tendre le bras jusque-là : rien du décor entre les deux, ou alors seulement
## ce qu'on vise (le meuble lui-même, la table sous l'objet), à "marge" près.
func reachable(from: Vector3, to: Vector3, marge: float) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return true
	var p: Vector3 = hit["position"]
	if Vector2(p.x - to.x, p.z - to.z).length() <= marge:
		return true
	# Ce qui gêne est peut-être simplement ce sur quoi la chose est posée (une table, une étagère).
	var dessous := PhysicsRayQueryParameters3D.create(to + Vector3(0, 0.05, 0), to - Vector3(0, 2.5, 0), 1)
	var support := get_world_3d().direct_space_state.intersect_ray(dessous)
	return not support.is_empty() and support["collider"] == hit["collider"]


## Le premier obstacle du décor entre deux points (sa position), ou null si la voie est libre.
func first_hit(from: Vector3, to: Vector3) -> Variant:
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))
	return null if hit.is_empty() else hit["position"]


## Vrai si ce lit existe et que le joueur est assez près pour s'y coucher.
func bed_near(lit_id: int, pos: Vector3) -> bool:
	if lit_id < 0:
		return false
	for m: Dictionary in Layout.meubles(lit_id / 20):
		if int(m["id"]) == lit_id and m["genre"] == "lit":
			var o: Vector3 = (m["monde"] as Transform3D).origin
			return Vector2(pos.x - o.x, pos.z - o.z).length() <= 3.5
	return false


## Où poser un objet près d'un joueur : devant un mur plutôt que derrière,
## et sur la surface qui se trouve en dessous (sol, table...).
func place_on_ground(feet: Vector3, offset: Vector3, half_height: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var chest := feet + Vector3(0, 1.0, 0)
	var spot := chest + offset
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, spot, 1))
	if not wall.is_empty():
		var wall_point: Vector3 = wall["position"]
		spot = wall_point - offset.normalized() * 0.25
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3(0, -3.0, 0), 1))
	var ground := feet.y
	if not below.is_empty():
		var ground_point: Vector3 = below["position"]
		ground = ground_point.y
	return Vector3(spot.x, ground + half_height, spot.z)


# --- Joueurs ---

func _sync_players() -> void:
	for id in Net.players:
		if not _players.has(id):
			var p: CharacterBody3D = Player.new()
			p.peer_id = id
			p.is_local = id == Net.my_id()
			p.hud = hud
			p.tenue = Net.players[id].get("tenue", {})
			p.name = "Joueur%d" % id
			p.position = Layout.player_spawn(id)
			add_child(p)
			_players[id] = p
		var info: Dictionary = Net.players[id]
		_players[id].set_display_name(info["name"])
		_players[id].set_weapon(info["weapon"])
		_players[id].set_dead(info["dead"])
		_players[id].set_torch(info.get("torch", false))
		_players[id].set_asleep(info.get("asleep", false))
	for id in _players.keys():
		if not Net.players.has(id):
			_players[id].queue_free()
			_players.erase(id)


func _on_player_attacked(peer: int) -> void:
	# Le joueur local a déjà joué son geste au moment du clic.
	if peer != Net.my_id() and _players.has(peer):
		_players[peer].play_attack()


# --- Zombies ---

func _spawn_zombie(id: int) -> void:
	if _zombies.has(id):
		return
	var z: CharacterBody3D = Zombie.new()
	z.zombie_id = id
	z.name = "Zombie%d" % id
	z.position = Net.zombies[id]["pos"]
	z.rotation.y = Net.zombies[id]["yaw"]
	add_child(z)
	_zombies[id] = z


func _remove_zombie(id: int) -> void:
	if _zombies.has(id):
		(_zombies[id] as Node).queue_free()
		_zombies.erase(id)


func _on_zombie_event(zombie_id: int, kind: String) -> void:
	if _zombies.has(zombie_id):
		_zombies[zombie_id].play_event(kind)


func _spawn_animal(id: int) -> void:
	if _animaux.has(id) or not Net.animals.has(id):
		return
	var a := Animal.new()
	a.animal_id = id
	a.espece = Net.animals[id]["espece"]
	a.position = Net.animals[id]["pos"]
	a.rotation.y = Net.animals[id]["yaw"]
	add_child(a)
	_animaux[id] = a


func _remove_animal(id: int) -> void:
	if _animaux.has(id):
		(_animaux[id] as Node).queue_free()
		_animaux.erase(id)


# --- Objets posés dans le monde ---

func _spawn_item(id: int) -> void:
	if _item_nodes.has(id) or not Net.world_items.has(id):
		return
	var def: Dictionary = Net.world_items[id]
	var info: Dictionary = Items.TYPES[def["type"]]
	var body := StaticBody3D.new()
	body.collision_layer = 2  # couche "objets" : visée par le regard, pas par les pieds
	body.collision_mask = 0
	body.position = def["pos"]
	body.set_meta("item_id", id)
	var visual := Items.make_mesh(def["type"])
	if info.has("allonge"):
		visual.rotation.x = PI / 2.0
	body.add_child(visual)
	var size: Vector3 = info["taille"]
	var shape := BoxShape3D.new()
	shape.size = size + Vector3(0.06, 0.06, 0.06)  # un peu plus large : plus facile à viser
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	_item_nodes[id] = body


func _remove_item(id: int) -> void:
	if _item_nodes.has(id):
		_item_nodes[id].queue_free()
		_item_nodes.erase(id)


# --- Décor ---

## Tout ce qui se voit (ciel, brume, sol, maisons, arbres, herbe) vient de scripts/decor.gd.
## Sans écran (tests, serveur), on s'en passe : la partie n'en dépend pas.
func _build_environment() -> void:
	if DisplayServer.get_name() == "headless":
		return
	add_child(Decor.new())


## Les volumes qu'on ne traverse pas. Ils sont invisibles : l'habillage les recouvre.
func _build_block() -> void:
	Layout.Relief.bruit(0.0, 0.0, 1.0)   # le relief est prêt avant que des fils de travail s'en servent
	_box(Vector3(Layout.LONG * 2.0, 1, Layout.TERRAIN * 2.0), Vector3(0, -0.5, 0))  # terrain
	for fixe: Array in volumes_fixes():                    # épaves, poteaux et troncs
		_box_xf(fixe[0], fixe[1], _decor)
	_suivre_dalles(true)


## Les volumes pleins d'un bâtiment : pans de mur autour des portes et des fenêtres, cloison,
## plafond, meubles. [[taille, repère du centre], ...]. Les mêmes servent aux pas et aux trajets.
static func volumes(index: int) -> Array:
	var b: Dictionary = Layout.batiments()[index]
	var h: float = b["h"]
	var c: Vector3 = b["c"]
	var out: Array = []
	var pan := func(repere: Transform3D, u0: float, u1: float, v0: float, v1: float) -> void:
		if u1 - u0 >= 0.01 and v1 - v0 >= 0.01:
			out.append([Vector3(u1 - u0, v1 - v0, Layout.WALL), repere * Transform3D(Basis.IDENTITY, Vector3((u0 + u1) / 2.0, (v0 + v1) / 2.0, 0.0))])
	var ouvertures := Layout.ouvertures(index)
	for mur: String in Layout.murs(index):
		var repere := Layout.repere_mur(index, mur)
		var u := 0.0
		for o: Dictionary in ouvertures:
			if o["mur"] != mur:
				continue
			pan.call(repere, u, o["u0"], 0.0, h)
			pan.call(repere, o["u0"], o["u1"], 0.0, o["v0"])   # allège d'une fenêtre
			pan.call(repere, o["u0"], o["u1"], o["v1"], h)     # linteau
			u = o["u1"]
		pan.call(repere, u, Layout.longueur_mur(index, mur), 0.0, h)
	out.append([Vector3(float(b["w"]) + 0.6, 0.2, float(b["d"]) + 0.6), Layout.repere_bat(index) * Transform3D(Basis.IDENTITY, Vector3(0, h + 0.1, 0))])  # plafond
	if b["genre"] == "pavillon":
		out.append([Vector3(1.6, 0.8, 0.8), Transform3D(Basis.IDENTITY, Layout.table_pos(c))])
		out.append([Vector3(2.0, 1.8, 0.4), Transform3D(Basis.IDENTITY, Layout.shelf_pos(c))])
	for m: Dictionary in Layout.meubles(index):
		var taille: Vector3 = m["taille"]
		out.append([taille, (m["monde"] as Transform3D) * Transform3D(Basis.IDENTITY, Vector3(0, taille.y / 2.0, 0))])
	return out


## Un bâtiment : ses murs, sa cloison, son plafond, ses meubles, et ce qu'on y vise.
func _build_house(index: int) -> void:
	for v: Array in volumes(index):
		var forme := BoxShape3D.new()
		forme.size = v[0]
		var pan := CollisionShape3D.new()
		pan.shape = forme
		pan.transform = v[1]
		_murs_ici.add_child(pan)
	for o: Dictionary in Layout.ouvertures(index):
		_build_opening(Layout.repere_mur(index, o["mur"]), o)
	for m: Dictionary in Layout.meubles(index):
		var taille: Vector3 = m["taille"]
		var xf: Transform3D = m["monde"] * Transform3D(Basis.IDENTITY, Vector3(0, taille.y / 2.0, 0))
		if m["genre"] == "lit":
			var couche := _box_xf(taille + Vector3(0.1, 0.4, 0.1), xf, _ouvrants_ici)
			couche.collision_layer = 2
			couche.set_meta("lit_id", int(m["id"]))
		if m["genre"] == "evier":
			var robinet := _box_xf(taille + Vector3(0.1, 0.3, 0.1), xf, _ouvrants_ici)
			robinet.collision_layer = 2
			robinet.set_meta("robinet_id", int(m["id"]))
		if m["butin"] != "":
			# La zone que le joueur vise pour fouiller le meuble.
			var vise := _box_xf(taille + Vector3(0.1, 0.0, 0.1), xf, _ouvrants_ici)
			vise.collision_layer = 2
			vise.set_meta("meuble_id", int(m["id"]))
			_meubles[int(m["id"])] = vise
			_refresh_container(int(m["id"]))


## Un feu de camp : la zone que le joueur vise pour y mettre une planche ou faire bouillir de l'eau.
func _refresh_fire(id: int) -> void:
	if _feux.has(id):
		(_feux[id] as Node).queue_free()
		_feux.erase(id)
	if not Net.fires.has(id):
		return
	var pos: Vector3 = Net.fires[id]["pos"]
	var vise := _box_xf(Vector3(0.9, 0.8, 0.9), Transform3D(Basis.IDENTITY, pos + Vector3(0, 0.4, 0)), _ouvrants)
	vise.collision_layer = 2
	vise.set_meta("feu_id", id)
	_feux[id] = vise


## Un meuble déjà fouillé ne se vise plus.
func _refresh_container(id: int) -> void:
	if _meubles.has(id):
		(_meubles[id] as StaticBody3D).collision_layer = 0 if Net.containers.get(id, false) else 2


## Ce qui bouge dans une ouverture : le battant d'une porte (il arrête le regard et le passage
## quand elle est fermée), les planches d'une fenêtre (elles arrêtent le regard), et la zone que
## le joueur vise pour agir dessus. Ces volumes ne comptent pas pour les trajets des zombies :
## ils passent par les portes, et butent sur celles qui sont fermées.
func _build_opening(repere: Transform3D, o: Dictionary) -> void:
	var id := int(o["id"])
	var largeur: float = o["u1"] - o["u0"]
	var hauteur: float = o["v1"] - o["v0"]
	var centre := Vector3((o["u0"] + o["u1"]) / 2.0, (o["v0"] + o["v1"]) / 2.0, 0.0)
	var plein := _box_xf(Vector3(largeur, hauteur, 0.08), repere * Transform3D(Basis.IDENTITY, centre), _ouvrants_ici)
	var vise := _box_xf(Vector3(largeur, hauteur, Layout.WALL + 0.24), repere * Transform3D(Basis.IDENTITY, centre), _ouvrants_ici)
	vise.collision_layer = 2
	vise.set_meta("ouverture_id", id)
	_ouvertures[id] = {"spec": o, "plein": plein, "vise": vise, "repere": repere, "centre": repere * centre}
	_refresh_opening(id)


func _refresh_opening(id: int) -> void:
	if not _ouvertures.has(id) or not Net.openings.has(id):
		return
	var o: Dictionary = _ouvertures[id]
	var state: Dictionary = Net.openings[id]
	var plein: StaticBody3D = o["plein"]
	var vise: StaticBody3D = o["vise"]
	var spec: Dictionary = o["spec"]
	if spec["type"] == "porte":
		var ouverte: bool = state["ouverte"]
		plein.collision_layer = 0 if ouverte else 1
		# Ouverte, on vise le battant rabattu à l'intérieur ; fermée, la porte elle-même.
		var repere: Transform3D = o["repere"]
		var haut := float(spec["v1"]) / 2.0
		if ouverte:
			vise.transform = repere * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(float(spec["u0"]) + 0.08, haut, -Layout.WALL / 2.0 - 0.6))
		else:
			vise.transform = repere * Transform3D(Basis.IDENTITY, Vector3((float(spec["u0"]) + float(spec["u1"])) / 2.0, haut, 0.0))
		vise.collision_layer = 0 if int(state["pv"]) <= 0 else 2
	else:
		plein.collision_layer = 1 if int(state["planches"]) > 0 else 0


## La description fixe d'une ouverture (mur, cotes), ou {}.
func opening_spec(id: int) -> Dictionary:
	if _ouvertures.has(id):
		return _ouvertures[id]["spec"]
	return {}


## Une porte fermée et encore debout à moins de "rayon" de ce point : son id, ou -1.
func closed_door_near(pos: Vector3, rayon: float) -> int:
	for id: int in _ouvertures:
		var o: Dictionary = _ouvertures[id]
		if o["spec"]["type"] != "porte" or not Net.openings.has(id):
			continue
		var state: Dictionary = Net.openings[id]
		if state["ouverte"] or int(state["pv"]) <= 0:
			continue
		var centre: Vector3 = o["centre"]
		if Vector2(pos.x - centre.x, pos.z - centre.z).length() <= rayon:
			return id
	return -1


## Un volume du décor qu'on ne traverse pas.
func _box(size: Vector3, pos: Vector3) -> void:
	_box_xf(size, Transform3D(Basis.IDENTITY, pos), _decor)


func _box_xf(size: Vector3, xf: Transform3D, parent: Node3D) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.transform = xf
	body.add_child(col)
	parent.add_child(body)
	return body
