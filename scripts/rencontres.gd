extends RefCounted
## Les rencontres entre un joueur et les habitants, côté hôte : s'arrêter pour écouter, encaisser
## un coup, se défendre ou fuir, reculer devant une arme, voir frapper quelqu'un. Vaut avant
## comme après l'annonce. Les règles sont dans sim/gens.gd ; ce que pense un survivant (confiance,
## échanges, avertissements) reste dans habitants.gd.

const Gens := preload("res://scripts/sim/gens.gd")
const Survivors := preload("res://scripts/sim/survivors.gd")
const Layout := preload("res://scripts/layout.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Grid := preload("res://scripts/grid.gd")
const Firearms := preload("res://scripts/sim/firearms.gd")
const Population := preload("res://scripts/sim/population.gd")

var srv: Node                    # l'hôte (server.gd)
var _ecoutent: Dictionary = {}   # id -> heure (ms) à laquelle il en aura assez
var _fuient: Dictionary = {}     # id -> {"qui": pseudo ou "", "de": d'où vient la peur}
var _mains: Dictionary = {}      # id -> heure (ms) avant laquelle il ne relève pas les mains


func _init(serveur: Node) -> void:
	srv = serveur


# --- Parler ---

## Un joueur lui parle : il s'arrête et se tourne vers lui, s'il en a le temps.
func listen(a: Dictionary, peer: int) -> void:
	var s := Gens.listens(a)
	if s <= 0.0 or not Net.players.has(peer):
		return
	a["parle"] = s * Gens.REEL
	a["parle_a"] = Net.players[peer]["name"]
	_ecoutent[int(a["id"])] = Time.get_ticks_msec() + 25000
	Net.broadcast_actor_event(int(a["id"]), "parle")


## Ce qu'il lance en fuyant ; vrai s'il n'a pas le temps d'en dire plus.
func hail(a: Dictionary, peer: int) -> bool:
	if not a["mode"] in ["flee", "terre"] or not _fuient.has(int(a["id"])):
		return false
	srv.habitants._say(peer, a, "fuite")
	return true


# --- Les coups ---

## Il vient de prendre un coup de ce joueur, et il vit encore.
func hurt(a: Dictionary, peer: int) -> void:
	var id := int(a["id"])
	var pseudo: String = Net.players[peer]["name"]
	var ppos: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else a["pos"]
	a.erase("parle")
	a.erase("recule")
	a.erase("dort")
	var node: Node = Net.world.actor_node(id) if Net.world != null else null
	if node != null:
		node.flinch(ppos)
	if float(a["cri"]) <= 0.0:
		a["cri"] = 90.0
		srv.pop.events.append({"type": "cri", "id": id})
	if Gens.respond(a, Population.CIVIL_HP, _a_feu(peer)) == "defendre":
		_defend(a, pseudo)
	else:
		flee(a, ppos, pseudo)


## D'autres ont vu : ils viennent aider, ou s'enfuient, et ne l'oublieront pas.
func seen(victime: Dictionary, peer: int) -> void:
	if not Net.states.has(peer) or Net.world == null:
		return
	var pseudo: String = Net.players[peer]["name"]
	var ppos: Vector3 = Net.states[peer]["pos"]
	var aides := 0
	for a: Dictionary in Horde.grid_near(srv.pop._grille, "civil", victime["pos"], Gens.TEMOIN_VOIT):
		if a["kind"] != "civil" or int(a["id"]) == int(victime["id"]) or a["mode"] in ["dead", "sleep"] or a.get("etat", "") == "agresse":
			continue
		if _fuient.has(int(a["id"])) or a.get("suit", "") == pseudo or (a["pos"] as Vector3).distance_to(victime["pos"]) > Gens.TEMOIN_VOIT:
			continue
		if not srv.habitants._voit(a, victime["pos"]):
			continue
		Survivors.repair(a, srv.graine)
		Survivors.shift(a, pseudo, Gens.TEMOIN_CONF)
		a.erase("parle")
		if aides < Gens.AIDE_MAX and Gens.witness(a, victime, Population.CIVIL_HP, _a_feu(peer)) == "aider":
			aides += 1
			_defend(a, pseudo)
		else:
			flee(a, ppos, pseudo)


## Un coup de feu en pleine vie ordinaire : tout le monde court.
func gunshot(pos: Vector3, peer: int) -> void:
	if srv.phase != "normal":
		return
	for a: Dictionary in Horde.grid_near(srv.pop._grille, "civil", pos, Gens.COUP_DE_FEU):
		if a["kind"] == "civil" and a["corps"] and not a["mode"] in ["dead", "flee"] and a.get("etat", "") != "agresse" \
				and (a["pos"] as Vector3).distance_to(pos) <= Gens.COUP_DE_FEU:
			flee(a, pos, Net.players[peer]["name"] if Net.players.has(peer) else "")


func _a_feu(peer: int) -> bool:
	var pdata: Dictionary = srv._data_of(peer)
	if pdata.is_empty():
		return false
	var tenue := Grid.striking(pdata["items"])
	return not tenue.is_empty() and Firearms.is_gun(tenue["type"])


func _defend(a: Dictionary, pseudo: String) -> void:
	# Le temps de se battre, il lui en veut assez pour ne pas lâcher au bout de deux pas.
	Survivors.shift(a, pseudo, minf(0.0, -45.0 - Survivors.trust(a, pseudo)))
	_fuient.erase(int(a["id"]))
	a["fuite"] = 0.0
	a.erase("but_avant")
	a.erase("suit")
	a["etat"] = "agresse"
	a["proie"] = pseudo
	a["mode"] = "walk"
	srv.habitants._menes[int(a["id"])] = true


## Il détale. "de" : d'où vient la peur ; "pseudo" : de qui.
func flee(a: Dictionary, de: Vector3, pseudo := "") -> void:
	var id := int(a["id"])
	if a.get("etat", "") in ["agresse", "suit", "garde"]:
		srv.habitants._rentre(a)
	a.erase("parle")
	a.erase("recule")
	a.erase("dort")
	if not a.has("but_avant"):
		a["but_avant"] = a["but"]
	a["fuite"] = Survivors.FUITE_JOUEUR
	a["mode"] = "flee"
	a["allure"] = "course"
	_fuient[id] = {"qui": pseudo, "de": de}
	_cours(a, de)


func _cours(a: Dictionary, de: Vector3) -> void:
	var home := Layout.building(int(a.get("home", -1)))
	var but: Vector3
	if home.is_empty():
		but = Gens.flee_to(a["pos"], de)
	else:
		but = Gens.flee_to(a["pos"], de, Layout.doorstep(home, 0.0), Layout.standing_spot(home, int(a["id"])))
	a["but"] = srv.pop._clamp_zone(but)


# --- Une arme pointée ---

func back_off(a: Dictionary, peer: int) -> void:
	a["recule"] = Gens.RECULE * Gens.REEL
	a["parle_a"] = Net.players[peer]["name"]
	a["parle"] = maxf(float(a.get("parle", 0.0)), 4.0 * Gens.REEL)
	_ecoutent[int(a["id"])] = Time.get_ticks_msec() + 25000
	var now := Time.get_ticks_msec()
	if _a_feu(peer) and now > int(_mains.get(int(a["id"]), 0)):
		_mains[int(a["id"])] = now + 4000
		Net.broadcast_actor_event(int(a["id"]), "mains")


# --- Deux fois par seconde ---

func tick() -> void:
	_tick_fuite()
	_tick_ecoute()
	if srv.phase == "normal":
		_tick_mefiance()


func _tick_fuite() -> void:
	for id: int in _fuient.keys():
		var a: Dictionary = srv.pop.actors.get(id, {})
		if a.is_empty() or a["mode"] == "dead" or a["kind"] != "civil" or float(a["fuite"]) <= 0.0:
			_fuient.erase(id)
			continue
		var f: Dictionary = _fuient[id]
		var peer: int = srv.habitants._peer_of(f["qui"]) if f["qui"] != "" else 0
		if peer != 0:
			f["de"] = Net.states[peer]["pos"]
		var pos: Vector3 = a["pos"]
		var d := pos.distance_to(f["de"])
		if not Population._arrived(pos, a["but"]):
			a["mode"] = "flee"
			continue
		var home := Layout.building(int(a.get("home", -1)))
		if not home.is_empty() and Layout.inside(home, pos):
			a["mode"] = "terre"     # chez lui, la porte fermée : il se fait tout petit
			if d < 2.5 and peer != 0 and Gens.dares(a, _a_feu(peer)) and float(a["hp"]) >= Population.CIVIL_HP * Gens.MAL_EN_POINT:
				_defend(a, f["qui"])    # acculé
		elif d < 30.0:
			a["mode"] = "flee"
			_cours(a, f["de"])
		else:
			a["mode"] = "idle"     # assez loin : il souffle, et se retourne


func _tick_ecoute() -> void:
	var now := Time.get_ticks_msec()
	for id: int in _ecoutent.keys():
		var a: Dictionary = srv.pop.actors.get(id, {})
		if a.is_empty() or float(a.get("parle", 0.0)) <= 0.0:
			_ecoutent.erase(id)
			continue
		var peer: int = srv.habitants._peer_of(a.get("parle_a", ""))
		var d := (a["pos"] as Vector3).distance_to(Net.states[peer]["pos"]) if peer != 0 else INF
		if d > Gens.PRES + 1.2 or now > int(_ecoutent[id]):
			a["parle"] = 0.0
		elif d <= Gens.PRES and _regarde(peer, a["pos"]) and Gens.listens(a) >= Gens.ECOUTE:
			a["parle"] = maxf(float(a["parle"]), Gens.RESTE * Gens.REEL)


func _regarde(peer: int, pos: Vector3) -> bool:
	var s: Dictionary = Net.states[peer]
	var vers := pos - (s["pos"] as Vector3)
	vers.y = 0.0
	var yaw := float(s["yaw"])
	return vers.length() < 0.3 or Vector3(-sin(yaw), 0, -cos(yaw)).dot(vers.normalized()) > 0.75


## Avant l'annonce : celui qu'on a déjà frappé ne se laisse plus approcher, et une arme pointée
## fait reculer n'importe qui. (Après, c'est habitants.gd qui s'en charge, avec les tempéraments.)
func _tick_mefiance() -> void:
	for peer in Net.players:
		var pdata: Dictionary = srv._alive(peer)
		if pdata.is_empty() or not Net.states.has(peer) or srv.cheat(peer, "invisible"):
			continue
		var pseudo: String = Net.players[peer]["name"]
		var state: Dictionary = Net.states[peer]
		for a: Dictionary in Horde.grid_near(srv.pop._grille, "civil", state["pos"], Survivors.VOIT):
			if a["kind"] != "civil" or a["mode"] in ["dead", "sleep", "flee", "terre"] or a.get("etat", "") == "agresse" or _fuient.has(int(a["id"])):
				continue
			var d := (a["pos"] as Vector3).distance_to(state["pos"])
			if d > Survivors.VOIT:
				continue
			var menace: bool = srv.habitants._arme(pdata, state, a["pos"])["vise"]
			var craint := (a.get("conf", {}) as Dictionary).has(pseudo) and Survivors.trust(a, pseudo) <= Gens.MEFIE
			if not (menace or (craint and d < 7.0)) or not srv.habitants._voit(a, state["pos"]):
				continue
			if craint or (a.get("temp", "") == "apeure" and _a_feu(peer)):
				srv.habitants._say(peer, a, "fuite")
				flee(a, state["pos"], pseudo)
			elif float(a.get("recule", 0.0)) <= 0.0:
				if float(a.get("parle", 0.0)) <= 0.0:
					srv.habitants._say(peer, a, "menace")
				back_off(a, peer)
