extends Node
## Tests automatiques, lancés avec --test=SCENARIO (voir main.gd). Le jeu tourne normalement
## et ce script joue à la place du joueur, puis affiche ce qui a réussi ou échoué.
##   objets       : ramasser, ranger, porter, manger, boire, lire, ouvrir une conserve à l'établi
##   persistance  : après "objets" et relance de l'hôte, tout doit être resté en l'état
##   combat       : un zombie arrive, on le tue à la batte (hôte seul)
##   mort         : se laisser tuer ; les objets tombent, le corps se relève, on revient par la route
##   poursuite    : le zombie défonce la porte pour rejoindre un joueur enfermé chez lui
##   epidemie     : de la vie normale à l'annonce, aux premiers morts, au bombardement
##   corps        : soif, robinet, sommeil qui accélère le temps
##   animal       : le chien suit, a faim, se nourrit, aboie quand un mort approche
##   remede       : réunir les éléments, lancer le générateur, fabriquer et verser le remède
##   reseau       : chez un joueur qui a rejoint : porte, robinet, lit, lampe, tout passe par l'hôte
##   vue-inventaire, vue-rue : pas de vérification, seulement une capture (--screenshot=CHEMIN)
## Les scénarios qui s'appuient sur la logique de l'hôte (tous sauf objets et persistance)
## ne se lancent que chez l'hôte.

const Grid := preload("res://scripts/grid.gd")
const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")

var scenario := ""
var screenshot := ""

var _failed := 0
var _radios: Array = []
var _events: Array = []
var _actor_events: Array = []
var _crafts: Array = []
var _death_text := ""


func _ready() -> void:
	get_tree().create_timer(170.0 if not scenario.begins_with("vue-") else 1500.0).timeout.connect(_timeout)
	Net.radio.connect(func(text: String, alerte: bool) -> void: _radios.append([text, alerte]))
	Net.world_event.connect(func(what: String, _pos: Vector3, _data: Dictionary) -> void: _events.append(what))
	Net.actor_event.connect(func(id: int, what: String) -> void: _actor_events.append([id, what]))
	Net.crafted.connect(func(ok: bool, rid: String) -> void: _crafts.append([ok, rid]))
	Net.died.connect(func(text: String) -> void: _death_text = text)
	await Net.started
	await _wait(1.0)
	print("TEST scenario=%s pseudo=%s joueurs=%d objets=%d personnages=%d" % [scenario, Net.my_name, Net.players.size(), Net.world_items.size(), Net.actors.size()])
	match scenario:
		"objets":
			await _objets()
		"persistance":
			_persistance()
		"combat":
			await _combat()
		"mort":
			await _mort()
		"poursuite":
			await _poursuite()
		"epidemie":
			await _epidemie()
		"corps":
			await _corps()
		"animal":
			await _animal()
		"remede":
			await _remede()
		"reseau":
			await _reseau()
		"vue-inventaire":
			await _vue_inventaire()
		"vue-rue":
			await _vue_rue()
		"vue-habitant":
			await _vue_habitant()
		_:
			_check("scenario connu", false)
	print("TEST termine : %d echec(s)" % _failed)
	get_tree().quit(_failed)


# --- Scénarios ---

func _objets() -> void:
	_check("sante 100 au depart", Net.health == 100)
	_check("depart dans la maison", not Layout.building_at(_me().global_position).is_empty())
	_check("veste portee au depart", _item("veste").get("slot", "") == "porte")
	_check("fiche du corps recue", Net.status.has("corps") and Net.status.has("effets"))

	# Ramasser : le couteau va en main, le reste dans le sac.
	_check("couteau ramasse", await _take("couteau"))
	_check("couteau en main", _item("couteau").get("slot", "") == "main")
	_check("arme annoncee aux autres", Net.players[Net.my_id()]["weapon"] == "couteau")
	_check("conserve ramassee", await _take("conserve"))
	_check("eau ramassee", await _take("eau"))
	_check("pain ramasse", await _take("pain"))
	_check("livre ramasse", await _take("livre"))

	# Ranger dans la grille.
	var eau := int(_item("eau")["uid"])
	var ex := -1
	var ey := -1
	for y in Grid.ROWS - 1:
		for x in range(Grid.COLS - 1, -1, -1):
			if ex < 0 and Grid.can_place(Net.inventory, "eau", x, y, true, eau):
				ex = x
				ey = y
	Net.request_move(eau, "sac", ex, ey, true)
	await _wait(0.3)
	var e := _item("eau")
	_check("eau deplacee et pivotee en (%d,%d)" % [ex, ey], int(e["x"]) == ex and int(e["y"]) == ey and e["rot"] == true)
	var conserve := _item("conserve")
	Net.request_move(eau, "sac", int(conserve["x"]), int(conserve["y"]), false)
	await _wait(0.3)
	_check("chevauchement refuse", int(_item("eau")["x"]) == ex)
	Net.request_move(eau, "sac", Grid.COLS, 0, true)
	await _wait(0.3)
	_check("depassement de la grille refuse", int(_item("eau")["x"]) == ex)
	Net.request_move(int(_item("pain")["uid"]), "main", 0, 0, false)
	await _wait(0.3)
	_check("du pain ne se prend pas en main", _item("pain")["slot"] == "sac")

	# Manger, boire : la quantité baisse.
	Net.request_use(int(_item("pain")["uid"]))
	await _wait(0.3)
	_check("pain entame (1 part restante)", int(_item("pain").get("etat", {}).get("q", 0)) == 1)
	Net.request_use(eau)
	await _wait(0.3)
	_check("une gorgee bue (3 restantes)", int(_item("eau")["etat"]["q"]) == 3)
	Net.request_use(int(_item("conserve")["uid"]))
	await _wait(0.3)
	_check("une conserve fermee ne se mange pas", not _item("conserve").is_empty())

	# Vêtements.
	var veste := int(_item("veste")["uid"])
	Net.request_use(veste)
	await _wait(0.3)
	_check("veste retiree, dans le sac", _item("veste")["slot"] == "sac")
	Net.request_use(veste)
	await _wait(0.3)
	_check("veste remise", _item("veste")["slot"] == "porte")

	# Inventaire à la souris : mêmes gestes qu'un joueur.
	var ui: Control = Net.world.hud.inventory
	ui.open()
	_check("inventaire ouvert", ui.visible)
	var c := _item("conserve")
	ui.press_left(ui.cell_center(int(c["x"]), int(c["y"])))
	ui.release_left(ui.cell_center(6, 4))
	await _wait(0.3)
	c = _item("conserve")
	_check("souris : conserve glissee en (6,4)", int(c["x"]) == 6 and int(c["y"]) == 4)
	ui.press_right(ui.cell_center(6, 4))
	_check("souris : menu du clic droit", ui._menu.size() >= 2)
	ui.press_left(Vector2(5, 5))

	# Lire.
	ui._run("read", _item("livre"))
	_check("livre ouvert", ui._book != "")
	ui.press_left(Vector2(5, 5))
	_check("livre referme", ui._book == "")

	# Fabriquer : un geste qui ne mène à rien, puis le bon.
	ui.put_on_bench(int(_item("conserve")["uid"]))
	ui.put_on_bench(int(_item("couteau")["uid"]))
	_check("2 objets sur l'etabli", ui.bench.size() == 2)
	await _strokes(ui, "tailler", 6)
	_check("un mauvais geste ne fabrique rien", _item("conserve_ouverte").is_empty() and _crafts.is_empty())
	await _strokes(ui, "frapper", 8)
	await _wait(0.5)
	_check("conserve ouverte au couteau, a coups secs", not _item("conserve_ouverte").is_empty() and _item("conserve").is_empty())
	_check("le couteau est toujours la", not _item("couteau").is_empty())
	_check("l'hote a confirme la fabrication", _crafts.size() == 1 and _crafts[0][0] == true)
	ui.close()

	# Jeter.
	var pain := int(_item("pain")["uid"])
	Net.request_drop(pain)
	await _wait(0.4)
	_check("pain jete au sol", _item("pain").is_empty() and Net.world_items.has(pain))
	_check("le pain au sol garde son etat", int(Net.world_items[pain].get("etat", {}).get("q", 0)) == 1)

	# Porte : la fermer, la rouvrir.
	var porte: Dictionary = Net.doors[Layout.PLAYER_HOME]
	_check("la porte de la maison est ouverte au depart", porte["open"] == true)
	_goto(Layout.doorstep(Layout.building(Layout.PLAYER_HOME), -1.2))
	await _wait(0.3)
	Net.request("toggle_door", [Layout.PLAYER_HOME])
	await _wait(0.4)
	_check("porte fermee", Net.doors[Layout.PLAYER_HOME]["open"] == false)
	_check("la porte fermee bloque le regard", not Net.world.line_clear(Vector3(0, 1.5, -5.0), Vector3(0, 1.5, -7.0)))
	_goto(Layout.player_spawn(1) + Vector3(0.5, 0, 0.5))
	await _wait(1.5)


func _persistance() -> void:
	_check("conserve ouverte toujours dans le sac", not _item("conserve_ouverte").is_empty())
	_check("couteau toujours en main", _item("couteau").get("slot", "") == "main")
	_check("eau toujours entamee", int(_item("eau").get("etat", {}).get("q", 0)) == 3)
	_check("veste toujours portee", _item("veste").get("slot", "") == "porte")
	_check("porte toujours fermee", Net.doors[Layout.PLAYER_HOME]["open"] == false)
	var prevu := Layout.player_spawn(1) + Vector3(0.5, 0, 0.5)
	var p := _me().global_position
	_check("revenu la ou il etait", Vector2(p.x - prevu.x, p.z - prevu.z).length() < 1.0)
	var pain := false
	for id in Net.world_items:
		if Net.world_items[id]["type"] == "pain":
			pain = true
	_check("pain toujours au sol", pain)


func _combat() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	_check("monde vide pour ce test", pop.actors.is_empty())
	_check("grilles de deplacement (%d zones)" % Net.world._grids.size(), Net.world._grids.size() == Layout.ZONES.size())
	var chemin: PackedVector3Array = Net.world.find_path(Vector3(0, 0, 0), Layout.standing_spot(Layout.building(1), 0))
	_check("un trajet de la rue a l'interieur d'une maison (%d points)" % chemin.size(), chemin.size() >= 2)
	_check("batte ramassee", await _take("batte"))
	_goto(Vector3(0, 0.2, 0))
	# Un mort déjà vieux : il marche, il ne court plus.
	var z: Dictionary = pop.spawn_zombie(Vector3(10, 0, 0), 80.0 * Clock.HOUR)
	await _wait(1.0)
	_check("le zombie a pris corps", Net.world.actor_node(int(z["id"])) != null)
	var kill := await _fight(int(z["id"]), 40.0)
	_check("zombie tue a la batte", kill)
	_check("son corps reste a terre", pop.actors.has(int(z["id"])) and z["mode"] == "dead")
	_check("annonce de sa mort", _actor_events.has([int(z["id"]), "meurt"]))


func _mort() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	_check("couteau ramasse", await _take("couteau"))
	_check("eau ramassee", await _take("eau"))
	_goto(Vector3(0, 0.2, 0))
	var z: Dictionary = pop.spawn_zombie(Vector3(6, 0, 0), 0.0)
	var t := 0.0
	while Net.health > 0 and t < 60.0:
		await _wait(0.2)
		t += 0.2
	_check("tue par le zombie", Net.health <= 0)
	await _wait(0.5)
	_check("annonce de la mort a tous", Net.players[Net.my_id()]["dead"] == true)
	_check("une cause est donnee", _death_text != "")
	_check("inventaire vide", Net.inventory.is_empty())
	var au_sol := 0
	for id in Net.world_items:
		if (Net.world_items[id]["pos"] as Vector3).distance_to(_me().global_position) < 3.0:
			au_sol += 1
	_check("les objets sont tombes au sol (%d)" % au_sol, au_sol >= 3)
	var corps := {}
	for id in pop.actors:
		if pop.actors[id].get("nom", "") == Net.my_name:
			corps = pop.actors[id]
	_check("le corps du joueur reste la", not corps.is_empty() and corps["mode"] == "dead")
	pop.hurt_zombie(int(z["id"]), 1000.0)
	Net.request_respawn()
	await _wait(0.6)
	_check("revenu en vie", Net.health == 100 and Net.players[Net.my_id()]["dead"] == false)
	_check("arrive par le bout de la rue", absf(_me().global_position.x) > 45.0)
	if not corps.is_empty():
		corps["leve"] = 2.0
		await _wait(1.5)
		_check("l'ancien corps s'est releve", corps["kind"] == "zombie" and corps["mode"] != "dead")
		_check("annonce : il se releve", _actor_events.has([int(corps["id"]), "releve"]))


func _poursuite() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var home := Layout.building(Layout.PLAYER_HOME)
	_goto(Layout.standing_spot(home, 1) + Vector3(0, 0.2, 0))
	Net.server.set_door(Layout.PLAYER_HOME, false)
	await _wait(0.3)
	_check("porte fermee", Net.doors[Layout.PLAYER_HOME]["open"] == false)
	var z: Dictionary = pop.spawn_zombie(Layout.doorstep(home, 6.0), 0.0)
	await _wait(1.0)
	# Un bruit dans la maison : il vient, et trouve porte close.
	Net.server.noise(_me().global_position, 30.0)
	var t := 0.0
	while float(Net.doors[Layout.PLAYER_HOME]["hp"]) >= 60.0 and t < 25.0:
		await _wait(0.2)
		t += 0.2
		if int(t * 5.0) % 10 == 0:
			Net.server.noise(_me().global_position, 30.0)
	_check("il cogne contre la porte (%.0f s)" % t, float(Net.doors[Layout.PLAYER_HOME]["hp"]) < 60.0)
	while float(Net.doors[Layout.PLAYER_HOME]["hp"]) > 0.0 and t < 60.0:
		await _wait(0.2)
		t += 0.2
		if int(t * 5.0) % 10 == 0:
			Net.server.noise(_me().global_position, 30.0)
	_check("la porte cede (%.0f s)" % t, float(Net.doors[Layout.PLAYER_HOME]["hp"]) <= 0.0)
	var hp := Net.health
	while Net.health >= hp and t < 90.0:
		await _wait(0.2)
		t += 0.2
	_check("il entre et frappe (%.0f s)" % t, Net.health < hp)


func _epidemie() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var civils: int = pop.alive_count("civil")
	_check("des habitants partout (%d)" % civils, civils > 80)
	_check("aucun zombie avant l'annonce", pop.alive_count("zombie") == 0)
	_check("phase normale au depart", Net.phase == "normal")
	var malades := 0
	for a: Dictionary in pop.of_kind("civil"):
		if a["sante"] != "sain":
			malades += 1
	_check("des habitants deja contamines par l'eau (%d)" % malades, malades >= 10)
	_check("eau et courant", Net.flags["eau"] and Net.flags["courant"])
	_check("des habitants ont pris corps pres du joueur", Net.world.actor_nodes("civil").size() >= 3)
	_check("l'epicerie vend", _shop_item() >= 0)
	# Acheter : l'argent baisse.
	var argent := int(Net.status.get("argent", 0))
	var article := _shop_item()
	if article >= 0:
		var ici := _me().global_position
		_goto((Net.world_items[article]["pos"] as Vector3) + Vector3(0, 0, 1.0))
		await _wait(0.2)
		Net.request_pickup(article)
		await _wait(0.3)
		_check("achat a l'epicerie : l'argent baisse", int(Net.status.get("argent", 0)) < argent)
		_goto(ici)
	# On laisse filer le temps jusqu'à l'annonce.
	Net.server.time_factor = 60.0
	var t := 0.0
	while Net.phase == "normal" and t < 40.0:
		await _wait(0.5)
		t += 0.5
	_check("l'annonce tombe (%s)" % Clock.text(Net.time), Net.phase == "annonce")
	var alerte := false
	for r: Array in _radios:
		if r[1]:
			alerte = true
	_check("la sirene et l'alerte sont recues", alerte)
	_check("des bulletins de radio avant l'annonce (%d)" % _radios.size(), _radios.size() >= 1)
	t = 0.0
	while pop.alive_count("zombie") == 0 and t < 40.0:
		await _wait(0.5)
		t += 0.5
	_check("les premiers morts se relevent (%s)" % Clock.text(Net.time), pop.alive_count("zombie") > 0)
	t = 0.0
	while Net.phase == "annonce" and t < 60.0:
		await _wait(0.5)
		t += 0.5
	_check("le bombardement commence (%s)" % Clock.text(Net.time), Net.phase == "bombardement")
	var restants: int = pop.alive_count("civil")
	_check("la population a fondu (%d -> %d)" % [civils, restants], restants < civils)
	_check("des gens ont fui", _actor_events.any(func(e: Array) -> bool: return e[1] == "parti"))
	Net.server.time_factor = 20.0
	t = 0.0
	while Net.phase == "bombardement" and t < 60.0:
		await _wait(0.5)
		t += 0.5
	_check("la survie commence (%s)" % Clock.text(Net.time), Net.phase == "survie")
	_check("des bombes sont tombees", _events.has("explosion"))
	_check("des batiments sont en ruine (%d)" % Net.ruins.size(), Net.ruins.size() >= 1)
	_check("plus d'eau ni de courant", not Net.flags["eau"] and not Net.flags["courant"])
	_check("des zombies (%d)" % pop.alive_count("zombie"), pop.alive_count("zombie") >= 5)
	Net.server.time_factor = 1.0


func _corps() -> void:
	if not _host_only():
		return
	var corps: Dictionary = Net.server.players[Net.my_name]["corps"]
	var soif: float = corps["soif"]
	Net.server.time_factor = 60.0
	await _wait(4.0)
	Net.server.time_factor = 1.0
	_check("la soif vient (%.0f -> %.0f)" % [soif, float(corps["soif"])], float(corps["soif"]) < soif - 3.0)
	_check("la faim vient", float(corps["faim"]) < 99.0)
	_check("la fatigue vient", float(corps["fatigue"]) > 1.0)
	# Le robinet.
	var home := Layout.building(Layout.PLAYER_HOME)
	var evier := Vector3.ZERO
	var lit := Vector3.ZERO
	for f: Dictionary in Layout.furniture(home):
		if f["type"] == "evier":
			evier = f["pos"]
		elif f["type"] == "lit":
			lit = f["pos"]
	_goto(Vector3(evier.x + 0.3, 0.2, evier.z + 1.2))
	await _wait(0.3)
	_check("viser l'evier", (await _aim(evier)).get("type", "") == "evier")
	soif = corps["soif"]
	Net.request("tap", [-1])
	await _wait(0.3)
	_check("boire au robinet", float(corps["soif"]) > soif)
	_check("eau ramassee", await _take("eau"))
	Net.request_use(int(_item("eau")["uid"]))
	await _wait(0.2)
	_goto(Vector3(evier.x + 0.3, 0.2, evier.z + 1.2))
	await _wait(0.3)
	Net.request("tap", [int(_item("eau")["uid"])])
	await _wait(0.3)
	var e := _item("eau")
	_check("bouteille remplie au robinet : pleine, mais plus sure", int(e["etat"]["q"]) == 4 and e["etat"]["eau"] == "robinet")
	# Viser la porte depuis l'intérieur, puis un objet posé.
	var seuil := Layout.doorstep(home, -1.2)
	_goto(Vector3(seuil.x, 0.2, seuil.z))
	await _wait(0.3)
	if Net.doors[Layout.PLAYER_HOME]["open"]:
		Net.request("toggle_door", [Layout.PLAYER_HOME])
		await _wait(0.8)
	var vu: Dictionary = await _aim(Layout.doorstep(home, 0.0) + Vector3(0.2, 1.1, 0))
	_check("viser la porte (%s)" % [vu], vu.get("kind", "") == "door" and int(vu.get("id", -1)) == Layout.PLAYER_HOME)
	var pain := _find("pain")
	if pain >= 0:
		var ou: Vector3 = Net.world_items[pain]["pos"]
		_goto(Vector3(ou.x, 0.2, ou.z + 1.0))
		await _wait(0.3)
		vu = await _aim(ou + Vector3(0, 0.03, 0))
		_check("viser un objet pose (%s)" % [vu], vu.get("kind", "") == "item")
	# Un feu à l'abri : deux planches et des allumettes, en frottant. Une seule planche ne suffit pas.
	var moi: Dictionary = Net.server.players[Net.my_name]
	for type: String in ["planche", "planche", "allumettes"]:
		Net.server._give(moi, type, {}, 1)
	Net.server._send_status(1)
	await _wait(0.2)
	var planches := []
	for it: Dictionary in Net.inventory:
		if it["type"] == "planche":
			planches.append(int(it["uid"]))
	var allum := int(_item("allumettes")["uid"])
	Net.request("craft", [[planches[0], allum], "frotter"])
	await _wait(0.3)
	_check("une seule planche ne fait pas un feu", _find("feu") < 0)
	Net.request("craft", [[planches[0], planches[1], allum], "frotter"])
	await _wait(0.4)
	_check("deux planches et des allumettes : le feu prend", _find("feu") >= 0)
	_check("les deux planches y sont passees", _item("planche").is_empty())
	_check("une allumette de moins", int(_item("allumettes")["etat"]["q"]) == 7)
	# Dormir : il faut un lit, et le temps file.
	Net.request("sleep", [true])
	await _wait(0.3)
	_check("pas de sommeil loin d'un lit", Net.status.get("dort", false) == false)
	_goto(Vector3(lit.x - 1.0, 0.2, lit.z))
	await _wait(0.3)
	Net.request("sleep", [true])
	await _wait(0.3)
	_check("endormi dans le lit", Net.status.get("dort", false) == true)
	var avant := Net.time
	corps["fatigue"] = 60.0
	await _wait(3.0)
	_check("le temps file pendant le sommeil (%.0f min en 3 s)" % ((Net.time - avant) / 60.0), Net.time - avant > 3.0 * Clock.SCALE * 6.0)
	_check("la fatigue baisse en dormant", float(corps["fatigue"]) < 60.0)
	Net.server.noise(_me().global_position, 12.0)
	await _wait(0.3)
	_check("un bruit reveille", Net.status.get("dort", false) == false)
	# Morsure : infection, puis désinfection à temps.
	Net.server.rng.seed = 3
	var mordu := false
	for i in 20:
		Net.server.zombie_hits(1, 1.0)
		if not (corps["expo"] as Array).is_empty():
			mordu = true
			break
	_check("les mots d'etat signalent quelque chose", Net.world.hud._state.text != "" or mordu)
	_check("le sang coule apres les coups", float(corps["sang"]) > 0.0)
	Net.server._give(Net.server.players[Net.my_name], "bandage", {}, 1)
	Net.server._send_status(1)
	await _wait(0.2)
	Net.request_use(int(_item("bandage")["uid"]))
	await _wait(0.3)
	_check("le bandage arrete ou ralentit le saignement", _item("bandage").is_empty())


func _animal() -> void:
	if not _host_only():
		return
	var pop = Net.server.pop
	var chien: Dictionary = pop.pet_of(Net.my_name)
	_check("le chien est la", not chien.is_empty() and chien["kind"] == "chien")
	if chien.is_empty():
		return
	_check("des croquettes dans le sac", not _item("croquettes").is_empty())
	await _wait(0.6)
	_check("il a pris corps", Net.world.actor_node(int(chien["id"])) != null)
	_goto(Vector3(0, 0.2, -2.0))
	await _wait(5.0)
	var d := (chien["pos"] as Vector3).distance_to(_me().global_position)
	_check("il suit son maitre dans la rue (%.1f m)" % d, d < 4.5)
	chien["faim"] = 10.0
	Net.request("talk", [int(chien["id"])])
	await _wait(0.3)
	_check("nourri avec les croquettes", float(chien["faim"]) > 40.0 and int(_item("croquettes")["etat"]["q"]) == 5)
	Net.request("pet_stay")
	await _wait(0.2)
	_check("« reste »", chien["etat"] == "reste")
	Net.request("pet_stay")
	# Un mort approche : il a peur, il aboie, et ça s'entend.
	var z: Dictionary = pop.spawn_zombie((chien["pos"] as Vector3) + Vector3(5, 0, 0), 90.0 * Clock.HOUR)
	Net.server.time_factor = 20.0
	var t := 0.0
	while not _actor_events.has([int(chien["id"]), "aboie"]) and t < 20.0:
		await _wait(0.3)
		t += 0.3
		z["pos"] = (chien["pos"] as Vector3) + Vector3(5, 0, 0)
	Net.server.time_factor = 1.0
	_check("il aboie quand un mort est tout pres", _actor_events.has([int(chien["id"]), "aboie"]))
	pop.calm_pet(int(chien["id"]))
	_check("une caresse le calme", float(chien["peur"]) < 60.0)


func _remede() -> void:
	if not _host_only():
		return
	var server = Net.server
	# Chaque élément se trouve bien dans sa ville.
	var lieux := {"echantillon": "hopital", "reactif": "usine", "notes": "universite", "centrifugeuse": "caserne"}
	for type: String in lieux:
		var ou := ""
		for id in Net.world_items:
			if Net.world_items[id]["type"] == type:
				ou = Layout.building_at(Net.world_items[id]["pos"]).get("kind", "")
		_check("%s : a trouver (%s)" % [type, ou], ou == lieux[type])
	# Le voyage jusqu'à l'hôpital, pour de vrai : on prend l'échantillon sur place.
	_check("echantillon pris a l'hopital de Sarcy", await _take("echantillon"))
	_check("la-bas, on est a Sarcy", Layout.zone_at(_me().global_position).get("id", "") == "sarcy")
	var pdata: Dictionary = server.players[Net.my_name]
	for type: String in ["reactif", "notes", "centrifugeuse", "essence"]:
		server._give(pdata, type, {}, 1)
	server._send_status(1)
	var station := Layout.nearest_building("station", Vector3(170, 0, 0))
	_goto(Layout.standing_spot(station, 0) + Vector3(0, 0.2, 0))
	await _wait(0.5)
	var uids := []
	for type: String in ["echantillon", "reactif", "notes", "centrifugeuse"]:
		uids.append(int(_item(type)["uid"]))
	Net.request("craft", [uids, "tourner"])
	await _wait(0.3)
	_check("sans courant, pas de remede", _item("remede").is_empty())
	var gen := Vector3.ZERO
	var cuve := Vector3.ZERO
	for f: Dictionary in Layout.furniture(station):
		if f["type"] == "generateur":
			gen = f["pos"]
		elif f["type"] == "cuve":
			cuve = f["pos"]
	var vers: Vector3 = ((station["c"] as Vector3) - gen)
	vers.y = 0.0
	var pres := gen + vers.normalized() * 1.3
	_goto(Vector3(pres.x, 0.2, pres.z))
	await _wait(0.3)
	Net.request("use_furniture", ["generateur"])
	await _wait(0.3)
	_check("le generateur tourne", float(Net.flags.get("generateur", 0.0)) > Net.time)
	Net.request("craft", [uids, "tourner"])
	await _wait(0.3)
	_check("remede fabrique", not _item("remede").is_empty())
	_check("les echantillons et le reactif y sont passes", _item("echantillon").is_empty() and _item("reactif").is_empty())
	_check("les notes et la centrifugeuse restent", not _item("notes").is_empty() and not _item("centrifugeuse").is_empty())
	_goto(Vector3(cuve.x + 2.3, 0.2, cuve.z))
	await _wait(0.3)
	Net.request("use_furniture", ["cuve"])
	await _wait(0.4)
	_check("remede verse dans la cuve : c'est gagne", Net.phase == "remede" and _events.has("fin"))
	# Plus personne ne se relève.
	var a: Dictionary = server.pop._new_actor("civil", Vector3(160, 0, 0))
	server.pop._die(a, 1.0)
	await _wait(1.0)
	_check("un mort ne se releve plus", a["kind"] == "civil")


## Les demandes d'un joueur qui a rejoint la partie : elles partent chez l'hôte et le résultat revient.
func _reseau() -> void:
	_check("on n'est pas l'hote", Net.server == null)
	_check("l'heure est recue (%s)" % Clock.text(Net.time), Net.time > 0.0 and Net.phase == "normal")
	_check("les portes sont recues", Net.doors.size() == Layout.doors().size())
	_check("des habitants sont recus", Net.actors.size() >= 1)
	var home := Layout.building(Layout.PLAYER_HOME)
	var seuil := Layout.doorstep(home, -1.2)
	_goto(Vector3(seuil.x, 0.2, seuil.z))
	await _wait(0.5)
	var ouverte: bool = Net.doors[Layout.PLAYER_HOME]["open"]
	Net.request("toggle_door", [Layout.PLAYER_HOME])
	await _wait(0.6)
	_check("porte actionnee a distance", Net.doors[Layout.PLAYER_HOME]["open"] != ouverte)
	var evier := Vector3.ZERO
	var lit := Vector3.ZERO
	for f: Dictionary in Layout.furniture(home):
		if f["type"] == "evier":
			evier = f["pos"]
		elif f["type"] == "lit":
			lit = f["pos"]
	_check("eau ramassee", await _take("eau"))
	var eau := int(_item("eau")["uid"])
	Net.request_use(eau)
	await _wait(0.4)
	_check("une gorgee bue", int(_item("eau")["etat"]["q"]) == 3)
	_goto(Vector3(evier.x + 0.3, 0.2, evier.z + 1.2))
	await _wait(0.5)
	Net.request("tap", [eau])
	await _wait(0.5)
	_check("bouteille remplie au robinet", int(_item("eau")["etat"]["q"]) == 4 and _item("eau")["etat"]["eau"] == "robinet")
	_goto(Vector3(lit.x - 1.0, 0.2, lit.z))
	await _wait(0.5)
	Net.request("sleep", [true])
	await _wait(0.6)
	_check("endormi", Net.status.get("dort", false) == true)
	var avant := Net.time
	await _wait(2.0)
	_check("la nuit ne file pas tant que l'hote veille", Net.time - avant < 2.0 * Clock.SCALE * 2.0)
	Net.request("sleep", [false])
	await _wait(0.6)
	_check("reveille", Net.status.get("dort", false) == false)
	Net.request("light", [true])
	Net.request("pet_stay")
	Net.request("use_furniture", ["cuve"])
	Net.request("talk", [int(Net.actors.keys()[0])])
	Net.request("use_placed", [-5])
	Net.request("craft", [[eau], "tourner"])
	await _wait(0.6)
	_check("un geste sans recette est refuse proprement", _crafts.size() >= 1 and _crafts[-1][0] == false)


# --- Captures : rien n'est vérifié, on regarde l'image ---

func _shot() -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	if screenshot != "":
		get_viewport().get_texture().get_image().save_png(screenshot)


## L'inventaire ouvert, une conserve et un couteau sur l'établi, quelques gestes faits.
func _vue_inventaire() -> void:
	for type: String in ["couteau", "conserve", "eau", "pain", "livre", "allumettes"]:
		await _take(type)
	var ui: Control = Net.world.hud.inventory
	ui.open()
	ui.put_on_bench(int(_item("conserve")["uid"]))
	ui.put_on_bench(int(_item("couteau")["uid"]))
	await _wait(0.5)
	await _shot()


## Face à l'habitant (ou au mort) le plus proche.
func _vue_habitant() -> void:
	await _wait(6.0)
	var best: Node3D = null
	for kind: String in ["zombie", "civil"]:
		for n: Node3D in Net.world.actor_nodes(kind):
			if best == null or n.global_position.distance_to(_me().global_position) < best.global_position.distance_to(_me().global_position):
				best = n
		if best != null:
			break
	if best == null:
		_check("quelqu'un a regarder", false)
		return
	var p := best.global_position
	_goto(Vector3(p.x + 2.2, 0.2, p.z + 2.2))
	await _aim(p + Vector3(0, 1.2, 0))
	await _shot()


## Sur le pas de la porte, tourné vers la rue.
func _vue_rue() -> void:
	var home := Layout.building(Layout.PLAYER_HOME)
	var p := Layout.doorstep(home, 2.0)
	_goto(Vector3(p.x, 0.2, p.z))
	_me().rotation.y = PI if float(home["dir"]) > 0.0 else 0.0
	await _wait(25.0)
	await _shot()


# --- Outils ---

## Tourne le regard du joueur vers un point et renvoie ce qu'il vise.
func _aim(point: Vector3) -> Dictionary:
	var me := _me()
	var d: Vector3 = point - (me._camera as Camera3D).global_position
	me.rotation.y = atan2(-d.x, -d.z)
	me._head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await get_tree().physics_frame
	await get_tree().physics_frame
	return me._looked()


func _host_only() -> bool:
	_check("ce scenario se lance chez l'hote", Net.server != null)
	return Net.server != null


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _me() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("local_player") as CharacterBody3D


func _goto(pos: Vector3) -> void:
	_me().global_position = Vector3(pos.x, maxf(pos.y, 0.2), pos.z)
	_me().velocity = Vector3.ZERO


## Id de l'objet au sol de ce type le plus proche, ou -1.
func _find(type: String) -> int:
	var best := -1
	var dmin := INF
	for id in Net.world_items:
		if Net.world_items[id]["type"] == type:
			var d := (Net.world_items[id]["pos"] as Vector3).distance_squared_to(_me().global_position)
			if d < dmin:
				dmin = d
				best = id
	return best


func _shop_item() -> int:
	for id in Net.world_items:
		var def: Dictionary = Net.world_items[id]
		if def.get("vente", false) and absf((def["pos"] as Vector3).x) < 60.0:
			return id
	return -1


func _item(type: String) -> Dictionary:
	for it in Net.inventory:
		if it["type"] == type:
			return it
	return {}


func _take(type: String) -> bool:
	var id := _find(type)
	if id < 0:
		return false
	var pos: Vector3 = Net.world_items[id]["pos"]
	_goto(Vector3(pos.x, 0.2, pos.z + (0.9 if pos.z < 0.0 else -0.9) * (1.0 if absf(pos.z) > 8.0 else -1.0)))
	await _wait(0.25)
	Net.request_pickup(id)
	await _wait(0.35)
	return not _item(type).is_empty()


## Fait "n" fois un geste dans le cadre de travail, comme le ferait une main à la souris.
func _strokes(ui: Control, geste: String, n: int) -> void:
	var cadre: Rect2 = ui.pad_rect()
	var t := 100.0
	for i in n:
		var a := cadre.position + Vector2(cadre.size.x * 0.5, 30.0)
		var b := a + Vector2(0.0, 180.0)
		var duree := 0.12
		if geste == "tailler":
			a = cadre.position + Vector2(40.0, 60.0)
			b = a + Vector2(200.0, 60.0)
			duree = 0.5
		ui.press_left(a, t)
		for k in range(1, 10):
			ui.work_move(a.lerp(b, k / 10.0), t + duree * k / 10.0)
		ui.release_left(b, t + duree)
		t += 1.0
		await get_tree().process_frame


## Se bat contre un zombie : lui faire face, frapper quand il est à portée, reculer quand il arme.
func _fight(id: int, max_seconds: float) -> bool:
	var me := _me()
	var t := 0.0
	while t < max_seconds:
		await get_tree().physics_frame
		t += get_physics_process_delta_time()
		if not Net.actors.has(id) or Net.actors[id]["mode"] == "dead":
			return true
		var zpos: Vector3 = Net.actors[id]["pos"]
		var to := zpos - me.global_position
		to.y = 0.0
		me.rotation.y = atan2(-to.x, -to.z)
		if Net.actors[id]["mode"] == "attack" and to.length() < 2.6:
			me.global_position -= to.normalized() * 0.08
		elif to.length() <= 2.1:
			me._try_attack()
	return false


func _check(label: String, ok: bool) -> void:
	if not ok:
		_failed += 1
	print("TEST %s : %s" % [label, "OK" if ok else "ECHEC"])


func _timeout() -> void:
	print("TEST delai depasse : ECHEC")
	get_tree().quit(maxi(_failed, 1) + 100)
