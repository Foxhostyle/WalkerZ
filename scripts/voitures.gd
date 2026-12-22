extends RefCounted
## Les voitures, côté hôte : y monter, démarrer, conduire, heurter, faire le plein, l'alarme.
## Les règles sont dans sim/vehicles.gd ; server.gd garde les fiches (autos, cars) et transmet les demandes.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Wounds := preload("res://scripts/sim/wounds.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Skills := preload("res://scripts/sim/skills.gd")
const Mood := preload("res://scripts/sim/mood.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")

var srv: Node                     # l'hôte (server.gd)
var _seats: Dictionary = {}       # id réseau -> numéro de la voiture où il est assis
var _commandes: Dictionary = {}   # numéro de voiture -> {gaz, volant, frein, t (ms)} : ce que fait celui qui tient le volant
var _roulent: Dictionary = {}     # numéro de voiture -> vrai tant qu'elle bouge
var _heurts: Dictionary = {}      # id réseau ou de personnage -> heure (ms) du dernier choc avec une voiture
var _car_sync := 0.0
var _car_bruit := 0.0


func _init(serveur: Node) -> void:
	srv = serveur


## La fiche d'une voiture, qu'on s'apprête à changer (elle est alors retenue), ou {}.
func _car(key: int) -> Dictionary:
	if not srv.autos.has(key):
		var f: Dictionary = Layout.vehicles().get(key, {})
		if f.is_empty() or not Vehicles.drivable(f["type"]):
			return {}
		srv.autos[key] = Vehicles.initial(key, f, srv.graine)
	return srv.autos[key]


func car_fuel(key: int) -> float:
	return srv.autonomie.fuel(str(key))


## Les voitures qui ne sont plus à leur place : numéro -> {type, size, pos} (pour le siphon).
func cars_moved() -> Dictionary:
	var out := {}
	for key: int in srv.autos:
		out[key] = Net.car_now(key)
	return out


## Annonce à tous l'état d'une voiture. L'aiguille d'essence se lit en mots, à bord.
func _car_changed(key: int) -> void:
	if not srv.autos.has(key):
		return
	srv.autos[key]["jauge"] = Vehicles.gauge(car_fuel(key))
	srv.autos[key]["ouverte"] = not _car_shut(key)    # qui tient un levier sait qu'il n'y a plus rien à forcer
	Net.broadcast_car(key, srv.autos[key])


## Vrai si cette voiture est encore fermée à clé.
func _car_shut(key: int) -> bool:
	var f: Dictionary = Layout.vehicles().get(key, {})
	return not f.is_empty() and Containers.car_locked(f["type"], key, srv.graine) and not srv.cars.has(key)


## F devant une voiture garée : monter. Le premier prend le volant ; quatre places.
func car_enter(peer: int, key: int) -> void:
	var pdata: Dictionary = srv._alive(peer)
	if pdata.is_empty() or pdata["dort"] or not Net.states.has(peer) or _seats.has(peer):
		return
	var car := _car(key)
	if car.is_empty() or Vehicles.distance(car, Net.states[peer]["pos"]) > Vehicles.PORTEE:
		return
	if _car_shut(key):
		if not Locks.has_key(pdata["items"], key, "voiture"):
			Net.notify(peer, "Elle est fermée à clé.")
			return
		srv.cars[key] = true    # la clé tourne dans la portière : aucune alarme
	var siege := Vehicles.free_seat(car)
	if siege < 0:
		Net.notify(peer, "Il n'y a plus de place.")
		return
	srv.close_store(peer)
	car["occ"][siege] = peer
	_seats[peer] = key
	Net.states[peer]["pos"] = Vehicles.seat_pos(car, siege)
	srv.noise(car["pos"], 5.0)
	Net.broadcast_world_event("portiere", car["pos"], {})
	_car_changed(key)
	srv._show(peer, pdata)


## E à bord : descendre, du côté de sa portière. On ne saute pas d'une voiture lancée.
func car_leave(peer: int) -> void:
	if not _seats.has(peer):
		return
	var key := int(_seats[peer])
	var car: Dictionary = srv.autos.get(key, {})
	if not car.is_empty() and absf(float(car.get("v", 0.0))) > 3.0:
		Net.notify(peer, "Pas à cette allure.")
		return
	var siege := Vehicles.seat_of(car, peer) if not car.is_empty() else -1
	_unseat(peer)
	if siege < 0:
		return
	var sortie: Vector3 = srv._exit_spot(car, siege)
	Net.states[peer]["pos"] = sortie
	Net.send_climb(peer, sortie, 0.35)
	srv.noise(car["pos"], 5.0)
	Net.broadcast_world_event("portiere", car["pos"], {})


## Vrai si ce mort, là où il est, peut frapper ce joueur assis dans une voiture ; faux s'il
## n'y est pas assis, ou si le mort n'est pas contre la carrosserie (Vehicles.assailable).
func car_assault(peer: int, pos: Vector3) -> bool:
	return _seats.has(peer) and srv.autos.has(int(_seats[peer])) and Vehicles.assailable(srv.autos[int(_seats[peer])], pos)


## Vrai si ce joueur est assis dans une voiture.
func seated(peer: int) -> bool:
	return _seats.has(peer)


## Retire ce joueur de son siège (il descend, meurt ou quitte la partie).
func _unseat(peer: int) -> void:
	if not _seats.has(peer):
		return
	var key := int(_seats[peer])
	_seats.erase(peer)
	if srv.autos.has(key):
		var occ: Dictionary = srv.autos[key]["occ"]
		for siege in occ.keys():
			if int(occ[siege]) == peer:
				occ.erase(siege)
		_car_changed(key)
	var pdata: Dictionary = srv._data_of(peer)
	if not pdata.is_empty():
		srv._show(peer, pdata)


## F au volant : mettre ou couper le contact. Sans la clé, on cherche les fils (il faut une
## lame) : c'est affaire de savoir-faire, et de patience.
func car_ignite(peer: int) -> void:
	var pdata: Dictionary = srv._alive(peer)
	if pdata.is_empty() or not _seats.has(peer):
		return
	var key := int(_seats[peer])
	var car: Dictionary = srv.autos.get(key, {})
	if car.is_empty() or Vehicles.seat_of(car, peer) != 0:
		return
	var now := Time.get_ticks_msec()
	if car["marche"]:
		if now - int(srv._ouvrage.get(peer, -9000)) < 800:
			return    # la main qui insistait sur le démarreur ne le coupe pas aussitôt
		car["marche"] = false
		_car_changed(key)
		return
	var a_la_cle: bool = Locks.has_key(pdata["items"], key, "voiture") or car.get("fils", false)
	if now - int(srv._ouvrage.get(peer, -9000)) < int((1.2 if a_la_cle else Vehicles.FILS_SECONDES) * 1000.0):
		return
	srv._ouvrage[peer] = now
	Mood.busy(pdata["corps"])
	if not a_la_cle:
		var lame := _held_or_carried(pdata["items"], func(type: String) -> bool: return Items.has_tool(type, "coupe"))
		if lame.is_empty():
			Net.notify(peer, "Pas de clé sur le contact. Il te faudrait la clé, ou une lame pour atteindre les fils.")
			return
		var essai: Dictionary = Vehicles.hotwire(car, Skills.level(srv._skills(pdata), "mecanique"), srv.rng)
		srv.noise(car["pos"], Vehicles.FILS_BRUIT)
		srv._practice(peer, pdata, "mecanique", float(Skills.GAIN["fils"]) * (3.0 if essai["ok"] else 1.0))
		Net.notify(peer, essai["mot"])
		if essai["ok"]:
			_car_changed(key)
			srv.save()
		return
	var r: Dictionary = Vehicles.ignite(car, car_fuel(key), srv.rng)
	srv.noise(car["pos"], 18.0)
	Net.broadcast_world_event("demarreur", car["pos"], {"ok": r["ok"]})
	Net.notify(peer, r["mot"])
	if r["ok"]:
		srv._practice(peer, pdata, "mecanique", float(Skills.GAIN["demarrage"]))
	_car_changed(key)


## L'objet que ce joueur a sur lui (en main ou rangé) et qui convient, ou {}.
func _held_or_carried(inv: Array, convient: Callable) -> Dictionary:
	for it: Dictionary in inv:
		if convient.call(it["type"]):
			return it
	return {}


## Ce que fait celui qui tient le volant : il le redit plusieurs fois par seconde.
func car_drive(peer: int, gaz: float, volant: float, frein: bool) -> void:
	if not _seats.has(peer):
		return
	var key := int(_seats[peer])
	if srv.autos.has(key) and Vehicles.seat_of(srv.autos[key], peer) == 0:
		_commandes[key] = {"gaz": clampf(gaz, -1.0, 1.0), "volant": clampf(volant, -1.0, 1.0), "frein": frein, "t": Time.get_ticks_msec()}


## Bidon d'essence en main, contre la carrosserie : on verse dans le réservoir.
func car_refuel(peer: int, key: int) -> void:
	var pdata: Dictionary = srv._alive(peer)
	if pdata.is_empty() or pdata["dort"] or not Net.states.has(peer) or _seats.has(peer):
		return
	var car := _car(key)
	if car.is_empty() or Vehicles.distance(car, Net.states[peer]["pos"]) > Vehicles.PORTEE:
		return
	var bidon: Dictionary = srv._held_where(pdata["items"], func(type: String) -> bool: return type == "essence")
	if bidon.is_empty():
		return
	if car["marche"]:
		Net.notify(peer, "Pas moteur tournant.")
		return
	var verse := int(floor(Vehicles.pour(car_fuel(key), float(Items.quantity("essence", bidon["etat"])))))
	if verse <= 0:
		Net.notify(peer, "Le réservoir est plein.")
		return
	srv.autonomie.reservoirs[str(key)] = car_fuel(key) + float(verse)
	for i in verse:
		srv._consume(pdata["items"], bidon)
	srv.noise(car["pos"], 4.0)
	Net.notify(peer, "L'essence glougloute dans le réservoir.")
	srv._changed(peer, pdata)
	_car_changed(key)
	srv.save()


## Chaque image : les voitures roulent. L'hôte seul décide où elles sont ; le monde dit ce
## qu'elles heurtent.
func _drive(delta: float) -> void:
	if srv.autos.is_empty():
		return
	var now := Time.get_ticks_msec()
	_car_bruit -= delta
	var bruit := _car_bruit <= 0.0
	if bruit:
		_car_bruit = 0.5
	for key: int in srv.autos:
		var car: Dictionary = srv.autos[key]
		var occ: Dictionary = car["occ"]
		# Ceux qui ont quitté la partie ou sont morts ne tiennent plus de siège.
		for siege in occ.keys():
			if not Net.players.has(int(occ[siege])) or Net.players[int(occ[siege])]["dead"]:
				_unseat(int(occ[siege]))
		if not car["marche"] and absf(float(car.get("v", 0.0))) < 0.01:
			if _roulent.erase(key):
				car["v"] = 0.0
				_car_changed(key)    # elle s'arrête : tous savent où, et les chemins la contournent
				srv.save()
			continue
		var cmd: Dictionary = _commandes.get(key, {})
		if cmd.is_empty() or now - int(cmd["t"]) > 600 or not occ.has(0):
			cmd = {"gaz": 0.0, "volant": 0.0, "frein": not occ.has(0)}    # personne au volant : elle s'arrête
		var ici: Vector3 = car["pos"]
		var etait := float(car.get("v", 0.0))
		var r: Dictionary = Vehicles.step(car, float(cmd["gaz"]), float(cmd["volant"]), bool(cmd["frein"]), delta, not Forest.in_forest(ici), Clock.SCALE * srv._accel * srv.time_factor)
		# L'essence baisse en roulant, et moteur tournant.
		if car["marche"]:
			var reste := car_fuel(key) - float(r["conso"])
			srv.autonomie.reservoirs[str(key)] = maxf(0.0, reste)
			if reste <= 0.0:
				car["marche"] = false
				for siege in occ:
					Net.notify(int(occ[siege]), "Le moteur hoquette et s'arrête. L'aiguille d'essence est au fond.")
				_car_changed(key)
			elif Vehicles.gauge(reste) != int(car.get("jauge", -1)):
				_car_changed(key)
		var pas: Vector3 = r["pas"]
		if pas.length() > 0.0005:
			_roulent[key] = true
			_roll(key, car, pas, etait)
		# Ceux qui sont à bord vont où elle va.
		for siege in occ:
			if Net.states.has(int(occ[siege])):
				Net.states[int(occ[siege])]["pos"] = Vehicles.seat_pos(car, int(siege))
		if bruit and car["marche"]:
			srv.noise(car["pos"], Vehicles.noise(car))
	_car_sync += delta
	if _car_sync >= 0.066 and not _roulent.is_empty():
		_car_sync = 0.0
		var keys := PackedInt32Array()
		var pos := PackedVector3Array()
		var yaws := PackedFloat32Array()
		var vs := PackedFloat32Array()
		for key: int in _roulent:
			keys.append(key)
			pos.append(srv.autos[key]["pos"])
			yaws.append(float(srv.autos[key]["yaw"]))
			vs.append(float(srv.autos[key]["v"]))
		Net.broadcast_cars_moving(keys, pos, yaws, vs)


## Déplace une voiture de "pas" et règle ce qu'elle heurte : le décor (mur, arbre, autre
## voiture), un mort ou un habitant, un joueur resté sur la chaussée, l'eau de la rivière.
func _roll(key: int, car: Dictionary, pas: Vector3, vitesse: float) -> void:
	var ici: Vector3 = car["pos"]
	var occ: Dictionary = car["occ"]
	if Forest.water_depth(ici + pas) > 0.3 and Forest.water_depth(ici + pas) > Forest.water_depth(ici):
		car["v"] = 0.0    # la rivière : elle n'ira pas plus loin
		return
	if Net.world == null:
		car["pos"] = ici + pas
		return
	var r: Dictionary = Net.world.move_car(key, pas, float(car["yaw"]), absf(vitesse) >= Vehicles.HEURT_SEUIL)
	car["pos"] = r["pos"]
	var now := Time.get_ticks_msec()
	if r.has("acteur"):
		var id := int(r["acteur"])
		var heurt: Dictionary = Vehicles.run_over(car, vitesse)
		if heurt["passe"] and now - int(_heurts.get(-id - 1, -9000)) > 600:
			_heurts[-id - 1] = now
			_car_hits_actor(id, car, float(heurt["degats"]), float(heurt["recul"]), int(occ.get(0, 0)))
			Net.broadcast_world_event("choc", car["pos"], {})
			srv.noise(car["pos"], 20.0)
		if heurt["passe"] and not car["marche"]:
			_car_changed(key)    # le moteur n'a pas survécu à celui-là
	elif r.has("mur"):
		# Seule compte la vitesse à laquelle elle arrive droit sur l'obstacle.
		var droit := absf(vitesse) * float(r["mur"])
		if droit > 0.6:
			var choc: Dictionary = Vehicles.crash(car, droit)
			if float(choc["etat"]) > 0.0:
				srv.noise(car["pos"], 30.0 + droit * 4.0)
				Net.broadcast_world_event("choc", car["pos"], {"fort": droit > Vehicles.CHOC_CORPS})
				# Une copie : celui que le choc tue quitte son siège (_kill, _unseat) pendant le parcours.
				for siege in occ.keys():
					var peer := int(occ[siege])
					Net.notify(peer, "Le choc te jette contre le tableau de bord." if float(choc["blessure"]) > 0.0 else "La tôle se froisse.")
					if float(choc["blessure"]) > 0.0:
						var blesse: Dictionary = srv._alive(peer)
						if not blesse.is_empty():
							Wounds.add(blesse["corps"], ["tete", "torse", "bras_g", "bras_d"][srv.rng.randi() % 4], "contusion", clampf(float(choc["blessure"]) / 60.0, 0.1, 1.0), blesse["profil"])
						srv.damage_player(peer, float(choc["blessure"]), "choc")
				if choc["cale"]:
					for siege in occ:
						Net.notify(int(occ[siege]), "Le moteur s'arrête dans un bruit de ferraille.")
				_car_changed(key)
		else:
			car["v"] = vitesse * (1.0 - float(r["mur"]))    # elle frotte et glisse le long
	# Un joueur à pied sur son chemin.
	if absf(vitesse) > 2.0:
		for peer in Net.players:
			if occ.values().has(peer) or not Net.states.has(peer) or Net.players[peer]["dead"] or _seats.has(peer):
				continue
			if Vehicles.covers(car, Net.states[peer]["pos"], 0.3) and now - int(_heurts.get(peer, -9000)) > 1000:
				_heurts[peer] = now
				var pieton: Dictionary = srv._alive(peer)
				if not pieton.is_empty():
					Wounds.add(pieton["corps"], ["jambe_g", "jambe_d", "torse"][srv.rng.randi() % 3], "contusion" if absf(vitesse) < 7.0 else "fracture", clampf(absf(vitesse) / 14.0, 0.15, 1.0), pieton["profil"])
				Net.notify(peer, "Une voiture te fauche.")
				srv.damage_player(peer, absf(vitesse) * 6.0, "choc")
				car["v"] = vitesse * 0.6
				Net.broadcast_world_event("choc", car["pos"], {})


## La voiture heurte un personnage : un mort tombe, souvent pour de bon ; un habitant en meurt
## sans se relever (il n'était pas malade pour autant).
func _car_hits_actor(id: int, car: Dictionary, degats: float, recul: float, conducteur: int) -> void:
	if not srv.pop.actors.has(id):
		return
	var a: Dictionary = srv.pop.actors[id]
	var node: Node = Net.world.actor_node(id) if Net.world != null else null
	if a["kind"] == "zombie":
		if node != null:
			node.hurt(degats, car["pos"], recul, conducteur, "jambes" if degats < 80.0 else "torse")
		else:
			srv.pop.hit_zombie(id, "torse", degats)
	elif a["kind"] == "civil" and a["mode"] != "dead":
		srv._hurt_bystander(id, degats, "accident")


## On vient d'ouvrir cette voiture de force : si elle a une alarme et de la batterie, elle hurle.
func _trip_car_alarm(key: int) -> void:
	var car := _car(key)
	if car.is_empty():
		return
	if Vehicles.trip(car, key, srv.graine, srv.time):
		_car_changed(key)
		srv._sirene = 0.0


## Les alarmes de voiture qui hurlent encore : les morts viennent de loin.
func _car_sirens() -> void:
	for key: int in srv.autos:
		var car: Dictionary = srv.autos[key]
		if not car.has("alarme"):
			continue
		if not Vehicles.rings(car, srv.time, Locks.ALARME_CADENCE * Clock.SCALE * srv._accel * srv.time_factor):
			_car_changed(key)
			continue
		srv.noise(car["pos"], Vehicles.ALARME_BRUIT)
		Net.broadcast_world_event("alarme", (car["pos"] as Vector3) + Vector3(0, 0.8, 0), {"voiture": key})
