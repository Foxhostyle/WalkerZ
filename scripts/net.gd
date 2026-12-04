extends Node
## Réseau et état partagé de la partie.
## Les joueurs envoient des demandes à l'hôte ; l'hôte décide (voir server.gd),
## puis annonce le résultat à tout le monde.

const Tenue := preload("res://scripts/tenue.gd")
const Layout := preload("res://scripts/layout.gd")

signal started
signal connection_failed
signal server_closed
signal players_changed
signal item_added(item_id: int)
signal item_removed(item_id: int)
signal inventory_changed
signal health_changed(previous: int)
signal body_changed
signal opening_changed(opening_id: int)
signal container_changed(container_id: int)
signal fire_changed(fire_id: int)
signal opening_moving(opening_id: int, to_open: bool, seconds: float)  # une porte qu'on manœuvre doucement
signal notice(text: String)
signal player_attacked(peer: int)
signal zombie_event(zombie_id: int, kind: String)
signal zombie_added(zombie_id: int)
signal zombie_removed(zombie_id: int)
signal respawned
signal animal_added(animal_id: int)
signal animal_removed(animal_id: int)
signal animal_event(animal_id: int, kind: String)
signal piste_changed

const MAX_CLIENTS := 5  # 6 joueurs avec l'hôte

var port := 24565
var my_name := "Survivant"
var my_tenue := {}                # ma tenue, choisie dans le menu (scripts/tenue.gd)
var save_file := "user://monde.sav"

var players: Dictionary = {}      # id réseau -> {name, weapon, dead, tenue}
var world_items: Dictionary = {}  # id d'objet -> {type, pos} : objets posés dans le monde
var inventory: Array = []         # mes objets : {uid, type, slot, x, y, rot}
var health := 100
var body: Dictionary = {}       # mon corps : soif, faim, sang, plaies (voir corps.gd)
var states: Dictionary = {}       # id réseau -> {pos, yaw, pitch, speed}
var zombies: Dictionary = {}      # id de zombie -> {pos, yaw, mode}
var animals: Dictionary = {}     # id d'animal -> {espece, pos, yaw, mode, piste} : le gibier alentour (voir faune.gd)
var rain := false                 # il pleut
var fires: Dictionary = {}        # id de feu -> {pos, reste} : les feux de camp allumés
var robot := false                # ce joueur est piloté par un programme (voir robot.gd)
var clock := 0.0                  # temps de jeu écoulé (s) : il s'arrête quand la partie est figée
var start_day := 0.0              # pour essayer : jour de jeu auquel faire démarrer le monde (option --jour)
var age := 0.0                    # âge du monde (s), pour savoir ce qui est avarié
var containers: Dictionary = {}   # id de meuble -> vrai s'il a déjà été fouillé
var moving: Dictionary = {}       # id de porte -> heure (ms) de fin de la manœuvre douce en cours
var openings: Dictionary = {}     # id d'ouverture -> état d'une porte ou d'une fenêtre (voir layout.gd)

var server: Node = null   # logique de l'hôte ; absent chez les autres joueurs
var world: Node3D = null  # le monde 3D, une fois la partie lancée


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func _process(delta: float) -> void:
	clock += delta


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and server != null:
		server.save()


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
	add_child(server)
	if new_world or not server.load_world():
		server.new_world()
	if start_day > 0.0 and server.age < start_day * 3600.0:
		server.age = start_day * 3600.0
		server.wave = int(start_day) - 1   # la vague du jour arrive tout de suite
	world_items = server.items
	zombies = server.zombies
	openings = server.openings
	containers = server.searched
	fires = server.fires
	my_name = _clean_name(my_name)
	_add_player(1, my_name, my_tenue)
	server._abonner(1, Layout.player_spawn(1))   # ce qui entoure le point de départ existe d'emblée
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
	health = 100
	body = {}
	states = {}
	zombies = {}
	animals = {}
	openings = {}
	containers = {}
	fires = {}
	rain = false


# --- Ce que chaque joueur envoie ---

## "crouched" : accroupi, donc plus bas et plus difficile à voir.
func send_state(pos: Vector3, yaw: float, pitch: float, speed: float, crouched := false) -> void:
	states[my_id()] = {"pos": pos, "yaw": yaw, "pitch": pitch, "speed": speed, "crouched": crouched}
	_state.rpc(pos, yaw, pitch, speed, crouched)


## Atterrissage brutal : l'hôte décide des dégâts.
func request_fall(speed: float) -> void:
	if server != null:
		server.fall(1, speed)
	else:
		_req_fall.rpc_id(1, speed)


func request_pickup(item_id: int) -> void:
	if server != null:
		server.pickup(1, item_id)
	else:
		_req_pickup.rpc_id(1, item_id)


## Déplace un objet de l'inventaire : slot "sac" (case x, y, pivoté ou non) ou "main".
func request_move(uid: int, slot: String, x: int, y: int, rot: bool) -> void:
	if server != null:
		server.move_item(1, uid, slot, x, y, rot)
	else:
		_req_move.rpc_id(1, uid, slot, x, y, rot)


func request_use(uid: int) -> void:
	if server != null:
		server.use_item(1, uid)
	else:
		_req_use.rpc_id(1, uid)


func request_drop(uid: int) -> void:
	if server != null:
		server.drop_item(1, uid)
	else:
		_req_drop.rpc_id(1, uid)


func request_attack() -> void:
	if server != null:
		server.attack(1)
	else:
		_req_attack.rpc_id(1)


## Agir sur une porte ou une fenêtre : "basculer", "verrouiller", "forcer", "casser",
## "barricader", "arracher", "franchir".
func request_opening(opening_id: int, action: String) -> void:
	if server != null:
		server.opening_action(1, opening_id, action)
	else:
		_req_opening.rpc_id(1, opening_id, action)


## Se coucher (dans le lit visé, ou par terre avec -1), ou se relever.
func request_sleep(asleep: bool, lit_id := -1) -> void:
	if server != null:
		server.set_asleep(1, asleep, lit_id)
	else:
		_req_sleep.rpc_id(1, asleep, lit_id)


## Allumer ou éteindre sa lampe torche.
func request_torch(on: bool) -> void:
	if server != null:
		server.set_torch(1, on)
	else:
		_req_torch.rpc_id(1, on)


## Se servir d'un robinet : remplir une bouteille vide, ou boire.
func request_tap(meuble_id: int) -> void:
	if server != null:
		server.tap(1, meuble_id)
	else:
		_req_tap.rpc_id(1, meuble_id)


## Fouiller un meuble : ce qu'il contient apparaît dessus ou devant.
func request_search(container_id: int) -> void:
	if server != null:
		server.search(1, container_id)
	else:
		_req_search.rpc_id(1, container_id)


func request_respawn() -> void:
	if server != null:
		server.respawn(1)
	else:
		_req_respawn.rpc_id(1)


# --- Ce que l'hôte annonce ---

func broadcast_players() -> void:
	_players.rpc(players)


## Hôte : annonce quelque chose chez soi et chez les seuls joueurs abonnés à cet endroit
## (voir server.gd, "Ce que chacun reçoit"). Le reste de la carte n'en entend pas parler.
func _autour(pos: Vector3, method: String, args: Array) -> void:
	callv(method, args)
	for peer: int in server.abonnes_a(pos):
		callv("rpc_id", [peer, method] + args)


func broadcast_item_added(item_id: int, type: String, pos: Vector3) -> void:
	_autour(pos, "_item_added", [item_id, type, pos])


func broadcast_item_removed(item_id: int, pos: Vector3) -> void:
	_autour(pos, "_item_removed", [item_id])


## Hôte : envoie à un joueur ce que contient une dalle où il vient d'entrer.
func send_dalle(peer: int, dalle: Vector2i, items: Dictionary, ouvertures: Dictionary, fouilles: Array) -> void:
	_dalle.rpc_id(peer, dalle, items, ouvertures, fouilles)


## Hôte : ce joueur s'est éloigné d'une dalle, il peut l'oublier.
func send_dalle_oubliee(peer: int, dalle: Vector2i) -> void:
	_dalle_oubliee.rpc_id(peer, dalle)


func broadcast_player_attack(peer: int) -> void:
	_player_attacked.rpc(peer)


func send_inventory(peer: int, items: Array, hp: int) -> void:
	_to_peer(peer, "_inventory", [items, hp])


## L'état du corps d'un joueur, envoyé à lui seul.
func send_body(peer: int, corps: Dictionary, hp: int, world_age := -1.0) -> void:
	_to_peer(peer, "_body", [corps, hp, world_age, server.rain if server != null else false])


## Un feu de camp s'allume, change ou s'éteint (reste à 0).
func broadcast_fire(fire_id: int, pos: Vector3, reste: float) -> void:
	_fire.rpc(fire_id, pos, reste)


## Agir sur un feu : "nourrir" (y mettre une planche) ou "bouillir" (une bouteille d'eau du robinet).
func request_fire(fire_id: int, action: String) -> void:
	if server != null:
		server.fire_action(1, fire_id, action)
	else:
		_req_fire.rpc_id(1, fire_id, action)


func request_butcher(animal_id: int) -> void:
	if server != null:
		server.faune.depecer(my_id(), animal_id)
	else:
		_req_butcher.rpc_id(1, animal_id)


func send_animal_event(animal_id: int, kind: String) -> void:
	_animal_event(animal_id, kind)
	for peer: int in server.faune.vus:
		if server.faune.vus[peer].has(animal_id) and multiplayer.get_peers().has(peer):
			_animal_event.rpc_id(peer, animal_id, kind)


func send_respawn(peer: int) -> void:
	_to_peer(peer, "_respawn", [])


func notify(peer: int, text: String) -> void:
	_to_peer(peer, "_notice", [text])


func notify_all(text: String) -> void:
	_notice.rpc(text)


func send_zombie_state(zombie_id: int, pos: Vector3, yaw: float, mode: String) -> void:
	for peer: int in server.vus:
		if server.vus[peer].has(zombie_id):
			_zombie_state.rpc_id(peer, zombie_id, pos, yaw, mode)


## Un son que tout le monde doit entendre, à un endroit du monde (toux, cri, objet ramassé).
func broadcast_sound(event: String, pos: Vector3, gain := 0.0) -> void:
	_autour(pos, "_sound", [event, pos, gain])


func broadcast_opening_moving(opening_id: int, to_open: bool, seconds: float) -> void:
	_autour(Layout.batiments()[opening_id / 10]["c"], "_opening_moving", [opening_id, to_open, seconds])


func broadcast_container(container_id: int) -> void:
	_autour(Layout.batiments()[container_id / 20]["c"], "_container", [container_id])


func broadcast_opening(opening_id: int, state: Dictionary) -> void:
	_autour(Layout.batiments()[opening_id / 10]["c"], "_opening", [opening_id, state])


## Un zombie prend corps chez l'hôte. Les autres joueurs ne l'apprennent que s'il est près d'eux.
func broadcast_zombie_added(zombie_id: int, _data: Dictionary) -> void:
	zombie_added.emit(zombie_id)
	server.montrer_zombies()


## Un zombie sort du monde visible : trop loin de tous, l'hôte ne le suit plus que de loin.
func broadcast_zombie_removed(zombie_id: int) -> void:
	for peer: int in server.vus:
		if server.vus[peer].erase(zombie_id) and multiplayer.get_peers().has(peer):
			_zombie_removed.rpc_id(peer, zombie_id)
	zombie_removed.emit(zombie_id)


func send_zombie_event(zombie_id: int, kind: String) -> void:
	_zombie_event(zombie_id, kind)
	for peer: int in server.vus:
		if server.vus[peer].has(zombie_id) and multiplayer.get_peers().has(peer):
			_zombie_event.rpc_id(peer, zombie_id, kind)


## Envoie un message à un seul joueur, qui peut être l'hôte lui-même.
func _to_peer(peer: int, method: String, args: Array) -> void:
	if peer == my_id():
		callv(method, args)
	elif multiplayer.get_peers().has(peer):
		callv("rpc_id", [peer, method] + args)


# --- Connexion ---

func _on_connected() -> void:
	_register.rpc_id(1, my_name, my_tenue)


func _on_connection_failed() -> void:
	leave()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	leave()
	server_closed.emit()


func _on_peer_disconnected(id: int) -> void:
	states.erase(id)
	if server != null and players.has(id):
		players.erase(id)
		broadcast_players()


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
func _add_player(id: int, pname: String, tenue: Dictionary) -> Dictionary:
	var pdata: Dictionary = server.player_data(pname)
	players[id] = {"name": pname, "weapon": server.weapon_of(pdata), "dead": int(pdata["hp"]) <= 0,
			"tenue": Tenue.nettoyer(tenue, hash(pname)), "torch": false, "asleep": false}
	if id == 1:
		inventory = pdata["items"]
		health = int(pdata["hp"])
		body = pdata["corps"]
	return pdata


@rpc("any_peer", "call_remote", "reliable")
func _register(pname: String, tenue: Dictionary) -> void:
	if server == null:
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		return
	pname = _clean_name(pname)
	while _name_taken(pname):
		pname += "'"
	var pdata := _add_player(id, pname, tenue)
	# Il ne reçoit pas le monde entier : seulement, dans la foulée, ce qui l'entoure.
	_welcome.rpc_id(id, players, {}, {}, {}, {}, pdata["items"], int(pdata["hp"]))
	server.accueillir(id)
	send_body(id, pdata["corps"], int(pdata["hp"]))
	for fire_id: int in fires:
		_fire.rpc_id(id, fire_id, fires[fire_id]["pos"], fires[fire_id]["reste"])
	broadcast_players()


@rpc("authority", "call_remote", "reliable")
func _welcome(all_players: Dictionary, items: Dictionary, zombie_states: Dictionary, opening_states: Dictionary, searched: Dictionary, inv: Array, hp: int) -> void:
	containers = searched
	players = all_players
	world_items = items
	zombies = zombie_states
	openings = opening_states
	inventory = inv
	health = hp
	my_name = players[my_id()]["name"]
	started.emit()


## Ce que contient une dalle où l'on vient d'entrer : objets posés, état des portes et des
## fenêtres, meubles déjà fouillés.
@rpc("authority", "call_remote", "reliable")
func _dalle(_dalle_recue: Vector2i, items: Dictionary, ouvertures: Dictionary, fouilles: Array) -> void:
	for id: int in items:
		world_items[id] = items[id]
		item_added.emit(id)
	for id: int in ouvertures:
		openings[id] = ouvertures[id]
		opening_changed.emit(id)
	for id: int in fouilles:
		containers[id] = true
		container_changed.emit(id)


## On s'est éloigné d'une dalle : on oublie ce qu'elle contenait. On le réapprendra en revenant.
@rpc("authority", "call_remote", "reliable")
func _dalle_oubliee(dalle: Vector2i) -> void:
	for id: int in world_items.keys():
		var pos: Vector3 = world_items[id]["pos"]
		if Layout.dalle_de(pos.x, pos.z) == dalle:
			world_items.erase(id)
			item_removed.emit(id)
	for index: int in Layout.batiments_dalle(dalle):
		for o: Dictionary in Layout.ouvertures(index):
			openings.erase(int(o["id"]))
		for m: Dictionary in Layout.meubles(index):
			containers.erase(int(m["id"]))


@rpc("authority", "call_local", "reliable")
func _players(all_players: Dictionary) -> void:
	players = all_players
	players_changed.emit()


# --- Positions des joueurs ---

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, pitch: float, speed: float, crouched: bool) -> void:
	states[multiplayer.get_remote_sender_id()] = {"pos": pos, "yaw": yaw, "pitch": pitch, "speed": speed, "crouched": crouched}


# --- Demandes reçues par l'hôte ---

@rpc("any_peer", "call_remote", "reliable")
func _req_pickup(item_id: int) -> void:
	if server != null:
		server.pickup(multiplayer.get_remote_sender_id(), item_id)


@rpc("any_peer", "call_remote", "reliable")
func _req_move(uid: int, slot: String, x: int, y: int, rot: bool) -> void:
	if server != null:
		server.move_item(multiplayer.get_remote_sender_id(), uid, slot, x, y, rot)


@rpc("any_peer", "call_remote", "reliable")
func _req_use(uid: int) -> void:
	if server != null:
		server.use_item(multiplayer.get_remote_sender_id(), uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_drop(uid: int) -> void:
	if server != null:
		server.drop_item(multiplayer.get_remote_sender_id(), uid)


@rpc("any_peer", "call_remote", "reliable")
func _req_attack() -> void:
	if server != null:
		server.attack(multiplayer.get_remote_sender_id())


@rpc("any_peer", "call_remote", "reliable")
func _req_opening(opening_id: int, action: String) -> void:
	if server != null:
		server.opening_action(multiplayer.get_remote_sender_id(), opening_id, action)


@rpc("any_peer", "call_remote", "reliable")
func _req_fire(fire_id: int, action: String) -> void:
	if server != null:
		server.fire_action(multiplayer.get_remote_sender_id(), fire_id, action)


@rpc("authority", "call_local", "reliable")
func _fire(fire_id: int, pos: Vector3, reste: float) -> void:
	if reste <= 0.0:
		fires.erase(fire_id)
	else:
		fires[fire_id] = {"pos": pos, "reste": reste}
	fire_changed.emit(fire_id)


@rpc("any_peer", "call_remote", "reliable")
func _req_sleep(asleep: bool, lit_id: int) -> void:
	if server != null:
		server.set_asleep(multiplayer.get_remote_sender_id(), asleep, lit_id)


@rpc("any_peer", "call_remote", "reliable")
func _req_torch(on: bool) -> void:
	if server != null:
		server.set_torch(multiplayer.get_remote_sender_id(), on)


@rpc("any_peer", "call_remote", "reliable")
func _req_tap(meuble_id: int) -> void:
	if server != null:
		server.tap(multiplayer.get_remote_sender_id(), meuble_id)


@rpc("any_peer", "call_remote", "reliable")
func _req_search(container_id: int) -> void:
	if server != null:
		server.search(multiplayer.get_remote_sender_id(), container_id)


@rpc("any_peer", "call_remote", "reliable")
func _req_fall(speed: float) -> void:
	if server != null:
		server.fall(multiplayer.get_remote_sender_id(), speed)


@rpc("any_peer", "call_remote", "reliable")
func _req_respawn() -> void:
	if server != null:
		server.respawn(multiplayer.get_remote_sender_id())


# --- Annonces reçues par les joueurs ---

@rpc("authority", "call_local", "reliable")
func _item_added(item_id: int, type: String, pos: Vector3) -> void:
	# Chez l'hôte, la liste est celle du serveur : l'objet y est déjà, avec son état.
	if not world_items.has(item_id):
		world_items[item_id] = {"type": type, "pos": pos}
	item_added.emit(item_id)


@rpc("authority", "call_local", "reliable")
func _item_removed(item_id: int) -> void:
	world_items.erase(item_id)
	item_removed.emit(item_id)


@rpc("authority", "call_remote", "reliable")
func _inventory(items: Array, hp: int) -> void:
	var previous := health
	inventory = items
	health = hp
	inventory_changed.emit()
	if hp != previous:
		health_changed.emit(previous)


@rpc("authority", "call_remote", "reliable")
func _body(corps: Dictionary, hp: int, world_age: float, raining: bool) -> void:
	rain = raining
	if world_age >= 0.0:
		age = world_age
	var previous := health
	body = corps
	health = hp
	body_changed.emit()
	if hp != previous:
		health_changed.emit(previous)


@rpc("authority", "call_local", "reliable")
func _container(container_id: int) -> void:
	containers[container_id] = true
	container_changed.emit(container_id)


@rpc("authority", "call_local", "reliable")
func _opening(opening_id: int, state: Dictionary) -> void:
	openings[opening_id] = state
	opening_changed.emit(opening_id)


@rpc("authority", "call_local", "unreliable")
func _sound(event: String, pos: Vector3, gain: float) -> void:
	Sons.jouer(event, pos, gain)


@rpc("authority", "call_local", "reliable")
func _opening_moving(opening_id: int, to_open: bool, seconds: float) -> void:
	moving[opening_id] = Time.get_ticks_msec() + int(seconds * 1000.0)
	opening_moving.emit(opening_id, to_open, seconds)


@rpc("authority", "call_local", "reliable")
func _notice(text: String) -> void:
	notice.emit(text)


@rpc("authority", "call_local", "reliable")
func _player_attacked(peer: int) -> void:
	player_attacked.emit(peer)


@rpc("authority", "call_remote", "unreliable_ordered")
func _zombie_state(zombie_id: int, pos: Vector3, yaw: float, mode: String) -> void:
	# Un zombie mort le reste : on ignore un message de position arrivé en retard.
	if zombies.has(zombie_id) and zombies[zombie_id]["mode"] == "dead":
		return
	if not zombies.has(zombie_id):
		return  # pas encore annoncé : son arrivée va suivre
	var z: Dictionary = zombies[zombie_id]   # on garde ce qu'on sait d'autre (son genre, son crâne)
	z["pos"] = pos
	z["yaw"] = yaw
	z["mode"] = mode


@rpc("authority", "call_remote", "reliable")
func _zombie_added(zombie_id: int, data: Dictionary) -> void:
	zombies[zombie_id] = data
	zombie_added.emit(zombie_id)


@rpc("authority", "call_remote", "reliable")
func _zombie_removed(zombie_id: int) -> void:
	zombies.erase(zombie_id)
	zombie_removed.emit(zombie_id)


@rpc("authority", "call_local", "reliable")
func _zombie_event(zombie_id: int, kind: String) -> void:
	if kind == "die" and zombies.has(zombie_id):
		zombies[zombie_id]["mode"] = "dead"
	zombie_event.emit(zombie_id, kind)


# --- Le gibier ---

@rpc("any_peer", "call_remote", "reliable")
func _req_butcher(animal_id: int) -> void:
	if server != null:
		server.faune.depecer(multiplayer.get_remote_sender_id(), animal_id)


@rpc("authority", "call_remote", "reliable")
func _animal_added(animal_id: int, data: Dictionary) -> void:
	animals[animal_id] = data
	animal_added.emit(animal_id)
	piste_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _animal_removed(animal_id: int) -> void:
	animals.erase(animal_id)
	animal_removed.emit(animal_id)
	piste_changed.emit()


@rpc("authority", "call_remote", "unreliable_ordered")
func _animal_state(animal_id: int, pos: Vector3, yaw: float, mode: String) -> void:
	if not animals.has(animal_id) or animals[animal_id]["mode"] == "mort":
		return
	var a: Dictionary = animals[animal_id]
	a["pos"] = pos
	a["yaw"] = yaw
	a["mode"] = mode


## Une empreinte ou une goutte de sang de plus sur la piste d'un animal.
@rpc("authority", "call_remote", "reliable")
func _animal_trace(animal_id: int, trace: Array) -> void:
	if animals.has(animal_id):
		(animals[animal_id]["piste"] as Array).append(trace)
		piste_changed.emit()


## Les "n" plus vieilles traces d'une piste se sont effacées.
@rpc("authority", "call_remote", "reliable")
func _animal_coupe(animal_id: int, n: int) -> void:
	if animals.has(animal_id):
		animals[animal_id]["piste"] = (animals[animal_id]["piste"] as Array).slice(n)
		piste_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _animal_event(animal_id: int, kind: String) -> void:
	if kind == "meurt" and animals.has(animal_id):
		animals[animal_id]["mode"] = "mort"
	animal_event.emit(animal_id, kind)


@rpc("authority", "call_remote", "reliable")
func _respawn() -> void:
	respawned.emit()
