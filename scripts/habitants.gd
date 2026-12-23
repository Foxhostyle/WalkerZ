extends RefCounted
## Les survivants, côté hôte : ceux qui se terrent après l'annonce mangent ce qu'il y a dans
## leurs meubles, clouent leur porte, sortent chercher, se regroupent, meurent ; devant un
## joueur ils parlent, menacent, fuient, frappent, prennent ce qu'on leur tend et rendent.
## server.gd n'a que de petites accroches vers ce fichier ; les règles sont dans
## sim/survivors.gd et se testent sans partie.
##
## Rien n'est gardé ici d'une partie à l'autre : tout l'état d'un survivant est sur sa fiche
## (population.gd), sauvegardée telle quelle. Chacun « fait le point » toutes les dix minutes de
## jeu, l'un après l'autre au fil des images : jamais toute la vallée dans la même image.

const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Wounds := preload("res://scripts/sim/wounds.gd")
const Hygiene := preload("res://scripts/sim/hygiene.gd")
const Firearms := preload("res://scripts/sim/firearms.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Gens := preload("res://scripts/sim/gens.gd")
const Survivors := preload("res://scripts/sim/survivors.gd")

const SAC_MAX := 12            # objets qu'un habitant porte sur lui, au plus
const LUMIERES := ["lampe", "allumettes", "briquet"]
const SAIT_PRES := 160.0       # il ne sait que ce qui est à cette distance de chez lui

var srv: Node                     # l'hôte (server.gd)
var dernier_dit: Dictionary = {}  # la dernière chose vraie dite à un joueur (essais)
var _file: Array = []             # ceux qui n'ont pas encore fait le point, ce tour-ci
var _rythme := 0.0                # survivants par seconde de jeu, pour que le tour dure dix minutes
var _tour_t := 0.0                # heure du jeu à laquelle le tour en cours a commencé
var _du := 0.0                    # ce qu'il reste à faire passer (fraction de survivant)
var _foyers: Dictionary = {}      # bâtiment -> [id des vivants qui y habitent]
var _menes: Dictionary = {}       # id -> vrai : ceux qui suivent, gardent ou frappent (vus deux fois par seconde)
var _vus: Dictionary = {}         # "id|joueur" -> heure (ms) avant laquelle il ne réagit plus à ce joueur
var _frappes: Dictionary = {}     # id réseau -> heure (ms) du dernier coup à une porte
var _accueils: Dictionary = {}    # porte -> heure (ms) jusqu'à laquelle on la laisse ouverte à celui qui a frappé
var _pret := false


func _init(serveur: Node) -> void:
	srv = serveur


# --- Le tour de chacun ---

## À chaque image, "dt" secondes de jeu ont passé : ceux dont c'est le tour font le point, quatre
## au plus (quand tout le monde dort et que le temps file, le tour s'allonge un peu).
func step(dt: float) -> void:
	if srv.phase == "normal":
		return
	if _file.is_empty():
		if _pret and absf(srv.time - _tour_t) < Survivors.CADENCE:
			return    # le tour est fini : le suivant commence dix minutes après le début de celui-ci
		_refill()
		_du = 0.0
	_du = minf(_du + dt * _rythme, 4.0)
	while _du >= 1.0 and not _file.is_empty():
		_du -= 1.0
		var a: Dictionary = srv.pop.actors.get(_file.pop_back(), {})
		if not a.is_empty() and Survivors.is_survivor(a, srv.phase):
			_point(a)


## Un passage sur toute la population, une fois par tour (toutes les dix minutes de jeu).
func _refill() -> void:
	_foyers = {}
	_menes = {}
	_file = []
	var lueurs := {}
	for id in srv.pop.actors:
		var a: Dictionary = srv.pop.actors[id]
		if a["kind"] != "civil" or a["mode"] == "dead":
			continue
		Survivors.repair(a, srv.graine)
		var chez := int(a.get("home", -1))
		if chez >= 0:
			if not _foyers.has(chez):
				_foyers[chez] = []
			(_foyers[chez] as Array).append(id)
		if Survivors.is_survivor(a, srv.phase):
			_file.append(id)
			if a.get("etat", "") in ["suit", "garde", "agresse"]:
				_menes[id] = true
			if a.get("veille", false) and chez >= 0:
				lueurs[chez] = true
	_rythme = maxf(1.0, float(_file.size())) / Survivors.CADENCE
	_tour_t = srv.time
	_set_glow(lueurs.keys())
	_pret = true


func _set_glow(maisons: Array) -> void:
	maisons.sort()
	if maisons != srv.flags.get("lueurs", []):
		srv.flags["lueurs"] = maisons
		srv._send_clock()


func _foyer(a: Dictionary) -> Array:
	return _foyers.get(int(a.get("home", -1)), [a["id"]])


## Ce qu'il y a dans les meubles d'un bâtiment : [[numéro de meuble, objet]].
func _reserves(building_id: int) -> Array:
	var out := []
	for key: int in srv._store_keys(building_id):
		for e: Dictionary in srv.stores[key]:
			out.append([key, e])
	return out


## Ce qu'il a à portée : ce qu'il porte, et ce qu'il y a chez lui s'il y est.
func _a_portee(a: Dictionary, reserves: Array) -> Array:
	var out: Array = (a.get("sac", []) as Array).duplicate()
	for r: Array in reserves:
		out.append(r[1])
	return out


func _chez_lui(a: Dictionary) -> bool:
	var home := Layout.building(int(a.get("home", -1)))
	return not home.is_empty() and Layout.inside(home, a["pos"], 0.5)


func _morts_pres(pos: Vector3, rayon: float) -> bool:
	for z: Dictionary in Horde.grid_near(srv.pop._grille, "zombie", pos, rayon):
		if z["kind"] == "zombie" and not z["mode"] in ["dead"] and (z["pos"] as Vector3).distance_to(pos) <= rayon:
			return true
	return false


func _nuit() -> bool:
	var h := Clock.hour(srv.time)
	return h >= 22.0 or h < 6.0


## Un survivant fait le point : le ventre, puis ce qu'il décide (Survivors.decide).
func _point(a: Dictionary) -> void:
	var t: float = srv.time
	var dt := clampf(t - float(a.get("sv_t", t - Survivors.CADENCE)), 0.0, Survivors.CADENCE * 4.0)
	a["sv_t"] = t
	var home_id := int(a.get("home", -1))
	var chez_lui := _chez_lui(a)
	a.erase("dort")
	# Tant que l'eau coule, il boit au robinet (elle le contamine : population.gd s'en charge).
	if chez_lui and srv.flags.get("eau", true):
		a["soif"] = 100.0
	var perte := Survivors.needs(a, dt, chez_lui and srv.meteo == "pluie")
	if perte > 0.0:
		a["hp"] = float(a["hp"]) - perte
		if float(a["hp"]) <= 0.0:
			_meurt(a, "faim" if float(a.get("faim", 0.0)) <= 0.0 else "soif")
			return
	# La première fois qu'il fait le point terré chez lui : certains foyers remontent de la cave
	# de quoi clouer. Ce sont de vrais objets, rangés dans leurs meubles.
	if chez_lui and not a.get("outille", false) and a.get("etat", "") == "cache":
		var premier := true
		for id: int in _foyer(a):
			if srv.pop.actors.has(id):
				premier = premier and not srv.pop.actors[id].get("outille", false)
				srv.pop.actors[id]["outille"] = true
		a["outille"] = true
		if premier and home_id != Layout.PLAYER_HOME:
			for type: String in Survivors.toolkit(home_id, srv.graine, a.get("temp", "")):
				for key: int in _home_keys(home_id):
					if srv._stow(key, type):
						srv._store_changed(key)
						break
	var reserves := _reserves(home_id) if chez_lui else []
	var tout := _a_portee(a, reserves)
	var stock := Survivors.stock(tout, t)
	var planches := 0
	var clous := 0
	var marteau := false
	for e: Dictionary in tout:
		match e["type"]:
			"planche":
				planches += 1
			"clous":
				clous += Items.quantity("clous", e.get("etat", {}))
			"marteau":
				marteau = true
	var porte: Dictionary = srv.doors.get(home_id, {})
	var nues := 0
	if chez_lui:
		for w: Dictionary in Windows.of_building(home_id):
			if int(Windows.state(srv.windows, int(w["id"])).get("planches", 0)) <= 0:
				nues += 1
	var foyer := _foyer(a)
	var malade := false
	for id: int in foyer:
		if id != int(a["id"]) and srv.pop.actors.has(id) and srv.pop.actors[id].get("sante", "") == "malade":
			malade = true
	# Entre ceux d'une même maison, tout finit par se dire.
	if chez_lui:
		for id: int in foyer:
			if id != int(a["id"]) and srv.pop.actors.has(id) and _chez_lui(srv.pop.actors[id]):
				Survivors.repair(srv.pop.actors[id], srv.graine)
				Gens.gossip(a, srv.pop.actors[id])
	if foyer.size() <= 1:
		if not a.has("seul"):
			a["seul"] = t
	else:
		a.erase("seul")
	var ctx := {"heure": Clock.hour(t), "chez_lui": chez_lui, "manger": stock["manger"], "boire": stock["boire"],
		"planches": planches, "clous": clous, "marteau": marteau, "porte_planches": int(porte.get("planches", 0)) if chez_lui else 0,
		"fenetres_nues": nues, "foyer": foyer.size(), "morts_pres": _morts_pres(a["pos"], 22.0), "t": t, "rng": srv.rng}
	if a.has("essai") and t - float(a["essai"]) < 3.0 * Clock.HOUR:
		ctx["attend"] = true    # il vient de sortir : il attend avant d'y retourner
	for acte: String in Survivors.decide(a, ctx):
		match acte:
			"manger":
				_mange(a, reserves, false)
			"boire":
				_mange(a, reserves, true)
			"sortir":
				_sort(a)
			"declouer":
				if int(porte.get("planches", 0)) > 0:
					porte["planches"] = int(porte["planches"]) - 1
					_range(a, "planche", {})
					srv.noise(srv._door_pos(home_id), Windows.BRUIT_DECLOUE * 2.0)
					Net.broadcast_world_event("arrache", srv._door_pos(home_id), {})
					srv._barricade_changed("porte", home_id)
			"clouer_porte":
				if not porte.is_empty() and float(porte["hp"]) > 0.0 and int(porte["planches"]) < Windows.PLANCHES_MAX and _use(a, reserves, "planche", 1):
					_use(a, reserves, "clous", Windows.CLOUS_PAR_PLANCHE)
					srv.set_door(home_id, false)
					if not porte["open"]:
						porte["planches"] = int(porte["planches"]) + 1
						srv._barricade_changed("porte", home_id)
					else:
						_range(a, "planche", {})
					_marteau(srv._door_pos(home_id))
			"clouer_fenetre":
				for w: Dictionary in Windows.of_building(home_id):
					var s: Dictionary = srv._window_state(int(w["id"]))
					if int(s.get("planches", 0)) <= 0 and _use(a, reserves, "planche", 1):
						_use(a, reserves, "clous", Windows.CLOUS_PAR_PLANCHE)
						s["planches"] = 1
						srv._window_changed(int(w["id"]))
						_marteau(w["pos"])
						break
			"dormir":
				if chez_lui:
					a["dort"] = true
			"veiller":
				# Il lui faut de quoi s'éclairer : une lampe, de quoi faire du feu, ou du courant.
				var de_quoi: bool = srv.autonomie.has_power(home_id)
				for e: Dictionary in tout:
					if LUMIERES.has(e["type"]):
						de_quoi = true
				if de_quoi and chez_lui:
					a["veille"] = true
					_glow_changed()
			"eteindre":
				a.erase("veille")
				_glow_changed()
			"rejoindre":
				_rejoint(a, reserves)
			"partir":
				if not a.has("partir"):
					a["partir"] = t    # il le dit d'abord, à qui lui parle
				elif t - float(a["partir"]) > 2.0 * Clock.HOUR:
					var pos: Vector3 = a["pos"]
					a["etat"] = "part"
					a["but"] = Vector3(pos.x + (-150.0 if srv.rng.randf() < 0.5 else 150.0), 0.0, srv.rng.randf_range(-2.0, 2.0))
					a["depart_x"] = pos.x
					a["mode"] = "flee"
					a["allure"] = "course"
					srv.unlock_door(home_id)
			"en_finir":
				_meurt(a, "suicide")
				return
			"rentrer":
				_rentre(a)
	# Sa lumière se voit de la rue, si rien ne masque ses fenêtres : les morts y viennent.
	if a.get("veille", false) and chez_lui and srv.rng.randf() < Survivors.LUEUR_CHANCE and _se_voit(home_id):
		_attire(Layout.doorstep(Layout.building(home_id), 0.8), Survivors.LUEUR)
	stock = Survivors.stock(_a_portee(a, reserves), t)
	a["demande"] = Survivors.want(a, {"manger": stock["manger"], "boire": stock["boire"], "proche_malade": malade})


func _marteau(pos: Vector3) -> void:
	srv.noise(pos, Windows.BRUIT_CLOU)
	Net.broadcast_world_event("clou", pos, {})


## Vrai si une fenêtre au moins de cette maison laisse voir ce qui s'y passe.
func _se_voit(building_id: int) -> bool:
	for w: Dictionary in Windows.of_building(building_id):
		if not Windows.blocks_sight(Windows.state(srv.windows, int(w["id"]))):
			return true
	return false


## Une lueur : les morts qui la voient viennent (ils ne l'« entendent » pas : personne ne se réveille).
func _attire(pos: Vector3, rayon: float) -> void:
	for z: Dictionary in Horde.grid_near(srv.pop._grille, "zombie", pos, rayon):
		if z["kind"] != "zombie" or z["mode"] in ["dead", "down"] or (z["pos"] as Vector3).distance_to(pos) > rayon * Horde.sight_factor(z):
			continue
		if z["corps"]:
			var node: Node = Net.world.actor_node(int(z["id"])) if Net.world != null else null
			if node != null:
				node.hear(pos, rayon * 2.0)
		else:
			z["but"] = Vector3(pos.x, 0.0, pos.z)
			z["mode"] = "chase"
			z["appel"] = true
			z["meute"] = 0


func _glow_changed() -> void:
	var lueurs := {}
	for chez: int in _foyers:
		for id: int in _foyers[chez]:
			if srv.pop.actors.has(id) and srv.pop.actors[id].get("veille", false) and srv.pop.actors[id]["mode"] != "dead":
				lueurs[chez] = true
	_set_glow(lueurs.keys())


## Il mange (ou boit) une part : dans les meubles de chez lui d'abord, sinon sur lui.
func _mange(a: Dictionary, reserves: Array, boire: bool) -> void:
	var t: float = srv.time
	for r: Array in reserves:
		var e: Dictionary = r[1]
		if not (Survivors.is_drink(e["type"], e.get("etat", {}), t) if boire else Survivors.is_food(e["type"], e.get("etat", {}), t)):
			continue
		var res := Survivors.consume(a, e, t)
		if res["fini"]:
			if res["reste"] != "" and Items.TYPES.has(res["reste"]):
				e["type"] = res["reste"]
				e["etat"] = Items.new_state(res["reste"], t)
			else:
				(srv.stores[int(r[0])] as Array).erase(e)
				reserves.erase(r)
		srv._store_changed(int(r[0]))
		_repas(a, res)
		return
	var sac: Array = a.get("sac", [])
	for e: Dictionary in sac:
		if not (Survivors.is_drink(e["type"], e.get("etat", {}), t) if boire else Survivors.is_food(e["type"], e.get("etat", {}), t)):
			continue
		var res := Survivors.consume(a, e, t)
		if res["fini"]:
			sac.erase(e)
			if res["reste"] != "" and Items.TYPES.has(res["reste"]):
				sac.append({"type": res["reste"], "etat": Items.new_state(res["reste"], t)})
		_repas(a, res)
		return


func _repas(a: Dictionary, res: Dictionary) -> void:
	srv.noise(a["pos"], Survivors.BRUIT_REPAS)
	# L'eau du robinet gardée en bouteille contamine comme au robinet.
	if res.get("robinet", false) and a["sante"] == "sain" and srv.phase != "remede" and srv.rng.randf() < 0.3:
		a["sante"] = "incube"
		a["inf"] = srv.rng.randf_range(3.0, 9.0) * Clock.HOUR


## Retire "n" de ce type de ce qu'il a à portée (son sac d'abord). Renvoie faux s'il n'y en a pas assez
## (rien n'est alors pris).
func _use(a: Dictionary, reserves: Array, type: String, n: int) -> bool:
	var sources := []    # [liste, objet, numéro de meuble ou -1]
	var total := 0
	for e: Dictionary in a.get("sac", []):
		if e["type"] == type:
			sources.append([a["sac"], e, -1])
			total += Items.quantity(type, e.get("etat", {}))
	for r: Array in reserves:
		if r[1]["type"] == type:
			sources.append([srv.stores[int(r[0])], r[1], int(r[0])])
			total += Items.quantity(type, r[1].get("etat", {}))
	if total < n:
		return false
	for s: Array in sources:
		if n <= 0:
			break
		var e: Dictionary = s[1]
		var q := Items.quantity(type, e.get("etat", {}))
		var pris := mini(q, n)
		n -= pris
		if pris >= q:
			(s[0] as Array).erase(e)
			for r: Array in reserves.duplicate():
				if is_same(r[1], e):
					reserves.erase(r)
		else:
			e["etat"]["q"] = q - pris
		if int(s[2]) >= 0:
			srv._store_changed(int(s[2]))
	return true


## Met un objet sur lui, s'il a encore la place.
func _range(a: Dictionary, type: String, etat: Dictionary) -> bool:
	if typeof(a.get("sac")) != TYPE_ARRAY:
		a["sac"] = []
	if (a["sac"] as Array).size() >= SAC_MAX:
		return false
	(a["sac"] as Array).append({"type": type, "etat": etat if not etat.is_empty() else Items.new_state(type, srv.time)})
	return true


# --- Sortir, rentrer, se regrouper, mourir ---

## Là où il reste de quoi manger ou boire, pas trop loin : un commerce plutôt qu'une maison,
## jamais chez des vivants (sauf pour qui n'a pas ce scrupule). -1 : rien.
func _cible(a: Dictionary) -> int:
	var pos: Vector3 = a["pos"]
	var best := -1
	var dmin := Survivors.RAYON_SORTIE
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		var c: Vector3 = b["c"]
		var d := Vector2(c.x - pos.x, c.z - pos.z).length()
		if Layout.is_shop(b):
			d *= 0.6
		if d >= dmin or id == int(a.get("home", -1)) or srv.ruins.has(id):
			continue
		if (id == Layout.PLAYER_HOME or not (_foyers.get(id, []) as Array).is_empty()) and a.get("temp", "") != "hostile":
			continue
		var objets := []
		for r: Array in _reserves(id):
			objets.append(r[1])
		var s := Survivors.stock(objets, srv.time)
		if int(s["manger"]) + int(s["boire"]) <= 0:
			continue
		dmin = d
		best = id
	return best


func _sort(a: Dictionary) -> void:
	var cible := _cible(a)
	if cible < 0:
		a["echecs"] = int(a.get("echecs", 0)) + 1
		a["essai"] = srv.time
		return
	a["cible"] = cible
	a["etat"] = "cherche"
	a["but"] = Layout.standing_spot(Layout.building(cible), int(a["id"]))
	a["mode"] = "walk"
	a["allure"] = "marche"
	a.erase("veille")
	srv.unlock_door(int(a.get("home", -1)))


## Arrivé là où il allait chercher : il prend ce dont il a le plus besoin, vraiment.
func arrived(a: Dictionary, building_id: int) -> void:
	var b := Layout.building(building_id)
	if b.is_empty() or not Survivors.is_survivor(a, srv.phase):
		return
	if srv.doors.has(building_id) and Locks.locked(srv.doors[building_id]) and not a["corps"]:
		srv.noise(srv._door_pos(building_id), Locks.BRUIT_COUP)
		srv.break_in(building_id)
	var reserves := _reserves(building_id)
	var objets := []
	for r: Array in reserves:
		objets.append(r[1])
	var pris := 0
	var touches := {}
	for i: int in Survivors.picks(a, objets, srv.time):
		var r: Array = reserves[i]
		var e: Dictionary = r[1]
		if _range(a, e["type"], e.get("etat", {})):
			(srv.stores[int(r[0])] as Array).erase(e)
			touches[int(r[0])] = true
			if Survivors.is_food(e["type"], e.get("etat", {}), srv.time) or Survivors.is_drink(e["type"], e.get("etat", {}), srv.time):
				pris += 1
	for key: int in touches:
		srv._store_changed(key)
	srv.noise(a["pos"], 6.0)
	if pris > 0:
		a["echecs"] = 0
		a.erase("partir")
	else:
		a["echecs"] = int(a.get("echecs", 0)) + 1
	a["essai"] = srv.time
	a.erase("cible")


## Rentré : il range dans ses meubles ce qui se mange, pour ceux de la maison.
func came_home(a: Dictionary) -> void:
	var home_id := int(a.get("home", -1))
	var sac: Array = a.get("sac", [])
	var touches := {}
	for e: Dictionary in sac.duplicate():
		if not (Survivors.is_food(e["type"], e.get("etat", {}), srv.time) or Survivors.is_drink(e["type"], e.get("etat", {}), srv.time)):
			continue
		for key: int in _home_keys(home_id):
			if srv._stow(key, e["type"], e.get("etat", {})):
				sac.erase(e)
				touches[key] = true
				break
	for key: int in touches:
		srv._store_changed(key)


func _home_keys(building_id: int) -> Array:
	var out := []
	var b := Layout.building(building_id)
	if b.is_empty():
		return out
	for i in Layout.furniture(b).size():
		if not Layout.store_at(Layout.store_key(building_id, i)).is_empty():
			out.append(Layout.store_key(building_id, i))
	return out


## Seul depuis trop longtemps : il va frapper chez des voisins qui ouvrent, avec ce qu'il a.
func _rejoint(a: Dictionary, reserves: Array) -> void:
	var pos: Vector3 = a["pos"]
	var chez := int(a.get("home", -1))
	for autre: int in _foyers:
		if autre == chez or autre == Layout.PLAYER_HOME or srv.ruins.has(autre):
			continue
		var b := Layout.building(autre)
		if b.is_empty() or (b["c"] as Vector3).distance_to(pos) > 60.0 or int(srv.doors.get(autre, {}).get("planches", 0)) > 0:
			continue
		var temps := []
		for id: int in _foyers[autre]:
			var v: Dictionary = srv.pop.actors.get(id, {})
			if not v.is_empty() and v["mode"] != "dead" and v.get("etat", "") == "cache":
				temps.append(v.get("temp", "mefiant"))
		if not Survivors.welcomes(temps):
			continue
		# Il emporte ce qu'il peut de chez lui.
		var objets := []
		for r: Array in reserves:
			objets.append(r[1])
		var touches := {}
		for i: int in Survivors.picks(a, objets, srv.time, 6):
			var r: Array = reserves[i]
			if _range(a, r[1]["type"], r[1].get("etat", {})):
				(srv.stores[int(r[0])] as Array).erase(r[1])
				touches[int(r[0])] = true
		for key: int in touches:
			srv._store_changed(key)
		(_foyers.get(chez, []) as Array).erase(int(a["id"]))
		(_foyers[autre] as Array).append(int(a["id"]))
		a["home"] = autre
		a.erase("logis")
		a["venu"] = true
		a["etat"] = "rentre"
		a["mode"] = "walk"
		a.erase("seul")
		a.erase("veille")
		srv.unlock_door(chez)
		return


func _rentre(a: Dictionary) -> void:
	a["etat"] = "rentre" if srv.phase != "normal" else "retour"
	if srv.phase == "normal":
		var home := Layout.building(int(a.get("home", -1)))
		a["but"] = Layout.standing_spot(home, int(a["id"])) if not home.is_empty() else a["pos"]
	a["mode"] = "walk"
	a["allure"] = "marche"
	a.erase("suit")
	a.erase("suit_fin")
	a.erase("proie")
	_menes.erase(int(a["id"]))


func _meurt(a: Dictionary, cause: String) -> void:
	a["cause_mort"] = cause
	a.erase("veille")
	_menes.erase(int(a["id"]))
	(_foyers.get(int(a.get("home", -1)), []) as Array).erase(int(a["id"]))
	# Déjà contaminé, il se relèvera ; sinon il reste où il est tombé.
	srv.pop._die(a, srv.rng.randf_range(600.0, 2400.0) if a.get("sante", "") in ["incube", "malade"] else 0.0)


## Un habitant vient de mourir (de quoi que ce soit) : sa maison compte un vivant de moins.
func died(a: Dictionary) -> void:
	(_foyers.get(int(a.get("home", -1)), []) as Array).erase(int(a["id"]))
	_menes.erase(int(a["id"]))
	if a.get("veille", false):
		a.erase("veille")
		_glow_changed()


# --- Devant un joueur (deux fois par seconde) ---

func tick() -> void:
	if srv.phase == "normal":
		_menent(Time.get_ticks_msec())
		return
	if not _pret:
		_refill()
	var now := Time.get_ticks_msec()
	for peer in Net.players:
		var pdata: Dictionary = srv._alive(peer)
		if pdata.is_empty() or not Net.states.has(peer) or srv.cheat(peer, "invisible"):
			continue
		var ppos: Vector3 = Net.states[peer]["pos"]
		for a: Dictionary in Horde.grid_near(srv.pop._grille, "civil", ppos, Survivors.VOIT):
			if a["kind"] != "civil" or not Survivors.is_survivor(a, srv.phase) or a.get("etat", "") == "agresse":
				continue
			var d := (a["pos"] as Vector3).distance_to(ppos)
			if d <= Survivors.VOIT:
				_devant(a, peer, pdata, d, now)
	_menent(now)


## Ceux qu'on mène pas à pas : ils suivent quelqu'un, gardent un lieu, ou se battent.
func _menent(now: int) -> void:
	for id: int in _menes.keys():
		var a: Dictionary = srv.pop.actors.get(id, {})
		if a.is_empty() or a["mode"] == "dead" or a["kind"] != "civil":
			_menes.erase(id)
			continue
		match a.get("etat", ""):
			"suit":
				_suit(a)
			"agresse":
				_agresse(a, now)
			"garde":
				a["mode"] = "idle"
			_:
				_menes.erase(id)


func _peer_of(pseudo: String) -> int:
	for peer in Net.players:
		if Net.players[peer]["name"] == pseudo and Net.states.has(peer) and not Net.players[peer]["dead"]:
			return peer
	return 0


func _say(peer: int, a: Dictionary, categorie: String) -> void:
	if categorie != "":
		Net.notify(peer, "%s : « %s »" % [a["nom"], Gens.mourn(Survivors.line(categorie, a.get("temp", "mefiant"), srv.rng), a.get("deuil_de", {}))])


func _voit(a: Dictionary, ppos: Vector3) -> bool:
	return Net.world == null or srv._line_clear((a["pos"] as Vector3) + Vector3(0, 1.5, 0), ppos + Vector3(0, 1.5, 0))


## Vrai si ce joueur tient une arme ; "vise" : … et la pointe sur cet habitant, de près.
func _arme(pdata: Dictionary, state: Dictionary, apos: Vector3) -> Dictionary:
	var tenue: Dictionary = Grid.striking(pdata["items"])
	if tenue.is_empty() or not Items.TYPES.has(tenue["type"]) or not Items.TYPES[tenue["type"]].has("arme"):
		return {"arme": false, "vise": false}
	var vers: Vector3 = apos - (state["pos"] as Vector3)
	vers.y = 0.0
	var d := vers.length()
	var yaw := float(state["yaw"])
	var face := d > 0.2 and Vector3(-sin(yaw), 0, -cos(yaw)).dot(vers / d) > 0.93
	var portee := 7.0 if Firearms.is_gun(tenue["type"]) else 2.6
	return {"arme": true, "vise": face and d <= portee}


func _devant(a: Dictionary, peer: int, pdata: Dictionary, d: float, now: int) -> void:
	var pseudo: String = Net.players[peer]["name"]
	if a.get("suit", "") == pseudo or a["mode"] in ["flee", "terre"]:
		return
	var cle := "%d|%d" % [int(a["id"]), peer]
	if now < int(_vus.get(cle, 0)):
		return
	var state: Dictionary = Net.states[peer]
	if not _voit(a, state["pos"]):
		return
	var home := Layout.building(int(a.get("home", -1)))
	var arme := _arme(pdata, state, a["pos"])
	var avert: Dictionary = a.get("avert", {})
	var s := {"dist": d, "conf": Survivors.trust(a, pseudo), "arme": arme["arme"], "vise": arme["vise"],
		"sang": Hygiene.gloom_level(pdata["corps"]), "avert": int(avert.get(pseudo, 0)),
		"chez_lui": not home.is_empty() and int(home["id"]) != Layout.PLAYER_HOME and Layout.inside(home, a["pos"]) and Layout.inside(home, state["pos"]) and a.get("etat", "") != "garde"}
	var r := Survivors.react(a, s)
	if r["dire"] == "" and r["agir"] == "":
		_vus[cle] = now + 1500
		return
	_vus[cle] = now + (60000 if r["dire"] == "salut" else 7000)
	if r["dire"] == "salut" and a["mode"] == "sleep":
		return
	_say(peer, a, r["dire"])
	if float(r["conf"]) != 0.0:
		Survivors.shift(a, pseudo, float(r["conf"]))
	if int(r["avert"]) != int(avert.get(pseudo, 0)):
		avert[pseudo] = int(r["avert"])
		a["avert"] = avert
	match r["agir"]:
		"fuir":
			srv.rencontres.flee(a, state["pos"], pseudo)
		"reculer":
			srv.rencontres.back_off(a, peer)
		"attaquer":
			a["etat"] = "agresse"
			a["proie"] = pseudo
			a.erase("dort")
			_menes[int(a["id"])] = true


func _suit(a: Dictionary) -> void:
	var peer := _peer_of(a.get("suit", ""))
	if peer == 0:
		_rentre(a)
		return
	var ppos: Vector3 = Net.states[peer]["pos"]
	var d := (a["pos"] as Vector3).distance_to(ppos)
	if d > 70.0:
		_rentre(a)
	elif d > 2.6:
		a["but"] = Vector3(ppos.x, 0.0, ppos.z)
		a["mode"] = "walk"
		a["allure"] = "course" if d > 7.0 else "marche"
	else:
		a["mode"] = "idle"


## Il poursuit quelqu'un ; son corps court et cogne (actor.gd). Ici, on décide seulement s'il lâche.
func _agresse(a: Dictionary, _now: int) -> void:
	var peer := _peer_of(a.get("proie", ""))
	var pdata: Dictionary = srv._alive(peer) if peer != 0 else {}
	if pdata.is_empty():
		_rentre(a)
		return
	var ppos: Vector3 = Net.states[peer]["pos"]
	var d := (a["pos"] as Vector3).distance_to(ppos)
	if d > Survivors.LACHE_A or not Survivors.band(Survivors.trust(a, a["proie"])) in ["ennemi", "hostile"]:
		_rentre(a)
		return
	a["but"] = Vector3(ppos.x, 0.0, ppos.z)
	a["allure"] = "course"
	if not a["corps"]:
		a["mode"] = "walk"


## Son coup arrive : il touche si l'on n'a pas eu le temps de reculer.
func strike(a: Dictionary, peer: int) -> void:
	var pdata: Dictionary = srv._alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or srv.cheat(peer, "invincible"):
		return
	var ppos: Vector3 = Net.states[peer]["pos"]
	if (a["pos"] as Vector3).distance_to(Vector3(ppos.x, 0.0, ppos.z)) <= Survivors.COUP_PORTEE and _voit(a, ppos):
		Net.broadcast_world_event("blesse", a["pos"], {"peer": peer})
		Wounds.add(pdata["corps"], Wounds.random_part(srv.rng), "contusion", 0.4, pdata["profil"])
		Net.notify(peer, "%s te frappe." % a["nom"])
		Net.broadcast_world_event("choc", ppos + Vector3(0, 1.2, 0), {})
		srv.damage_player(peer, Survivors.COUP_DEGATS, "coups")


# --- Ce que le joueur leur fait ---

func _scene(a: Dictionary, peer: int, pdata: Dictionary) -> Dictionary:
	var pseudo: String = Net.players[peer]["name"]
	var chez_lui := _chez_lui(a)
	var stock := Survivors.stock(_a_portee(a, _reserves(int(a.get("home", -1))) if chez_lui else []), srv.time)
	var foyer := _foyer(a)
	var malade := false
	for id: int in foyer:
		if id != int(a["id"]) and srv.pop.actors.has(id) and srv.pop.actors[id].get("sante", "") == "malade":
			malade = true
	var home_id := int(a.get("home", -1))
	var cloue := int(srv.doors.get(home_id, {}).get("planches", 0)) > 0
	return {"conf": Survivors.trust(a, pseudo), "manger": stock["manger"], "boire": stock["boire"], "proche_malade": malade,
		"foyer": foyer.size(), "morts_pres": _morts_pres(a["pos"], 22.0), "barricade": cloue, "nuit": _nuit(), "t": srv.time,
		"blesse": Wounds.bleeding(pdata["corps"]) > 0.5,
		"dans_batiment": not Layout.building_at(a["pos"]).is_empty()}


## E sur un survivant : ce qu'il dit, d'après ce qu'il vit. Renvoie faux si ce n'en est pas un
## (avant l'annonce, ou quelqu'un qui fuit) : server.gd garde alors ses phrases d'avant.
func talk(peer: int, pdata: Dictionary, a: Dictionary) -> bool:
	if not Survivors.is_survivor(a, srv.phase):
		return false
	Survivors.repair(a, srv.graine)
	var pseudo: String = Net.players[peer]["name"]
	var s := _scene(a, peer, pdata)
	if a.get("etat", "") == "agresse":
		_say(peer, a, "attaque")
		return true
	# Il voit que vous saignez, et il a de quoi : il panse.
	if Survivors.favor(a, s) == "soigner":
		var soin: Dictionary = Wounds.care_of("bandage", {})
		var part := Wounds.best_part(pdata["corps"], soin)
		if part != "":
			var r: Dictionary = Wounds.treat(pdata["corps"], part, soin, {"autre": true, "rng": srv.rng})
			if r.get("ok", false):
				for e: Dictionary in a["sac"]:
					if e["type"] in ["bandage", "bandes"]:
						(a["sac"] as Array).erase(e)
						break
				_say(peer, a, "soigne")
				srv._changed(peer, pdata)
				return true
	var sujet := Survivors.topic(a, s, srv.rng)
	if (a.get("on_dit", {}) as Dictionary).get(pseudo, false) and Survivors.trust(a, pseudo) <= -20.0:
		a["on_dit"][pseudo] = false    # il ne vous connaît que par ce qu'on lui a dit, et le dit une fois
		sujet = "on_dit"
	elif sujet == "sombre":
		if a.get("entendu", false):
			# On est revenu l'écouter : cela suffit parfois.
			a.erase("sombre")
			a.erase("entendu")
			a["sombre_non"] = srv.time + 3.0 * Clock.DAY
			sujet = "sombre_mieux"
		else:
			a["entendu"] = true
	if sujet == "achever":
		a["veut_finir"] = true
	elif sujet.begins_with("demande_"):
		a["demande"] = sujet.trim_prefix("demande_")    # il l'a dit : qui y répond, il s'en souviendra
	_say(peer, a, sujet)
	_vus["%d|%d" % [int(a["id"]), peer]] = Time.get_ticks_msec() + 20000
	Survivors.shift(a, pseudo, 0.0)
	return true


## F sur un habitant : lui tendre ce qu'on tient. Les mains vides, c'est un signe : viens, reste, rentre.
func offer(peer: int, pdata: Dictionary, a: Dictionary) -> void:
	var pseudo: String = Net.players[peer]["name"]
	if not Survivors.is_survivor(a, srv.phase):
		Net.notify(peer, "%s : « %s »" % [a["nom"], "Non merci." if srv.phase == "normal" else "Pas maintenant !"])
		return
	Survivors.repair(a, srv.graine)
	var inv: Array = pdata["items"]
	var it: Dictionary = Grid.held(inv, "main")
	if it.is_empty():
		it = Grid.held(inv, "main2")
	var s := _scene(a, peer, pdata)
	if it.is_empty():
		match Survivors.favor(a, s):
			"suivre":
				a["etat"] = "suit"
				a["suit"] = pseudo
				a["suit_fin"] = srv.time + Survivors.SUIT_HEURES * Clock.HOUR
				a.erase("dort")
				a.erase("veille")
				_menes[int(a["id"])] = true
				srv.unlock_door(int(a.get("home", -1)))
				_say(peer, a, "suit")
			"garder":
				a["etat"] = "garde"
				a["mode"] = "idle"
				a["but"] = a["pos"]
				_say(peer, a, "garde")
			"rentrer":
				_say(peer, a, "rentre")
				_rentre(a)
			_:
				_say(peer, a, "reste")
		return
	var type: String = it["type"]
	var etat: Dictionary = it.get("etat", {})
	var r := Survivors.offered(a, type, etat, s)
	if r["prend"] and (Items.TYPES[type].has("sac") or etat.has("contenu") or (a["sac"] as Array).size() >= SAC_MAX + 4):
		r = {"prend": false, "dire": "refus_inutile", "conf": 0.0, "rend": false, "info": false, "besoin": false}
	if float(r["conf"]) != 0.0:
		Survivors.shift(a, pseudo, float(r["conf"]))
	_say(peer, a, r["dire"])
	if not r["prend"]:
		return
	inv.erase(it)
	(a["sac"] as Array).append({"type": type, "etat": etat.duplicate(true)})
	var recu := (a["sac"] as Array).size() - 1
	if r["besoin"]:
		a.erase("sombre")    # quelqu'un tient encore à lui
		a["sombre_non"] = srv.time + 3.0 * Clock.DAY
		if a.get("demande", "") == "pansement":
			a["hp"] = minf(srv.pop.CIVIL_HP, float(a["hp"]) + 20.0)
		a["demande"] = ""
	# Affamé, il n'attend pas.
	if float(a.get("soif", 80.0)) < Survivors.MANGE_SOUS and Survivors.is_drink(type, etat, srv.time):
		_mange(a, [], true)
	elif float(a.get("faim", 80.0)) < Survivors.MANGE_SOUS and Survivors.is_food(type, etat, srv.time):
		_mange(a, [], false)
		recu = -1
	var rendu := false
	if r["rend"]:
		var g := Survivors.gift(a, srv.time, recu)
		if g >= 0:
			var e: Dictionary = (a["sac"] as Array)[g]
			(a["sac"] as Array).remove_at(g)
			srv._give(pdata, e["type"], e.get("etat", {}), peer)
			_say(peer, a, "tiens")
			rendu = true
	if r["info"] or (r["rend"] and not rendu):
		var info := tell(a)
		if not info.is_empty():
			Net.notify(peer, "%s : « %s »" % [a["nom"], Survivors.info_text(info)])
	srv._changed(peer, pdata)


## Un joueur frappe à une porte close, ou secoue la poignée : quelqu'un vit peut-être derrière.
func knock(peer: int, door_id: int) -> void:
	var now := Time.get_ticks_msec()
	if srv.phase == "normal" or now - int(_frappes.get(peer, 0)) < 3000:
		return
	var pdata: Dictionary = srv._alive(peer)
	var b := Layout.building(door_id)
	if pdata.is_empty() or b.is_empty():
		return
	if not _pret:
		_refill()
	var qui := {}
	for id: int in _foyers.get(door_id, []):
		var a: Dictionary = srv.pop.actors.get(id, {})
		if not a.is_empty() and a["mode"] != "dead" and Survivors.is_survivor(a, srv.phase) and Layout.inside(b, a["pos"], 0.5) and a.get("sante", "") != "malade":
			# Celui qui répond : le moins craintif de la maison.
			if qui.is_empty() or ["hostile", "serviable", "mefiant", "desespere", "apeure"].find(a.get("temp", "")) < ["hostile", "serviable", "mefiant", "desespere", "apeure"].find(qui.get("temp", "")):
				qui = a
	if qui.is_empty():
		return
	_frappes[peer] = now
	var pseudo: String = Net.players[peer]["name"]
	var arme := _arme(pdata, Net.states[peer], qui["pos"])
	var r := Survivors.answer_door(qui, {"conf": Survivors.trust(qui, pseudo), "sang": Hygiene.gloom_level(pdata["corps"]), "arme": arme["arme"], "nuit": _nuit()})
	qui.erase("dort")
	if r["faire"] == "silence":
		return
	if r["faire"] == "ouvrir":
		var d: Dictionary = srv.doors.get(door_id, {})
		if int(d.get("planches", 0)) > 0:
			_say(peer, qui, "porte_clouee")
			return
		srv.unlock_door(door_id)
		srv.set_door(door_id, true)
		_accueils[door_id] = now + 40000
	_say(peer, qui, r["dire"])
	_vus["%d|%d" % [int(qui["id"]), peer]] = now + 8000


## Vrai tant que ceux de cette maison laissent leur porte à celui à qui ils viennent d'ouvrir :
## ils ne la lui referment pas au nez.
func welcoming(door_id: int) -> bool:
	return Time.get_ticks_msec() < int(_accueils.get(door_id, 0))


## Un joueur prend dans un meuble : ceux qui vivent là, et le voient faire, ne l'oublient pas.
func theft(peer: int, key: int) -> void:
	if key < Layout.CORPS:
		theft_at(peer, Layout.store_at(key).get("b", {}))


## Même chose pour ce qui était posé à vue dans la maison "b" ({} : dehors).
func theft_at(peer: int, b: Dictionary) -> void:
	if srv.phase == "normal":
		_vol_ordinaire(peer, b)
		return
	if not _pret:
		return
	if b.is_empty() or not _foyers.has(int(b["id"])) or not Net.states.has(peer):
		return
	var pseudo: String = Net.players[peer]["name"]
	var ppos: Vector3 = Net.states[peer]["pos"]
	var dit := false
	for id: int in _foyers[int(b["id"])]:
		var a: Dictionary = srv.pop.actors.get(id, {})
		if a.is_empty() or a["mode"] in ["dead", "sleep"] or not Survivors.is_survivor(a, srv.phase) or a.get("etat", "") in ["suit", "garde"]:
			continue
		if not Layout.inside(b, a["pos"], 0.5) or (a["pos"] as Vector3).distance_to(ppos) > 12.0:
			continue
		if Survivors.trust(a, pseudo) >= 55.0 and a.get("temp", "") in ["serviable", "desespere"]:
			continue    # à celui-là, il ne refuse rien
		Survivors.shift(a, pseudo, float(Survivors.ACTES["vol"]))
		if not dit:
			dit = true
			_say(peer, a, "vol")
		_vus.erase("%d|%d" % [id, peer])


## Avant l'annonce, se servir chez les gens ou dans un magasin se voit, se dit et se retient.
func _vol_ordinaire(peer: int, b: Dictionary) -> void:
	if b.is_empty() or int(b["id"]) == Layout.PLAYER_HOME or not Net.states.has(peer) or srv.cheat(peer, "invisible"):
		return
	var commerce := Layout.is_shop(b)
	if not commerce and not Layout.is_home(b):
		return
	var pseudo: String = Net.players[peer]["name"]
	var ppos: Vector3 = Net.states[peer]["pos"]
	var dit := false
	for a: Dictionary in Horde.grid_near(srv.pop._grille, "civil", ppos, 10.0):
		if a["kind"] != "civil" or a["mode"] in ["dead", "sleep", "flee", "terre"] or not Layout.inside(b, a["pos"], 0.5) or (a["pos"] as Vector3).distance_to(ppos) > 10.0:
			continue
		if int(a.get("home", -1)) != int(b["id"]) and int(a.get("travaille", -1)) != int(b["id"]):
			continue    # un client regarde ailleurs
		if Survivors.trust(a, pseudo) >= 55.0 or not _voit(a, ppos):
			continue
		Survivors.shift(a, pseudo, -12.0 if commerce else float(Survivors.ACTES["vol"]))
		if not dit:
			dit = true
			srv.rencontres.listen(a, peer)
			_say(peer, a, "jour_caisse" if commerce else "jour_vol")


## Un joueur vient de frapper cet habitant (ou de tirer dessus). "mort" : il en est mort.
func struck(a: Dictionary, peer: int, mort: bool) -> void:
	if not Net.players.has(peer):
		return
	var pseudo: String = Net.players[peer]["name"]
	Survivors.repair(a, srv.graine)
	Survivors.shift(a, pseudo, float(Survivors.ACTES["coup"]))
	if mort:
		# Achever, à sa demande, un mordu que la fièvre a pris : les siens comprennent. Tuer, ils ne
		# le savent que s'ils l'ont vu, ou si quelqu'un qui l'a vu le leur dit.
		if a.get("veut_finir", false):
			for id in srv.pop.actors:
				var v: Dictionary = srv.pop.actors[id]
				if v["kind"] == "civil" and v["mode"] != "dead" and int(v["id"]) != int(a["id"]) and Gens.kin(v, a):
					Survivors.repair(v, srv.graine)
					Survivors.shift(v, pseudo, float(Survivors.ACTES["acheve"]))
		else:
			srv.rencontres.seen(a, peer, true)
		died(a)
		return
	_say(peer, a, "coup")
	_vus["%d|%d" % [int(a["id"]), peer]] = Time.get_ticks_msec() + 3000
	srv.rencontres.hurt(a, peer)
	srv.rencontres.seen(a, peer)


## Un coup porté dans le vide des morts : un habitant en face le reçoit. Renvoie vrai s'il y en avait un.
func hit(peer: int, feet: Vector3, forward: Vector3, eye: Vector3, portee: float, degats: float) -> bool:
	if Net.world == null:
		return false
	for node in Net.world.actor_nodes("civil"):
		if node.is_dead() or not srv._in_reach(feet, forward, eye, node.global_position, portee):
			continue
		var id := int(node.actor_id)
		var a: Dictionary = srv.pop.actors.get(id, {})
		if a.is_empty() or a["kind"] != "civil" or a["mode"] == "dead":
			continue
		struck(a, peer, srv.pop.hurt_by_player(id, degats))
		return true
	return false


# --- Ce qu'ils savent ---

## Une chose vraie, à portée de chez lui, qu'il n'a pas encore dite : une clé, une arme, un
## commerce encore garni, une voiture qui démarre, ou ce qu'il sait du remède. {} : plus rien.
func tell(a: Dictionary) -> Dictionary:
	var pos: Vector3 = a["pos"]
	var dits: Array = a.get("dits", [])
	var choix := []
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		var c: Vector3 = b["c"]
		if id == Layout.PLAYER_HOME or srv.ruins.has(id) or Vector2(c.x - pos.x, c.z - pos.z).length() > SAIT_PRES:
			continue
		var objets := []
		for r: Array in _reserves(id):
			var e: Dictionary = r[1]
			objets.append(e)
			var quoi := ""
			if e["type"] == "cle" and id != int(a.get("home", -1)):
				quoi = "cle"
			elif Firearms.is_gun(e["type"]) or e["type"] in ["hache", "batte", "machette", "pied_de_biche"]:
				quoi = "arme"
			if quoi != "":
				var m: Dictionary = Layout.store_at(int(r[0]))
				var genre: String = m.get("genre", "")
				choix.append({"type": quoi, "cle": "%s:%d" % [quoi, int(e["uid"])], "batiment": id, "meuble_cle": int(r[0]), "uid": int(e["uid"]),
					"lieu": Layout.building_name(b), "ou": Survivors.where(pos, c),
					"meuble": Containers.MEUBLES[genre]["invite"] if Containers.MEUBLES.has(genre) else "un meuble",
					"objet": Items.nom(e["type"]).to_lower()})
		if Layout.is_shop(b) and (_foyers.get(id, []) as Array).is_empty() and int(Survivors.stock(objets, srv.time)["manger"]) >= 5:
			choix.append({"type": "commerce", "cle": "commerce:%d" % id, "batiment": id, "lieu": Layout.building_name(b), "ou": Survivors.where(pos, c)})
	var parc: Dictionary = Layout.vehicles()
	for key: int in parc:
		var f: Dictionary = parc[key]
		if not Vehicles.drivable(f["type"]):
			continue
		var car: Dictionary = srv.autos.get(key, Vehicles.initial(key, f, srv.graine))
		var cp: Vector3 = car["pos"]
		if Vector2(cp.x - pos.x, cp.z - pos.z).length() > SAIT_PRES:
			continue
		if float(car["etat"]) >= Vehicles.PANNE and float(car["batterie"]) >= Vehicles.BATTERIE_MIN + Vehicles.DEMARREUR * 2.0 and srv.autonomie.fuel(str(key)) > 0.0:
			choix.append({"type": "voiture", "cle": "voiture:%d" % key, "voiture": key, "ou": Survivors.where(pos, cp)})
	for lieu: String in Survivors.REMEDE:
		choix.append({"type": "remede", "cle": "remede:" + lieu, "lieu_cle": lieu})
	var neufs := choix.filter(func(c: Dictionary) -> bool: return not dits.has(c["cle"]))
	if neufs.is_empty():
		return {}
	# Ce qui est près et sert tout de suite d'abord ; le remède, une fois sur trois.
	var proches := neufs.filter(func(c: Dictionary) -> bool: return c["type"] != "remede")
	var info: Dictionary = neufs[srv.rng.randi() % neufs.size()]
	if not proches.is_empty() and srv.rng.randf() < 0.67:
		info = proches[srv.rng.randi() % proches.size()]
	dits.append(info["cle"])
	a["dits"] = dits
	dernier_dit = info
	return info
