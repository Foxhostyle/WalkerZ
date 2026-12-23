extends Node
## Réseau et état partagé de la partie.
## Les joueurs envoient des demandes à l'hôte ; l'hôte décide (voir server.gd),
## puis annonce le résultat à tout le monde.

signal started
signal connection_failed
signal server_closed
signal players_changed
signal item_added(item_id: int)
signal item_removed(item_id: int)
signal inventory_changed
signal health_changed(previous: int)
signal status_changed
signal notice(text: String)
signal radio(text: String, alerte: bool)
signal player_event(peer: int, kind: String)
signal actor_event(actor_id: int, kind: String)
signal world_event(kind: String, pos: Vector3, data: Dictionary)
signal door_changed(door_id: int)
signal window_changed(window_id: int)
signal lamps_changed
signal furniture_changed(key: int)
signal car_changed(key: int)
signal item_moved(item_id: int)
signal climbed(to: Vector3, seconds: float)
signal ruins_changed
signal clock_changed
signal died(text: String)
signal respawned(pos: Vector3)
signal crafted(ok: bool, recipe: String)
signal store_changed

const Layout := preload("res://scripts/layout.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")

const MAX_CLIENTS := 5  # 6 joueurs avec l'hôte
const ACTOR_RANGE := 110.0   # un joueur ne reçoit que les personnages proches de lui
const KINDS := ["zombie", "civil", "chien", "chat", "chevreuil", "lapin", "rat", "corbeau"]
const MODES := ["idle", "walk", "chase", "attack", "stagger", "dead", "flee", "hide", "sleep", "sick", "sit", "follow", "down", "climb", "fly", "terre", "oeuvre"]

var port := 24565
var my_name := "Survivant"
var my_profile: Dictionary = {}   # métier, traits, animal choisis au menu
var save_file := "user://monde.sav"
var options: Dictionary = {}      # options de lancement (voir main.gd)

var players: Dictionary = {}      # id réseau -> {name, weapon, dead, vu} ; vu : ce que les autres voient (server.look_of)
var world_items: Dictionary = {}  # id d'objet -> {type, pos, etat} : objets posés dans le monde
var inventory: Array = []         # mes objets : {uid, type, slot, dans, poche, x, y, rot, etat} (voir grid.gd)
var store: Dictionary = {}        # le meuble que je fouille : {key, genre, items, reste}, {} si aucun (voir sim/containers.gd)
var health := 100
var status: Dictionary = {}       # ma fiche : corps, argent, profil, effets… (voir server._send_status)
var states: Dictionary = {}       # id réseau -> {pos, yaw, pitch, speed, crouch}
var actors: Dictionary = {}       # id -> {kind, pos, yaw, mode} : habitants, zombies, animaux
var doors: Dictionary = {}        # id de porte -> {open, hp, planches} (+ posees, clous, arrache : barricade en cours, sim/windows.gd)
var windows: Dictionary = {}      # id de fenêtre -> {etat, planches, eclats, rideau} ; seulement celles qui ont changé (sim/windows.gd)
var lampes: Dictionary = {}       # numéro de pièce -> vrai : son interrupteur est levé (sim/lampes.gd)
var meubles: Dictionary = {}      # numéro de meuble (Layout.store_key) -> {pos, tenue, casse} ; seulement ceux qu'on a déplacés (sim/physique.gd)
var autos: Dictionary = {}        # numéro de voiture -> sa fiche (sim/vehicles.gd) ; seulement celles auxquelles on a touché
var ruins: Dictionary = {}        # id de bâtiment -> vrai s'il est détruit
var time := 0.0                   # heure du jeu, en secondes depuis le jour 1 à minuit
var time_rate := 30.0             # secondes de jeu par seconde réelle
var phase := "normal"
var meteo := "couvert"
var flags: Dictionary = {"eau": true, "courant": true}

var server: Node = null   # logique de l'hôte ; absent chez les autres joueurs
var world: Node3D = null  # le monde 3D, une fois la partie lancée


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and server != null:
		server.save()


func _process(delta: float) -> void:
	# Chez les autres joueurs, l'heure avance toute seule entre deux annonces de l'hôte.
	if server == null:
		time += delta * time_rate
	else:
		time = server.time


func my_id() -> int:
	return multiplayer.get_unique_id()


func has_save() -> bool:
	return FileAccess.file_exists(save_file)


## Démarre une partie en tant qu'hôte. Renvoie un message d'erreur, ou "" si tout va bien.
func host(new_world := false) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(port, MAX_CLIENTS) != OK:
		return "Impossible d'ouvrir le port %d. Une partie est déjà ouverte sur ce PC ?" % port
	multiplayer.multiplayer_peer = peer
	server = load("res://scripts/server.gd").new()
	server.name = "Server"
	server.save_file = save_file
	if new_world or not server.load_world():
		server.new_world()
	add_child(server)
	world_items = server.items
	actors = server.pop.actors
	doors = server.doors
	windows = server.windows
	lampes = server.interrupteurs.leves
	meubles = server.meubles
	autos = server.autos
	ruins = server.ruins
	flags = server.flags
	time = server.time
	phase = server.phase
	meteo = server.meteo
	my_name = _clean_name(my_name)
	_add_player(1, my_name, my_profile)
	started.emit()
	return ""


## Rejoint la partie d'un hôte. Renvoie un message d'erreur, ou "" si la connexion est lancée.
func join(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		return "Adresse invalide."
	multiplayer.multiplayer_peer = peer
	return ""


func leave() -> void:
	if server != null:
		server.save()
		server.queue_free()
		server = null
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players = {}
	world_items = {}
	inventory = []
	store = {}
	health = 100
	status = {}
	states = {}
	actors = {}
	doors = {}
	windows = {}
	lampes = {}
	meubles = {}
	autos = {}
	ruins = {}


## Une voiture telle qu'elle est maintenant : {type, size, pos, yaw} (elle a pu rouler), ou {}.
func car_now(key: int) -> Dictionary:
	var f: Dictionary = Layout.vehicles().get(key, {})
	if f.is_empty() or not autos.has(key):
		return f
	var ici: Dictionary = Vehicles.volume(autos[key], f["type"])
	ici["yaw"] = float(autos[key]["yaw"])
	return ici


## La voiture où ce joueur est assis : {key, siege}, ou {}.
func seat_of(peer: int) -> Dictionary:
	for key: int in autos:
		var siege: int = Vehicles.seat_of(autos[key], peer)
		if siege >= 0:
			return {"key": key, "siege": siege}
	return {}


## Un meuble du plan tel qu'il est maintenant : {b, f} avec, dans "f", sa place actuelle (il a
## pu être poussé) et "casse" s'il a été brisé ; {} s'il n'existe pas.
func furniture_now(key: int) -> Dictionary:
	var m := Layout.furniture_at(key)
	if m.is_empty() or not meubles.has(key):
		return m
	var f: Dictionary = (m["f"] as Dictionary).duplicate()
	f["pos"] = meubles[key]["pos"]
	f["casse"] = bool(meubles[key].get("casse", false))
	return {"b": m["b"], "f": f}


# --- Ce que chaque joueur envoie ---

func send_state(pos: Vector3, yaw: float, pitch: float, speed: float, crouch := false) -> void:
	states[my_id()] = {"pos": pos, "yaw": yaw, "pitch": pitch, "speed": speed, "crouch": crouch}
	_state.rpc(pos, yaw, pitch, speed, crouch)


## Envoie une demande à l'hôte : "methode" est une fonction de server.gd, appelée avec l'id du
## joueur puis "args". Seules les demandes de la liste REQUESTS sont acceptées.
const REQUESTS := ["pickup", "move_item", "use_item", "drop_item", "attack", "respawn", "sleep", "tap",
	"toggle_door", "switch_lamp", "craft", "use_placed", "use_furniture", "talk", "offer", "pet_stay", "light", "care", "uncare", "toggle_window", "climb_window",
	"open_store", "close_store", "store_take", "store_put", "store_move", "read", "sip", "swap_hands", "unboard", "board", "nail", "put_on",
	"push_furniture", "throw_item", "force_car", "wash", "shove", "relever", "trainer", "tendre",
	"lock_door", "force_door", "car_enter", "car_leave", "car_ignite", "car_drive", "car_refuel", "reload", "triche"]

## Rang d'un joueur parmi ceux qui sont là (0 pour le premier) : sert à ne pas faire
## apparaître deux joueurs au même endroit, les numéros du réseau étant tirés au hasard.
func spawn_rank(id: int) -> int:
	var ids := players.keys()
	ids.sort()
	return maxi(0, ids.find(id))


## Ce qu'on peut encore demander selon l'état où l'on est : mort, rien que revenir ; endormi,
## rien que se réveiller ; assis dans une voiture, pas ce qui demande d'être debout dehors.
## « triche » (le mode test, voir triches.gd) se demande dans tous les états.
const SI_MORT := ["respawn", "close_store", "triche"]
const SI_DORT := ["sleep", "close_store", "triche"]
## À terre, à bout de sang : on ne peut plus que se bander soi-même et attendre.
const A_TERRE := ["close_store", "care", "uncare", "triche"]
const PAS_ASSIS := ["relever", "trainer", "tendre", "pickup", "craft", "use_placed", "use_furniture", "tap", "wash", "toggle_door", "switch_lamp", "toggle_window",
	"climb_window", "open_store", "store_take", "store_put", "store_move", "board", "nail", "unboard", "put_on",
	"push_furniture", "throw_item", "force_car", "lock_door", "force_door", "car_enter", "car_refuel", "offer", "shove"]

## Vrai si cette demande a un sens dans cet état. L'hôte le vérifie avant toute demande, la
## sienne comprise : chaque fonction de server.gd n'a pas à y repenser.
static func allowed(methode: String, mort: bool, dort: bool, assis: bool, terre := false) -> bool:
	if mort:
		return SI_MORT.has(methode)
	if terre:
		return A_TERRE.has(methode)
	if dort:
		return SI_DORT.has(methode)
	return not (assis and PAS_ASSIS.has(methode))


func request(methode: String, args: Array = []) -> void:
	if server != null:
		if server.refuses(1, methode):
			return
		server.callv(methode, [1] + args)
	else:
		_request.rpc_id(1, methode, args)


func request_pickup(item_id: int) -> void:
	request("pickup", [item_id])


## Déplace un objet de l'inventaire : slot "main", "main2", "porte", ou "poche" (case x, y,
## pivoté ou non, du compartiment "poche" du contenant "dans" ; -1 : le pantalon).
func request_move(uid: int, slot: String, x: int, y: int, rot: bool, dans := -1, poche := 0) -> void:
	request("move_item", [uid, slot, x, y, rot, dans, poche])


func request_use(uid: int) -> void:
	request("use_item", [uid])


func request_drop(uid: int) -> void:
	request("drop_item", [uid])


func request_attack() -> void:
	request("attack")


func request_respawn() -> void:
	request("respawn")


# --- Ce que l'hôte annonce ---

func broadcast_players() -> void:
	_players.rpc(players)


func broadcast_item_added(item_id: int, type: String, pos: Vector3, etat: Dictionary = {}) -> void:
	_item_added.rpc(item_id, type, pos, etat)


func broadcast_item_removed(item_id: int) -> void:
	_item_removed.rpc(item_id)


func broadcast_player_event(peer: int, kind: String) -> void:
	_player_event.rpc(peer, kind)


func broadcast_actor_event(actor_id: int, kind: String) -> void:
	_actor_event.rpc(actor_id, kind)


func broadcast_world_event(kind: String, pos: Vector3, data: Dictionary) -> void:
	_world_event.rpc(kind, pos, data)


func broadcast_door(door_id: int, d: Dictionary) -> void:
	_door.rpc(door_id, d)


## Des interrupteurs ont changé : numéros des pièces qu'on allume, et de celles qu'on éteint.
func broadcast_lamps(leves: Array, baisses: Array) -> void:
	_lamps.rpc(leves, baisses)


func broadcast_window(window_id: int, w: Dictionary) -> void:
	_window.rpc(window_id, w)


## Un meuble a bougé (ou cédé). "poses" : les objets posés dessus, qui le suivent (id -> position).
func broadcast_furniture(key: int, m: Dictionary, poses: Dictionary = {}) -> void:
	_furniture.rpc(key, m, poses)


## Une voiture a changé (portière, contact, passagers, alarme, arrêt) : sa fiche entière.
func broadcast_car(key: int, car: Dictionary) -> void:
	_car.rpc(key, car)


## Les voitures qui roulent : leur place, plusieurs fois par seconde.
func broadcast_cars_moving(keys: PackedInt32Array, pos: PackedVector3Array, yaws: PackedFloat32Array, vs: PackedFloat32Array) -> void:
	_cars_moving.rpc(keys, pos, yaws, vs)


## Dit à un joueur d'enjamber une fenêtre : il passe lentement de l'autre côté.
func send_climb(peer: int, to: Vector3, seconds: float) -> void:
	_to_peer(peer, "_climb", [to, seconds])


func broadcast_ruins(all: Dictionary) -> void:
	_ruins.rpc(all)


func broadcast_clock(t: float, p: String, m: String, rate: float, f: Dictionary) -> void:
	_clock.rpc(t, p, m, rate, f)


## Envoie à chaque joueur les personnages proches de lui (dix fois par seconde).
func broadcast_actors(all: Dictionary) -> void:
	for peer in multiplayer.get_peers():
		if not states.has(peer):
			continue
		var centre: Vector3 = states[peer]["pos"]
		var ids := PackedInt32Array()
		var kinds := PackedByteArray()
		var modes := PackedByteArray()
		var pos := PackedVector3Array()
		var yaws := PackedFloat32Array()
		for id in all:
			var a: Dictionary = all[id]
			var p: Vector3 = a["pos"]
			if absf(p.x - centre.x) > ACTOR_RANGE or absf(p.z - centre.z) > ACTOR_RANGE:
				continue
			ids.append(id)
			kinds.append(KINDS.find(a["kind"]))
			# Le bit de poids fort dit qu'il rampe : cela se voit, chez tous les joueurs.
			modes.append(maxi(0, MODES.find(a["mode"])) | (128 if a.get("genre", "") == "rampant" else 0))
			pos.append(p)
			yaws.append(a["yaw"])
		_actors.rpc_id(peer, ids, kinds, modes, pos, yaws)


func send_status(peer: int, items: Array, fiche: Dictionary) -> void:
	_to_peer(peer, "_status", [items, fiche])


func send_radio(peer: int, text: String, alerte: bool) -> void:
	_to_peer(peer, "_radio", [text, alerte])


func send_death(peer: int, text: String) -> void:
	_to_peer(peer, "_died", [text])


func send_respawn(peer: int, pos: Vector3) -> void:
	_to_peer(peer, "_respawn", [pos])


func send_craft(peer: int, ok: bool, recipe: String) -> void:
	_to_peer(peer, "_crafted", [ok, recipe])


## Ce qu'un joueur voit du meuble qu'il fouille ({} : il est refermé).
func send_store(peer: int, data: Dictionary) -> void:
	_to_peer(peer, "_store", [data])


func notify(peer: int, text: String) -> void:
	_to_peer(peer, "_notice", [text])


func notify_all(text: String) -> void:
	_notice.rpc(text)


## Envoie un message à un seul joueur, qui peut être l'hôte lui-même.
func _to_peer(peer: int, method: String, args: Array) -> void:
	if peer == my_id():
		callv(method, args)
	elif multiplayer.get_peers().has(peer):
		callv("rpc_id", [peer, method] + args)


# --- Connexion ---

func _on_connected() -> void:
	_register.rpc_id(1, my_name, my_profile)


func _on_connection_failed() -> void:
	leave()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	leave()
	server_closed.emit()


func _on_peer_disconnected(id: int) -> void:
	if server != null and players.has(id):
		server.player_left(id)
		players.erase(id)
		broadcast_players()
	states.erase(id)


func _clean_name(pname: String) -> String:
	pname = pname.strip_edges().left(20)
	if pname == "":
		pname = "Survivant"
	return pname


func _name_taken(pname: String) -> bool:
	for id in players:
		if players[id]["name"] == pname:
			return true
	return false


## Hôte : inscrit un joueur et renvoie ses données sauvegardées.
func _add_player(id: int, pname: String, profil: Dictionary) -> Dictionary:
	var pdata: Dictionary = server.player_data(pname, profil)
	players[id] = {"name": pname, "weapon": server.weapon_of(pdata), "dead": float(pdata["hp"]) <= 0.0}
	players[id]["vu"] = server.look_of(id, pdata)
	if pdata.get("pos") != null:
		states[id] = {"pos": pdata["pos"], "yaw": 0.0, "pitch": 0.0, "speed": 0.0, "crouch": false}
	server._send_status.call_deferred(id)
	return pdata


@rpc("any_peer", "call_remote", "reliable")
func _register(pname: String, profil: Dictionary) -> void:
	if server == null:
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		return
	pname = _clean_name(pname)
	while _name_taken(pname):
		pname += "'"
	var pdata := _add_player(id, pname, profil)
	var depart: Variant = pdata.get("pos")
	_furniture_all.rpc_id(id, meubles)    # avant l'accueil : le monde se bâtit avec les meubles là où ils sont
	_lamps_all.rpc_id(id, lampes.keys())
	_cars_all.rpc_id(id, autos)           # … et les voitures là où on les a laissées
	_welcome.rpc_id(id, players, world_items, doors, windows, ruins, depart if depart != null else Vector3.INF)
	_clock.rpc_id(id, server.time, server.phase, server.meteo, time_rate, flags)
	broadcast_players()


@rpc("authority", "call_remote", "reliable")
func _welcome(all_players: Dictionary, items: Dictionary, all_doors: Dictionary, all_windows: Dictionary, all_ruins: Dictionary, depart: Vector3) -> void:
	players = all_players
	world_items = items
	doors = all_doors
	windows = all_windows
	ruins = all_ruins
	actors = {}
	my_name = players[my_id()]["name"]
	if depart != Vector3.INF:
		states[my_id()] = {"pos": depart, "yaw": 0.0, "pitch": 0.0, "speed": 0.0, "crouch": false}
	started.emit()


@rpc("authority", "call_local", "reliable")
func _players(all_players: Dictionary) -> void:
	players = all_players
	players_changed.emit()


# --- Positions des joueurs ---

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, pitch: float, speed: float, crouch: bool) -> void:
	if not pos.is_finite() or not is_finite(yaw) or not is_finite(pitch) or not is_finite(speed):
		return    # une place qui n'en est pas une fausserait toutes les distances
	states[multiplayer.get_remote_sender_id()] = {"pos": pos, "yaw": yaw, "pitch": pitch, "speed": speed, "crouch": crouch}


# --- Demandes reçues par l'hôte ---

@rpc("any_peer", "call_remote", "reliable")
func _request(methode: String, args: Array) -> void:
	if server == null or not REQUESTS.has(methode):
		return
	var callable := Callable(server, methode)
	# Le nombre et le genre des arguments viennent d'un autre joueur : on ne fait rien s'ils ne collent pas.
	if args.size() != callable.get_argument_count() - 1 or not args_fit(_types_of(methode), args):
		return
	if server.refuses(multiplayer.get_remote_sender_id(), methode):
		return
	callable.callv([multiplayer.get_remote_sender_id()] + args)


var _genres: Dictionary = {}   # demande -> genres (TYPE_…) de ses arguments, après l'id du joueur

## Les genres des arguments qu'attend cette demande, lus une fois dans server.gd.
func _types_of(methode: String) -> Array:
	if _genres.is_empty():
		for m: Dictionary in (server.get_script() as Script).get_script_method_list():
			if REQUESTS.has(m["name"]):
				var genres := []
				for a: Dictionary in (m["args"] as Array).slice(1):
					genres.append(int(a["type"]))
				_genres[m["name"]] = genres
	return _genres.get(methode, [])


## Vrai si ces arguments, venus d'un autre joueur, ont le genre attendu ("genres" : un TYPE_…
## par argument ; TYPE_NIL : n'importe lequel). Un nombre vaut pour un autre nombre ; un nombre
## ou un vecteur qui n'est pas fini (inf, nan) est refusé, comme un texte démesuré.
static func args_fit(genres: Array, args: Array) -> bool:
	if genres.size() != args.size():
		return false
	const NOMBRES := [TYPE_BOOL, TYPE_INT, TYPE_FLOAT]
	for i in args.size():
		var recu := typeof(args[i])
		var voulu := int(genres[i])
		if voulu != TYPE_NIL and recu != voulu and not (NOMBRES.has(voulu) and NOMBRES.has(recu)):
			return false
		match recu:
			TYPE_FLOAT:
				if not is_finite(args[i]):
					return false
			TYPE_VECTOR3:
				if not (args[i] as Vector3).is_finite():
					return false
			TYPE_STRING:
				if (args[i] as String).length() > 64:
					return false
			TYPE_ARRAY:
				if (args[i] as Array).size() > 64:
					return false
	return true


# --- Annonces reçues par les joueurs ---

@rpc("authority", "call_local", "reliable")
func _item_added(item_id: int, type: String, pos: Vector3, etat: Dictionary) -> void:
	if server == null:
		world_items[item_id] = {"type": type, "pos": pos, "etat": etat}
	item_added.emit(item_id)


@rpc("authority", "call_local", "reliable")
func _item_removed(item_id: int) -> void:
	world_items.erase(item_id)
	item_removed.emit(item_id)


@rpc("authority", "call_remote", "reliable")
func _status(items: Array, fiche: Dictionary) -> void:
	var previous := health
	inventory = items
	status = fiche
	health = int(fiche["hp"])
	inventory_changed.emit()
	status_changed.emit()
	if health != previous:
		health_changed.emit(previous)


@rpc("authority", "call_local", "reliable")
func _notice(text: String) -> void:
	notice.emit(text)


@rpc("authority", "call_remote", "reliable")
func _radio(text: String, alerte: bool) -> void:
	radio.emit(text, alerte)


@rpc("authority", "call_local", "reliable")
func _player_event(peer: int, kind: String) -> void:
	player_event.emit(peer, kind)


@rpc("authority", "call_remote", "unreliable_ordered")
func _actors(ids: PackedInt32Array, kinds: PackedByteArray, modes: PackedByteArray, pos: PackedVector3Array, yaws: PackedFloat32Array) -> void:
	var vus := {}
	for i in ids.size():
		var id := ids[i]
		vus[id] = true
		var kind: String = KINDS[kinds[i]]
		var mode: String = MODES[modes[i] & 127]
		if actors.has(id):
			var a: Dictionary = actors[id]
			a["kind"] = kind
			a["pos"] = pos[i]
			a["yaw"] = yaws[i]
			a["mode"] = mode
			a["rampe"] = modes[i] >= 128
		else:
			actors[id] = {"id": id, "kind": kind, "pos": pos[i], "yaw": yaws[i], "mode": mode, "rampe": modes[i] >= 128}
	for id in actors.keys():
		if not vus.has(id):
			actors.erase(id)


@rpc("authority", "call_local", "reliable")
func _actor_event(actor_id: int, kind: String) -> void:
	actor_event.emit(actor_id, kind)


@rpc("authority", "call_local", "reliable")
func _world_event(kind: String, pos: Vector3, data: Dictionary) -> void:
	world_event.emit(kind, pos, data)


@rpc("authority", "call_local", "reliable")
func _door(door_id: int, d: Dictionary) -> void:
	if server == null:
		doors[door_id] = d
	door_changed.emit(door_id)


@rpc("authority", "call_local", "reliable")
func _window(window_id: int, w: Dictionary) -> void:
	if server == null:
		windows[window_id] = w
	window_changed.emit(window_id)


@rpc("authority", "call_local", "reliable")
func _lamps(leves: Array, baisses: Array) -> void:
	if server == null:
		for id: int in leves:
			lampes[id] = true
		for id: int in baisses:
			lampes.erase(id)
	lamps_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _lamps_all(leves: Array) -> void:
	lampes = {}
	for id: int in leves:
		lampes[id] = true
	lamps_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _furniture_all(all: Dictionary) -> void:
	meubles = all


@rpc("authority", "call_local", "reliable")
func _furniture(key: int, m: Dictionary, poses: Dictionary) -> void:
	if server == null:
		meubles[key] = m
		for id in poses:
			if world_items.has(id):
				world_items[id]["pos"] = poses[id]
	furniture_changed.emit(key)
	for id in poses:
		item_moved.emit(int(id))


@rpc("authority", "call_remote", "reliable")
func _cars_all(all: Dictionary) -> void:
	autos = all


@rpc("authority", "call_local", "reliable")
func _car(key: int, car: Dictionary) -> void:
	if server == null:
		autos[key] = car
	car_changed.emit(key)


@rpc("authority", "call_remote", "unreliable_ordered")
func _cars_moving(keys: PackedInt32Array, pos: PackedVector3Array, yaws: PackedFloat32Array, vs: PackedFloat32Array) -> void:
	for i in keys.size():
		if autos.has(keys[i]):
			autos[keys[i]]["pos"] = pos[i]
			autos[keys[i]]["yaw"] = yaws[i]
			autos[keys[i]]["v"] = vs[i]


@rpc("authority", "call_remote", "reliable")
func _climb(to: Vector3, seconds: float) -> void:
	climbed.emit(to, seconds)


@rpc("authority", "call_local", "reliable")
func _ruins(all: Dictionary) -> void:
	if server == null:
		ruins = all
	ruins_changed.emit()


@rpc("authority", "call_local", "reliable")
func _clock(t: float, p: String, m: String, rate: float, f: Dictionary) -> void:
	time = t
	phase = p
	meteo = m
	time_rate = rate
	if server == null:
		flags = f
	clock_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _died(text: String) -> void:
	died.emit(text)


@rpc("authority", "call_remote", "reliable")
func _respawn(pos: Vector3) -> void:
	respawned.emit(pos)


@rpc("authority", "call_remote", "reliable")
func _crafted(ok: bool, recipe: String) -> void:
	crafted.emit(ok, recipe)


@rpc("authority", "call_remote", "reliable")
func _store(data: Dictionary) -> void:
	store = data
	store_changed.emit()
