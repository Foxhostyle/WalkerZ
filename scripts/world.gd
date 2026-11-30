extends Node3D
## Le monde : un pâté de maisons construit par le code, les objets à ramasser et les joueurs.
## Tout est déterministe : chaque joueur construit exactement le même monde,
## puis retire les objets déjà pris d'après l'hôte.

const Player := preload("res://scripts/player.gd")
const Hud := preload("res://scripts/hud.gd")
const Items := preload("res://scripts/items.gd")

const HOUSE_W := 8.0
const HOUSE_D := 8.0
const HOUSE_H := 3.0
const WALL := 0.2
const DOOR_W := 1.2
const DOOR_H := 2.1

var _hud: CanvasLayer
var _players: Dictionary = {}    # id réseau -> noeud joueur
var _item_nodes: Dictionary = {} # id d'objet -> noeud
var _next_item_id := 0


func _ready() -> void:
	_build_environment()
	_build_block()

	_hud = Hud.new()
	add_child(_hud)

	Net.item_taken.connect(_on_item_taken)
	Net.names_changed.connect(_sync_players)
	_sync_players()


func _exit_tree() -> void:
	Net.item_defs.clear()


func _process(delta: float) -> void:
	for id in _players:
		if id != Net.my_id() and Net.states.has(id):
			_players[id].apply_state(Net.states[id], delta)


# --- Joueurs ---

func _sync_players() -> void:
	for id in Net.names:
		if not _players.has(id):
			var p: CharacterBody3D = Player.new()
			p.peer_id = id
			p.is_local = id == Net.my_id()
			p.hud = _hud
			p.name = "Joueur%d" % id
			p.position = Vector3(float(id % 5) * 1.5 - 3.0, 0.2, 0.0)
			add_child(p)
			_players[id] = p
		_players[id].set_display_name(str(Net.names[id]))
	for id in _players.keys():
		if not Net.names.has(id):
			_players[id].queue_free()
			_players.erase(id)


# --- Objets ---

func _add_item(type: String, pos: Vector3) -> void:
	var id := _next_item_id
	_next_item_id += 1
	Net.item_defs[id] = {"type": type, "pos": pos}
	if Net.taken.has(id):
		return
	var info: Dictionary = Items.TYPES[type]
	var body := _box(info["taille"], pos, info["couleur"])
	body.collision_layer = 2  # couche "objets" : visée par le regard, pas par les pieds
	body.collision_mask = 0
	body.set_meta("item_id", id)
	_item_nodes[id] = body


func _on_item_taken(item_id: int, _by_peer: int) -> void:
	if _item_nodes.has(item_id):
		_item_nodes[item_id].queue_free()
		_item_nodes.erase(item_id)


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

	var type_names: Array = Items.TYPES.keys()
	var index := 0
	for cz in [10.0, -10.0]:
		for cx in [-12.0, 0.0, 12.0]:
			_build_house(Vector3(cx, 0, cz), index, type_names)
			index += 1


## Une maison : quatre murs, une porte côté rue, une table, une étagère et quatre objets.
func _build_house(c: Vector3, index: int, type_names: Array) -> void:
	var dir := -signf(c.z)  # direction de la rue
	var wall_color := Color(0.78, 0.74, 0.66)
	var half_w := HOUSE_W / 2.0
	var half_d := HOUSE_D / 2.0
	var front_z := c.z + dir * half_d
	var seg_w := (HOUSE_W - DOOR_W) / 2.0
	var seg_x := DOOR_W / 2.0 + seg_w / 2.0

	_box(Vector3(HOUSE_W, HOUSE_H, WALL), Vector3(c.x, HOUSE_H / 2, c.z - dir * half_d), wall_color)
	_box(Vector3(WALL, HOUSE_H, HOUSE_D), Vector3(c.x - half_w, HOUSE_H / 2, c.z), wall_color)
	_box(Vector3(WALL, HOUSE_H, HOUSE_D), Vector3(c.x + half_w, HOUSE_H / 2, c.z), wall_color)
	_box(Vector3(seg_w, HOUSE_H, WALL), Vector3(c.x - seg_x, HOUSE_H / 2, front_z), wall_color)
	_box(Vector3(seg_w, HOUSE_H, WALL), Vector3(c.x + seg_x, HOUSE_H / 2, front_z), wall_color)
	_box(Vector3(DOOR_W, HOUSE_H - DOOR_H, WALL), Vector3(c.x, (HOUSE_H + DOOR_H) / 2, front_z), wall_color)
	_box(Vector3(HOUSE_W + 0.6, 0.2, HOUSE_D + 0.6), Vector3(c.x, HOUSE_H + 0.1, c.z), Color(0.35, 0.2, 0.18))
	_box(Vector3(HOUSE_W, 0.04, HOUSE_D), Vector3(c.x, 0.02, c.z), Color(0.45, 0.33, 0.22), false)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(c.x, 2.6, c.z)
	lamp.omni_range = 7.0
	lamp.light_energy = 0.8
	add_child(lamp)

	var wood := Color(0.4, 0.27, 0.15)
	var table := Vector3(c.x - 2.0, 0.4, c.z - dir * 2.0)
	var shelf := Vector3(c.x + 1.5, 0.9, c.z - dir * 3.6)
	_box(Vector3(1.6, 0.8, 0.8), table, wood)
	_box(Vector3(2.0, 1.8, 0.4), shelf, wood)

	var spots := [
		Vector3(table.x - 0.4, 0.8, table.z),
		Vector3(table.x + 0.4, 0.8, table.z),
		Vector3(shelf.x, 1.8, shelf.z),
		Vector3(c.x + 3.0, 0.0, c.z + dir * 2.5),
	]
	for slot in spots.size():
		var type: String = type_names[(index * 3 + slot * 5) % type_names.size()]
		var height: float = Items.TYPES[type]["taille"].y
		_add_item(type, spots[slot] + Vector3(0, height / 2.0, 0))


func _box(size: Vector3, pos: Vector3, color: Color, solid := true) -> StaticBody3D:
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
	add_child(body)
	return body
