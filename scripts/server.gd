extends Node
## Logique de l'hôte. Tout se décide ici : butin, inventaires, santé, combat, sauvegarde.
## Les autres joueurs envoient des demandes ; l'hôte les vérifie avant de les appliquer.

const Items := preload("res://scripts/items.gd")
const Grid := preload("res://scripts/grid.gd")
const Layout := preload("res://scripts/layout.gd")
const Corps := preload("res://scripts/corps.gd")
const Faune := preload("res://scripts/faune.gd")

const SAVE_VERSION := 4
const FIRE_TIME := 600.0      # un feu allumé brûle dix minutes
const FIRE_PLANK := 300.0     # une planche de plus : cinq minutes
const FIRE_MAX := 1200.0
const FIRE_WARMTH := 4.0      # à cette distance d'un feu, on se réchauffe
const WATER_DAYS := 3.0       # jours de jeu pendant lesquels l'eau coule encore au robinet
const DOOR_SLOW := 1.5        # secondes pour ouvrir ou fermer une porte en douceur
const DOOR_QUIET := 2.0       # distance à laquelle une porte manœuvrée doucement s'entend
const DOOR_CREAK := 7.0       # ... si elle grince
const DOOR_LOUD := 10.0       # ... si on la pousse ou la claque d'un coup
const OPENING_RANGE := 3.5   # distance d'où l'on peut agir sur une porte ou une fenêtre
const PICKUP_RANGE := 4.0
const MAX_HP := 100
const ZOMBIE_HP := 100
const AUTOSAVE_SECONDS := 10.0
const HEAD_LOW := 1.38        # un coup qui arrive entre ces deux hauteurs touche la tête
const HEAD_HIGH := 1.95
const HEAD_WIDTH := 0.34      # ... s'il ne passe pas à côté
const LEGS_HIGH := 0.75
const MAX_ZOMBIES := 28       # au-delà, les vagues n'ajoutent plus personne
const HELMET := 100           # ce qu'un casque encaisse avant de sauter
const GUN_NOISE := 90.0       # distance à laquelle un coup de feu s'entend : tout le village
const ATTACK_NOISE := 10.0  # distance à laquelle un coup s'entend
const COUGH_NOISE := 9.0    # distance à laquelle une toux s'entend

var save_file := "user://monde.sav"
var next_id := 0
var items: Dictionary = {}    # id d'objet -> {type, pos} : objets posés dans le monde
var players: Dictionary = {}  # pseudo -> {hp, items, corps} ; corps : voir corps.gd ; items : [{uid, type, slot, x, y, rot}]
var zombies: Dictionary = {}  # id de zombie -> {pos, yaw, hp, mode} : ceux qui ont un corps, près des joueurs
var dormants: Dictionary = {} # les autres, loin de tous : même fiche, suivis de loin (voir "_veiller")
var openings: Dictionary = {} # id d'ouverture -> état (voir layout.gd, "etat_initial")

var rain := false             # il pleut
var fires: Dictionary = {}    # id de feu -> {pos, reste (s)} : les feux de camp allumés
var _weather_next := 0.0      # âge du monde auquel le temps se décide à nouveau
var wave := 0                 # dernier jour dont la vague de zombies est arrivée
var age := 0.0                # âge du monde, en secondes : il fait périmer la nourriture et tarir les robinets
var searched: Dictionary = {} # id de meuble -> vrai s'il a été fouillé
var hidden: Dictionary = {}   # id de meuble -> [types d'objets] qu'il contient encore

var rise_delay := 150.0       # secondes avant qu'un joueur mort se relève en zombie
var _bodies: Array = []       # corps de joueurs en attente : [{pos, reste, nom}]
const PLANK_HP := 120         # ce qu'une planche clouée sur une porte encaisse avant de céder
var _door_hit: Dictionary = {}  # id de porte -> heure du dernier coup reçu
var _beds: Dictionary = {}    # id réseau -> vrai s'il dort dans un lit
var _gestes: Dictionary = {}  # id de porte -> {cible, reste} : manœuvres douces en cours
var _specs: Dictionary = {}   # id d'ouverture -> sa description fixe (mur, cotes)

var _last_attack: Dictionary = {}  # id réseau -> heure du dernier coup (s)
var _autosave := 0.0
var _pouls := 0.0   # le corps des joueurs vit par pas d'une seconde
var _rng := RandomNumberGenerator.new()
var faune: Node = Faune.new()   # le gibier (voir faune.gd)


func _init() -> void:
	faune.serveur = self
	faune.name = "Faune"
	add_child(faune)


func _process(delta: float) -> void:
	age += delta * Corps.acceleration
	_autosave += delta
	if _autosave >= AUTOSAVE_SECONDS:
		save()
	for door: int in _gestes.keys():
		var geste: Dictionary = _gestes[door]
		geste["reste"] = float(geste["reste"]) - delta
		if float(geste["reste"]) <= 0.0:
			_gestes.erase(door)
			_door_done(door, geste["cible"], false)
	# Le temps qu'il fait : toutes les une à trois heures de jeu, il se remet à pleuvoir ou s'arrête.
	if age >= _weather_next:
		_weather_next = age + Items.JOUR / 24.0 * _rng.randf_range(1.0, 3.0)
		rain = _rng.randf() < (0.55 if rain else 0.28)
	for fire_id: int in fires.keys():
		var feu: Dictionary = fires[fire_id]
		feu["reste"] = float(feu["reste"]) - delta * (2.0 if rain and Layout.batiment_ici((feu["pos"] as Vector3).x, (feu["pos"] as Vector3).z).is_empty() else 1.0)
		if float(feu["reste"]) <= 0.0:
			fires.erase(fire_id)
			Net.broadcast_fire(fire_id, feu["pos"], 0.0)
	for body: Dictionary in _bodies.duplicate():
		body["reste"] = float(body["reste"]) - delta
		if float(body["reste"]) <= 0.0:
			_bodies.erase(body)
			# Un mort récent se relève lent et maladroit ; et pas au-delà de ce que le village peut porter.
			if _alive_zombies(body["pos"]) < MAX_ZOMBIES:
				spawn_zombie("rodeur", body["pos"])
				Net.notify_all("Le corps %s se relève." % _de(body["nom"]))
	_veille += delta
	if _veille >= 0.5:
		_veiller(_veille)
		_veille = 0.0
	if int(age / Items.JOUR) > wave:
		wave = int(age / Items.JOUR)
		_arrivals(wave)
		faune.repeupler()
	_pouls += delta
	if _pouls >= 1.0:
		_live(_pouls)
		_pouls = 0.0


## Fait vivre le corps de chaque joueur présent : soif, faim, saignements, fièvre, maladie.
func _live(dt: float) -> void:
	for peer: int in Net.players.keys():
		var pdata := _alive(peer)
		if pdata.is_empty():
			continue
		var effort := 0.0
		if Net.states.has(peer):
			effort = clampf(float(Net.states[peer]["speed"]) / 6.0, 0.0, 1.0)
		# La lampe allumée vide ses piles.
		if Net.players[peer].get("torch", false):
			var lampe := _lampe(pdata)
			if not lampe.is_empty():
				lampe["etat"] = float(lampe.get("etat", Items.TYPES["lampe"]["charge"])) - dt
			if _lampe(pdata).is_empty():
				Net.players[peer]["torch"] = false
				Net.broadcast_players()
				Net.notify(peer, "Ta lampe s'éteint : les piles sont mortes.")
				Net.send_inventory(peer, pdata["items"], int(pdata["hp"]))
		var chez: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Vector3.ZERO
		var repos := 0
		if Net.players[peer].get("asleep", false):
			repos = 2 if _beds.get(peer, false) else 1
		var bilan: Dictionary = Corps.vivre(pdata["corps"], dt, effort, temperature_at(chez), repos)
		if repos > 0 and float(pdata["corps"]["sommeil"]) >= 99.5:
			Net.notify(peer, "Tu te réveilles reposé.")
			set_asleep(peer, false)
		for texte: String in bilan["messages"]:
			Net.notify(peer, texte)
		# Malade, on tousse : tout le monde l'entend, les zombies aussi.
		var corps: Dictionary = pdata["corps"]
		if (float(corps["infection"]) > 0.15 or float(corps["fievre"]) > 0.2) and Net.states.has(peer) and _rng.randf() < dt / 25.0:
			var ou: Vector3 = Net.states[peer]["pos"]
			Net.broadcast_sound("toux", ou + Vector3(0, 1.5, 0))
			if Net.world != null:
				for zombie in Net.world.zombie_nodes():
					zombie.hear(ou, COUGH_NOISE)
		var degats: int = bilan["degats"]
		if degats != 0:
			pdata["hp"] = clampi(int(pdata["hp"]) - degats, 0, MAX_HP)
		if int(pdata["hp"]) <= 0:
			_kill(peer, pdata, bilan["cause"])
		else:
			Net.send_body(peer, pdata["corps"], int(pdata["hp"]), age)


# --- Monde et sauvegarde ---

func new_world() -> void:
	next_id = 0
	age = 0.0
	items = {}
	players = {}
	zombies = {}
	dormants = {}
	for def in Layout.initial_items():
		items[next_id] = def
		next_id += 1
	var spawns := Layout.zombie_spawns()
	for i in spawns.size():
		# Au premier jour : des rôdeurs, lents, et un vif sur cinq.
		zombies[i] = {"pos": spawns[i], "yaw": float(i) * 1.7, "hp": ZOMBIE_HP, "mode": "idle", "genre": "vif" if i % 5 == 0 else "rodeur"}
	var campagne := Layout.zombies_campagne()
	campagne.append_array(Layout.zombies_villes())
	campagne.append_array(Layout.zombies_fermes())
	for i in campagne.size():
		zombies[spawns.size() + i] = {"pos": campagne[i][0], "yaw": float(i) * 2.3, "hp": ZOMBIE_HP, "mode": "idle", "genre": campagne[i][1]}
	wave = 0
	faune.peupler()
	# Portes, fenêtres et butin caché ne sont créés qu'à la première approche d'un joueur
	# (voir "_ouvrir_dalle") : la carte peut être immense, on n'en prépare que ce qui sert.
	openings = {}
	searched = {}
	hidden = {}
	_connues = {}
	_sales = {}
	_rng.randomize()
	for fichier in DirAccess.get_files_at(_dossier()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_dossier().path_join(fichier)))
	for id: int in items:
		_salir(items[id]["pos"])
	_endormir_lointains()
	save()


# --- Le monde, dalle par dalle ---
# Une dalle n'existe chez l'hôte (et dans la sauvegarde) qu'une fois approchée par un joueur.

var _connues: Dictionary = {}   # dalle -> vrai : ses portes et son butin ont été créés
var _sales: Dictionary = {}     # dalle -> vrai : elle a changé depuis la dernière sauvegarde


## Vrai si cette dalle d'une ancienne partie porte (ou portait) des bâtiments que les grandes
## villes ont renumérotés : ses portes et ses meubles ne correspondent plus à rien.
func _dalle_rebatie(dalle: Vector2i, morceau: Dictionary) -> bool:
	Layout.batiments()
	for index: int in Layout.batiments_dalle(dalle):
		if index >= Layout.premier_change:
			return true
	for id: int in morceau["openings"]:
		if id / 10 >= Layout.premier_change:
			return true
	return false


func _dossier() -> String:
	return save_file + ".dalles"


## Note qu'il faudra réécrire la dalle de cet endroit à la prochaine sauvegarde.
func _salir(pos: Vector3) -> void:
	_sales[Layout.dalle_de(pos.x, pos.z)] = true


## Crée l'état d'une dalle la première fois qu'on s'en approche : ses portes et fenêtres,
## et le butin rangé dans ses meubles, tiré une fois pour toutes.
func _ouvrir_dalle(dalle: Vector2i) -> void:
	if _connues.has(dalle):
		return
	_connues[dalle] = true
	if Layout.batiments_dalle(dalle).is_empty():
		return
	_sales[dalle] = true
	for index: int in Layout.batiments_dalle(dalle):
		for o: Dictionary in Layout.ouvertures(index):
			if not openings.has(int(o["id"])):
				openings[int(o["id"])] = Layout.etat_initial(o)
				Net.opening_changed.emit(int(o["id"]))   # chez l'hôte, les murs sont peut-être déjà montés
		for m: Dictionary in Layout.meubles(index):
			if m["butin"] == "" or hidden.has(int(m["id"])) or searched.has(int(m["id"])):
				continue
			var contenu := _tirer_butin(m["butin"])
			# Un seul fusil de chasse dans le village : dans le buffet de la dernière maison de la ruelle.
			# Et de quoi le recharger une fois, dans une armoire de la mairie.
			if index == 20 and m["butin"] == "salon":
				contenu.append("fusil")
			if index == 16 and m["butin"] == "bureau" and not contenu.has("cartouches"):
				contenu.append("cartouches")
			# Dans les fermes, on chassait : une sur trois garde son fusil, toutes ont des cartouches
			# et un couteau.
			if Layout.fermes.has(index) and m["butin"] == "salon":
				contenu.append("cartouches")
				if index % 3 == 0:
					contenu.append("fusil")
			if Layout.fermes.has(index) and m["butin"] == "cuisine" and not contenu.has("couteau"):
				contenu.append("couteau")
			hidden[int(m["id"])] = contenu


## Ce que contient une dalle : {items, openings, hidden, searched}.
func _contenu_dalle(dalle: Vector2i, par_dalle: Dictionary) -> Dictionary:
	var out := {"items": par_dalle.get(dalle, {}), "openings": {}, "hidden": {}, "searched": {}}
	for index: int in Layout.batiments_dalle(dalle):
		for o: Dictionary in Layout.ouvertures(index):
			if openings.has(int(o["id"])):
				out["openings"][int(o["id"])] = openings[int(o["id"])]
		for m: Dictionary in Layout.meubles(index):
			var id := int(m["id"])
			if hidden.has(id):
				out["hidden"][id] = hidden[id]
			if searched.has(id):
				out["searched"][id] = searched[id]
	return out


## Les objets posés, rangés par dalle.
func _objets_par_dalle() -> Dictionary:
	var out := {}
	for id: int in items:
		var pos: Vector3 = items[id]["pos"]
		var dalle := Layout.dalle_de(pos.x, pos.z)
		if not out.has(dalle):
			out[dalle] = {}
		out[dalle][id] = items[id]
	return out


# --- Ce que chacun reçoit ---
# L'hôte n'envoie plus tout à tout le monde. Chaque joueur est abonné aux dalles qui
# l'entourent : il en reçoit le contenu en y entrant, puis ce qui s'y passe, et l'oublie en
# s'éloignant. De même, il ne connaît que les zombies proches de lui.

const ABONNE := 250.0          # on s'abonne aux dalles à moins de ça
const DESABONNE := 320.0       # on les oublie au-delà de ça
const VU := 230.0              # un zombie est annoncé à un joueur à moins de ça
const PLUS_VU := 290.0
var abonnes: Dictionary = {}   # joueur -> {dalle: vrai}
var vus: Dictionary = {}       # joueur (autre que l'hôte) -> {id de zombie: vrai}


## Les joueurs (autres que l'hôte) abonnés à la dalle de cet endroit.
func abonnes_a(pos: Vector3) -> Array[int]:
	var dalle := Layout.dalle_de(pos.x, pos.z)
	var out: Array[int] = []
	for peer: int in abonnes:
		if peer != 1 and abonnes[peer].has(dalle) and multiplayer.get_peers().has(peer):
			out.append(peer)
	return out


## Un joueur vient d'arriver : on lui envoie tout de suite ce qui entoure son point de départ.
func accueillir(peer: int) -> void:
	abonnes[peer] = {}
	vus[peer] = {}
	_abonner(peer, Layout.player_spawn(peer))
	montrer_zombies()


## Met à jour les abonnements d'un joueur selon l'endroit où il se trouve.
func _abonner(peer: int, pos: Vector3) -> void:
	if not abonnes.has(peer):
		abonnes[peer] = {}
	var dalles: Dictionary = abonnes[peer]
	for dalle: Vector2i in dalles.keys():
		if Layout.distance_dalle(dalle, pos) > DESABONNE:
			dalles.erase(dalle)
			if peer != 1:
				Net.send_dalle_oubliee(peer, dalle)
	var par_dalle := {}
	for dx in range(floori((pos.x - ABONNE) / Layout.DALLE), floori((pos.x + ABONNE) / Layout.DALLE) + 1):
		for dz in range(floori((pos.z - ABONNE) / Layout.DALLE), floori((pos.z + ABONNE) / Layout.DALLE) + 1):
			var dalle := Vector2i(dx, dz)
			if dalles.has(dalle) or Layout.distance_dalle(dalle, pos) >= ABONNE:
				continue
			dalles[dalle] = true
			_ouvrir_dalle(dalle)
			if peer == 1:
				continue
			if par_dalle.is_empty():
				par_dalle = _objets_par_dalle()
			var contenu := _contenu_dalle(dalle, par_dalle)
			if not (contenu["items"] as Dictionary).is_empty() or not (contenu["openings"] as Dictionary).is_empty():
				Net.send_dalle(peer, dalle, contenu["items"], contenu["openings"], (contenu["searched"] as Dictionary).keys())


## Annonce à chaque joueur les zombies qui entrent dans son voisinage, lui retire ceux qui en sortent.
func montrer_zombies() -> void:
	for peer: int in vus:
		if not Net.states.has(peer) and not Net.players.has(peer):
			continue
		var chez: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Layout.player_spawn(peer)
		var connus: Dictionary = vus[peer]
		for id: int in zombies:
			var d := (zombies[id]["pos"] as Vector3).distance_to(chez)
			if connus.has(id):
				if d > PLUS_VU:
					connus.erase(id)
					Net._zombie_removed.rpc_id(peer, id)
			elif d < VU:
				connus[id] = true
				Net._zombie_added.rpc_id(peer, id, zombies[id])


func _suivre_joueurs() -> void:
	for peer: int in abonnes.keys():
		if not Net.players.has(peer):
			abonnes.erase(peer)
			vus.erase(peer)
	for peer: int in Net.players:
		if Net.states.has(peer) and Net.states[peer].has("pos"):
			_abonner(peer, Net.states[peer]["pos"])
	montrer_zombies()


func _tirer_butin(genre: String) -> Array:
	var table: Array = Layout.BUTINS[genre]
	var possibles: Array = table[0]
	var contenu := []
	for i in _rng.randi_range(table[1], table[2]):
		contenu.append(possibles[_rng.randi() % possibles.size()])
	return contenu


## Charge la sauvegarde. Renvoie faux s'il n'y en a pas (ou si elle est illisible).
func load_world() -> bool:
	if not FileAccess.file_exists(save_file):
		return false
	var data: Variant = str_to_var(FileAccess.get_file_as_string(save_file))
	if typeof(data) != TYPE_DICTIONARY or int(data.get("version", 0)) != SAVE_VERSION:
		# On met le fichier de côté plutôt que de l'écraser.
		var path := ProjectSettings.globalize_path(save_file)
		DirAccess.rename_absolute(path, path + ".illisible")
		push_warning("Sauvegarde illisible, mise de côté : %s.illisible" % path)
		return false
	next_id = data["next_id"]
	players = data["players"]
	zombies = data["zombies"]
	zombies.merge(data.get("dormants", {}))
	dormants = {}
	if not data.has("dormants"):
		# Une sauvegarde d'avant les zombies de la campagne : ils arrivent maintenant.
		for z: Array in Layout.zombies_campagne():
			var id := 0
			for existing: int in zombies:
				id = maxi(id, existing + 1)
			zombies[id] = {"pos": z[0], "yaw": float(id) * 2.3, "hp": ZOMBIE_HP, "mode": "idle", "genre": z[1]}
	var carte := float(data.get("carte", 1000.0))
	if data.has("dormants") and carte < Layout.LONG:
		# Une partie commencée sur une carte plus courte : la campagne ajoutée depuis reçoit ses zombies.
		for z: Array in Layout.zombies_campagne():
			if absf((z[0] as Vector3).x) <= carte:
				continue
			var id := 0
			for existing: int in zombies:
				id = maxi(id, existing + 1)
			zombies[id] = {"pos": z[0], "yaw": float(id) * 2.3, "hp": ZOMBIE_HP, "mode": "idle", "genre": z[1]}
	# 0 : une partie d'avant les villes ; 1 : d'avant les grandes villes ; 2 : d'avant leurs immeubles.
	var villes := int(data.get("villes", 0))
	if villes < 2:
		# Les rues nouvelles reçoivent leurs zombies : toutes, ou celles qui débordent des petites villes.
		for z: Array in Layout.zombies_villes():
			if villes == 1 and Layout.dans_petite_ville((z[0] as Vector3).x, (z[0] as Vector3).z):
				continue
			var id := 0
			for existing: int in zombies:
				id = maxi(id, existing + 1)
			zombies[id] = {"pos": z[0], "yaw": float(id) * 2.3, "hp": ZOMBIE_HP, "mode": "idle", "genre": z[1]}
	if villes < 4:
		# Une partie d'avant la campagne : ses villages et ses fermes reçoivent leurs zombies.
		for z: Array in Layout.zombies_fermes():
			var id := 0
			for existing: int in zombies:
				id = maxi(id, existing + 1)
			zombies[id] = {"pos": z[0], "yaw": float(id) * 2.3, "hp": ZOMBIE_HP, "mode": "idle", "genre": z[1]}
	if villes == 1 or villes == 2:
		# Les villes rebâties : un zombie resté là où se dresse maintenant une maison disparaît.
		for id: int in zombies.keys():
			var p: Vector3 = zombies[id]["pos"]
			if absf(p.x) > 1000.0 and not Layout.batiment_ici(p.x, p.z, 0.3).is_empty():
				zombies.erase(id)
	age = data.get("age", 0.0)
	wave = data.get("wave", 0)
	rain = data.get("rain", false)
	fires = data.get("fires", {})
	items = {}
	openings = {}
	searched = {}
	hidden = {}
	_connues = {}
	_sales = {}
	_rng.randomize()
	if data.has("openings"):
		# Une sauvegarde d'avant les dalles : tout tenait dans un seul fichier. On la reprend
		# telle quelle ; elle sera réécrite dalle par dalle.
		items = data["items"]
		openings = data["openings"]
		searched = data["searched"]
		hidden = data["hidden"]
		for dalle: Vector2i in Layout.dalles_baties():
			var premier: Array = Layout.ouvertures(Layout.batiments_dalle(dalle)[0])
			if not premier.is_empty() and openings.has(int(premier[0]["id"])):
				_connues[dalle] = true
				_sales[dalle] = true
		for id: int in items:
			_salir(items[id]["pos"])
	else:
		for fichier in DirAccess.get_files_at(_dossier()):
			var morceau: Variant = str_to_var(FileAccess.get_file_as_string(_dossier().path_join(fichier)))
			var cotes := fichier.get_basename().split("_")
			if typeof(morceau) != TYPE_DICTIONARY or cotes.size() != 2:
				continue
			var dalle_lue := Vector2i(int(cotes[0]), int(cotes[1]))
			if villes < 3 and _dalle_rebatie(dalle_lue, morceau):
				continue   # les villes ont été rebâties : leurs dalles repartent de zéro
			_connues[dalle_lue] = true
			items.merge(morceau["items"])
			openings.merge(morceau["openings"])
			hidden.merge(morceau["hidden"])
			searched.merge(morceau["searched"])
		# Réparation : une dalle écrite avant d'avoir reçu ses portes (partie quittée dans ses
		# premières secondes) sera complétée à la première approche.
		for dalle: Vector2i in _connues.keys():
			for index: int in Layout.batiments_dalle(dalle):
				var portes: Array = Layout.ouvertures(index)
				if not portes.is_empty() and not openings.has(int(portes[0]["id"])):
					_connues.erase(dalle)
					break
	for id in zombies:
		if zombies[id]["mode"] != "dead":
			zombies[id]["mode"] = "idle"
	faune.charger(data.get("animaux"))
	_endormir_lointains()
	return true


## Au lancement, les zombies loin du village de départ et de là où les joueurs se sont arrêtés
## dorment déjà : la carte en compte un millier, on ne leur donne pas un corps à tous pour rien.
## ("_veiller" réveille ensuite ceux dont un joueur s'approche.)
func _endormir_lointains() -> void:
	var foyers: Array[Vector3] = [Vector3(60, 0, 0)]
	for nom: String in players:
		if players[nom].has("pos"):
			foyers.append(players[nom]["pos"])
	for id: int in zombies.keys():
		if _au_plus_pres(zombies[id]["pos"], foyers) > SOMMEIL + 140.0:
			dormants[id] = zombies[id]
			zombies.erase(id)


func save() -> void:
	_autosave = 0.0
	var f := FileAccess.open(save_file, FileAccess.WRITE)
	if f == null:
		push_error("Sauvegarde impossible : %s" % save_file)
		return
	# Le fichier principal : les joueurs, l'heure, les zombies. Le reste est rangé par dalle,
	# et seules les dalles où quelque chose a changé sont réécrites.
	f.store_string(var_to_str({
		"version": SAVE_VERSION, "next_id": next_id, "carte": Layout.LONG, "villes": 4,
		"players": players, "zombies": zombies, "dormants": dormants,
		"age": age, "wave": wave, "rain": rain, "fires": fires, "animaux": faune.sauver(),
	}))
	if _sales.is_empty():
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_dossier()))
	var par_dalle := _objets_par_dalle()
	for dalle: Vector2i in _sales.keys():
		# Une dalle écrite est une dalle complète : au rechargement, on ne refabrique pas ses
		# portes ni son butin. (Un objet posé peut la salir avant qu'un joueur ne l'ait approchée.)
		_ouvrir_dalle(dalle)
		var morceau := FileAccess.open(_dossier().path_join("%d_%d.dalle" % [dalle.x, dalle.y]), FileAccess.WRITE)
		if morceau == null:
			push_error("Sauvegarde impossible : dalle %s" % dalle)
			continue
		morceau.store_string(var_to_str(_contenu_dalle(dalle, par_dalle)))
		dalles_ecrites += 1
	_sales.clear()


# --- Joueurs ---

func player_data(pname: String) -> Dictionary:
	if not players.has(pname):
		players[pname] = {"hp": MAX_HP, "items": [], "corps": Corps.neuf()}
		# Pour les essais (--equipe) : chaque nouveau survivant part avec une batte en main et un couteau.
		if OS.get_cmdline_user_args().has("--equipe"):
			for type: String in ["batte", "couteau"]:
				var entry := {"uid": next_id, "type": type, "slot": "main" if type == "batte" else "sac", "x": 0, "y": 0, "rot": false}
				next_id += 1
				(players[pname]["items"] as Array).append(entry)
	if not players[pname].has("corps"):
		players[pname]["corps"] = Corps.neuf()  # sauvegarde d'avant le corps
	return players[pname]


## Type de l'objet tenu en main, ou "".
func weapon_of(pdata: Dictionary) -> String:
	for it in pdata["items"]:
		if it["slot"] == "main":
			return it["type"]
	return ""


func _data_of(peer: int) -> Dictionary:
	if not Net.players.has(peer):
		return {}
	return player_data(Net.players[peer]["name"])


## Données du joueur s'il est connu et vivant, {} sinon.
func _alive(peer: int) -> Dictionary:
	var pdata := _data_of(peer)
	if pdata.is_empty() or int(pdata["hp"]) <= 0:
		return {}
	return pdata


func _find(inv: Array, uid: int) -> Dictionary:
	for it in inv:
		if int(it["uid"]) == uid:
			return it
	return {}


## À appeler après tout changement d'inventaire ou de santé d'un joueur.
func _changed(peer: int, pdata: Dictionary) -> void:
	var info: Dictionary = Net.players[peer]
	var weapon := weapon_of(pdata)
	var dead := int(pdata["hp"]) <= 0
	if info["weapon"] != weapon or info["dead"] != dead:
		info["weapon"] = weapon
		info["dead"] = dead
		Net.broadcast_players()
	Net.send_inventory(peer, pdata["items"], int(pdata["hp"]))
	Net.send_body(peer, pdata["corps"], int(pdata["hp"]), age)
	save()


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
	if Net.world != null and not Net.world.reachable(player_pos + Vector3(0, 1.2, 0), item_pos, 0.45):
		Net.notify(peer, "Tu n'arrives pas jusque-là.")
		return
	var type: String = def["type"]
	var inv: Array = pdata["items"]
	var entry := {"uid": item_id, "type": type, "slot": "sac", "x": 0, "y": 0, "rot": false}
	if def.has("etat"):
		entry["etat"] = def["etat"]
	if Items.is_weapon(type) and weapon_of(pdata) == "":
		entry["slot"] = "main"  # une arme va directement en main si la main est libre
	else:
		var spot := Grid.find_spot(inv, type)
		if spot.is_empty():
			Net.notify(peer, "Inventaire plein.")
			return
		entry.merge(spot, true)
	items.erase(item_id)
	_salir(item_pos)
	inv.append(entry)
	Net.broadcast_sound("objet", item_pos)
	Net.broadcast_item_removed(item_id, item_pos)
	_changed(peer, pdata)
	Net.notify_all("%s a pris : %s" % [Net.players[peer]["name"], Items.nom(type)])


func move_item(peer: int, uid: int, slot: String, x: int, y: int, rot: bool) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty():
		return
	if slot == "main":
		if not Items.is_weapon(it["type"]):
			return
		for other in inv:
			if other["slot"] == "main" and int(other["uid"]) != uid:
				Net.notify(peer, "Tu as déjà quelque chose en main.")
				return
		it["slot"] = "main"
	elif slot == "sac":
		if not Grid.can_place(inv, it["type"], x, y, rot, uid):
			return
		it["slot"] = "sac"
		it["x"] = x
		it["y"] = y
		it["rot"] = rot
	else:
		return
	_changed(peer, pdata)


func use_item(peer: int, uid: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var inv: Array = pdata["items"]
	var it := _find(inv, uid)
	if it.is_empty():
		return
	var info: Dictionary = Items.TYPES[it["type"]]
	if not info.has("effet"):
		return
	var effet: Array = info["effet"]
	if effet[0] == "feu":
		if not Net.states.has(peer) or not _light_fire(peer, pdata):
			return
		# Une boîte d'allumettes en contient cinq.
		it["etat"] = float(it.get("etat", info["coups"])) - 1.0
		if float(it["etat"]) <= 0.0:
			inv.erase(it)
		_changed(peer, pdata)
		return
	if effet[0] == "pluie":
		if not rain or not Net.states.has(peer) or not Layout.batiment_ici(Net.states[peer]["pos"].x, Net.states[peer]["pos"].z).is_empty():
			Net.notify(peer, "Il faut être dehors, sous la pluie.")
			return
		it["type"] = "eau_robinet"   # de l'eau à purifier ou à faire bouillir, comme celle du robinet
		Net.notify(peer, "La bouteille se remplit sous la pluie.")
		_changed(peer, pdata)
		return
	if effet[0] == "piles":
		for other in inv:
			if other["type"] == "lampe" and float(other.get("etat", Items.TYPES["lampe"]["charge"])) < float(Items.TYPES["lampe"]["charge"]) * 0.9:
				other["etat"] = Items.TYPES["lampe"]["charge"]
				inv.erase(it)
				Net.notify(peer, "Piles changées.")
				_changed(peer, pdata)
				return
		Net.notify(peer, "Tu n'as pas de lampe à recharger.")
		return
	if effet[0] == "recharger":
		for other in inv:
			if Items.is_gun(other["type"]) and float(other.get("etat", 0.0)) < float(Items.TYPES[other["type"]]["arme"]["coups"]):
				# On ne glisse que ce qui manque : la cartouche en trop reste dans le sac.
				var plein := int(Items.TYPES[other["type"]]["arme"]["coups"])
				var reste := int(it.get("etat", 2.0)) if float(it.get("etat", 2.0)) >= 1.0 else 2
				var mises := mini(reste, plein - int(other.get("etat", 0.0)))
				other["etat"] = float(int(other.get("etat", 0.0)) + mises)
				if reste - mises <= 0:
					inv.erase(it)
				else:
					it["etat"] = float(reste - mises)
				if Net.states.has(peer):
					Net.broadcast_sound("recharge", Net.states[peer]["pos"] + Vector3(0, 1.3, 0))
				_changed(peer, pdata)
				return
		Net.notify(peer, "Tu n'as pas de fusil à recharger.")
		return
	if effet[0] == "purifier":
		# Une pastille rend buvable une bouteille remplie au robinet.
		for other in inv:
			if other["type"] == "eau_robinet":
				other["type"] = "eau"
				inv.erase(it)
				Net.notify(peer, "L'eau est purifiée.")
				_changed(peer, pdata)
				return
		Net.notify(peer, "Tu n'as pas de bouteille d'eau du robinet.")
		return
	var gate := Items.avarie(it, age)
	var resultat: Dictionary = Corps.soigner(pdata["corps"], effet[0], float(effet[1]) * (0.5 if gate else 1.0))
	if resultat["texte"] != "":
		Net.notify(peer, resultat["texte"])
	if not resultat["ok"]:
		return  # l'objet ne servirait à rien : on le garde
	if Net.states.has(peer):
		var bouche: Vector3 = Net.states[peer]["pos"] + Vector3(0, 1.4, 0)
		Net.broadcast_sound("boire" if effet[0] == "boire" else "soin", bouche)
	# Avarié, ou tiré d'un robinet : on risque l'intoxication.
	var risque := 0.7 if gate else float(info.get("risque", 0.0))
	if risque > 0.0 and _rng.randf() < risque:
		pdata["corps"]["intox"] = 1.0
		Net.notify(peer, "Ça avait un drôle de goût." if not gate else "C'était avarié.")
	if info.has("vide"):
		it["type"] = info["vide"]   # il reste la bouteille
		it.erase("etat")
	else:
		inv.erase(it)
	_changed(peer, pdata)


# --- Le temps qu'il fait, le froid, le feu ---

## La température à cet endroit : selon l'heure, la pluie, l'abri d'un toit et la chaleur d'un feu.
func temperature_at(pos: Vector3) -> float:
	var h := Layout.heure(age)
	var t := 12.0 if h >= 8.5 and h < 18.5 else (3.0 if Layout.nuit(h) else 7.0)
	var abrite := not Layout.batiment_ici(pos.x, pos.z).is_empty()
	if abrite:
		t += 6.0
	elif rain:
		t -= 5.0
	for fire_id: int in fires:
		if (fires[fire_id]["pos"] as Vector3).distance_to(pos) <= FIRE_WARMTH:
			t += 20.0
			break
	return t


## Allume un feu devant le joueur : il faut une planche. Renvoie vrai si le feu a pris.
func _light_fire(peer: int, pdata: Dictionary) -> bool:
	var planche := {}
	for it in pdata["items"]:
		if it["type"] == "planche":
			planche = it
	if planche.is_empty():
		Net.notify(peer, "Il te faut une planche à brûler.")
		return false
	var feet: Vector3 = Net.states[peer]["pos"]
	var yaw: float = Net.states[peer]["yaw"]
	var ou := feet + Vector3(-sin(yaw), 0, -cos(yaw)) * 1.1
	ou.y = 0.0
	if rain and Layout.batiment_ici(ou.x, ou.z).is_empty() and _rng.randf() < 0.5:
		Net.notify(peer, "L'allumette s'éteint sous la pluie.")
		return true   # l'allumette est quand même perdue
	(pdata["items"] as Array).erase(planche)
	fires[next_id] = {"pos": ou, "reste": FIRE_TIME}
	Net.broadcast_fire(next_id, ou, FIRE_TIME)
	next_id += 1
	Net.notify(peer, "Le feu prend.")
	return true


func fire_action(peer: int, fire_id: int, action: String) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not fires.has(fire_id) or not Net.states.has(peer):
		return
	var feu: Dictionary = fires[fire_id]
	if (feu["pos"] as Vector3).distance_to(Net.states[peer]["pos"]) > OPENING_RANGE:
		return
	var voulu := "planche" if action == "nourrir" else ("viande_crue" if action == "cuire" else "eau_robinet")
	for it in pdata["items"]:
		if it["type"] != voulu:
			continue
		if action == "nourrir":
			(pdata["items"] as Array).erase(it)
			feu["reste"] = minf(FIRE_MAX, float(feu["reste"]) + FIRE_PLANK)
			Net.broadcast_fire(fire_id, feu["pos"], feu["reste"])
		elif action == "bouillir":
			it["type"] = "eau"
			Net.notify(peer, "L'eau a bouilli : elle est sûre.")
		elif action == "cuire":
			# Cuite, la viande est sûre et se garde plus longtemps ; avariée, la cuisson n'y change rien.
			if not Items.avarie(it, age):
				it["etat"] = age + float(Items.TYPES["viande_cuite"]["perime"]) * Items.JOUR
			it["type"] = "viande_cuite"
			Net.notify(peer, "La viande est cuite.")
		else:
			return
		_changed(peer, pdata)
		return
	Net.notify(peer, "Il te faut une planche." if action == "nourrir" else ("Tu n'as pas de viande à cuire." if action == "cuire" else "Tu n'as pas d'eau du robinet à faire bouillir."))


# --- Le sommeil ---

## Se coucher ou se lever. Endormi, on ne voit rien et on ne peut rien faire : on récupère.
## Un coup, ou un bruit fort tout près, réveille.
func set_asleep(peer: int, asleep: bool, lit_id := -1) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.players.has(peer) or Net.players[peer].get("asleep", false) == asleep:
		return
	if asleep:
		if float(pdata["corps"].get("sommeil", 100.0)) > 75.0:
			Net.notify(peer, "Tu n'as pas sommeil.")
			return
		_beds[peer] = Net.world != null and Net.states.has(peer) and Net.world.bed_near(lit_id, Net.states[peer]["pos"])
		Net.players[peer]["torch"] = false
	Net.players[peer]["asleep"] = asleep
	Net.broadcast_players()


## Réveille en sursaut ceux qui dorment près d'un bruit.
func _wake_near(pos: Vector3, radius: float) -> void:
	for peer: int in Net.players:
		if Net.players[peer].get("asleep", false) and Net.states.has(peer) and (Net.states[peer]["pos"] as Vector3).distance_to(pos) <= radius:
			Net.notify(peer, "Un bruit te réveille.")
			set_asleep(peer, false)


## La lampe torche : il en faut une, avec des piles. Allumée, elle se voit de loin.
func set_torch(peer: int, on: bool) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.players.has(peer):
		return
	if on and _lampe(pdata).is_empty():
		Net.notify(peer, "Tu n'as pas de lampe qui marche.")
		return
	if Net.players[peer].get("torch", false) != on:
		Net.players[peer]["torch"] = on
		Net.broadcast_players()


## La lampe du joueur qui a encore des piles, ou {}.
func _lampe(pdata: Dictionary) -> Dictionary:
	for it in pdata["items"]:
		if it["type"] == "lampe" and float(it.get("etat", Items.TYPES["lampe"]["charge"])) > 0.0:
			return it
	return {}


## Un robinet : on y remplit une bouteille vide, sinon on boit à même le jet. L'eau n'est pas
## sûre, et elle finit par ne plus couler.
func tap(peer: int, meuble_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer):
		return
	var evier := {}
	for m: Dictionary in Layout.meubles(meuble_id / 20):
		if int(m["id"]) == meuble_id and m["genre"] == "evier":
			evier = m
	if evier.is_empty():
		return
	var ou: Vector3 = (evier["monde"] as Transform3D).origin
	var feet: Vector3 = Net.states[peer]["pos"]
	if Vector2(feet.x - ou.x, feet.z - ou.z).length() > OPENING_RANGE:
		return
	if age > WATER_DAYS * Items.JOUR:
		Net.notify(peer, "Le robinet crache un peu d'air. Plus une goutte.")
		return
	for it in pdata["items"]:
		if it["type"] == "bouteille_vide":
			it["type"] = "eau_robinet"
			Net.notify(peer, "Bouteille remplie au robinet.")
			_noise(ou + Vector3(0, 1.0, 0), 3.0, "boire")
			_changed(peer, pdata)
			return
	var resultat: Dictionary = Corps.soigner(pdata["corps"], "boire", 30.0)
	Net.notify(peer, "Tu bois au robinet." if resultat["ok"] else resultat["texte"])
	if not resultat["ok"]:
		return
	_noise(ou + Vector3(0, 1.0, 0), 3.0, "boire")
	if _rng.randf() < float(Items.TYPES["eau_robinet"]["risque"]):
		pdata["corps"]["intox"] = 1.0
		Net.notify(peer, "Ça avait un drôle de goût.")
	_changed(peer, pdata)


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
	inv.erase(it)
	_add_world_item(int(it["uid"]), it["type"], _ground_spot(peer, it["type"], forward * 0.9), it.get("etat", -1.0))
	_changed(peer, pdata)


## "etat" : pour un objet qui se périme, l'âge du monde auquel il sera avarié. Sans indication,
## un objet périssable qui apparaît est frais : il lui reste entre un tiers et la totalité de sa durée.
func _add_world_item(item_id: int, type: String, pos: Vector3, etat := -1.0) -> void:
	items[item_id] = {"type": type, "pos": pos}
	_salir(pos)
	if Items.is_gun(type):
		items[item_id]["etat"] = maxf(etat, 0.0)   # pour une arme à feu : les coups chargés
	elif type == "lampe":
		# Une lampe trouvée a des piles entamées.
		items[item_id]["etat"] = etat if etat >= 0.0 else float(Items.TYPES["lampe"]["charge"]) * _rng.randf_range(0.3, 1.0)
	elif Items.s_use(type):
		# Une arme blanche trouvée a déjà servi : il lui reste entre la moitié et la totalité de sa solidité.
		if etat < 0.0:
			etat = float(Items.TYPES[type]["arme"]["solidite"]) * _rng.randf_range(0.5, 1.0)
		items[item_id]["etat"] = etat
	elif Items.TYPES[type].has("perime"):
		if etat < 0.0:
			etat = age + float(Items.TYPES[type]["perime"]) * Items.JOUR * _rng.randf_range(0.35, 1.0)
		items[item_id]["etat"] = etat
	Net.broadcast_item_added(item_id, type, pos)


## Endroit où poser un objet au sol, à côté d'un joueur.
func _ground_spot(peer: int, type: String, offset: Vector3) -> Vector3:
	var feet: Vector3 = Net.states[peer]["pos"] if Net.states.has(peer) else Layout.player_spawn(peer)
	var size: Vector3 = Items.TYPES[type]["taille"]
	if Net.world == null:
		return feet + offset + Vector3(0, size.y / 2.0, 0)
	return Net.world.place_on_ground(feet, offset, size.y / 2.0)


# --- Les zombies qui arrivent avec le temps ---

## Ajoute un zombie au monde, en cours de partie. Renvoie son id.
func spawn_zombie(genre: String, pos: Vector3) -> int:
	var id := 0
	for existing: int in zombies:
		id = maxi(id, existing + 1)
	for existing: int in dormants:
		id = maxi(id, existing + 1)
	zombies[id] = {"pos": pos, "yaw": _rng.randf() * TAU, "hp": ZOMBIE_HP * (3 if genre == "coriace" else 1), "mode": "idle", "genre": genre}
	if genre == "casque":
		zombies[id]["casque"] = HELMET
	_arrives[id] = Time.get_ticks_msec()
	Net.broadcast_zombie_added(id, zombies[id])
	return id


## Les zombies debout à moins de "rayon" de ce point, éveillés ou non.
func _alive_zombies(pos: Vector3, rayon := 300.0) -> int:
	var n := 0
	for fiches: Dictionary in [zombies, dormants]:
		for id: int in fiches:
			if fiches[id]["mode"] != "dead" and (fiches[id]["pos"] as Vector3).distance_to(pos) < rayon:
				n += 1
	return n


# --- Les zombies loin de tout le monde ---
# Un zombie n'a un corps (qui voit, entend, marche, se cogne aux murs) que près d'un joueur.
# Plus loin, il n'est plus qu'une fiche : il dérive lentement, et marche vers les grands bruits.

const EVEIL := 125.0          # à moins de ça d'un joueur, il reprend corps
const SOMMEIL := 160.0        # au-delà de ça de tous les joueurs, il le perd
const PAS_LOINTAIN := 1.3     # mètres par seconde, quand il va quelque part sans qu'on le voie
var _veille := 0.0
var dalles_ecrites := 0       # pour les mesures : nombre de fichiers de dalle écrits depuis le lancement
var _arrives: Dictionary = {}   # id -> l'instant où il est apparu : il garde son corps quelques secondes


func _veiller(dt: float) -> void:
	var joueurs: Array[Vector3] = []
	for peer: int in Net.states:
		if Net.states[peer].has("pos"):
			joueurs.append(Net.states[peer]["pos"])
	if joueurs.is_empty():
		return
	_suivre_joueurs()
	for id: int in zombies.keys():
		if _au_plus_pres(zombies[id]["pos"], joueurs) > SOMMEIL and Time.get_ticks_msec() - int(_arrives.get(id, -10000)) > 3000:
			_arrives.erase(id)
			var fiche: Dictionary = zombies[id]
			if Net.world != null:
				var but: Variant = Net.world.zombie_goal(id)
				if but != null:
					fiche["but"] = but
			zombies.erase(id)
			dormants[id] = fiche
			Net.broadcast_zombie_removed(id)
	for id: int in dormants.keys():
		var fiche: Dictionary = dormants[id]
		if _au_plus_pres(fiche["pos"], joueurs) < EVEIL:
			dormants.erase(id)
			zombies[id] = fiche
			Net.broadcast_zombie_added(id, fiche)
			continue
		if fiche["mode"] == "dead":
			continue
		var ici: Vector3 = fiche["pos"]
		if not fiche.has("but"):
			# De temps en temps, il change de place.
			if _rng.randf() < 0.01 * dt:
				var angle := _rng.randf() * TAU
				fiche["but"] = ici + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(4.0, 14.0)
			continue
		var vers: Vector3 = (fiche["but"] as Vector3) - ici
		vers.y = 0.0
		if vers.length() < 1.5:
			fiche.erase("but")
			continue
		var pas := vers.normalized() * minf(PAS_LOINTAIN * dt, vers.length())
		var la := ici + pas
		# Il ne traverse pas les murs : devant une maison, il la longe, ou renonce.
		if Layout.batiment_ici(ici.x, ici.z, 0.4).is_empty() and not Layout.batiment_ici(la.x, la.z, 0.4).is_empty():
			la = ici + Vector3(-pas.z, 0, pas.x)
			if not Layout.batiment_ici(la.x, la.z, 0.4).is_empty():
				fiche.erase("but")
				continue
		la.x = clampf(la.x, -Layout.LONG + 2.0, Layout.LONG - 2.0)
		la.z = clampf(la.z, -Layout.TERRAIN + 2.0, Layout.TERRAIN - 2.0)
		fiche["pos"] = la
		fiche["yaw"] = atan2(-pas.x, -pas.z)


func _au_plus_pres(pos: Vector3, points: Array[Vector3]) -> float:
	var d := INF
	for p in points:
		d = minf(d, p.distance_to(pos))
	return d


## « de Bruno », « d'Alice ».
static func _de(nom: String) -> String:
	return ("d'" if nom.substr(0, 1).to_lower() in "aeiouyhéèêàâîïôù" else "de ") + nom


func _count_genre(genre: String) -> int:
	var n := 0
	for fiches: Dictionary in [zombies, dormants]:
		for id: int in fiches:
			if fiches[id]["mode"] != "dead" and fiches[id].get("genre", "") == genre:
				n += 1
	return n


## Chaque nouveau jour amène une vague par les routes. Les claqueurs apparaissent le deuxième
## jour, les casqués le troisième : l'épidémie a eu le temps de gagner les casernes.
func _arrivals(day: int) -> void:
	# La vague vient vers un des survivants, par la route, des deux côtés.
	var vivants: Array[Vector3] = []
	for peer: int in Net.states:
		if Net.players.has(peer) and not Net.players[peer]["dead"] and Net.states[peer].has("pos"):
			vivants.append(Net.states[peer]["pos"])
	var chez: Vector3 = vivants[_rng.randi() % vivants.size()] if not vivants.is_empty() else Vector3.ZERO
	var au_village := Layout.ZONE.grow(30.0).has_point(Vector2(chez.x, chez.z))
	var count := mini(3 + day, MAX_ZOMBIES - _alive_zombies(chez))
	for i in count:
		var tirage := _rng.randf()
		var genre := "rodeur"
		if day >= 2 and tirage < 0.3:
			genre = "casque"
		elif day >= 1 and tirage < 0.5:
			genre = "claqueur"
		elif day >= 4 and tirage < 0.6 and _count_genre("coriace") < 2:
			genre = "coriace"
		elif tirage > 0.85:
			genre = "vif"
		if au_village:
			var porte: Vector3 = Layout.ARRIVEES[_rng.randi() % Layout.ARRIVEES.size()]
			spawn_zombie(genre, porte + Vector3(_rng.randf_range(-2.0, 2.0), 0, _rng.randf_range(-2.0, 2.0)))
			continue
		# Hors du village : ils arrivent de loin sur la route, et marchent vers là où l'on se trouvait.
		var x := clampf(chez.x + (1.0 if _rng.randf() < 0.5 else -1.0) * _rng.randf_range(190.0, 260.0), -Layout.LONG + 10.0, Layout.LONG - 10.0)
		var id := spawn_zombie(genre, Vector3(x, 0, Layout.z_route(x) + _rng.randf_range(-2.5, 2.5)))
		var angle := _rng.randf() * TAU
		zombies[id]["but"] = chez + Vector3(cos(angle), 0, sin(angle)) * _rng.randf_range(5.0, 30.0)


## Un grand bruit porte loin : les zombies sans corps, au-delà de la vue, se mettent en route.
func _alerter_lointains(pos: Vector3, rayon: float) -> void:
	for id: int in dormants:
		var fiche: Dictionary = dormants[id]
		if fiche["mode"] != "dead" and (fiche["pos"] as Vector3).distance_to(pos) < rayon * (0.6 if rain else 1.0):
			fiche["but"] = pos


# --- Portes et fenêtres ---

func _spec(opening_id: int) -> Dictionary:
	if not _specs.has(opening_id):
		# Bâtiment par bâtiment : la carte en compte des milliers.
		Layout.batiments()
		if opening_id / 10 < 0 or opening_id / 10 >= Layout._bats.size():
			return {}
		for o: Dictionary in Layout.ouvertures(opening_id / 10):
			_specs[int(o["id"])] = o
	return _specs.get(opening_id, {})


## Un bruit qui attire les zombies, et un son que tout le monde entend.
func _noise(pos: Vector3, radius: float, sound: String) -> void:
	if sound != "":
		Net.broadcast_sound(sound, pos)
	_wake_near(pos, radius * 1.2)
	if Net.world != null:
		for zombie in Net.world.zombie_nodes():
			zombie.hear(pos, radius)
	_alerter_lointains(pos, radius)


func _opening_changed(opening_id: int) -> void:
	_salir(Layout.batiments()[opening_id / 10]["c"])
	Net.broadcast_opening(opening_id, openings[opening_id])
	save()


func opening_action(peer: int, opening_id: int, action: String) -> void:
	var pdata := _alive(peer)
	var spec := _spec(opening_id)
	if pdata.is_empty() or spec.is_empty() or not openings.has(opening_id) or not Net.states.has(peer):
		return
	var centre := Layout.centre_ouverture(spec)
	var feet: Vector3 = Net.states[peer]["pos"]
	if Vector2(feet.x - centre.x, feet.z - centre.z).length() > OPENING_RANGE:
		return
	var state: Dictionary = openings[opening_id]
	var inside := (feet - centre).dot(Layout.dehors(spec)) < 0.0
	if spec["type"] == "porte":
		if int(state["pv"]) <= 0:
			return  # défoncée : elle ne ferme plus
		match action:
			"basculer":
				# Un appui : on manœuvre la porte doucement. Un second pendant qu'elle bouge :
				# on la pousse ou on la claque d'un coup, et ça s'entend.
				if _gestes.has(opening_id):
					var cible: bool = _gestes[opening_id]["cible"]
					_gestes.erase(opening_id)
					_door_done(opening_id, cible, true)
					return
				if int(state.get("planches", 0)) > 0:
					Net.notify(peer, "Elle est barricadée.")
					return
				if not state["ouverte"] and state["verrou"] and not inside:
					Net.notify(peer, "C'est verrouillé.")
					return
				_gestes[opening_id] = {"cible": not state["ouverte"], "reste": DOOR_SLOW}
				Net.broadcast_opening_moving(opening_id, not state["ouverte"], DOOR_SLOW)
				return
			"verrouiller":
				if state["ouverte"] or not inside:
					return
				state["verrou"] = not state["verrou"]
				Net.notify(peer, "Porte verrouillée." if state["verrou"] else "Porte déverrouillée.")
			"barricader":
				if state["ouverte"] or _gestes.has(opening_id):
					Net.notify(peer, "Ferme-la d'abord.")
					return
				if not _clouer(peer, pdata, state, centre):
					return
			"arracher":
				if not _arracher(peer, pdata, state, centre, feet):
					return
			"forcer":
				if int(state.get("planches", 0)) > 0:
					Net.notify(peer, "Elle est barricadée.")
					return
				if state["ouverte"] or not state["verrou"]:
					return
				state["verrou"] = false
				state["ouverte"] = true
				# Au pied-de-biche, c'est plus propre : moins de bruit, moins de dégâts.
				var outil := weapon_of(pdata) == "pied_de_biche"
				state["pv"] = maxi(20, int(state["pv"]) - (20 if outil else 40))  # une porte forcée tient moins bien
				_noise(centre, 8.0 if outil else 14.0, "porte_force")
			_:
				return
	else:
		match action:
			"casser":
				if not state["vitre"]:
					return
				if int(state["planches"]) > 0:
					Net.notify(peer, "Les planches gênent : arrache-les d'abord.")
					return
				state["vitre"] = false
				_noise(centre, 18.0, "verre")
				# À mains nues, une fois sur deux on s'ouvre la main.
				if weapon_of(pdata) == "" and _rng.randf() < 0.5:
					Corps.coupure(pdata["corps"], "bras droit", _rng)
					Net.notify(peer, "Tu t'es ouvert la main sur le verre.")
					Net.send_body(peer, pdata["corps"], int(pdata["hp"]), age)
			"barricader":
				if not _clouer(peer, pdata, state, centre):
					return
			"arracher":
				if not _arracher(peer, pdata, state, centre, feet):
					return
			"franchir":
				if state["vitre"] or int(state["planches"]) > 0:
					return
				_noise(centre, 5.0, "")
				# Les éclats restés dans le cadre : une fois sur trois, on s'y entaille en passant.
				if _rng.randf() < 0.33:
					Corps.coupure(pdata["corps"], "jambe gauche" if _rng.randf() < 0.5 else "jambe droite", _rng)
					Net.notify(peer, "Tu t'es entaillé la jambe sur les éclats.")
					Net.send_body(peer, pdata["corps"], int(pdata["hp"]), age)
				return
			_:
				return
	_opening_changed(opening_id)


## Cloue une planche sur une porte ou une fenêtre : il faut la planche et un marteau.
func _clouer(peer: int, pdata: Dictionary, state: Dictionary, centre: Vector3) -> bool:
	if int(state.get("planches", 0)) >= Layout.PLANCHES_MAX:
		Net.notify(peer, "Il n'y a plus de place pour une planche.")
		return false
	var planche := {}
	var marteau := false
	for it in pdata["items"]:
		if it["type"] == "planche":
			planche = it
		if it["type"] == "marteau":
			marteau = true
	if planche.is_empty():
		Net.notify(peer, "Il te faut une planche.")
		return false
	if not marteau:
		Net.notify(peer, "Il te faut un marteau pour la clouer.")
		return false
	(pdata["items"] as Array).erase(planche)
	state["planches"] = int(state.get("planches", 0)) + 1
	state["bois"] = PLANK_HP
	_noise(centre, 14.0, "planche")
	_changed(peer, pdata)
	return true


func _arracher(peer: int, pdata: Dictionary, state: Dictionary, centre: Vector3, feet: Vector3) -> bool:
	if int(state.get("planches", 0)) <= 0:
		return false
	state["planches"] = int(state["planches"]) - 1
	state["bois"] = PLANK_HP
	_noise(centre, 8.0, "planche")
	# La planche va dans le sac s'il y a la place, sinon elle tombe au sol.
	var inv: Array = pdata["items"]
	var spot := Grid.find_spot(inv, "planche")
	if spot.is_empty():
		_add_world_item(next_id, "planche", _ground_spot(peer, "planche", (feet - centre).normalized() * 0.3))
	else:
		var entry := {"uid": next_id, "type": "planche", "slot": "sac", "x": 0, "y": 0, "rot": false}
		entry.merge(spot, true)
		inv.append(entry)
	next_id += 1
	_changed(peer, pdata)
	return true


## Fin d'une manœuvre de porte. "fort" : poussée ou claquée d'un coup. En douceur, elle ne
## s'entend presque pas, sauf si elle grince : ça dépend de la porte et de son état.
func _door_done(opening_id: int, cible: bool, fort: bool) -> void:
	var state: Dictionary = openings[opening_id]
	if int(state["pv"]) <= 0 or state["ouverte"] == cible:
		return
	var centre := Layout.centre_ouverture(_spec(opening_id))
	state["ouverte"] = cible
	if cible:
		state["verrou"] = false
	var son := "porte_ouvre" if cible else "porte_ferme"
	if fort:
		Net.broadcast_sound(son, centre, 3.0)
		_noise(centre, DOOR_LOUD, "")
	else:
		var risque := clampf(float(state.get("grince", 0.3)) * 0.6 + float(Layout.PORTE_PV - int(state["pv"])) * 0.008, 0.0, 1.0)
		if _rng.randf() < risque:
			_noise(centre, DOOR_CREAK, "porte_grince")
		else:
			Net.broadcast_sound(son, centre, -14.0)
			_noise(centre, DOOR_QUIET, "")
	_opening_changed(opening_id)


## Fouiller un meuble : son contenu sort, posé dessus s'il est bas, par terre devant sinon.
func search(peer: int, container_id: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not hidden.has(container_id) or searched.get(container_id, false) or not Net.states.has(peer):
		return
	var meuble := {}
	for m: Dictionary in Layout.meubles(container_id / 20):
		if int(m["id"]) == container_id:
			meuble = m
	if meuble.is_empty():
		return
	var repere: Transform3D = meuble["monde"]
	var feet: Vector3 = Net.states[peer]["pos"]
	if Vector2(feet.x - repere.origin.x, feet.z - repere.origin.z).length() > OPENING_RANGE:
		return
	var taille: Vector3 = meuble["taille"]
	# Pas à travers un mur : si quelque chose arrête le bras, ce doit être le meuble lui-même.
	if Net.world != null:
		var touche: Variant = Net.world.first_hit(feet + Vector3(0, 1.2, 0), repere.origin + Vector3(0, minf(taille.y * 0.5, 1.0), 0))
		if touche != null:
			var loc: Vector3 = repere.affine_inverse() * (touche as Vector3)
			if absf(loc.x) > taille.x / 2.0 + 0.06 or absf(loc.z) > taille.z / 2.0 + 0.06:
				Net.notify(peer, "Tu n'arrives pas jusque-là.")
				return
	searched[container_id] = true
	var contenu: Array = hidden[container_id]
	# Le devant du meuble : le côté où se tient celui qui fouille.
	var devant := 1.0 if (repere.affine_inverse() * feet).z >= 0.0 else -1.0
	for i in contenu.size():
		var type: String = contenu[i]
		var size: Vector3 = Items.TYPES[type]["taille"]
		var ecart := (float(i) - float(contenu.size() - 1) / 2.0) * minf(0.35, taille.x / float(contenu.size() + 1))
		var ou := Vector3(ecart, taille.y + size.y / 2.0, 0.0)
		if taille.y > 1.2:
			ou = Vector3(ecart, size.y / 2.0, devant * (taille.z / 2.0 + 0.3))
		_add_world_item(next_id, type, repere * ou, 1.0 if type == "fusil" else -1.0)   # le fusil : une cartouche dedans
		next_id += 1
	hidden[container_id] = []
	_noise(repere.origin + Vector3(0, 1.0, 0), 3.0, "objet")
	if contenu.is_empty():
		Net.notify(peer, "Il n'y a rien.")
	_salir(Layout.batiments()[container_id / 20]["c"])
	Net.broadcast_container(container_id)
	save()


## Un zombie cogne sur une porte fermée. Elle finit par céder.
func opening_hit(opening_id: int, damage: int) -> void:
	var spec := _spec(opening_id)
	if spec.is_empty() or spec["type"] != "porte":
		return
	var state: Dictionary = openings[opening_id]
	if state["ouverte"] or int(state["pv"]) <= 0:
		return
	var centre := Layout.centre_ouverture(spec)
	# Ils ne tiennent pas à dix devant une porte : au plus deux y cognent vraiment.
	if Net.clock - float(_door_hit.get(opening_id, -10.0)) < 0.5:
		return
	_door_hit[opening_id] = Net.clock
	# Les planches encaissent d'abord, une par une.
	if int(state.get("planches", 0)) > 0:
		state["bois"] = int(state.get("bois", PLANK_HP)) - damage
		if int(state["bois"]) <= 0:
			state["planches"] = int(state["planches"]) - 1
			state["bois"] = PLANK_HP
			Net.broadcast_sound("planche", centre)
			_opening_changed(opening_id)
		else:
			Net.broadcast_sound("porte_cogne", centre)
		return
	# Le pêne tient la porte dans son cadre : verrouillée, elle encaisse trois fois mieux.
	if state["verrou"]:
		damage = maxi(1, int(round(float(damage) * 0.34)))
	state["pv"] = maxi(0, int(state["pv"]) - damage)
	if int(state["pv"]) == 0:
		state["ouverte"] = true
		state["verrou"] = false
		Net.broadcast_sound("porte_force", centre)
	else:
		Net.broadcast_sound("porte_cogne", centre)
	_opening_changed(opening_id)


# --- Combat ---

func attack(peer: int) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty() or not Net.states.has(peer) or Net.world == null:
		return
	var weapon: Dictionary = Items.arme(Net.players[peer]["weapon"])
	var now := Net.clock
	if now - float(_last_attack.get(peer, -10.0)) < float(weapon["delai"]) * 0.85:
		return
	_last_attack[peer] = now
	if weapon.get("feu", false):
		_shoot(peer, pdata, weapon)
		return
	Net.broadcast_player_attack(peer)

	var state: Dictionary = Net.states[peer]
	var feet: Vector3 = state["pos"]
	var yaw: float = state["yaw"]
	var pitch: float = state["pitch"]
	var eye := feet + Vector3(0, 1.0 if state.get("crouched", false) else 1.6, 0)
	var forward := Vector3(-sin(yaw), 0, -cos(yaw))
	# Le coup part là où l'on regarde : il touche le zombie le plus proche de l'axe du regard,
	# et l'endroit visé (tête, corps, jambes) décide de ce qu'il fait.
	var touche: Node = null
	var ecart_min := 0.6
	var avance := 0.0
	for zombie in Net.world.zombie_nodes():
		if zombie.is_dead():
			continue
		zombie.hear(feet, ATTACK_NOISE)
		var to: Vector3 = zombie.global_position - feet
		to.y = 0
		var dist := to.length()
		if dist > float(weapon["portee"]):
			continue
		var le_long := to.dot(forward)
		if le_long < 0.0 and dist > 0.4:
			continue
		var ecart := (to - forward * le_long).length()
		if ecart >= ecart_min:
			continue
		if not Net.world.line_clear(eye, zombie.global_position + Vector3(0, 1.2, 0)):
			continue
		touche = zombie
		ecart_min = ecart
		avance = maxf(le_long, 0.3)
	# Du gibier à portée de main, plus près de l'axe que tout zombie : c'est lui qui prend. Une
	# bête couchée, à bout de forces, s'achève d'un coup de lame.
	var gibier: Array = faune.a_portee(feet, forward, float(weapon["portee"]), ecart_min)
	if not gibier.is_empty():
		var bete: Dictionary = faune.animaux[gibier[0]]
		faune.toucher(gibier[0], weapon, bete["mode"] == "couche" and weapon.get("pointe", false), feet, peer)
		_wear(peer, pdata, 1.0)
		return
	if touche == null:
		return
	var hauteur: float = (eye.y + tan(pitch) * avance - float(touche.global_position.y)) / float(touche.stature)
	var zone := "corps"
	if touche.is_down():
		zone = "tete"   # à terre, il n'y a plus qu'à achever
	elif hauteur >= HEAD_LOW and hauteur <= HEAD_HIGH and ecart_min <= HEAD_WIDTH:
		zone = "tete"
	elif hauteur < LEGS_HIGH:
		zone = "jambes"
	touche.hurt(weapon, zone, feet, peer)
	_wear(peer, pdata, 3.0 if touche.genre == "casque" and zone == "tete" else 1.0)


## Une arme blanche s'use à chaque coup qui porte (plus vite contre un casque), puis casse.
func _wear(peer: int, pdata: Dictionary, coups: float) -> void:
	for it in pdata["items"]:
		if it["slot"] != "main" or not Items.s_use(it["type"]):
			continue
		var plein := float(Items.TYPES[it["type"]]["arme"]["solidite"])
		it["etat"] = float(it.get("etat", plein)) - coups
		if float(it["etat"]) <= 0.0:
			(pdata["items"] as Array).erase(it)
			Net.notify(peer, "%s casse entre tes mains." % Items.nom(it["type"]))
			if Net.states.has(peer):
				Net.broadcast_sound("porte_force", Net.states[peer]["pos"] + Vector3(0, 1.2, 0))
			_changed(peer, pdata)
		else:
			Net.send_inventory(peer, pdata["items"], int(pdata["hp"]))
		return


## Un coup de feu : la décharge part droit devant le regard et touche le premier zombie sur
## sa route, à la tête si on a visé juste. Tout le village l'entend.
func _shoot(peer: int, pdata: Dictionary, weapon: Dictionary) -> void:
	var state: Dictionary = Net.states[peer]
	var feet: Vector3 = state["pos"]
	var yaw: float = state["yaw"]
	var pitch: float = state["pitch"]
	var eye := feet + Vector3(0, 1.0 if state.get("crouched", false) else 1.6, 0)
	var fusil := {}
	for it in pdata["items"]:
		if it["slot"] == "main":
			fusil = it
	if fusil.is_empty() or float(fusil.get("etat", 0.0)) < 1.0:
		Net.broadcast_sound("arme_vide", eye)
		return
	fusil["etat"] = float(fusil["etat"]) - 1.0
	Net.broadcast_player_attack(peer)
	Net.broadcast_sound("tir", eye)
	var dir := Vector3(-sin(yaw) * cos(pitch), sin(pitch), -cos(yaw) * cos(pitch))
	var touche: Node = null
	var plus_pres := float(weapon["portee"])
	var a_la_tete := false
	_alerter_lointains(feet, GUN_NOISE * 2.8)
	for zombie in Net.world.zombie_nodes():
		if zombie.is_dead():
			continue
		zombie.hear(feet, GUN_NOISE)
		var pied: Vector3 = zombie.global_position
		# La gerbe de plombs s'élargit avec la distance, puis perd sa force.
		var tete: Vector3 = pied + Vector3(0, 0.25 if zombie.is_down() else 1.62 * float(zombie.stature), 0)
		var le_long := (tete - eye).dot(dir)
		if le_long < 0.2 or le_long > plus_pres:
			continue
		var gerbe := 0.16 + 0.012 * le_long
		var ecart_tete := (tete - (eye + dir * le_long)).length()
		var torse: Vector3 = pied + Vector3(0, 0.2 if zombie.is_down() else 1.05 * float(zombie.stature), 0)
		var le_long_torse := (torse - eye).dot(dir)
		var ecart_torse := (torse - (eye + dir * le_long_torse)).length()
		if ecart_tete > gerbe and ecart_torse > 0.38 + 0.012 * le_long:
			continue
		if not Net.world.line_clear(eye, torse):
			continue
		touche = zombie
		plus_pres = le_long
		a_la_tete = ecart_tete <= gerbe
	# Le gibier : la gerbe de plombs s'élargit et s'essouffle avec la distance.
	var gibier: Array = faune.viser(eye, dir, plus_pres, 0.012)
	if not gibier.is_empty():
		faune.toucher(gibier[0], weapon, gibier[2], feet, peer, clampf(1.25 - float(gibier[1]) / float(weapon["portee"]), 0.3, 1.0))
	elif touche != null:
		touche.hurt(weapon, "tete" if a_la_tete else "corps", feet, peer)
	faune.detonation(feet)
	_changed(peer, pdata)


## "by_zombie" : le coup laisse une plaie (morsure ou entaille) en plus des dégâts.
func damage_player(peer: int, amount: int, by_zombie := false) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	pdata["hp"] = maxi(0, int(pdata["hp"]) - amount)
	if Net.players[peer].get("asleep", false):
		Net.players[peer]["asleep"] = false
		Net.broadcast_players()
	if int(pdata["hp"]) == 0:
		_kill(peer, pdata)
		return
	if by_zombie:
		Net.notify(peer, Corps.coup_de_zombie(pdata["corps"], _rng))
	if Net.states.has(peer):
		Net.broadcast_sound("douleur", Net.states[peer]["pos"] + Vector3(0, 1.5, 0))
	_changed(peer, pdata)


## Un joueur annonce un atterrissage brutal.
func fall(peer: int, speed: float) -> void:
	var pdata := _alive(peer)
	if pdata.is_empty():
		return
	var avant: int = (pdata["corps"]["plaies"] as Array).size()
	var degats: int = Corps.chute(pdata["corps"], clampf(speed, 0.0, 60.0), _rng)
	if degats <= 0:
		return
	if (pdata["corps"]["plaies"] as Array).size() > avant:
		Net.notify(peer, "Ta jambe a craqué en touchant le sol.")
	pdata["hp"] = maxi(0, int(pdata["hp"]) - degats)
	if int(pdata["hp"]) == 0:
		_kill(peer, pdata, "d'une chute")
	else:
		_changed(peer, pdata)


## Le joueur meurt : tout ce qu'il portait tombe au sol autour de lui.
func _kill(peer: int, pdata: Dictionary, cause := "") -> void:
	pdata["hp"] = 0
	if Net.states.has(peer):
		Net.broadcast_sound("mort", Net.states[peer]["pos"] + Vector3(0, 1.2, 0))
	var inv: Array = pdata["items"]
	for i in inv.size():
		var it: Dictionary = inv[i]
		var angle := TAU * float(i) / float(inv.size())
		var offset := Vector3(cos(angle), 0, sin(angle)) * 0.6
		_add_world_item(int(it["uid"]), it["type"], _ground_spot(peer, it["type"], offset), it.get("etat", -1.0))
	pdata["items"] = []
	Net.players[peer]["torch"] = false
	Net.players[peer]["asleep"] = false
	_changed(peer, pdata)
	Net.broadcast_players()
	# Le corps reste là, et finira par se relever (plus vite si c'est la morsure qui l'a tué).
	if Net.states.has(peer):
		_bodies.append({"pos": Net.states[peer]["pos"], "reste": rise_delay * (0.25 if cause == "de sa morsure" else 1.0), "nom": Net.players[peer]["name"]})
	if cause == "":
		Net.notify_all("%s n'a pas survécu." % Net.players[peer]["name"])
	else:
		Net.notify_all("%s n'a pas survécu : mort %s." % [Net.players[peer]["name"], cause])


func respawn(peer: int) -> void:
	var pdata := _data_of(peer)
	if pdata.is_empty() or int(pdata["hp"]) > 0:
		return
	pdata["hp"] = MAX_HP
	pdata["corps"] = Corps.neuf()
	# Tant que le joueur n'a pas redonné sa position, il n'est plus là où il est tombé.
	if Net.states.has(peer):
		Net.states[peer]["pos"] = Layout.respawn_point(peer)
	_changed(peer, pdata)
	Net.send_respawn(peer)


func zombie_killed(by_peer: int) -> void:
	var who := "Quelqu'un"
	if Net.players.has(by_peer):
		who = Net.players[by_peer]["name"]
	Net.notify_all("%s a tué un zombie." % who)
	save()
