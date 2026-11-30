extends Node
## Réseau et état partagé de la partie.
## Le joueur qui héberge fait autorité : c'est lui qui décide qui ramasse quoi
## et qui sauvegarde le monde. Les objets pris ne reviennent jamais.

signal started
signal connection_failed
signal server_closed
signal names_changed
signal item_taken(item_id: int, by_peer: int)
signal inventory_changed

const PORT := 24565
const MAX_CLIENTS := 5  # 6 joueurs avec l'hôte
const PICKUP_RANGE := 4.0

var my_name := "Survivant"
var save_file := "user://monde.json"

var names: Dictionary = {}      # id réseau -> pseudo
var taken: Dictionary = {}      # id d'objet -> true
var inventory: Dictionary = {}  # mon inventaire : type -> quantité
var states: Dictionary = {}     # id réseau -> {pos, yaw, pitch}
var item_defs: Dictionary = {}  # id d'objet -> {type, pos}, rempli par le monde

var _inventories: Dictionary = {}  # hôte uniquement : pseudo -> inventaire


func _ready() -> void:
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)


func my_id() -> int:
	return multiplayer.get_unique_id()


## Démarre une partie en tant qu'hôte. Renvoie un message d'erreur, ou "" si tout va bien.
func host() -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_server(PORT, MAX_CLIENTS) != OK:
		return "Impossible d'ouvrir le port %d. Une partie tourne déjà ?" % PORT
	multiplayer.multiplayer_peer = peer
	_load()
	my_name = _clean_name(my_name)
	names = {1: my_name}
	if not _inventories.has(my_name):
		_inventories[my_name] = {}
	inventory = _inventories[my_name]
	started.emit()
	return ""


## Rejoint la partie d'un hôte. Renvoie un message d'erreur, ou "" si la connexion est lancée.
func join(ip: String) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, PORT) != OK:
		return "Adresse invalide."
	multiplayer.multiplayer_peer = peer
	return ""


func leave() -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	names = {}
	taken = {}
	inventory = {}
	states = {}
	_inventories = {}


func send_state(pos: Vector3, yaw: float, pitch: float) -> void:
	states[my_id()] = {"pos": pos, "yaw": yaw, "pitch": pitch}
	_state.rpc(pos, yaw, pitch)


func request_pickup(item_id: int) -> void:
	if multiplayer.is_server():
		_do_pickup(1, item_id)
	else:
		_pickup.rpc_id(1, item_id)


# --- Connexion ---

func _on_connected() -> void:
	_register.rpc_id(1, my_name)


func _on_connection_failed() -> void:
	leave()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	leave()
	server_closed.emit()


func _on_peer_disconnected(id: int) -> void:
	states.erase(id)
	if multiplayer.is_server() and names.has(id):
		names.erase(id)
		_names.rpc(names)
		names_changed.emit()


func _clean_name(pname: String) -> String:
	pname = pname.strip_edges().left(20)
	if pname == "":
		pname = "Survivant"
	return pname


@rpc("any_peer", "call_remote", "reliable")
func _register(pname: String) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	pname = _clean_name(pname)
	while pname in names.values():
		pname += "'"
	names[id] = pname
	if not _inventories.has(pname):
		_inventories[pname] = {}
	_welcome.rpc_id(id, taken.keys(), _inventories[pname], names)
	_names.rpc(names)
	names_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _welcome(taken_ids: Array, inv: Dictionary, all_names: Dictionary) -> void:
	taken = {}
	for i in taken_ids:
		taken[int(i)] = true
	inventory = inv
	names = all_names
	my_name = names.get(my_id(), my_name)
	started.emit()


@rpc("authority", "call_remote", "reliable")
func _names(all_names: Dictionary) -> void:
	names = all_names
	names_changed.emit()


# --- Positions des joueurs ---

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _state(pos: Vector3, yaw: float, pitch: float) -> void:
	states[multiplayer.get_remote_sender_id()] = {"pos": pos, "yaw": yaw, "pitch": pitch}


# --- Ramassage ---

@rpc("any_peer", "call_remote", "reliable")
func _pickup(item_id: int) -> void:
	if multiplayer.is_server():
		_do_pickup(multiplayer.get_remote_sender_id(), item_id)


func _do_pickup(peer: int, item_id: int) -> void:
	if taken.has(item_id) or not item_defs.has(item_id):
		return
	if not names.has(peer) or not states.has(peer):
		return
	var player_pos: Vector3 = states[peer]["pos"]
	var item_pos: Vector3 = item_defs[item_id]["pos"]
	if player_pos.distance_to(item_pos) > PICKUP_RANGE:
		return
	taken[item_id] = true
	var inv: Dictionary = _inventories[names[peer]]
	var type: String = item_defs[item_id]["type"]
	inv[type] = int(inv.get(type, 0)) + 1
	_save()
	_item_taken.rpc(item_id, peer)
	item_taken.emit(item_id, peer)
	if peer == 1:
		inventory_changed.emit()
	else:
		_inventory.rpc_id(peer, inv)


@rpc("authority", "call_remote", "reliable")
func _item_taken(item_id: int, by_peer: int) -> void:
	taken[item_id] = true
	item_taken.emit(item_id, by_peer)


@rpc("authority", "call_remote", "reliable")
func _inventory(inv: Dictionary) -> void:
	inventory = inv
	inventory_changed.emit()


# --- Sauvegarde (hôte uniquement) ---

func _save() -> void:
	var f := FileAccess.open(save_file, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % save_file)
		return
	f.store_string(JSON.stringify({"taken": taken.keys(), "inventories": _inventories}, "\t"))


func _load() -> void:
	taken = {}
	_inventories = {}
	if not FileAccess.file_exists(save_file):
		return
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_file))
	if typeof(data) != TYPE_DICTIONARY:
		push_error("Sauvegarde illisible : %s" % save_file)
		return
	for i in data.get("taken", []):
		taken[int(i)] = true
	var invs: Dictionary = data.get("inventories", {})
	for pname in invs:
		var inv := {}
		for type in invs[pname]:
			inv[type] = int(invs[pname][type])
		_inventories[pname] = inv
