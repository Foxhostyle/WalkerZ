extends RefCounted
## Vivre en autonomie, côté hôte : le groupe électrogène et le courant par bâtiment, les gaz, le
## potager, la pêche, les collets, le bois, les pompes à main, le poêle, l'essence des voitures.
## server.gd n'a que de petites accroches vers ce fichier ; les règles elles-mêmes sont dans
## sim/power.gd, sim/garden.gd et sim/provisions.gd, et se testent sans partie.
##
## Tout ce qui est installé (groupe, parcelle, collet, pompe, poêle) est un objet posé du monde :
## il est sauvegardé avec les autres et reçu tel quel par un joueur qui rejoint.

const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Body := preload("res://scripts/sim/body.gd")
const Traits := preload("res://scripts/traits.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Power := preload("res://scripts/sim/power.gd")
const Garden := preload("res://scripts/sim/garden.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")
const Hygiene := preload("res://scripts/sim/hygiene.gd")
const Mood := preload("res://scripts/sim/mood.gd")

const EAUX := ["eau", "casserole_eau", "jerrican_eau"]   # ce qui contient de l'eau à verser
const PRES := 14.0             # distance à laquelle on remarque ce que fait un groupe

var srv: Node                     # l'hôte (server.gd)
var reservoirs: Dictionary = {}   # voiture -> unités d'essence qui lui restent (absente : intacte)
var souches: Dictionary = {}      # souche -> heure à partir de laquelle elle redonnera du bois
var cuissons: Dictionary = {}     # bâtiment -> cuissons tirées de la bouteille de sa cuisinière à gaz
var _taches: Dictionary = {}      # id réseau -> {quoi, reste, pos…} : ce qui demande d'attendre sur place
var _bruit := 0.0
var _poeles: Array = []           # numéros des bâtiments dont le poêle brûle


func _init(serveur: Node) -> void:
	srv = serveur


func save_data() -> Dictionary:
	return {"reservoirs": reservoirs, "souches": souches, "cuissons": cuissons}


func load_data(data: Dictionary) -> void:
	reservoirs = data.get("reservoirs", {})
	souches = data.get("souches", {})
	cuissons = data.get("cuissons", {})    # absent d'une partie d'avant : toutes les bouteilles sont pleines
	_taches = {}


## À la création du monde, ou au chargement d'une partie d'avant : les pompes à main et les
## poêles prennent place. Rien n'est annoncé : le monde n'est pas encore montré.
func ensure_fixtures(neuf := false) -> void:
	if neuf:
		reservoirs = {}
		souches = {}
		cuissons = {}
		_taches = {}
	var a := {}
	for id in srv.items:
		a[srv.items[id]["type"]] = true
	if not a.has("pompe_main"):
		for p: Vector3 in Provisions.pump_spots():
			_install("pompe_main", p, {})
	if not a.has("poele"):
		for b: Dictionary in Layout.buildings():
			if Provisions.has_stove(b):
				_install("poele", Provisions.stove_spot(b), {"q": 0.0})
	_survey()


func _install(type: String, sol: Vector3, etat: Dictionary) -> void:
	var taille: Vector3 = Items.TYPES[type]["taille"]
	srv.items[srv.next_id] = {"type": type, "pos": Vector3(sol.x, taille.y / 2.0, sol.z), "etat": etat}
	srv.next_id += 1


# --- Le temps qui passe ---

## Fait passer "dt" secondes de jeu sur ce qui est installé.
func step(dt: float) -> void:
	var temp: float = Clock.air_temperature(srv.time, srv.meteo) - srv.Timeline.cold(srv.time, srv.normal_hours)
	for id in srv.items.keys():
		var def: Dictionary = srv.items[id]
		var etat: Dictionary = def["etat"]
		match def["type"]:
			"groupe":
				if not etat.get("marche", false) and float(etat.get("chaleur", 0.0)) <= 0.0:
					continue
				var avant := Power.describe(etat)
				for ev: String in Power.step(etat, dt, _indoors(def["pos"]), srv.rng):
					_tell_near(def["pos"], {"seche": "Le groupe tousse, hoquette, et s'arrête.",
						"panne": "Le groupe claque, fume, et s'arrête net.",
						"surchauffe": "Le groupe cale. Il est brûlant."}[ev])
				if Power.describe(etat) != avant:
					_refresh(id)
			"parcelle":
				var avant := Garden.describe(etat) + Garden.stage(etat)
				Garden.step(etat, dt, {"temp": temp, "pluie": srv.meteo == "pluie"}, srv.rng)
				if Garden.describe(etat) + Garden.stage(etat) != avant:
					_refresh(id)
			"poele":
				var q := float(etat.get("q", 0.0))
				if q > 0.0:
					var avant := Provisions.stove_word(etat)
					etat["q"] = maxf(0.0, q - dt / 60.0)
					if Provisions.stove_word(etat) != avant:
						_refresh(id)
	_survey()


## Fait le tour des groupes et des poêles : quels bâtiments ont du courant, lesquels sont chauffés.
func _survey() -> void:
	var alimentes: Array = []
	_poeles = []
	for id in srv.items:
		var def: Dictionary = srv.items[id]
		if def["type"] == "groupe" and def["etat"].get("marche", false):
			var b := Power.building_fed(def["pos"], Layout.buildings())
			if b >= 0 and not alimentes.has(b) and not srv.ruins.has(b):
				alimentes.append(b)
		elif def["type"] == "poele" and float(def["etat"].get("q", 0.0)) > 0.0:
			var b := Layout.building_at(def["pos"])
			if not b.is_empty():
				_poeles.append(int(b["id"]))
	alimentes.sort()
	if srv.flags.get("alimentes", []) != alimentes:
		srv.flags["alimentes"] = alimentes
		if Net.server == srv:
			srv._send_clock()


## Secondes réelles : le bruit des groupes, et ce que les joueurs font en attendant sur place.
func tick(delta: float) -> void:
	_bruit -= delta
	if _bruit <= 0.0:
		_bruit = Power.BRUIT_PERIODE
		for id in srv.items:
			var def: Dictionary = srv.items[id]
			if def["type"] == "groupe" and def["etat"].get("marche", false):
				srv.noise(def["pos"], Power.BRUIT)
	for peer: int in _taches.keys():
		var t: Dictionary = _taches[peer]
		var pdata: Dictionary = srv._alive(peer)
		if pdata.is_empty() or not Net.states.has(peer):
			_taches.erase(peer)
			continue
		if (Net.states[peer]["pos"] as Vector3).distance_to(t["pos"]) > 1.2:
			_taches.erase(peer)
			Net.notify(peer, {"peche": "Tu as bougé : la ligne revient vide.", "coupe": "Tu laisses la souche.", "depece": "Tu laisses la bête.",
				"siphon": "Le tuyau se désamorce."}[t["quoi"]])
			continue
		if not Provisions.task_goes_on(t, pdata["items"]):
			# L'outil a quitté ses mains (posé, donné, rangé dans un meuble) : plus rien ne se fait tout seul.
			_taches.erase(peer)
			Net.notify(peer, {"peche": "Sans la canne, la ligne part au fil de l'eau.", "coupe": "Sans outil, la souche reste entière.", "depece": "Sans lame, tu n'iras pas plus loin.",
				"siphon": "Sans le tuyau, plus rien ne coule."}[t["quoi"]])
			continue
		t["reste"] = float(t["reste"]) - delta
		if float(t["reste"]) <= 0.0:
			_taches.erase(peer)
			_finish(peer, pdata, t)


## Se mettre à dépecer une grosse bête : accroupi là, un bon moment, une lame en main.
func butcher(peer: int, item_id: int, lame: String) -> void:
	_taches[peer] = {"quoi": "depece", "reste": Provisions.DEPECE_SECONDES, "pos": Net.states[peer]["pos"], "outil": lame, "objet": item_id}
	srv.noise(Net.states[peer]["pos"], Provisions.DEPECE_BRUIT)
	Net.notify(peer, "Tu ouvres la bête. C'est long, et ça ne s'oublie pas.")


func busy(peer: int) -> bool:
	return _taches.has(peer)


# --- Le courant, la chaleur, les gaz ---

func has_power(building_id: int) -> bool:
	return Power.has_power(srv.flags["courant"], building_id, srv.flags.get("alimentes", []), srv.ruins.has(building_id))


## La température qu'il fait dans ce bâtiment, l'air du dehors étant à "air".
func indoor_air(building_id: int, air: float) -> float:
	if has_power(building_id):
		return 19.0
	if _poeles.has(building_id):
		return maxf(air + 4.0, Provisions.POELE_AIR)
	return air + 4.0


## Vrai s'il y a là de quoi cuire sans feu de camp : un poêle qui brûle, ou une cuisinière qui
## marche. L'électrique chauffe tant que le bâtiment a du courant ; celle à gaz ne s'allume que
## le temps d'une cuisson ("cuire"), tant que sa bouteille n'est pas vide.
func heat_near(pos: Vector3, cuire := false) -> bool:
	if _stove_near(pos):
		return true
	var c := cooker_near(pos)
	return not c.is_empty() and c["marche"] and (cuire or c["genre"] == "electrique")


func _stove_near(pos: Vector3) -> bool:
	for id in srv.items:
		var def: Dictionary = srv.items[id]
		if def["type"] == "poele" and float(def["etat"].get("q", 0.0)) > 0.0 and (def["pos"] as Vector3).distance_to(pos) < 3.5:
			return true
	return false


## La cuisinière à portée de main : {} ou {b, genre ("gaz", "electrique"), marche}.
func cooker_near(pos: Vector3) -> Dictionary:
	var b := Layout.building_at(pos)
	if b.is_empty() or srv.ruins.has(int(b["id"])):
		return {}
	var id := int(b["id"])
	for f: Dictionary in Layout.furniture(b):
		if Containers.genre(f) == "cuisiniere" and Containers.distance(f, pos) < Provisions.CUISINIERE_PORTEE:
			var genre := Provisions.cooker_kind(id, srv.graine)
			return {"b": id, "genre": genre, "marche": Provisions.cooker_works(genre, has_power(id), int(cuissons.get(id, 0)), Provisions.cooker_bottle(id, srv.graine))}
	return {}


## Ce qu'on se dit quand rien ne chauffe : la raison, si l'on est devant une cuisinière.
func cooker_refusal(pos: Vector3) -> String:
	var c := cooker_near(pos)
	return "" if c.is_empty() or c["marche"] else Provisions.cooker_refusal(c["genre"])


## Une cuisson vient d'être faite ici : si c'est le gaz qui a chauffé, la bouteille baisse.
func cooked(pos: Vector3, autre_feu: bool) -> void:
	var c := cooker_near(pos)
	if autre_feu or _stove_near(pos) or c.is_empty() or c["genre"] != "gaz" or not c["marche"]:
		return
	cuissons[int(c["b"])] = int(cuissons.get(int(c["b"]), 0)) + 1


func _indoors(pos: Vector3) -> bool:
	var b := Layout.building_at(pos)
	return not b.is_empty() and not srv.ruins.has(int(b["id"]))


## Vrai si l'air de cet endroit empoisonne : un groupe y tourne, ou un feu y brûle à même le sol.
func gassed(pos: Vector3) -> bool:
	return fumes(pos) > 0.0


## La dose qu'on y respire par heure (Power.gas), 0 au grand air. Une porte ouverte, une vitre
## cassée, et presque tout s'en va ; un poêle, lui, a sa cheminée.
func fumes(pos: Vector3) -> float:
	var b := Layout.building_at(pos)
	if b.is_empty() or srv.ruins.has(int(b["id"])):
		return 0.0
	var dose := 0.0
	for id in srv.items:
		var def: Dictionary = srv.items[id]
		if def["type"] == "groupe" and def["etat"].get("marche", false) and Layout.inside(b, def["pos"]):
			dose = maxf(dose, Power.GAZ_PAR_HEURE)
		elif def["type"] == "feu" and Layout.inside(b, def["pos"]):
			dose = maxf(dose, Power.FUMEE_PAR_HEURE)
	if dose > 0.0 and srv._through_walls(b) > srv.MUR:
		dose *= Power.VENTILE
	return dose


## Ce que le joueur respire pendant "dt" secondes de jeu. Qui dort ne sent rien venir.
func breathe(peer: int, pdata: Dictionary, dt: float) -> void:
	var corps: Dictionary = pdata["corps"]
	var dose: float = fumes(Net.states[peer]["pos"]) if Net.states.has(peer) else 0.0
	var expose := dose > 0.0
	if expose and not corps.has("gaz") and dose < Power.GAZ_PAR_HEURE * 0.9 and not pdata.get("dort", false):
		Net.notify(peer, "La fumée pique les yeux.")
	if not expose and not corps.has("gaz"):
		return
	var r := Power.gas(corps, dt, expose, dose)
	pdata["hp"] = float(pdata["hp"]) - float(r["perte"])
	if not pdata.get("dort", false):
		for ev: String in r["events"]:
			Net.notify(peer, Power.GAZ_MOTS[ev])


# --- Se servir d'un objet qu'on a sur soi ---

## Renvoie vrai si la demande a été traitée ici (canne, collet, hache ou scie contre une souche,
## tuyau contre une voiture, savon, eau filtrée ou de puits).
func use(peer: int, pdata: Dictionary, it: Dictionary) -> bool:
	if not Net.states.has(peer):
		return false
	var pos: Vector3 = Net.states[peer]["pos"]
	var inv: Array = pdata["items"]
	var type: String = it["type"]
	match type:
		"canne":
			if _taches.has(peer):
				_taches.erase(peer)
				Net.notify(peer, "Tu relèves ta ligne.")
				return true
			if not Forest.near_water(pos, Provisions.PECHE_PORTEE):
				Net.notify(peer, "Il faut être au bord de l'eau.")
				return true
			var ver: Dictionary = srv._find_type(inv, "vers")
			if not ver.is_empty():
				srv._consume(inv, ver)
			_taches[peer] = {"quoi": "peche", "reste": Provisions.fishing_wait(srv.rng), "pos": pos, "appat": not ver.is_empty(), "uid": int(it["uid"])}
			Net.notify(peer, "Tu lances la ligne, un ver au bout. Il n'y a plus qu'à attendre, sans bouger." if not ver.is_empty() \
				else "Tu lances la ligne, l'hameçon nu. Il n'y a plus qu'à attendre, sans bouger.")
			srv._changed(peer, pdata)
			return true
		"collet":
			if not Forest.in_forest(pos):
				Net.notify(peer, "Ici, rien ne passe. Il faut les bois.")
				return true
			inv.erase(it)
			var taille: Vector3 = Items.TYPES["collet_pose"]["taille"]
			srv._add_world_item(srv.next_id, "collet_pose", Vector3(pos.x, Forest.ground_y(pos.x, pos.z) + taille.y / 2.0, pos.z) + _forward(peer) * 0.8,
				{"t0": srv.time, "chance": srv.rng.randf(), "couvert": Forest.canopy(pos) > 0.3})
			srv.next_id += 1
			Net.notify(peer, "Le collet est tendu en travers d'une coulée. Il faudra revenir demain.")
			srv._changed(peer, pdata)
			return true
		"hache", "scie":
			var souche := Provisions.stump_near(pos)
			if souche.is_empty():
				return false
			if _taches.has(peer):
				return true
			if float(souches.get(souche["cle"], 0.0)) > srv.time:
				Net.notify(peer, "Il n'y a plus rien à tirer de cette souche.")
				return true
			_taches[peer] = {"quoi": "coupe", "reste": float(Provisions.COUPE_SECONDES[type]), "pos": pos, "outil": type, "cle": souche["cle"]}
			srv.noise(pos, float(Provisions.COUPE_BRUIT[type]) * Traits.factor(pdata["profil"], "bruit"))
			Net.notify(peer, "Tu attaques la souche.")
			return true
		"tuyau":
			if _taches.has(peer):
				return true
			var auto := Provisions.car_near(pos, Provisions.SIPHON_PORTEE, srv.cars_moved())
			if auto.is_empty():
				Net.notify(peer, "Il faut être contre une voiture.")
				return true
			if _fuel_can(inv).is_empty():
				Net.notify(peer, "Il te faut un bidon qui ne soit pas plein.")
				return true
			if fuel_left(auto["cle"]) <= 0:
				Net.notify(peer, "Tu aspires. Rien ne vient : elle est à sec.")
				return true
			_taches[peer] = {"quoi": "siphon", "reste": Provisions.SIPHON_SECONDES, "pos": pos, "cle": auto["cle"]}
			srv.noise(pos, Provisions.SIPHON_BRUIT)
			Net.notify(peer, "L'essence monte dans le tuyau. Ça coule doucement.")
			return true
		"savon":
			wash(peer, pdata, it)
			return true
	if Items.TYPES[type].has("boit") and str(it["etat"].get("eau", "sure")) in ["filtree", "puits"]:
		var source: String = it["etat"]["eau"]
		Body.drink(pdata["corps"], float(Items.TYPES[type]["boit"]), "sure", 0.0, pdata["profil"], srv.rng)
		_bad_water(peer, pdata, Provisions.water_risk(source))
		srv._consume(inv, it)
		srv._changed(peer, pdata)
		return true
	return false


## Le bidon où tirer de l'essence : un bidon vide, ou un bidon d'essence entamé.
func _fuel_can(inv: Array) -> Dictionary:
	for it: Dictionary in inv:
		if it["type"] == "essence" and Items.quantity("essence", it["etat"]) < int(Items.TYPES["essence"]["q"]):
			return it
	return srv._find_type(inv, "bidon")


## Ce qu'il reste d'essence dans cette voiture.
func fuel_left(cle: String) -> int:
	return int(floor(fuel(cle)))


## … au plus juste : une voiture qui roule en brûle un peu à chaque mètre (sim/vehicles.gd).
func fuel(cle: String) -> float:
	return float(reservoirs.get(cle, Provisions.car_fuel(cle, srv.graine)))


func _bad_water(peer: int, pdata: Dictionary, risque: float) -> void:
	if srv.rng.randf() < risque * Traits.factor(pdata["profil"], "intox"):
		pdata["corps"]["intox"] = maxf(float(pdata["corps"]["intox"]), 10.0 * Clock.HOUR)
		Net.notify(peer, "Cette eau avait un goût de vase.")


## Se laver : à la rivière, à une pompe, à un robinet qui coule encore, à défaut avec deux
## gorgées d'un récipient. "savon" : celui qu'on y use, ou {} pour se rincer à l'eau seule.
## L'eau qui coule emporte aussi ce qui est sur les vêtements (sim/hygiene.gd).
func wash(peer: int, pdata: Dictionary, savon: Dictionary) -> bool:
	var pos: Vector3 = Net.states[peer]["pos"]
	var inv: Array = pdata["items"]
	var courante: bool = Forest.near_water(pos, 3.0) or _near_type(pos, "pompe_main", 3.0) >= 0 or srv.tap_runs(pos)
	if not courante:
		var eau := {}
		for it: Dictionary in inv:
			if EAUX.has(it["type"]) and Items.quantity(it["type"], it["etat"]) >= Provisions.TOILETTE_GORGEES:
				eau = it
				break
		if eau.is_empty():
			Net.notify(peer, "Il te faut de l'eau.")
			return false
		for n in Provisions.TOILETTE_GORGEES:
			srv._consume(inv, eau)
	var r: Dictionary = Hygiene.wash(pdata["corps"], inv, srv.time, not savon.is_empty(), courante)
	if not savon.is_empty():
		srv._consume(inv, savon)
		if int(r["etait"]) >= 1:
			Mood.washed(pdata["corps"])
	srv.noise(pos, 3.0)
	Net.notify(peer, Hygiene.wash_words(r, not savon.is_empty()))
	srv._changed(peer, pdata)
	return true


func _finish(peer: int, pdata: Dictionary, t: Dictionary) -> void:
	var inv: Array = pdata["items"]
	match t["quoi"]:
		"peche":
			if srv.rng.randf() < Provisions.bite_chance(Clock.hour(srv.time), srv.meteo, t["appat"]):
				srv._give(pdata, "poisson", Items.new_state("poisson", srv.time), peer)
				srv.noise(t["pos"], 4.0)
				var canne: Dictionary = srv._find(inv, int(t["uid"]))
				if not canne.is_empty() and srv.rng.randf() < Provisions.PECHE_USURE:
					canne["type"] = "baton"
					canne["etat"] = Items.new_state("baton", srv.time)
					Net.notify(peer, "Ça mord ! Tu le sors de l'eau, et la ligne casse net : il te reste le bâton.")
				else:
					Net.notify(peer, "Ça mord ! Tu sors un poisson de l'eau.")
			else:
				Net.notify(peer, "Le bouchon n'a pas bougé. Rien.")
		"coupe":
			souches[t["cle"]] = 1.0e15
			for n in Provisions.COUPE_BUCHES:
				srv._give(pdata, "buche", {}, peer)
			srv.noise(t["pos"], float(Provisions.COUPE_BRUIT[t["outil"]]) * Traits.factor(pdata["profil"], "bruit"))
			Net.notify(peer, "La souche est débitée : deux bûches.")
		"depece":
			srv.noise(t["pos"], Provisions.DEPECE_BRUIT)
			srv.butchered(peer, pdata, int(t["objet"]))
		"siphon":
			# La voiture est partie pendant ce temps (quelqu'un a démarré) : plus rien ne coule.
			var auto := Provisions.car_near(t["pos"], Provisions.SIPHON_PORTEE, srv.cars_moved())
			if auto.is_empty() or str(auto["cle"]) != str(t["cle"]):
				Net.notify(peer, "Le tuyau se désamorce.")
				return
			var bidon := _fuel_can(inv)
			if bidon.is_empty() or fuel_left(t["cle"]) <= 0:
				return
			reservoirs[t["cle"]] = fuel(t["cle"]) - 1.0
			if bidon["type"] == "bidon":
				bidon["type"] = "essence"
				bidon["etat"] = {"q": 1}
			else:
				bidon["etat"]["q"] = Items.quantity("essence", bidon["etat"]) + 1
			Net.notify(peer, "Le bidon s'alourdit." if fuel_left(t["cle"]) > 0 else "Le bidon s'alourdit, puis le tuyau crache de l'air : elle est vide.")
	srv._changed(peer, pdata)


# --- Se servir de ce qui est posé ---

## Renvoie vrai si la demande a été traitée ici.
func use_placed(peer: int, pdata: Dictionary, id: int, def: Dictionary) -> bool:
	var inv: Array = pdata["items"]
	var etat: Dictionary = def["etat"]
	match def["type"]:
		"groupe":
			_use_generator(peer, pdata, etat)
			_survey()
			_refresh(id)
		"parcelle":
			_use_plot(peer, pdata, etat)
			_refresh(id)
		"collet_pose":
			match Provisions.snare_result(float(etat.get("t0", srv.time)), srv.time, float(etat.get("chance", 1.0)), etat.get("couvert", true)):
				"tot":
					Net.notify(peer, "L'herbe n'est même pas foulée. C'est trop tôt.")
					return true
				"prise":
					srv._give(pdata, "lapin", Items.new_state("lapin", srv.time), peer)
					Net.notify(peer, "Un lapin s'y est pris. Tu reprends ton collet.")
				"ronge":
					Net.notify(peer, "Il y a eu une prise : il n'en reste que des poils. Tu reprends ton collet.")
				_:
					Net.notify(peer, "Rien. Tu reprends ton collet.")
			srv.items.erase(id)
			Net.broadcast_item_removed(id)
			srv._give(pdata, "collet", {}, peer)
		"pompe_main":
			srv.noise(def["pos"], 6.0)
			for it: Dictionary in inv:
				if it["type"] in ["bouteille", "casserole", "jerrican", "eau", "casserole_eau", "jerrican_eau", "soupe", "ragout"] and srv._fill(it, "puits"):
					srv._changed(peer, pdata)
					return true
			Body.drink(pdata["corps"], 30.0, "sure", 0.0, pdata["profil"], srv.rng)
			_bad_water(peer, pdata, Provisions.POMPE_RISQUE)
		"poele":
			if _feed_stove(peer, inv, etat):
				_survey()
				_refresh(id)
		"feu":
			var buche: Dictionary = srv._find_type(inv, "buche")
			if buche.is_empty():
				return false
			inv.erase(buche)
			etat["q"] = float(etat.get("q", 0)) + Provisions.BUCHE_MINUTES
		_:
			return false
	srv._changed(peer, pdata)
	return true


func _in_hand(inv: Array, type: String) -> Dictionary:
	for it: Dictionary in inv:
		if it["type"] == type and Grid.MAINS.has(it["slot"]):
			return it
	return {}


func _use_generator(peer: int, pdata: Dictionary, etat: Dictionary) -> void:
	var inv: Array = pdata["items"]
	Power.repair(etat)
	var essence := _in_hand(inv, "essence")
	var huile := _in_hand(inv, "huile")
	if not essence.is_empty() or not huile.is_empty():
		if etat["marche"]:
			Net.notify(peer, "Pas pendant qu'il tourne : coupe-le d'abord.")
		elif not essence.is_empty():
			if Power.refuel(etat, 1) == 0:
				Net.notify(peer, "Le réservoir est plein.")
			else:
				srv._consume(inv, essence)
				Net.notify(peer, "Tu verses l'essence dans le réservoir.")
		else:
			Power.service(etat)
			srv._consume(inv, huile)
			Net.notify(peer, "L'huile noire s'écoule, la neuve la remplace.")
		return
	if etat["marche"]:
		Power.stop(etat)
		Net.notify(peer, "Tu coupes le moteur. Le silence revient.")
		return
	match Power.start(etat):
		"":
			srv.noise(Net.states[peer]["pos"], Power.BRUIT)
			_bruit = Power.BRUIT_PERIODE
			Net.notify(peer, "Tu tires la poignée : le moteur prend.")
		"vide":
			Net.notify(peer, "Tu tires la poignée. Rien : le réservoir est à sec.")
		"panne":
			Net.notify(peer, "Tu tires, tu tires. Il ne veut plus rien savoir.")
		"chaud":
			Net.notify(peer, "Il est brûlant et refuse de repartir.")


func _use_plot(peer: int, pdata: Dictionary, etat: Dictionary) -> void:
	var inv: Array = pdata["items"]
	if Garden.is_ripe(etat):
		var recolte := Garden.harvest(etat, srv.rng)
		for type: String in recolte:
			srv._give(pdata, type, Items.new_state(type, srv.time), peer)
		Net.notify(peer, "Tu récoltes, les mains pleines de terre.")
		return
	if Garden.is_dead(etat):
		Garden.harvest(etat, srv.rng)
		Net.notify(peer, "Tu arraches ce qui a crevé. La terre est libre.")
		return
	if str(etat.get("plante", "")) == "":
		# La semence qu'on tient en main d'abord, sinon la première qu'on a sur soi.
		var semence := {}
		for it: Dictionary in inv:
			if Garden.is_seed(it["type"]) and (semence.is_empty() or Grid.MAINS.has(it["slot"])):
				semence = it
		if not semence.is_empty():
			Garden.sow(etat, semence["type"])
			inv.erase(semence)
			Net.notify(peer, "Tu mets en terre, et tu refermes du plat de la main.")
			return
	for it: Dictionary in inv:
		if EAUX.has(it["type"]):
			if Garden.water(etat, 1):
				srv._consume(inv, it)
				Net.notify(peer, "Tu verses l'eau au pied. La terre la boit.")
			else:
				Net.notify(peer, "La terre est déjà détrempée.")
			return
	Net.notify(peer, "%s." % Garden.describe(etat))


## Charge le poêle, et l'allume s'il est froid. Renvoie vrai si quelque chose a changé.
func _feed_stove(peer: int, inv: Array, etat: Dictionary) -> bool:
	var bois := {}
	for type: String in ["buche", "planche", "baton", "charbon"]:
		bois = srv._find_type(inv, type)
		if not bois.is_empty():
			break
	var q := float(etat.get("q", 0.0))
	if bois.is_empty():
		Net.notify(peer, "Le poêle est froid, et tu n'as rien à y mettre." if q <= 0.0 else "Le poêle brûle. Tu n'as rien à y ajouter.")
		return false
	var plus := float(Provisions.COMBUSTIBLE[bois["type"]]) * Provisions.POELE_ECONOMIE
	if q + plus > Provisions.POELE_MAX:
		Net.notify(peer, "Il est plein jusqu'à la porte.")
		return false
	if q <= 0.0:
		var allume := {}
		for it: Dictionary in inv:
			if Items.has_tool(it["type"], "feu"):
				allume = it
				break
		if allume.is_empty():
			Net.notify(peer, "Du bois, mais rien pour l'allumer.")
			return false
		srv._consume(inv, allume)
		Net.notify(peer, "Le petit bois prend. Le poêle se met à tirer.")
	else:
		Net.notify(peer, "Tu recharges le poêle.")
	inv.erase(bois)
	etat["q"] = q + plus
	return true


# --- L'établi ---

## Ce qui empêche cette recette ici ("" : rien). "its" : les objets posés sur l'établi.
func craft_refusal(peer: int, r: Dictionary, its: Array) -> String:
	if r.get("pres", "") == "terre":
		var pos: Vector3 = Net.states[peer]["pos"]
		var parcelles: Array = []
		for id in srv.items:
			if srv.items[id]["type"] == "parcelle":
				parcelles.append(srv.items[id]["pos"])
		if not Garden.can_dig(pos + _forward(peer) * 1.1, parcelles):
			return "Ici, la bêche ne mord pas. Il faut de la terre nue, dehors, et de la place."
	if r.get("special", "") == "filtrer":
		for it: Dictionary in its:
			if it["type"] == "casserole_eau" and not str(it["etat"].get("eau", "sure")) in ["riviere", "pluie"]:
				return "Cette eau-là n'a rien à laisser dans un filtre."
	return ""


## Après une recette réussie : la parcelle qu'on vient de bêcher, l'eau qu'on vient de filtrer.
func crafted(peer: int, pdata: Dictionary, r: Dictionary, its: Array) -> void:
	if r.get("pose", "") == "parcelle":
		var id: int = srv.next_id - 1
		if srv.items.has(id) and srv.items[id]["type"] == "parcelle":
			var etat := Garden.new_state()
			if srv.meteo == "pluie":
				etat["eau"] = 0.8
			srv.items[id]["etat"] = etat
			_refresh(id)
		if srv.rng.randf() < Garden.VERS:
			srv._give(pdata, "vers", Items.new_state("vers", srv.time), peer)
			Net.notify(peer, "Des vers se tortillent dans la terre retournée. Tu en gardes quelques-uns.")
	if r.get("special", "") == "filtrer":
		for it: Dictionary in its:
			if it["type"] == "casserole_eau":
				it["etat"]["eau"] = "filtree"


## Un feu qui s'éteint laisse du charbon de bois dans ses cendres.
func fire_out(def: Dictionary) -> void:
	var p: Vector3 = def["pos"]
	var taille: Vector3 = Items.TYPES["charbon"]["taille"]
	var sol: float = p.y - float((Items.TYPES["feu"]["taille"] as Vector3).y) / 2.0
	srv._add_world_item(srv.next_id, "charbon", Vector3(p.x, sol + taille.y / 2.0, p.z), {})
	srv.next_id += 1


# --- Outils ---

func _forward(peer: int) -> Vector3:
	var yaw: float = Net.states[peer]["yaw"]
	return Vector3(-sin(yaw), 0, -cos(yaw))


## Numéro de l'objet posé de ce type le plus proche à moins de "rayon", ou -1.
func _near_type(pos: Vector3, type: String, rayon: float) -> int:
	for id in srv.items:
		var def: Dictionary = srv.items[id]
		if def["type"] == type and Vector2((def["pos"] as Vector3).x - pos.x, (def["pos"] as Vector3).z - pos.z).length() < rayon:
			return id
	return -1


func _tell_near(pos: Vector3, texte: String) -> void:
	for peer in Net.players:
		if Net.states.has(peer) and (Net.states[peer]["pos"] as Vector3).distance_to(pos) < PRES:
			Net.notify(peer, texte)


## Redit à tous l'état d'un objet posé (ce qu'on y lit, ce qu'on en voit a changé).
func _refresh(id: int) -> void:
	if not srv.items.has(id) or Net.server != srv:
		return
	var def: Dictionary = srv.items[id]
	Net.broadcast_item_removed(id)
	srv.items[id] = def
	Net.broadcast_item_added(id, def["type"], def["pos"], def["etat"])
