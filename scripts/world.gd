extends Node3D
## Le monde : la vallée (identique chez tous les joueurs), les portes, les objets posés,
## les joueurs et les personnages (zombies, habitants, animaux).

const Player := preload("res://scripts/player.gd")
const Actor := preload("res://scripts/actor.gd")
const Bete := preload("res://scripts/bete.gd")
const Faune := preload("res://scripts/sim/faune.gd")
const Hud := preload("res://scripts/hud.gd")
const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Decor := preload("res://scripts/decor.gd")
const Temps := preload("res://scripts/sim/temps.gd")
const AutoritesView := preload("res://scripts/autorites_view.gd")
const DecorVille := preload("res://scripts/decor_ville.gd")
const Towns := preload("res://scripts/towns.gd")
const NavGrid := preload("res://scripts/sim/navgrid.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Geo := preload("res://scripts/vitrine/geo.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const ForestView := preload("res://scripts/forest_view.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const AutonomieView := preload("res://scripts/autonomie_view.gd")
const DecorObjets := preload("res://scripts/decor_objets.gd")
const DecorMeubles := preload("res://scripts/decor_meubles.gd")
const Eclairage := preload("res://scripts/eclairage.gd")
const Lights := preload("res://scripts/sim/lights.gd")
const Physique := preload("res://scripts/sim/physique.gd")
const MaisonJeu := preload("res://scripts/decor_maison.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")

const EMBODY_RANGE := 70.0    # hôte : un personnage prend corps à cette distance d'un joueur
const DISEMBODY_RANGE := 85.0 # … et le perd au-delà
const MAX_BODIES := 70
const BETE_RANGE := 70.0       # une bête sauvage ne se dessine que près d'un joueur
const MAX_BETES := 32          # … et pas plus de tant à la fois (elles ne comptent pas parmi les corps)
const ITEM_SIGHT := 300.0     # un objet posé se voit jusqu'à 300 fois sa plus grande dimension (60 m au moins)
const LAYER_DECOR := 1
const LAYER_OBJECTS := 2      # visé par le regard, pas par les pieds
const LAYER_ANIMALS := 16
const LAYER_GLASS := 32       # vitres et planches des fenêtres : arrêtent les corps et les coups, pas le regard

var hud: CanvasLayer
var decor: Node3D             # l'habillage (absent sans écran)
var eclairage: Node3D         # lampadaires et fenêtres éclairées

var _solid: Node3D
var _players: Dictionary = {}     # id réseau -> noeud joueur
var _actors: Dictionary = {}      # id de personnage -> noeud
var _item_nodes: Dictionary = {}  # id d'objet -> noeud
var _door_nodes: Dictionary = {}  # id de porte -> {pivot, leaf, shape, planks}
var _window_nodes: Dictionary = {} # id de fenêtre -> {body, vue (ce qui se voit, fait à la demande), etat}
var _furniture_nodes: Dictionary = {} # numéro de meuble -> son volume, pour ceux qui se poussent (sim/physique.gd)
var _car_nodes: Dictionary = {}   # numéro de voiture -> son volume, pour celles qui se conduisent (sim/vehicles.gd)
var _car_parked: Dictionary = {}  # hôte : numéro de voiture -> faux tant qu'elle roule (la grille de chemins l'oublie)
var _ruin_nodes: Dictionary = {}
var _grids: Array = []            # hôte : [{rect, grid}] par zone
var _sounds: Node
var _sync := 0.0
var _light := ""
var _rain: GPUParticles3D


func _ready() -> void:
	Net.world = self
	_solid = Node3D.new()
	_solid.name = "Solide"
	add_child(_solid)
	if ResourceLoader.exists("res://scripts/sounds.gd"):
		_sounds = (load("res://scripts/sounds.gd") as Script).new()
		add_child(_sounds)
	_build_environment()
	_build_collisions()
	_build_doors()
	_build_windows()
	if Net.server != null:
		_build_grids()

	hud = Hud.new()
	add_child(hud)

	for id in Net.world_items:
		_spawn_item(id)
	Net.item_added.connect(_spawn_item)
	Net.item_removed.connect(_remove_item)
	Net.players_changed.connect(_sync_players)
	Net.player_event.connect(_on_player_event)
	Net.actor_event.connect(_on_actor_event)
	Net.world_event.connect(_on_world_event)
	Net.door_changed.connect(_refresh_door)
	Net.window_changed.connect(_refresh_window)
	Net.lamps_changed.connect(_update_light)
	Net.furniture_changed.connect(_refresh_furniture)
	Net.car_changed.connect(_refresh_car)
	Net.item_moved.connect(_move_item)
	Net.ruins_changed.connect(_refresh_ruins)
	Net.clock_changed.connect(_on_clock)
	_sync_players()
	_sync_actors()
	_refresh_ruins()
	_on_clock()


func _exit_tree() -> void:
	if Net.world == self:
		Net.world = null


func _process(delta: float) -> void:
	for id in _players:
		if id != Net.my_id() and Net.states.has(id):
			_players[id].apply_state(Net.states[id], delta)
	# Chez ceux qui ont rejoint : les voitures suivent ce que l'hôte en dit.
	if Net.server == null:
		for key: int in Net.autos:
			var body: Node3D = _car_nodes.get(key)
			if body != null:
				var car: Dictionary = Net.autos[key]
				body.position = body.position.lerp(car["pos"], minf(1.0, 14.0 * delta))
				body.rotation.y = lerp_angle(body.rotation.y, float(car["yaw"]), minf(1.0, 14.0 * delta))
	_sync -= delta
	if _sync <= 0.0:
		_sync = 0.25
		_sync_actors()
		_update_light()
		_dress_windows()


# --- Outils pour la logique de l'hôte ---

## Les corps présents d'un certain genre ("zombie", "civil"…).
func actor_nodes(kind: String) -> Array:
	var out := []
	for id in _actors:
		if _actors[id].kind == kind:
			out.append(_actors[id])
	return out


func actor_node(id: int) -> Node:
	return _actors.get(id)


func player_node(id: int) -> Node:
	return _players.get(id)


## Vrai si rien du décor ne se trouve entre les deux points. Le regard traverse les vitres ;
## avec "vitres", elles comptent aussi (un coup ne passe pas une fenêtre fermée).
func line_clear(from: Vector3, to: Vector3, vitres := false) -> bool:
	var query := PhysicsRayQueryParameters3D.create(from, to, LAYER_DECOR | (LAYER_GLASS if vitres else 0))
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## Où poser un objet près d'un joueur : devant un mur plutôt que derrière,
## et sur la surface qui se trouve en dessous (sol, table...).
func place_on_ground(feet: Vector3, offset: Vector3, half_height: float) -> Vector3:
	var space := get_world_3d().direct_space_state
	var chest := feet + Vector3(0, 1.0, 0)
	var spot := chest + offset
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(chest, spot, LAYER_DECOR))
	if not wall.is_empty():
		var wall_point: Vector3 = wall["position"]
		spot = wall_point - offset.normalized() * 0.25
	var below := space.intersect_ray(PhysicsRayQueryParameters3D.create(spot, spot + Vector3(0, -3.0, 0), LAYER_DECOR))
	var ground := feet.y
	if not below.is_empty():
		var ground_point: Vector3 = below["position"]
		ground = ground_point.y
	return Vector3(spot.x, ground + half_height, spot.z)


## Trajet au sol entre deux points : par la grille de la zone s'ils sont dans la même,
## en ligne droite sinon (en rase campagne, rien ne gêne). "par_fenetres" : le trajet peut
## enjamber une fenêtre ouverte ou brisée (les morts ; les habitants passent par les portes).
func find_path(from: Vector3, to: Vector3, par_fenetres := false) -> PackedVector3Array:
	for z: Dictionary in _grids:
		var rect: Rect2 = z["rect"]
		if rect.has_point(Vector2(from.x, from.z)):
			if rect.has_point(Vector2(to.x, to.z)):
				var path: PackedVector3Array = z["grid"].path(from, to, par_fenetres)
				if not path.is_empty():
					return path
			break
	return PackedVector3Array([Vector3(to.x, 0.0, to.z)])


func sound(sound_name: String, pos: Variant = null, volume_db := 0.0) -> void:
	if _sounds != null:
		_sounds.play(sound_name, pos, volume_db)


## Un pas de quelqu'un d'autre, d'après le sol qu'il foule. Trop loin, il ne s'entend pas.
func footstep(pos: Vector3, volume_db: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if _sounds == null or cam == null or cam.global_position.distance_squared_to(pos) > 22.0 * 22.0:
		return
	_sounds.play_step(step_sound(pos), pos + Vector3(0, 0.1, 0), volume_db)


## Le bruit d'un pas à cet endroit : plancher, route, herbe, feuilles, eau.
static func step_sound(pos: Vector3) -> String:
	var sol: String = Forest.ground(pos)
	if sol == "eau":
		return "pas_eau"
	if sol == "feuilles":
		return "pas_feuilles"
	if not Layout.building_at(pos).is_empty():
		return "pas"
	return "pas_herbe" if absf(pos.z) > 3.2 else "pas_route"


func sound_loop(sound_name: String, on: bool, volume_db := 0.0) -> void:
	if _sounds != null:
		_sounds.loop(sound_name, on, volume_db)


# --- Joueurs ---

func _sync_players() -> void:
	for id in Net.players:
		if not _players.has(id):
			var p: CharacterBody3D = Player.new()
			p.peer_id = id
			p.is_local = id == Net.my_id()
			p.hud = hud
			p.name = "Joueur%d" % id
			p.position = Net.states[id]["pos"] if Net.states.has(id) else Layout.player_spawn(Net.spawn_rank(id))
			add_child(p)
			_players[id] = p
		var info: Dictionary = Net.players[id]
		_players[id].set_display_name(info["name"])
		_players[id].set_weapon(info["weapon"])
		_players[id].set_look(info.get("vu", {}))
		_players[id].set_dead(info["dead"])
	for id in _players.keys():
		if not Net.players.has(id):
			_players[id].queue_free()
			_players.erase(id)
	_sync_open()


# --- Meubles ouverts ---

var _open_nodes: Dictionary = {}   # numéro de meuble -> ce qui le montre ouvert (porte, tiroir, coffre)

## Un meuble qu'un joueur fouille se voit ouvert chez tous : une porte battante, un tiroir tiré,
## le coffre d'une voiture levé. Il se referme quand plus personne n'y a les mains.
func _sync_open() -> void:
	var voulus := {}
	for id in Net.players:
		var key := int((Net.players[id].get("vu", {}) as Dictionary).get("fouille", -1))
		if key >= 0 and not voulus.has(key):
			voulus[key] = Net.states[id]["pos"] if Net.states.has(id) else Vector3.INF
	for key: int in _open_nodes.keys():
		if not voulus.has(key):
			(_open_nodes[key] as Node3D).queue_free()
			_open_nodes.erase(key)
	for key: int in voulus:
		if _open_nodes.has(key):
			continue
		var m: Dictionary = Layout.store_at(key)
		if m.is_empty():
			continue
		var f: Dictionary = m["f"]
		if Net.meubles.has(key):
			f = Net.furniture_now(key)["f"]    # poussé : il s'ouvre là où il est
		elif Net.autos.has(key):
			f = Net.car_now(key)    # elle a roulé : son coffre est là où elle est
		var qui: Vector3 = voulus[key]
		var vue := Containers.open_view(m["genre"], f["size"], f["pos"], qui if qui != Vector3.INF else (f["pos"] as Vector3) + Vector3(0, 0, 1))
		var node := Node3D.new()
		node.name = "Ouvert%d" % key
		add_child(node)
		for piece: Dictionary in vue:
			var box := BoxMesh.new()
			box.size = piece["size"]
			box.material = _flat_mat(piece["couleur"], 0.0)
			var mi := MeshInstance3D.new()
			mi.mesh = box
			mi.transform = piece["xf"]
			node.add_child(mi)
		_open_nodes[key] = node


## Vrai si ce meuble est montré ouvert (pour les tests).
func is_shown_open(key: int) -> bool:
	return _open_nodes.has(key)


func _on_player_event(peer: int, what: String) -> void:
	if not _players.has(peer):
		return
	var p: Node3D = _players[peer]
	match what:
		"attaque":
			# Le joueur local a déjà joué son geste, et entendu son arme, au moment du clic.
			if peer != Net.my_id():
				p.play_attack()
				sound("frappe_air", p.global_position + Vector3(0, 1.3, 0))
		"lance":
			if peer != Net.my_id():
				p.play_geste("lance")
			sound("frappe_air", p.global_position)
		"pousse":
			if peer != Net.my_id():
				p.play_geste("pousse")
				sound("frappe_air", p.global_position + Vector3(0, 1.2, 0), -6.0)
		"ramasse", "boit", "mange", "recharge", "agit", "tire":
			# Le joueur local fait déjà ces gestes avec ses propres mains.
			if peer != Net.my_id():
				p.play_geste("boit" if what == "mange" else what)
		"toux":
			sound("toux", p.global_position)
		"vomit":
			sound("vomit", p.global_position)


# --- Personnages ---

## Donne un corps aux personnages proches, le retire à ceux qui s'éloignent ou disparaissent.
func _sync_actors() -> void:
	var host := Net.server != null
	var betes := 0
	for id in _actors.keys():
		var node: Node3D = _actors[id]
		var gone: bool = not Net.actors.has(id) or Net.actors[id]["kind"] != node.kind
		var sauvage := Faune.is_wild(node.kind)
		if not gone and (host or sauvage) and not _near_player(Net.actors[id]["pos"], BETE_RANGE + 10.0 if sauvage else DISEMBODY_RANGE):
			gone = true
		if gone:
			node.queue_free()
			_actors.erase(id)
		elif sauvage:
			betes += 1
	# Les bêtes : un simple habillage qui suit leur fiche, chez l'hôte comme chez les autres.
	for id in Net.actors:
		if betes >= MAX_BETES:
			break
		var a: Dictionary = Net.actors[id]
		if _actors.has(id) or not Faune.is_wild(a["kind"]) or a["mode"] == "dead" or not _near_player(a["pos"], BETE_RANGE):
			continue
		var bete: Node3D = Bete.new()
		bete.actor_id = id
		bete.name = "Bete%d" % id
		add_child(bete)
		_actors[id] = bete
		betes += 1
	if _actors.size() - betes >= MAX_BODIES:
		return
	for id in Net.actors:
		if _actors.has(id):
			continue
		var a: Dictionary = Net.actors[id]
		if Faune.is_wild(a["kind"]):
			continue
		if host and not _near_player(a["pos"], EMBODY_RANGE):
			continue
		var node: CharacterBody3D = Actor.new()
		node.actor_id = id
		node.name = "Perso%d" % id
		var pos: Vector3 = a["pos"]
		if host:
			pos = _free_spot(pos)
		node.position = Vector3(pos.x, 0.05, pos.z)
		node.rotation.y = a["yaw"]
		add_child(node)
		_actors[id] = node
		if _actors.size() - betes >= MAX_BODIES:
			break


func _near_player(pos: Vector3, rayon: float) -> bool:
	for id in Net.states:
		var p: Vector3 = Net.states[id]["pos"]
		if absf(p.x - pos.x) < rayon and absf(p.z - pos.z) < rayon:
			return true
	return false


## Un personnage sans corps a pu traverser un mur : on le remet là où l'on peut se tenir.
func _free_spot(pos: Vector3) -> Vector3:
	for z: Dictionary in _grids:
		if (z["rect"] as Rect2).has_point(Vector2(pos.x, pos.z)):
			return z["grid"].nearest_free(pos)
	return Forest.free_spot(pos)


func _on_actor_event(actor_id: int, what: String) -> void:
	if _actors.has(actor_id):
		_actors[actor_id].play_event(what)


# --- Objets posés dans le monde ---

func _spawn_item(id: int) -> void:
	if _item_nodes.has(id) or not Net.world_items.has(id):
		return
	var def: Dictionary = Net.world_items[id]
	var info: Dictionary = Items.TYPES[def["type"]]
	var body := StaticBody3D.new()
	# Un poêle, une pompe : scellés, on ne les traverse pas. Le reste se vise sans arrêter les pieds.
	body.collision_layer = LAYER_OBJECTS | (LAYER_DECOR if Provisions.SCELLES.has(def["type"]) else 0)
	body.collision_mask = 0
	body.position = def["pos"]
	body.set_meta("item_id", id)
	# Parcelle, groupe, pompe, poêle : dessinés d'après leur état ; le reste d'après son genre.
	var visual: MeshInstance3D = AutonomieView.build(def) if AutonomieView.has(def["type"]) else Items.make_mesh(def["type"])
	if info.has("allonge"):
		visual.rotation.x = PI / 2.0
	if not AutonomieView.has(def["type"]):
		# Un petit objet n'est plus dessiné quand il ne ferait plus que deux ou trois points à
		# l'écran : des centaines de boîtes et de bouteilles, derrière les murs de tout le
		# quartier, étaient dessinées une à une à chaque image.
		var taille: Vector3 = info["taille"]
		visual.visibility_range_end = clampf(maxf(taille.x, maxf(taille.y, taille.z)) * ITEM_SIGHT, 60.0, 250.0)
	body.add_child(visual)
	if def["type"] == "feu":
		var flamme := OmniLight3D.new()
		flamme.light_color = Color(1.0, 0.55, 0.2)
		flamme.light_energy = 3.0
		flamme.omni_range = 9.0
		flamme.position.y = 0.4
		body.add_child(flamme)
		(visual.mesh as PrimitiveMesh).material = _flat_mat(Color(1.0, 0.5, 0.1), 3.0)
	var size: Vector3 = info["taille"]
	var shape := BoxShape3D.new()
	shape.size = size + (Vector3.ZERO if Provisions.SCELLES.has(def["type"]) else Vector3(0.06, 0.06, 0.06))  # un peu plus large : plus facile à viser
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	_item_nodes[id] = body


func _remove_item(id: int) -> void:
	if _tombes.has(id):
		# Ramassé avant d'avoir touché le sol, ou pendant qu'il glissait à sa place : la glissade
		# s'arrête avec lui (sinon sa fin s'exécuterait sur un corps déjà libéré).
		var c: Dictionary = _tombes[id]
		if c.has("glisse") and (c["glisse"] as Tween).is_valid():
			(c["glisse"] as Tween).kill()
		(c["body"] as Node).queue_free()
		_tombes.erase(id)
	if _item_nodes.has(id):
		_item_nodes[id].queue_free()
		_item_nodes.erase(id)


# --- Événements du monde ---

func _on_world_event(what: String, pos: Vector3, _data: Dictionary) -> void:
	match what:
		"explosion":
			sound("explosion", pos, 12.0)
			var flash := OmniLight3D.new()
			flash.position = pos + Vector3(0, 4, 0)
			flash.light_color = Color(1.0, 0.7, 0.4)
			flash.light_energy = 60.0
			flash.omni_range = 80.0
			add_child(flash)
			var t := create_tween()
			t.tween_property(flash, "light_energy", 0.0, 1.6)
			t.tween_callback(flash.queue_free)
			hud.shake(pos)
		"avion":
			sound("avion", pos, 14.0)
		"tinte":
			sound("tinte", pos, 4.0)
		"vitre":
			sound("vitre", pos, 8.0)
			_shards(pos, Vector3.ZERO, 12)
		"cogne_vitre":
			sound("vitre_cogne", pos, 4.0)
		"fouille":
			# Une porte de placard, un tiroir : ça s'entend dans la pièce.
			sound("porte", pos, -9.0)
		"clou":
			sound("craft_frappe", pos + Vector3(0, 1.2, 0), 6.0)    # le marteau sur le clou
		"arrache":
			sound("craft_taille", pos + Vector3(0, 1.2, 0), 2.0)    # le clou qui grince en sortant
		"coup":
			# Le coup qui abat : le corps tombera dans ce sens (scripts/chute.gd).
			if _actors.has(int(_data["a"])):
				_actors[int(_data["a"])].coup = {"de": _data["de"], "f": float(_data["f"]), "z": str(_data["z"]), "t": Time.get_ticks_msec()}
		"blesse":
			# Un mort vient de toucher un joueur : lui sent d'où ça vient, les autres le voient encaisser.
			var qui: Node3D = _players.get(int(_data["peer"]))
			if qui != null:
				qui.blesse(pos)
		"force":
			sound("porte_casse" if _data.get("cede", false) else "craft_taille", pos + Vector3(0, 0.9, 0), 4.0)    # la tôle qui grince, puis la serrure
		"goutte":
			_goutte(pos)
		"alarme":
			sound("alarme", pos, 12.0)
		"tir":
			sound("tir", pos, 16.0)
			var eclair := OmniLight3D.new()
			eclair.position = pos
			eclair.light_color = Color(1.0, 0.85, 0.5)
			eclair.light_energy = 6.0
			eclair.omni_range = 9.0
			add_child(eclair)
			var te := create_tween()
			te.tween_property(eclair, "light_energy", 0.0, 0.08)
			te.tween_callback(eclair.queue_free)
			muzzle_flash(pos, 0.07)
		"clic", "serrure":
			sound("clic", pos, 0.0)
		"poignee":
			sound("porte_cogne", pos + Vector3(0, 1.0, 0), -8.0)    # la poignée qu'on secoue
		"portiere":
			sound("porte", pos, -3.0)
		"demarreur":
			sound("demarreur", pos, 4.0)
		"choc":
			sound("porte_casse" if _data.get("fort", false) else "chute", pos, 8.0)
		"racle":
			sound("craft_frotte", pos, 6.0)
		"cogne_meuble":
			sound("porte_cogne", pos, 4.0)
		"meuble_casse":
			sound("porte_casse", pos, 6.0)
		"lache":
			_drop_fall(int(_data["id"]), pos)
		"lance":
			if Net.server == null:
				launch(int(_data["n"]), str(_data["type"]), pos, _data["v"], false)
		"lance_fin":
			_end_throw(int(_data["n"]))
		"impact":
			sound("vitre" if _data.get("casse", false) else ("tinte" if _data.get("metal", false) else "chute"), pos, 6.0 if _data.get("casse", false) else 0.0)
			if _data.get("casse", false):
				_shards(pos, Vector3.UP * 1.5, 8)
		"fin":
			hud.show_ending(str(_data.get("texte", "")))


const GOUTTES := 160
var _gouttes: MultiMeshInstance3D
var _goutte_n := 0

## Le sang d'une bête blessée, par terre : de quoi la suivre. Les plus vieilles taches s'effacent.
func _goutte(pos: Vector3) -> void:
	if _gouttes == null:
		var disque := CylinderMesh.new()
		disque.top_radius = 0.07
		disque.bottom_radius = 0.07
		disque.height = 0.004
		disque.radial_segments = 9
		disque.rings = 0
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.17, 0.012, 0.01)
		m.roughness = 0.35
		disque.material = m
		_gouttes = MultiMeshInstance3D.new()
		_gouttes.multimesh = MultiMesh.new()
		_gouttes.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		_gouttes.multimesh.mesh = disque
		_gouttes.multimesh.instance_count = GOUTTES * 3
		_gouttes.multimesh.visible_instance_count = 0
		_gouttes.custom_aabb = AABB(Vector3(-Layout.WORLD_X, -1, -200), Vector3(Layout.WORLD_X * 2.0, 3, 400))
		add_child(_gouttes)
	for k in 3:
		var i := (_goutte_n * 3 + k) % (GOUTTES * 3)
		var t := randf_range(0.35, 1.1)
		_gouttes.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(t, 1.0, t * randf_range(0.6, 1.0))),
			Vector3(pos.x + randf_range(-0.2, 0.2), 0.03, pos.z + randf_range(-0.2, 0.2))))
	_goutte_n += 1
	_gouttes.multimesh.visible_instance_count = mini(_goutte_n, GOUTTES) * 3


func _on_clock() -> void:
	sound_loop("pluie", Net.meteo == "pluie", -8.0)
	if _rain != null:
		_rain.emitting = Net.meteo == "pluie"
	if decor != null:
		decor.set_power(Net.flags.get("courant", true))
	if Net.flags.get("autorites", false) and _autorites == null:
		_autorites = AutoritesView.new()
		add_child(_autorites)
	var ici: Vector3 = Net.states[Net.my_id()]["pos"] if Net.states.has(Net.my_id()) else Vector3.INF
	sound_loop("moteur", (float(Net.flags.get("generateur", 0.0)) > Net.time and _local_zone() == "station") or AutonomieView.motor_near(ici, Net.world_items) or _engine_near(ici), -6.0)
	# Dehors : le vent, plus fort sous le mauvais temps ; la nuit, ses insectes.
	var dedans := ici == Vector3.INF or not Layout.building_at(ici).is_empty()
	var souffle: float = {"clair": -26.0, "couvert": -21.0, "pluie": -17.0, "brouillard": -30.0}.get(Net.meteo, -24.0)
	sound_loop("vent", ici != Vector3.INF, souffle - (14.0 if dedans else 0.0))
	sound_loop("nuit", Clock.is_night(Net.time) and Net.meteo != "pluie" and not dedans, -10.0)
	_update_light()


func _local_zone() -> String:
	if not Net.states.has(Net.my_id()):
		return ""
	return Layout.zone_at(Net.states[Net.my_id()]["pos"]).get("id", "")


## La lumière suit l'heure : jour gris, crépuscule, nuit.
func _update_light() -> void:
	if _rain != null:
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			_rain.global_position = cam.global_position + Vector3(0, 9, 0)
	var h := Clock.hour(Net.time)
	if eclairage != null:
		eclairage.regler(h, Net.flags, Net.windows, Net.ruins, Net.lampes)
	if decor == null:
		return
	var voulu := "nuit"
	if h >= 6.5 and h < 18.5:
		voulu = "jour"
	elif (h >= 5.5 and h < 6.5) or (h >= 18.5 and h < 20.5):
		voulu = "crepuscule"
	decor.set_fog({"clair": 0.22, "couvert": 0.35, "pluie": 0.6, "brouillard": 1.3}.get(Net.meteo, 0.35))
	decor.set_moon(Lights.moonlight(Net.meteo, Temps.moon(Net.time)))
	if voulu != _light:
		_light = voulu
		decor.set_light(voulu)


# --- Décor ---

## Tout ce qui se voit du lotissement (ciel, brume, sol, maisons, arbres, herbe) vient de
## scripts/decor.gd ; le reste de la vallée est habillé ici, plus simplement.
## Sans écran (tests, serveur), on s'en passe : la partie n'en dépend pas.
func _build_environment() -> void:
	# Les lumières des rues et des maisons existent même sans écran : les tests les interrogent.
	eclairage = Eclairage.new()
	eclairage.name = "Eclairage"
	add_child(eclairage)
	if DisplayServer.get_name() == "headless":
		return
	decor = Decor.new()
	add_child(decor)
	_build_valley()
	_build_rain()


## Les volumes qu'on ne traverse pas. Ils sont invisibles : l'habillage les recouvre.
func _build_collisions() -> void:
	var lx := Layout.WORLD_X * 2.0 + 40.0
	# Le sol (creusé par la rivière), les troncs et les rochers viennent de la forêt.
	var foret := ForestView.new()
	foret.visuel = decor != null
	add_child(foret)
	_box(Vector3(lx, 6, 1), Vector3(0, 3, Forest.LIMIT_Z))    # limites de la vallée
	_box(Vector3(lx, 6, 1), Vector3(0, 3, -Forest.LIMIT_Z))
	_box(Vector3(1, 6, Forest.LIMIT_Z * 2.0 + 4.0), Vector3(Layout.WORLD_X + 15.0, 3, 0))
	_box(Vector3(1, 6, Forest.LIMIT_Z * 2.0 + 4.0), Vector3(-Layout.WORLD_X - 15.0, 3, 0))
	# Ce qui ne se vise ni ne se déplace (murs, clôtures, poteaux) tient en un seul corps par
	# bâtiment ou par centaine de mètres de rue, sans nœud par volume : il y en a des milliers.
	var rues := {}
	for s: Array in _loose_solids():
		var auto := _car_of(s)
		if auto >= 0 and Vehicles.drivable(Layout.vehicles()[auto]["type"]):
			_car_body(auto)    # elle se conduit : son volume est le sien, et la suit
			continue
		# Une voiture se fouille (coffre, boîte à gants) : on la vise comme un meuble.
		if auto >= 0:
			var volume := _box(s[0], s[1])
			volume.set_meta("furniture", Layout.vehicles()[auto]["type"])
			volume.set_meta("building", -1)
			volume.set_meta("store", auto)
			continue
		var troncon := floori((s[1] as Vector3).x / 100.0)
		if not rues.has(troncon):
			rues[troncon] = _fixed_body()
		_fixed_box(rues[troncon], s[0], s[1])
	for b: Dictionary in Layout.buildings():
		var meubles := Layout.furniture(b)
		var boites := Layout.building_boxes(b)
		var fenetres := Windows.of_building(int(b["id"]))
		var murs := _fixed_body()
		for i in boites.size() - meubles.size():
			# Les cinq premiers volumes sont les murs : on les perce là où il y a une fenêtre.
			if i < 5 and not fenetres.is_empty():
				for piece: Array in Windows.split_wall(boites[i][0], boites[i][1], fenetres):
					_fixed_box(murs, piece[0], piece[1])
			else:
				_fixed_box(murs, boites[i][0], boites[i][1])
		for i in meubles.size():
			var f: Dictionary = meubles[i]
			var body := _box(f["size"], f["pos"])
			body.set_meta("furniture", f["type"])
			body.set_meta("building", int(b["id"]))
			body.set_meta("meuble", i)    # son rang : c'est lui qu'on ouvre (Layout.store_key)
			if Physique.movable(f):
				# Il se pousse : son dessin est le sien, et suit son volume.
				var key := Layout.store_key(int(b["id"]), i)
				_furniture_nodes[key] = body
				if decor != null:
					_furniture_dress(key, b, f, body)
				if Net.meubles.has(key):
					_refresh_furniture(key, true)


## Le numéro de la voiture que ce volume du plan représente ([taille, centre]), ou -1.
func _car_of(s: Array) -> int:
	var taille: Vector3 = s[0]
	if not is_equal_approx(taille.y, 1.4) or not is_equal_approx(maxf(taille.x, taille.z), 4.2):
		return -1
	return Layout.vehicle_at(s[1])


## Voitures, poteaux et troncs du lotissement.
func _loose_solids() -> Array:
	var out := [
		[Vector3(4.2, 1.4, 1.8), Vector3(-6, 0.7, 1.6)],
		[Vector3(4.2, 1.4, 1.8), Vector3(7, 0.7, -1.6)],
	]
	out.append_array(Decor.solides())
	# Les rues des villes : clôtures, voitures, lampadaires, bancs… (scripts/towns.gd)
	for z: Dictionary in Layout.ZONES:
		out.append_array(Layout.street_solids(z["id"]))
	return out


## Un volume du décor qu'on ne traverse pas.
func _box(size: Vector3, pos: Vector3) -> StaticBody3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var col := CollisionShape3D.new()
	col.shape = shape
	var body := StaticBody3D.new()
	body.position = pos
	body.add_child(col)
	_solid.add_child(body)
	return body


## Un corps qui réunit des volumes fixes du décor (_fixed_box).
func _fixed_body() -> StaticBody3D:
	var body := StaticBody3D.new()
	_solid.add_child(body)
	return body


## Un volume de plus dans un corps fixe : une forme, sans nœud à elle.
func _fixed_box(body: StaticBody3D, size: Vector3, pos: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var proprio := body.create_shape_owner(body)
	body.shape_owner_set_transform(proprio, Transform3D(Basis.IDENTITY, pos))
	body.shape_owner_add_shape(proprio, shape)


## Hôte : une grille de déplacement par zone, calculée à partir des murs et des meubles.
func _build_grids() -> void:
	var portes := []
	for d: Dictionary in Layout.doors():
		portes.append(d["pos"])
	for z: Dictionary in Layout.zones():
		var rect: Rect2 = z["rect"]
		var solides := []
		var mobiles := []
		for s: Array in _loose_solids():
			if rect.has_point(Vector2((s[1] as Vector3).x, (s[1] as Vector3).z)):
				# Les voitures qui se conduisent sont déclarées à part, comme les meubles qu'on pousse.
				var auto := _car_of(s)
				if auto >= 0 and Vehicles.drivable(Layout.vehicles()[auto]["type"]):
					mobiles.append([auto, s[0], s[1]])
				else:
					solides.append(s)
		# Les poêles et les pompes, là où l'hôte les a posés : les chemins les contournent.
		for id in Net.world_items:
			var def: Dictionary = Net.world_items[id]
			var ip: Vector3 = def["pos"]
			if Provisions.SCELLES.has(def["type"]) and rect.has_point(Vector2(ip.x, ip.z)):
				solides.append([Items.TYPES[def["type"]]["taille"], ip])
		# Les meubles qui se poussent sont déclarés à part : la grille saura les déplacer.
		for b: Dictionary in Layout.buildings():
			if b["zone"] != z["id"]:
				continue
			var boites := Layout.building_boxes(b)
			var meubles := Layout.furniture(b)
			var premier := boites.size() - meubles.size()
			for i in boites.size():
				if i >= premier and Physique.movable(meubles[i - premier]):
					mobiles.append([Layout.store_key(int(b["id"]), i - premier), boites[i][0], boites[i][1]])
				else:
					solides.append(boites[i])
		var grid := NavGrid.new()
		grid.build(rect, solides, portes.filter(func(p: Vector3) -> bool: return rect.has_point(Vector2(p.x, p.z))), mobiles)
		# Les portes : fermées, elles coûtent aux morts d'autant plus qu'elles sont solides.
		for d: Dictionary in Layout.doors():
			var dp: Vector3 = d["pos"]
			if rect.has_point(Vector2(dp.x, dp.z)):
				grid.add_door(int(d["id"]), dp, Layout.DOOR_W)
				var etat: Dictionary = Net.doors.get(int(d["id"]), {})
				if not etat.is_empty():
					grid.set_door_cost(int(d["id"]), NavGrid.door_cost(etat["open"], float(etat["hp"]), int(etat["planches"])))
		# Les fenêtres : des murs pour la grille, sauf celles qu'on peut enjamber.
		for w: Dictionary in Windows.all():
			var wp: Vector3 = w["pos"]
			if rect.has_point(Vector2(wp.x, wp.z)):
				grid.add_window(int(w["id"]), wp, w["n"])
				grid.set_window_open(int(w["id"]), Windows.passable(Windows.state(Net.windows, int(w["id"]))))
		_grids.append({"rect": rect, "grid": grid})
	# Les meubles déjà poussés (partie reprise) : la grille les prend là où ils sont.
	for key: int in Net.meubles:
		_refresh_furniture(key, true)
	# Les voitures déjà déplacées aussi.
	for key: int in Net.autos:
		_refresh_car(key)


# --- Portes ---

func _build_doors() -> void:
	for d: Dictionary in Layout.doors():
		var id := int(d["id"])
		var pos: Vector3 = d["pos"]
		var pivot := Node3D.new()
		pivot.position = Vector3(pos.x - Layout.DOOR_W / 2.0, 0.0, pos.z)
		add_child(pivot)
		var leaf := StaticBody3D.new()
		leaf.position = Vector3(Layout.DOOR_W / 2.0, Layout.DOOR_H / 2.0, 0.0)
		leaf.set_meta("door_id", id)
		var shape := BoxShape3D.new()
		shape.size = Vector3(Layout.DOOR_W, Layout.DOOR_H, 0.1)
		var col := CollisionShape3D.new()
		col.shape = shape
		leaf.add_child(col)
		var mesh := MeshInstance3D.new()
		mesh.mesh = DecorObjets.porte(Layout.DOOR_W - 0.04, Layout.DOOR_H - 0.03)    # le même battant pour toutes
		leaf.add_child(mesh)
		pivot.add_child(leaf)
		var planks := Node3D.new()
		planks.position = Vector3(pos.x, 0.0, pos.z)
		add_child(planks)
		var posees := Node3D.new()
		posees.position = Vector3(pos.x, 0.0, pos.z)
		add_child(posees)
		_door_nodes[id] = {"pivot": pivot, "leaf": leaf, "planks": planks, "posees": posees, "dir": float(d["dir"]), "open": false}
		_refresh_door(id, true)


func _refresh_door(id: int, silent := false) -> void:
	if not _door_nodes.has(id) or not Net.doors.has(id):
		return
	var n: Dictionary = _door_nodes[id]
	var d: Dictionary = Net.doors[id]
	var leaf: StaticBody3D = n["leaf"]
	var pivot: Node3D = n["pivot"]
	var broken := float(d["hp"]) <= 0.0
	var open: bool = d["open"] or broken
	# Hôte : la grille de chemins apprend ce que la porte coûte désormais aux morts.
	for z: Dictionary in _grids:
		if z["grid"].has_door(id):
			z["grid"].set_door_cost(id, NavGrid.door_cost(d["open"], float(d["hp"]), int(d["planches"])))
	leaf.visible = not broken
	leaf.collision_layer = 0 if broken else (LAYER_OBJECTS if open else LAYER_DECOR | LAYER_OBJECTS)
	var angle := (1.75 * float(n["dir"])) if open else 0.0
	if silent:
		pivot.rotation.y = angle
	else:
		create_tween().tween_property(pivot, "rotation:y", angle, 0.25)
		if broken:
			sound("porte_casse", pivot.global_position, 6.0)
		elif open != n["open"]:
			sound("porte", pivot.global_position)
		elif bool(d.get("verrou", false)) != n.get("verrou", false):
			sound("clic", pivot.global_position + Vector3(0, 1.0, 0), -4.0)    # la clé tourne
		elif d.has("alarme") != n.get("alarme", false):
			pass    # l'alarme part ou se tait : elle s'entend d'elle-même
		else:
			sound("porte_cogne", pivot.global_position, 6.0)
	n["open"] = open
	n["verrou"] = bool(d.get("verrou", false))
	n["alarme"] = d.has("alarme")
	# Les planches clouées en travers.
	var planks: Node3D = n["planks"]
	var voulu := int(d["planches"])
	while planks.get_child_count() > voulu:
		var last := planks.get_child(planks.get_child_count() - 1)
		planks.remove_child(last)
		last.queue_free()
	while planks.get_child_count() < voulu:
		var k := planks.get_child_count()
		var mi := MeshInstance3D.new()
		mi.mesh = DecorObjets.planche(true)
		mi.scale.x = Layout.DOOR_W + 0.5
		mi.position = Vector3(0.0, 0.5 + 0.55 * k, -0.09 * float(n["dir"]))
		mi.rotation.z = [0.08, -0.06, 0.04][k % 3]
		planks.add_child(mi)
	# Celles qui ne sont que posées, debout contre le battant, en attendant les clous.
	var posees: Node3D = n["posees"]
	var appuyees := Windows.leaning(d)
	while posees.get_child_count() > appuyees:
		var last := posees.get_child(posees.get_child_count() - 1)
		posees.remove_child(last)
		last.queue_free()
	while posees.get_child_count() < appuyees:
		var k := posees.get_child_count()
		var mi := MeshInstance3D.new()
		mi.mesh = DecorObjets.planche(false)
		mi.scale.y = Layout.DOOR_W + 0.5
		mi.position = Vector3(-0.3 + 0.3 * k, (Layout.DOOR_W + 0.5) / 2.0 - 0.02, -0.2 * float(n["dir"]))
		mi.rotation.x = 0.14 * float(n["dir"])
		mi.rotation.z = [0.05, -0.04, 0.03][k % 3]
		posees.add_child(mi)


# --- Fenêtres ---

## Chaque fenêtre a un volume qu'on vise (E, F, un coup) et qui arrête ou non les corps et le
## regard selon son état. Ce qui se voit (vitre, éclats, planches, rideau) n'est fabriqué que
## pour celles qui ont changé, ou qui sont proches : il y en a près de neuf cents.
func _build_windows() -> void:
	for w: Dictionary in Windows.all():
		var id := int(w["id"])
		var n: Vector3 = w["n"]
		var pos: Vector3 = w["pos"]
		var body := StaticBody3D.new()
		body.position = Vector3(pos.x, float(w["y0"]) + float(w["h"]) / 2.0, pos.z)
		body.rotation.y = atan2(n.x, n.z)     # l'axe z du volume pointe vers le dehors
		body.set_meta("window_id", id)
		var shape := BoxShape3D.new()
		shape.size = Vector3(float(w["l"]), float(w["h"]), 0.1)
		var col := CollisionShape3D.new()
		col.shape = shape
		body.add_child(col)
		add_child(body)
		_window_nodes[id] = {"body": body, "vue": null}
		_refresh_window(id, true)


func _refresh_window(id: int, silent := false) -> void:
	if not _window_nodes.has(id):
		return
	var node: Dictionary = _window_nodes[id]
	var s := Windows.state(Net.windows, id)
	var body: StaticBody3D = node["body"]
	var couches := LAYER_OBJECTS
	if not Windows.passable(s):
		couches |= LAYER_GLASS
	if Windows.blocks_sight(s):
		couches |= LAYER_DECOR
	body.collision_layer = couches
	# Hôte : la grille de chemins apprend qu'on peut passer, ou qu'on ne peut plus.
	for z: Dictionary in _grids:
		if z["grid"].has_window(id):
			z["grid"].set_window_open(id, Windows.passable(s))
	if decor == null:
		return
	if node["vue"] == null and silent and not Net.windows.has(id) and not _near_player(body.position, 60.0):
		return    # intacte et loin : sa vitre sera posée quand un joueur approchera (_dress_windows)
	_window_visual(id, s)


## La vitre, les éclats, les planches et le rideau d'une fenêtre, d'après son état.
func _window_visual(id: int, s: Dictionary) -> void:
	var node: Dictionary = _window_nodes[id]
	var w := Windows.get_window(id)
	var l: float = w["l"]
	var h: float = w["h"]
	if node["vue"] != null:
		(node["vue"] as Node3D).queue_free()
	var vue := Node3D.new()
	(node["body"] as Node3D).add_child(vue)
	node["vue"] = vue
	match s["etat"]:
		"intacte":
			_window_part(vue, Vector3(l - 0.06, h - 0.06, 0.012), Vector3.ZERO, _glass_mat())
		"ouverte":
			# Le battant ouvert vers l'intérieur, contre le tableau.
			_window_part(vue, Vector3(0.012, h - 0.06, l * 0.48), Vector3(-l / 2.0 + 0.03, 0.0, -l * 0.26), _glass_mat())
			_window_part(vue, Vector3(0.012, h - 0.06, l * 0.48), Vector3(l / 2.0 - 0.03, 0.0, -l * 0.26), _glass_mat())
		"brisee":
			if s["eclats"]:
				# Des dents de verre restées dans le cadre.
				var rng := RandomNumberGenerator.new()
				rng.seed = id * 31 + 3
				for k in 9:
					var bas := k < 6
					var x := rng.randf_range(-l / 2.0 + 0.08, l / 2.0 - 0.08)
					var haut := rng.randf_range(0.08, 0.3)
					# Une pointe de verre, la base prise dans le cadre : celles du haut pendent.
					var dent := MeshInstance3D.new()
					dent.mesh = DecorObjets.dent()
					dent.material_override = _shard_mat()
					dent.scale = Vector3(rng.randf_range(0.1, 0.26) * (1.0 if k % 2 == 0 else -1.0), haut * 1.5, 1.0)
					dent.position = Vector3(x, (-h / 2.0 + 0.03) if bas else (h / 2.0 - 0.03), 0.0)
					dent.rotation.z = rng.randf_range(-0.25, 0.25) + (0.0 if bas else PI)
					vue.add_child(dent)
	# Les planches clouées en travers, côté intérieur.
	for k in int(s["planches"]):
		var planche := _window_plank(vue, true, l + 0.5, Vector3(0.0, -h / 2.0 + h * (float(k) + 0.5) / 3.0, -0.13 - 0.01 * float(k % 2)))
		planche.rotation.z = [0.07, -0.05, 0.04][k % 3]
	# Celles qui ne sont que posées : debout sur l'appui, penchées contre le cadre.
	for k in Windows.leaning(s):
		var posee := _window_plank(vue, false, l + 0.5, Vector3(-l / 4.0 + l / 4.0 * float(k), (l + 0.5 - h) / 2.0, -0.2 - 0.02 * float(k)))
		posee.rotation.x = -0.1
		posee.rotation.z = [0.2, -0.15, 0.1][k % 3]
	if s["rideau"]:
		var rideau := MeshInstance3D.new()
		rideau.mesh = DecorObjets.rideau()
		rideau.scale = Vector3(l + 0.2, h + 0.2, 1.0)
		rideau.position = Vector3(0.0, 0.0, -0.17)
		vue.add_child(rideau)


func _window_part(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var box := BoxMesh.new()
	box.size = size
	box.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.position = pos
	parent.add_child(mi)
	return mi


## Une planche clouée en travers (couchée) ou simplement posée (debout) : le même maillage
## pour toutes, étiré à la longueur.
func _window_plank(parent: Node3D, clouee: bool, longueur: float, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = DecorObjets.planche(clouee)
	if clouee:
		mi.scale.x = longueur
	else:
		mi.scale.y = longueur
	mi.position = pos
	parent.add_child(mi)
	return mi


var _verre: StandardMaterial3D
var _eclat: StandardMaterial3D

## Les dents de verre d'une vitre brisée : presque incolores. Sous la lumière chaude d'une
## pièce, un verre laiteux virait à l'orangé ; celui-ci est plus froid et plus transparent,
## et se voit surtout par ses reflets.
func _shard_mat() -> StandardMaterial3D:
	if _eclat == null:
		_eclat = StandardMaterial3D.new()
		_eclat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_eclat.albedo_color = Color(0.45, 0.7, 0.78, 0.34)
		_eclat.roughness = 0.06
		_eclat.metallic_specular = 0.9
		_eclat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _eclat


func _glass_mat() -> StandardMaterial3D:
	if _verre == null:
		_verre = StandardMaterial3D.new()
		_verre.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_verre.albedo_color = Color(0.55, 0.65, 0.7, 0.22)
		_verre.roughness = 0.08
		_verre.metallic_specular = 0.9
		_verre.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _verre


## Pose la vitre des fenêtres dont un joueur s'approche (quatre fois par seconde, peu à la fois).
func _dress_windows() -> void:
	if decor == null or not Net.states.has(Net.my_id()):
		return
	var ici: Vector3 = Net.states[Net.my_id()]["pos"]
	for w: Dictionary in Windows.near(ici, 60.0):
		var node: Dictionary = _window_nodes.get(int(w["id"]), {})
		if not node.is_empty() and node["vue"] == null:
			_window_visual(int(w["id"]), Windows.state(Net.windows, int(w["id"])))


# --- Ruines ---

## Un bâtiment touché par une bombe : gravats, murs noircis, plus de toit qui protège.
func _refresh_ruins() -> void:
	if decor == null:
		return
	for id in Net.ruins:
		if _ruin_nodes.has(id):
			continue
		var b := Layout.building(int(id))
		if b.is_empty():
			continue
		var c: Vector3 = b["c"]
		var g := Geo.new(900 + int(id))
		var rng := RandomNumberGenerator.new()
		rng.seed = int(id) * 13 + 5
		for k in 26:
			var s := Vector3(rng.randf_range(0.3, 1.6), rng.randf_range(0.2, 0.9), rng.randf_range(0.3, 1.4))
			var p := Vector3(c.x + rng.randf_range(-0.6, 0.6) * float(b["w"]), s.y * 0.4, c.z + rng.randf_range(-0.6, 0.6) * float(b["d"]))
			g.boite(s, Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6)), p), "beton", Color(0.5, 0.48, 0.45))
		# Un voile de suie sur les murs.
		# En ville, le voile monte jusqu'au faîte : étages et toit compris.
		var haut: float = float(b["h"]) + 0.6
		if b.has("plan"):
			var plan: Dictionary = Towns.PLANS[b["plan"]]
			haut += DecorVille.ETAGE * float(plan.get("etages", 0))
			if plan.get("toit", "plat") != "plat":
				haut += minf(float(b["w"]), float(b["d"])) * 0.27 + 0.2
		g.boite(Vector3(float(b["w"]) + 0.7, haut, float(b["d"]) + 0.7), Transform3D(Basis.IDENTITY, Vector3(c.x, haut / 2.0 - 0.3, c.z)), "beton", Color(0.12, 0.11, 0.1), 0.2)
		_ruin_nodes[id] = g.poser(self, "Ruine%d" % int(id))


# --- Le reste de la vallée (vue simple) ---

func _build_valley() -> void:
	var g := Geo.new(77)
	var teintes := {"maison": Color(0.85, 0.82, 0.75), "magasin": Color(0.8, 0.7, 0.5), "hopital": Color(0.92, 0.94, 0.95),
		"usine": Color(0.55, 0.58, 0.6), "universite": Color(0.75, 0.6, 0.5), "caserne": Color(0.5, 0.55, 0.45), "station": Color(0.6, 0.68, 0.72)}
	# Sol et route au-delà du lotissement.
	var lx := Layout.WORLD_X + 80.0
	for cote: float in [-1.0, 1.0]:
		var x0 := 430.0 * cote
		var x1 := lx * cote
		# Le sol s'interrompt sous la rivière : c'est la forêt qui dessine son lit.
		for bande: Array in [[-350.0, Forest.BAND_Z0], [Forest.BAND_Z1, 350.0]]:
			g.boite(Vector3(absf(x1 - x0), 0.2, float(bande[1]) - float(bande[0])), Transform3D(Basis.IDENTITY, Vector3((x0 + x1) / 2.0, -0.12, (float(bande[0]) + float(bande[1])) / 2.0)), "sol", Color(0.55, 0.6, 0.45), 0.0)
		g.boite(Vector3(lx - 64.0, 0.06, 6.0), Transform3D(Basis.IDENTITY, Vector3(cote * (64.0 + lx) / 2.0, 0.0, 0.0)), "beton", Color(0.45, 0.45, 0.46), 0.0)
		# Les versants de la vallée, de part et d'autre : on ne les gravit pas (mur invisible au bout de la forêt).
		for versant: float in [-1.0, 1.0]:
			var pente := Basis(Vector3.RIGHT, -versant * deg_to_rad(20.0))
			g.boite(Vector3(absf(x1 - x0), 0.5, 130.0), Transform3D(pente, Vector3((x0 + x1) / 2.0, 21.0, versant * (Forest.LIMIT_Z + 60.0))), "sol", Color(0.4, 0.46, 0.34), 0.0)
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		var c: Vector3 = b["c"]
		var teinte: Color = teintes.get(b["kind"], Color.WHITE)
		var meubles := Layout.furniture(b)
		if b.has("plan"):
			continue    # les villes ont leur propre habillage (scripts/decor_ville.gd)
		if id >= 6:
			var boites := Layout.building_boxes(b)
			for i in boites.size() - meubles.size():
				# Les murs sont percés aux fenêtres, comme les volumes qu'on ne traverse pas.
				for piece: Array in (Windows.split_wall(boites[i][0], boites[i][1], Windows.of_building(id)) if i < 5 else [boites[i]]):
					g.boite(piece[0], Transform3D(Basis.IDENTITY, piece[1]), "crepi", teinte if i < boites.size() - meubles.size() - 1 else Color(0.4, 0.38, 0.36), 0.02)
			g.boite(Vector3(float(b["w"]), 0.08, float(b["d"])), Transform3D(Basis.IDENTITY, Vector3(c.x, 0.0, c.z)), "plancher", Color.WHITE, 0.0)
			_building_dress(g, b, teinte)
			# Une allée jusqu'à la route.
			g.boite(Vector3(1.6, 0.05, absf(c.z) - float(b["d"]) / 2.0 - 2.5), Transform3D(Basis.IDENTITY, Vector3(c.x, 0.0, signf(c.z) * (absf(c.z) - float(b["d"]) / 2.0 + 3.0) / 2.0)), "beton", Color(0.6, 0.58, 0.55), 0.0)
		for f: Dictionary in meubles:
			# Dans les six maisons du lotissement, la table et l'étagère sont déjà dessinées.
			if id < 6 and f["type"] in ["table", "etagere"]:
				continue
			if Physique.movable(f):
				continue    # dessiné à part, avec son volume (_furniture_dress)
			_furniture_visual(g, f)
			DecorMeubles.details(g, f["type"], Vector3((f["pos"] as Vector3).x, 0.0, (f["pos"] as Vector3).z), f["size"], DecorMeubles.face(f["pos"], f["size"], b))
	g.poser(self, "Vallee")
	DecorVille.new().construire(self, decor)
	# Un panneau à l'entrée de chaque lieu.
	for z: Dictionary in Layout.ZONES:
		for cote: float in [-1.0, 1.0]:
			var label := Label3D.new()
			label.text = z["nom"]
			label.font_size = 96
			label.pixel_size = 0.01
			label.modulate = Color(0.1, 0.1, 0.1)
			label.outline_modulate = Color(0.95, 0.95, 0.9)
			label.outline_size = 24
			label.position = Vector3(float(z["cx"]) + cote * (float(z["demi"]) + 4.0), 2.2, 4.5)
			label.rotation.y = cote * PI / 2.0     # lisible par qui arrive
			label.double_sided = false
			add_child(label)


## Ce qui donne l'air d'un bâtiment à une boîte : un toit à deux pentes pour les maisons et
## les magasins, l'encadrement des fenêtres (les mêmes que dans sim/windows.gd : on y passe).
func _building_dress(g: Geo, b: Dictionary, teinte: Color) -> void:
	var c: Vector3 = b["c"]
	var w: float = b["w"]
	var d: float = b["d"]
	var h: float = b["h"]
	var dir: float = b["dir"]
	if b["kind"] in ["maison", "magasin"]:
		var profil := PackedVector2Array([Vector2(-w / 2.0 - 0.5, 0.0), Vector2(w / 2.0 + 0.5, 0.0), Vector2(0.0, 1.7)])
		g.extrusion(profil, d + 0.8, Transform3D(Basis.IDENTITY, Vector3(c.x, h + 0.2, c.z)), "tuiles", Color(0.55, 0.45, 0.4))
	# L'appui et le linteau de chaque fenêtre (la vitre, elle, change d'état : _window_visual).
	for f: Dictionary in Windows.of_building(int(b["id"])):
		var p: Vector3 = f["pos"]
		var n: Vector3 = f["n"]
		var l: float = f["l"]
		var long := Vector3(l + 0.2, 0.08, Layout.WALL + 0.12) if f["le_long"] == "x" else Vector3(Layout.WALL + 0.12, 0.08, l + 0.2)
		g.boite(long, Transform3D(Basis.IDENTITY, Vector3(p.x, float(f["y0"]) - 0.04, p.z) + n * 0.03), "beton", teinte.darkened(0.3), 0.0)
		g.boite(long, Transform3D(Basis.IDENTITY, Vector3(p.x, float(f["y0"]) + float(f["h"]) + 0.04, p.z) + n * 0.03), "beton", teinte.darkened(0.3), 0.0)
	# Une enseigne de couleur au-dessus de la porte des lieux qui comptent.
	if b["kind"] != "maison":
		var enseigne := Label3D.new()
		enseigne.text = Layout.building_name(b)
		enseigne.font_size = 64
		enseigne.pixel_size = 0.008
		enseigne.modulate = Color(0.12, 0.12, 0.12)
		enseigne.outline_modulate = Color(0.92, 0.92, 0.88)
		enseigne.outline_size = 16
		enseigne.position = Vector3(c.x, minf(h - 0.3, Layout.DOOR_H + 0.45), c.z + dir * (d / 2.0 + Layout.WALL / 2.0 + 0.06))
		enseigne.rotation.y = 0.0 if dir > 0.0 else PI
		add_child(enseigne)


func _furniture_visual(g: Geo, f: Dictionary) -> void:
	var size: Vector3 = f["size"]
	var pos: Vector3 = f["pos"]
	var xf := Transform3D(Basis.IDENTITY, pos)
	match f["type"]:
		"lit":
			g.boite(Vector3(size.x, 0.3, size.z), Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.15, pos.z)), "bois_meuble")
			g.boite(Vector3(size.x - 0.06, 0.2, size.z - 0.06), Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.4, pos.z)), "tissu", Color(0.75, 0.75, 0.8), 0.05)
			g.boite(Vector3(size.x - 0.2, 0.12, 0.4), Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.54, pos.z - size.z / 2.0 + 0.3)), "tissu", Color(0.95, 0.95, 0.92), 0.05)
		"evier":
			g.boite(size, xf, "bois_meuble", Color(0.9, 0.9, 0.88))
			g.boite(Vector3(size.x * 0.6, 0.06, size.z * 0.7), Transform3D(Basis.IDENTITY, Vector3(pos.x, size.y + 0.01, pos.z)), "email")
			g.cylindre(Vector3(pos.x, size.y, pos.z - size.z * 0.3), Vector3(pos.x, size.y + 0.25, pos.z - size.z * 0.3), 0.02, 6, "fer_blanc")
		"comptoir":
			g.boite(size, xf, "bois_meuble", Color(0.8, 0.7, 0.55))
		"cuve":
			g.cylindre(Vector3(pos.x, 0.0, pos.z), Vector3(pos.x, size.y, pos.z), size.x / 2.0, 20, "beton", Color(0.6, 0.65, 0.68))
			g.cylindre(Vector3(pos.x, size.y - 0.1, pos.z), Vector3(pos.x, size.y - 0.05, pos.z), size.x / 2.0 - 0.15, 20, "email", Color(0.2, 0.35, 0.4))
		"generateur":
			g.boite(size, xf, "peint", Color(0.8, 0.55, 0.1))
			g.boite(Vector3(0.3, 0.2, 0.3), Transform3D(Basis.IDENTITY, Vector3(pos.x - 0.2, size.y + 0.1, pos.z)), "fer")
		"frigo":
			g.boite(size, xf, "email", Color(0.8, 0.8, 0.78), 0.03)
			g.boite(Vector3(size.x + 0.01, 0.015, size.z + 0.01), Transform3D(Basis.IDENTITY, Vector3(pos.x, size.y * 0.68, pos.z)), "plastique_noir")
		"cuisiniere":
			g.boite(Vector3(size.x, size.y - 0.04, size.z), Transform3D(Basis.IDENTITY, Vector3(pos.x, (size.y - 0.04) / 2.0, pos.z)), "email", Color(0.8, 0.8, 0.8))
			g.boite(Vector3(size.x + 0.02, 0.04, size.z + 0.02), Transform3D(Basis.IDENTITY, Vector3(pos.x, size.y - 0.02, pos.z)), "plastique_noir", Color(0.8, 0.8, 0.8))
		"placard":
			g.boite(Vector3(size.x, size.y - 0.04, size.z), Transform3D(Basis.IDENTITY, Vector3(pos.x, (size.y - 0.04) / 2.0, pos.z)), "peint", Color(0.74, 0.72, 0.66))
			g.boite(Vector3(size.x + 0.02, 0.04, size.z + 0.02), Transform3D(Basis.IDENTITY, Vector3(pos.x, size.y - 0.02, pos.z)), "beton", Color(0.8, 0.8, 0.8))
		"etagere":
			for k in 4:
				g.boite(Vector3(size.x, 0.04, size.z), Transform3D(Basis.IDENTITY, Vector3(pos.x, 0.05 + (size.y - 0.07) * k / 3.0, pos.z)), "bois_meuble")
			for cote: float in [-1.0, 1.0]:
				g.boite(Vector3(0.04, size.y, size.z), Transform3D(Basis.IDENTITY, Vector3(pos.x + cote * (size.x / 2.0 - 0.02), size.y / 2.0, pos.z)), "bois_meuble")
		_:
			g.boite(Vector3(size.x, 0.05, size.z), Transform3D(Basis.IDENTITY, Vector3(pos.x, size.y - 0.025, pos.z)), "bois_meuble")
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					g.boite(Vector3(0.06, size.y - 0.05, 0.06), Transform3D(Basis.IDENTITY, Vector3(pos.x + cx * (size.x / 2.0 - 0.08), (size.y - 0.05) / 2.0, pos.z + cz * (size.z / 2.0 - 0.08))), "bois_meuble")


func _build_rain() -> void:
	_rain = GPUParticles3D.new()
	_rain.amount = 1400
	_rain.lifetime = 0.9
	_rain.visibility_aabb = AABB(Vector3(-20, -12, -20), Vector3(40, 24, 40))
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mat.emission_box_extents = Vector3(16, 0.5, 16)
	mat.direction = Vector3(0.05, -1, 0)
	mat.spread = 2.0
	mat.initial_velocity_min = 13.0
	mat.initial_velocity_max = 16.0
	mat.gravity = Vector3(0, -6, 0)
	_rain.process_material = mat
	var goutte := QuadMesh.new()
	goutte.size = Vector2(0.012, 0.5)
	var gm := StandardMaterial3D.new()
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gm.albedo_color = Color(0.75, 0.8, 0.85, 0.35)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	goutte.material = gm
	_rain.draw_pass_1 = goutte
	_rain.emitting = false
	add_child(_rain)


## L'éclair au bout du canon : une étoile de feu qui ne dure qu'un instant. Le tireur local la
## voit au bout de son arme, les autres à hauteur de ses mains.
func muzzle_flash(pos: Vector3, seconds: float) -> void:
	var ici := pos + Vector3(0.0, -0.22, 0.0)
	var cam := get_viewport().get_camera_3d()
	var moi: Node = _players.get(Net.my_id())
	if cam != null and moi != null and cam.global_position.distance_to(pos) < 0.8 and moi.has_method("muzzle"):
		ici = moi.muzzle()
	var feu := MeshInstance3D.new()
	feu.mesh = DecorObjets.eclair_de_bouche()
	feu.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	feu.position = ici
	feu.rotation = Vector3(randf() * TAU, randf() * TAU, randf() * TAU)
	feu.scale = Vector3.ONE * randf_range(0.6, 0.9)
	add_child(feu)
	get_tree().create_timer(seconds).timeout.connect(feu.queue_free)


func _flat_mat(color: Color, emission: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if emission > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = emission
	return m


# --- Meubles qu'on pousse ---

var _autorites: Node3D    # les postes de l'armée et des secours, une fois posés
var _ville: RefCounted    # pour dessiner un meuble de ville à part (scripts/decor_ville.gd)

## Le dessin d'un meuble qui se pousse, accroché à son volume : le même que s'il était fixe.
func _furniture_dress(key: int, b: Dictionary, f: Dictionary, body: StaticBody3D) -> void:
	var pos: Vector3 = f["pos"]
	var g := Geo.new(4000 + key)
	var ici: Dictionary = f.duplicate()
	ici["pos"] = Vector3(0.0, pos.y, 0.0)
	if b.has("plan"):
		if _ville == null:
			_ville = DecorVille.new()
		var autour: Dictionary = b.duplicate()
		autour["c"] = (b["c"] as Vector3) - Vector3(pos.x, 0.0, pos.z)
		_ville._meuble(g, ici, autour)
	elif int(b["id"]) < 6 and f["type"] == "table":
		MaisonJeu.new().table_seule(g)
	else:
		_furniture_visual(g, ici)
		DecorMeubles.details(g, f["type"], Vector3.ZERO, f["size"], DecorMeubles.face(pos, f["size"], b))
	var vue := g.poser(body, "Vue")
	vue.position.y = -pos.y
	for mi in vue.get_children():
		(mi as GeometryInstance3D).visibility_range_end = 90.0


## Un meuble a été poussé, repoussé ou brisé : son volume suit, et la grille de chemins aussi.
func _refresh_furniture(key: int, silent := false) -> void:
	if not _furniture_nodes.has(key) or not Net.meubles.has(key):
		return
	var body: StaticBody3D = _furniture_nodes[key]
	var f: Dictionary = Net.furniture_now(key)["f"]
	var pos: Vector3 = f["pos"]
	var casse: bool = f.get("casse", false)
	if silent or Net.server != null:
		body.position = pos    # chez l'hôte, tout de suite : les corps et les objets lancés butent dessus
	else:
		create_tween().tween_property(body, "position", pos, 0.12)
	# Brisé, il n'arrête plus personne : il reste un tas qu'on fouille.
	body.collision_layer = LAYER_OBJECTS if casse else LAYER_DECOR
	var vue := body.get_node_or_null("Vue") as Node3D
	if vue != null and casse and vue.scale.y > 0.9:
		vue.scale = Vector3(1.08, 0.32, 1.08)
		vue.rotation.z = 0.12
	for z: Dictionary in _grids:
		if z["grid"].has_furniture(key):
			if casse:
				z["grid"].remove_furniture(key)
			else:
				z["grid"].move_furniture(key, f["size"], pos, Physique.path_cost(Physique.weight(f)))


## Le volume d'un meuble qui se pousse (pour les tests), ou null.
func furniture_node(key: int) -> Node3D:
	return _furniture_nodes.get(key)


func _move_item(id: int) -> void:
	if _item_nodes.has(id) and Net.world_items.has(id):
		(_item_nodes[id] as Node3D).position = Net.world_items[id]["pos"]


# --- Objets qui tombent, objets qu'on lance ---

var _tombes: Dictionary = {}   # id d'objet -> {body, t, local, visual} : objets lâchés qui tombent encore (habillage)
var _vols: Dictionary = {}     # numéro du lancer -> {body, t, calme, v, hote, type}

func _physics_process(delta: float) -> void:
	for id: int in _tombes.keys():
		var c: Dictionary = _tombes[id]
		var body: RigidBody3D = c["body"]
		c["t"] = float(c["t"]) + delta
		if c.has("fin"):
			continue
		if float(c["t"]) > 2.2 or (float(c["t"]) > 0.35 and body.linear_velocity.length() < 0.12):
			_drop_end(id)
	for n: int in _vols.keys():
		var c: Dictionary = _vols[n]
		var body: RigidBody3D = c["body"]
		c["t"] = float(c["t"]) + delta
		var v := body.linear_velocity.length()
		if not c["hote"]:
			if float(c["t"]) > 9.0:
				_end_throw(n)
			continue
		c["calme"] = float(c["calme"]) + delta if v < 0.2 else 0.0
		if float(c["calme"]) > 0.3 or float(c["t"]) > 6.0 or body.global_position.y < -8.0:
			var p := body.global_position
			var taille: Vector3 = Items.TYPES[c["type"]]["taille"]
			Net.server.throw_landed(n, place_on_ground(Vector3(p.x, maxf(p.y, 0.0) - 0.9, p.z), Vector3.ZERO, taille.y / 2.0))
		else:
			c["v"] = v


## Un objet lâché tombe de la main jusqu'à l'endroit que l'hôte a fixé : ce qu'on voit choir et
## rouler n'est que l'habillage ; l'objet qu'on vise et qu'on ramasse est déjà à sa place.
func _drop_fall(id: int, from: Vector3) -> void:
	if not _item_nodes.has(id) or _tombes.has(id) or _tombes.size() >= 16:
		return
	var node: StaticBody3D = _item_nodes[id]
	var type: String = Net.world_items[id]["type"]
	var fin := node.global_position
	if Items.TYPES[type].has("fixe") or AutonomieView.has(type) or from.distance_to(fin) > 4.0 or node.get_child_count() == 0:
		return
	var visual := node.get_child(0) as Node3D
	var body := _loose_body(Items.TYPES[type]["taille"], maxf(0.05, Items.weight(type)), LAYER_DECOR)
	body.position = from
	var plat := Vector3(fin.x - from.x, 0.0, fin.z - from.z)
	body.linear_velocity = plat / 0.47 + Vector3(0, 0.4, 0)
	body.angular_velocity = Vector3(2.0, 1.0, 3.0)
	add_child(body)
	var local := visual.transform
	node.remove_child(visual)
	body.add_child(visual)
	_tombes[id] = {"body": body, "t": 0.0, "local": local, "visual": visual}


## L'objet s'est immobilisé (ou a trop traîné) : il glisse jusqu'à sa vraie place.
func _drop_end(id: int) -> void:
	var c: Dictionary = _tombes[id]
	var body: RigidBody3D = c["body"]
	if not _item_nodes.has(id):
		body.queue_free()
		_tombes.erase(id)
		return
	c["fin"] = true
	body.freeze = true
	var node: StaticBody3D = _item_nodes[id]
	# La glissade appartient au corps qui tombe : libéré (objet ramassé entre-temps), elle meurt
	# avec lui. Sa fin ne retient aucun nœud : elle les retrouve par le numéro de l'objet.
	var t := body.create_tween()
	c["glisse"] = t
	t.tween_property(body, "global_transform", node.global_transform * (c["local"] as Transform3D) * (c["visual"] as Node3D).transform.affine_inverse(), 0.18)
	t.tween_callback(_drop_settled.bind(id))


## Fin de la glissade : l'objet reprend sa forme à sa vraie place, le corps qui tombait disparaît.
func _drop_settled(id: int) -> void:
	if not _tombes.has(id):
		return
	var c: Dictionary = _tombes[id]
	_tombes.erase(id)
	var body: Variant = c["body"]
	var visual: Variant = c["visual"]
	if not is_instance_valid(body):
		return
	if is_instance_valid(visual) and _item_nodes.has(id) and (visual as Node).get_parent() == body:
		(body as Node).remove_child(visual)
		(_item_nodes[id] as Node3D).add_child(visual)
		(_item_nodes[id] as Node3D).move_child(visual, 0)
		(visual as Node3D).transform = c["local"]
	(body as Node).queue_free()


## Vrai tant que cet objet lâché tombe encore (pour les tests).
func is_falling(id: int) -> bool:
	return _tombes.has(id)


func _loose_body(taille: Vector3, masse: float, masque: int) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.collision_layer = 0
	body.collision_mask = masque
	body.mass = masse
	body.angular_damp = 1.5
	var matiere := PhysicsMaterial.new()
	matiere.friction = 0.8
	matiere.bounce = 0.25
	body.physics_material_override = matiere
	var shape := BoxShape3D.new()
	shape.size = taille
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	return body


## Fait voler un objet lancé. Chez l'hôte ("hote"), c'est le vrai : là où il touche et là où il
## s'arrête décident du bruit, de la casse et de l'endroit où l'objet restera (server.throw_hit,
## throw_landed). Chez les autres, la même course, pour l'œil, jusqu'à ce que l'hôte dise la fin.
func launch(n: int, type: String, from: Vector3, v: Vector3, hote: bool) -> void:
	if _vols.has(n) or not Items.TYPES.has(type):
		return
	var info: Dictionary = Items.TYPES[type]
	var body := _loose_body(info["taille"], maxf(0.05, Items.weight(type)), LAYER_DECOR | LAYER_GLASS | (8 if hote else 0))
	body.continuous_cd = true
	var visual: MeshInstance3D = Items.make_mesh(type)
	if info.has("allonge"):
		visual.rotation.x = PI / 2.0
	body.add_child(visual)
	body.position = from
	body.linear_velocity = v
	body.angular_velocity = Vector3(5.0, 1.0, 2.5)
	if hote:
		body.contact_monitor = true
		body.max_contacts_reported = 4
		body.body_entered.connect(_throw_contact.bind(n))
	add_child(body)
	_vols[n] = {"body": body, "t": 0.0, "calme": 0.0, "v": v.length(), "hote": hote, "type": type}


func _throw_contact(qui: Node, n: int) -> void:
	if not _vols.has(n) or Net.server == null:
		return
	var c: Dictionary = _vols[n]
	Net.server.throw_hit(n, (c["body"] as Node3D).global_position, float(c["v"]), qui)


func _end_throw(n: int) -> void:
	if _vols.has(n):
		(_vols[n]["body"] as Node).queue_free()
		_vols.erase(n)


## Où en est un objet lancé (pour les tests) : sa position, ou Vector3.INF s'il ne vole plus.
func throw_pos(n: int) -> Vector3:
	return (_vols[n]["body"] as Node3D).global_position if _vols.has(n) else Vector3.INF


## Des éclats de verre qui volent et retombent : pour l'œil seulement.
func _shards(pos: Vector3, elan: Vector3, combien: int) -> void:
	if decor == null:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 31.0 + pos.z * 17.0) + Time.get_ticks_msec()
	for i in combien:
		var taille := Vector3(rng.randf_range(0.03, 0.09), 0.006, rng.randf_range(0.03, 0.08))
		var body := _loose_body(taille, 0.02, LAYER_DECOR)
		var mi := MeshInstance3D.new()
		mi.mesh = DecorObjets.eclat()
		mi.material_override = _shard_mat()
		mi.scale = taille * 1.3
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.add_child(mi)
		body.position = pos + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.3, 0.3))
		body.linear_velocity = elan + Vector3(rng.randf_range(-1.5, 1.5), rng.randf_range(0.0, 1.5), rng.randf_range(-1.5, 1.5))
		body.angular_velocity = Vector3(rng.randf_range(-8, 8), rng.randf_range(-8, 8), rng.randf_range(-8, 8))
		add_child(body)
		get_tree().create_timer(6.0).timeout.connect(body.queue_free)


# --- Voitures qui se conduisent (sim/vehicles.gd) ---

## Vrai si un moteur de voiture tourne à portée d'oreille.
func _engine_near(ici: Vector3) -> bool:
	for key: int in Net.autos:
		if Net.autos[key].get("marche", false) and (Net.autos[key]["pos"] as Vector3).distance_to(ici) < 45.0:
			return true
	return false


## Le volume d'une voiture garée qui se conduit : on le vise et le fouille comme avant, il
## arrête les corps et le regard, et l'hôte le déplace quand elle roule. Son avant regarde
## vers -z.
func _car_body(key: int) -> void:
	var f: Dictionary = Layout.vehicles()[key]
	var shape := BoxShape3D.new()
	# Un peu au-dessus du sol : elle ne racle ni la chaussée ni les trottoirs.
	shape.size = Vector3(Vehicles.LARGE, Vehicles.HAUT - 0.25, Vehicles.LONG)
	var col := CollisionShape3D.new()
	col.shape = shape
	col.position.y = 0.125
	var body := AnimatableBody3D.new()
	body.sync_to_physics = false
	body.add_child(col)
	body.collision_layer = LAYER_DECOR
	body.collision_mask = LAYER_DECOR | 8    # elle bute sur le décor, les morts et les habitants
	body.set_meta("furniture", f["type"])
	body.set_meta("building", -1)
	body.set_meta("store", key)
	_solid.add_child(body)
	_car_nodes[key] = body
	_car_parked[key] = true
	var ici: Dictionary = Net.car_now(key)
	body.position = ici["pos"]
	body.rotation.y = float(ici["yaw"])
	if decor != null and decor.has_method("_voiture"):
		var g := Geo.new(7000 + key % 1000)
		decor._voiture(g, Transform3D(Basis.IDENTITY, Vector3(0.0, -(f["pos"] as Vector3).y, 0.0)), DecorVille.CARROSSERIES[int(f.get("teinte", 0)) % DecorVille.CARROSSERIES.size()])
		var vue := g.poser(body, "Vue")
		for mi in vue.get_children():
			(mi as GeometryInstance3D).visibility_range_end = 160.0


## Le volume d'une voiture (pour les tests), ou null.
func car_node(key: int) -> Node3D:
	return _car_nodes.get(key)


## Une voiture a changé (elle s'arrête, on y monte, le contact…) : son volume se met à sa
## place, et chez l'hôte la grille de chemins la reprend là où elle est garée.
func _refresh_car(key: int) -> void:
	var body: Node3D = _car_nodes.get(key)
	if body == null or not Net.autos.has(key):
		return
	var car: Dictionary = Net.autos[key]
	if Net.server != null or body.position.distance_to(car["pos"]) > 6.0:
		body.position = car["pos"]
		body.rotation.y = float(car["yaw"])
	if Net.server != null and absf(float(car.get("v", 0.0))) < 0.01:
		_car_parked[key] = true
		_car_grid(key, true)
	_on_clock()    # un moteur qui démarre ou se tait


## Hôte : met la voiture dans la grille de chemins de la zone où elle est garée (les morts et
## les habitants la contournent), ou l'en retire quand elle roule.
func _car_grid(key: int, garee: bool) -> void:
	var ici: Dictionary = Net.car_now(key)
	var pos: Vector3 = ici["pos"]
	for z: Dictionary in _grids:
		var rect: Rect2 = z["rect"]
		if garee and rect.has_point(Vector2(pos.x, pos.z)):
			z["grid"].place_mobile(key, ici["size"], pos, 100000.0)
		elif z["grid"].has_furniture(key):
			z["grid"].remove_furniture(key)


## Hôte : déplace le volume d'une voiture de "pas", tournée vers "yaw", et dit ce qu'elle
## heurte : {pos, mur (de 0 à 1 : à quel point elle arrive droit dessus)} ou {pos, acteur
## (numéro du personnage)}. "ecrase" : elle va assez vite pour passer sur un corps.
func move_car(key: int, pas: Vector3, yaw: float, ecrase := true) -> Dictionary:
	var body: AnimatableBody3D = _car_nodes.get(key)
	if body == null:
		return {"pos": (Net.autos[key]["pos"] as Vector3) + pas}
	if _car_parked.get(key, true):
		_car_parked[key] = false
		_car_grid(key, false)
	body.rotation.y = yaw
	var out := {}
	var col := body.move_and_collide(pas)
	if col != null:
		var qui := col.get_collider()
		if qui != null and qui.get("actor_id") != null:
			out["acteur"] = int(qui.get("actor_id"))
			if ecrase:
				# Elle lui passe dessus : il ne l'arrête plus, le temps qu'elle soit passée.
				body.add_collision_exception_with(qui)
				get_tree().create_timer(1.5).timeout.connect(func() -> void:
					if is_instance_valid(qui) and is_instance_valid(body):
						body.remove_collision_exception_with(qui))
				body.move_and_collide(col.get_remainder())
		else:
			var n := col.get_normal()
			n.y = 0.0
			var droit := 0.0    # un rebord sous elle n'est pas un mur
			if n.length() > 0.01 and pas.length() > 0.0:
				n = n.normalized()
				droit = clampf(absf(pas.normalized().dot(n)), 0.0, 1.0)
				var reste := col.get_remainder().slide(n)
				reste.y = 0.0
				if reste.length() > 0.001:
					body.move_and_collide(reste)
				out["mur"] = droit
	body.position.y = Vehicles.HAUT / 2.0
	out["pos"] = body.position
	return out
