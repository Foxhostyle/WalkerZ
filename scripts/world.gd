extends Node3D
## Le monde : le quartier (identique chez tous les joueurs), les objets posés,
## les joueurs et les zombies.

const Player := preload("res://scripts/player.gd")
const Zombie := preload("res://scripts/zombie.gd")
const Hud := preload("res://scripts/hud.gd")
const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")

var hud: CanvasLayer

var _decor: NavigationRegion3D
var _players: Dictionary = {}     # id réseau -> noeud joueur
var _zombies: Dictionary = {}     # id de zombie -> noeud zombie
var _item_nodes: Dictionary = {}  # id d'objet -> noeud


func _ready() -> void:
	Net.world = self
	_build_environment()
	_decor = NavigationRegion3D.new()
	_decor.name = "Decor"
	add_child(_decor)
	_build_block()
	if Net.server != null:
		_bake_navigation()

	hud = Hud.new()
	add_child(hud)

	for id in Net.world_items:
		_spawn_item(id)
	for id in Net.zombies:
		_spawn_zombie(id)

	Net.item_added.connect(_spawn_item)
	Net.item_removed.connect(_remove_item)
	Net.players_changed.connect(_sync_players)
	Net.player_attacked.connect(_on_player_attacked)
	Net.zombie_event.connect(_on_zombie_event)
	_sync_players()


func _exit_tree() -> void:
	if Net.world == self:
		Net.world = null


func _process(delta: float) -> void:
	for id in _players:
		if id != Net.my_id() and Net.states.has(id):
			_players[id].apply_state(Net.states[id], delta)


# --- Outils pour la logique de l'hôte ---

func zombie_nodes() -> Array:
	return _zombies.values()


## Vrai si rien du décor ne se trouve entre les deux points.
func line_clear(from: Vector3, to: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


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
			p.name = "Joueur%d" % id
			p.position = Layout.player_spawn(id)
			add_child(p)
			_players[id] = p
		var info: Dictionary = Net.players[id]
		_players[id].set_display_name(info["name"])
		_players[id].set_weapon(info["weapon"])
		_players[id].set_dead(info["dead"])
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

func _build_environment() -> void:
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	sun.shadow_enabled = true
	add_child(sun)


func _build_block() -> void:
	_box(Vector3(120, 1, 120), Vector3(0, -0.5, 0), Color(0.3, 0.36, 0.26))        # terrain
	_box(Vector3(60, 0.02, 6), Vector3(0, 0.01, 0), Color(0.15, 0.15, 0.16), false) # route
	_box(Vector3(4.2, 1.4, 1.8), Vector3(-6, 0.7, 1.6), Color(0.5, 0.1, 0.1))       # voitures
	_box(Vector3(4.2, 1.4, 1.8), Vector3(7, 0.7, -1.6), Color(0.2, 0.25, 0.4))
	for c in Layout.house_centers():
		_build_house(c)


## Une maison : quatre murs, une porte côté rue, une table et une étagère.
func _build_house(c: Vector3) -> void:
	var dir := Layout.street_dir(c)
	var wall_color := Color(0.78, 0.74, 0.66)
	var w := Layout.HOUSE_W
	var d := Layout.HOUSE_D
	var h := Layout.HOUSE_H
	var t := Layout.WALL
	var front_z := c.z + dir * d / 2.0
	var seg_w := (w - Layout.DOOR_W) / 2.0
	var seg_x := Layout.DOOR_W / 2.0 + seg_w / 2.0

	_box(Vector3(w, h, t), Vector3(c.x, h / 2.0, c.z - dir * d / 2.0), wall_color)
	_box(Vector3(t, h, d), Vector3(c.x - w / 2.0, h / 2.0, c.z), wall_color)
	_box(Vector3(t, h, d), Vector3(c.x + w / 2.0, h / 2.0, c.z), wall_color)
	_box(Vector3(seg_w, h, t), Vector3(c.x - seg_x, h / 2.0, front_z), wall_color)
	_box(Vector3(seg_w, h, t), Vector3(c.x + seg_x, h / 2.0, front_z), wall_color)
	_box(Vector3(Layout.DOOR_W, h - Layout.DOOR_H, t), Vector3(c.x, (h + Layout.DOOR_H) / 2.0, front_z), wall_color)
	_box(Vector3(w + 0.6, 0.2, d + 0.6), Vector3(c.x, h + 0.1, c.z), Color(0.35, 0.2, 0.18))
	_box(Vector3(w, 0.04, d), Vector3(c.x, 0.02, c.z), Color(0.45, 0.33, 0.22), false)

	var wood := Color(0.4, 0.27, 0.15)
	_box(Vector3(1.6, 0.8, 0.8), Layout.table_pos(c), wood)
	_box(Vector3(2.0, 1.8, 0.4), Layout.shelf_pos(c), wood)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(c.x, 2.6, c.z)
	lamp.omni_range = 7.0
	lamp.light_energy = 0.8
	add_child(lamp)


## Un bloc du décor. "solid" : on ne peut pas le traverser.
func _box(size: Vector3, pos: Vector3, color: Color, solid := true) -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = mat
	var visual := MeshInstance3D.new()
	visual.mesh = mesh
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(visual)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
	else:
		body.collision_layer = 0
	_decor.add_child(body)


## Calcule où un zombie peut marcher, à partir des murs et des meubles (hôte uniquement).
func _bake_navigation() -> void:
	var nav := NavigationMesh.new()
	nav.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	nav.geometry_collision_mask = 1
	nav.cell_size = 0.1
	nav.agent_radius = 0.3
	nav.agent_height = 1.75
	# Seulement le quartier, et sous le niveau des toits pour qu'ils ne comptent pas comme un sol.
	nav.filter_baking_aabb = AABB(Vector3(-34, -1, -18), Vector3(68, 3.4, 36))
	var source := NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(nav, source, _decor)
	NavigationServer3D.bake_from_source_geometry_data(nav, source)
	_decor.navigation_mesh = nav
