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
const Wounds := preload("res://scripts/sim/wounds.gd")
const Traits := preload("res://scripts/traits.gd")
const Population := preload("res://scripts/sim/population.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Faune := preload("res://scripts/sim/faune.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Horde := preload("res://scripts/sim/horde.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Autonomie := preload("res://scripts/autonomie.gd")
const Habitants := preload("res://scripts/habitants.gd")
const Skills := preload("res://scripts/sim/skills.gd")
const Mood := preload("res://scripts/sim/mood.gd")
const Physique := preload("res://scripts/sim/physique.gd")
const Hygiene := preload("res://scripts/sim/hygiene.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")
const Firearms := preload("res://scripts/sim/firearms.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")
const Triches := preload("res://scripts/triches.gd")

const SAVE_VERSION := 5
const PICKUP_RANGE := 4.0
const USE_RANGE := 2.6           # distance pour se servir d'un meuble (lit, évier) ou d'une porte
const MAX_HP := 100
const AUTOSAVE_SECONDS := 10.0
const ATTACK_NOISE := 10.0       # distance à laquelle un coup s'entend
const BODY_STEP := 60.0          # le corps avance par minutes de jeu
const DOOR_HP := 60.0
const CLIMB_SECONDS := 2.2       # le temps d'enjamber une fenêtre
const SIEGE_DAMAGE := 18.0       # ce qu'un mort sans corps enfonce à chacun de ses assauts
const TAP_RISK := {"normal": 0.04, "annonce": 0.2, "bombardement": 0.2, "survie": 0.2, "remede": 0.0}
const METEOS := ["clair", "couvert", "couvert", "pluie", "brouillard"]

var save_file := "user://monde.sav"
var next_id := 0
var items: Dictionary = {}     # id d'objet -> {type, pos, etat} : objets posés dans le monde
var stores: Dictionary = {}    # numéro de meuble (Layout.store_key) -> ce qu'il contient (voir sim/containers.gd)
var fouilles: Dictionary = {}  # numéro de meuble -> vrai une fois fouillé de fond en comble
var cars: Dictionary = {}      # numéro de voiture -> vrai : sa vitre a été brisée, on y entre
var autos: Dictionary = {}     # numéro de voiture -> sa fiche (sim/vehicles.gd) : seulement celles auxquelles on a touché
var players: Dictionary = {}   # pseudo -> fiche (voir player_data)
var pop := Population.new()
var foret := Forest.new()      # la cueillette : ce qui a été pris, ce qui repousse
var habitants := Habitants.new(self)   # les survivants : ce qu'ils font chez eux et devant un joueur (scripts/habitants.gd)
var autonomie := Autonomie.new(self)   # courant par bâtiment, potager, pêche, collets… (scripts/autonomie.gd)
var doors: Dictionary = {}     # id de porte -> {open, hp, planches} (+ posees, clous, arrache : barricade en cours, sim/windows.gd)
var windows: Dictionary = {}   # id de fenêtre -> {etat, planches, eclats, rideau} : seulement celles qui ont changé
var meubles: Dictionary = {}   # numéro de meuble -> {pos, tenue, casse} : seulement ceux qu'on a poussés (voir sim/physique.gd)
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
		_keep_cold(BODY_STEP)
		autonomie.step(BODY_STEP)
		_update_locks()

	var vivants := []
	var bas := []
	var maitres := {}
	var calme := {}
	for peer in Net.players:
		if Net.states.has(peer) and not Net.players[peer]["dead"]:
			vivants.append(Net.states[peer]["pos"])
			bas.append(bool(Net.states[peer].get("crouch", false)) or _seats.has(peer))
			maitres[Net.players[peer]["name"]] = Net.states[peer]["pos"]
			var pd := _data_of(peer)
			if not pd.is_empty():
				calme[Net.players[peer]["name"]] = Traits.factor(pd["profil"], "peur_animal")
	pop.step(dt, time, phase, {"line_clear": _line_clear if Net.world != null else Callable(), "players": vivants, "bas": bas, "owners": maitres, "calme": calme, "ouvert": _building_open})
	habitants.step(dt)
	_slow += delta
	if _slow >= 0.5:
		_slow = 0.0
		_alarms()
		habitants.tick()
		_forage(vivants)
		_forget_corpses()
	_drain_events()
	_search_stores(delta)
	autonomie.tick(delta)
	_sirens(delta)
	_drive(delta)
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
			var vu_de := _data_of(peer)
			if not vu_de.is_empty():
				_show(peer, vu_de)    # la boiterie, la pile qui s'épuise : ça se voit aussi
	_autosave += delta
	if _autosave >= AUTOSAVE_SECONDS:
		save()


# --- Monde et sauvegarde ---

func new_world() -> void:
	graine = int(Time.get_unix_time_from_system()) if Net.options.get("graine", "") == "" else int(Net.options["graine"])
	rng.seed = graine
	next_id = 0
	items = {}
	stores = {}
	fouilles = {}
	cars = {}
	autos.clear()
	_sessions = {}
	players = {}
	doors = {}
	windows = {}
	meubles = {}
	ruins = {}
	flags = {"eau": true, "courant": true}
	meteo = "couvert"
	phase = "normal"
	normal_hours = float(Net.options.get("vie-normale", Timeline.NORMAL_HOURS))
	time = Clock.START
	var butin := Layout.initial_loot(graine)
	for def: Dictionary in butin["vue"]:
		def["etat"] = Items.new_state(def["type"], time)
		def["maison"] = true    # il était là avant nous : chez des vivants, le ramasser est un vol
		if def["type"] == "livre":
			def["etat"]["livre"] = def.get("livre", Recipes.random_book(rng))
			def.erase("livre")
		items[next_id] = def
		next_id += 1
	_fill_stores(butin["meubles"])
	_rare_loot()
	autonomie.ensure_fixtures(true)
	for d: Dictionary in Layout.doors():
		doors[int(d["id"])] = {"open": int(d["building"]) == Layout.PLAYER_HOME, "hp": DOOR_HP, "planches": 0}
	foret = Forest.new(time)
	pop = Population.new()
	pop.populate(graine, Timeline.times(normal_hours)["annonce"])
	pop.populate_wild(graine)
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
	if Net.options.has("sans-habitants") or Net.options.has("sans-faune"):
		pop.no_wild()
	phase = Timeline.phase_at(time, normal_hours)
	flags["triche"] = Net.options.has("triche")


## Charge la sauvegarde. Renvoie faux s'il n'y en a pas (ou si elle est illisible).
func load_world() -> bool:
	if not FileAccess.file_exists(save_file):
		return false
	var data: Variant = str_to_var(FileAccess.get_file_as_string(save_file))
	if typeof(data) == TYPE_DICTIONARY and int(data.get("version", 0)) == 3:
		_migrate_pockets(data)
	if typeof(data) == TYPE_DICTIONARY and int(data.get("version", 0)) == 4:
		_migrate_stores(data)
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != SAVE_VERSION:
		# On met le fichier de côté plutôt que de l'écraser.
		var path := ProjectSettings.globalize_path(save_file)
		DirAccess.rename_absolute(path, path + ".ancienne")
		push_warning("Sauvegarde d'une ancienne version, mise de côté : %s.ancienne" % path)
		return false
	next_id = data["next_id"]
	items = data["items"]
	stores = data["stores"]
	fouilles = data["fouilles"]
	cars = data.get("voitures", {})
	autos = data.get("autos", {})    # absent des sauvegardes d'avant les voitures qu'on conduit : toutes sont à leur place
	for key: int in autos:
		# Personne n'est resté au volant, aucun moteur n'a tourné pendant l'arrêt.
		autos[key].merge({"occ": {}, "marche": false, "v": 0.0}, true)
	_sessions = {}
	players = data["players"]
	doors = data["doors"]
	windows = data.get("fenetres", {})
	meubles = data.get("meubles", {})    # absent des sauvegardes d'avant les meubles qu'on pousse : tout est à sa place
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
	pop.graine = graine
	pop.rng.seed = graine + int(time) + 1
	pop._phase = phase
	if Net.options.has("sans-faune") or Net.options.has("sans-habitants"):
		pop.faune = false
	pop.after_load()
	foret = Forest.new(Clock.START)
	foret.load_data(data.get("foret", {}))
	autonomie.load_data(data.get("autonomie", {}))
	autonomie.ensure_fixtures()
	if not data.has("autos"):
		_rare_loot()    # une partie d'avant les serrures : les clés et les rares armes y sont rangées maintenant
	for pname: String in players:
		players[pname]["dort"] = false
		Body.repair(players[pname]["corps"])
		players[pname]["savoir"] = Skills.repair(players[pname].get("savoir", {}), players[pname]["profil"])
		players[pname].erase("lit")
	if Net.options.has("temps"):
		time_factor = float(Net.options["temps"])
	flags["triche"] = Net.options.has("triche")    # le mode test vaut pour ce lancement, pas pour la sauvegarde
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


## Sauvegarde d'avant les meubles qui s'ouvrent (version 4) : tout le butin y était posé à vue,
## il le reste ; les meubles sont vides, et l'on peut y ranger.
func _migrate_stores(data: Dictionary) -> void:
	data["stores"] = {}
	data["fouilles"] = {}
	data["version"] = 5


## Un joueur quitte la partie : on retient où il était, il y reviendra.
func player_left(peer: int) -> void:
	_sessions.erase(peer)
	# Ce qu'on retenait de lui pour un instant (dernier coup, dernier lancer…) ne sert plus.
	for memo: Dictionary in [_last_attack, _ouvrage, _trop_lourd, _lancers, _recharges, _heurts, autonomie._taches]:
		memo.erase(peer)
	for key: int in _pousses.keys():
		(_pousses[key] as Dictionary).erase(peer)
		if (_pousses[key] as Dictionary).is_empty():
			_pousses.erase(key)
	var pdata := _data_of(peer)
	if pdata.is_empty():
		_unseat(peer)
		return
	pdata["dort"] = false
	pdata.erase("lit")
	if Net.states.has(peer) and float(pdata["hp"]) > 0.0:
		pdata["pos"] = _standing_pos(peer)    # avant de le retirer de son siège : il reviendra à côté de sa portière
	_unseat(peer)
	save()


## Là où ce joueur se tient debout : où il est, ou, s'il est assis dans une voiture, à côté de
## sa portière. C'est la place qu'on retient pour lui : revenu dans la carrosserie, il y
## resterait pris.
func _standing_pos(peer: int) -> Vector3:
	var ici: Vector3 = Net.states[peer]["pos"]
	if not _seats.has(peer) or not autos.has(int(_seats[peer])):
		return ici
	var car: Dictionary = autos[int(_seats[peer])]
	var siege := Vehicles.seat_of(car, peer)
	return _exit_spot(car, siege) if siege >= 0 else ici


## Où l'on pose le pied en descendant de ce siège : du côté de sa portière ; si un mur la
## bloque, par l'autre.
func _exit_spot(car: Dictionary, siege: int) -> Vector3:
	var sortie := Vehicles.exit_pos(car, siege)
	if Net.world != null and not Net.world.line_clear((car["pos"] as Vector3) + Vector3(0, 0.6, 0), sortie + Vector3(0, 0.9, 0)):
		var autre := Vehicles.exit_pos(car, siege + (1 if siege % 2 == 0 else -1))
		if Net.world.line_clear((car["pos"] as Vector3) + Vector3(0, 0.6, 0), autre + Vector3(0, 0.9, 0)):
			sortie = autre
	return sortie


func save() -> void:
	_autosave = 0.0
	for peer in Net.players:
		var pd := _data_of(peer)
		if not pd.is_empty() and Net.states.has(peer) and float(pd["hp"]) > 0.0:
			pd["pos"] = _standing_pos(peer)
	var f := FileAccess.open(save_file, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % save_file)
		return
	f.store_string(_save_text({
		"version": SAVE_VERSION, "next_id": next_id, "items": _items_to_save(), "stores": stores, "fouilles": fouilles, "voitures": cars, "autos": autos, "players": players,
		"doors": doors, "fenetres": windows, "meubles": meubles, "ruins": ruins, "time": time, "phase": phase, "normal_hours": normal_hours,
		"meteo": meteo, "flags": flags, "graine": graine,
		"actors": pop.actors, "next_actor": pop.next_id, "foret": foret.save_data(),
		"autonomie": autonomie.save_data(),
	}))


const SAVE_STABLE := ["stores", "items"]   # ce qui pèse dans la sauvegarde et change rarement
var _save_cache: Dictionary = {}           # clé -> {tout: [empreinte, taille, texte], par: {sous-clé -> [empreinte, texte]}}

## Le texte de la sauvegarde : au caractère près celui de var_to_str(data). Le contenu des
## meubles et les objets posés en font les deux tiers et ne changent presque pas d'une
## sauvegarde à l'autre : seuls les meubles et les objets qui ont changé sont remis en texte
## (une empreinte se calcule bien plus vite qu'un texte).
func _save_text(data: Dictionary) -> String:
	# Les clés dans l'ordre où var_to_str les range : le fichier reste le même qu'avant.
	var cles := data.keys()
	cles.sort()
	var morceaux := PackedStringArray()
	for cle: String in cles:
		morceaux.append(var_to_str(cle) + ": " + (_stable_text(cle, data[cle]) if SAVE_STABLE.has(cle) else var_to_str(data[cle])))
	return "{\n" + ",\n".join(morceaux) + "\n}"


## Le texte d'un dictionnaire à clés entières dont peu d'entrées changent : celui de var_to_str.
## Rien n'a changé : le texte de la dernière fois. Sinon, entrée par entrée, seules celles qui
## ont changé sont remises en texte.
func _stable_text(nom: String, d: Dictionary) -> String:
	if d.is_empty():
		_save_cache.erase(nom)
		return var_to_str(d)
	var garde: Dictionary = _save_cache.get(nom, {})
	var tout: Array = garde.get("tout", [])
	var empreinte := d.hash()
	if not tout.is_empty() and tout[0] == empreinte and tout[1] == d.size():
		return tout[2]
	var cles := d.keys()
	for cle: Variant in cles:
		if typeof(cle) != TYPE_INT:
			return var_to_str(d)
	cles.sort()
	var avant: Dictionary = garde.get("par", {})
	var par := {}
	var morceaux := PackedStringArray()
	for cle: int in cles:
		var valeur: Variant = d[cle]
		var h := hash(valeur)
		var e: Array = avant.get(cle, [])
		if e.is_empty() or e[0] != h:
			e = [h, "%d: %s" % [cle, var_to_str(valeur)]]
		par[cle] = e
		morceaux.append(e[1])
	var texte := "{\n" + ",\n".join(morceaux) + "\n}"
	_save_cache[nom] = {"tout": [empreinte, d.size(), texte], "par": par}
	return texte


## Les objets posés, tels qu'on les sauvegarde. Un objet lancé qui vole encore n'est plus dans
## la main et pas encore posé : on l'écrit là où il en est, sinon quitter à cet instant le perd.
func _items_to_save() -> Dictionary:
	if _vols.is_empty():
		return items
	var out := items.duplicate()
	for n: int in _vols:
		var vol: Dictionary = _vols[n]
		var ou: Vector3 = vol["de"]
		if Net.world != null and Net.world.throw_pos(n) != Vector3.INF:
			var p: Vector3 = Net.world.throw_pos(n)
			ou = Vector3(p.x, maxf(p.y, 0.0), p.z)
		out[int(vol["uid"])] = {"type": vol["type"], "pos": ou, "etat": vol["etat"]}
	return out


# --- Le temps et le déroulé ---

func _send_clock() -> void:
	_clock_sync = 0.0
	Net.broadcast_clock(time, phase, meteo, Clock.SCALE * _accel * time_factor, flags)


func _enter_phase(p: String) -> void:
	phase = p
	match p:
		"annonce":
			_lock_shops()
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
			"argent": int(metier["argent"]), "dort": false, "vies": 0, "pos": null,
			"savoir": Skills.new_skills(p)}
		players[pname] = pdata
		# La veste d'abord : ses poches servent à ranger le reste.
		var a_donner: Array = ["veste"]
		if Traits.has(p, "myopie"):
			a_donner.append("lunettes")
		a_donner.append_array(metier["objets"])
		if (p["traits"] as Array).has("fumeur") and Items.TYPES.has("cigarettes"):
			a_donner.append("cigarettes")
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


## Type de l'arme avec laquelle le joueur frappe (main droite d'abord, sinon main gauche : voir
## Grid.striking) ; à défaut la lampe ou la torche qu'il tient ; sinon "". Ce qu'on porte
## seulement à la main (un sac, une casserole) ne frappe pas : on cogne du poing.
func weapon_of(pdata: Dictionary) -> String:
	var arme := Grid.striking(pdata["items"])
	if arme.is_empty():
		arme = Grid.held_light(pdata["items"])
	return arme["type"] if not arme.is_empty() else ""


## Ce que les autres voient de ce joueur : mains, sac, lampe (Grid.appearance), s'il boite, et le
## meuble qu'il fouille (-1 : aucun).
func look_of(peer: int, pdata: Dictionary) -> Dictionary:
	var vu := Grid.appearance(pdata["items"], light_on(peer))
	vu["boite"] = snappedf(float(Wounds.apply({}, pdata["corps"]).get("boite", 0.0)), 0.25) if float(pdata["hp"]) > 0.0 else 0.0
	vu["fouille"] = int(_sessions[peer]["key"]) if _sessions.has(peer) else -1
	if _seats.has(peer):
		vu["voiture"] = int(_seats[peer])    # assis dans cette voiture
	return vu


## Annonce à tous ce qu'on voit d'un joueur, s'il a changé.
func _show(peer: int, pdata: Dictionary) -> void:
	if not Net.players.has(peer):
		return
	var info: Dictionary = Net.players[peer]
	var vu := look_of(peer, pdata)
	if info.get("vu", {}) != vu:
		info["vu"] = vu
		Net.broadcast_players()


## Échanger ce que tiennent les deux mains (une touche, ou glisser une main sur l'autre).
func swap_hands(peer: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	if Grid.swap_hands(pdata["items"]):
		_changed(peer, pdata)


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


## Vrai si ce joueur, dans l'état où il est (mort, endormi, assis dans une voiture), ne peut
## pas demander cela (Net.allowed). Appelé par Net avant chaque demande.
func refuses(peer: int, methode: String) -> bool:
	var pdata := _data_of(peer)
	if pdata.is_empty():
		return false    # inconnu : chaque fonction le refuse déjà d'elle-même
	var non := not Net.allowed(methode, float(pdata["hp"]) <= 0.0, bool(pdata.get("dort", false)), _seats.has(peer))
	if non and methode == "craft":
		Net.send_craft(peer, false, "")    # son établi attend une réponse avant d'accepter un autre geste
	return non


## Vrai si la main de ce joueur peut aller jusqu'à ce point : ni mur, ni porte close, ni vitre
## entière entre ses yeux et lui, tout droit ou en passant le bras par-dessus (un appui de
## fenêtre ouverte, un muret). Un meuble, un objet posé ne font pas écran (ce qu'on prend est
## dessus, dedans ou derrière). Sans monde (tests des règles), rien ne fait écran.
func _reaches(peer: int, cible: Vector3) -> bool:
	if Net.world == null or not Net.states.has(peer):
		return true
	var state: Dictionary = Net.states[peer]
	var oeil: Vector3 = (state["pos"] as Vector3) + Vector3(0, 1.0 if state.get("crouch", false) else 1.5, 0)
	if _hand_free(oeil, cible):
		return true
	var dessus := Vector3(cible.x, minf(oeil.y, cible.y + 1.1), cible.z)
	return dessus.y > cible.y + 0.3 and _hand_free(oeil, dessus) and _hand_free(dessus, cible)


## Vrai si rien de bâti ne coupe ce trajet de la main (voir _reaches).
func _hand_free(de: Vector3, vers: Vector3) -> bool:
	var query := PhysicsRayQueryParameters3D.create(de, vers, 1 | 32)    # le décor et les vitres (world.gd)
	var espace: PhysicsDirectSpaceState3D = Net.world.get_world_3d().direct_space_state
	var vus: Array[RID] = []
	for i in 8:
		query.exclude = vus
		var hit := espace.intersect_ray(query)
		if hit.is_empty() or (hit["position"] as Vector3).distance_to(vers) < 0.2:
			return true    # rien, ou seulement ce sur quoi la chose repose
		var c: Object = hit["collider"]
		# Seul ce qui est bâti arrête la main : un mur, une porte, une vitre. Un meuble, un objet
		# posé, un objet qui tombe encore (habillage), quelqu'un : on passe le bras à côté.
		if c is StaticBody3D and not (c.has_meta("furniture") or c.has_meta("item_id")):
			return false
		vus.append(hit["rid"])
	return false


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
	var vu := look_of(peer, pdata)
	if info["weapon"] != weapon or info["dead"] != dead or info.get("vu", {}) != vu:
		info["weapon"] = weapon
		info["dead"] = dead
		info["vu"] = vu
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
	# Ce que la pratique a appris au corps : le souffle, l'économie du geste quand on frappe.
	Skills.apply(effets, _skills(pdata), _weapon_skill(pdata))
	# Ce qu'on porte pèse sur les jambes et sur le souffle.
	Body.apply_burden(effets, Body.burden(Grid.felt_weight(pdata["items"]), pdata["profil"], float(effets.get("portage", 1.0)) * Skills.factor(_skills(pdata), "force", "portage")))
	effets["sac"] = Grid.has_backpack(pdata["items"])
	Net.send_status(peer, pdata["items"], {
		"hp": int(ceil(float(pdata["hp"]))), "corps": pdata["corps"], "argent": int(pdata["argent"]),
		"profil": pdata["profil"], "dort": pdata["dort"], "vies": int(pdata["vies"]),
		"effets": effets,
		"precis": _precise(pdata), "isolation": _insulation(pdata),
		"proches": _patients_near(peer),
		"savoir": _skills(pdata), "lit": str(pdata.get("lit", "")),
		"triche": pdata.get("triche", {}) if bool(flags.get("triche", false)) else {},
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
		_hazards(peer, pdata)
		autonomie.breathe(peer, pdata, dt)   # les gaz d'un groupe électrogène qui tourne enfermé
		var ctx := _body_context(peer, pdata)
		Hygiene.tick(pdata["corps"], pdata["items"], dt, float(ctx["effort"]), Body.bleeding(pdata["corps"]))   # la sueur, le sang qu'on perd
		var r: Dictionary = Body.update(pdata["corps"], float(pdata["hp"]), dt, ctx)
		pdata["hp"] = r["hp"] if not cheat(peer, "invincible") else float(MAX_HP)
		for ev: String in r["events"]:
			_body_event(peer, pdata, ev)
		_mind(peer, pdata, dt)
		if float(pdata["hp"]) <= 0.0:
			_kill(peer, pdata)


## Le joueur allume ou éteint ce qu'il tient (lampe, torche).
func light(peer: int, on: bool) -> void:
	var pdata := _alive(peer)
	if not pdata.is_empty():
		pdata["lumiere"] = on
		_show(peer, pdata)


## Vrai si ce joueur tient une lumière allumée : dans le noir, elle se voit de loin.
func light_on(peer: int) -> bool:
	var pdata := _data_of(peer)
	if pdata.is_empty() or not pdata.get("lumiere", false):
		return false
	var it := Grid.held_light(pdata["items"])
	return not it.is_empty() and float(it["etat"].get("pile", 1.0)) > 0.0


## La pile se vide (huit heures de lumière), la torche se consume (une heure).
func _burn_light(peer: int, pdata: Dictionary, dt: float) -> void:
	if not pdata.get("lumiere", false):
		return
	var inv: Array = pdata["items"]
	for it: Dictionary in inv:
		if not Grid.MAINS.has(it["slot"]) or not Items.TYPES[it["type"]].has("lumiere"):
			continue
		var etat: Dictionary = it["etat"]
		if etat.has("pile"):
			if float(etat["pile"]) <= 0.0:
				return
			etat["pile"] = maxf(0.0, float(etat["pile"]) - dt / (8.0 * Clock.HOUR))
			if float(etat["pile"]) <= 0.0:
				Net.notify(peer, "La lampe faiblit, puis s'éteint : la pile est vide.")
				_send_status(peer)
				_show(peer, pdata)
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
		air = autonomie.indoor_air(int(b["id"]), air)   # courant, poêle qui brûle, ou rien
	else:
		air += Forest.wind_shelter(pos)   # sous les arbres, moins de vent ; la pluie, elle, passe
	var pluie := meteo == "pluie" and not dedans and rng.randf() > _rain_cover(pdata)
	# Marcher chargé demande plus d'effort : on a plus vite faim, soif et chaud.
	var charge := Body.burden(Grid.felt_weight(pdata["items"]), pdata["profil"], float(Wounds.apply({}, pdata["corps"])["portage"]) * Skills.factor(_skills(pdata), "force", "portage"))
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
		_:
			_wound_event(peer, ev)
	if pdata["dort"] and ev in ["toux", "vomit"]:
		wake(peer, "")


## "cuire" : on veut y cuisiner ; une cuisinière à gaz ne brûle que le temps d'une cuisson.
func _near_fire(pos: Vector3, cuire := false) -> bool:
	return _campfire_near(pos) or autonomie.heat_near(pos, cuire)   # un poêle qui brûle, une cuisinière qui marche


func _campfire_near(pos: Vector3) -> bool:
	for id in items:
		var def: Dictionary = items[id]
		if def["type"] == "feu" and (def["pos"] as Vector3).distance_to(pos) < 3.5:
			return true
	return false


## Vrai si un meuble de ce type est à portée de ce point, là où il est maintenant (il a pu être
## poussé, ou brisé). Avec "peer" : il faut en plus que la main de ce joueur l'atteigne, sans
## mur ni porte close entre eux (le lit de la chambre voisine ne compte pas).
func _near_furniture(pos: Vector3, type: String, peer := 0) -> bool:
	var b := Layout.building_at(pos)
	if b.is_empty():
		return false
	var plan := Layout.furniture(b)
	for i in plan.size():
		if plan[i]["type"] != type:
			continue
		var f: Dictionary = plan[i]
		var key := Layout.store_key(int(b["id"]), i)
		if meubles.has(key):
			f = Net.furniture_now(key)["f"]
			if f.get("casse", false):
				continue
		var fpos: Vector3 = f["pos"]
		if Vector2(fpos.x - pos.x, fpos.z - pos.z).length() >= USE_RANGE:
			continue
		if peer == 0 or _reaches(peer, fpos + Vector3(0, float((f["size"] as Vector3).y) / 2.0, 0)):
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
	if not _near_furniture(pos, "lit", peer):
		Net.notify(peer, "Il te faut un lit.")
		return
	if not pop.nearest("zombie", pos, 12.0).is_empty():
		Net.notify(peer, "Impossible de fermer l'œil : quelque chose rôde tout près.")
		return
	pdata["dort"] = true
	pdata.erase("lit")    # le livre lui tombe des mains : on ne lit pas en dormant, ni au réveil sans le rouvrir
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
	if player_pos.distance_to(item_pos) > PICKUP_RANGE or not _reaches(peer, item_pos + Vector3(0, 0.08, 0)):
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
	if type == "groupe" and etat.get("marche", false):
		# On ne l'emporte pas moteur tournant : il cale, et ce qu'il alimentait n'a plus de courant.
		etat["marche"] = false
		autonomie._survey()
	if foret.picked(item_id, time):
		_practice(peer, pdata, "cueillette", float(Skills.GAIN["cueillette"]))   # cueilli là où ça pousse
	items.erase(item_id)
	inv.append(entry)
	Grid.unpack(inv, item_id, contenu)
	if prix > 0:
		pdata["argent"] = int(pdata["argent"]) - prix
		Net.notify(peer, "%s : %d €. Il te reste %d €." % [Items.nom(type), prix, int(pdata["argent"])])
	Net.broadcast_item_removed(item_id)
	Net.broadcast_player_event(peer, "ramasse")
	if def.get("maison", false):
		habitants.theft_at(peer, Layout.building_at(item_pos))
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
		if not tenu.is_empty() and int(tenu["uid"]) != uid and Grid.MAINS.has(it["slot"]):
			# Glisser ce qu'on tient d'une main sur l'autre : elles échangent.
			Grid.swap_hands(inv)
			_changed(peer, pdata)
			return
		var refus_main := Grid.hand_error(inv, it["type"], slot, uid)
		if refus_main != "":
			Net.notify(peer, refus_main)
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
	if autonomie.use(peer, pdata, it):   # canne, collet, hache contre une souche, tuyau, savon…
		return
	var type: String = it["type"]
	var info: Dictionary = Items.TYPES[type]
	var etat: Dictionary = it["etat"]
	var body: Dictionary = pdata["corps"]
	var profil: Dictionary = pdata["profil"]
	if info.has("mange"):
		Net.broadcast_player_event(peer, "mange")
		var m: Dictionary = info["mange"]
		var avarie: bool = Items.is_spoiled(etat, time) or m.get("cru", false)
		var evs: Array = Body.eat(body, float(m["faim"]), float(m["eau"]), avarie, profil, rng)
		if m.has("toxique"):
			evs = Body.poison(body, float(m["toxique"]))
		if evs.has("intox"):
			Net.notify(peer, "Ça avait un goût bizarre.")
		_meal(peer, pdata, type, etat)
		_consume(inv, it)
	elif info.has("boit"):
		Net.broadcast_player_event(peer, "boit")
		var source: String = etat.get("eau", "sure")
		var evs: Array = Body.drink(body, float(info["boit"]), source, float(TAP_RISK[phase]), profil, rng)
		if etat.get("robinet", false) and source != "robinet":
			Body.drink(body, 0.0, "robinet", float(TAP_RISK[phase]), profil, rng)    # un mélange : le robinet y est encore
		if evs.has("intox"):
			Net.notify(peer, "Cette eau avait un goût de vase.")
		_consume(inv, it)
	elif info.has("soin"):
		# Sans dire où : le soin va à la blessure qui en a le plus besoin (voir care pour viser).
		var soin: Dictionary = Wounds.care_of(type, etat)
		var ou: String = Wounds.best_part(body, soin)
		if ou != "" or soin.get("action", "") == "avaler":
			care(peer, uid, ou, peer)
			return
		match info["soin"]:
			"bandage":
				if not Body.bandage(body, profil, float(info.get("force", 6.0))):
					Net.notify(peer, "Tu n'as rien à panser.")
					return
				_consume(inv, it)
			"desinfectant":
				if not Body.disinfect(body, profil):
					Net.notify(peer, "Aucune plaie nue à désinfecter.")
					return
				Net.notify(peer, "Ça brûle. La plaie est propre.")
				_consume(inv, it)
			"suture":
				Net.notify(peer, "Tu n'as rien à recoudre.")
				return
			"attelle":
				Net.notify(peer, "Tu n'as rien de cassé.")
				return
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
	elif type == "cigarettes":
		if not _smoke(peer, pdata):
			return
		_consume(inv, it)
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
			# Ni poche ni main libre : le contenant vidé tombe aux pieds, il ne s'évapore pas.
			var peer := _owner_of(inv)
			if peer != 0:
				_to_ground(peer, _data_of(peer), it, Vector3(0.4, 0, 0).rotated(Vector3.UP, rng.randf() * TAU))
			else:
				inv.erase(it)


## Le joueur (présent) à qui est cet inventaire, ou 0.
func _owner_of(inv: Array) -> int:
	for peer: int in Net.players:
		var pdata := _data_of(peer)
		if not pdata.is_empty() and is_same(pdata["items"], inv):
			return peer
	return 0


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


## Poser ce qu'on tient sur le meuble qu'on regarde (une table, un comptoir, un bureau…), au
## plus près de l'endroit visé. L'objet reste à vue : chacun peut le reprendre.
func put_on(peer: int, key: int, vise: Vector3) -> void:
	var pdata := _alive(peer)
	var m := Net.furniture_now(key)
	if pdata.is_empty() or m.is_empty() or not Net.states.has(peer) or pdata["dort"]:
		return
	var f: Dictionary = m["f"]
	var b: Dictionary = m["b"]
	var pos: Vector3 = Net.states[peer]["pos"]
	if not Containers.has_top(f) or ruins.has(int(b["id"])) or not Layout.inside(b, pos) or Containers.distance(f, pos) > Containers.PORTEE:
		return
	var inv: Array = pdata["items"]
	var it := Grid.held(inv, "main")
	if it.is_empty():
		it = Grid.held(inv, "main2")
	if it.is_empty():
		return
	var poses := []
	for id in items:
		if Containers.on_top(f, items[id]["pos"]):
			poses.append([Items.TYPES[items[id]["type"]]["taille"], items[id]["pos"]])
	var place := Containers.rest_on(f, vise, Items.TYPES[it["type"]]["taille"], poses)
	if place.has("refus"):
		Net.notify(peer, place["refus"])
		return
	var etat: Dictionary = it["etat"]
	var contenu := Grid.pack(inv, int(it["uid"]))
	if not contenu.is_empty():
		etat["contenu"] = contenu    # un sac posé garde ce qu'il a dans les poches
	inv.erase(it)
	_add_world_item(int(it["uid"]), it["type"], place["pos"], etat)
	noise(pos, 1.5 * Traits.factor(pdata["profil"], "bruit"))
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
	# Il tombe de la main : chacun le voit choir et rouler jusqu'à l'endroit que l'hôte vient de fixer.
	if Net.states.has(peer):
		Net.broadcast_world_event("lache", (Net.states[peer]["pos"] as Vector3) + Vector3(0, 1.1, 0), {"id": int(it["uid"])})


func _remove_world_item(item_id: int) -> void:
	if items.has(item_id):
		items.erase(item_id)
		Net.broadcast_item_removed(item_id)


func _add_world_item(item_id: int, type: String, pos: Vector3, etat := {}) -> void:
	items[item_id] = {"type": type, "pos": pos, "etat": etat}
	Net.broadcast_item_added(item_id, type, pos, etat)


## Endroit où poser un objet au sol, à côté d'un joueur.
func _ground_spot(peer: int, type: String, offset: Vector3) -> Vector3:
	var feet: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Layout.player_spawn(Net.spawn_rank(peer))
	var size: Vector3 = Items.TYPES[type]["taille"]
	if Net.world == null:
		return feet + offset + Vector3(0, size.y / 2.0, 0)
	var ou: Vector3 = Net.world.place_on_ground(feet, offset, size.y / 2.0)
	# Ce qu'on lâche ne traverse pas une vitre entière pour finir de l'autre côté du mur : s'il
	# tombait hors de portée de la main, il tombe aux pieds.
	if Net.states.has(peer) and not _reaches(peer, ou):
		ou = Net.world.place_on_ground(feet, Vector3.ZERO, size.y / 2.0)
	return ou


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
	if not _near_furniture(Net.states[peer]["pos"], "evier", peer):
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


## Se laver là où l'on est : à l'évier tant que l'eau coule, à une pompe, à la rivière, à défaut
## avec le fond d'une bouteille. Avec le savon qu'on a sur soi, sinon à l'eau seule.
func wash(peer: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or pdata["dort"]:
		return
	autonomie.wash(peer, pdata, _find_type(pdata["items"], "savon"))


## Vrai si ce joueur est devant un robinet qui coule encore.
func tap_runs(pos: Vector3) -> bool:
	var b := Layout.building_at(pos)
	return bool(flags["eau"]) and not b.is_empty() and not ruins.has(int(b["id"])) and _near_furniture(pos, "evier")


## Un corps a fini de pourrir : ce qu'il avait sur lui reste par terre, là où il était, que ce
## soit un joueur, un habitant ou un mort abattu. Un corps que personne n'a ouvert et dont
## aucun joueur n'est proche ne laisse rien (ce qu'il portait n'a jamais été tiré au sort).
func _corpse_gone(id: int, pos: Vector3, _joueur: bool, fiche: Dictionary = {}) -> void:
	var cle := Layout.CORPS + id
	if not stores.has(cle):
		if fiche.is_empty() or not _player_near(pos, Net.ACTOR_RANGE):
			return
		var contenu := {cle: Containers.corpse_loot(Containers.corpse_kind(str(Layout.building(int(fiche.get("home", -1))).get("kind", "")), false), rng)}
		_fill_stores(contenu)
	for peer: int in _sessions.keys():
		if int(_sessions[peer]["key"]) == cle:
			close_store(peer)
	var n := 0
	for e: Dictionary in stores[cle]:
		if not Items.TYPES.has(e["type"]):
			continue
		var size: Vector3 = Items.TYPES[e["type"]]["taille"]
		var ecart := Vector3(0.35 + 0.06 * float(n % 4), 0.0, 0.0).rotated(Vector3.UP, n * 1.3)
		var ou: Vector3 = Net.world.place_on_ground(pos, ecart, size.y / 2.0) if Net.world != null else pos + ecart + Vector3(0, size.y / 2.0, 0)
		_add_world_item(int(e["uid"]), e["type"], ou, e.get("etat", {}))
		n += 1
	stores.erase(cle)
	fouilles.erase(cle)


## Un meuble vient de céder sous les morts : ce qu'il contenait se répand par terre autour de
## lui. Rien n'y reste enfermé, puisqu'on ne peut plus l'ouvrir.
func _spill_store(key: int, pos: Vector3) -> void:
	if not stores.has(key) or (stores[key] as Array).is_empty():
		return
	var n := 0
	for e: Dictionary in stores[key]:
		if not Items.TYPES.has(e["type"]):
			continue
		var size: Vector3 = Items.TYPES[e["type"]]["taille"]
		var ecart := Vector3(0.45 + 0.08 * float(n % 5), 0.0, 0.0).rotated(Vector3.UP, n * 1.3)
		var sol := Vector3(pos.x, 0.0, pos.z)
		var ou: Vector3 = Net.world.place_on_ground(sol, ecart, size.y / 2.0) if Net.world != null else sol + ecart + Vector3(0, size.y / 2.0, 0)
		_add_world_item(int(e["uid"]), e["type"], ou, e.get("etat", {}))
		n += 1
	stores[key] = []
	fouilles.erase(key)


## Remplit un récipient. Une eau douteuse mélangée à une eau sûre reste douteuse.
func _fill(it: Dictionary, source: String) -> bool:
	var pleins := {"bouteille": "eau", "casserole": "casserole_eau", "eau": "eau", "casserole_eau": "casserole_eau",
		"jerrican": "jerrican_eau", "jerrican_eau": "jerrican_eau"}
	# Un plat tourné au fond de sa casserole : on le jette, on rince, et elle se remplit.
	if Items.TYPES[it["type"]].get("vide", "") == "casserole" and Items.TYPES[it["type"]].has("mange") and Items.is_spoiled(it["etat"], time):
		it["type"] = "casserole"
		it["etat"] = {}
	if not pleins.has(it["type"]):
		return false
	var plein: String = pleins[it["type"]]
	var reste := 0 if it["type"] != plein else Items.quantity(plein, it["etat"])
	var avant: String = it["etat"].get("eau", "sure") if reste > 0 else "sure"
	var robinet: bool = reste > 0 and it["etat"].get("robinet", false)
	if reste >= int(Items.TYPES[plein]["q"]):
		return false
	it["type"] = plein
	# La plus douteuse des deux eaux l'emporte : de l'eau de rivière complétée au robinet
	# reste de l'eau de rivière (et garde, sans le dire, ce que le robinet y a mis).
	it["etat"] = {"q": int(Items.TYPES[plein]["q"]), "eau": Provisions.mix_water(avant, source)}
	if Provisions.tap_in_mix(avant, source, robinet):
		it["etat"]["robinet"] = true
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
		habitants.knock(peer, door_id)
		return
	if not d["open"] and door_blocked(door_id) > 0.0:
		Net.notify(peer, "Un meuble la bloque.")
		return
	if Locks.locked(d):
		# De l'intérieur le verrou se tourne à la main ; du dehors, il faut la clé.
		if not _inside_door(peer, door_id) and not Locks.has_key(pdata["items"], door_id):
			Net.notify(peer, "Elle est fermée à clé.")
			noise(pos, Locks.BRUIT_POIGNEE)
			Net.broadcast_world_event("poignee", pos, {})
			habitants.knock(peer, door_id)    # quelqu'un vit peut-être derrière
			return
		Locks.turn(d, false)
	Net.broadcast_player_event(peer, "agit")
	set_door(door_id, not d["open"])
	noise(pos, 4.0)


func set_door(door_id: int, open: bool) -> void:
	if not doors.has(door_id) or doors[door_id]["open"] == open:
		return
	if open and door_blocked(door_id) > 0.0:
		return    # calée par un meuble : il faut d'abord le tirer de là
	doors[door_id]["open"] = open
	if open:
		_drop_leaning(door_id)
	Net.broadcast_door(door_id, doors[door_id])


## Un zombie cogne contre une porte fermée. Renvoie vrai quand elle cède.
func bash_door(door_id: int, damage: float) -> bool:
	if not doors.has(door_id):
		return true
	var d: Dictionary = doors[door_id]
	if d["open"] or float(d["hp"]) <= 0.0:
		return true
	noise(_door_pos(door_id), 14.0)
	# Un meuble poussé contre elle la retient : elle encaisse d'autant mieux qu'il est lourd.
	var cale := door_blocked(door_id)
	if cale > 0.0:
		damage *= Physique.door_hold(cale)
	if int(d["planches"]) > 0:
		if rng.randf() < damage / 60.0:
			Windows.knock_plank(d)
		Net.broadcast_door(door_id, d)
		return false
	d["hp"] = float(d["hp"]) - damage
	if float(d["hp"]) <= 0.0:
		d["open"] = true
		d.erase("verrou")
		_drop_leaning(door_id)
		_trip_alarm(door_id)
		Net.broadcast_door(door_id, d)
		return true
	Net.broadcast_door(door_id, d)
	return false


## Les planches seulement posées contre une porte tombent au sol dès qu'elle s'ouvre ou cède.
func _drop_leaning(door_id: int) -> void:
	var n := Windows.drop_leaning(doors[door_id])
	var pied := _door_pos(door_id)
	for i in n:
		_add_world_item(next_id, "planche", Layout._resting("planche", Vector3(pied.x + 0.25 * float(i) - 0.2, 0.0, pied.z)), {})
		next_id += 1
	if n > 0:
		noise(pied, 6.0)


func _door_pos(door_id: int) -> Vector3:
	for d: Dictionary in Layout.doors():
		if int(d["id"]) == door_id:
			return d["pos"]
	return Vector3.ZERO


var _portes_par_case: Dictionary = {}   # tranche de quatre mètres le long de la route -> portes du plan qui s'y trouvent

## La porte fermée qui barre le passage entre deux points proches, ou -1. Chaque mort en marche
## le demande à chaque image : on ne regarde que les portes de sa tranche de route.
func door_between(a: Vector3, b: Vector3) -> int:
	if _portes_par_case.is_empty():
		for d: Dictionary in Layout.doors():
			var c := int(floor((d["pos"] as Vector3).x / 4.0))
			if not _portes_par_case.has(c):
				_portes_par_case[c] = []
			_portes_par_case[c].append(d)
	for c in range(int(floor((a.x - 1.0) / 4.0)), int(floor((a.x + 1.0) / 4.0)) + 1):
		for d: Dictionary in _portes_par_case.get(c, []):
			var p: Vector3 = d["pos"]
			if absf(a.x - p.x) < 1.0 and absf(b.x - p.x) < 1.2 and (a.z - p.z) * (b.z - p.z) <= 0.2 and absf(a.z - p.z) < 1.6:
				var id := int(d["id"])
				if doors.has(id) and not doors[id]["open"] and float(doors[id]["hp"]) > 0.0:
					return id
	return -1


# --- Serrures (les règles sont dans sim/locks.gd) ---

var _presents: Dictionary = {}       # bâtiment -> habitants vivants qui y étaient au dernier passage
var _forces_portes: Dictionary = {}  # id de porte -> efforts déjà faits au pied-de-biche (rien n'en reste après une relance)
var _sirene := 0.0                   # secondes avant le prochain hurlement des alarmes


## Vrai si ce joueur se tient dans le bâtiment de cette porte.
func _inside_door(peer: int, door_id: int) -> bool:
	return Net.states.has(peer) and Layout.inside(Layout.building(door_id), Net.states[peer]["pos"])


func _player_near(pos: Vector3, rayon: float) -> bool:
	for peer in Net.players:
		if Net.states.has(peer) and not Net.players[peer]["dead"] and (Net.states[peer]["pos"] as Vector3).distance_to(pos) < rayon:
			return true
	return false


## Combien d'habitants vivants a chaque bâtiment, et combien sont chez eux : [vivants, dedans].
func _residents() -> Array:
	var vivants := {}
	var dedans := {}
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		var chez := int(a.get("home", -1))
		if a["kind"] != "civil" or a["mode"] == "dead" or chez < 0:
			continue
		vivants[chez] = int(vivants.get(chez, 0)) + 1
		if Layout.inside(Layout.building(chez), a["pos"]):
			dedans[chez] = int(dedans.get(chez, 0)) + 1
	return [vivants, dedans]


## Chaque minute de jeu : ceux qui vivent ou travaillent quelque part tournent leur clé, selon
## l'heure et ce qui se passe. Un lieu sans personne reste comme il est.
func _update_locks() -> void:
	var compte := _residents()
	var heure := Clock.hour(time)
	for b: Dictionary in Layout.buildings():
		var id := int(b["id"])
		if not doors.has(id) or ruins.has(id):
			continue
		if habitants.welcoming(id):
			continue    # ils viennent d'ouvrir à quelqu'un
		var n := int(compte[1].get(id, 0))
		var voulu := Locks.wanted(b, {"phase": phase, "heure": heure, "dedans": n, "vivants": int(compte[0].get(id, 0)),
			"partis": n == 0 and int(_presents.get(id, 0)) > 0, "graine": graine})
		_presents[id] = n
		# Ils ne tournent la clé qu'au moment où ils le décident, pas à chaque minute.
		if not _set_lock(id, Locks.decide(_serrures, id, voulu, n)):
			_serrures.erase(id)    # un joueur dans l'embrasure : ils y reviendront


var _serrures: Dictionary = {}    # numéro de lieu -> la dernière décision de ses gens (Locks.decide)

## Un habitant tourne sa clé (ou le verrou, de l'intérieur) pour passer.
func unlock_door(door_id: int) -> void:
	if doors.has(door_id) and Locks.locked(doors[door_id]):
		Locks.turn(doors[door_id], false)
		Net.broadcast_door(door_id, doors[door_id])
		_serrures.erase(door_id)    # il refermera derrière lui


## Un habitant ferme ou ouvre sa serrure. Il ne claque pas la porte au nez d'un joueur :
## renvoie faux s'il a dû remettre à plus tard.
func _set_lock(door_id: int, voulu: int) -> bool:
	if voulu == Locks.LAISSER or not doors.has(door_id):
		return true
	var d: Dictionary = doors[door_id]
	if float(d["hp"]) <= 0.0 or d.get("force", false) or bool(d.get("verrou", false)) == (voulu == Locks.VERROUILLER):
		return true
	if voulu == Locks.VERROUILLER:
		if d["open"]:
			if _player_near(_door_pos(door_id), 2.5):
				return false
			d["open"] = false
		Locks.turn(d, true)
	else:
		Locks.turn(d, false)
	Net.broadcast_door(door_id, d)
	return true


## À l'annonce, une partie des commerçants ferment boutique à clé.
func _lock_shops() -> void:
	var compte := _residents()
	for b: Dictionary in Layout.buildings():
		_set_lock(int(b["id"]), Locks.at_announcement(b, int(compte[0].get(int(b["id"]), 0)), graine))


## F devant une porte fermée : tourner le verrou (de l'intérieur) ou la clé (du dehors).
func lock_door(peer: int, door_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"] or not doors.has(door_id) or not Net.states.has(peer):
		return
	var d: Dictionary = doors[door_id]
	var pos := _door_pos(door_id)
	if (Net.states[peer]["pos"] as Vector3).distance_to(pos) > USE_RANGE + 0.6:
		return
	if not _inside_door(peer, door_id) and not Locks.has_key(pdata["items"], door_id):
		Net.notify(peer, "Il te faut la clé.")
		return
	var refus := Locks.turn(d, not d.get("verrou", false))
	if refus != "":
		Net.notify(peer, refus)
		return
	noise(pos, 2.0)
	Net.broadcast_world_event("serrure", pos, {})
	Net.broadcast_door(door_id, d)
	Net.notify(peer, "Tu fermes à clé." if d.get("verrou", false) else "Tu ouvres la serrure.")
	save()


## Forcer la serrure d'une porte fermée à clé, un levier en main : un effort à la fois, à la
## cadence de l'hôte. C'est long, et chaque effort s'entend de la rue.
func force_door(peer: int, door_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"] or not doors.has(door_id) or not Net.states.has(peer):
		return
	var d: Dictionary = doors[door_id]
	var pos := _door_pos(door_id)
	if (Net.states[peer]["pos"] as Vector3).distance_to(pos) > USE_RANGE + 0.6 or d["open"] or float(d["hp"]) <= 0.0:
		return
	var outil := _held_where(pdata["items"], func(type: String) -> bool: return Containers.levers(type))
	if outil.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(_ouvrage.get(peer, -9000)) < int(Containers.lever_delay(outil["type"], _nail_skill(pdata)) * 1000.0):
		return
	_ouvrage[peer] = now
	if not Locks.locked(d):
		Net.notify(peer, "Elle n'est pas fermée à clé.")
		return
	var r: Dictionary = Locks.force(int(_forces_portes.get(door_id, 0)))
	_forces_portes[door_id] = int(r["efforts"])
	noise(pos, Locks.BRUIT_FORCE * Traits.factor(pdata["profil"], "bruit"))
	Net.broadcast_world_event("force", pos, {"porte": door_id, "cede": r["cede"]})
	Mood.busy(pdata["corps"])
	if r["cede"]:
		_forces_portes.erase(door_id)
		Net.notify(peer, "Le bois éclate autour de la serrure. La porte s'ouvre.")
		_practice(peer, pdata, "force", float(Skills.GAIN.get("geste", 0.0)) * 6.0)
		break_in(door_id)
		save()


## La serrure saute (forcée par un joueur, ou par un pillard) : la porte s'ouvre et ne se
## fermera plus à clé. Si le lieu a une alarme et du courant, elle part.
func break_in(door_id: int) -> void:
	if not doors.has(door_id):
		return
	var d: Dictionary = doors[door_id]
	Locks.break_lock(d)
	if int(d["planches"]) == 0 and door_blocked(door_id) <= 0.0 and float(d["hp"]) > 0.0:
		d["open"] = true
		_drop_leaning(door_id)
	_trip_alarm(door_id)
	Net.broadcast_door(door_id, d)


## La porte fermée à clé qu'un coup vise, droit devant et à portée : son numéro, ou -1.
func _door_aimed(state: Dictionary, portee: float) -> int:
	var feet: Vector3 = state["pos"]
	var yaw: float = state["yaw"]
	var devant := Vector3(-sin(yaw), 0, -cos(yaw))
	var id := door_between(feet, feet + devant * minf(portee, 1.4))
	return id if id >= 0 and Locks.locked(doors[id]) else -1


## Défoncer une porte fermée à clé : chaque coup l'entame et s'entend de loin. Quand elle
## cède, elle est perdue : elle ne se refermera plus.
func _hit_door(peer: int, pdata: Dictionary, door_id: int, weapon: Dictionary) -> void:
	var d: Dictionary = doors[door_id]
	var pos := _door_pos(door_id)
	var bras: Dictionary = Wounds.apply({}, pdata["corps"])
	noise(pos, Locks.BRUIT_COUP)
	if int(d["planches"]) > 0:
		# Barricadée en plus : les planches encaissent d'abord, comme sous les coups des morts.
		if rng.randf() < float(weapon["degats"]) / 60.0:
			Windows.knock_plank(d)
		_wear_weapon(peer, pdata)
		_fist_risk(peer, pdata)
		Net.broadcast_door(door_id, d)
		return
	d["hp"] = float(d["hp"]) - Locks.hit_damage(float(weapon["degats"]) * float(bras["coup"]) * Skills.factor(_skills(pdata), _weapon_skill(pdata), "coup"))
	Mood.busy(pdata["corps"])
	_wear_weapon(peer, pdata)
	_fist_risk(peer, pdata)
	if float(d["hp"]) <= 0.0:
		d["open"] = true
		d.erase("verrou")
		_drop_leaning(door_id)
		_trip_alarm(door_id)
		Net.notify(peer, "La porte cède.")
		_practice(peer, pdata, "force", float(Skills.GAIN.get("geste", 0.0)) * 4.0)
		save()
	Net.broadcast_door(door_id, d)


## Vrai si ce bâtiment a du courant : le réseau, ou un groupe électrogène à côté.
func _powered(building_id: int) -> bool:
	return flags.get("courant", false) or autonomie.has_power(building_id)


## Une effraction dans ce bâtiment (porte forcée ou enfoncée, vitre brisée) : son alarme part,
## s'il en a une et du courant. Elle hurle jusqu'à la coupure, ou s'épuise d'elle-même.
func _trip_alarm(building_id: int) -> void:
	if not doors.has(building_id) or ruins.has(building_id):
		return
	if Locks.trip(doors[building_id], Layout.building(building_id), graine, _powered(building_id), time):
		Net.broadcast_door(building_id, doors[building_id])
		_sirene = 0.0


## Les alarmes qui hurlent : les morts les entendent de très loin, et y vont.
func _sirens(delta: float) -> void:
	_sirene -= delta
	if _sirene > 0.0:
		return
	_sirene = Locks.ALARME_CADENCE
	for id: int in doors:
		var d: Dictionary = doors[id]
		if not d.has("alarme"):
			continue
		if ruins.has(id) or not Locks.rings(d, _powered(id), time):
			d.erase("alarme")
			Net.broadcast_door(id, d)
			continue
		var pos := _door_pos(id)
		noise(pos, Locks.ALARME_BRUIT)
		Net.broadcast_world_event("alarme", pos + Vector3(0, 2.4, 0), {"porte": id})
	_car_sirens()


# --- Fenêtres ---

## L'état d'une fenêtre, qu'on s'apprête à changer (il est alors retenu).
func _window_state(window_id: int) -> Dictionary:
	if not windows.has(window_id):
		windows[window_id] = Windows.default_state()
	return windows[window_id]


func _window_changed(window_id: int) -> void:
	Net.broadcast_window(window_id, windows[window_id])


## E sur une fenêtre ("ouvrir") : l'ouvrir ou la fermer de l'intérieur, dégager le verre d'une
## fenêtre brisée. F sur une fenêtre fermée ("rideau") : tirer ou ouvrir le rideau.
func toggle_window(peer: int, window_id: int, quoi: String) -> void:
	var pdata := _alive(peer)
	var w := Windows.get_window(window_id)
	if pdata.is_empty() or w.is_empty() or not Net.states.has(peer):
		return
	var pos: Vector3 = Net.states[peer]["pos"]
	var wpos: Vector3 = w["pos"]
	if Vector2(pos.x - wpos.x, pos.z - wpos.z).length() > USE_RANGE + 0.6:
		return
	var dedans := Windows.side(w, pos) < 0.0
	var s := Windows.state(windows, window_id)
	if quoi == "rideau":
		if not dedans:
			return
		s = _window_state(window_id)
		s["rideau"] = not s["rideau"]
		noise(wpos, 2.0)
		_window_changed(window_id)
		return
	if int(s["planches"]) > 0:
		Net.notify(peer, "Elle est barricadée.")
		return
	match s["etat"]:
		"brisee":
			if not s["eclats"]:
				return
			s = _window_state(window_id)
			s["eclats"] = false
			noise(wpos, 5.0)
			Net.notify(peer, "Tu fais tomber le verre resté dans le cadre.")
		"intacte":
			if not dedans:
				Net.notify(peer, "Elle est fermée de l'intérieur.")
				return
			s = _window_state(window_id)
			s["etat"] = "ouverte"
			s["rideau"] = false
			noise(wpos, 3.0)
		_:
			s = _window_state(window_id)
			s["etat"] = "intacte"
			noise(wpos, 3.0)
	_window_changed(window_id)


## Enjamber une fenêtre ouverte ou brisée : lent, et l'on se coupe au verre resté dans le cadre.
func climb_window(peer: int, window_id: int) -> void:
	var pdata := _alive(peer)
	var w := Windows.get_window(window_id)
	if pdata.is_empty() or w.is_empty() or not Net.states.has(peer) or pdata["dort"] or _seats.has(peer):
		return    # assis dans une voiture garée sous la fenêtre : il faut d'abord descendre
	var pos: Vector3 = Net.states[peer]["pos"]
	var wpos: Vector3 = w["pos"]
	if Vector2(pos.x - wpos.x, pos.z - wpos.z).length() > USE_RANGE:
		return
	var s := Windows.state(windows, window_id)
	if not Windows.passable(s):
		Net.notify(peer, "Elle est barricadée." if int(s["planches"]) > 0 else "Elle est fermée.")
		return
	noise(wpos, 5.0)
	Net.send_climb(peer, Windows.landing(w, -Windows.side(w, pos)), CLIMB_SECONDS)
	if s["eclats"] and rng.randf() < 0.75 * Traits.factor(pdata["profil"], "coupure"):
		Net.notify(peer, "Tu t'entailles sur le verre resté dans le cadre.")
		_glass_cut(peer, pdata, "jambe_g" if rng.randf() < 0.5 else "main_d")


## Une entaille de verre (sim/wounds.gd) : elle saigne, et l'éclat reste parfois dedans.
func _glass_cut(peer: int, pdata: Dictionary, part: String) -> void:
	Wounds.glass(pdata["corps"], part, pdata["profil"], rng)
	pdata["hp"] = maxf(0.0, float(pdata["hp"]) - 3.0)
	if float(pdata["hp"]) <= 0.0:
		_kill(peer, pdata)
	else:
		_changed(peer, pdata)


## La vitre casse : cela s'entend de loin.
func smash_window(window_id: int) -> bool:
	var w := Windows.get_window(window_id)
	if w.is_empty() or not Windows.smash(_window_state(window_id)):
		return false
	noise(w["pos"], Windows.BRUIT_BRIS)
	Net.broadcast_world_event("vitre", (w["pos"] as Vector3) + Vector3(0, 1.5, 0), {})
	_window_changed(window_id)
	_trip_alarm(int(w.get("building", -1)))
	return true


## Un mort cogne contre une fenêtre. Renvoie vrai quand il peut passer.
func bash_window(window_id: int, damage: float) -> bool:
	var w := Windows.get_window(window_id)
	if w.is_empty():
		return true
	var s := Windows.state(windows, window_id)
	if Windows.passable(s):
		return true
	s = _window_state(window_id)
	noise(w["pos"], 14.0)
	if int(s["planches"]) > 0:
		if rng.randf() < damage / 60.0:
			Windows.knock_plank(s)
		_window_changed(window_id)
		return false
	s["vitre"] = float(s.get("vitre", Windows.VITRE_HP)) - damage
	if float(s["vitre"]) > 0.0:
		Net.broadcast_world_event("cogne_vitre", (w["pos"] as Vector3) + Vector3(0, 1.5, 0), {})
		return false
	smash_window(window_id)
	return true


## La fenêtre dont l'ouverture se trouve sur le court trajet de "a" à "b", ou -1.
func window_between(a: Vector3, b: Vector3) -> int:
	var w := Windows.between(a, b)
	return int(w["id"]) if not w.is_empty() else -1


## Le coup d'un joueur porte sur une fenêtre : il arrache une planche, ou casse la vitre.
func _hit_window(peer: int, pdata: Dictionary, w: Dictionary, weapon: Dictionary) -> void:
	var id := int(w["id"])
	var s := _window_state(id)
	if int(s["planches"]) > 0:
		noise(w["pos"], 14.0)
		if rng.randf() < float(weapon["degats"]) / 60.0:
			Windows.knock_plank(s)
		_window_changed(id)
		return
	if not smash_window(id):
		return
	# À main nue, on y laisse de la peau une fois sur deux.
	if Net.players[peer]["weapon"] == "" and rng.randf() < 0.5 * Traits.factor(pdata["profil"], "coupure"):
		Net.notify(peer, "Le verre t'ouvre la main.")
		_glass_cut(peer, pdata, "main_d")
	else:
		_wear_weapon(peer, pdata)


## La fenêtre que vise le coup d'un joueur (vitre entière ou planches), ou {}.
func _window_aimed(state: Dictionary, portee: float) -> Dictionary:
	var feet: Vector3 = state["pos"]
	var oeil := feet + Vector3(0, 1.0 if state.get("crouch", false) else 1.6, 0)
	for w: Dictionary in Windows.near(feet, portee + 1.5):
		var s := Windows.state(windows, int(w["id"]))
		if not Windows.has_glass(s) and int(s["planches"]) == 0:
			continue
		if Windows.aimed_height(w, oeil, state["yaw"], state.get("pitch", 0.0), portee) >= 0.0:
			return w
	return {}


## Vrai si l'on entre dans ce bâtiment sans rien enfoncer : porte ouverte ou tombée, ruine,
## fenêtre ouverte ou brisée. La simulation sans corps s'en sert (population.gd).
func _building_open(building_id: int) -> bool:
	if ruins.has(building_id) or not doors.has(building_id) or doors[building_id]["open"] or float(doors[building_id]["hp"]) <= 0.0:
		return true
	for w: Dictionary in Windows.of_building(building_id):
		if windows.has(int(w["id"])) and Windows.passable(windows[int(w["id"])]):
			return true
	return false


## Loin des joueurs, un mort s'acharne sur ce qui le sépare d'un vivant : la porte, ou la
## fenêtre la plus proche de lui. Mêmes règles que pour un mort qui a un corps.
func _siege(actor_id: int, building_id: int) -> void:
	if not pop.actors.has(actor_id) or not doors.has(building_id):
		return
	var pos: Vector3 = pop.actors[actor_id]["pos"]
	var best := -1
	var dmin := pos.distance_to(_door_pos(building_id))
	for w: Dictionary in Windows.of_building(building_id):
		var d := pos.distance_to(w["pos"])
		if d < dmin:
			dmin = d
			best = int(w["id"])
	if best >= 0:
		bash_window(best, SIEGE_DAMAGE)
	else:
		bash_door(building_id, SIEGE_DAMAGE)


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
	if not Net.states.has(peer) or cheat(peer, "invisible"):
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
		r *= Traits.factor(pdata["profil"], "bruit") * Skills.factor(_skills(pdata), "discretion", "bruit")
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
	if pdata.is_empty() or not Net.states.has(peer) or Net.world == null or pdata["dort"]:
		return
	# On frappe avec l'arme qu'on tient, main droite d'abord ; les mains chargées, on ne frappe pas.
	var tenue := Grid.striking(pdata["items"])
	if not tenue.is_empty() and Firearms.is_gun(tenue["type"]):
		_shoot(peer, pdata, tenue)
		return
	if _seats.has(peer):
		return    # assis dans une voiture, on ne frappe pas
	var weapon: Dictionary = Items.arme(tenue["type"] if not tenue.is_empty() else "")
	var now := Time.get_ticks_msec() / 1000.0
	if not Grid.can_strike(pdata["items"]):
		if now - float(_last_attack.get(peer, -10.0)) > 1.5:
			_last_attack[peer] = now
			Net.notify(peer, "Tes deux mains sont prises : pose ça pour frapper.")
		return
	# Un bras blessé frappe moins fort et moins souvent.
	var bras: Dictionary = Wounds.apply({}, pdata["corps"])
	if now - float(_last_attack.get(peer, -10.0)) < float(weapon["delai"]) * 0.85 * float(bras["coup_lent"]):
		return
	_last_attack[peer] = now
	Net.broadcast_player_event(peer, "attaque")
	# Frapper tire sur une plaie profonde pas recousue : elle se rouvre.
	for part: String in Wounds.strain(pdata["corps"], rng):
		_wound_event(peer, "plaie_rouverte:" + part)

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
		# Là où le regard porte décide de l'endroit touché : à hauteur de tête et bien en face,
		# la tête ; vers le bas, les jambes ; un mort à terre se frappe de haut en bas.
		var vers: Vector3 = zombie.global_position - feet
		vers.y = 0.0
		var hauteur := (1.0 if state.get("crouch", false) else 1.6) + tan(clampf(float(state.get("pitch", 0.0)), -1.4, 1.4)) * vers.length()
		var zone := Horde.hit_zone(hauteur, forward.x * vers.z - forward.z * vers.x, zombie.is_lying())
		if zone == "rate":
			continue
		zombie.hurt(float(weapon["degats"]) * float(bras["coup"]) * Skills.factor(_skills(pdata), _weapon_skill(pdata), "coup") / Traits.factor(pdata["profil"], "combat"), feet, float(weapon["recul"]), peer, zone)
		touche = true
	if touche:
		Hygiene.stain(pdata["corps"], pdata["items"], Hygiene.SANG_COUP)    # à bout de bras, on en prend sur soi
		_practice(peer, pdata, _weapon_skill(pdata), float(Skills.GAIN["coup"]))
		_wear_weapon(peer, pdata)
		_fist_risk(peer, pdata)
		return
	# Une bête à portée (un rat acculé, un lapin pris dans les jambes) : le coup la tue souvent.
	for c: Dictionary in _wild_targets(feet, float(weapon["portee"]) + 0.3):
		if _in_reach(feet, forward, eye, c["pos"], float(weapon["portee"]) + 0.3):
			_hurt_wild(int(c["id"]), float(weapon["degats"]) * float(bras["coup"]), feet)
			_wear_weapon(peer, pdata)
			return
	# Un habitant en face : il prend le coup, et tout ce qui s'ensuit (scripts/habitants.gd).
	if habitants.hit(peer, feet, forward, eye, float(weapon["portee"]), float(weapon["degats"]) * float(bras["coup"])):
		_wear_weapon(peer, pdata)
		return
	# Une fenêtre en face : la vitre casse, ou une planche saute.
	var fenetre := _window_aimed(state, float(weapon["portee"]))
	if not fenetre.is_empty():
		_hit_window(peer, pdata, fenetre, weapon)
		return
	# Une voiture fermée à clé : la vitre.
	var voiture := _car_aimed(state, float(weapon["portee"]))
	if voiture >= 0:
		_smash_car(peer, pdata, voiture)
		return
	# Une porte fermée à clé : on la défonce.
	var porte := _door_aimed(state, float(weapon["portee"]))
	if porte >= 0:
		_hit_door(peer, pdata, porte, weapon)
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
	var tenue := Grid.striking(inv)
	for it: Dictionary in inv:
		if tenue.is_empty() or int(it["uid"]) != int(tenue["uid"]):
			continue
		if not it.has("etat"):
			it["etat"] = {}
		if Items.wear(it["type"], it["etat"], Skills.factor(_skills(pdata), _weapon_skill(pdata), "usure")):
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
	return Net.world.line_clear(eye, target + Vector3(0, 1.2, 0), true)   # une vitre entière arrête le coup


## Un zombie touche une cible : un joueur (identifiant positif) ou un habitant (négatif).
## "part" : la partie du corps visée (voir Wounds.PARTIES) ; au hasard si elle n'est pas dite.
## "de" : d'où vient le coup, pour que le joueur le sente venir de là (Vector3.INF : on ne sait pas).
func zombie_hits(target: int, damage: float, part := "", de := Vector3.INF) -> void:
	if target < 0:
		pop.hurt_civil(-target - 1, damage)
		return
	var pdata := _alive(target)
	if pdata.is_empty() or cheat(target, "invincible"):
		return
	if _seats.has(target) and autos.has(int(_seats[target])):
		# Assis dans une voiture : le coup porte d'abord sur les vitres (Vehicles.assault).
		var key := int(_seats[target])
		var car: Dictionary = autos[key]
		var r0 := Vehicles.assault(car, damage, rng)
		var haut: Vector3 = (car["pos"] as Vector3) + Vector3(0, 0.4, 0)
		noise(car["pos"], 14.0)
		if not r0["porte"]:
			Net.broadcast_world_event("vitre" if r0["brise"] else "cogne_vitre", haut, {"voiture": key} if r0["brise"] else {})
			if r0["brise"]:
				for peer: int in (car["occ"] as Dictionary).values():
					Net.notify(peer, "Les vitres volent en éclats.")
				_car_changed(key)
			return
		part = r0["part"]
	if de != Vector3.INF:
		Net.broadcast_world_event("blesse", de, {"peer": target})
	if not Wounds.PARTIES.has(part):
		part = Wounds.random_part(rng)
	# Les vêtements qui couvrent l'endroit arrêtent une partie des dents et des griffes, et s'abîment.
	var couvert: Dictionary = Wounds.cover(pdata["items"], part)
	var r: Dictionary = Body.zombie_hit(pdata["corps"], float(pdata["hp"]), damage, pdata["profil"], rng, part, float(couvert["protege"]))
	pdata["hp"] = r["hp"]
	if pdata["dort"]:
		pdata["dort"] = false
	if r["mordu"]:
		Net.notify(target, "Il t'a mordu %s." % Wounds.NOMS_AU[part])
	elif r["genre"] == "griffure":
		Net.notify(target, "Il t'a griffé %s." % Wounds.NOMS_AU[part])
	elif r["pare"]:
		Net.notify(target, "Ses dents n'ont pas traversé le tissu.")
	if r["genre"] != "contusion" or r["pare"]:
		for nom: String in Wounds.scuff(pdata["items"], part, 2.0 if r["pare"] or r["mordu"] else 1.0):
			Net.notify(target, "%s : en lambeaux, ça ne protège plus de rien." % nom)
	if float(pdata["hp"]) <= 0.0:
		_kill(target, pdata)
	else:
		_changed(target, pdata)


## Dégâts venus d'ailleurs (bombe, feu, coupure). "cause" sert à dire de quoi on est mort.
func damage_player(peer: int, amount: float, cause := "zombie") -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or cheat(peer, "invincible"):
		return
	pdata["hp"] = maxf(0.0, float(pdata["hp"]) - amount)
	pdata["corps"]["cause"] = cause
	pdata["dort"] = false
	if cause == "bombe" and float(pdata["hp"]) > 0.0:
		# Qui survit au souffle en garde des traces : gravats, éclats, brûlures.
		Wounds.blast(pdata["corps"], clampf(amount / 90.0, 0.1, 1.0), pdata["profil"], rng)
		pdata["corps"]["cause"] = cause
		Net.notify(peer, "Le souffle t'a jeté à terre. Tu es blessé.")
	if float(pdata["hp"]) <= 0.0:
		_kill(peer, pdata)
	else:
		_changed(peer, pdata)


## Le joueur meurt, de quoi que ce soit : son corps reste là et se fouille. Ce qu'il tenait lui
## échappe des mains ; le reste (poches, vêtements, sac plein) reste sur lui (Containers.strip).
## Il ne se relèvera que si le mal des morts l'avait pris (Body.turns).
func _kill(peer: int, pdata: Dictionary) -> void:
	if cheat(peer, "invincible"):
		pdata["hp"] = float(MAX_HP)
		pdata["corps"]["cause"] = ""
		_changed(peer, pdata)
		return
	pdata["hp"] = 0.0
	pdata["dort"] = false
	close_store(peer)
	# Mort assis dans une voiture : son corps (et ce qui lui échappe des mains) tombe à côté de
	# sa portière, pas dans la carrosserie où l'on ne pourrait ni le voir ni le fouiller.
	if _seats.has(peer) and Net.states.has(peer):
		Net.states[peer]["pos"] = _standing_pos(peer)
	_unseat(peer)
	var inv: Array = pdata["items"]
	var reste: Dictionary = Containers.strip(inv)
	var a_terre: Array = reste["tombe"]
	for i in a_terre.size():
		var angle := TAU * float(i) / float(a_terre.size())
		_to_ground(peer, pdata, a_terre[i], Vector3(cos(angle), 0, sin(angle)) * 0.6)
	pdata["items"] = []
	var cause: String = pdata["corps"]["cause"]
	var nom: String = Net.players[peer]["name"]
	var ou: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Layout.player_spawn(Net.spawn_rank(peer))
	var corps := pop._new_actor("civil", Vector3(ou.x, 0.0, ou.z))
	corps["nom"] = nom
	corps["joueur"] = true    # ce qu'il portait est sur lui : rien ne se tire au sort à la fouille
	var atteint := cause == "infection" or Body.turns(pdata["corps"], pdata["profil"], rng)
	pop._die(corps, rng.randf_range(600.0, 1800.0) if atteint else 0.0)
	stores[Layout.CORPS + int(corps["id"])] = reste["corps"]
	Net.send_death(peer, Body.death_text(cause))
	_witnesses(ou, "mort_joueur", peer)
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
	pdata["savoir"] = Skills.new_skills(pdata["profil"])   # un autre survivant : il n'a pas appris ce que savait le premier
	pdata.erase("lit")
	pdata["vies"] = int(pdata["vies"]) + 1
	_changed(peer, pdata)
	Net.send_respawn(peer, Layout.newcomer_spawn(int(pdata["vies"]) + peer))


func zombie_killed(_by_peer: int) -> void:
	var tueur := _data_of(_by_peer)
	if not tueur.is_empty():
		Mood.witness(tueur["corps"], "tue", tueur["profil"])
		Hygiene.stain(tueur["corps"], tueur["items"], Hygiene.SANG_TUE)
	save()


# --- Ce que la population vient de vivre ---

func _drain_events() -> void:
	if pop.events.is_empty():
		return
	var evs := pop.events
	pop.events = []
	for ev: Dictionary in evs:
		var id := int(ev["id"])
		if ev["type"] == "meurt" and pop.actors.has(id) and pop.actors[id]["kind"] == "civil":
			_witnesses(pop.actors[id]["pos"], "mort_habitant", 0)
			habitants.died(pop.actors[id])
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
			"sv_arrive":
				if pop.actors.has(id):
					habitants.arrived(pop.actors[id], int(ev["building"]))
			"sv_rentre":
				if pop.actors.has(id):
					habitants.came_home(pop.actors[id])
			"disparait":
				_corpse_gone(id, ev.get("pos", Vector3.ZERO), ev.get("joueur", false), ev.get("fiche", {}))
				Net.broadcast_actor_event(id, "parti")
			"evacue":
				Net.broadcast_actor_event(id, "parti")
			"meurt", "releve", "blesse", "acheve", "malade", "fuit", "envol":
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
			"bete_morte":
				if pop.actors.has(id):
					_wild_carcass(id)
			"assiege":
				_siege(id, int(ev["building"]))
			"debout":
				Net.broadcast_actor_event(id, "debout")
			"animal_parti":
				Net.broadcast_actor_event(id, "parti")
				for peer in Net.players:
					if Net.players[peer]["name"] == ev["maitre"]:
						Net.notify(peer, "Ton animal, affamé, est parti.")
						var maitre := _data_of(peer)
						if not maitre.is_empty():
							Mood.witness(maitre["corps"], "mort_animal", maitre["profil"])   # le perdre pèse autant


## Un habitant emporte un objet d'un bâtiment, pris à vue ou dans un meuble : ce qui est pris est perdu.
func _loot_building(building_id: int) -> void:
	var b := Layout.building(building_id)
	if b.is_empty():
		return
	# Fermé à clé : le pillard fait sauter la serrure avant de se servir.
	if doors.has(building_id) and Locks.locked(doors[building_id]):
		noise(_door_pos(building_id), Locks.BRUIT_COUP)
		break_in(building_id)
	var dedans := []
	for id in items:
		if Layout.inside(b, items[id]["pos"]):
			dedans.append(id)
	var ranges := []    # [numéro de meuble, objet]
	for key: int in _store_keys(building_id):
		for e: Dictionary in stores[key]:
			ranges.append([key, e])
	if dedans.is_empty() and ranges.is_empty():
		return
	var tirage := rng.randi() % (dedans.size() + ranges.size())
	if tirage >= dedans.size():
		var choix: Array = ranges[tirage - dedans.size()]
		(stores[choix[0]] as Array).erase(choix[1])
		_store_changed(int(choix[0]))
		return
	var pris: int = dedans[tirage]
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
	# Le souffle fait voler les vitres alentour.
	for w: Dictionary in Windows.near(pos, 28.0):
		if Windows.smash(_window_state(int(w["id"]))):
			_window_changed(int(w["id"]))
	var b := Layout.building(building_id)
	if not b.is_empty():
		ruins[building_id] = true
		if doors.has(building_id):
			doors[building_id]["hp"] = 0.0
			doors[building_id]["open"] = true
			doors[building_id]["planches"] = 0          # ses planches aussi
			doors[building_id].erase("arrache")
			Windows.drop_leaning(doors[building_id])    # ce qui était posé contre elle est sous les gravats
			Net.broadcast_door(building_id, doors[building_id])
		for id in items.keys():
			if Layout.inside(b, items[id]["pos"]) and rng.randf() < 0.7:
				items.erase(id)
				Net.broadcast_item_removed(id)
		# Ce qui était rangé dans les meubles n'est pas mieux protégé.
		for key: int in _store_keys(building_id):
			stores[key] = Containers.wreck(stores[key], rng)
			_store_changed(key)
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
		if not typeof(uid) in [TYPE_INT, TYPE_FLOAT]:
			return    # la liste vient d'un autre joueur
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
	match r.get("pres", ""):
		"feu":
			if not _near_fire(pos, true):
				var froide: String = autonomie.cooker_refusal(pos)
				Net.notify(peer, froide if froide != "" else "Sans feu, ça ne donnera rien.")
				return
		"abri":
			if meteo == "pluie" and Layout.building_at(pos).is_empty():
				Net.notify(peer, "Sous cette pluie, rien ne prend.")
				return
		"courant":
			if not _generator_runs(pos):
				Net.notify(peer, "La machine ne s'allume pas : pas de courant.")
				return
	var refus: String = autonomie.craft_refusal(peer, r, its)
	if refus != "":
		Net.notify(peer, refus)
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
	var pot := {}    # le récipient où le plat reste (Recipes.vessel) : il ne se vide pas, il change de contenu
	for type: String in consomme:
		if Items.TYPES[type].has("q"):
			var it: Dictionary = restants[_index_type(restants, type)]
			restants.erase(it)
			if type == Recipes.vessel(r):
				pot = it
				continue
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
			its[types.find("casserole_eau")]["etat"]["eau"] = "sure"
			(its[types.find("casserole_eau")]["etat"] as Dictionary).erase("robinet")
		"piles":
			its[types.find("lampe")]["etat"]["pile"] = 1.0
	for type: String in r.get("donne", []):
		var etat := Items.new_state(type, time)
		if type in ["riz_cuit", "viande_cuite", "soupe", "ragout"]:
			etat["q"] = int(round(Items.quantity(type, etat) * Traits.factor(pdata["profil"], "cuisine") * Skills.factor(_skills(pdata), "cuisine", "cuisine")))
		if etat.has("usure"):
			# Une arme faite main tient plus ou moins bien selon l'adresse de celui qui l'a faite.
			etat["qualite"] = clampf(1.0 + Traits.bonus(pdata["profil"], "qualite") + Skills.quality_bonus(_skills(pdata), Skills.recipe_skill(rid, r)) + rng.randf_range(-0.1, 0.1), 0.5, 1.5)
		if r.get("pres", "") == "feu" and Items.TYPES[type].has("mange"):
			etat["chaud"] = time   # sorti du feu : un repas chaud, tant qu'il l'est
		if not pot.is_empty():
			# Le plat reste dans sa casserole : c'est elle, là où elle est, qui devient la soupe.
			pot["type"] = type
			pot["etat"] = etat
			pot = {}
		else:
			_give(pdata, type, etat, peer)
	if r.has("pose"):
		var yaw: float = Net.states[peer]["yaw"]
		_add_world_item(next_id, r["pose"], _ground_spot(peer, r["pose"], Vector3(-sin(yaw), 0, -cos(yaw)) * 1.1), Items.new_state(r["pose"], time))
		next_id += 1
	if r.has("risque") and rng.randf() < float(r["risque"]) * Traits.factor(pdata["profil"], "coupure") * Skills.factor(_skills(pdata), Skills.recipe_skill(rid, r), "coupure"):
		# La lame ripe sur la main qui tient l'ouvrage ; un gant de travail l'arrête souvent.
		if rng.randf() < float(Wounds.cover(inv, "main_g")["protege"]):
			Wounds.scuff(inv, "main_g")
			Net.notify(peer, "La lame a ripé sur ton gant.")
		else:
			pdata["hp"] = Body.cut(pdata["corps"], float(pdata["hp"]), pdata["profil"])
			Net.notify(peer, "La lame a ripé : tu t'es entaillé la main gauche.")
	if r.get("pres", "") == "feu" and rng.randf() < 0.05 * Traits.factor(pdata["profil"], "coupure") * Skills.factor(_skills(pdata), "cuisine", "coupure") * (1.0 - float(Wounds.cover(inv, "main_d")["protege"])):
		Wounds.burn(pdata["corps"], "main_d", rng.randf_range(0.2, 0.5), pdata["profil"])
		Net.notify(peer, "Tu t'es brûlé la main droite au feu.")
	if r.has("bruit"):
		noise(pos, float(r["bruit"]) * Traits.factor(pdata["profil"], "bruit"))
	if r.get("pres", "") == "feu":
		autonomie.cooked(pos, _campfire_near(pos))    # la bouteille de gaz baisse d'une cuisson
	autonomie.crafted(peer, pdata, r, its)
	Net.send_craft(peer, true, rid)
	_practice(peer, pdata, Skills.recipe_skill(rid, r), Skills.craft_gain(r))
	Mood.busy(pdata["corps"])
	if float(pdata["hp"]) <= 0.0:
		_kill(peer, pdata)
	else:
		_changed(peer, pdata)


func _index_type(its: Array, type: String) -> int:
	for i in its.size():
		if its[i]["type"] == type:
			return i
	return -1


# --- Barricader : poser la planche, la clouer, la retirer ---

var _ouvrage: Dictionary = {}   # id réseau -> heure (ms) du dernier coup de marteau ou du dernier clou arraché

## La porte ("porte") ou la fenêtre ("fenetre") sur laquelle ce joueur travaille : {s (son état,
## qu'on s'apprête à changer), pos}, ou {} s'il est trop loin, du mauvais côté, ou si elle ne se
## barricade pas. Les planches d'une fenêtre sont du côté intérieur : tout s'y fait de là.
func _barricade(peer: int, quoi: String, id: int, dire := true) -> Dictionary:
	if not Net.states.has(peer):
		return {}
	var pos: Vector3 = Net.states[peer]["pos"]
	var ou := Vector3.ZERO
	if quoi == "porte":
		if not doors.has(id) or float(doors[id]["hp"]) <= 0.0:
			return {}
		ou = _door_pos(id)
	elif quoi == "fenetre":
		var w := Windows.get_window(id)
		if w.is_empty():
			return {}
		ou = w["pos"]
	else:
		return {}
	if Vector2(pos.x - ou.x, pos.z - ou.z).length() > USE_RANGE + 0.6:
		return {}
	if quoi == "fenetre" and Windows.side(Windows.get_window(id), pos) > 0.0:
		if dire:
			Net.notify(peer, "Les planches sont clouées de l'intérieur.")
		return {}
	return {"s": doors[id] if quoi == "porte" else _window_state(id), "pos": ou}


func _barricade_changed(quoi: String, id: int) -> void:
	if quoi == "porte":
		Net.broadcast_door(id, doors[id])
	else:
		_window_changed(id)


## Ce que le joueur tient dans une main et qui répond à "convient" (une fonction du type), ou {}.
func _held_where(inv: Array, convient: Callable) -> Dictionary:
	for main: String in Grid.MAINS:
		var it := Grid.held(inv, main)
		if not it.is_empty() and convient.call(it["type"]):
			return it
	return {}


## Ce que vaut la main de ce joueur pour clouer et déclouer : moins de 1, il va plus vite et
## tord moins de clous.
func _nail_skill(pdata: Dictionary) -> float:
	var bras: Dictionary = Wounds.apply({}, pdata["corps"])
	return Traits.factor(pdata["profil"], "gestes") * Skills.factor(_skills(pdata), "menuiserie", "gestes") * float(bras.get("coup_lent", 1.0))


## Poser contre une porte fermée ou une fenêtre la planche qu'on tient. Elle ne retient encore
## rien : il reste à la clouer (nail). Les mains sont libres pour le marteau.
func board(peer: int, quoi: String, id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"]:
		return
	var inv: Array = pdata["items"]
	var planche := _held_where(inv, func(type: String) -> bool: return type == "planche")
	if planche.is_empty():
		return
	var cible := _barricade(peer, quoi, id)
	if cible.is_empty():
		return
	var s: Dictionary = cible["s"]
	if quoi == "porte" and s["open"]:
		Net.notify(peer, "Il faut d'abord la fermer.")
		return
	if not Windows.lean(s):
		Net.notify(peer, "Il n'y a plus la place d'une planche.")
		return
	if quoi == "fenetre" and s["etat"] == "ouverte":
		s["etat"] = "intacte"    # on la referme pour y appuyer la planche
	inv.erase(planche)
	noise(cible["pos"], Windows.BRUIT_POSE * Traits.factor(pdata["profil"], "bruit"))
	_barricade_changed(quoi, id)
	Mood.busy(pdata["corps"])
	_changed(peer, pdata)


## Un coup de marteau sur la planche posée : un clou de la boîte y passe. Il faut tenir de quoi
## frapper (marteau, dos de la hache) et avoir des clous sur soi. Trois clous, et la planche
## tient. Chaque coup s'entend de loin ; l'hôte impose le temps entre deux coups.
func nail(peer: int, quoi: String, id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"]:
		return
	var inv: Array = pdata["items"]
	var cible := _barricade(peer, quoi, id)
	if cible.is_empty() or Windows.leaning(cible["s"]) <= 0:
		return
	var now := Time.get_ticks_msec()
	var adresse := _nail_skill(pdata)
	if now - int(_ouvrage.get(peer, -9000)) < int(Windows.nail_delay(adresse) * 1000.0):
		return
	if _held_where(inv, func(type: String) -> bool: return Items.has_tool(type, "frappe")).is_empty():
		_ouvrage[peer] = now
		Net.notify(peer, "Il te faut le marteau en main.")
		return
	var boite := _find_type(inv, "clous")
	if boite.is_empty():
		_ouvrage[peer] = now
		Net.notify(peer, "Tu n'as pas de clous.")
		return
	_ouvrage[peer] = now
	_consume(inv, boite)
	var s: Dictionary = cible["s"]
	var r := Windows.drive_nail(s, rng, adresse)
	noise(cible["pos"], Windows.BRUIT_CLOU * Traits.factor(pdata["profil"], "bruit"))
	Net.broadcast_world_event("clou", cible["pos"], {})
	match r:
		"tordu":
			Net.notify(peer, "Le clou s'est tordu sous le marteau.")
		"fixee":
			Net.notify(peer, "La planche tient.")
			_practice(peer, pdata, "menuiserie", float(Skills.GAIN["geste"]) * 8.0)
	_barricade_changed(quoi, id)
	Mood.busy(pdata["corps"])
	_changed(peer, pdata)


## Retirer une planche d'une porte ("porte") ou d'une fenêtre ("fenetre"). Une planche seulement
## posée se reprend à la main. Une planche clouée demande un outil en main qui arrache les clous
## (Windows.ARRACHE) : un clou à la fois, chacun prend du temps et grince. Au dernier la planche
## vient ; les clous restés droits retournent dans la boîte. On ne cogne pas sur la porte.
func unboard(peer: int, quoi: String, id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"]:
		return
	var inv: Array = pdata["items"]
	var cible := _barricade(peer, quoi, id)
	if cible.is_empty():
		return
	var s: Dictionary = cible["s"]
	if Windows.leaning(s) > 0:
		Windows.take_back(s)
		_barricade_changed(quoi, id)
		_give(pdata, "planche", {}, peer)
		noise(cible["pos"], Windows.BRUIT_POSE * Traits.factor(pdata["profil"], "bruit"))
		_changed(peer, pdata)
		return
	if int(s["planches"]) <= 0:
		return
	var now := Time.get_ticks_msec()
	var outil := _held_where(inv, func(type: String) -> bool: return Windows.pries(type))
	if outil.is_empty():
		if now - int(_ouvrage.get(peer, -9000)) > 1000:
			_ouvrage[peer] = now
			Net.notify(peer, "Sans marteau en main, ni pied-de-biche, les clous ne viennent pas.")
		return
	if now - int(_ouvrage.get(peer, -9000)) < int(Windows.pry_delay(outil["type"], _nail_skill(pdata)) * 1000.0):
		return
	_ouvrage[peer] = now
	var r := Windows.pull_nail(s, rng)
	noise(cible["pos"], Windows.BRUIT_DECLOUE * Traits.factor(pdata["profil"], "bruit"))
	Net.broadcast_world_event("arrache", cible["pos"], {})
	if r["droit"]:
		# Le clou va dans une boîte qui a encore de la place ; toutes pleines, il en commence une autre.
		var boite := {}
		for it: Dictionary in inv:
			if it["type"] == "clous" and Items.quantity("clous", it["etat"]) < int(Items.TYPES["clous"]["q"]):
				boite = it
				break
		if boite.is_empty():
			_give(pdata, "clous", {"q": 1}, peer)
		else:
			boite["etat"]["q"] = Items.quantity("clous", boite["etat"]) + 1
	if r["vient"]:
		_give(pdata, "planche", {}, peer)
		Net.notify(peer, "La planche vient.")
	_barricade_changed(quoi, id)
	Mood.busy(pdata["corps"])
	_changed(peer, pdata)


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
					autonomie.fire_out(def)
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
	if (Net.states[peer]["pos"] as Vector3).distance_to(def["pos"]) > PICKUP_RANGE or not _reaches(peer, (def["pos"] as Vector3) + Vector3(0, 0.08, 0)):
		return
	var inv: Array = pdata["items"]
	if autonomie.use_placed(peer, pdata, item_id, def):   # groupe, parcelle, collet, pompe, poêle
		return
	match def["type"]:
		"chevreuil":
			_butcher(peer, pdata, item_id, def)
		"collecteur":
			if float(def["etat"].get("q", 0)) < 1.0:
				Net.notify(peer, "Le seau est à sec.")
				return
			for it: Dictionary in inv:
				if it["type"] in ["bouteille", "casserole", "jerrican", "eau", "casserole_eau", "jerrican_eau", "soupe", "ragout"] and _fill(it, "pluie"):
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


## Un chevreuil abattu, trop lourd pour être emporté : il se dépèce sur place, une lame à la main
## ou dans le sac. Six morceaux de viande, du sang jusqu'aux coudes. Un jour et demi après, il
## n'y a plus rien à en tirer.
func _butcher(peer: int, pdata: Dictionary, item_id: int, def: Dictionary) -> void:
	var inv: Array = pdata["items"]
	if time > float(def["etat"].get("frais", INF)):
		Net.notify(peer, "Il est trop avancé. Rien à en tirer.")
		_remove_world_item(item_id)
		return
	var lame := {}
	for it: Dictionary in inv:
		if "coupe" in Items.TYPES[it["type"]].get("outil", []):
			lame = it
			break
	if lame.is_empty():
		Net.notify(peer, "Il faudrait une lame pour le dépecer.")
		return
	_remove_world_item(item_id)
	for i in Faune.VIANDE_CHEVREUIL:
		_give(pdata, "viande", Items.new_state("viande", time), peer)
	Hygiene.stain(pdata["corps"], pdata["items"], Hygiene.SANG_TUE)
	Net.notify(peer, "Tu le dépèces. C'est long, et ça ne s'oublie pas.")
	_changed(peer, pdata)


# --- La station des eaux : le générateur, la cuve, la fin ---

func _generator_runs(pos: Vector3) -> bool:
	var b := Layout.building_at(pos)
	return not b.is_empty() and b["kind"] == "station" and float(flags.get("generateur", 0.0)) > time


## Se servir d'un meuble particulier : "generateur" (y verser de l'essence), "cuve" (y verser le remède).
func use_furniture(peer: int, type: String) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or not _near_furniture(Net.states[peer]["pos"], type, peer):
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
	if habitants.talk(peer, pdata, a):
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


## F sur un habitant : lui tendre ce qu'on tient dans la main ; les mains vides, lui faire signe.
## Il prend, refuse, rend quelque chose ou dit ce qu'il sait (sim/survivors.gd).
func offer(peer: int, actor_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"] or not pop.actors.has(actor_id) or not Net.states.has(peer):
		return
	var a: Dictionary = pop.actors[actor_id]
	if a["kind"] != "civil" or a["mode"] == "dead" or (a["pos"] as Vector3).distance_to(Net.states[peer]["pos"]) > 3.2:
		return
	if not _reaches(peer, (a["pos"] as Vector3) + Vector3(0, 1.2, 0)):
		return
	habitants.offer(peer, pdata, a)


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

# --- Les meubles : fouiller, prendre, ranger ---

var _sessions: Dictionary = {}   # id réseau -> {key, t, vus} : qui fouille quel meuble, et ce qu'il y a déjà vu
var _froids: Array = []          # numéros des meubles qui gardent au froid


## À la création du monde : chaque objet rangé reçoit son numéro et son état.
func _fill_stores(rangement: Dictionary) -> void:
	for key: int in rangement:
		var contenu := []
		for e: Dictionary in rangement[key]:
			e["uid"] = next_id
			next_id += 1
			e["etat"] = Items.new_state(e["type"], time)
			if e["type"] == "livre":
				e["etat"]["livre"] = Recipes.random_book(rng)
			if e.has("plus"):
				(e["etat"] as Dictionary).merge(e["plus"], true)    # une clé : ce qu'elle ouvre
				e.erase("plus")
			contenu.append(e)
		stores[key] = contenu


## Les meubles d'un bâtiment qui contiennent quelque chose.
func _store_keys(building_id: int) -> Array:
	var out := []
	for i in Layout.furniture(Layout.building(building_id)).size():
		if stores.has(Layout.store_key(building_id, i)):
			out.append(Layout.store_key(building_id, i))
	return out


## Le meuble, la voiture ou le corps qui porte ce numéro : {b, f, genre}, ou {} s'il n'y a rien
## à ouvrir. Un corps se fouille tant qu'il gît : qu'il se relève, et c'est fini.
func _meuble(key: int) -> Dictionary:
	if key < Layout.CORPS:
		var m := Layout.store_at(key)
		if not m.is_empty() and autos.has(key):
			m = {"b": {}, "f": Net.car_now(key), "genre": m["genre"]}    # elle a roulé : son coffre est là où elle est
		if not m.is_empty() and meubles.has(key):
			m = {"b": m["b"], "f": Net.furniture_now(key)["f"], "genre": m["genre"]}    # il a été poussé : il s'ouvre là où il est
		return m
	var a: Dictionary = pop.actors.get(key - Layout.CORPS, {})
	if a.is_empty() or a["mode"] != "dead" or not a["kind"] in ["zombie", "civil"]:
		return {}
	var pos: Vector3 = a["pos"]
	return {"b": {}, "f": {"type": "corps", "size": Vector3(0.7, 0.3, 0.7), "pos": Vector3(pos.x, 0.15, pos.z)},
		"genre": "depouille" if a.get("joueur", false) else "corps"}


## Ce qu'un mort a sur lui se décide la première fois qu'on le fouille, selon ce qu'il était :
## l'endroit où il vivait ou travaillait, ou la route pour ceux qui sont arrivés de loin.
func _fill_corpse(key: int) -> void:
	var a: Dictionary = pop.actors.get(key - Layout.CORPS, {})
	if a.is_empty():
		return
	var chez := Layout.building(int(a.get("home", -1)))
	var quoi := Containers.corpse_kind(str(chez.get("kind", "")), a.get("joueur", false))
	var contenu := {key: Containers.corpse_loot(quoi, rng)}
	_fill_stores(contenu)
	# Ce qu'il portait de son vivant (sim/survivors.gd) : ce qu'il avait rapporté, ce qu'on lui avait donné.
	for e: Dictionary in a.get("sac", []):
		_stow(key, e["type"], e.get("etat", {}))
	a["sac"] = []
	# Sa clé : celle de chez lui, ou du commerce où il travaillait.
	var cle := Locks.corpse_key(a, graine)
	if not cle.is_empty():
		_stow(key, "cle", cle)


## Range un objet neuf dans un meuble (ou une voiture, un corps), s'il y a de la place.
func _stow(key: int, type: String, plus := {}) -> bool:
	var m := _meuble(key)
	if m.is_empty():
		return false
	if not stores.has(key):
		stores[key] = []
	var spot := Containers.find_spot(m["genre"], stores[key], type)
	if spot.is_empty():
		return false
	var e := {"uid": next_id, "type": type, "etat": Items.new_state(type, time)}
	next_id += 1
	(e["etat"] as Dictionary).merge(plus, true)
	e.merge(spot)
	(stores[key] as Array).append(e)
	return true


## À la création du monde, après tout le reste (le butin d'avant ne change pas) : les clés
## rangées chez les gens, celle de la maison des joueurs pendue près de leur porte, et les
## rares armes à feu avec leurs munitions.
func _rare_loot() -> void:
	for plan: Dictionary in Locks.key_plan(graine):
		for key: int in plan["meubles"]:
			if _stow(key, "cle", plan["etat"]):
				break
	for plan: Dictionary in Firearms.loot_plan(graine):
		for key: int in plan["meubles"]:
			if _stow(key, plan["type"], plan.get("etat", {})):
				break
	_add_world_item(next_id, "cle", Locks.home_key_spot(), Locks.door_key(Layout.PLAYER_HOME))
	next_id += 1


## Les corps disparus (pourris, relevés puis partis) n'ont plus rien à garder.
func _forget_corpses() -> void:
	for key: int in stores.keys():
		if key >= Layout.CORPS and not pop.actors.has(key - Layout.CORPS):
			stores.erase(key)
			fouilles.erase(key)


## La voiture que vise un coup, si elle est fermée à clé et encore entière : son numéro, ou -1.
func _car_aimed(state: Dictionary, portee: float) -> int:
	var feet: Vector3 = state["pos"]
	var yaw: float = state["yaw"]
	var devant := Vector3(-sin(yaw), 0, -cos(yaw))
	for key: int in Layout.vehicles():
		var f: Dictionary = Net.car_now(key)
		if absf((f["pos"] as Vector3).x - feet.x) > 6.0 or cars.has(key) or not Containers.car_locked(f["type"], key, graine):
			continue
		# Le coup porte s'il atteint le volume de la voiture, droit devant.
		if Containers.distance(f, feet + devant * minf(portee, 1.2)) < 0.25 and Containers.distance(f, feet) < portee:
			return key
	return -1


## Briser la vitre d'une voiture fermée : ça s'entend aussi loin qu'une fenêtre, et à main nue
## on s'y coupe.
func _smash_car(peer: int, pdata: Dictionary, key: int) -> void:
	cars[key] = true
	var ou: Vector3 = Net.car_now(key)["pos"]
	noise(ou, Windows.BRUIT_BRIS)
	Net.broadcast_world_event("vitre", ou, {"voiture": key})
	_trip_car_alarm(key)
	if autos.has(key):
		_car_changed(key)
	if Grid.striking(pdata["items"]).is_empty() and rng.randf() < 0.5 * Traits.factor(pdata["profil"], "coupure"):
		Net.notify(peer, "La vitre cède, et t'ouvre la main.")
		_glass_cut(peer, pdata, "main_d")
	else:
		Net.notify(peer, "La vitre vole en éclats.")
		_wear_weapon(peer, pdata)


var _forces: Dictionary = {}    # numéro de voiture -> efforts déjà faits sur sa portière (rien n'en reste après une relance)


## Forcer la portière d'une voiture fermée à clé, un levier en main (Containers.LEVIERS) : un
## effort à la fois, à la cadence de l'hôte, chacun grince. Au dernier, elle s'ouvre : moins de
## bruit qu'une vitre brisée, mais du temps passé le dos tourné à la rue.
func force_car(peer: int, key: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"] or not Net.states.has(peer) or not Layout.vehicles().has(key):
		return
	var f: Dictionary = Net.car_now(key)
	var pos: Vector3 = Net.states[peer]["pos"]
	if Containers.distance(f, pos) > Containers.PORTEE:
		return
	var outil := _held_where(pdata["items"], func(type: String) -> bool: return Containers.levers(type))
	if outil.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(_ouvrage.get(peer, -9000)) < int(Containers.lever_delay(outil["type"], _nail_skill(pdata)) * 1000.0):
		return
	_ouvrage[peer] = now
	if cars.has(key) or not Containers.car_locked(f["type"], key, graine):
		Net.notify(peer, "Elle n'est pas fermée.")
		if not _car(key).is_empty():
			_car_changed(key)    # chacun le sait désormais : F y fait monter
		return
	var r: Dictionary = Containers.force_car(int(_forces.get(key, 0)))
	_forces[key] = int(r["efforts"])
	noise(f["pos"], Containers.BRUIT_FORCE * Traits.factor(pdata["profil"], "bruit"))
	Net.broadcast_world_event("force", f["pos"], {"voiture": key, "cede": r["cede"]})
	Mood.busy(pdata["corps"])
	if r["cede"]:
		_forces.erase(key)
		cars[key] = true
		Net.notify(peer, "La serrure cède. La portière s'ouvre.")
		_practice(peer, pdata, "force", float(Skills.GAIN.get("geste", 0.0)) * 4.0)
		_trip_car_alarm(key)
		if not _car(key).is_empty():
			_car_changed(key)
		save()


## Ouvrir un meuble. Il faut être dans le bâtiment, tout près. Ça s'entend, et ce qu'il
## contient ne se découvre que peu à peu (voir _search_stores).
func open_store(peer: int, key: int) -> void:
	var pdata := _alive(peer)
	var m := _meuble(key)
	if pdata.is_empty() or m.is_empty() or not Net.states.has(peer) or pdata["dort"]:
		return
	var pos: Vector3 = Net.states[peer]["pos"]
	# Un meuble s'ouvre de l'intérieur du bâtiment ; une voiture, un corps : d'où l'on est.
	if not (m["b"] as Dictionary).is_empty() and not Layout.inside(m["b"], pos):
		return
	if Containers.distance(m["f"], pos) > Containers.PORTEE:
		return
	if key >= Layout.CORPS and not _reaches(peer, (m["f"]["pos"] as Vector3) + Vector3(0, 0.3, 0)):
		return    # un corps de l'autre côté du mur
	if m["f"].get("casse", false):
		# Brisé par les morts : ce qu'il contenait est par terre, il n'y a plus rien à ouvrir.
		_spill_store(key, m["f"]["pos"])
		Net.notify(peer, "Il est en morceaux.")
		return
	if Containers.car_locked(m["genre"], key, graine) and not cars.has(key):
		Net.notify(peer, "Elle est fermée à clé.")
		return
	if not stores.has(key):
		stores[key] = []
		if key >= Layout.CORPS:
			_fill_corpse(key)
	var vus := {}
	if fouilles.has(key):
		for e: Dictionary in stores[key]:
			vus[int(e["uid"])] = true
	if key >= Layout.CORPS:
		Hygiene.stain(pdata["corps"], pdata["items"], Hygiene.SANG_FOUILLE)    # on ne retourne pas un cadavre sans s'en mettre sur les mains
	_sessions[peer] = {"key": key, "t": -Containers.OUVERTURE, "vus": vus}
	_show(peer, pdata)    # les autres le voient penché sur le meuble, porte ouverte
	noise(pos, float(Containers.MEUBLES[m["genre"]]["bruit"]) * Traits.factor(pdata["profil"], "bruit"))
	Net.broadcast_world_event("fouille", m["f"]["pos"], {"genre": m["genre"]})
	_send_store(peer)


func close_store(peer: int) -> void:
	if _sessions.erase(peer):
		Net.send_store(peer, {})
		var pdata := _data_of(peer)
		if not pdata.is_empty():
			_show(peer, pdata)


## Le meuble que ce joueur a ouvert : {key, genre, contenu, vus, pdata}, ou {} s'il n'en a pas
## (ou plus : mort, endormi, trop loin).
func _store_of(peer: int) -> Dictionary:
	if not _sessions.has(peer):
		return {}
	var s: Dictionary = _sessions[peer]
	var key := int(s["key"])
	var pdata := _alive(peer)
	var m := _meuble(key)
	if pdata.is_empty() or m.is_empty() or pdata["dort"] or not Net.states.has(peer) \
			or Containers.distance(m["f"], Net.states[peer]["pos"]) > Containers.PORTEE_MAX:
		close_store(peer)
		return {}
	return {"key": key, "genre": m["genre"], "contenu": stores[key], "vus": s["vus"], "pdata": pdata}


## Dit au joueur ce qu'il voit du meuble ouvert : seulement ce qu'il a déjà découvert.
func _send_store(peer: int) -> void:
	if not _sessions.has(peer):
		Net.send_store(peer, {})
		return
	var s: Dictionary = _sessions[peer]
	var key := int(s["key"])
	var visibles := []
	for e: Dictionary in stores[key]:
		if s["vus"].has(int(e["uid"])):
			visibles.append(e.duplicate(true))
	var reste: bool = visibles.size() < (stores[key] as Array).size() or float(s["t"]) < 0.0
	if not reste:
		fouilles[key] = true
	Net.send_store(peer, {"key": key, "genre": _meuble(key).get("genre", "corps"), "items": visibles, "reste": reste})


## Le contenu d'un meuble a changé : tous ceux qui l'ont ouvert le voient.
func _store_changed(key: int) -> void:
	for peer in _sessions.keys():
		if int(_sessions[peer]["key"]) == key:
			_send_store(peer)


## La fouille avance : un objet de plus se découvre toutes les demi-secondes, plus lentement
## à tâtons dans le noir, plus vite pour qui a l'habitude. S'éloigner referme le meuble.
func _search_stores(delta: float) -> void:
	for peer in _sessions.keys():
		if not Net.players.has(peer):
			_sessions.erase(peer)
			continue
		var m := _store_of(peer)
		if m.is_empty():
			continue
		var s: Dictionary = _sessions[peer]
		var cache := {}
		for e: Dictionary in m["contenu"]:
			if not s["vus"].has(int(e["uid"])):
				cache = e
				break
		var avant := float(s["t"])
		if cache.is_empty() and avant >= 0.0:
			# Tout est vu (ou ce qui restait caché a été emporté entre-temps).
			if not fouilles.has(m["key"]):
				_send_store(peer)
			continue
		s["t"] = avant + delta
		if avant < 0.0:
			# Le temps d'ouvrir. Un meuble vide ou déjà fouillé se montre alors d'un coup.
			if float(s["t"]) >= 0.0 and cache.is_empty():
				_send_store(peer)
			continue
		if float(s["t"]) >= Containers.search_delay(_gropes(peer), Traits.factor(m["pdata"]["profil"], "fouille") * Skills.factor(_skills(m["pdata"]), "fouille", "fouille")):
			s["t"] = 0.0
			_practice(peer, m["pdata"], "fouille", float(Skills.GAIN["fouille"]))
			Mood.busy(m["pdata"]["corps"])
			s["vus"][int(cache["uid"])] = true
			_send_store(peer)


## Vrai si ce joueur fouille à tâtons : la nuit, sans courant (ou dans une ruine), sans lampe
## allumée ni feu à côté de lui.
func _gropes(peer: int) -> bool:
	var pos: Vector3 = Net.states[peer]["pos"]
	var b := Layout.building_at(pos)
	var courant: bool = not b.is_empty() and autonomie.has_power(int(b["id"]))
	var lampe := false
	for autre in Net.players:
		if light_on(autre) and Net.states.has(autre) and (Net.states[autre]["pos"] as Vector3).distance_to(pos) < 5.0:
			lampe = true
	return Containers.is_dark(Clock.daylight(time), courant, lampe, _near_fire(pos))


## Prendre dans le meuble ouvert. "slot" : "poche" (à la case demandée), "main", "main2",
## "porte" (l'enfiler), ou "auto" (là où il y a de la place, comme en ramassant). Deux joueurs
## sur le même meuble : le premier servi, l'autre voit l'objet disparaître.
func store_take(peer: int, uid: int, slot: String, x: int, y: int, rot: bool, dans: int, poche: int) -> void:
	var m := _store_of(peer)
	if m.is_empty():
		return
	var contenu: Array = m["contenu"]
	var e := Containers.find(contenu, uid)
	if e.is_empty() or not m["vus"].has(uid):
		_send_store(peer)
		return
	var pdata: Dictionary = m["pdata"]
	var inv: Array = pdata["items"]
	var type: String = e["type"]
	# Dans un commerce, tant que la vie est normale, ce qui est en rayon se paie.
	var prix := int(Items.TYPES[type].get("prix", 0)) if e.get("vente", false) and phase == "normal" else 0
	if prix > int(pdata["argent"]):
		Net.notify(peer, "%s : %d €. Tu n'as pas assez." % [Items.nom(type), prix])
		return
	var etat: Dictionary = e.get("etat", {})
	var dedans: Array = etat.get("contenu", [])
	var entry := {"uid": uid, "type": type, "slot": "poche", "dans": Grid.PANTALON, "poche": 0, "x": 0, "y": 0, "rot": false, "etat": etat}
	if slot == "poche" and dedans.is_empty():
		if not Grid.can_place(inv, type, dans, poche, x, y, rot):
			return
		entry.merge({"dans": dans, "poche": poche, "x": x, "y": y, "rot": rot}, true)
	elif Grid.MAINS.has(slot):
		var refus_main := Grid.hand_error(inv, type, slot)
		if refus_main != "":
			Net.notify(peer, refus_main)
			return
		entry["slot"] = slot
	elif slot == "porte" and Grid.wear_error(inv, entry) == "":
		entry["slot"] = "porte"
	elif not Grid.place_new(inv, entry, not dedans.is_empty()):
		Net.notify(peer, "Plus de place : ni poche, ni main libre.")
		return
	etat.erase("contenu")
	contenu.erase(e)
	inv.append(entry)
	Grid.unpack(inv, uid, dedans)
	if prix > 0:
		pdata["argent"] = int(pdata["argent"]) - prix
		Net.notify(peer, "%s : %d €. Il te reste %d €." % [Items.nom(type), prix, int(pdata["argent"])])
	noise(Net.states[peer]["pos"], Containers.BRUIT_GESTE * Traits.factor(pdata["profil"], "bruit"))
	_store_changed(int(m["key"]))
	_changed(peer, pdata)
	if prix <= 0:
		habitants.theft(peer, int(m["key"]))    # chez des vivants, se servir se paie autrement


## Ranger dans le meuble ouvert un objet qu'on porte. "poche" : le compartiment visé, case x, y ;
## -1, ou si la place est prise par quelque chose qu'on n'a pas encore vu : là où ça tient.
## Un sac y va avec ce qu'il contient.
func store_put(peer: int, uid: int, poche: int, x: int, y: int, rot: bool) -> void:
	var m := _store_of(peer)
	if m.is_empty():
		return
	var pdata: Dictionary = m["pdata"]
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty():
		return
	var contenu: Array = m["contenu"]
	var spot := {"poche": poche, "x": x, "y": y, "rot": rot}
	if not Containers.can_place(m["genre"], contenu, it["type"], poche, x, y, rot):
		spot = Containers.find_spot(m["genre"], contenu, it["type"], Grid.AUCUN, poche)
	if spot.is_empty():
		Net.notify(peer, "Ça ne rentre pas là-dedans.")
		return
	var etat: Dictionary = it.get("etat", {})
	var dedans := Grid.pack(inv, uid)
	if not dedans.is_empty():
		etat["contenu"] = dedans
	inv.erase(it)
	var e := {"uid": uid, "type": it["type"], "etat": etat}
	e.merge(spot)
	contenu.append(e)
	for autre in _sessions:
		if int(_sessions[autre]["key"]) == int(m["key"]):
			_sessions[autre]["vus"][uid] = true
	noise(Net.states[peer]["pos"], Containers.BRUIT_GESTE * Traits.factor(pdata["profil"], "bruit"))
	_store_changed(int(m["key"]))
	_changed(peer, pdata)


## Déplacer un objet à l'intérieur du meuble ouvert.
func store_move(peer: int, uid: int, poche: int, x: int, y: int, rot: bool) -> void:
	var m := _store_of(peer)
	if m.is_empty():
		return
	var e := Containers.find(m["contenu"], uid)
	if e.is_empty() or not m["vus"].has(uid) or not Containers.can_place(m["genre"], m["contenu"], e["type"], poche, x, y, rot, uid):
		return
	e.merge({"poche": poche, "x": x, "y": y, "rot": rot}, true)
	_store_changed(int(m["key"]))


## Les frigos : tant qu'il y a du courant, ce qui s'y trouve se garde bien plus longtemps ;
## sans courant, porte fermée, ça tourne un peu plus vite qu'à l'air libre.
func _keep_cold(dt: float) -> void:
	if _froids.is_empty():
		for b: Dictionary in Layout.buildings():
			var meubles := Layout.furniture(b)
			for i in meubles.size():
				if Containers.is_cold(Containers.genre(meubles[i])):
					_froids.append(Layout.store_key(int(b["id"]), i))
	for key: int in _froids:
		if stores.has(key) and not (stores[key] as Array).is_empty():
			var courant: bool = autonomie.has_power(key / 100)   # le réseau, ou un groupe branché sur ce bâtiment
			Containers.preserve(Layout.store_at(key)["genre"], stores[key], dt, courant)


# --- Blessures et soins (les règles sont dans sim/wounds.gd) ---

const CARE_RANGE := 3.0          # distance pour soigner quelqu'un d'autre

## Les joueurs vivants à portée de soin : id réseau -> {nom, corps: {plaies, antidouleur}}.
## Envoyé à chacun avec sa fiche, pour qu'il voie les blessures de ceux qu'il peut soigner.
func _patients_near(peer: int) -> Dictionary:
	var out := {}
	if not Net.states.has(peer):
		return out
	var ici: Vector3 = Net.states[peer]["pos"]
	for autre in Net.players:
		if autre == peer or not Net.states.has(autre):
			continue
		var pd := _alive(autre)
		if pd.is_empty() or (Net.states[autre]["pos"] as Vector3).distance_to(ici) > CARE_RANGE:
			continue
		out[autre] = {"nom": Net.players[autre]["name"], "corps": {"plaies": pd["corps"]["plaies"], "antidouleur": pd["corps"]["antidouleur"]}}
	return out


## Fiche de celui qu'on veut soigner : soi (cible = soi ou 0), ou un joueur vivant tout près.
func _patient(peer: int, cible: int) -> Dictionary:
	if cible == 0 or cible == peer:
		return _alive(peer)
	var pd := _alive(cible)
	if pd.is_empty() or not Net.states.has(peer) or not Net.states.has(cible):
		return {}
	if (Net.states[peer]["pos"] as Vector3).distance_to(Net.states[cible]["pos"]) > CARE_RANGE:
		return {}
	if not _reaches(peer, (Net.states[cible]["pos"] as Vector3) + Vector3(0, 1.0, 0)):
		return {}    # on ne soigne pas à travers un mur
	return pd


## Soigner une partie du corps ("part") avec un objet de son inventaire : nettoyer, panser,
## recoudre, poser une attelle, donner un comprimé. "cible" : l'id réseau de celui qu'on
## soigne (soi-même, ou un joueur à portée de main).
func care(peer: int, uid: int, part: String, cible: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty():
		return
	var patient := _patient(peer, cible)
	if patient.is_empty():
		Net.notify(peer, "Il faut être tout près pour le soigner.")
		return
	var autre := not is_same(patient, pdata)
	var soin: Dictionary = Wounds.care_of(it["type"], it["etat"])
	if soin.is_empty():
		Net.notify(peer, "Ça ne soigne rien.")
		return
	var r: Dictionary = Wounds.treat(patient["corps"], part, soin, {"soigneur": pdata["profil"], "autre": autre, "rng": rng, "adresse": _care_skill(pdata, soin)})
	if not r["ok"]:
		Net.notify(peer, r["msg"])
		return
	if soin.get("action", "") != "avaler":
		_practice(peer, pdata, "couture" if soin.get("action", "") == "recoudre" else "secours", float(Skills.GAIN["soin_autre" if autre else "soin"]))
	if r.get("antibio", false):
		Body.antibiotics(patient["corps"])
	_consume(inv, it)
	for type: String in r["rend"]:
		_give(pdata, type, {}, peer)
	if r["msg"] != "":
		Net.notify(peer, r["msg"])
	if autre:
		Net.notify(cible, "%s te soigne." % Net.players[peer]["name"])
		_changed(cible, patient)
	_changed(peer, pdata)


## Défaire un soin, sans objet : "pansement" (on récupère des bandes sales), "eclat" (ôter un
## éclat de verre), "attelle" (on la récupère).
func uncare(peer: int, quoi: String, part: String, cible: int) -> void:
	var pdata := _alive(peer)
	var patient := _patient(peer, cible)
	if pdata.is_empty() or patient.is_empty():
		return
	var r := {}
	match quoi:
		"pansement":
			r = Wounds.undress(patient["corps"], part)
		"eclat":
			r = Wounds.extract(patient["corps"], part)
		"attelle":
			r = Wounds.unsplint(patient["corps"], part)
		_:
			return
	Net.notify(peer, r["msg"])
	if not r["ok"]:
		return
	for type: String in r["rend"]:
		_give(pdata, type, {}, peer)
	if not is_same(patient, pdata):
		_changed(cible, patient)
	_changed(peer, pdata)


## Ce que les blessures annoncent au fil du temps : "plaie_infectee:bras_g", etc.
func _wound_event(peer: int, ev: String) -> void:
	var morceaux := ev.split(":")
	if morceaux.size() != 2 or not Wounds.NOMS.has(morceaux[1]):
		return
	var nom: String = Wounds.NOMS[morceaux[1]]
	match morceaux[0]:
		"plaie_infectee":
			Net.notify(peer, "%s : la plaie est rouge et chaude." % nom)
		"plaie_guerie":
			Net.notify(peer, "%s : c'est guéri." % nom)
		"pansement_sale":
			Net.notify(peer, "%s : le pansement est sale." % nom)
		"plaie_rouverte":
			Net.notify(peer, "%s : la plaie s'est rouverte." % nom)
	_send_status(peer)


## Les petits accidents : se brûler en restant collé au feu, se tordre la cheville en courant
## trop chargé. Appelé à chaque minute de jeu.
func _hazards(peer: int, pdata: Dictionary) -> void:
	if not Net.states.has(peer):
		return
	var pos: Vector3 = Net.states[peer]["pos"]
	var corps: Dictionary = pdata["corps"]
	for id in items:
		var def: Dictionary = items[id]
		if def["type"] == "feu" and Vector2(def["pos"].x - pos.x, def["pos"].z - pos.z).length() < 0.45:
			var pied := "pied_g" if rng.randf() < 0.5 else "pied_d"
			if rng.randf() >= float(Wounds.cover(pdata["items"], pied)["protege"]):
				Wounds.burn(corps, pied, rng.randf_range(0.2, 0.5), pdata["profil"])
				Net.notify(peer, "Tu as le pied dans les braises !")
				_changed(peer, pdata)
			break
	var vitesse: float = Net.states[peer]["speed"]
	var charge := Body.burden(Grid.felt_weight(pdata["items"]), pdata["profil"])
	if vitesse > 4.5 and charge > 0.6 and rng.randf() < 0.004 * charge:
		var cheville := "pied_g" if rng.randf() < 0.5 else "pied_d"
		Wounds.add(corps, cheville, "entorse", rng.randf_range(0.3, 0.7), pdata["profil"])
		Net.notify(peer, "Ta cheville a tourné sous le poids.")
		_changed(peer, pdata)


## Frapper un mort à poings nus : on s'y abîme la main, et parfois ses dents entament la peau.
func _fist_risk(peer: int, pdata: Dictionary) -> void:
	if Items.is_weapon(weapon_of(pdata)):
		return
	var tire := rng.randf() / Skills.factor(_skills(pdata), "poings", "blessure")   # qui sait frapper s'abîme moins
	if tire >= 0.08:
		return
	if rng.randf() < float(Wounds.cover(pdata["items"], "main_d")["protege"]):
		Wounds.scuff(pdata["items"], "main_d")
		return
	if tire < 0.02:
		var w: Dictionary = Wounds.add(pdata["corps"], "main_d", "egratignure", 0.4, pdata["profil"])
		pdata["corps"]["expo"].append({"reste": Body.EXPOSURE_WINDOW, "chance": Body.SCRATCH_CHANCE, "plaie": int(w["id"]), "genre": "griffure"})
		Net.notify(peer, "Tes jointures ont heurté ses dents.")
	else:
		Wounds.add(pdata["corps"], "main_d", "contusion", 0.35, pdata["profil"])
		Net.notify(peer, "Tu t'es fait mal à la main en frappant.")
	_changed(peer, pdata)


# --- Savoir-faire et moral (les règles sont dans sim/skills.gd et sim/mood.gd) ---

const MORTS_PRES := 12.0          # distance à laquelle un mort fait peur
const CORPS_PRES := 8.0           # distance à laquelle un cadavre pèse
const COMPAGNIE := 12.0           # distance à laquelle on n'est plus seul
const TEMOIN := 10.0              # distance à laquelle on voit mourir quelqu'un
const CHAUD_HEURES := 2.0         # un plat sorti du feu reste chaud ce temps-là


## Le savoir d'un joueur (complété si la fiche vient d'avant les savoir-faire).
func _skills(pdata: Dictionary) -> Dictionary:
	if not pdata.has("savoir"):
		pdata["savoir"] = Skills.new_skills(pdata.get("profil", {}))
	return pdata["savoir"]


## Le savoir-faire qu'exerce ce que le joueur a en main.
func _weapon_skill(pdata: Dictionary) -> String:
	var type := weapon_of(pdata)
	return Skills.weapon_skill(type, Items.is_weapon(type), Items.has_tool(type, "coupe"))


## Le joueur vient de pratiquer : il apprend, et le sent parfois.
func _practice(peer: int, pdata: Dictionary, id: String, quantite: float) -> void:
	var r: Dictionary = Skills.practice(_skills(pdata), id, quantite, pdata["profil"])
	if r["progres"] != "":
		Net.notify(peer, r["progres"])
		_send_status(peer)


## Ce que l'habitude ajoute à un soin : celle de soigner, et pour recoudre celle de l'aiguille.
func _care_skill(pdata: Dictionary, soin: Dictionary) -> float:
	var savoir := _skills(pdata)
	if soin.get("action", "") == "recoudre":
		return (Skills.factor(savoir, "secours", "soin") + Skills.factor(savoir, "couture", "soin")) / 2.0
	return Skills.factor(savoir, "secours", "soin")


## Combien de morts debout (ou rampants) se trouvent tout près.
func _zombies_near(pos: Vector3, rayon: float) -> int:
	var n := 0
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		if a["kind"] == "zombie" and a.get("mode", "") != "dead" and (a["pos"] as Vector3).distance_to(pos) < rayon:
			n += 1
	return n


## Combien de cadavres gisent tout près (habitants morts, pas encore relevés).
func _corpses_near(pos: Vector3, rayon: float) -> int:
	var n := 0
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		if a["kind"] == "civil" and a.get("mode", "") == "dead" and (a["pos"] as Vector3).distance_to(pos) < rayon:
			n += 1
	return n


## Ce qui entoure le joueur, pour son moral (voir Mood.update).
func _mood_context(peer: int, pdata: Dictionary) -> Dictionary:
	var pos: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Layout.player_spawn(Net.spawn_rank(peer))
	var b := Layout.building_at(pos)
	var dedans := not b.is_empty() and not ruins.has(int(b.get("id", -1)))
	var compagnie := false
	for autre in Net.players:
		if autre != peer and Net.states.has(autre) and not Net.players[autre]["dead"] \
				and (Net.states[autre]["pos"] as Vector3).distance_to(pos) < COMPAGNIE:
			compagnie = true
	var animal: Dictionary = pop.pet_of(Net.players[peer]["name"])
	if not animal.is_empty() and (animal["pos"] as Vector3).distance_to(pos) < COMPAGNIE:
		compagnie = true
	var feu := _near_fire(pos)
	var officielle: bool = phase in ["normal", "annonce", "bombardement"]   # ensuite, plus personne n'émet de musique
	return {
		"morts": _zombies_near(pos, MORTS_PRES), "corps": _corpses_near(pos, CORPS_PRES),
		"noir": Net.states.has(peer) and _gropes(peer) and not pdata["dort"],
		"sang": Body.bleeding(pdata["corps"]), "seul": not compagnie, "compagnie": compagnie,
		"sale": Hygiene.gloom_level(pdata["corps"]),
		"pluie": meteo == "pluie" and not dedans, "dedans": dedans, "feu": feu,
		"musique": officielle and _hears_radio(peer), "lecture": str(pdata.get("lit", "")) != "",
		"dort": pdata["dort"], "lit_sec": pdata["dort"] and dedans and float(pdata["corps"]["mouille"]) < 0.15 and _near_furniture(pos, "lit"),
		"profile": pdata["profil"],
	}


## Chaque minute de jeu : le moral bouge, la lecture avance, le corps apprend ce qu'il fait
## (courir, porter, se glisser), et ce qu'on ne pratique plus s'érode.
func _mind(peer: int, pdata: Dictionary, dt: float) -> void:
	var corps: Dictionary = pdata["corps"]
	var savoir := _skills(pdata)
	var ctx := _mood_context(peer, pdata)
	var avant := Mood.words(corps, pdata["profil"])
	Mood.update(corps, dt, ctx)
	Skills.erode(savoir, dt, pdata["profil"])
	_read_on(peer, pdata, dt)
	if Net.states.has(peer) and not pdata["dort"]:
		var etat: Dictionary = Net.states[peer]
		var vitesse: float = etat["speed"]
		var minutes := dt / 60.0
		if vitesse > 4.5:
			_practice(peer, pdata, "endurance", float(Skills.GAIN["endurance"]) * minutes)
		if vitesse > 0.8:
			var charge := Body.burden(Grid.felt_weight(pdata["items"]), pdata["profil"])
			if charge >= 0.25:
				_practice(peer, pdata, "force", float(Skills.GAIN["force"]) * minutes * minf(charge, 1.0))
			if etat.get("crouch", false):
				_practice(peer, pdata, "discretion", float(Skills.GAIN["discretion"]) * minutes * (3.0 if int(ctx["morts"]) > 0 or _zombies_near(etat["pos"], 25.0) > 0 else 1.0))
	if Mood.words(corps, pdata["profil"]) != avant:
		_send_status(peer)


## Ceux qui voient mourir quelqu'un tout près en prennent un coup ("sauf" : celui qui meurt).
func _witnesses(pos: Vector3, quoi: String, sauf: int) -> void:
	for peer in Net.players:
		if peer == sauf or not Net.states.has(peer):
			continue
		var pdata := _alive(peer)
		if not pdata.is_empty() and (Net.states[peer]["pos"] as Vector3).distance_to(pos) < TEMOIN:
			Mood.witness(pdata["corps"], quoi, pdata["profil"])


## Un repas vient d'être pris : chaud, il réconforte ; toujours le même, froid, il pèse.
func _meal(peer: int, pdata: Dictionary, type: String, etat: Dictionary) -> void:
	var chaud := time - float(etat.get("chaud", -1.0e12)) < CHAUD_HEURES * Clock.HOUR
	var mot: String = Mood.meal(pdata["corps"], type, chaud)
	if mot != "":
		Net.notify(peer, mot)


## Allumer une cigarette : il faut du feu sur soi, ou un feu à côté.
func _smoke(peer: int, pdata: Dictionary) -> bool:
	var feu := Net.states.has(peer) and _near_fire(Net.states[peer]["pos"])
	for it: Dictionary in pdata["items"]:
		if Items.has_tool(it["type"], "feu"):
			feu = true
	if not feu:
		Net.notify(peer, "Tu n'as rien pour l'allumer.")
		return false
	Net.notify(peer, Mood.smoke(pdata["corps"], pdata["profil"]))
	if Net.states.has(peer):
		noise(Net.states[peer]["pos"], 2.0)
	return true


## Boire une rasade d'alcool fort (la même bouteille désinfecte : chaque gorgée est perdue pour les plaies).
func sip(peer: int, uid: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var it := _find(pdata["items"], uid)
	if it.is_empty() or it["type"] != "alcool":
		return
	Net.broadcast_player_event(peer, "boit")
	Net.notify(peer, Mood.drink(pdata["corps"]))
	_consume(pdata["items"], it)
	_changed(peer, pdata)


## Ouvrir ou refermer un livre. Lire prend du temps : les pages se lisent à chaque minute de
## jeu tant qu'on y voit, qu'on ne bouge pas et qu'on n'a pas trop mal (voir _read_on).
func read(peer: int, uid: int, on: bool) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	if not on:
		if pdata.has("lit"):
			pdata.erase("lit")
			_send_status(peer)
		return
	var it := _find(pdata["items"], uid)
	if it.is_empty() or not Items.TYPES[it["type"]].has("livre"):
		return
	var livre := "aubrac" if it["type"] == "notes" else str(it["etat"].get("livre", ""))
	if not Recipes.LIVRES.has(livre):
		return
	pdata["lit"] = livre
	pdata["lit_uid"] = uid
	var gene := Skills.reading_trouble(_reading_context(peer, pdata))
	if gene != "":
		Net.notify(peer, gene)
	_send_status(peer)


func _reading_context(peer: int, pdata: Dictionary) -> Dictionary:
	return {
		"dort": pdata["dort"], "sombre": Net.states.has(peer) and _reads_in_dark(peer),
		"vitesse": float(Net.states[peer]["speed"]) if Net.states.has(peer) else 0.0,
		"douleur": Wounds.pain(pdata["corps"]),
	}


## Vrai s'il fait trop sombre pour lire : la nuit sans lampe ni feu, et sans courant là où l'on est.
func _reads_in_dark(peer: int) -> bool:
	return _gropes(peer)


## La lecture avance d'une minute de jeu, si rien ne l'empêche.
func _read_on(peer: int, pdata: Dictionary, dt: float) -> void:
	var livre := str(pdata.get("lit", ""))
	if livre == "":
		return
	if _find(pdata["items"], int(pdata.get("lit_uid", -1))).is_empty() or not Recipes.LIVRES.has(livre):
		pdata.erase("lit")
		_send_status(peer)
		return
	if Skills.reading_trouble(_reading_context(peer, pdata)) != "":
		return
	var savoir := _skills(pdata)
	var pages := Skills.pages_of(Recipes.LIVRES[livre]["texte"])
	var r: Dictionary = Skills.read(savoir, livre, pages, dt, Traits.factor(pdata["profil"], "lecture"))
	if float(r["pages"]) > 0.0:
		Mood.busy(pdata["corps"], 10.0)
		if r["fini"]:
			Net.notify(peer, "Tu as tout lu. Reste à s'y mettre.")
		elif r["las"]:
			Net.notify(peer, "Les lignes se brouillent : tu as assez lu pour l'instant.")
		_send_status(peer)


# --- Meubles qu'on pousse (règles : sim/physique.gd) ---

var _pousses: Dictionary = {}     # numéro de meuble -> {id réseau -> {t (ms), dir}} : qui le pousse en ce moment
var _racle: Dictionary = {}       # numéro de meuble -> heure (ms) du dernier raclement entendu
var _trop_lourd: Dictionary = {}  # id réseau -> heure (ms) du dernier « trop lourd »

## La force d'un joueur : ses bras (blessés, ils poussent moins) et l'habitude de porter.
func _force(pdata: Dictionary) -> float:
	var bras: Dictionary = Wounds.apply({}, pdata["corps"])
	return float(bras["coup"]) * (1.0 + 0.25 * Skills.level(_skills(pdata), "force")) / Traits.factor(pdata["profil"], "combat")


## Pousser (ou tirer) le meuble qu'on regarde, tant qu'on tient la touche : la demande revient
## plusieurs fois par seconde. L'hôte le déplace dans le sens du regard, à la vitesse que
## permet son poids ; les plus lourds demandent d'être deux à pousser en même temps.
func push_furniture(peer: int, key: int, tirer: bool) -> void:
	var pdata := _alive(peer)
	var m := Net.furniture_now(key)
	if pdata.is_empty() or m.is_empty() or not Net.states.has(peer) or pdata["dort"]:
		return
	var f: Dictionary = m["f"]
	var b: Dictionary = m["b"]
	if not Physique.movable(f) or f.get("casse", false) or ruins.has(int(b["id"])):
		return
	var state: Dictionary = Net.states[peer]
	var pos: Vector3 = state["pos"]
	if not Layout.inside(b, pos) or Containers.distance(f, pos) > Physique.PORTEE:
		return
	if Grid.both_hands_taken(pdata["items"]):
		Net.notify(peer, "Tes deux mains sont prises.")
		return
	var now := Time.get_ticks_msec()
	var yaw: float = state["yaw"]
	var dir := Vector3(-sin(yaw), 0, -cos(yaw)) * (-1.0 if tirer else 1.0)
	var qui: Dictionary = _pousses.get(key, {})
	var avant := int((qui.get(peer, {}) as Dictionary).get("t", 0))
	qui[peer] = {"t": now, "dir": dir}
	_pousses[key] = qui
	for p in qui.keys():
		if now - int(qui[p]["t"]) > 600:
			qui.erase(p)
	var n := qui.size()
	var kg := Physique.weight(f)
	var force := _force(pdata)
	if n < Physique.pushers_needed(kg, force):
		if now - int(_trop_lourd.get(peer, -9000)) > 4000:
			_trop_lourd[peer] = now
			Net.notify(peer, "C'est trop lourd pour toi seul.")
		return
	var dt := clampf(float(now - avant) / 1000.0, 0.02, 0.3) if avant > 0 and now - avant < 600 else 0.1
	var fait := _move_furniture(key, dir * Physique.push_speed(kg, force, n) * dt / float(n))
	if fait > 0.0 and now - int(_racle.get(key, -9000)) > 600:
		_racle[key] = now
		noise((meubles[key]["pos"] as Vector3), Physique.push_noise(kg) * Traits.factor(pdata["profil"], "bruit"))
		Net.broadcast_world_event("racle", meubles[key]["pos"], {"kg": kg})
		_practice(peer, pdata, "force", float(Skills.GAIN["force"]) * 0.2)


## Déplace un meuble de "delta" en glissant contre les murs, les autres meubles et les gens,
## sans sortir de son bâtiment. Ce qui est posé dessus le suit. Renvoie le chemin fait (m).
func _move_furniture(key: int, delta: Vector3) -> float:
	var m := Net.furniture_now(key)
	if m.is_empty():
		return 0.0
	var b: Dictionary = m["b"]
	var f: Dictionary = m["f"]
	var size: Vector3 = f["size"]
	var pos: Vector3 = f["pos"]
	var obstacles := []
	var boites := Layout.building_boxes(b)
	var plan := Layout.furniture(b)
	for i in boites.size() - plan.size():
		obstacles.append(boites[i])
	for i in plan.size():
		var k := Layout.store_key(int(b["id"]), i)
		if k == key:
			continue
		var autre: Dictionary = Net.furniture_now(k)["f"]
		if not autre.get("casse", false):
			obstacles.append([autre["size"], autre["pos"]])
	for p in Net.states:
		if Net.players.has(p) and not Net.players[p]["dead"]:
			var pp: Vector3 = Net.states[p]["pos"]
			obstacles.append([Vector3(0.6, 1.8, 0.6), Vector3(pp.x, pp.y + 0.9, pp.z)])
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		var ap: Vector3 = a["pos"]
		if a["mode"] != "dead" and a["kind"] in ["zombie", "civil"] and absf(ap.x - pos.x) < 6.0 and absf(ap.z - pos.z) < 6.0:
			obstacles.append([Vector3(0.6, 1.8, 0.6), Vector3(ap.x, 0.9, ap.z)])
	# Un poêle, une pompe : scellés, ils arrêtent le meuble comme ils arrêtent les pieds.
	for id in items:
		if Provisions.SCELLES.has(items[id]["type"]):
			var ip: Vector3 = items[id]["pos"]
			if absf(ip.x - pos.x) < 6.0 and absf(ip.z - pos.z) < 6.0:
				obstacles.append([Items.TYPES[items[id]["type"]]["taille"], ip])
	var c: Vector3 = b["c"]
	var npos := Physique.slide(size, pos, delta, obstacles, Physique.bounds(c, float(b["w"]), float(b["d"]), Layout.WALL, size))
	var fait := (npos - pos).length()
	if fait < 0.002:
		return 0.0
	var etat: Dictionary = meubles.get(key, {"tenue": Physique.solidity(Physique.weight(f)), "casse": false})
	etat["pos"] = npos
	meubles[key] = etat
	# Ce qui était posé dessus fait le voyage.
	var poses := {}
	var haut := pos.y + size.y / 2.0
	for id in items:
		var ip: Vector3 = items[id]["pos"]
		if absf(ip.x - pos.x) <= size.x / 2.0 and absf(ip.z - pos.z) <= size.z / 2.0 and ip.y >= haut - 0.03 and ip.y < haut + 0.6:
			items[id]["pos"] = ip + (npos - pos)
			poses[id] = items[id]["pos"]
	Net.broadcast_furniture(key, etat, poses)
	return fait


## Le meuble déplacé (et encore entier) qui barre le pas d'un mort allant de "pos" vers "dir", ou -1.
func furniture_ahead(pos: Vector3, dir: Vector3) -> int:
	var q := pos + dir * 0.75
	for key: int in meubles:
		var e: Dictionary = meubles[key]
		if e.get("casse", false):
			continue
		var ep: Vector3 = e["pos"]
		if absf(ep.x - q.x) > 3.0 or absf(ep.z - q.z) > 3.0:
			continue
		var size: Vector3 = Layout.furniture_at(key)["f"]["size"]
		if absf(q.x - ep.x) < size.x / 2.0 + 0.35 and absf(q.z - ep.z) < size.z / 2.0 + 0.35:
			return key
	return -1


## Le meuble déplacé qui occupe l'endroit où l'on prend pied derrière une fenêtre, ou -1.
func furniture_on(pied: Vector3) -> int:
	for key: int in meubles:
		var e: Dictionary = meubles[key]
		if not e.get("casse", false) and Physique.blocks_landing(Layout.furniture_at(key)["f"]["size"], e["pos"], pied):
			return key
	return -1


## Les morts poussent contre un meuble : il recule d'autant moins qu'il est lourd, d'autant
## plus qu'ils sont nombreux. Coincé, il encaisse, et finit par céder. Renvoie vrai s'il cède.
func shove_furniture(key: int, dir: Vector3, n: int) -> bool:
	var m := Net.furniture_now(key)
	if m.is_empty() or not meubles.has(key) or meubles[key].get("casse", false):
		return true
	var kg := Physique.weight(m["f"])
	var voulu := Physique.shove(kg, n)
	var fait := _move_furniture(key, Vector3(dir.x, 0.0, dir.z).normalized() * voulu)
	var etat: Dictionary = meubles[key]
	noise(etat["pos"], Physique.push_noise(kg) + 4.0)
	Net.broadcast_world_event("cogne_meuble", etat["pos"], {"kg": kg})
	if fait >= voulu * 0.3:
		return false
	etat["tenue"] = float(etat["tenue"]) - Physique.shove_damage(n)
	if float(etat["tenue"]) > 0.0:
		return false
	etat["casse"] = true
	for peer in _sessions.keys():
		if int(_sessions[peer]["key"]) == key:
			close_store(peer)
	Net.broadcast_furniture(key, etat)
	Net.broadcast_world_event("meuble_casse", etat["pos"], {"kg": kg})
	_spill_store(key, etat["pos"])
	return true


## Le poids (kg) du meuble qui cale cette porte, ou 0 si rien ne la retient.
func door_blocked(door_id: int) -> float:
	if meubles.is_empty():
		return 0.0
	var porte := _door_pos(door_id)
	var best := 0.0
	for key: int in meubles:
		if key / 100 != door_id or meubles[key].get("casse", false):
			continue
		var f: Dictionary = Layout.furniture_at(key)["f"]
		if Physique.blocks_door(f["size"], meubles[key]["pos"], porte, Layout.DOOR_W):
			best = maxf(best, Physique.weight(f))
	return best


# --- Objets qu'on lance ---

var _lancers: Dictionary = {}   # id réseau -> heure (ms) du dernier lancer
var _vols: Dictionary = {}      # numéro du lancer -> {uid, type, etat, peer, de, touche}
var _vol_suivant := 0

## Lancer ce qu'on tient en main, là où l'on regarde. L'hôte fait voler l'objet (moteur
## physique) : là où il touche, il s'entend ; le verre éclate ; un objet lourd blesse un peu.
func throw_item(peer: int, uid: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or pdata["dort"]:
		return
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty() or not it["slot"] in Grid.MAINS:
		return
	var etat: Dictionary = it.get("etat", {})
	var kg := Items.weight(it["type"], etat)
	if not Physique.throwable(kg) or not Grid.contents(inv, uid).is_empty():
		drop_item(peer, uid)    # trop lourd, ou un sac plein : on le lâche
		return
	var now := Time.get_ticks_msec()
	if now - int(_lancers.get(peer, -9000)) < int(Physique.LANCER_DELAI * 1000.0):
		return
	_lancers[peer] = now
	var state: Dictionary = Net.states[peer]
	var yaw: float = state["yaw"]
	var v := Physique.throw_velocity(yaw, float(state.get("pitch", 0.0)), Physique.throw_speed(kg, _force(pdata)))
	var de: Vector3 = (state["pos"] as Vector3) + Vector3(0, 0.95 if state.get("crouch", false) else 1.5, 0) + Vector3(-sin(yaw), 0, -cos(yaw)) * 0.45
	inv.erase(it)
	_changed(peer, pdata)
	Net.broadcast_player_event(peer, "lance")
	_vol_suivant += 1
	var n := _vol_suivant
	_vols[n] = {"uid": uid, "type": it["type"], "etat": etat, "peer": peer, "de": state["pos"], "touche": false, "kg": kg}
	if Net.world == null:
		# Sans monde (tests des règles) : il retombe là où le calcul le dit.
		var portee := Physique.throw_range(v.length(), asin(clampf(v.y / maxf(v.length(), 0.01), -1.0, 1.0)), de.y)
		var sol := de + Vector3(v.x, 0, v.z).normalized() * portee
		throw_hit(n, Vector3(sol.x, 0.0, sol.z), v.length(), null)
		throw_landed(n, Vector3(sol.x, float((Items.TYPES[it["type"]]["taille"] as Vector3).y) / 2.0, sol.z))
		return
	Net.world.launch(n, it["type"], de, v, true)
	Net.broadcast_world_event("lance", de, {"n": n, "type": it["type"], "v": v})


## L'objet lancé touche quelque chose pour la première fois (annoncé par le monde de l'hôte).
func throw_hit(n: int, pos: Vector3, vitesse: float, qui: Node) -> void:
	if not _vols.has(n) or _vols[n]["touche"]:
		return
	var vol: Dictionary = _vols[n]
	vol["touche"] = true
	var type: String = vol["type"]
	var kg := float(vol["kg"])
	var casse := Physique.breaks(type, vitesse)
	noise(pos, Physique.impact_noise(type, kg, vitesse))
	Net.broadcast_world_event("impact", pos, {"type": type, "casse": casse, "metal": Physique.METAL.has(type)})
	var degats := Physique.throw_damage(kg, vitesse)
	if qui != null and degats > 0.0 and qui.has_method("hurt") and not qui.is_dead():
		qui.hurt(degats, vol["de"], 0.3, int(vol["peer"]), "torse")
	if casse:
		_vols.erase(n)
		Net.broadcast_world_event("lance_fin", pos, {"n": n})


## L'objet lancé s'est immobilisé : il redevient un objet posé, là où il est.
func throw_landed(n: int, pos: Vector3) -> void:
	if not _vols.has(n):
		return
	var vol: Dictionary = _vols[n]
	_vols.erase(n)
	if not vol["touche"]:
		noise(pos, Physique.impact_noise(vol["type"], float(vol["kg"]), 3.0))
	Net.broadcast_world_event("lance_fin", pos, {"n": n})
	_add_world_item(int(vol["uid"]), vol["type"], pos, vol["etat"])


# --- Voitures (les règles sont dans sim/vehicles.gd) ---

var _seats: Dictionary = {}       # id réseau -> numéro de la voiture où il est assis
var _commandes: Dictionary = {}   # numéro de voiture -> {gaz, volant, frein, t (ms)} : ce que fait celui qui tient le volant
var _roulent: Dictionary = {}     # numéro de voiture -> vrai tant qu'elle bouge
var _heurts: Dictionary = {}      # id réseau ou de personnage -> heure (ms) du dernier choc avec une voiture
var _car_sync := 0.0
var _car_bruit := 0.0


## La fiche d'une voiture, qu'on s'apprête à changer (elle est alors retenue), ou {}.
func _car(key: int) -> Dictionary:
	if not autos.has(key):
		var f: Dictionary = Layout.vehicles().get(key, {})
		if f.is_empty() or not Vehicles.drivable(f["type"]):
			return {}
		autos[key] = Vehicles.initial(key, f, graine)
	return autos[key]


func car_fuel(key: int) -> float:
	return autonomie.fuel(str(key))


## Les voitures qui ne sont plus à leur place : numéro -> {type, size, pos} (pour le siphon).
func cars_moved() -> Dictionary:
	var out := {}
	for key: int in autos:
		out[key] = Net.car_now(key)
	return out


## Annonce à tous l'état d'une voiture. L'aiguille d'essence se lit en mots, à bord.
func _car_changed(key: int) -> void:
	if not autos.has(key):
		return
	autos[key]["jauge"] = Vehicles.gauge(car_fuel(key))
	autos[key]["ouverte"] = not _car_shut(key)    # qui tient un levier sait qu'il n'y a plus rien à forcer
	Net.broadcast_car(key, autos[key])


## Vrai si cette voiture est encore fermée à clé.
func _car_shut(key: int) -> bool:
	var f: Dictionary = Layout.vehicles().get(key, {})
	return not f.is_empty() and Containers.car_locked(f["type"], key, graine) and not cars.has(key)


## F devant une voiture garée : monter. Le premier prend le volant ; quatre places.
func car_enter(peer: int, key: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"] or not Net.states.has(peer) or _seats.has(peer):
		return
	var car := _car(key)
	if car.is_empty() or Vehicles.distance(car, Net.states[peer]["pos"]) > Vehicles.PORTEE:
		return
	if _car_shut(key):
		if not Locks.has_key(pdata["items"], key, "voiture"):
			Net.notify(peer, "Elle est fermée à clé.")
			return
		cars[key] = true    # la clé tourne dans la portière : aucune alarme
	var siege := Vehicles.free_seat(car)
	if siege < 0:
		Net.notify(peer, "Il n'y a plus de place.")
		return
	close_store(peer)
	car["occ"][siege] = peer
	_seats[peer] = key
	Net.states[peer]["pos"] = Vehicles.seat_pos(car, siege)
	noise(car["pos"], 5.0)
	Net.broadcast_world_event("portiere", car["pos"], {})
	_car_changed(key)
	_show(peer, pdata)


## E à bord : descendre, du côté de sa portière. On ne saute pas d'une voiture lancée.
func car_leave(peer: int) -> void:
	if not _seats.has(peer):
		return
	var key := int(_seats[peer])
	var car: Dictionary = autos.get(key, {})
	if not car.is_empty() and absf(float(car.get("v", 0.0))) > 3.0:
		Net.notify(peer, "Pas à cette allure.")
		return
	var siege := Vehicles.seat_of(car, peer) if not car.is_empty() else -1
	_unseat(peer)
	if siege < 0:
		return
	var sortie := _exit_spot(car, siege)
	Net.states[peer]["pos"] = sortie
	Net.send_climb(peer, sortie, 0.35)
	noise(car["pos"], 5.0)
	Net.broadcast_world_event("portiere", car["pos"], {})


## Vrai si ce mort, là où il est, peut frapper ce joueur assis dans une voiture ; faux s'il
## n'y est pas assis, ou si le mort n'est pas contre la carrosserie (Vehicles.assailable).
func car_assault(peer: int, pos: Vector3) -> bool:
	return _seats.has(peer) and autos.has(int(_seats[peer])) and Vehicles.assailable(autos[int(_seats[peer])], pos)


## Vrai si ce joueur est assis dans une voiture.
func seated(peer: int) -> bool:
	return _seats.has(peer)


## Retire ce joueur de son siège (il descend, meurt ou quitte la partie).
func _unseat(peer: int) -> void:
	if not _seats.has(peer):
		return
	var key := int(_seats[peer])
	_seats.erase(peer)
	if autos.has(key):
		var occ: Dictionary = autos[key]["occ"]
		for siege in occ.keys():
			if int(occ[siege]) == peer:
				occ.erase(siege)
		_car_changed(key)
	var pdata := _data_of(peer)
	if not pdata.is_empty():
		_show(peer, pdata)


## F au volant : mettre ou couper le contact. Sans la clé, on cherche les fils (il faut une
## lame) : c'est affaire de savoir-faire, et de patience.
func car_ignite(peer: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not _seats.has(peer):
		return
	var key := int(_seats[peer])
	var car: Dictionary = autos.get(key, {})
	if car.is_empty() or Vehicles.seat_of(car, peer) != 0:
		return
	var now := Time.get_ticks_msec()
	if car["marche"]:
		if now - int(_ouvrage.get(peer, -9000)) < 800:
			return    # la main qui insistait sur le démarreur ne le coupe pas aussitôt
		car["marche"] = false
		_car_changed(key)
		return
	var a_la_cle: bool = Locks.has_key(pdata["items"], key, "voiture") or car.get("fils", false)
	if now - int(_ouvrage.get(peer, -9000)) < int((1.2 if a_la_cle else Vehicles.FILS_SECONDES) * 1000.0):
		return
	_ouvrage[peer] = now
	Mood.busy(pdata["corps"])
	if not a_la_cle:
		var lame := _held_or_carried(pdata["items"], func(type: String) -> bool: return Items.has_tool(type, "coupe"))
		if lame.is_empty():
			Net.notify(peer, "Pas de clé sur le contact. Il te faudrait la clé, ou une lame pour atteindre les fils.")
			return
		var essai: Dictionary = Vehicles.hotwire(car, Skills.level(_skills(pdata), "mecanique"), rng)
		noise(car["pos"], Vehicles.FILS_BRUIT)
		_practice(peer, pdata, "mecanique", float(Skills.GAIN["fils"]) * (3.0 if essai["ok"] else 1.0))
		Net.notify(peer, essai["mot"])
		if essai["ok"]:
			_car_changed(key)
			save()
		return
	var r: Dictionary = Vehicles.ignite(car, car_fuel(key), rng)
	noise(car["pos"], 18.0)
	Net.broadcast_world_event("demarreur", car["pos"], {"ok": r["ok"]})
	Net.notify(peer, r["mot"])
	if r["ok"]:
		_practice(peer, pdata, "mecanique", float(Skills.GAIN["demarrage"]))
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
	if autos.has(key) and Vehicles.seat_of(autos[key], peer) == 0:
		_commandes[key] = {"gaz": clampf(gaz, -1.0, 1.0), "volant": clampf(volant, -1.0, 1.0), "frein": frein, "t": Time.get_ticks_msec()}


## Bidon d'essence en main, contre la carrosserie : on verse dans le réservoir.
func car_refuel(peer: int, key: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"] or not Net.states.has(peer) or _seats.has(peer):
		return
	var car := _car(key)
	if car.is_empty() or Vehicles.distance(car, Net.states[peer]["pos"]) > Vehicles.PORTEE:
		return
	var bidon := _held_where(pdata["items"], func(type: String) -> bool: return type == "essence")
	if bidon.is_empty():
		return
	if car["marche"]:
		Net.notify(peer, "Pas moteur tournant.")
		return
	var verse := int(floor(Vehicles.pour(car_fuel(key), float(Items.quantity("essence", bidon["etat"])))))
	if verse <= 0:
		Net.notify(peer, "Le réservoir est plein.")
		return
	autonomie.reservoirs[str(key)] = car_fuel(key) + float(verse)
	for i in verse:
		_consume(pdata["items"], bidon)
	noise(car["pos"], 4.0)
	Net.notify(peer, "L'essence glougloute dans le réservoir.")
	_changed(peer, pdata)
	_car_changed(key)
	save()


## Chaque image : les voitures roulent. L'hôte seul décide où elles sont ; le monde dit ce
## qu'elles heurtent.
func _drive(delta: float) -> void:
	if autos.is_empty():
		return
	var now := Time.get_ticks_msec()
	_car_bruit -= delta
	var bruit := _car_bruit <= 0.0
	if bruit:
		_car_bruit = 0.5
	for key: int in autos:
		var car: Dictionary = autos[key]
		var occ: Dictionary = car["occ"]
		# Ceux qui ont quitté la partie ou sont morts ne tiennent plus de siège.
		for siege in occ.keys():
			if not Net.players.has(int(occ[siege])) or Net.players[int(occ[siege])]["dead"]:
				_unseat(int(occ[siege]))
		if not car["marche"] and absf(float(car.get("v", 0.0))) < 0.01:
			if _roulent.erase(key):
				car["v"] = 0.0
				_car_changed(key)    # elle s'arrête : tous savent où, et les chemins la contournent
				save()
			continue
		var cmd: Dictionary = _commandes.get(key, {})
		if cmd.is_empty() or now - int(cmd["t"]) > 600 or not occ.has(0):
			cmd = {"gaz": 0.0, "volant": 0.0, "frein": not occ.has(0)}    # personne au volant : elle s'arrête
		var ici: Vector3 = car["pos"]
		var etait := float(car.get("v", 0.0))
		var r: Dictionary = Vehicles.step(car, float(cmd["gaz"]), float(cmd["volant"]), bool(cmd["frein"]), delta, not Forest.in_forest(ici), Clock.SCALE * _accel * time_factor)
		# L'essence baisse en roulant, et moteur tournant.
		if car["marche"]:
			var reste := car_fuel(key) - float(r["conso"])
			autonomie.reservoirs[str(key)] = maxf(0.0, reste)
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
			noise(car["pos"], Vehicles.noise(car))
	_car_sync += delta
	if _car_sync >= 0.066 and not _roulent.is_empty():
		_car_sync = 0.0
		var keys := PackedInt32Array()
		var pos := PackedVector3Array()
		var yaws := PackedFloat32Array()
		var vs := PackedFloat32Array()
		for key: int in _roulent:
			keys.append(key)
			pos.append(autos[key]["pos"])
			yaws.append(float(autos[key]["yaw"]))
			vs.append(float(autos[key]["v"]))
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
			noise(car["pos"], 20.0)
		if heurt["passe"] and not car["marche"]:
			_car_changed(key)    # le moteur n'a pas survécu à celui-là
	elif r.has("mur"):
		# Seule compte la vitesse à laquelle elle arrive droit sur l'obstacle.
		var droit := absf(vitesse) * float(r["mur"])
		if droit > 0.6:
			var choc: Dictionary = Vehicles.crash(car, droit)
			if float(choc["etat"]) > 0.0:
				noise(car["pos"], 30.0 + droit * 4.0)
				Net.broadcast_world_event("choc", car["pos"], {"fort": droit > Vehicles.CHOC_CORPS})
				# Une copie : celui que le choc tue quitte son siège (_kill, _unseat) pendant le parcours.
				for siege in occ.keys():
					var peer := int(occ[siege])
					Net.notify(peer, "Le choc te jette contre le tableau de bord." if float(choc["blessure"]) > 0.0 else "La tôle se froisse.")
					if float(choc["blessure"]) > 0.0:
						var blesse := _alive(peer)
						if not blesse.is_empty():
							Wounds.add(blesse["corps"], ["tete", "torse", "bras_g", "bras_d"][rng.randi() % 4], "contusion", clampf(float(choc["blessure"]) / 60.0, 0.1, 1.0), blesse["profil"])
						damage_player(peer, float(choc["blessure"]), "choc")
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
				var pieton := _alive(peer)
				if not pieton.is_empty():
					Wounds.add(pieton["corps"], ["jambe_g", "jambe_d", "torse"][rng.randi() % 3], "contusion" if absf(vitesse) < 7.0 else "fracture", clampf(absf(vitesse) / 14.0, 0.15, 1.0), pieton["profil"])
				Net.notify(peer, "Une voiture te fauche.")
				damage_player(peer, absf(vitesse) * 6.0, "choc")
				car["v"] = vitesse * 0.6
				Net.broadcast_world_event("choc", car["pos"], {})


## La voiture heurte un personnage : un mort tombe, souvent pour de bon ; un habitant en meurt
## sans se relever (il n'était pas malade pour autant).
func _car_hits_actor(id: int, car: Dictionary, degats: float, recul: float, conducteur: int) -> void:
	if not pop.actors.has(id):
		return
	var a: Dictionary = pop.actors[id]
	var node: Node = Net.world.actor_node(id) if Net.world != null else null
	if a["kind"] == "zombie":
		if node != null:
			node.hurt(degats, car["pos"], recul, conducteur, "jambes" if degats < 80.0 else "torse")
		else:
			pop.hit_zombie(id, "torse", degats)
	elif a["kind"] == "civil" and a["mode"] != "dead":
		_hurt_bystander(id, degats, "accident")


## Un habitant blessé par un joueur (voiture, balle) : s'il en meurt, il ne se relève pas.
## Les bêtes à portée de ce point, comme cibles de Firearms.trace (leur taille en plus).
func _wild_targets(feet: Vector3, portee: float) -> Array:
	var out := []
	for id in pop.actors:
		var a: Dictionary = pop.actors[id]
		if not Faune.is_wild(a["kind"]) or a["mode"] == "dead":
			continue
		var p: Vector3 = a["pos"]
		if absf(p.x - feet.x) > portee or absf(p.z - feet.z) > portee:
			continue
		var sp := Faune.spec(a["kind"])
		var y := Forest.ground_y(p.x, p.z) + (Faune.PERCHE if a["mode"] == "fly" else 0.0)
		out.append({"id": int(id), "pos": Vector3(p.x, y, p.z), "terre": false, "rayon": sp["rayon"], "haut": sp["haut"]})
	return out


## Une bête touchée ; tuée, elle tombe et devient un objet (sim/faune.gd : « depouille »).
func _hurt_wild(id: int, degats: float, de: Vector3) -> void:
	if pop.hurt_wild(id, degats, de):
		_wild_carcass(id)


## Une bête morte (abattue, ou tombée plus loin d'avoir saigné) : elle devient un objet posé.
func _wild_carcass(id: int) -> void:
	var a: Dictionary = pop.actors[id]
	var p: Vector3 = a["pos"]
	var type: String = Faune.spec(a["kind"])["depouille"]
	var info: Dictionary = Items.TYPES[type]
	var haut: float = (info["taille"] as Vector3).y
	Net.broadcast_actor_event(id, "meurt")
	pop.remove(id)
	_add_world_item(next_id, type, Vector3(p.x, Forest.ground_y(p.x, p.z) + haut / 2.0, p.z), Items.new_state(type, time))
	next_id += 1


func _hurt_bystander(id: int, degats: float, cause: String) -> void:
	var a: Dictionary = pop.actors.get(id, {})
	if a.is_empty() or a["kind"] != "civil" or a["mode"] == "dead":
		return
	a["hp"] = float(a["hp"]) - degats
	Net.broadcast_actor_event(id, "blesse")
	if float(a["hp"]) <= 0.0:
		a["cause_mort"] = cause
		# Déjà contaminé, il se relèvera quand même ; sain, il reste où il est tombé.
		pop._die(a, rng.randf_range(600.0, 2400.0) if a["sante"] in ["incube", "malade"] else 0.0)


## On vient d'ouvrir cette voiture de force : si elle a une alarme et de la batterie, elle hurle.
func _trip_car_alarm(key: int) -> void:
	var car := _car(key)
	if car.is_empty():
		return
	if Vehicles.trip(car, key, graine, time):
		_car_changed(key)
		_sirene = 0.0


## Les alarmes de voiture qui hurlent encore : les morts viennent de loin.
func _car_sirens() -> void:
	for key: int in autos:
		var car: Dictionary = autos[key]
		if not car.has("alarme"):
			continue
		if not Vehicles.rings(car, time, Locks.ALARME_CADENCE * Clock.SCALE * _accel * time_factor):
			_car_changed(key)
			continue
		noise(car["pos"], Vehicles.ALARME_BRUIT)
		Net.broadcast_world_event("alarme", (car["pos"] as Vector3) + Vector3(0, 0.8, 0), {"voiture": key})


# --- Armes à feu (les règles sont dans sim/firearms.gd) ---

var _recharges: Dictionary = {}   # id réseau -> heure (ms) jusqu'à laquelle son arme est occupée (rechargement)


## Presser la détente de l'arme qu'on tient. Le coup part où l'on regarde, à peu près : la
## main tremble avec la panique, la fatigue, la douleur, la course. Et tout le monde l'entend.
func _shoot(peer: int, pdata: Dictionary, tenue: Dictionary) -> void:
	var s: Dictionary = Firearms.spec(tenue["type"])
	var now := Time.get_ticks_msec()
	if now < int(_recharges.get(peer, 0)) or now / 1000.0 - float(_last_attack.get(peer, -10.0)) < float(s["delai"]) * 0.85:
		return
	_last_attack[peer] = now / 1000.0
	var state: Dictionary = Net.states[peer]
	var feet: Vector3 = state["pos"]
	var niveau := Skills.level(_skills(pdata), "tir")
	var etait_enraye: bool = tenue["etat"].get("enraye", false)
	match Firearms.pull(tenue["etat"], s, rng, niveau):
		"vide":
			noise(feet, Firearms.BRUIT_CLIC)
			Net.broadcast_world_event("clic", feet + Vector3(0, 1.4, 0), {})
			return
		"enraye":
			noise(feet, Firearms.BRUIT_CLIC)
			Net.broadcast_world_event("clic", feet + Vector3(0, 1.4, 0), {})
			if not etait_enraye:
				Net.notify(peer, "Le coup ne part pas : elle s'est enrayée.")
				_changed(peer, pdata)
			return
	Net.broadcast_player_event(peer, "tire")
	var yaw: float = state["yaw"]
	var pitch := clampf(float(state.get("pitch", 0.0)), -1.4, 1.4)
	var assis: bool = _seats.has(peer) or state.get("crouch", false)
	var eye := feet + Vector3(0, 1.0 if assis else 1.6, 0)
	var devant := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var corps: Dictionary = pdata["corps"]
	var ecart := Firearms.spread(s, {"panique": float(corps.get("panique", 0.0)), "fatigue": float(corps.get("fatigue", 0.0)),
		"douleur": float(Wounds.apply({}, corps).get("douleur", 0.0)), "niveau": niveau,
		"accroupi": state.get("crouch", false), "allure": float(state.get("speed", 0.0))})
	# Ce qui peut être touché : les morts et les habitants qui ont un corps, les autres joueurs.
	var cibles := []
	if Net.world != null:
		for kind: String in ["zombie", "civil"]:
			for node in Net.world.actor_nodes(kind):
				if not node.is_dead():
					cibles.append({"id": int(node.actor_id), "pos": node.global_position, "terre": node.is_lying()})
	# Les bêtes : leur fiche suffit (elles n'ont pas de corps physique), à leur taille.
	for c: Dictionary in _wild_targets(feet, float(s["portee"])):
		cibles.append(c)
	for autre in Net.players:
		if autre != peer and Net.states.has(autre) and not Net.players[autre]["dead"]:
			cibles.append({"id": -int(autre) - 1, "pos": Net.states[autre]["pos"], "terre": false})
	var touche := false
	for dir: Vector3 in Firearms.directions(devant, s, ecart, rng):
		var hit: Dictionary = Firearms.trace(eye, dir, cibles, float(s["portee"]))
		if hit.is_empty() or (Net.world != null and not Net.world.line_clear(eye, hit["point"])):
			continue
		var degats := Firearms.damage(s, float(hit["dist"]))
		var id := int(hit["id"])
		if id < 0:
			var victime := _alive(-id - 1)
			if not victime.is_empty():
				Wounds.add(victime["corps"], {"tete": "tete", "jambes": "jambe_d"}.get(hit["zone"], "torse"), "laceration", clampf(degats / 60.0, 0.2, 1.0), victime["profil"])
				Net.notify(-id - 1, "Une balle te traverse.")
				damage_player(-id - 1, degats * (1.6 if hit["zone"] == "tete" else 0.7), "balle")
		elif pop.actors.has(id) and pop.actors[id]["kind"] == "zombie":
			var node: Node = Net.world.actor_node(id)
			if node != null:
				node.hurt(degats, feet, 0.25, peer, hit["zone"])
				touche = true
		elif pop.actors.has(id) and Faune.is_wild(pop.actors[id]["kind"]):
			_hurt_wild(id, degats * (2.0 if hit["zone"] == "tete" else 1.0), feet)
			touche = true
		else:
			_hurt_bystander(id, degats * (2.0 if hit["zone"] == "tete" else 1.0), "balle")
			if pop.actors.has(id) and pop.actors[id]["kind"] == "civil":
				habitants.struck(pop.actors[id], peer, pop.actors[id]["mode"] == "dead")
	# Un coup de feu s'entend d'un bout à l'autre d'une ville : tout ce qui l'entend vient voir.
	noise(feet, float(s["bruit"]))
	pop.scare(feet, float(s["bruit"]) * 0.4)
	Net.broadcast_world_event("tir", eye + devant * 0.6, {"arme": tenue["type"]})
	_practice(peer, pdata, "tir", Firearms.GAIN_TIR + (Firearms.GAIN_TOUCHE if touche else 0.0))
	_changed(peer, pdata)


## Recharger l'arme qu'on tient, ou la dégager si elle est enrayée. Pendant ce temps, elle ne
## tire pas. Les munitions viennent de ce qu'on a sur soi.
func reload(peer: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or pdata["dort"]:
		return
	var tenue := Grid.striking(pdata["items"])
	if tenue.is_empty() or not Firearms.is_gun(tenue["type"]):
		return
	var now := Time.get_ticks_msec()
	if now < int(_recharges.get(peer, 0)):
		return
	var s: Dictionary = Firearms.spec(tenue["type"])
	var inv: Array = pdata["items"]
	var boites := []
	var total := 0
	for it: Dictionary in inv:
		if it["type"] == s["munition"]:
			boites.append(it)
			total += Items.quantity(it["type"], it["etat"])
	var r: Dictionary = Firearms.refill(tenue["etat"], s, total, Skills.level(_skills(pdata), "tir"))
	var reste := int(r["pris"])
	for it: Dictionary in boites:
		if reste <= 0:
			break
		var q := Items.quantity(it["type"], it["etat"])
		var pris := mini(q, reste)
		reste -= pris
		it["etat"]["q"] = q - pris
		if q - pris <= 0:
			inv.erase(it)
	Net.notify(peer, r["mot"])
	if float(r["secondes"]) > 0.0:
		_recharges[peer] = now + int(float(r["secondes"]) * 1000.0)
		Net.broadcast_player_event(peer, "recharge")
		Mood.busy(pdata["corps"])
		if Net.states.has(peer):
			noise(Net.states[peer]["pos"], 3.0)
			Net.broadcast_world_event("clic", (Net.states[peer]["pos"] as Vector3) + Vector3(0, 1.4, 0), {})
	_changed(peer, pdata)


# --- Le mode test (triches.gd) ---

## Vrai si ce joueur a ouvert cette triche ("vol", "invisible", "invincible"), et seulement si
## la partie a été lancée en mode test.
func cheat(peer: int, quoi: String) -> bool:
	if not bool(flags.get("triche", false)) or not Net.players.has(peer):
		return false
	return bool(player_data(Net.players[peer]["name"]).get("triche", {}).get(quoi, false))


## Une ligne tapée dans la console du mode test. Refusée hors du mode test.
func triche(peer: int, ligne: String) -> void:
	if not bool(flags.get("triche", false)):
		Net.notify(peer, "Le mode test n'est pas ouvert : lance la partie avec Tester.bat.")
		return
	var pdata := _data_of(peer)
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
			time += Triches.until_hour(time, clampf(float(mots[0]), 0.0, 24.0))
			_send_clock()
			Net.notify(peer, Clock.text(time))
		"temps":
			if mots.is_empty() or not str(mots[0]).is_valid_float():
				Net.notify(peer, Triches.COMMANDES["temps"])
				return
			time_factor = clampf(float(mots[0]), 0.1, 200.0)
			_send_clock()
			Net.notify(peer, "Le temps passe %s fois plus vite." % str(time_factor))
		"va":
			var zone := Triches.place(" ".join(PackedStringArray(mots)))
			if zone == "":
				Net.notify(peer, Triches.COMMANDES["va"])
				return
			for z: Dictionary in Layout.ZONES:
				if z["id"] == zone:
					var ou := Vector3(float(z["cx"]), 0.3, 0.0)
					_unseat(peer)
					Net.states[peer] = {"pos": ou, "yaw": 0.0, "pitch": 0.0, "speed": 0.0, "crouch": false}
					Net.send_respawn(peer, ou)
					Net.notify(peer, str(z["nom"]))
		"tue":
			var rayon := 30.0
			if not mots.is_empty() and str(mots[0]).is_valid_float():
				rayon = clampf(float(mots[0]), 1.0, 500.0)
			var n := 0
			var ici: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Vector3.ZERO
			for id: int in pop.actors.keys():
				var a: Dictionary = pop.actors[id]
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
	_changed(peer, pdata)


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
		_give(pdata, type, {}, peer)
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
					pop.spawn_stranger(pos, rng.randf_range(0.0, 5.0) * Clock.DAY)
				else:
					pop.spawn_zombie(pos, 0.0, e["genre"])
			"civil":
				var a := pop._new_actor("civil", pos)
				var maison := {}
				var dmin := INF
				for b: Dictionary in Layout.buildings():
					if int(b["id"]) != Layout.PLAYER_HOME and Layout.is_home(b) and (b["c"] as Vector3).distance_squared_to(pos) < dmin:
						dmin = (b["c"] as Vector3).distance_squared_to(pos)
						maison = b
				a["home"] = int(maison.get("id", -1))
				a["nom"] = "%s %s" % [Population.PRENOMS[rng.randi() % Population.PRENOMS.size()], Population.NOMS[rng.randi() % Population.NOMS.size()]]
				a["etat"] = "maison"
			"chevreuil", "lapin", "rat", "corbeau":
				pop.add_wild(e["kind"], pos + devant * 8.0)
			_:
				pop.add_pet(e["kind"], Net.players[peer]["name"], pos)
	Net.notify(peer, "%d × %s" % [int(c["n"]), c["mot"]])


## Devenu invisible : les morts qui le poursuivaient l'oublient.
func _triche_oublie(peer: int) -> void:
	if Net.world == null:
		return
	for z in Net.world.actor_nodes("zombie"):
		if z.get("_target") == peer:
			z.set("_target", 0)
