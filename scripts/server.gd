extends Node
## Logique de l'hôte. Tout se décide ici : le temps, l'épidémie, le butin, les inventaires,
## le corps des joueurs, le combat, la sauvegarde.
## Les autres joueurs envoient des demandes ; l'hôte les vérifie avant de les appliquer.

const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Timeline := preload("res://scripts/sim/timeline.gd")
const Body := preload("res://scripts/sim/body.gd")
const Traits := preload("res://scripts/traits.gd")
const Population := preload("res://scripts/sim/population.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Forest := preload("res://scripts/sim/forest.gd")

const SAVE_VERSION := 4
const PICKUP_RANGE := 4.0
const USE_RANGE := 2.6           # distance pour se servir d'un meuble (lit, évier) ou d'une porte
const MAX_HP := 100
const AUTOSAVE_SECONDS := 10.0
const ATTACK_NOISE := 10.0       # distance à laquelle un coup s'entend
const BODY_STEP := 60.0          # le corps avance par minutes de jeu
const DOOR_HP := 60.0
const TAP_RISK := {"normal": 0.04, "annonce": 0.2, "bombardement": 0.2, "survie": 0.2, "remede": 0.0}
const METEOS := ["clair", "couvert", "couvert", "pluie", "brouillard"]

var save_file := "user://monde.sav"
var next_id := 0
var items: Dictionary = {}     # id d'objet -> {type, pos, etat} : objets posés dans le monde
var players: Dictionary = {}   # pseudo -> fiche (voir player_data)
var pop := Population.new()
var foret := Forest.new()      # la cueillette : ce qui a été pris, ce qui repousse
var doors: Dictionary = {}     # id de porte -> {open, hp, planches}
var ruins: Dictionary = {}     # id de bâtiment -> vrai s'il a été touché par une bombe
var time := Clock.START
var phase := "normal"
var normal_hours := Timeline.NORMAL_HOURS
var meteo := "couvert"
var _gen_noise := 0.0
var flags := {"eau": true, "courant": true}
var graine := 0
var time_factor := 1.0         # pour les tests : fait passer le temps plus vite
var rng := RandomNumberGenerator.new()

var _last_attack: Dictionary = {}  # id réseau -> heure du dernier coup (s)
var _autosave := 0.0
var _body_acc := 0.0
var _snapshot := 0.0
var _clock_sync := 0.0
var _status_sync := 0.0
var _meteo_dans := 3.0 * 3600.0
var _strike_dans := 0.0
var _accel := 1.0
var _slow := 0.0


func _process(delta: float) -> void:
	_accel = Clock.SLEEP_SPEED if _everyone_sleeps() else 1.0
	var dt := delta * Clock.SCALE * _accel * time_factor
	var avant := time
	time += dt

	for texte: String in Timeline.bulletins_between(avant, time, normal_hours):
		_bulletin(texte)
	if phase != "remede":
		var p := Timeline.phase_at(time, normal_hours)
		if p != phase:
			_enter_phase(p)

	_meteo_dans -= dt
	if _meteo_dans <= 0.0:
		_meteo_dans = rng.randf_range(2.0, 5.0) * Clock.HOUR
		meteo = METEOS[rng.randi() % METEOS.size()]
		_send_clock()

	_body_acc += dt
	while _body_acc >= BODY_STEP:
		_body_acc -= BODY_STEP
		_update_bodies(BODY_STEP)
		_update_placed(BODY_STEP)

	var vivants := []
	var maitres := {}
	var calme := {}
	for peer in Net.players:
		if Net.states.has(peer) and not Net.players[peer]["dead"]:
			vivants.append(Net.states[peer]["pos"])
			maitres[Net.players[peer]["name"]] = Net.states[peer]["pos"]
			var pd := _data_of(peer)
			if not pd.is_empty():
				calme[Net.players[peer]["name"]] = Traits.factor(pd["profil"], "peur_animal")
	pop.step(dt, time, phase, {"line_clear": _line_clear if Net.world != null else Callable(), "players": vivants, "owners": maitres, "calme": calme})
	_slow += delta
	if _slow >= 0.5:
		_slow = 0.0
		_alarms()
		_forage(vivants)
	_drain_events()
	if phase == "bombardement":
		_bombing(dt)

	_snapshot += delta
	if _snapshot >= 0.1:
		_snapshot = 0.0
		Net.broadcast_actors(pop.actors)
	_clock_sync += delta
	if _clock_sync >= 2.0:
		_send_clock()
	_status_sync += delta
	if _status_sync >= 4.0:
		_status_sync = 0.0
		for peer in Net.players:
			_send_status(peer)
	_autosave += delta
	if _autosave >= AUTOSAVE_SECONDS:
		save()


# --- Monde et sauvegarde ---

func new_world() -> void:
	graine = int(Time.get_unix_time_from_system()) if Net.options.get("graine", "") == "" else int(Net.options["graine"])
	rng.seed = graine
	next_id = 0
	items = {}
	players = {}
	doors = {}
	ruins = {}
	flags = {"eau": true, "courant": true}
	meteo = "couvert"
	phase = "normal"
	normal_hours = float(Net.options.get("vie-normale", Timeline.NORMAL_HOURS))
	time = Clock.START
	for def: Dictionary in Layout.initial_items(graine):
		def["etat"] = Items.new_state(def["type"], time)
		if def["type"] == "livre":
			def["etat"]["livre"] = def.get("livre", Recipes.random_book(rng))
			def.erase("livre")
		items[next_id] = def
		next_id += 1
	for d: Dictionary in Layout.doors():
		doors[int(d["id"])] = {"open": int(d["building"]) == Layout.PLAYER_HOME, "hp": DOOR_HP, "planches": 0}
	foret = Forest.new(time)
	pop = Population.new()
	pop.populate(graine, Timeline.times(normal_hours)["annonce"])
	_apply_options()
	save()


## Options de lancement utiles aux tests : --heure=17.5 (heure de départ), --temps=20 (vitesse).
func _apply_options() -> void:
	if Net.options.has("heure"):
		time = float(Net.options["heure"]) * Clock.HOUR
	if Net.options.has("temps"):
		time_factor = float(Net.options["temps"])
	if Net.options.has("sans-habitants"):
		pop.actors = {}
	phase = Timeline.phase_at(time, normal_hours)


## Charge la sauvegarde. Renvoie faux s'il n'y en a pas (ou si elle est illisible).
func load_world() -> bool:
	if not FileAccess.file_exists(save_file):
		return false
	var data: Variant = str_to_var(FileAccess.get_file_as_string(save_file))
	if typeof(data) == TYPE_DICTIONARY and int(data.get("version", 0)) == 3:
		_migrate_pockets(data)
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != SAVE_VERSION:
		# On met le fichier de côté plutôt que de l'écraser.
		var path := ProjectSettings.globalize_path(save_file)
		DirAccess.rename_absolute(path, path + ".ancienne")
		push_warning("Sauvegarde d'une ancienne version, mise de côté : %s.ancienne" % path)
		return false
	next_id = data["next_id"]
	items = data["items"]
	players = data["players"]
	doors = data["doors"]
	ruins = data["ruins"]
	time = data["time"]
	phase = data["phase"]
	normal_hours = data["normal_hours"]
	meteo = data["meteo"]
	flags = data["flags"]
	graine = data["graine"]
	rng.seed = graine + int(time)
	pop = Population.new()
	pop.actors = data["actors"]
	pop.next_id = data["next_actor"]
	pop.annonce_t = Timeline.times(normal_hours)["annonce"]
	pop.rng.seed = graine + int(time) + 1
	pop._phase = phase
	pop.after_load()
	foret = Forest.new(Clock.START)
	foret.load_data(data.get("foret", {}))
	for pname: String in players:
		players[pname]["dort"] = false
		Body.repair(players[pname]["corps"])
	if Net.options.has("temps"):
		time_factor = float(Net.options["temps"])
	return true


## Sauvegarde d'avant les poches (version 3) : chaque inventaire passe de la grille unique aux
## contenants. Ce qui ne rentre plus tombe aux pieds du joueur, ou chez lui s'il n'a pas encore joué.
func _migrate_pockets(data: Dictionary) -> void:
	var rang := 0
	for pname: String in data["players"]:
		var pdata: Dictionary = data["players"][pname]
		var r: Dictionary = Grid.migrate(pdata["items"])
		pdata["items"] = r["garde"]
		var pieds: Vector3 = Layout.standing_spot(Layout.building(Layout.PLAYER_HOME), rang)
		if typeof(pdata.get("pos")) == TYPE_VECTOR3:
			pieds = pdata["pos"]
		var tombes: Array = r["tombe"]
		for i in tombes.size():
			var it: Dictionary = tombes[i]
			var angle := TAU * float(i) / float(tombes.size())
			var taille: Vector3 = Items.TYPES[it["type"]]["taille"]
			data["items"][int(it["uid"])] = {"type": it["type"], "etat": it["etat"],
				"pos": Vector3(pieds.x + cos(angle) * 0.6, pieds.y + taille.y / 2.0, pieds.z + sin(angle) * 0.6)}
		rang += 1
	data["version"] = 4


## Un joueur quitte la partie : on retient où il était, il y reviendra.
func player_left(peer: int) -> void:
	var pdata := _data_of(peer)
	if pdata.is_empty():
		return
	pdata["dort"] = false
	if Net.states.has(peer) and float(pdata["hp"]) > 0.0:
		pdata["pos"] = Net.states[peer]["pos"]
	save()


func save() -> void:
	_autosave = 0.0
	for peer in Net.players:
		var pd := _data_of(peer)
		if not pd.is_empty() and Net.states.has(peer) and float(pd["hp"]) > 0.0:
			pd["pos"] = Net.states[peer]["pos"]
	var f := FileAccess.open(save_file, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % save_file)
		return
	f.store_string(var_to_str({
		"version": SAVE_VERSION, "next_id": next_id, "items": items, "players": players,
		"doors": doors, "ruins": ruins, "time": time, "phase": phase, "normal_hours": normal_hours,
		"meteo": meteo, "flags": flags, "graine": graine,
		"actors": pop.actors, "next_actor": pop.next_id, "foret": foret.save_data(),
	}))


# --- Le temps et le déroulé ---

func _send_clock() -> void:
	_clock_sync = 0.0
	Net.broadcast_clock(time, phase, meteo, Clock.SCALE * _accel * time_factor, flags)


func _enter_phase(p: String) -> void:
	phase = p
	match p:
		"bombardement":
			_strike_dans = 60.0
		"survie":
			flags["eau"] = false
			flags["courant"] = false
			Net.notify_all("Le silence retombe. Plus d'eau au robinet, plus de courant.")
	_send_clock()
	save()


## Un bulletin de radio : on l'entend chez soi tant qu'il y a du courant, ou avec une radio à piles.
## L'alerte, elle, passe par les sirènes : tout le monde l'entend.
func _bulletin(texte: String) -> void:
	var alerte := texte.begins_with("ALERTE")
	for peer in Net.players:
		if alerte or _hears_radio(peer):
			Net.send_radio(peer, texte, alerte)


func _hears_radio(peer: int) -> bool:
	var pdata := _data_of(peer)
	if pdata.is_empty():
		return false
	for it: Dictionary in pdata["items"]:
		if it["type"] == "radio":
			return true
	if not flags["courant"] or not Net.states.has(peer):
		return false
	return not Layout.building_at(Net.states[peer]["pos"]).is_empty()


func _everyone_sleeps() -> bool:
	var dormeurs := 0
	for peer in Net.players:
		var pdata := _data_of(peer)
		if pdata.is_empty() or int(pdata["hp"]) <= 0:
			continue
		if not pdata.get("dort", false):
			return false
		dormeurs += 1
	return dormeurs > 0


# --- Joueurs ---

## Fiche d'un joueur : {hp, items, corps, profil, argent, dort, vies, pos}.
func player_data(pname: String, profil: Dictionary = {}) -> Dictionary:
	if not players.has(pname):
		var p := Traits.sanitize(profil)
		var metier: Dictionary = Traits.METIERS[p["metier"]]
		var pdata := {"hp": float(MAX_HP), "items": [], "corps": Body.new_body(), "profil": p,
			"argent": int(metier["argent"]), "dort": false, "vies": 0, "pos": null}
		players[pname] = pdata
		# La veste d'abord : ses poches servent à ranger le reste.
		var a_donner: Array = ["veste"]
		if Traits.has(p, "myopie"):
			a_donner.append("lunettes")
		a_donner.append_array(metier["objets"])
		if p["animal"] != "aucun":
			a_donner.append("croquettes")
		_start_kit(pdata, a_donner, players.size() - 1)
		if p["animal"] != "aucun":
			pop.add_pet(p["animal"], pname, Layout.standing_spot(Layout.building(Layout.PLAYER_HOME), 5))
	return players[pname]


## Ce qu'un nouveau joueur a au départ. Il n'a pas de sac sur le dos : ce qu'il porte tient dans
## ses poches (une arme dans la main), le reste l'attend chez lui, dans son sac d'écolier posé
## par terre. Ce qui est trop long pour le sac est posé à côté.
func _start_kit(pdata: Dictionary, types: Array, rang: int) -> void:
	var inv: Array = pdata["items"]
	var pieds := Layout.standing_spot(Layout.building(Layout.PLAYER_HOME), rang)
	var sac_uid := next_id
	next_id += 1
	# Un inventaire à part, qui ne contient que le sac : on y range comme on rangerait sur soi.
	var rangement := [{"uid": sac_uid, "type": "sac_ecole", "slot": "porte", "x": 0, "y": 0, "rot": false, "etat": {}}]
	for type: String in types:
		var entry := _new_entry(type)
		if Grid.place_new(inv, entry, false, true, false):
			inv.append(entry)
			continue
		var spot := Grid.find_spot_in(rangement, type, sac_uid)
		if spot.is_empty():
			var taille: Vector3 = Items.TYPES[type]["taille"]
			_add_world_item(int(entry["uid"]), type, pieds + Vector3(0.45, taille.y / 2.0, 0.0), entry["etat"])
			continue
		entry["slot"] = "poche"
		entry.merge(spot, true)
		rangement.append(entry)
	var etat := {}
	var contenu := Grid.pack(rangement, sac_uid)
	if not contenu.is_empty():
		etat["contenu"] = contenu
	_add_world_item(sac_uid, "sac_ecole", pieds + Vector3(0, float(Items.TYPES["sac_ecole"]["taille"].y) / 2.0, 0), etat)


## Un exemplaire neuf, pas encore rangé.
func _new_entry(type: String, etat := {}) -> Dictionary:
	var entry := {"uid": next_id, "type": type, "slot": "poche", "dans": Grid.PANTALON, "poche": 0, "x": 0, "y": 0, "rot": false,
		"etat": etat if not etat.is_empty() else Items.new_state(type, time)}
	next_id += 1
	if type == "livre" and not entry["etat"].has("livre"):
		entry["etat"]["livre"] = Recipes.random_book(rng)
	return entry


## Met un objet neuf dans l'inventaire d'un joueur : dans une poche, à défaut dans une main
## libre, à défaut au sol à ses pieds (chez lui s'il n'est pas là).
func _give(pdata: Dictionary, type: String, etat := {}, peer := 0) -> void:
	var entry := _new_entry(type, etat)
	if Grid.place_new(pdata["items"], entry, false, true):
		pdata["items"].append(entry)
		return
	var pos := Layout.standing_spot(Layout.building(Layout.PLAYER_HOME), int(entry["uid"])) + Vector3(0, 0.1, 0)
	if peer != 0:
		pos = _ground_spot(peer, type, Vector3(0.5, 0, 0).rotated(Vector3.UP, rng.randf() * TAU))
	_add_world_item(int(entry["uid"]), type, pos, entry["etat"])


## Type de l'arme ou de la lampe tenue dans la main droite, ou "". Ce qu'on porte seulement à
## la main (un sac, une casserole) ne se montre pas et ne frappe pas : on cogne du poing.
func weapon_of(pdata: Dictionary) -> String:
	for it in pdata["items"]:
		if it["slot"] == "main" and Items.is_holdable(it["type"]):
			return it["type"]
	return ""


func _data_of(peer: int) -> Dictionary:
	if not Net.players.has(peer):
		return {}
	return player_data(Net.players[peer]["name"])


## Données du joueur s'il est connu et vivant, {} sinon.
func _alive(peer: int) -> Dictionary:
	var pdata := _data_of(peer)
	if pdata.is_empty() or float(pdata["hp"]) <= 0.0:
		return {}
	return pdata


func _find(inv: Array, uid: int) -> Dictionary:
	for it in inv:
		if int(it["uid"]) == uid:
			return it
	return {}


func _find_type(inv: Array, type: String) -> Dictionary:
	for it in inv:
		if it["type"] == type:
			return it
	return {}


## À appeler après tout changement d'inventaire ou de santé d'un joueur.
func _changed(peer: int, pdata: Dictionary) -> void:
	var info: Dictionary = Net.players[peer]
	var weapon := weapon_of(pdata)
	var dead := float(pdata["hp"]) <= 0.0
	if info["weapon"] != weapon or info["dead"] != dead:
		info["weapon"] = weapon
		info["dead"] = dead
		Net.broadcast_players()
	_send_status(peer)


func _send_status(peer: int) -> void:
	var pdata := _data_of(peer)
	if pdata.is_empty():
		return
	var effets: Dictionary = Body.effects(pdata["corps"], float(pdata["hp"]), pdata["profil"])
	# Le peureux : un mort à portée de vue, et les mains tremblent, le souffle s'emballe.
	if Traits.has(pdata["profil"], "peur") and Net.states.has(peer) \
			and not pop.nearest("zombie", Net.states[peer]["pos"], 9.0).is_empty():
		effets["tremble"] = maxf(float(effets.get("tremble", 0.0)), 1.0)
		effets["endurance"] = float(effets.get("endurance", 1.0)) * 0.7
		effets["peur"] = true
	if Traits.has(pdata["profil"], "myopie") and not _wears(pdata, "lunettes"):
		effets["myope"] = true
	# Ce qu'on porte pèse sur les jambes et sur le souffle.
	Body.apply_burden(effets, Body.burden(Grid.felt_weight(pdata["items"]), pdata["profil"]))
	effets["sac"] = Grid.has_backpack(pdata["items"])
	Net.send_status(peer, pdata["items"], {
		"hp": int(ceil(float(pdata["hp"]))), "corps": pdata["corps"], "argent": int(pdata["argent"]),
		"profil": pdata["profil"], "dort": pdata["dort"], "vies": int(pdata["vies"]),
		"effets": effets,
		"precis": _precise(pdata), "isolation": _insulation(pdata),
	})


func _wears(pdata: Dictionary, type: String) -> bool:
	for it: Dictionary in pdata["items"]:
		if it["slot"] == "porte" and it["type"] == type:
			return true
	return false


func _precise(pdata: Dictionary) -> bool:
	return Traits.has(pdata["profil"], "diagnostic")


func _insulation(pdata: Dictionary) -> float:
	var total := 0.0
	for it: Dictionary in pdata["items"]:
		if it["slot"] == "porte" and Items.is_clothing(it["type"]):
			total += float(Items.TYPES[it["type"]]["vetement"]["isolation"])
	return total


func _rain_cover(pdata: Dictionary) -> float:
	var best := 0.0
	for it: Dictionary in pdata["items"]:
		if it["slot"] == "porte" and Items.is_clothing(it["type"]):
			best = maxf(best, float(Items.TYPES[it["type"]]["vetement"]["pluie"]))
	return best


# --- Le corps des joueurs ---

func _update_bodies(dt: float) -> void:
	for peer in Net.players:
		var pdata := _alive(peer)
		if pdata.is_empty():
			continue
		_burn_light(peer, pdata, dt)
		var r: Dictionary = Body.update(pdata["corps"], float(pdata["hp"]), dt, _body_context(peer, pdata))
		pdata["hp"] = r["hp"]
		for ev: String in r["events"]:
			_body_event(peer, pdata, ev)
		if float(pdata["hp"]) <= 0.0:
			_kill(peer, pdata)


## Le joueur allume ou éteint ce qu'il tient (lampe, torche).
func light(peer: int, on: bool) -> void:
	var pdata := _alive(peer)
	if not pdata.is_empty():
		pdata["lumiere"] = on


## Vrai si ce joueur tient une lumière allumée : dans le noir, elle se voit de loin.
func light_on(peer: int) -> bool:
	var pdata := _data_of(peer)
	if pdata.is_empty() or not pdata.get("lumiere", false):
		return false
	for it: Dictionary in pdata["items"]:
		if it["slot"] == "main" and Items.TYPES[it["type"]].has("lumiere"):
			return float(it["etat"].get("pile", 1.0)) > 0.0
	return false


## La pile se vide (huit heures de lumière), la torche se consume (une heure).
func _burn_light(peer: int, pdata: Dictionary, dt: float) -> void:
	if not pdata.get("lumiere", false):
		return
	var inv: Array = pdata["items"]
	for it: Dictionary in inv:
		if it["slot"] != "main" or not Items.TYPES[it["type"]].has("lumiere"):
			continue
		var etat: Dictionary = it["etat"]
		if etat.has("pile"):
			if float(etat["pile"]) <= 0.0:
				return
			etat["pile"] = maxf(0.0, float(etat["pile"]) - dt / (8.0 * Clock.HOUR))
			if float(etat["pile"]) <= 0.0:
				Net.notify(peer, "La lampe faiblit, puis s'éteint : la pile est vide.")
				_send_status(peer)
		elif etat.has("q"):
			etat["q"] = int(etat["q"]) - int(round(dt / 60.0))
			if int(etat["q"]) <= 0:
				Net.notify(peer, "La torche s'éteint. Il n'en reste qu'un bâton noirci.")
				_consume_whole(peer, pdata, it)
		return


func _consume_whole(peer: int, pdata: Dictionary, it: Dictionary) -> void:
	var inv: Array = pdata["items"]
	var reste: String = Items.TYPES[it["type"]].get("vide", "")
	inv.erase(it)
	if reste != "":
		_give(pdata, reste, Items.new_state(reste, time), peer)
	_changed(peer, pdata)


func _body_context(peer: int, pdata: Dictionary) -> Dictionary:
	var pos: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Layout.player_spawn(Net.spawn_rank(peer))
	var speed: float = Net.states[peer]["speed"] if Net.states.has(peer) else 0.0
	var b := Layout.building_at(pos)
	var dedans := not b.is_empty() and not ruins.has(int(b.get("id", -1)))
	var air := Clock.air_temperature(time, meteo)
	if dedans:
		air = 19.0 if flags["courant"] else air + 4.0
	else:
		air += Forest.wind_shelter(pos)   # sous les arbres, moins de vent ; la pluie, elle, passe
	var pluie := meteo == "pluie" and not dedans and rng.randf() > _rain_cover(pdata)
	# Marcher chargé demande plus d'effort : on a plus vite faim, soif et chaud.
	var charge := Body.burden(Grid.felt_weight(pdata["items"]), pdata["profil"])
	return {
		"air": air, "abri": dedans, "pluie": pluie, "feu": _near_fire(pos),
		"isolation": _insulation(pdata), "effort": clampf(speed / 6.0 * (1.0 + charge), 0.0, 1.0),
		"dort": pdata["dort"], "lit": pdata["dort"] and _near_furniture(pos, "lit"),
		"profile": pdata["profil"], "rng": rng,
	}


func _body_event(peer: int, pdata: Dictionary, ev: String) -> void:
	var pos: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Vector3.ZERO
	match ev:
		"toux":
			noise(pos, 9.0 * Traits.factor(pdata["profil"], "bruit"))
			Net.broadcast_player_event(peer, "toux")
		"vomit":
			noise(pos, 7.0)
			Net.broadcast_player_event(peer, "vomit")
			Net.notify(peer, "Tu vomis.")
		"rhume":
			Net.notify(peer, "Tu as pris froid.")
	if pdata["dort"] and ev in ["toux", "vomit"]:
		wake(peer, "")


func _near_fire(pos: Vector3) -> bool:
	for id in items:
		var def: Dictionary = items[id]
		if def["type"] == "feu" and (def["pos"] as Vector3).distance_to(pos) < 3.5:
			return true
	return false


func _near_furniture(pos: Vector3, type: String) -> bool:
	var b := Layout.building_at(pos)
	if b.is_empty():
		return false
	for f: Dictionary in Layout.furniture(b):
		if f["type"] == type:
			var fpos: Vector3 = f["pos"]
			if Vector2(fpos.x - pos.x, fpos.z - pos.z).length() < USE_RANGE:
				return true
	return false


## Se coucher ou se lever. On ne s'endort que dans un lit, et pas avec un mort dans la pièce.
func sleep(peer: int, on: bool) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer):
		return
	if not on:
		wake(peer, "")
		return
	var pos: Vector3 = Net.states[peer]["pos"]
	if not _near_furniture(pos, "lit"):
		Net.notify(peer, "Il te faut un lit.")
		return
	if not pop.nearest("zombie", pos, 12.0).is_empty():
		Net.notify(peer, "Impossible de fermer l'œil : quelque chose rôde tout près.")
		return
	pdata["dort"] = true
	_send_status(peer)
	_send_clock()


func wake(peer: int, raison: String) -> void:
	var pdata := _data_of(peer)
	if pdata.is_empty() or not pdata["dort"]:
		return
	pdata["dort"] = false
	if raison != "":
		Net.notify(peer, raison)
	_send_status(peer)
	_send_clock()


# --- Objets ---

func pickup(peer: int, item_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not items.has(item_id) or not Net.states.has(peer):
		return
	var def: Dictionary = items[item_id]
	var player_pos: Vector3 = Net.states[peer]["pos"]
	var item_pos: Vector3 = def["pos"]
	if player_pos.distance_to(item_pos) > PICKUP_RANGE:
		return
	var type: String = def["type"]
	if not Items.TYPES.has(type) or Items.TYPES[type].has("fixe"):
		return
	var inv: Array = pdata["items"]
	# À l'épicerie, tant que la vie est normale, on paie ce qu'on prend.
	var prix := int(Items.TYPES[type].get("prix", 0)) if def.get("vente", false) and phase == "normal" else 0
	if prix > int(pdata["argent"]):
		Net.notify(peer, "%s : %d €. Tu n'as pas assez." % [Items.nom(type), prix])
		return
	# Un sac posé garde ce qu'il contient : on le reprend avec tout ce qu'il y a dedans.
	var etat: Dictionary = def.get("etat", {})
	var contenu: Array = etat.get("contenu", [])
	var entry := {"uid": item_id, "type": type, "slot": "poche", "dans": Grid.PANTALON, "poche": 0, "x": 0, "y": 0, "rot": false, "etat": etat}
	if not Grid.place_new(inv, entry, not contenu.is_empty()):
		if Items.is_container(type) and not contenu.is_empty():
			Net.notify(peer, "Il est plein, et tu n'as ni le dos ni une main de libre.")
		else:
			Net.notify(peer, "Plus de place : ni poche, ni main libre.")
		return
	etat.erase("contenu")
	items.erase(item_id)
	inv.append(entry)
	Grid.unpack(inv, item_id, contenu)
	if prix > 0:
		pdata["argent"] = int(pdata["argent"]) - prix
		Net.notify(peer, "%s : %d €. Il te reste %d €." % [Items.nom(type), prix, int(pdata["argent"])])
	Net.broadcast_item_removed(item_id)
	_changed(peer, pdata)


## Déplacer un objet de l'inventaire : dans une main ("main", "main2"), sur soi ("porte"), ou
## dans une poche ("poche" : case x, y du compartiment "poche" du contenant "dans").
func move_item(peer: int, uid: int, slot: String, x: int, y: int, rot: bool, dans := Grid.PANTALON, poche := 0) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty():
		return
	if Grid.MAINS.has(slot):
		var tenu := Grid.held(inv, slot)
		if not tenu.is_empty() and int(tenu["uid"]) != uid:
			Net.notify(peer, "Tu as déjà quelque chose dans cette main.")
			return
		it["slot"] = slot
	elif slot == "porte":
		var refus := Grid.wear_error(inv, it)
		if refus != "":
			Net.notify(peer, refus)
			return
		it["slot"] = "porte"
	elif slot == "poche":
		if not Grid.can_place(inv, it["type"], dans, poche, x, y, rot, uid):
			if not Grid.contents(inv, uid).is_empty():
				Net.notify(peer, "Vide d'abord ses poches.")
			return
		it["slot"] = "poche"
		it["dans"] = dans
		it["poche"] = poche
		it["x"] = x
		it["y"] = y
		it["rot"] = rot
	else:
		return
	_changed(peer, pdata)


## Se servir d'un objet de l'inventaire : manger, boire, se soigner, s'habiller.
func use_item(peer: int, uid: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty():
		return
	var type: String = it["type"]
	var info: Dictionary = Items.TYPES[type]
	var etat: Dictionary = it["etat"]
	var body: Dictionary = pdata["corps"]
	var profil: Dictionary = pdata["profil"]
	if info.has("mange"):
		var m: Dictionary = info["mange"]
		var avarie: bool = Items.is_spoiled(etat, time) or m.get("cru", false)
		var evs: Array = Body.eat(body, float(m["faim"]), float(m["eau"]), avarie, profil, rng)
		if m.has("toxique"):
			evs = Body.poison(body, float(m["toxique"]))
		if evs.has("intox"):
			Net.notify(peer, "Ça avait un goût bizarre.")
		_consume(inv, it)
	elif info.has("boit"):
		var source: String = etat.get("eau", "sure")
		var evs: Array = Body.drink(body, float(info["boit"]), source, float(TAP_RISK[phase]), profil, rng)
		if evs.has("intox"):
			Net.notify(peer, "Cette eau avait un goût de vase.")
		_consume(inv, it)
	elif info.has("soin"):
		match info["soin"]:
			"bandage":
				if not Body.bandage(body, profil, float(info.get("force", 6.0))):
					Net.notify(peer, "Tu ne saignes pas.")
					return
				_consume(inv, it)
			"desinfectant":
				if not Body.disinfect(body, profil):
					Net.notify(peer, "Aucune plaie fraîche à désinfecter.")
					return
				Net.notify(peer, "Ça brûle. La plaie est propre.")
				_consume(inv, it)
			"antibio":
				Body.antibiotics(body)
				_consume(inv, it)
			"thermometre":
				Net.notify(peer, "Thermomètre : %.1f °C." % float(body["temp"]))
				return
	elif type == "remede":
		Body.cure(body)
		Net.notify(peer, "Le remède fait effet.")
		_consume(inv, it)
	elif Items.is_wearable(type):
		if it["slot"] != "porte":
			move_item(peer, uid, "porte", 0, 0, false)
			return
		# Retirer un vêtement ou un sac : vide, il se range ; plein, il part avec ce qu'il a
		# dans les poches, dans une main libre ou par terre.
		var spot := Grid.find_spot(inv, type, uid) if Grid.contents(inv, uid).is_empty() else {}
		if not spot.is_empty():
			it["slot"] = "poche"
			it.merge(spot, true)
		elif Grid.free_hand(inv) != "":
			it["slot"] = Grid.free_hand(inv)
		else:
			Net.notify(peer, "Les mains prises, tu le laisses glisser à terre.")
			_to_ground(peer, pdata, it, Vector3(0.4, 0, 0).rotated(Vector3.UP, rng.randf() * TAU))
	elif type == "conserve":
		Net.notify(peer, "Elle est fermée.")
		return
	else:
		return
	_changed(peer, pdata)


## Retire une unité d'un objet ; vide, il devient autre chose (bouteille vide) ou disparaît.
func _consume(inv: Array, it: Dictionary) -> void:
	var info: Dictionary = Items.TYPES[it["type"]]
	var etat: Dictionary = it["etat"]
	var q := Items.quantity(it["type"], etat) - 1
	if q > 0:
		etat["q"] = q
		return
	var vide: String = info.get("vide", "")
	if vide == "":
		inv.erase(it)
		return
	it["type"] = vide
	it["etat"] = Items.new_state(vide, time)
	# Le nouvel objet n'a pas forcément la même taille : on le replace si besoin.
	if it["slot"] == "poche" and not Grid.can_place(inv, vide, int(it["dans"]), int(it["poche"]), int(it["x"]), int(it["y"]), it["rot"], int(it["uid"])):
		var spot := Grid.find_spot(inv, vide, int(it["uid"]))
		if not spot.is_empty():
			it.merge(spot, true)
		elif Grid.free_hand(inv) != "":
			it["slot"] = Grid.free_hand(inv)
		else:
			inv.erase(it)


func drop_item(peer: int, uid: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer):
		return
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty():
		return
	var yaw: float = Net.states[peer]["yaw"]
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	_to_ground(peer, pdata, it, forward * 0.9)
	_changed(peer, pdata)


## Pose au sol un objet de l'inventaire. Un sac ou une veste emporte ce qu'il a dans les poches.
func _to_ground(peer: int, pdata: Dictionary, it: Dictionary, offset: Vector3) -> void:
	var inv: Array = pdata["items"]
	var etat: Dictionary = it["etat"]
	var contenu := Grid.pack(inv, int(it["uid"]))
	if not contenu.is_empty():
		etat["contenu"] = contenu
	inv.erase(it)
	_add_world_item(int(it["uid"]), it["type"], _ground_spot(peer, it["type"], offset), etat)


func _add_world_item(item_id: int, type: String, pos: Vector3, etat := {}) -> void:
	items[item_id] = {"type": type, "pos": pos, "etat": etat}
	Net.broadcast_item_added(item_id, type, pos, etat)


## Endroit où poser un objet au sol, à côté d'un joueur.
func _ground_spot(peer: int, type: String, offset: Vector3) -> Vector3:
	var feet: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Layout.player_spawn(Net.spawn_rank(peer))
	var size: Vector3 = Items.TYPES[type]["taille"]
	if Net.world == null:
		return feet + offset + Vector3(0, size.y / 2.0, 0)
	return Net.world.place_on_ground(feet, offset, size.y / 2.0)


## L'évier : boire au robinet, ou remplir une bouteille. Au bord de la rivière, c'est elle qu'on boit.
func tap(peer: int, uid: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer):
		return
	if Forest.near_water(Net.states[peer]["pos"]):
		noise(Net.states[peer]["pos"], 3.0)
		if uid < 0:
			var evs: Array = Body.drink(pdata["corps"], 30.0, "riviere", 0.0, pdata["profil"], rng)
			if evs.has("intox"):
				Net.notify(peer, "Cette eau avait un goût de vase.")
		else:
			var recipient := _find(pdata["items"], uid)
			if recipient.is_empty() or not _fill(recipient, "riviere"):
				Net.notify(peer, "Rien à remplir.")
		_changed(peer, pdata)
		return
	if not _near_furniture(Net.states[peer]["pos"], "evier"):
		return
	if not flags["eau"]:
		Net.notify(peer, "Le robinet tousse et ne donne plus rien.")
		return
	noise(Net.states[peer]["pos"], 3.0)
	if uid < 0:
		Body.drink(pdata["corps"], 30.0, "robinet", float(TAP_RISK[phase]), pdata["profil"], rng)
		_changed(peer, pdata)
		return
	var it := _find(pdata["items"], uid)
	if it.is_empty():
		return
	if not _fill(it, "robinet"):
		Net.notify(peer, "Rien à remplir.")
	_changed(peer, pdata)


## Remplit un récipient. Une eau douteuse mélangée à une eau sûre reste douteuse.
func _fill(it: Dictionary, source: String) -> bool:
	var pleins := {"bouteille": "eau", "casserole": "casserole_eau", "eau": "eau", "casserole_eau": "casserole_eau"}
	if not pleins.has(it["type"]):
		return false
	var plein: String = pleins[it["type"]]
	var reste := 0 if it["type"] != plein else Items.quantity(plein, it["etat"])
	var avant: String = it["etat"].get("eau", "sure") if reste > 0 else "sure"
	if reste >= int(Items.TYPES[plein]["q"]):
		return false
	it["type"] = plein
	it["etat"] = {"q": int(Items.TYPES[plein]["q"]), "eau": source if source != "sure" else avant}
	return true


# --- Portes ---

## Ouvrir ou fermer une porte. Une porte barricadée ne s'ouvre plus : il faut retirer les planches.
func toggle_door(peer: int, door_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not doors.has(door_id) or not Net.states.has(peer):
		return
	var d: Dictionary = doors[door_id]
	var pos := _door_pos(door_id)
	if (Net.states[peer]["pos"] as Vector3).distance_to(pos) > USE_RANGE + 0.6 or float(d["hp"]) <= 0.0:
		return
	if int(d["planches"]) > 0 and not d["open"]:
		Net.notify(peer, "Elle est barricadée.")
		return
	set_door(door_id, not d["open"])
	noise(pos, 4.0)


func set_door(door_id: int, open: bool) -> void:
	if not doors.has(door_id) or doors[door_id]["open"] == open:
		return
	doors[door_id]["open"] = open
	Net.broadcast_door(door_id, doors[door_id])


## Un zombie cogne contre une porte fermée. Renvoie vrai quand elle cède.
func bash_door(door_id: int, damage: float) -> bool:
	if not doors.has(door_id):
		return true
	var d: Dictionary = doors[door_id]
	if d["open"] or float(d["hp"]) <= 0.0:
		return true
	noise(_door_pos(door_id), 14.0)
	if int(d["planches"]) > 0:
		d["planches"] = int(d["planches"]) - (1 if rng.randf() < damage / 60.0 else 0)
		Net.broadcast_door(door_id, d)
		return false
	d["hp"] = float(d["hp"]) - damage
	if float(d["hp"]) <= 0.0:
		d["open"] = true
		Net.broadcast_door(door_id, d)
		return true
	Net.broadcast_door(door_id, d)
	return false


func _door_pos(door_id: int) -> Vector3:
	for d: Dictionary in Layout.doors():
		if int(d["id"]) == door_id:
			return d["pos"]
	return Vector3.ZERO


## La porte fermée qui barre le passage entre deux points proches, ou -1.
func door_between(a: Vector3, b: Vector3) -> int:
	for d: Dictionary in Layout.doors():
		var id := int(d["id"])
		if not doors.has(id) or doors[id]["open"] or float(doors[id]["hp"]) <= 0.0:
			continue
		var p: Vector3 = d["pos"]
		if absf(a.x - p.x) < 1.0 and absf(b.x - p.x) < 1.2 and (a.z - p.z) * (b.z - p.z) <= 0.2 and absf(a.z - p.z) < 1.6:
			return id
	return -1


# --- Bruit ---

## Un bruit se produit : tous les zombies à portée l'entendent. La pluie couvre les sons.
func noise(pos: Vector3, rayon: float) -> void:
	if meteo == "pluie":
		rayon *= 0.7
	if Net.world != null:
		for z in Net.world.actor_nodes("zombie"):
			z.hear(pos, rayon)
	pop.hear(pos, rayon)
	if rayon >= 8.0:
		for peer in Net.players:
			var pdata := _data_of(peer)
			if not pdata.is_empty() and pdata["dort"] and Net.states.has(peer) \
					and (Net.states[peer]["pos"] as Vector3).distance_to(pos) < rayon * 1.5:
				wake(peer, "Un bruit te réveille.")


## Distance à laquelle on entend un joueur se déplacer, selon son allure et ses traits.
func move_noise(peer: int) -> float:
	if not Net.states.has(peer):
		return 0.0
	var state: Dictionary = Net.states[peer]
	var speed: float = state["speed"]
	var accroupi: bool = state.get("crouch", false)
	var r := 0.0
	if speed > 4.5:
		r = 12.0
	elif speed > 2.6:
		r = 7.0
	elif speed > 0.8:
		r = 1.2 if accroupi else 3.5
	var pdata := _data_of(peer)
	if not pdata.is_empty():
		r *= Traits.factor(pdata["profil"], "bruit")
	if meteo == "pluie":
		r *= 0.7
	return r * Forest.noise_factor(state["pos"])


## La cueillette : pose près des joueurs ce que la forêt donne, retire ce dont ils s'éloignent,
## et note ce qui a été pris pour que cela repousse (les règles sont dans sim/forest.gd).
func _forage(joueurs: Array) -> void:
	var passe: Dictionary = foret.step(time, joueurs, items)
	for id: int in passe["retirer"]:
		if items.has(id):
			items.erase(id)
			Net.broadcast_item_removed(id)
	for s: Dictionary in passe["poser"]:
		var type: String = s["type"]
		var sol: Vector3 = s["pos"]
		_add_world_item(next_id, type, sol + Vector3(0, float((Items.TYPES[type]["taille"] as Vector3).y) / 2.0, 0), Items.new_state(type, time))
		foret.placed(int(s["id"]), next_id)
		next_id += 1


func _line_clear(a: Vector3, b: Vector3) -> bool:
	return Net.world.line_clear(a, b)


# --- Combat ---

func attack(peer: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or Net.world == null:
		return
	var weapon: Dictionary = Items.arme(Net.players[peer]["weapon"])
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last_attack.get(peer, -10.0)) < float(weapon["delai"]) * 0.85:
		return
	_last_attack[peer] = now
	Net.broadcast_player_event(peer, "attaque")

	var state: Dictionary = Net.states[peer]
	var feet: Vector3 = state["pos"]
	var yaw: float = state["yaw"]
	var eye := feet + Vector3(0, 1.6, 0)
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	noise(feet, ATTACK_NOISE * Traits.factor(pdata["profil"], "bruit"))
	var touche := false
	for zombie in Net.world.actor_nodes("zombie"):
		if zombie.is_dead():
			continue
		if not _in_reach(feet, forward, eye, zombie.global_position, float(weapon["portee"])):
			continue
		zombie.hurt(float(weapon["degats"]) / Traits.factor(pdata["profil"], "combat"), feet, float(weapon["recul"]), peer)
		touche = true
	if touche:
		_wear_weapon(peer, pdata)
		return
	# Personne debout devant : le coup peut achever un mort avant qu'il se relève.
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		if a["kind"] == "civil" and a["mode"] == "dead" and _in_reach(feet, forward, eye, a["pos"], float(weapon["portee"])):
			_wear_weapon(peer, pdata)
			if pop.hurt_corpse(int(id), float(weapon["degats"])):
				break


## L'arme tenue s'use à chaque coup qui porte, et finit par casser.
func _wear_weapon(peer: int, pdata: Dictionary) -> void:
	var inv: Array = pdata["items"]
	for it: Dictionary in inv:
		if it["slot"] != "main" or not Items.is_weapon(it["type"]):
			continue
		if not it.has("etat"):
			it["etat"] = {}
		if Items.wear(it["type"], it["etat"]):
			var reste: String = Items.TYPES[it["type"]].get("casse", "")
			Net.notify(peer, "%s casse dans tes mains." % Items.nom(it["type"]))
			inv.erase(it)
			if reste != "":
				_give(pdata, reste, Items.new_state(reste, time), peer)
			_changed(peer, pdata)
		return


func _in_reach(feet: Vector3, forward: Vector3, eye: Vector3, target: Vector3, portee: float) -> bool:
	var to := target - feet
	to.y = 0
	var dist := to.length()
	if dist > portee:
		return false
	if dist > 0.3 and forward.dot(to / dist) < 0.5:
		return false
	return Net.world.line_clear(eye, target + Vector3(0, 1.2, 0))


## Un zombie touche une cible : un joueur (identifiant positif) ou un habitant (négatif).
func zombie_hits(target: int, damage: float) -> void:
	if target < 0:
		pop.hurt_civil(-target - 1, damage)
		return
	var pdata := _alive(target)
	if pdata.is_empty():
		return
	var r: Dictionary = Body.zombie_hit(pdata["corps"], float(pdata["hp"]), damage, pdata["profil"], rng)
	pdata["hp"] = r["hp"]
	if pdata["dort"]:
		pdata["dort"] = false
	if r["mordu"]:
		Net.notify(target, "Il t'a mordu.")
	if float(pdata["hp"]) <= 0.0:
		_kill(target, pdata)
	else:
		_changed(target, pdata)


## Dégâts venus d'ailleurs (bombe, feu, coupure). "cause" sert à dire de quoi on est mort.
func damage_player(peer: int, amount: float, cause := "zombie") -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	pdata["hp"] = maxf(0.0, float(pdata["hp"]) - amount)
	pdata["corps"]["cause"] = cause
	pdata["dort"] = false
	if float(pdata["hp"]) <= 0.0:
		_kill(peer, pdata)
	else:
		_changed(peer, pdata)


## Le joueur meurt : ce qu'il portait tombe au sol, et son corps reste là. S'il a été tué par
## les morts ou par la maladie, il se relèvera.
func _kill(peer: int, pdata: Dictionary) -> void:
	pdata["hp"] = 0.0
	pdata["dort"] = false
	# Le sac tombe avec ce qu'il contient, la veste avec ce qu'elle a dans les poches ; ce qui
	# était dans les mains et dans les poches du pantalon s'éparpille autour.
	var inv: Array = pdata["items"]
	var a_terre := inv.filter(func(it: Dictionary) -> bool:
		return it["slot"] != "poche" or int(it.get("dans", Grid.PANTALON)) == Grid.PANTALON)
	for i in a_terre.size():
		var angle := TAU * float(i) / float(a_terre.size())
		_to_ground(peer, pdata, a_terre[i], Vector3(cos(angle), 0, sin(angle)) * 0.6)
	pdata["items"] = []
	var cause: String = pdata["corps"]["cause"]
	var nom: String = Net.players[peer]["name"]
	if Net.states.has(peer) and (cause in ["zombie", "infection"] or Body.stage(pdata["corps"]) >= 0):
		var corps := pop._new_actor("civil", Net.states[peer]["pos"])
		corps["nom"] = nom
		pop._die(corps, rng.randf_range(600.0, 1800.0))
	Net.send_death(peer, Body.death_text(cause))
	_changed(peer, pdata)
	Net.notify_all("%s est mort." % nom)
	save()


## Après la mort, on revient en nouveau survivant : au bout de la rue, les mains vides.
func respawn(peer: int) -> void:
	var pdata := _data_of(peer)
	if pdata.is_empty() or float(pdata["hp"]) > 0.0:
		return
	pdata["hp"] = float(MAX_HP)
	pdata["corps"] = Body.new_body()
	pdata["vies"] = int(pdata["vies"]) + 1
	_changed(peer, pdata)
	Net.send_respawn(peer, Layout.newcomer_spawn(int(pdata["vies"]) + peer))


func zombie_killed(_by_peer: int) -> void:
	save()


# --- Ce que la population vient de vivre ---

func _drain_events() -> void:
	if pop.events.is_empty():
		return
	var evs := pop.events
	pop.events = []
	for ev: Dictionary in evs:
		var id := int(ev["id"])
		match ev["type"]:
			"cri":
				if pop.actors.has(id):
					noise(pop.actors[id]["pos"], 25.0)
				Net.broadcast_actor_event(id, "cri")
			"toux":
				if pop.actors.has(id):
					noise(pop.actors[id]["pos"], 8.0)
				Net.broadcast_actor_event(id, "toux")
			"pille":
				_loot_building(int(ev["building"]))
			"evacue", "disparait":
				Net.broadcast_actor_event(id, "parti")
			"meurt", "releve", "blesse", "acheve", "malade":
				Net.broadcast_actor_event(id, ev["type"])
			"aboie":
				if pop.actors.has(id):
					noise(pop.actors[id]["pos"], 22.0)
				Net.broadcast_actor_event(id, "aboie")
			"miaule", "reclame":
				if pop.actors.has(id):
					noise(pop.actors[id]["pos"], 6.0)
				Net.broadcast_actor_event(id, ev["type"])
			"grogne":
				Net.broadcast_actor_event(id, "grogne")
			"animal_parti":
				Net.broadcast_actor_event(id, "parti")
				for peer in Net.players:
					if Net.players[peer]["name"] == ev["maitre"]:
						Net.notify(peer, "Ton animal, affamé, est parti.")


## Un habitant emporte un objet d'un bâtiment : ce qui est pris est perdu.
func _loot_building(building_id: int) -> void:
	var b := Layout.building(building_id)
	if b.is_empty():
		return
	var dedans := []
	for id in items:
		if Layout.inside(b, items[id]["pos"]):
			dedans.append(id)
	if dedans.is_empty():
		return
	var pris: int = dedans[rng.randi() % dedans.size()]
	items.erase(pris)
	Net.broadcast_item_removed(pris)


# --- Bombardement ---

func _bombing(dt: float) -> void:
	_strike_dans -= dt
	if _strike_dans > 0.0:
		return
	_strike_dans = rng.randf_range(90.0, 260.0)
	# Les bombes visent les lieux habités : les villes d'abord, le lotissement moins souvent.
	# Logements, commerces, école, mairie, entrepôts : tout y passe, sauf les bâtiments du remède.
	var cibles := []
	for b: Dictionary in Layout.buildings():
		if not ruins.has(int(b["id"])) and int(b["id"]) != Layout.PLAYER_HOME and not Layout.BATIMENTS_CLES.has(b["kind"]):
			cibles.append(b)
	if not cibles.is_empty() and rng.randf() < 0.8:
		var b: Dictionary = cibles[rng.randi() % cibles.size()]
		strike(b["c"], int(b["id"]))
	else:
		var zone: Dictionary = Layout.ZONES[rng.randi() % Layout.ZONES.size()]
		strike(Vector3(float(zone["cx"]) + rng.randf_range(-50.0, 50.0), 0.0, rng.randf_range(-5.0, 5.0)), -1)


## Une bombe tombe. Tout ce qui est dans le bâtiment visé y reste ; autour, le souffle blesse.
func strike(pos: Vector3, building_id: int) -> void:
	Net.broadcast_world_event("explosion", pos, {"building": building_id})
	noise(pos, 120.0)
	pop.scare(pos, 150.0)
	var b := Layout.building(building_id)
	if not b.is_empty():
		ruins[building_id] = true
		if doors.has(building_id):
			doors[building_id]["hp"] = 0.0
			doors[building_id]["open"] = true
			Net.broadcast_door(building_id, doors[building_id])
		for id in items.keys():
			if Layout.inside(b, items[id]["pos"]) and rng.randf() < 0.7:
				items.erase(id)
				Net.broadcast_item_removed(id)
		Net.broadcast_ruins(ruins)
	for peer in Net.players.keys():
		if not Net.states.has(peer):
			continue
		var p: Vector3 = Net.states[peer]["pos"]
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if not b.is_empty() and Layout.inside(b, p, 0.5):
			damage_player(peer, 200.0, "bombe")
		elif d < 14.0:
			damage_player(peer, lerpf(90.0, 5.0, d / 14.0), "bombe")
	for id in pop.actors.keys():
		var a: Dictionary = pop.actors[id]
		if a["mode"] == "dead":
			continue
		var ap: Vector3 = a["pos"]
		if (not b.is_empty() and Layout.inside(b, ap, 0.5)) or Vector2(ap.x - pos.x, ap.z - pos.z).length() < 9.0:
			a["mode"] = "dead"
			a["hp"] = 0.0
			a["leve"] = 0.0
			if a["kind"] == "civil":
				a["sante"] = "mort"
			a["pourrit"] = Population.CORPSE_DAYS * Clock.DAY
			Net.broadcast_actor_event(int(id), "meurt")
	save()


# --- Fabrication ---

## Le joueur a posé des objets sur l'établi et fait un geste. Si cela forme une recette et que
## les conditions sont réunies, on fabrique. L'hôte ne dit jamais ce qu'il aurait fallu faire.
func craft(peer: int, uids: Array, geste: String) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer):
		return
	var inv: Array = pdata["items"]
	var its := []
	var types := []
	for uid in uids:
		var it := _find(inv, int(uid))
		if it.is_empty() or its.has(it):
			return
		its.append(it)
		types.append(it["type"])
	var rid := Recipes.find(types, geste, Items)
	if rid == "":
		Net.send_craft(peer, false, "")
		return
	var r: Dictionary = Recipes.RECIPES[rid]
	var pos: Vector3 = Net.states[peer]["pos"]
	var door_id := -1
	match r.get("pres", ""):
		"feu":
			if not _near_fire(pos):
				Net.notify(peer, "Sans feu, ça ne donnera rien.")
				return
		"abri":
			if meteo == "pluie" and Layout.building_at(pos).is_empty():
				Net.notify(peer, "Sous cette pluie, rien ne prend.")
				return
		"porte":
			door_id = _closed_door_near(pos)
			if door_id < 0 or int(doors[door_id]["planches"]) >= 3:
				Net.notify(peer, "Il faut une porte fermée, juste là.")
				return
		"courant":
			if not _generator_runs(pos):
				Net.notify(peer, "La machine ne s'allume pas : pas de courant.")
				return
	# Assez de matière ?
	var consomme: Dictionary = r["consomme"]
	for type: String in consomme:
		var it: Dictionary = its[types.find(type)]
		if Items.TYPES[type].has("q") and Items.quantity(type, it["etat"]) < int(consomme[type]):
			Net.notify(peer, "Il n'y en a pas assez.")
			return
	# On consomme.
	var restants := its.duplicate()
	for type: String in consomme:
		if Items.TYPES[type].has("q"):
			var it: Dictionary = restants[_index_type(restants, type)]
			restants.erase(it)
			for n in int(consomme[type]):
				_consume(inv, it)
		else:
			# Ce qui ne se compte pas en unités part en autant d'exemplaires qu'il en faut
			# (deux planches pour un feu) : Recipes.find a vérifié qu'ils sont sur l'établi.
			for n in int(consomme[type]):
				var it: Dictionary = restants[_index_type(restants, type)]
				restants.erase(it)
				inv.erase(it)
	for type: String in r.get("garde", []):
		restants.remove_at(_index_type(restants, type))
	for usage: String in r.get("outil", []):
		for it: Dictionary in restants:
			if Items.has_tool(it["type"], usage):
				restants.erase(it)
				if Items.TYPES[it["type"]].has("q"):
					_consume(inv, it)
				break
	# On obtient.
	match r.get("special", ""):
		"bouillir":
			var pot: Dictionary = its[types.find("casserole_eau")]
			pot["etat"]["eau"] = "sure"
		"barricade":
			doors[door_id]["planches"] = int(doors[door_id]["planches"]) + 1
			Net.broadcast_door(door_id, doors[door_id])
		"piles":
			its[types.find("lampe")]["etat"]["pile"] = 1.0
	for type: String in r.get("donne", []):
		var etat := Items.new_state(type, time)
		if type == "riz_cuit" or type == "viande_cuite":
			etat["q"] = int(round(Items.quantity(type, etat) * Traits.factor(pdata["profil"], "cuisine")))
		if etat.has("usure"):
			# Une arme faite main tient plus ou moins bien selon l'adresse de celui qui l'a faite.
			etat["qualite"] = clampf(1.0 + Traits.bonus(pdata["profil"], "qualite") + rng.randf_range(-0.1, 0.1), 0.5, 1.5)
		_give(pdata, type, etat, peer)
	if r.has("pose"):
		var yaw: float = Net.states[peer]["yaw"]
		_add_world_item(next_id, r["pose"], _ground_spot(peer, r["pose"], Vector3(-sin(yaw), 0, -cos(yaw)) * 1.1), Items.new_state(r["pose"], time))
		next_id += 1
	if r.has("risque") and rng.randf() < float(r["risque"]) * Traits.factor(pdata["profil"], "coupure"):
		pdata["hp"] = Body.cut(pdata["corps"], float(pdata["hp"]), pdata["profil"])
		Net.notify(peer, "La lame a ripé : tu t'es entaillé la main.")
	if r.has("bruit"):
		noise(pos, float(r["bruit"]) * Traits.factor(pdata["profil"], "bruit"))
	Net.send_craft(peer, true, rid)
	if float(pdata["hp"]) <= 0.0:
		_kill(peer, pdata)
	else:
		_changed(peer, pdata)


func _index_type(its: Array, type: String) -> int:
	for i in its.size():
		if its[i]["type"] == type:
			return i
	return -1


func _closed_door_near(pos: Vector3) -> int:
	for d: Dictionary in Layout.doors():
		var id := int(d["id"])
		if doors.has(id) and not doors[id]["open"] and float(doors[id]["hp"]) > 0.0 \
				and (d["pos"] as Vector3).distance_to(pos) < USE_RANGE:
			return id
	return -1


# --- Ce qui est installé par terre : feux, collecteurs, alarmes ---

func _update_placed(dt: float) -> void:
	var minutes := dt / 60.0
	for id in items.keys():
		var def: Dictionary = items[id]
		match def["type"]:
			"feu":
				var dehors := Layout.building_at(def["pos"]).is_empty()
				def["etat"]["q"] = float(def["etat"].get("q", 0)) - minutes * (4.0 if dehors and meteo == "pluie" else 1.0)
				if float(def["etat"]["q"]) <= 0.0:
					items.erase(id)
					Net.broadcast_item_removed(id)
			"collecteur":
				if meteo == "pluie" and Layout.building_at(def["pos"]).is_empty():
					def["etat"]["q"] = minf(8.0, float(def["etat"].get("q", 0)) + minutes * 0.05)


## Une alarme de fortune tinte quand un mort bute dedans.
func _alarms() -> void:
	# Le générateur qui tourne s'entend de loin, tout le temps qu'il tourne.
	if float(flags.get("generateur", 0.0)) > time:
		_gen_noise -= 0.5
		if _gen_noise <= 0.0:
			_gen_noise = 6.0
			var station := Layout.nearest_building("station", Vector3(170, 0, 0))
			if not station.is_empty():
				noise(station["c"], 45.0)
	for id in items:
		var def: Dictionary = items[id]
		if def["type"] != "alarme" or float(def["etat"].get("muet", 0.0)) > time:
			continue
		if not pop.nearest("zombie", def["pos"], 1.1).is_empty():
			def["etat"]["muet"] = time + 300.0
			noise(def["pos"], 18.0)
			Net.broadcast_world_event("tinte", def["pos"], {})


## Se servir d'un objet installé : remplir une bouteille au collecteur, nourrir le feu.
func use_placed(peer: int, item_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not items.has(item_id) or not Net.states.has(peer):
		return
	var def: Dictionary = items[item_id]
	if (Net.states[peer]["pos"] as Vector3).distance_to(def["pos"]) > PICKUP_RANGE:
		return
	var inv: Array = pdata["items"]
	match def["type"]:
		"collecteur":
			if float(def["etat"].get("q", 0)) < 1.0:
				Net.notify(peer, "Le seau est à sec.")
				return
			for it: Dictionary in inv:
				if it["type"] in ["bouteille", "casserole", "eau", "casserole_eau"] and _fill(it, "pluie"):
					def["etat"]["q"] = maxf(0.0, float(def["etat"]["q"]) - 4.0)
					_changed(peer, pdata)
					return
			Body.drink(pdata["corps"], 22.0, "pluie", 0.03, pdata["profil"], rng)
			def["etat"]["q"] = float(def["etat"]["q"]) - 1.0
			_changed(peer, pdata)
		"feu":
			for type: String in ["planche", "baton", "livre"]:
				var it := _find_type(inv, type)
				if not it.is_empty() and it["slot"] != "porte":
					inv.erase(it)
					def["etat"]["q"] = float(def["etat"].get("q", 0)) + (150.0 if type == "planche" else 60.0)
					_changed(peer, pdata)
					return
			Net.notify(peer, "Rien à y mettre.")


# --- La station des eaux : le générateur, la cuve, la fin ---

func _generator_runs(pos: Vector3) -> bool:
	var b := Layout.building_at(pos)
	return not b.is_empty() and b["kind"] == "station" and float(flags.get("generateur", 0.0)) > time


## Se servir d'un meuble particulier : "generateur" (y verser de l'essence), "cuve" (y verser le remède).
func use_furniture(peer: int, type: String) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or not _near_furniture(Net.states[peer]["pos"], type):
		return
	var inv: Array = pdata["items"]
	var pos: Vector3 = Net.states[peer]["pos"]
	match type:
		"generateur":
			var bidon := _find_type(inv, "essence")
			if bidon.is_empty():
				Net.notify(peer, "Le réservoir est vide." if float(flags.get("generateur", 0.0)) <= time else "Le générateur tourne.")
				return
			_consume(inv, bidon)
			flags["generateur"] = maxf(time, float(flags.get("generateur", 0.0))) + 4.0 * Clock.HOUR
			noise(pos, 40.0)
			Net.notify_all("Un moteur démarre à la station des eaux.")
			_send_clock()
			_changed(peer, pdata)
		"cuve":
			var fiole := _find_type(inv, "remede")
			if fiole.is_empty():
				Net.notify(peer, "La cuve alimente tout le réseau d'eau de la vallée.")
				return
			inv.erase(fiole)
			_changed(peer, pdata)
			_win()


func _win() -> void:
	phase = "remede"
	flags["eau"] = true
	pop._phase = "remede"
	Net.notify_all("Le remède part dans le réseau. Plus personne ne se relèvera. Il reste à tenir, et à reconstruire.")
	Net.broadcast_world_event("fin", Vector3.ZERO, {})
	_send_clock()
	save()


# --- Les autres : parler à un habitant, s'occuper de son animal ---

func talk(peer: int, actor_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not pop.actors.has(actor_id) or not Net.states.has(peer):
		return
	var a: Dictionary = pop.actors[actor_id]
	if (a["pos"] as Vector3).distance_to(Net.states[peer]["pos"]) > 4.0:
		return
	if a["kind"] in ["chien", "chat"]:
		_pet(peer, pdata, a)
		return
	if a["kind"] != "civil" or a["mode"] == "dead":
		return
	var nom: String = a["nom"]
	var phrases: Array
	if a["sante"] == "malade":
		phrases = ["J'ai la tête qui tourne… laissez-moi.", "C'est rien, une mauvaise grippe.", "J'ai soif. J'ai tout le temps soif."]
	elif phase == "normal":
		phrases = ["Bonjour.", "Belle journée, non ?", "Vous avez goûté l'eau ce matin ? Elle a un drôle de goût.",
			"La voisine est clouée au lit depuis hier.", "L'épicerie ferme à sept heures.", "Ils parlent d'une grippe en ville."]
	elif a["mode"] == "flee":
		phrases = ["Courez !", "Ne restez pas là !", "Ils mordent ! Ils mordent !"]
	else:
		phrases = ["Rentrez chez vous et fermez tout.", "Mon frère a été mordu. Il s'est relevé.", "Ils disent que l'armée arrive. Je n'y crois pas.",
			"N'allez pas en ville. C'est pire.", "Ne buvez plus l'eau du robinet."]
	Net.notify(peer, "%s : « %s »" % [nom, phrases[rng.randi() % phrases.size()]])


## Caresser son animal le calme ; avec de quoi manger en main ou dans le sac, on le nourrit.
func _pet(peer: int, pdata: Dictionary, a: Dictionary) -> void:
	var inv: Array = pdata["items"]
	if float(a["faim"]) < 70.0:
		for type: String in ["croquettes", "viande", "viande_cuite", "conserve_ouverte", "pain"]:
			var it := _find_type(inv, type)
			if not it.is_empty():
				_consume(inv, it)
				pop.feed_pet(int(a["id"]), 45.0)
				Net.notify(peer, "%s mange." % a["nom"])
				_changed(peer, pdata)
				return
	pop.calm_pet(int(a["id"]))
	var etat := "a faim" if float(a["faim"]) < 30.0 else ("tremble" if float(a["peur"]) > 40.0 else "va bien")
	Net.notify(peer, "%s %s." % [a["nom"], etat])


## Dire à son animal de rester là, ou de suivre.
func pet_stay(peer: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var a := pop.pet_of(Net.players[peer]["name"])
	if a.is_empty():
		return
	a["etat"] = "suit" if a["etat"] == "reste" else "reste"
	Net.notify(peer, "%s : %s" % [a["nom"], "« Reste. »" if a["etat"] == "reste" else "« Viens. »"])
