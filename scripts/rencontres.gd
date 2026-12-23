extends RefCounted
## Les rencontres entre un joueur et les habitants, côté hôte : s'arrêter pour écouter, encaisser
## un coup, se défendre ou fuir, reculer devant une arme, voir frapper quelqu'un. Vaut avant
## comme après l'annonce. Les règles sont dans sim/gens.gd ; ce que pense un survivant (confiance,
## échanges, avertissements) reste dans habitants.gd.

const Gens := preload("res://scripts/sim/gens.gd")
const Lampes := preload("res://scripts/sim/lampes.gd")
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
var _secours: Dictionary = {}    # id -> {"z": le mort à écarter, "fin": heure (ms), "etat": ce qu'il faisait}
var _intrus: Dictionary = {}     # "id|joueur" -> {"n": fois où on l'a dit, "ms": quand le redire}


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
func seen(victime: Dictionary, peer: int, mort := false) -> void:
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
		if mort:
			Survivors.shift(a, pseudo, float(Survivors.ACTES["mort_proche"]) if Gens.kin(a, victime) else Gens.TEMOIN_MEURTRE)
			if srv.phase == "normal":
				a["enferme"] = srv.time + Gens.ENFERME
		else:
			Survivors.shift(a, pseudo, Gens.TEMOIN_CONF)
		a.erase("parle")
		if aides < Gens.AIDE_MAX and Gens.witness(a, victime, Population.CIVIL_HP, _a_feu(peer)) == "aider":
			aides += 1
			_defend(a, pseudo)
		else:
			flee(a, ppos, pseudo)


## Ce qu'il lance à voix haute : tous ceux qui sont assez près l'entendent.
func aloud(a: Dictionary, categorie: String) -> void:
	for peer in Net.players:
		if Net.states.has(peer) and not Net.players[peer]["dead"] and (Net.states[peer]["pos"] as Vector3).distance_to(a["pos"]) < 14.0:
			srv.habitants._say(peer, a, categorie)


## Un mort tient ou mord quelqu'un, là : le plus proche de ceux qui en ont le cœur court le tirer
## de dessus. "victime" : l'habitant mordu, ou {} ; "pseudo" : le joueur agrippé, ou "".
func rescue(pos: Vector3, victime: Dictionary, pseudo := "") -> void:
	var z: Dictionary = srv.pop.nearest("zombie", pos, 2.6)
	if z.is_empty():
		return
	for id: int in _secours:
		if int(_secours[id]["z"]) == int(z["id"]):
			return    # quelqu'un y court déjà
	var qui := {}
	var mieux := Gens.SECOURS_VOIT
	for a: Dictionary in Horde.grid_near(srv.pop._grille, "civil", pos, Gens.SECOURS_VOIT):
		if a["kind"] != "civil" or not a["corps"] or int(a["id"]) == int(victime.get("id", -1)) or a["mode"] in ["dead", "sleep", "sick"] \
				or a.get("etat", "") in ["agresse", "secourt"] or a.get("sante", "") == "malade" or float(a["hp"]) < Population.CIVIL_HP * Gens.MAL_EN_POINT:
			continue
		var d := (a["pos"] as Vector3).distance_to(pos)
		if d >= mieux or not Gens.helps(a, not victime.is_empty() and Gens.kin(a, victime)) or not srv.habitants._voit(a, pos):
			continue
		if pseudo != "" and Survivors.trust(a, pseudo) < -20.0:
			continue
		mieux = d
		qui = a
	if qui.is_empty():
		return
	_secours[int(qui["id"])] = {"z": int(z["id"]), "fin": Time.get_ticks_msec() + 7000, "etat": qui["etat"], "but": qui.get("but_avant", qui["but"])}
	_fuient.erase(int(qui["id"]))
	qui["etat"] = "secourt"
	qui["fuite"] = 0.0
	qui["fige"] = 0.0
	qui["parle"] = 0.0
	for quoi: String in ["dort", "cap", "poste", "but_avant"]:
		qui.erase(quoi)
	aloud(qui, "secours")


func _tick_secours() -> void:
	for id: int in _secours.keys():
		var s: Dictionary = _secours[id]
		var a: Dictionary = srv.pop.actors.get(id, {})
		if a.is_empty() or a["mode"] == "dead" or a["kind"] != "civil" or a["etat"] != "secourt":
			_secours.erase(id)
			continue
		var z: Dictionary = srv.pop.actors.get(int(s["z"]), {})
		var perdu: bool = z.is_empty() or z["mode"] in ["dead", "down"] or Time.get_ticks_msec() > int(s["fin"])
		if not perdu and (a["pos"] as Vector3).distance_to(z["pos"]) > 1.5:
			a["but"] = z["pos"]
			a["mode"] = "walk"
			a["allure"] = "course"
			continue
		if not perdu:
			# Il l'empoigne et le jette à terre, puis tout le monde court.
			Net.broadcast_actor_event(id, "cogne")
			srv.pop.knock_down(int(s["z"]), 3.0)
			for peer: int in srv.prises.tenus.keys():
				if (srv.prises.tenus[peer] as Dictionary).has(int(s["z"])):
					srv.prises.release(peer, int(s["z"]))
					Survivors.shift(a, Net.players[peer]["name"], 10.0)
		_secours.erase(id)
		a["etat"] = s["etat"]
		a["but"] = s["but"]
		if not z.is_empty() and z["mode"] != "dead":
			flee(a, z["pos"])
			a["fuite"] = 90.0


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
	_tick_secours()
	if srv.phase == "normal":
		_tick_mefiance()
		_tick_causeries()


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


## Deux personnes qui se croisent s'arrêtent parfois pour causer ; d'autres se saluent. Ne
## concerne que ceux qu'on peut voir : les autres n'ont pas de corps.
func _tick_causeries() -> void:
	var t: float = srv.time
	var la := []
	for id in srv.pop.actors:
		var a: Dictionary = srv.pop.actors[id]
		if a["kind"] != "civil" or not a["corps"] or a["mode"] == "dead":
			continue
		if float(a.get("cause", 0.0)) > 0.0:
			var autre: Dictionary = srv.pop.actors.get(int(a.get("avec", -1)), {})
			if a["mode"] == "flee" or float(a.get("parle", 0.0)) > 0.0 or autre.is_empty() or float(autre.get("cause", 0.0)) <= 0.0 or autre["mode"] in ["dead", "flee"]:
				a["cause"] = 0.0
			elif int(a["id"]) < int(autre["id"]) and t > float(a.get("dit", 0.0)):
				a["dit"] = t + srv.rng.randf_range(70.0, 170.0)
				Net.broadcast_actor_event(int(a["id"]) if srv.rng.randf() < 0.5 else int(autre["id"]), "cause")
			continue
		if a["mode"] in ["idle", "walk", "oeuvre", "sit"] and float(a.get("parle", 0.0)) <= 0.0 and float(a["fuite"]) <= 0.0 and a["sante"] != "malade" and a["etat"] != "agresse" and t > float(a.get("bavard", 0.0)):
			la.append(a)
	for i in la.size():
		var a: Dictionary = la[i]
		if float(a.get("cause", 0.0)) > 0.0:
			continue
		for peer in Net.states:
			if a["mode"] != "oeuvre" and Net.players.has(peer) and not Net.players[peer]["dead"] and (Net.states[peer]["pos"] as Vector3).distance_to(a["pos"]) < 3.2 \
					and Survivors.trust(a, Net.players[peer]["name"]) > -10.0 and _voit(a, Net.states[peer]["pos"]):
				a["bavard"] = t + srv.rng.randf_range(1800.0, 3600.0)
				Net.broadcast_actor_event(int(a["id"]), "salue")
				break
		for j in range(i + 1, la.size()):
			var b: Dictionary = la[j]
			if float(b.get("cause", 0.0)) > 0.0 or a["mode"] in ["oeuvre", "sit"] or b["mode"] in ["oeuvre", "sit"] or (a["pos"] as Vector3).distance_to(b["pos"]) > Gens.CAUSE_PRES or (a["pos"] as Vector3).distance_to(b["pos"]) < 0.6:
				continue
			if Lampes.room_at(a["pos"]) != Lampes.room_at(b["pos"]):
				continue    # un mur les sépare
			var dure: float = srv.rng.randf_range(12.0, 40.0) * Gens.REEL if srv.rng.randf() < 0.6 else 0.0
			for x: Array in [[a, b], [b, a]]:
				x[0]["bavard"] = t + dure + srv.rng.randf_range(1200.0, 4500.0)
				if dure > 0.0 and x[0] == a:
					Gens.gossip(a, b)
					Gens.gossip(b, a)
				if dure > 0.0:
					x[0]["cause"] = dure
					x[0]["avec"] = int(x[1]["id"])
					x[0]["mode"] = "idle"
				else:
					Net.broadcast_actor_event(int(x[0]["id"]), "salue")
			break


func _voit(a: Dictionary, pos: Vector3) -> bool:
	var v: Vector3 = pos - (a["pos"] as Vector3)
	v.y = 0.0
	return Vector3(-sin(float(a["yaw"])), 0, -cos(float(a["yaw"]))).dot(v.normalized()) > 0.3 \
			and (Net.world == null or Net.world.line_clear((a["pos"] as Vector3) + Vector3(0, 1.5, 0), pos + Vector3(0, 1.5, 0)))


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


## Un inconnu dans son salon, un jour ordinaire : il s'étonne, puis il insiste.
func _chez_moi(a: Dictionary, peer: int, pseudo: String, ou: Vector3) -> void:
	var home := Layout.building(int(a.get("home", -1)))
	if home.is_empty() or not Layout.is_home(home) or not Layout.inside(home, ou, -0.3) or not Layout.inside(home, a["pos"], 0.5):
		return
	if Survivors.trust(a, pseudo) >= 20.0 or srv.habitants.welcoming(int(home["id"])) or not srv.habitants._voit(a, ou):
		return
	var cle := "%d|%d" % [int(a["id"]), peer]
	var now := Time.get_ticks_msec()
	var s: Dictionary = _intrus.get(cle, {"n": 0, "ms": 0})
	if now < int(s["ms"]):
		return
	if now > int(s["ms"]) + 90000:
		s["n"] = 0    # une autre visite
	s["n"] = int(s["n"]) + 1
	s["ms"] = now + 9000
	_intrus[cle] = s
	srv.habitants._say(peer, a, "chez_moi" if int(s["n"]) == 1 else "chez_moi2")
	Survivors.shift(a, pseudo, float(Survivors.ACTES["intrusion"]) * (1.0 if int(s["n"]) == 1 else 2.0))
	if int(s["n"]) >= 3 and a.get("temp", "") == "hostile" and Gens.dares(a, _a_feu(peer)):
		_defend(a, pseudo)
	else:
		listen(a, peer)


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
			_chez_moi(a, peer, pseudo, state["pos"])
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
