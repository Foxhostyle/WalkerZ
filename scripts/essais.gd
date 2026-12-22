extends RefCounted
## Le mode test, côté hôte : ce que fait chaque commande de la console (reconnues dans triches.gd).
## server.gd vérifie d'abord que le mode est ouvert (cheat).

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Body := preload("res://scripts/sim/body.gd")
const Population := preload("res://scripts/sim/population.gd")
const Triches := preload("res://scripts/triches.gd")
const MAX_HP := 100

var srv: Node                     # l'hôte (server.gd)


func _init(serveur: Node) -> void:
	srv = serveur


## Une ligne tapée dans la console du mode test. Refusée hors du mode test.
func triche(peer: int, ligne: String) -> void:
	if not bool(srv.flags.get("triche", false)):
		Net.notify(peer, "Le mode test n'est pas ouvert : lance la partie avec Tester.bat.")
		return
	var pdata: Dictionary = srv._data_of(peer)
	if pdata.is_empty():
		return
	if not pdata.has("triche"):
		pdata["triche"] = {}
	var c := Triches.parse(ligne)
	var mots: Array = c["mots"]
	match c["cmd"]:
		"aide":
			Net.notify(peer, Triches.help())
		"donne":
			_triche_donne(peer, pdata, mots)
		"objets":
			var trouves := Triches.find_items(" ".join(PackedStringArray(mots))) if not mots.is_empty() else Items.TYPES.keys()
			Net.notify(peer, "%d objet(s) : %s" % [trouves.size(), ", ".join(PackedStringArray(trouves.slice(0, 60)))])
		"fais":
			_triche_fais(peer, pdata, mots)
		"vol", "invisible", "invincible":
			var t: Dictionary = pdata["triche"]
			t[c["cmd"]] = not bool(t.get(c["cmd"], false))
			Net.notify(peer, "%s : %s" % [c["cmd"].capitalize(), "oui" if t[c["cmd"]] else "non"])
			if c["cmd"] == "invisible" and t["invisible"]:
				_triche_oublie(peer)
		"soigne":
			var corps := Body.new_body()
			corps["faim"] = 100.0
			corps["soif"] = 100.0
			corps["fatigue"] = 0.0
			pdata["corps"] = corps
			pdata["dort"] = false
			if float(pdata["hp"]) > 0.0:
				pdata["hp"] = float(MAX_HP)
			Net.notify(peer, "Soigné.")
		"heure":
			if mots.is_empty() or not str(mots[0]).is_valid_float():
				Net.notify(peer, Triches.COMMANDES["heure"])
				return
			srv.time += Triches.until_hour(srv.time, clampf(float(mots[0]), 0.0, 24.0))
			srv._send_clock()
			Net.notify(peer, Clock.text(srv.time))
		"temps":
			if mots.is_empty() or not str(mots[0]).is_valid_float():
				Net.notify(peer, Triches.COMMANDES["temps"])
				return
			srv.time_factor = clampf(float(mots[0]), 0.1, 200.0)
			srv._send_clock()
			Net.notify(peer, "Le temps passe %s fois plus vite." % str(srv.time_factor))
		"va":
			var zone := Triches.place(" ".join(PackedStringArray(mots)))
			if zone == "":
				Net.notify(peer, Triches.COMMANDES["va"])
				return
			for z: Dictionary in Layout.ZONES:
				if z["id"] == zone:
					var ou := Vector3(float(z["cx"]), 0.3, 0.0)
					srv.voitures._unseat(peer)
					Net.states[peer] = {"pos": ou, "yaw": 0.0, "pitch": 0.0, "speed": 0.0, "crouch": false}
					Net.send_respawn(peer, ou)
					Net.notify(peer, str(z["nom"]))
		"tue":
			var rayon := 30.0
			if not mots.is_empty() and str(mots[0]).is_valid_float():
				rayon = clampf(float(mots[0]), 1.0, 500.0)
			var n := 0
			var ici: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Vector3.ZERO
			for id: int in srv.pop.actors.keys():
				var a: Dictionary = srv.pop.actors[id]
				if a["kind"] != "zombie" or a["mode"] == "dead" or Vector2(a["pos"].x - ici.x, a["pos"].z - ici.z).length() > rayon:
					continue
				a["mode"] = "dead"
				a["hp"] = 0.0
				a["leve"] = 0.0
				a["pourrit"] = Population.CORPSE_DAYS * Clock.DAY
				Net.broadcast_actor_event(id, "meurt")
				n += 1
			Net.notify(peer, "%d mort(s) à terre." % n)
		_:
			Net.notify(peer, "Commande inconnue. Tape « aide ».")
			return
	srv._changed(peer, pdata)


func _triche_donne(peer: int, pdata: Dictionary, mots: Array) -> void:
	var c := Triches.with_count(mots, Triches.MAX_OBJETS)
	var trouves := Triches.find_items(c["mot"])
	if trouves.is_empty():
		Net.notify(peer, "Aucun objet de ce nom. Tape « objets » suivi d'un mot pour chercher.")
		return
	if trouves.size() > 1 and not Items.TYPES.has(c["mot"]):
		Net.notify(peer, "Lequel ? %s" % ", ".join(PackedStringArray(trouves.slice(0, 30))))
		return
	var type: String = trouves[0]
	for i in int(c["n"]):
		srv._give(pdata, type, {}, peer)
	Net.notify(peer, "%d × %s" % [int(c["n"]), Items.nom(type)])


func _triche_fais(peer: int, pdata: Dictionary, mots: Array) -> void:
	var c := Triches.with_count(mots, Triches.MAX_ENTITES)
	var e := Triches.entity(c["mot"])
	if e.is_empty():
		Net.notify(peer, Triches.COMMANDES["fais"])
		return
	var state: Dictionary = Net.states.get(peer, {})
	var ici: Vector3 = state.get("pos", Layout.player_spawn(Net.spawn_rank(peer)))
	var yaw := float(state.get("yaw", 0.0))
	var devant := Vector3(-sin(yaw), 0, -cos(yaw))
	var cote := Vector3(devant.z, 0, -devant.x)
	for i in int(c["n"]):
		# En rangs devant soi, à quatre mètres et plus.
		var pos := ici + devant * (4.0 + 1.2 * float(i / 5)) + cote * (float(i % 5) - 2.0) * 1.1
		pos.y = 0.0
		match str(e["kind"]):
			"zombie":
				if str(e["genre"]) == "":
					srv.pop.spawn_stranger(pos, srv.rng.randf_range(0.0, 5.0) * Clock.DAY)
				else:
					srv.pop.spawn_zombie(pos, 0.0, e["genre"])
			"civil":
				var a: Dictionary = srv.pop._new_actor("civil", pos)
				var maison := {}
				var dmin := INF
				for b: Dictionary in Layout.buildings():
					if int(b["id"]) != Layout.PLAYER_HOME and Layout.is_home(b) and (b["c"] as Vector3).distance_squared_to(pos) < dmin:
						dmin = (b["c"] as Vector3).distance_squared_to(pos)
						maison = b
				a["home"] = int(maison.get("id", -1))
				a["nom"] = "%s %s" % [Population.PRENOMS[srv.rng.randi() % Population.PRENOMS.size()], Population.NOMS[srv.rng.randi() % Population.NOMS.size()]]
				a["etat"] = "maison"
			"chevreuil", "lapin", "rat", "corbeau":
				srv.pop.add_wild(e["kind"], pos + devant * 8.0)
			_:
				srv.pop.add_pet(e["kind"], Net.players[peer]["name"], pos)
	Net.notify(peer, "%d × %s" % [int(c["n"]), c["mot"]])


## Devenu invisible : les morts qui le poursuivaient l'oublient.
func _triche_oublie(peer: int) -> void:
	if Net.world == null:
		return
	for z in Net.world.actor_nodes("zombie"):
		if z.get("_target") == peer:
			z.set("_target", 0)
