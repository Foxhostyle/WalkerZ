extends Node3D
## Le monde : le quartier (identique chez tous les joueurs), les objets posés,
## les joueurs et les zombies.

const Player := preload("res://scripts/player.gd")
const Zombie := preload("res://scripts/zombie.gd")
const Hud := preload("res://scripts/hud.gd")
const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Decor := preload("res://scripts/decor.gd")

var hud: CanvasLayer

var _decor: NavigationRegion3D
var _players: Dictionary = {}     # id réseau -> noeud joueur
var _zombies: Dictionary = {}     # id de zombie -> noeud zombie
var _item_nodes: Dictionary = {}  # id d'objet -> noeud
var _ouvrants: Node3D             # battants et planches : hors des trajets des zombies
var _feux: Dictionary = {}        # id de feu -> la zone qu'on vise
var _meubles: Dictionary = {}     # id de meuble à fouiller -> la zone qu'on vise
var _ouvertures: Dictionary = {}  # id d'ouverture -> {spec, plein, vise, repere, centre}

# Le monde est trop grand pour tout garder en mémoire : les bâtiments ne sont montés qu'autour
# des joueurs, dalle par dalle. L'hôte garde en plus le village, où vivent les zombies.
const PORTEE_CHARGE := 130.0      # on monte les dalles à moins de cette distance d'un joueur
const PORTEE_GARDE := 190.0       # on les démonte au-delà de celle-ci
var _batis: Dictionary = {}       # numéro de bâtiment -> [ses murs et meubles, ses ouvrants]
var _dalles: Dictionary = {}      # dalle chargée -> vrai
var _a_monter: Array[int] = []    # bâtiments qui attendent leur tour
var _chrono_dalles := 0.0
var _murs_ici: Node3D             # où va ce qu'on est en train de monter
var _ouvrants_ici: Node3D


func _ready() -> void:
	Net.world = self
	_build_environment()
	_decor = NavigationRegion3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	_ouvrants = Node3D.new()
	_ouvrants.name = "Ouvrants"
	add_child(_ouvrants)
	_build_block()
	# L'hôte calcule les trajets des zombies ; un robot de test, ceux de son personnage.
	if Net.server != null or Net.robot:
		_bake_navigation()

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
	_sync_players()


func _exit_tree() -> void:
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


func _garde_village() -> bool:
	return Net.server != null or Net.robot


## Monte les dalles qui entrent à portée d'un joueur, démonte celles qui en sortent.
## "tout_de_suite" : sans attendre (au lancement, ou quand un joueur est déjà sur place).
func _suivre_dalles(tout_de_suite := false) -> void:
	var foyers := _foyers()
	for dalle: Vector2i in Layout.dalles_baties():
		var d := 1e9
		for f in foyers:
			d = minf(d, Layout.distance_dalle(dalle, f))
		var village := _garde_village() and Layout.rect_dalle(dalle).intersects(Layout.ZONE)
		if _dalles.has(dalle):
			if d > PORTEE_GARDE and not village:
				_dalles.erase(dalle)
				for index: int in Layout.batiments_dalle(dalle):
					_demonter(index)
		elif d < PORTEE_CHARGE or village:
			_dalles[dalle] = true
			for index: int in Layout.batiments_dalle(dalle):
				if tout_de_suite or d < 45.0:
					_monter(index)
				elif not _a_monter.has(index):
					_a_monter.append(index)


func _monter(index: int) -> void:
	if _batis.has(index) or not _dalles.has(Layout.dalle_de(Layout.batiments()[index]["c"].x, Layout.batiments()[index]["c"].z)):
		return
	_murs_ici = Node3D.new()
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


func _on_zombie_event(zombie_id: int, kind: String) -> void:
	if _zombies.has(zombie_id):
		_zombies[zombie_id].play_event(kind)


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
	_box(Vector3(Layout.LONG * 2.0, 1, Layout.TERRAIN * 2.0), Vector3(0, -0.5, 0))  # terrain
	for epave: Array in Layout.EPAVES:
		var ou: Vector3 = epave[0]
		_box(Vector3(4.2, 1.4, 1.8), ou + Vector3(0, 0.7, 0))
	_suivre_dalles(true)
	for solide: Array in Decor.solides():                  # poteaux et troncs
		_box(solide[0], solide[1])


## Un bâtiment : ses murs percés de portes et de fenêtres, sa cloison, son plafond, ses meubles.
func _build_house(index: int) -> void:
	var b: Dictionary = Layout.batiments()[index]
	var h: float = b["h"]
	var c: Vector3 = b["c"]
	var ouvertures := Layout.ouvertures(index)
	for mur: String in Layout.murs(index):
		var repere := Layout.repere_mur(index, mur)
		var u := 0.0
		for o: Dictionary in ouvertures:
			if o["mur"] != mur:
				continue
			_pan(repere, u, o["u0"], 0.0, h)
			_pan(repere, o["u0"], o["u1"], 0.0, o["v0"])   # allège d'une fenêtre
			_pan(repere, o["u0"], o["u1"], o["v1"], h)     # linteau
			u = o["u1"]
			_build_opening(repere, o)
		_pan(repere, u, Layout.longueur_mur(index, mur), 0.0, h)
	_box_xf(Vector3(float(b["w"]) + 0.6, 0.2, float(b["d"]) + 0.6), Layout.repere_bat(index) * Transform3D(Basis.IDENTITY, Vector3(0, h + 0.1, 0)), _murs_ici)  # plafond
	if b["genre"] == "pavillon":
		_box_xf(Vector3(1.6, 0.8, 0.8), Transform3D(Basis.IDENTITY, Layout.table_pos(c)), _murs_ici)
		_box_xf(Vector3(2.0, 1.8, 0.4), Transform3D(Basis.IDENTITY, Layout.shelf_pos(c)), _murs_ici)
	for m: Dictionary in Layout.meubles(index):
		var taille: Vector3 = m["taille"]
		var xf: Transform3D = m["monde"] * Transform3D(Basis.IDENTITY, Vector3(0, taille.y / 2.0, 0))
		_box_xf(taille, xf, _murs_ici)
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


## Un pan de mur plein, dans le repère du mur (u le long, v vers le haut).
func _pan(repere: Transform3D, u0: float, u1: float, v0: float, v1: float) -> void:
	if u1 - u0 < 0.01 or v1 - v0 < 0.01:
		return
	_box_xf(Vector3(u1 - u0, v1 - v0, Layout.WALL), repere * Transform3D(Basis.IDENTITY, Vector3((u0 + u1) / 2.0, (v0 + v1) / 2.0, 0.0)), _murs_ici)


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


## Calcule où un zombie peut marcher, à partir des murs et des meubles (hôte uniquement).
func _bake_navigation() -> void:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	nav.cell_size = 0.1
	nav.agent_radius = 0.3
	nav.agent_height = 1.75
	# Seulement le village, et sous le niveau des toits pour qu'ils ne comptent pas comme un sol.
	var zone := Layout.ZONE
	nav.filter_baking_aabb = AABB(Vector3(zone.position.x, -1, zone.position.y), Vector3(zone.size.x, 3.4, zone.size.y))
	var debut := Time.get_ticks_msec()
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, source, _decor)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	_decor.navigation_mesh = nav
	print("Trajets des zombies calculés en %.1f s (%d polygones)." % [(Time.get_ticks_msec() - debut) / 1000.0, nav.get_polygon_count()])
