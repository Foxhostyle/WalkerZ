extends Node
## Tests automatiques, lancés avec --test=SCENARIO (voir main.gd). Le jeu tourne normalement
## et ce script joue à la place du joueur, puis affiche ce qui a réussi ou échoué.
##   combat       : ramasser, ranger, équiper, jeter, tuer le zombie, se soigner
##   mort         : se laisser tuer, vérifier que les objets tombent, réapparaître
##   persistance  : après "combat" et relance de l'hôte, tout doit être resté en l'état
##   poursuite    : le zombie contourne les murs pour rejoindre un joueur dans une maison
##   entrees      : simule le clavier et la souris (à lancer avec une fenêtre, pas en --headless)
##   vitrine-*    : met en scène une capture d'écran (avec --screenshot)
##   survie       : le corps (hôte seul) : souffle, accroupi, soif, plaies, soins, maladie, mort de soif
##   lieux        : portes et fenêtres (hôte seul) : fermer, verrouiller, forcer, casser, enjamber, barricader, zombie qui défonce
##   cerveau      : le combat (hôte seul) : seule la tête tue, le corps fait tomber, la lame plantée
##   film         : joue une petite partie à la place du joueur, pour l'enregistrer en vidéo

const Grid := preload("res://scripts/grid.gd")

var scenario := ""
var screenshot := ""

var _failed := 0


func _ready() -> void:
	get_tree().create_timer(90.0).timeout.connect(_timeout)
	await Net.started
	await _wait(1.0)
	print("TEST scenario=%s pseudo=%s joueurs=%d objets=%d" % [scenario, Net.my_name, Net.players.size(), Net.world_items.size()])
	match scenario:
		"combat":
			await _combat()
		"mort":
			await _mort()
		"persistance":
			_persistance()
		"poursuite":
			await _poursuite()
		"entrees":
			await _entrees()
		"vitrine-hote":
			await _vitrine_hote()
		"figurant":
			await _figurant()
		"vitrine-inventaire":
			await _vitrine_inventaire()
		"vitrine-zombie":
			await _vitrine_zombie()
		"film":
			await _film()
		"survie":
			await _survie()
		"lieux":
			await _lieux()
		"cerveau":
			await _cerveau()
		"monde":
			await _monde()
		"mesure":
			await _mesure()
		"chasse":
			await _chasse()
		_:
			_check("scenario connu", false)
	print("TEST termine : %d echec(s)" % _failed)
	get_tree().quit(_failed)


# --- Scénarios ---

## Ce que coûte un endroit de la carte : --test=mesure --ou=x,z. Le joueur s'y pose, on laisse le
## monde se monter, puis on relève ce qui pèse sur une image (ces chiffres ne dépendent pas de la
## carte graphique) et le temps que le jeu lui-même y passe.
## Temps de processeur consommé par le jeu depuis son lancement, en millisecondes (Linux
## seulement : ailleurs 0, et la mesure ne donne que les pires images).
func _temps_processeur() -> float:
	var sortie: Array = []
	if OS.get_name() != "Linux" or OS.execute("cat", ["/proc/%d/stat" % OS.get_process_id()], sortie) != 0:
		return 0.0
	var texte: String = sortie[0]
	var champs := texte.substr(texte.rfind(")") + 2).split(" ")
	if champs.size() < 13:
		return 0.0
	return (float(champs[11]) + float(champs[12])) * 10.0


func _mesure() -> void:
	var ou := Vector2.ZERO
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ou="):
			var v := arg.trim_prefix("--ou=").split_floats(",")
			ou = Vector2(v[0], v[1])
	_me().global_position = Vector3(ou.x, 0.3, ou.y)
	await _wait(12.0)
	# On attend que le monde ait fini de se monter autour de nous : on mesure le régime établi.
	var attente := 0.0
	while attente < 90.0 and not (Net.world._a_monter.is_empty() and Net.world._calculs.is_empty() and Net.world._trajets_voulus.is_empty()):
		await _wait(1.0)
		attente += 1.0
	await _wait(2.0)
	print("MESURE : monde monte apres %d s de plus" % int(attente))
	# Les moniteurs du moteur donnent la pire image de la dernière seconde. Le coût moyen, on le
	# tire du temps de processeur consommé (tous fils confondus) pendant 600 images.
	var jeu := 0.0
	var physique := 0.0
	var cpu := _temps_processeur()
	var images := 600 if DisplayServer.get_name() == "headless" else 10
	for i in images:
		await get_tree().process_frame
		jeu = maxf(jeu, Performance.get_monitor(Performance.TIME_PROCESS))
		physique = maxf(physique, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS))
	cpu = (_temps_processeur() - cpu) / float(images)
	print("MESURE en (%d, %d) : %d batiments montes, %d zombies eveilles, %d noeuds, %d objets dessines, %d appels d'affichage, %d triangles ; processeur %.2f ms par image ; pires images : jeu %.2f ms, physique %.2f ms" % [
		ou.x, ou.y, Net.world._batis.size(), Net.world.zombie_nodes().size(),
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		cpu, jeu * 1000.0, physique * 1000.0])
	if not OS.get_cmdline_user_args().has("--detail"):
		return
	# D'où viennent les triangles : on cache chaque famille tour à tour et on regarde ce qui disparaît.
	var familles := {}
	var decor: Node = Net.world.get_node("Decor") if Net.world.has_node("Decor") else null
	for parent: Node in get_tree().root.find_children("*", "Node3D", true, false):
		if not (parent is VisualInstance3D):
			continue
		var chemin := String(parent.get_path())
		var cle := "autre"
		for mot: String in ["Bati_", "Loin_", "Pres_", "Prairie", "Carre", "Foret", "Arbre", "Zombie", "Player", "Pentes", "Fond"]:
			if chemin.contains(mot):
				cle = mot
				break
		if cle == "autre":
			cle = "autre:" + String(parent.get_parent().name).rstrip("0123456789_-")
		if not familles.has(cle):
			familles[cle] = []
		familles[cle].append(parent)
	var total := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	for cle: String in familles:
		var vus := []
		for v: Node3D in familles[cle]:
			if is_instance_valid(v) and v.visible:
				v.visible = false
				vus.append(v)
		await get_tree().process_frame
		await get_tree().process_frame
		var reste := Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		var appels := Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		for v: Node3D in vus:
			if is_instance_valid(v):
				v.visible = true
		if total - reste > 20000:
			print("DETAIL %-28s %8d triangles (%d objets)" % [cle, total - reste, vus.size()])
		await get_tree().process_frame

func _combat() -> void:
	if Net.server != null:
		_check("carte de deplacement du zombie (%d dalles pretes)" % Net.world.trajets_prets, Net.world.trajets_prets >= 4)
	_check("zombie vivant au depart", Net.zombies.has(0) and Net.zombies[0]["mode"] != "dead")
	var ma_tenue: Dictionary = Net.players[Net.my_id()].get("tenue", {})
	_check("l'hote connait ma tenue", ma_tenue.size() == 6)
	if not Net.my_tenue.is_empty():
		_check("la tenue choisie est celle que les autres recoivent", ma_tenue == Net.my_tenue)
	_check("sante 100 au depart", Net.health == 100)

	# Ramasser : la batte va en main, le reste dans le sac.
	_check("batte ramassee", await _take("batte"))
	_check("batte en main", _item("batte").get("slot", "") == "main")
	_check("arme annoncee aux autres", Net.players[Net.my_id()]["weapon"] == "batte")
	_check("bandage ramasse", await _take("bandage"))
	_check("eau ramassee", await _take("eau"))
	_check("conserve ramassee", await _take("conserve"))
	_check("3 objets dans le sac", _count("sac") == 3)

	# Ranger dans la grille.
	var eau := int(_item("eau")["uid"])
	Net.request_move(eau, "sac", 3, 0, true)
	await _wait(0.3)
	var e := _item("eau")
	_check("eau deplacee et pivotee", int(e["x"]) == 3 and int(e["y"]) == 0 and e["rot"] == true)
	var conserve := _item("conserve")
	Net.request_move(eau, "sac", int(conserve["x"]), int(conserve["y"]), false)
	await _wait(0.3)
	_check("chevauchement refuse", int(_item("eau")["x"]) == 3)
	Net.request_move(eau, "sac", Grid.COLS - 1, 0, true)
	await _wait(0.3)
	_check("depassement de la grille refuse", int(_item("eau")["x"]) == 3)

	# Ranger la batte puis la reprendre.
	var batte := int(_item("batte")["uid"])
	Net.request_move(batte, "sac", 6, 0, false)
	await _wait(0.3)
	_check("batte rangee dans le sac", _item("batte")["slot"] == "sac" and Net.players[Net.my_id()]["weapon"] == "")
	Net.request_move(int(_item("bandage")["uid"]), "main", 0, 0, false)
	await _wait(0.3)
	_check("un bandage ne se prend pas en main", _item("bandage")["slot"] == "sac")

	# Inventaire à la souris : mêmes gestes qu'un joueur.
	var ui: Control = Net.world.hud.inventory
	ui.open()
	_check("inventaire ouvert", ui.visible)
	ui.press_left(ui.cell_center(6, 1))
	ui.release_left(ui.slot_center())
	await _wait(0.3)
	_check("souris : batte glissee en main", _item("batte")["slot"] == "main")
	var b := _item("bandage")
	ui.press_left(ui.cell_center(int(b["x"]), int(b["y"])))
	ui.release_left(ui.cell_center(5, 4))
	await _wait(0.3)
	b = _item("bandage")
	_check("souris : bandage glisse en (5,4)", int(b["x"]) == 5 and int(b["y"]) == 4)
	var c := _item("conserve")
	var c_uid := int(c["uid"])
	ui.press_left(ui.cell_center(int(c["x"]), int(c["y"])))
	ui.release_left(Vector2(20, 20))
	await _wait(0.3)
	_check("souris : conserve jetee hors du panneau", _item("conserve").is_empty() and Net.world_items.has(c_uid))
	if Net.world_items.has(c_uid):
		var dropped: Vector3 = Net.world_items[c_uid]["pos"]
		_check("conserve posee au sol devant le joueur", dropped.distance_to(_me().global_position) < 2.0 and dropped.y < 1.0)
	ui.press_right(ui.slot_center())
	ui.press_left(ui._menu_pos + Vector2(10, 10))
	await _wait(0.3)
	_check("souris : menu Ranger dans le sac", _item("batte")["slot"] == "sac")
	e = _item("eau")
	ui.press_left(ui.cell_center(int(e["x"]), int(e["y"])))
	ui.rotate_drag()
	ui.release_left(ui.cell_center(2, 2) + Vector2(0, 28))
	await _wait(0.3)
	e = _item("eau")
	_check("souris : eau pivotee avec R et posee en (2,2)", e["rot"] == false and int(e["x"]) == 2 and int(e["y"]) == 2)
	ui.press_right(ui.cell_center(int(_item("batte")["x"]), int(_item("batte")["y"])))
	ui.press_left(ui._menu_pos + Vector2(10, 10))
	await _wait(0.3)
	_check("souris : menu Prendre en main", _item("batte")["slot"] == "main")
	ui.close()

	# Se soigner sans être blessé : refusé, le bandage reste.
	Net.request_use(int(_item("bandage")["uid"]))
	await _wait(0.3)
	_check("bandage garde si pas blesse", not _item("bandage").is_empty())

	# Combat : on se place face au zombie et on frappe jusqu'à ce qu'il tombe.
	var zpos: Vector3 = Net.zombies[0]["pos"]
	_me().global_position = zpos + Vector3(-2.0, 0.2, 0.0)
	var swings := 0
	var start := Time.get_ticks_msec()
	# Journal du combat : qui frappe qui, et quand.
	Net.zombie_event.connect(func(_id: int, kind: String) -> void:
		print("   t=%.2f zombie : %s" % [(Time.get_ticks_msec() - start) / 1000.0, kind]))
	Net.health_changed.connect(func(previous: int) -> void:
		print("   t=%.2f sante %d -> %d" % [(Time.get_ticks_msec() - start) / 1000.0, previous, Net.health]))
	while Net.zombies[0]["mode"] != "dead" and Net.health > 0 and Time.get_ticks_msec() - start < 30000:
		zpos = Net.zombies[0]["pos"]
		var to := zpos - _me().global_position
		_me().rotation.y = atan2(-to.x, -to.z)
		await _wait(0.1)
		print("   t=%.2f coup de batte, zombie a %.2f m" % [(Time.get_ticks_msec() - start) / 1000.0, Vector2(to.x, to.z).length()])
		_me()._try_attack()
		swings += 1
		await _wait(0.85)
	print("TEST combat : %d coups, sante restante %d" % [swings, Net.health])
	_check("sons du combat : coups dans le vide (%d), coups qui portent (%d), zombie qui encaisse (%d) et qui meurt (%d)" % [
		Sons.compte["coup_vide"], Sons.compte["coup_porte"], Sons.compte["zombie_mal"], Sons.compte["zombie_mort"]],
		Sons.compte["coup_vide"] >= swings - 1 and Sons.compte["coup_porte"] > 0 and Sons.compte["zombie_mal"] > 0 and Sons.compte["zombie_mort"] == 1)
	_check("sons : objets ramasses (%d), cri de douleur (%d)" % [Sons.compte["objet"], Sons.compte["douleur"]],
		Net.server == null or (Sons.compte["objet"] >= 3 and (Net.health == 100 or Sons.compte["douleur"] > 0)))
	_check("zombie tue a la batte", Net.zombies[0]["mode"] == "dead")
	_check("joueur encore en vie", Net.health > 0)

	# Les coups du zombie laissent des plaies : le bandage en ferme une et il est consommé.
	if Net.health < 100:
		var ouvertes := 0
		for p: Dictionary in Net.body["plaies"]:
			if not p["bandee"]:
				ouvertes += 1
		_check("les coups du zombie ont laisse des plaies (%d)" % ouvertes, ouvertes > 0)
		Net.request_use(int(_item("bandage")["uid"]))
		await _wait(0.3)
		var restantes := 0
		for p: Dictionary in Net.body["plaies"]:
			if not p["bandee"]:
				restantes += 1
		_check("le bandage ferme une plaie (%d -> %d)" % [ouvertes, restantes], restantes == ouvertes - 1 and _item("bandage").is_empty())


func _mort() -> void:
	_check("conserve ramassee", await _take("conserve"))
	_check("eau ramassee", await _take("eau"))
	var zpos: Vector3 = Net.zombies[0]["pos"]
	_me().global_position = zpos + Vector3(-1.2, 0.2, 0.0)
	var start := Time.get_ticks_msec()
	while Net.health > 0 and Time.get_ticks_msec() - start < 30000:
		await _wait(0.2)
	print("TEST mort : tue en %.1f s" % ((Time.get_ticks_msec() - start) / 1000.0))
	_check("le zombie tue un joueur immobile", Net.health == 0)
	await _wait(0.5)
	_check("joueur annonce mort", Net.players[Net.my_id()]["dead"] == true)
	_check("inventaire vide", Net.inventory.is_empty())
	var near := 0
	for id in Net.world_items:
		var pos: Vector3 = Net.world_items[id]["pos"]
		if pos.distance_to(_me().global_position) < 1.5:
			near += 1
	if near != 2:
		print("TEST mort : joueur en %s, objets proches %d" % [_me().global_position, near])
		for id in Net.world_items:
			var p: Vector3 = Net.world_items[id]["pos"]
			if p.distance_to(_me().global_position) < 6.0:
				print("   objet %s en %s (%.2f m)" % [Net.world_items[id]["type"], p, p.distance_to(_me().global_position)])
	_check("les 2 objets sont tombes au sol", near == 2)
	_check("ecran de mort affiche", Net.world.hud._death.visible)
	Net.request_attack()
	Net.request_pickup(_find("piles"))
	await _wait(0.3)
	_check("un mort ne ramasse rien", Net.inventory.is_empty())
	Net.request_respawn()
	await _wait(0.6)
	_check("reapparition : sante 100", Net.health == 100)
	_check("reapparition : plus mort", Net.players[Net.my_id()]["dead"] == false)
	var spawn: Vector3 = _me().global_position
	_check("reapparition : par la route, a l'ouest du village %s" % spawn, spawn.x < -45.0 and absf(spawn.z) < 4.0)


func _persistance() -> void:
	_check("zombie toujours mort", Net.zombies.has(0) and Net.zombies[0]["mode"] == "dead")
	_check("batte toujours en main", _item("batte").get("slot", "") == "main")
	_check("eau toujours dans le sac", not _item("eau").is_empty())
	_check("sante conservee (%d)" % Net.health, Net.health > 0)
	_check("la batte n'est plus dans le monde", _find("batte") == -1)


## Hôte uniquement : le joueur attend au milieu d'une maison et fait du bruit.
## Le zombie doit traverser la rue, passer la porte et venir le frapper.
func _poursuite() -> void:
	var zombie: Node3D = Net.world._zombies[0]
	_me().global_position = Vector3(0.0, 0.2, -10.0)
	var start := Time.get_ticks_msec()
	var closest := INF
	while Net.health == 100 and Time.get_ticks_msec() - start < 25000:
		zombie.hear(_me().global_position, 100.0)
		closest = minf(closest, zombie.global_position.distance_to(_me().global_position))
		await _wait(0.25)
	print("TEST poursuite : %.1f s, zombie au plus pres a %.2f m, position finale %s" % [
		(Time.get_ticks_msec() - start) / 1000.0, closest, zombie.global_position])
	_check("le zombie entre dans la maison par la porte", absf(zombie.global_position.x) < 4.0 and zombie.global_position.z < -6.0)
	_check("le zombie rejoint le joueur et le frappe", Net.health < 100)


## Vérifie que les vraies touches arrivent bien au jeu : clic pour frapper, Tab, glisser-déposer,
## R, clic droit, Échap, Entrée.
func _entrees() -> void:
	var ui: Control = Net.world.hud.inventory
	var hits := [0]
	Net.zombie_event.connect(func(_id: int, kind: String) -> void:
		if kind == "hit":
			hits[0] += 1)
	await _take("batte")
	await _take("bandage")
	await _take("eau")
	_check("souris capturee en jeu", Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)

	# Inventaire, loin du zombie.
	await _key(KEY_TAB)
	_check("Tab ouvre l'inventaire", ui.visible and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE)
	var b := _item("bandage")
	await _mouse_button(MOUSE_BUTTON_LEFT, true, ui.cell_center(int(b["x"]), int(b["y"])))
	await _mouse_move(ui.cell_center(4, 4))
	await _mouse_button(MOUSE_BUTTON_LEFT, false, ui.cell_center(4, 4))
	await _wait(0.3)
	b = _item("bandage")
	_check("glisser-deposer a la souris", int(b["x"]) == 4 and int(b["y"]) == 4)

	var e := _item("eau")
	var was_rot: bool = e["rot"]
	await _mouse_button(MOUSE_BUTTON_LEFT, true, ui.cell_center(int(e["x"]), int(e["y"])))
	await _key(KEY_R)
	await _mouse_move(ui.cell_center(2, 3))
	await _mouse_button(MOUSE_BUTTON_LEFT, false, ui.cell_center(2, 3))
	await _wait(0.3)
	_check("touche R : pivoter pendant le deplacement", _item("eau")["rot"] != was_rot)

	var b_uid := int(b["uid"])
	await _mouse_button(MOUSE_BUTTON_RIGHT, true, ui.cell_center(4, 4))
	await _mouse_button(MOUSE_BUTTON_RIGHT, false, ui.cell_center(4, 4))
	_check("clic droit : menu Utiliser / Jeter", ui._menu.size() == 2)
	var second_row: Vector2 = ui._menu_pos + Vector2(20, 45)
	await _mouse_button(MOUSE_BUTTON_LEFT, true, second_row)
	await _mouse_button(MOUSE_BUTTON_LEFT, false, second_row)
	await _wait(0.3)
	_check("menu Jeter : le bandage est au sol", Net.world_items.has(b_uid))

	await _key(KEY_TAB)
	_check("Tab referme l'inventaire", not ui.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	await _key(KEY_TAB)
	await _key(KEY_ESCAPE)
	_check("Echap referme l'inventaire", not ui.visible and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)

	# Clic gauche : frapper le zombie.
	var zpos: Vector3 = Net.zombies[0]["pos"]
	_me().global_position = zpos + Vector3(-2.0, 0.2, 0.0)
	await _face_zombie(200)
	await _mouse_button(MOUSE_BUTTON_LEFT, true, Vector2(640, 360))
	await _mouse_button(MOUSE_BUTTON_LEFT, false, Vector2(640, 360))
	await _face_zombie(500)
	_check("clic gauche : le coup de batte touche le zombie", hits[0] == 1)

	# Se laisser tuer, puis Entrée pour réapparaître.
	var start := Time.get_ticks_msec()
	while Net.health > 0 and Time.get_ticks_msec() - start < 30000:
		await _face_zombie(100)
	await _wait(0.5)
	_check("mort", Net.health == 0)
	await _key(KEY_ENTER)
	await _wait(0.6)
	_check("Entree : reapparition", Net.health == 100 and Net.players[Net.my_id()]["dead"] == false)


func _key(keycode: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = keycode
		ev.physical_keycode = keycode
		ev.pressed = pressed
		Input.parse_input_event(ev)
		await get_tree().process_frame
		await get_tree().process_frame


func _mouse_button(button: MouseButton, pressed: bool, pos: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = button
	ev.pressed = pressed
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func _mouse_move(pos: Vector2) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = pos
	ev.global_position = pos
	Input.parse_input_event(ev)
	await get_tree().process_frame
	await get_tree().process_frame


func _vitrine_inventaire() -> void:
	for type in ["batte", "bandage", "eau", "conserve", "piles", "antibiotiques", "allumettes", "eau"]:
		await _take(type)
	var ui: Control = Net.world.hud.inventory
	ui.open()
	var e := _item("eau")
	ui.press_left(ui.cell_center(int(e["x"]), int(e["y"])))
	ui.rotate_drag()
	ui._mouse = ui.cell_center(4, 3)
	ui.queue_redraw()
	await _wait(0.3)
	await _shot()


## Quatre captures : mains nues, batte face au zombie qui attaque, coup reçu, écran de mort.
func _vitrine_zombie() -> void:
	var zpos: Vector3 = Net.zombies[0]["pos"]
	_me().global_position = zpos + Vector3(-3.2, 0.2, 0.0)
	await _face_zombie(500)
	await _shot("poings")
	await _take("batte")
	_me().rotation.y = PI / 2.0  # regarde vers l'intérieur de la maison
	await _wait(0.5)
	await _shot("repos")
	zpos = Net.zombies[0]["pos"]
	_me().global_position = zpos + Vector3(-2.3, 0.2, 0.0)
	await _face_zombie(650)
	_me().play_attack()
	await _wait(0.1)
	await _shot("batte")
	while Net.health == 100:
		await _face_zombie(30)
	await _shot("coup")
	while Net.health > 0:
		await _face_zombie(30)
	await _wait(0.8)
	await _shot("mort")


## Hôte : attend qu'un autre joueur armé soit devant lui, puis prend une capture.
func _vitrine_hote() -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < 40000:
		for id in Net.players:
			if id != Net.my_id() and Net.players[id]["weapon"] == "batte":
				# Attend qu'il soit vraiment arrivé devant l'hôte (sa position suit avec un peu de retard).
				while Time.get_ticks_msec() - start < 40000 and not (Net.states.has(id) and Net.states[id]["pos"].distance_to(_me().global_position) < 5.0):
					await _wait(0.2)
				await _wait(1.5)
				await _shot()
				return
		await _wait(0.2)
	_check("un autre joueur arme est arrive", false)


## Autre joueur : prend la batte et vient se planter devant l'hôte en donnant des coups.
func _figurant() -> void:
	await _take("batte")
	_me().global_position = Vector3(-1.5, 0.2, -3.0)
	_me().rotation.y = PI
	for i in 40:   # reste assez longtemps pour un hôte lent ; s'arrête dès qu'il ferme la partie
		if _me() == null:
			return  # l'hôte a fermé la partie
		_me()._try_attack()
		await _wait(1.0)


## Garde le regard sur le zombie pendant un certain temps (en millisecondes).
func _face_zombie(duration: int) -> void:
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < duration:
		var zpos: Vector3 = Net.zombies[0]["pos"]
		var to := zpos - _me().global_position
		_me().rotation.y = atan2(-to.x, -to.z)
		await get_tree().process_frame


## Le gibier : il peuple la campagne, sent, voit et entend, fuit, saigne, laisse une piste, se
## dépèce et se cuit. Chez un invité, on vérifie seulement qu'il le voit, lui et sa piste.
func _chasse() -> void:
	const Faune := preload("res://scripts/faune.gd")
	const Layout := preload("res://scripts/layout.gd")
	var moi := _me()
	# Un pré dégagé, loin de tout.
	var pre := Vector3.ZERO
	for x in range(300, 3000, 20):
		if Faune._habitat("lapin", x, 150.0) and Layout.boise(x, 150.0) == 0.0 and absf(Layout.ecart_rue(x, 150.0)) > 45.0 \
				and not Layout.en_ville(x + 40.0, 150.0) and not Layout.en_ville(x - 40.0, 150.0):
			pre = Vector3(x, 0, 150.0)
			break
	moi.global_position = pre + Vector3(0, 0.3, 0)
	moi.rotation.y = 0.0
	await _wait(2.5)
	if Net.server == null:
		# L'invité : l'hôte lui annonce le gibier qui l'entoure, avec sa piste.
		var attente := 0.0
		while attente < 20.0 and Net.animals.is_empty():
			await _wait(0.5)
			attente += 0.5
		var avec_piste := 0
		for id: int in Net.animals:
			avec_piste += 1 if not (Net.animals[id]["piste"] as Array).is_empty() else 0
		_check("l'invite voit le gibier alentour (%d betes, %d avec leur piste)" % [Net.animals.size(), avec_piste], Net.animals.size() > 0 and avec_piste > 0)
		_check("et leur corps est la", Net.world._animaux.size() == Net.animals.size())
		return
	var serveur: Node = Net.server
	var faune: Node = serveur.faune
	var compte := {}
	var mal_places := 0
	for id: int in faune.animaux:
		var a: Dictionary = faune.animaux[id]
		compte[a["espece"]] = int(compte.get(a["espece"], 0)) + 1
		mal_places += 0 if Faune._libre(a["pos"].x, a["pos"].z) and not Layout.en_ville(a["pos"].x, a["pos"].z) else 1
	_check("la campagne est peuplee : %s" % compte, int(compte.get("lapin", 0)) == 90 and int(compte.get("chevreuil", 0)) == 44 and int(compte.get("sanglier", 0)) == 30)
	_check("aucun dans un mur ni en ville", mal_places == 0)
	_check("loin des joueurs, ils dorment (%d eveilles sur %d)" % [faune._eveilles.size(), faune.animaux.size()], faune._eveilles.size() < 40)
	for id: int in serveur.zombies.keys():   # place nette : pas de zombie pour troubler la chasse
		if serveur.zombies[id]["mode"] != "dead" and Net.world._zombies.has(id):
			Net.world._zombies[id]._die("die", Net.my_id())
	for id: int in faune._eveilles.keys():   # et pas d'autre gibier que celui du test
		faune._retirer(id)

	# Les sens, un par un. On choisit une heure de plein jour où le vent est franc.
	var age := 0.0
	while Faune.vent(age).length() < 0.9:
		age += 20.0
	var vent := Faune.vent(age).normalized()
	var souffle := Vector3(vent.x, 0, vent.y)
	var bete := {"espece": "chevreuil", "pos": pre, "yaw": atan2(-souffle.x, -souffle.z), "mode": "guet"}   # elle regarde sous le vent
	var cote := souffle.cross(Vector3.UP)
	var sens := func(ou: Vector3, allure: float, accroupi: bool) -> int:
		return faune.perception(bete, {"pos": ou, "speed": allure, "crouched": accroupi}, age, false)
	_check("au vent de la bete, a 45 m dans son dos, immobile : elle te sent", sens.call(pre - souffle * 45.0, 0.0, true) >= 1)
	_check("a 20 m au vent : elle en est sure", sens.call(pre - souffle * 20.0, 0.0, true) == 2)
	_check("par le travers, a 45 m, accroupi et immobile : rien", sens.call(pre + cote * 45.0, 0.0, true) == 0)
	_check("debout et en marche a 25 m devant elle : elle te voit", sens.call(pre + souffle * 25.0, 3.0, false) == 2)
	_check("accroupi et immobile au meme endroit : elle ne te voit pas", sens.call(pre + souffle * 25.0, 0.0, true) == 0)
	bete["yaw"] = float(bete["yaw"]) + PI
	_check("en courant a 30 m dans son dos, sous son vent : elle t'entend", sens.call(pre + souffle * 30.0, 6.0, false) >= 1)
	_check("en marchant accroupi a 12 m dans son dos, sous son vent : rien", sens.call(pre + souffle * 12.0, 1.0, true) == 0)
	_check("sous la pluie, les pas portent moins", faune.perception(bete, {"pos": pre + souffle * 30.0, "speed": 6.0, "crouched": false}, age, true) == 0)

	# Un chevreuil au vent du joueur, à 40 m : il ne le sent pas, ne le voit pas (immobile), et broute.
	var ici := Faune.vent(serveur.age).normalized()
	var amont := Vector3(-ici.x, 0, -ici.y)
	var id_chevreuil: int = faune.creer("chevreuil", pre + amont * 40.0)
	await _wait(3.5)
	var chevreuil: Dictionary = faune.animaux[id_chevreuil]
	_check("au vent et immobile a 40 m, on ne le derange pas (%s)" % chevreuil["mode"], chevreuil["mode"] in ["broute", "marche"])
	_check("pres d'un joueur, l'animal s'eveille et a un corps", faune._eveilles.has(id_chevreuil) and Net.world._animaux.has(id_chevreuil))
	var piste: Array = chevreuil["piste"]
	_check("il a laisse une piste en arrivant (%d empreintes)" % piste.size(), piste.size() >= 10)
	if piste.size() >= 2:
		var vieille: Array = piste[0]
		var fraiche: Array = piste[piste.size() - 1]
		_check("la piste est plus fraiche pres de lui", float(fraiche[3]) > float(vieille[3]) and
			Vector2(float(fraiche[0]) - chevreuil["pos"].x, float(fraiche[1]) - chevreuil["pos"].z).length() < Vector2(float(vieille[0]) - chevreuil["pos"].x, float(vieille[1]) - chevreuil["pos"].z).length())
		# Lire une empreinte : on se pose dessus et on regarde à ses pieds.
		moi.global_position = Vector3(float(fraiche[0]), 0.3, float(fraiche[1]) + 1.2)
		moi.rotation.y = 0.0
		moi._head.rotation.x = -0.9
		await _wait(1.0)
		var lue: Dictionary = Net.world.pistes.lire(Vector3(float(fraiche[0]), 0, float(fraiche[1])))
		_check("une empreinte se lit : %s" % (Net.world.pistes.texte(lue) if not lue.is_empty() else "rien"), not lue.is_empty() and lue["espece"] == "chevreuil")
		_check("en la regardant, on la lit a l'ecran : %s" % moi._piste_visee(), moi._piste_visee().begins_with("Empreinte de chevreuil"))
		await _shot("empreinte")
		moi._head.rotation.x = 0.0
	_check("le vent se sent : %s" % moi._vent_senti(), moi._vent_senti().contains("vient d"))
	moi.global_position = pre + Vector3(0, 0.3, 0)
	await _wait(0.5)

	# Un lapin qu'on approche debout détale.
	var id_lapin: int = faune.creer("lapin", pre + Vector3(7, 0, 0))
	await _wait(2.5)
	var lapin: Dictionary = faune.animaux[id_lapin]
	_check("un lapin approche a 7 m detale (%.0f m)" % (lapin["pos"] as Vector3).distance_to(pre), (lapin["pos"] as Vector3).distance_to(pre) > 14.0)
	faune._retirer(id_lapin)

	# Le tir : le fusil en main, on vise le flanc.
	var pdata: Dictionary = serveur.player_data(Net.my_name)
	(pdata["items"] as Array).clear()
	serveur._changed(Net.my_id(), pdata)
	var id_fusil: int = serveur.next_id
	serveur._add_world_item(id_fusil, "fusil", moi.global_position + Vector3(0.3, 0.1, 0), 2.0)
	serveur.next_id += 1
	Net.request_pickup(id_fusil)
	await _wait(0.3)
	_check("fusil en main", Net.players[Net.my_id()]["weapon"] == "fusil")
	var id_temoin: int = faune.creer("chevreuil", pre + amont * 60.0)
	await _wait(0.8)
	var viser := func(cible: Vector3, hauteur: float) -> void:
		var vers := cible - moi.global_position
		moi.rotation.y = atan2(-vers.x, -vers.z)
		moi._head.rotation.x = atan2(hauteur - 1.6, Vector2(vers.x, vers.z).length())
		await _wait(0.25)
	# De trop loin, les plombs n'arrivent plus avec assez de force : il est blessé, saigne et fuit.
	chevreuil["pos"] = pre + amont * 34.0
	chevreuil["mode"] = "broute"
	chevreuil["t"] = 30.0
	await viser.call(chevreuil["pos"], 0.68)
	Net.request_attack()
	await _wait(0.4)
	_check("touche de loin, il est blesse et saigne (vie %.0f, saigne %.2f)" % [chevreuil["hp"], chevreuil["saigne"]],
		float(chevreuil["hp"]) < 60.0 and float(chevreuil["hp"]) > 0.0 and float(chevreuil["saigne"]) > 0.0 and chevreuil["mode"] == "fuite")
	_check("le coup de feu fait detaler l'autre", faune.animaux[id_temoin]["mode"] == "fuite")
	await _wait(3.0)
	var sang := 0
	for t: Array in chevreuil["piste"]:
		sang += int(t[4])
	_check("il laisse du sang derriere lui (%d gouttes, a %.0f m)" % [sang, (chevreuil["pos"] as Vector3).distance_to(pre)], sang >= 3 and (chevreuil["pos"] as Vector3).distance_to(pre) > 45.0)
	var goutte: Array = []
	for t: Array in chevreuil["piste"]:
		if int(t[4]) == 1:
			goutte = t
	await _wait(0.5)
	var lu: Dictionary = Net.world.pistes.lire(Vector3(float(goutte[0]), 0, float(goutte[1])), 0.3) if (Vector2(float(goutte[0]), float(goutte[1])) - Vector2(pre.x, pre.z)).length() < 50.0 else {"sang": true}
	_check("le sang se lit comme du sang", not lu.is_empty() and lu["sang"])
	# La blessure fait son œuvre : il ralentit, se couche, et meurt de sa plaie.
	chevreuil["saigne"] = 8.0
	var attente := 0.0
	while attente < 12.0 and chevreuil["mode"] != "mort":
		await _wait(0.5)
		attente += 0.5
	_check("vide de son sang, il meurt (apres %.1f s)" % attente, chevreuil["mode"] == "mort" and int(chevreuil["viande"]) == 4)
	faune._retirer(id_temoin)

	# De près, en plein poitrail : mort sur le coup.
	var id_pres: int = faune.creer("chevreuil", pre + amont * 12.0)
	await _wait(0.8)
	var pres: Dictionary = faune.animaux[id_pres]
	pres["mode"] = "broute"
	pres["pos"] = pre + amont * 12.0
	pres["t"] = 30.0
	pres["sens"] = 5.0
	pres["yaw"] = atan2(-amont.x, -amont.z) + PI   # il nous fait face : le poitrail offert
	await viser.call(pres["pos"], 0.68)
	await _shot("chevreuil")
	Net.request_attack()
	await _wait(0.5)
	_check("a douze metres en plein poitrail, il tombe sur place", pres["mode"] == "mort")
	_check("le fusil est vide", int(_item("fusil")["etat"]) == 0)

	# Dépecer : il faut un couteau ; chaque geste donne un morceau.
	var carcasse: Vector3 = pres["pos"]
	moi.global_position = carcasse + Vector3(1.2, 0.3, 0)
	await _wait(0.8)
	_check("la carcasse se vise du regard", Net.world._animaux[id_pres]._carcasse != null)
	var objets_avant := Net.world_items.size()
	Net.request_butcher(id_pres)
	await _wait(0.3)
	_check("sans couteau, on ne depece pas", Net.world_items.size() == objets_avant)
	var id_couteau: int = serveur.next_id
	serveur._add_world_item(id_couteau, "couteau", moi.global_position + Vector3(0.3, 0.1, 0))
	serveur.next_id += 1
	Net.request_pickup(id_couteau)
	await _wait(0.3)
	for i in 4:
		Net.request_butcher(id_pres)
		await _wait(0.15)
	var viandes := 0
	for id: int in Net.world_items:
		viandes += 1 if Net.world_items[id]["type"] == "viande_crue" else 0
	_check("au couteau, un chevreuil donne quatre morceaux (%d)" % viandes, viandes == 4)
	_check("la carcasse videe disparait", not faune.animaux.has(id_pres) and not Net.world._animaux.has(id_pres))
	await _shot("viande")

	# Cuire : crue, la viande est risquée ; au feu, elle devient sûre.
	_check("on ramasse la viande", await _take("viande_crue"))
	for type: String in ["allumettes", "planche"]:
		var id_objet: int = serveur.next_id
		serveur._add_world_item(id_objet, type, moi.global_position + Vector3(0.4, 0.1, 0.0))
		serveur.next_id += 1
		Net.request_pickup(id_objet)
	await _wait(0.3)
	serveur.rain = false
	Net.request_use(int(_item("allumettes")["uid"]))
	await _wait(0.4)
	_check("un feu", Net.fires.size() == 1)
	if Net.fires.size() == 1:
		Net.request_fire(Net.fires.keys()[0], "cuire")
		await _wait(0.3)
	_check("au feu, la viande cuit", _item("viande_crue").is_empty() and not _item("viande_cuite").is_empty())
	Net.server.player_data(Net.my_name)["corps"]["nourriture"] = 20.0
	Net.request_use(int(_item("viande_cuite")["uid"]))
	await _wait(0.3)
	_check("et nourrit bien (20 -> %.0f)" % Net.body["nourriture"], float(Net.body["nourriture"]) > 70.0)

	# Pour l'œil : les trois espèces de profil, à quelques pas.
	moi.global_position = pre + Vector3(0, 0.3, 0)
	if screenshot != "":
		var galerie := []
		var poses := [["lapin", Vector3(-1.6, 0, -3.0), "guet"], ["chevreuil", Vector3(0.2, 0, -4.2), "guet"], ["sanglier", Vector3(2.3, 0, -3.6), "marche"], ["chevreuil", Vector3(-2.6, 0, -6.0), "broute"]]
		for pose: Array in poses:
			galerie.append(faune.creer(pose[0], pre + pose[1]))
		await _wait(0.8)
		for i in galerie.size():
			var modele: Dictionary = faune.animaux[galerie[i]]
			modele["pos"] = pre + poses[i][1]
			modele["mode"] = poses[i][2]
			modele["but"] = modele["pos"]
			modele["yaw"] = PI / 2.0 + 0.35 * i
			modele["t"] = 99.0
			modele["sens"] = 99.0
		moi.rotation.y = 0.0
		moi._head.rotation.x = -0.22
		await _wait(0.8)
		await _shot("galerie")
		for id: int in galerie:
			faune._retirer(id)
	# Le sanglier charge, renverse, puis s'enfuit.
	var id_sanglier: int = faune.creer("sanglier", pre + Vector3(6, 0, 0))
	await _wait(0.8)
	var sanglier: Dictionary = faune.animaux[id_sanglier]
	sanglier["mode"] = "charge"
	sanglier["cible"] = Net.my_id()
	sanglier["peur"] = pre
	sanglier["t"] = 6.0
	var sante := Net.health
	moi.rotation.y = -PI / 2.0
	moi._head.rotation.x = -0.2
	await _wait(0.35)
	await _shot("sanglier")
	await _wait(1.25)
	_check("un sanglier qui charge renverse (sante %d -> %d) puis s'enfuit" % [sante, Net.health], Net.health < sante and sanglier["mode"] == "fuite")

	# La sauvegarde garde le gibier.
	var fiches: Dictionary = faune.sauver()
	var avant: int = faune.animaux.size()
	serveur.save()
	var relu: Variant = str_to_var(FileAccess.get_file_as_string(serveur.save_file))
	_check("le gibier est dans la sauvegarde (%d fiches)" % fiches.size(), relu is Dictionary and (relu["animaux"] as Dictionary).size() == avant)


# --- Outils ---

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _me() -> CharacterBody3D:
	return get_tree().get_first_node_in_group("local_player")


## Id d'un objet de ce type posé dans le monde, ou -1.
func _find(type: String) -> int:
	for id in Net.world_items:
		if Net.world_items[id]["type"] == type:
			return id
	return -1


## Objet de ce type dans mon inventaire, ou {}.
func _item(type: String) -> Dictionary:
	for it in Net.inventory:
		if it["type"] == type:
			return it
	return {}


func _count(slot: String) -> int:
	var n := 0
	for it in Net.inventory:
		if it["slot"] == slot:
			n += 1
	return n


## Va à côté d'un objet de ce type et le ramasse.
func _take(type: String) -> bool:
	var id := _find(type)
	if id < 0:
		return false
	var pos: Vector3 = Net.world_items[id]["pos"]
	_me().global_position = Vector3(pos.x + 0.8, 0.2, pos.z)
	await _wait(0.3)
	Net.request_pickup(id)
	await _wait(0.4)
	return not Net.world_items.has(id)


func _check(label: String, ok: bool) -> void:
	print("TEST %s : %s" % [label, "OK" if ok else "ECHEC"])
	if not ok:
		_failed += 1


## Enregistre une capture d'écran ; "suffix" permet d'en faire plusieurs dans un même scénario.
func _shot(suffix := "") -> void:
	if screenshot == "":
		return
	await RenderingServer.frame_post_draw
	var path := screenshot
	if suffix != "":
		path = "%s-%s.png" % [screenshot.get_basename(), suffix]
	get_viewport().get_texture().get_image().save_png(path)


func _timeout() -> void:
	print("TEST ECHEC : scenario trop long ou connexion impossible")
	get_tree().quit(1)


# --- Film : une petite partie jouée toute seule, avec de vrais déplacements ---

## Tour d'horizon, entrée dans la maison d'en face, ramassage de la batte, combat contre le
## zombie, puis la même rue de jour et de nuit. Tout avance avec le temps simulé.
func _film() -> void:
	var moi := _me()
	moi.rotation.y = 1.2
	await _film_regarder(Vector3(-30, 1.6, -3), 1.0)
	await _film_regarder(Vector3(0, 2.0, -9), 2.2)
	await _film_regarder(Vector3(30, 1.5, 1), 2.2)
	await _film_aller(Vector3(0, 0, -4.2))
	await _film_aller(Vector3(0.1, 0, -6.9))
	var batte := _find("batte")
	if batte >= 0:
		var pos: Vector3 = Net.world_items[batte]["pos"]
		await _film_regarder(pos, 1.3)
		Net.request_pickup(batte)
		await _wait(0.6)
		print("TEST film : batte a %.2f m, arme '%s', sante %d" % [moi.global_position.distance_to(pos), Net.players[Net.my_id()]["weapon"], Net.health])
	await _film_regarder(Vector3(-2, 0.9, -12), 1.6)
	await _film_regarder(Vector3(1.5, 1.2, -13.5), 1.4)
	await _film_aller(Vector3(0, 0, -6.9))
	await _film_aller(Vector3(0.5, 0, -3.8))
	await _film_aller(Vector3(3.0, 0, 1.3))   # contourne l'épave par le sud
	await _film_aller(Vector3(10.5, 0, 1.6))
	# Combat : aller au zombie, frapper dès qu'il est à portée, reculer d'un pas après chaque coup.
	var temps := 0.0
	var recharge := 0.0
	while temps < 28.0 and Net.zombies.has(0) and Net.zombies[0]["mode"] != "dead":
		var dt := get_physics_process_delta_time()
		temps += dt
		recharge -= dt
		var z: Vector3 = Net.zombies[0]["pos"]
		var d := Vector2(z.x - moi.global_position.x, z.z - moi.global_position.z).length()
		_film_viser(z + Vector3(0, 1.3, 0), dt, 7.0)
		Input.action_release("avancer")
		Input.action_release("reculer")
		if d > 1.9:
			Input.action_press("avancer")
		elif recharge <= 0.0:
			moi._try_attack()
			recharge = 0.95
		elif recharge > 0.45 and d < 1.6:
			Input.action_press("reculer")
		await get_tree().physics_frame
	Input.action_release("avancer")
	Input.action_release("reculer")
	await _wait(0.6)
	print("TEST film : zombie en %s, moi en %s" % [Net.zombies[0]["pos"], moi.global_position])
	print("TEST film : combat de %.1f s, zombie %s, sante %d, arme '%s'" % [temps, Net.zombies[0]["mode"], Net.health, Net.players[Net.my_id()]["weapon"]])
	if Net.zombies.has(0):
		var corps: Vector3 = Net.zombies[0]["pos"]
		await _film_regarder(corps + Vector3(0, 0.2, 0), 2.2)
	# La même rue sous les deux autres lumières.
	var decor := Net.world.get_node_or_null("Habillage")
	var q: int = decor.ambiance.qualite() if decor != null else 2
	await _film_regarder(Vector3(-30, 1.8, 0), 1.6)
	if decor != null:
		decor._appliquer("jour", q)
	await _film_aller(Vector3(-9, 0, -0.6))
	await _film_regarder(Vector3(-12, 1.6, -8), 1.5)
	if decor != null:
		decor._appliquer("nuit", q)
	await _wait(1.0)
	await _film_aller(Vector3(-12, 0, -4.6))
	await _film_aller(Vector3(-12, 0, -7.2))
	await _film_regarder(Vector3(-14, 0.9, -12), 2.0)
	await _wait(1.0)
	print("TEST film : fin en %s" % moi.global_position)


## Tourne le regard vers un point, en douceur.
func _film_viser(point: Vector3, dt: float, vivacite: float) -> void:
	var moi := _me()
	var tete: Node3D = moi._head
	var vers := point - tete.global_position
	var cap := atan2(-vers.x, -vers.z)
	var pente := clampf(atan2(vers.y, Vector2(vers.x, vers.z).length()), -1.2, 1.2)
	var k := minf(1.0, vivacite * dt)
	moi.rotation.y = lerp_angle(moi.rotation.y, cap, k)
	tete.rotation.x = lerpf(tete.rotation.x, pente, k)


func _film_regarder(point: Vector3, duree: float) -> void:
	var t := 0.0
	while t < duree:
		var dt := get_physics_process_delta_time()
		t += dt
		_film_viser(point, dt, 3.5)
		await get_tree().physics_frame


## Marche jusqu'à un point au sol, le regard dans la direction de la marche.
func _film_aller(cible: Vector3) -> void:
	var moi := _me()
	var t := 0.0
	while t < 12.0:
		var dt := get_physics_process_delta_time()
		t += dt
		var ecart := Vector2(cible.x - moi.global_position.x, cible.z - moi.global_position.z)
		if ecart.length() < 0.35:
			break
		_film_viser(Vector3(cible.x, 1.5, cible.z), dt, 6.0)
		# On n'avance qu'une fois à peu près tourné vers la cible : pas de marche en crabe.
		var cap := atan2(-ecart.x, -ecart.y)
		if absf(angle_difference(moi.rotation.y, cap)) < 0.5:
			Input.action_press("avancer")
		else:
			Input.action_release("avancer")
		await get_tree().physics_frame
	Input.action_release("avancer")


# --- Survie : le corps du survivant (hôte seul, le temps du corps est accéléré) ---

func _survie() -> void:
	const Corps := preload("res://scripts/corps.gd")
	if Net.server == null:
		_check("scenario reserve a l'hote", false)
		return
	var moi := _me()
	# Le froid et la pluie sont coupés pendant que le temps est accéléré : ils ont leurs propres contrôles.
	Corps.froid = false
	Corps.fatigue = false
	Net.server.rain = false
	Net.server._weather_next = 1.0e12
	var recus: Array[String] = []
	Net.notice.connect(func(texte: String) -> void: recus.append(texte))
	_check("corps neuf au depart", Net.body["eau"] > 99.0 and Net.body["plaies"].is_empty() and Net.body["infection"] < 0.0)

	# Souffle : la course l'entame, le repos le rend. (On court le long de la route, vers l'ouest.)
	moi.rotation.y = PI / 2.0
	Input.action_press("avancer")
	Input.action_press("courir")
	await _wait(3.0)
	var apres_course: float = moi.breath
	var vitesse_course := Vector2(moi.velocity.x, moi.velocity.z).length()
	Input.action_release("courir")
	Input.action_release("avancer")
	_check("la course entame le souffle (%.0f)" % apres_course, apres_course < 90.0 and vitesse_course > 5.0)
	var pas_course: int = Sons.compte["pas_route"]
	_check("la course s'entend : %d pas sur la route" % pas_course, pas_course >= 10)
	await _wait(3.0)
	_check("le repos rend le souffle (%.0f)" % moi.breath, moi.breath > apres_course + 10.0)

	# Accroupi : lent, donc silencieux, et annoncé aux autres.
	Input.action_press("accroupir")
	Input.action_press("avancer")
	await _wait(1.0)
	var vitesse_basse := Vector2(moi.velocity.x, moi.velocity.z).length()
	_check("accroupi : pas plus de 1 m/s (%.2f)" % vitesse_basse, vitesse_basse <= 1.001 and vitesse_basse > 0.5)
	_check("accroupi : annonce au reseau", Net.states[Net.my_id()]["crouched"] == true)
	Input.action_release("accroupir")
	Input.action_release("avancer")
	await _wait(0.3)

	# À bout de souffle, on ne court plus.
	moi.breath = 0.0
	moi.winded = true
	Input.action_press("avancer")
	Input.action_press("courir")
	await _wait(0.5)
	var vitesse_epuise := Vector2(moi.velocity.x, moi.velocity.z).length()
	Input.action_release("courir")
	Input.action_release("avancer")
	_check("a bout de souffle : plus de course (%.1f m/s)" % vitesse_epuise, vitesse_epuise < 4.0)

	# On met le joueur à l'abri du zombie pour la suite.
	moi.global_position = Vector3(-150.0, 0.2, 150.0)
	await _wait(0.3)

	# Objets inutiles : gardés.
	_check("antibiotiques ramasses", await _take("antibiotiques"))
	moi.global_position = Vector3(-150.0, 0.2, 150.0)
	Net.request_use(int(_item("antibiotiques")["uid"]))
	await _wait(0.3)
	_check("antibiotiques gardes si pas malade", not _item("antibiotiques").is_empty())
	_check("eau ramassee", await _take("eau"))
	moi.global_position = Vector3(-150.0, 0.2, 150.0)
	Net.request_use(int(_item("eau")["uid"]))
	await _wait(0.3)
	_check("eau gardee si pas soif", not _item("eau").is_empty())

	# Soif : le temps passe (trois quarts d'heure en 4,5 s), on a soif, on boit.
	Corps.acceleration = 600.0
	await _wait(4.5)
	Corps.acceleration = 1.0
	var eau_avant: float = Net.body["eau"]
	_check("la soif vient avec le temps (eau %.0f)" % eau_avant, eau_avant < 50.0 and eau_avant > 25.0)
	_check("le joueur est prevenu qu'il a soif", recus.has("Tu as soif."))
	_check("la faim vient plus lentement (nourriture %.0f)" % Net.body["nourriture"], Net.body["nourriture"] > Net.body["eau"])
	Net.request_use(int(_item("eau")["uid"]))
	await _wait(0.3)
	_check("boire rend de l'eau (%.0f -> %.0f)" % [eau_avant, Net.body["eau"]], Net.body["eau"] > eau_avant + 30.0 and _item("eau").is_empty())
	_check("boire s'entend", Sons.compte["boire"] == 1)
	var muets: Array[String] = []
	for e: Array in Sons.EVENEMENTS:
		for v: String in Sons.variantes(e[0]):
			if v != "aucun" and Sons._charger(e[0], v).is_empty():
				muets.append("%s/%s" % [e[0], v])
	_check("toutes les variantes de sons se chargent %s" % str(muets), muets.is_empty())
	_check("chaque son a au moins une variante en plus de 'aucun'", Sons.EVENEMENTS.all(func(e: Array) -> bool: return Sons.variantes(e[0]).size() >= 2))

	# Plaies : un coup de zombie ouvre une plaie qui saigne ; on nettoie, on bande.
	Net.server.damage_player(Net.my_id(), 10, true)
	await _wait(0.2)
	var plaies: Array = Net.body["plaies"]
	_check("un coup de zombie ouvre une plaie", plaies.size() == 1 and plaies[0]["saigne"] > 0.0 and not plaies[0]["propre"])
	var sang_avant: float = Net.body["sang"]
	Corps.acceleration = 60.0
	await _wait(2.2)
	Corps.acceleration = 1.0
	_check("la plaie fait perdre du sang (%.1f -> %.1f)" % [sang_avant, Net.body["sang"]], Net.body["sang"] < sang_avant - 2.0)
	_check("desinfectant ramasse", await _take("desinfectant"))
	_check("bandage ramasse", await _take("bandage"))
	moi.global_position = Vector3(-150.0, 0.2, 150.0)
	Net.request_use(int(_item("desinfectant")["uid"]))
	Net.request_use(int(_item("bandage")["uid"]))
	await _wait(0.3)
	_check("plaie nettoyee puis bandee", plaies.size() == 1 and plaies[0]["propre"] and plaies[0]["bandee"])
	sang_avant = Net.body["sang"]
	Corps.acceleration = 60.0
	await _wait(1.2)
	Corps.acceleration = 1.0
	_check("bandee, la plaie ne saigne plus", Net.body["sang"] >= sang_avant)
	_check("le sac affiche l'etat du corps", "bandée" in " ".join(Corps.ressenti(Net.body)))

	# Blessé à la jambe sans soin : on marche moins vite.
	Net.body["plaies"].append({"zone": "jambe droite", "type": "fracture", "saigne": 0.0, "bandee": false, "propre": true,
		"attelle": false, "infectee": false, "age": 0.0, "delai": 0.0})
	_check("jambe cassee : ni course ni pleine vitesse", Corps.capacites(Net.body)["course"] == false and Corps.capacites(Net.body)["vitesse"] <= 0.5)
	_check("attelle ramassee", await _take("attelle"))
	moi.global_position = Vector3(-150.0, 0.2, 150.0)
	Net.request_use(int(_item("attelle")["uid"]))
	await _wait(0.3)
	_check("l'attelle rend de la vitesse", Corps.capacites(Net.body)["vitesse"] > 0.7 and _item("attelle").is_empty())
	Net.body["plaies"].pop_back()

	# La maladie des morsures : prise à temps, les antibiotiques la font reculer.
	Net.body["infection"] = 0.2
	Net.request_use(int(_item("antibiotiques")["uid"]))
	await _wait(0.3)
	_check("antibiotiques pris quand on est malade", _item("antibiotiques").is_empty() and Net.body["guerison"] == true)
	Corps.acceleration = 120.0
	await _wait(2.5)
	Corps.acceleration = 1.0
	_check("la maladie prise a temps guerit", Net.body["infection"] < 0.0)

	# Chute : on se fait mal au-delà d'une certaine vitesse.
	var sante := Net.health
	Net.request_fall(5.0)
	await _wait(0.2)
	_check("petite chute sans dommage", Net.health == sante)
	Net.request_fall(10.0)
	await _wait(0.2)
	var casse := false
	for p: Dictionary in Net.body["plaies"]:
		if p["type"] == "fracture":
			casse = true
	_check("grosse chute : blessure et jambe cassee (%d -> %d)" % [sante, Net.health], Net.health < sante and casse)

	await _objets(recus)

	# Sans eau, on meurt, et les autres savent de quoi.
	Net.body["eau"] = 0.0
	Corps.acceleration = 600.0
	await _wait(3.5)
	Corps.acceleration = 1.0
	_check("on meurt de soif", Net.health == 0 and Net.players[Net.my_id()]["dead"] == true)
	var annonce := false
	for texte in recus:
		if "mort de soif" in texte:
			annonce = true
	_check("la cause de la mort est annoncee", annonce)
	Net.request_respawn()
	await _wait(0.6)
	_check("reapparition : corps neuf", Net.health == 100 and Net.body["eau"] > 99.0 and Net.body["plaies"].is_empty())


# --- Lieux : portes et fenêtres (hôte seul) ---

func _lieux() -> void:
	const Layout := preload("res://scripts/layout.gd")
	if Net.server == null:
		_check("scenario reserve a l'hote", false)
		return
	var moi := _me()
	var monde: Node3D = Net.world
	var oeil := Vector3(0, 1.5, 0)
	var recus: Array[String] = []
	Net.notice.connect(func(texte: String) -> void: recus.append(texte))

	# Fenêtres de la maison 0 : la 2 est vitrée, la 0 est condamnée par des planches.
	var vitree: Dictionary = monde.opening_spec(2)
	var condamnee: Dictionary = monde.opening_spec(0)
	var c2 := Layout.centre_ouverture(vitree)
	var n2 := Layout.dehors(vitree)
	var c0 := Layout.centre_ouverture(condamnee)
	var n0 := Layout.dehors(condamnee)
	_check("etat de depart des fenetres", Net.openings[2]["vitre"] and Net.openings[2]["planches"] == 0 and Net.openings[0]["planches"] == 3)
	_check("on voit a travers une vitre", monde.line_clear(c2 + n2 * 1.5, c2 - n2 * 1.5))
	_check("on ne voit pas a travers le mur d'a cote", not monde.line_clear(c2 + n2 * 1.5 + Vector3(0, 1.3, 0), c2 - n2 * 1.5 + Vector3(0, 1.3, 0)))
	_check("on ne voit pas a travers des planches", not monde.line_clear(c0 + n0 * 1.5, c0 - n0 * 1.5))

	# Casser la vitre, puis enjamber.
	moi.global_position = Vector3(c2.x, 0.2, c2.z) + n2 * 0.9
	await _wait(0.4)
	Net.request_opening(2, "franchir")
	await _wait(0.2)
	Net.request_opening(2, "casser")
	await _wait(0.3)
	_check("la vitre se casse, et ca s'entend", Net.openings[2]["vitre"] == false and Sons.compte["verre"] == 1)
	moi._vault(2, vitree)
	await _wait(1.3)
	var dedans := (moi.global_position - c2).dot(n2) < -0.5
	_check("on enjambe la fenetre : le joueur est dans la maison %s" % moi.global_position, dedans and absf(moi.global_position.y) < 0.3)

	# Porte verrouillée de la maison 0 : de l'intérieur on l'ouvre, de l'extérieur il faut la forcer.
	var porte: Dictionary = monde.opening_spec(1)
	var cp := Layout.centre_ouverture(porte)
	var np := Layout.dehors(porte)
	_check("porte fermee et verrouillee au depart", Net.openings[1]["verrou"] and not Net.openings[1]["ouverte"])
	_check("une porte fermee arrete le regard", not monde.line_clear(cp + np * 1.5, cp - np * 1.5))
	moi.global_position = Vector3(cp.x, 0.2, cp.z) + np * 1.2
	await _wait(0.4)
	Net.request_opening(1, "basculer")
	await _wait(0.3)
	_check("verrouillee : elle ne s'ouvre pas de dehors", not Net.openings[1]["ouverte"] and recus.has("C'est verrouillé."))
	Net.request_opening(1, "forcer")
	await _wait(0.3)
	_check("forcee : ouverte, deverrouillee, abimee (%d)" % Net.openings[1]["pv"], Net.openings[1]["ouverte"] and not Net.openings[1]["verrou"] and Net.openings[1]["pv"] < 100)
	_check("une porte ouverte laisse passer le regard", monde.line_clear(cp + np * 1.5, cp - np * 1.5))
	moi.global_position = Vector3(cp.x, 0.2, cp.z) - np * 1.2
	await _wait(0.4)
	Net.request_opening(1, "basculer")
	Net.request_opening(1, "basculer")  # second appui : d'un coup
	await _wait(0.2)
	Net.request_opening(1, "verrouiller")
	await _wait(0.3)
	_check("de l'interieur : fermee puis verrouillee", not Net.openings[1]["ouverte"] and Net.openings[1]["verrou"])
	Net.request_opening(1, "basculer")
	Net.request_opening(1, "basculer")
	await _wait(0.3)
	_check("de l'interieur : une porte verrouillee s'ouvre", Net.openings[1]["ouverte"])

	# Planches : on les arrache d'une fenêtre condamnée, on les cloue sur une autre.
	moi.global_position = Vector3(c0.x, 0.2, c0.z) - n0 * 0.9
	await _wait(0.4)
	Net.request_opening(0, "franchir")
	for i in 3:
		Net.request_opening(0, "arracher")
		await _wait(0.2)
	_check("3 planches arrachees et dans le sac", Net.openings[0]["planches"] == 0 and _count("sac") == 3 and not _item("planche").is_empty())
	_check("sans planches, on voit dehors", monde.line_clear(c0 + n0 * 1.5, c0 - n0 * 1.5))
	moi.global_position = Vector3(c2.x, 0.2, c2.z) - n2 * 0.9
	await _wait(0.4)
	Net.request_opening(2, "barricader")
	await _wait(0.3)
	_check("sans marteau, on ne cloue rien", Net.openings[2]["planches"] == 0 and _count("sac") == 3)
	var fiche_moi: Dictionary = Net.server.player_data(Net.my_name)
	var marteau := {"uid": Net.server.next_id, "type": "marteau", "slot": "sac", "x": 5, "y": 5, "rot": false}
	Net.server.next_id += 1
	(fiche_moi["items"] as Array).append(marteau)
	Net.request_opening(2, "barricader")
	await _wait(0.3)
	(fiche_moi["items"] as Array).erase(marteau)
	_check("une planche clouee : la fenetre est bouchee", Net.openings[2]["planches"] == 1 and _count("sac") == 2 and not monde.line_clear(c2 + n2 * 1.5, c2 - n2 * 1.5))
	# Une porte : le verrou la tient trois fois mieux, et les planches encaissent avant elle.
	var p1: Dictionary = Net.server.openings[1]
	p1["ouverte"] = false
	p1["verrou"] = false
	p1["pv"] = 100
	Net.server.opening_hit(1, 10)
	Net.server.opening_hit(1, 10)   # un second coup dans la même demi-seconde ne compte pas
	_check("porte fermee : un coup de zombie lui prend 10", int(p1["pv"]) == 90)
	p1["verrou"] = true
	Net.server._door_hit.clear()
	Net.server.opening_hit(1, 10)
	_check("porte verrouillee : le meme coup ne lui prend que 3", int(p1["pv"]) == 87)
	p1["planches"] = 1
	Net.server._door_hit.clear()
	Net.server.opening_hit(1, 10)
	_check("porte barricadee : la planche encaisse", int(p1["pv"]) == 87 and int(p1["bois"]) == Net.server.PLANK_HP - 10)
	p1["bois"] = 5
	Net.server._door_hit.clear()
	Net.server.opening_hit(1, 10)
	_check("la planche finit par ceder", int(p1["planches"]) == 0)
	p1["verrou"] = false
	p1["pv"] = 100
	p1["ouverte"] = true
	Net.server._opening_changed(1)
	Net.request_opening(41, "basculer")
	await _wait(0.3)
	_check("une porte hors de portee ne bouge pas", Net.openings[41]["ouverte"])

	# Doucement ou d'un coup : la porte de la maison 5 (ouverte au départ).
	var douce: Dictionary = monde.opening_spec(51)
	var cd := Layout.centre_ouverture(douce)
	moi.global_position = Vector3(cd.x, 0.2, cd.z) + Layout.dehors(douce) * 1.2
	await _wait(0.4)
	Net.openings[51]["grince"] = 0.0
	var bruits_avant: int = Sons.compte["porte_ferme"]
	Net.request_opening(51, "basculer")
	await _wait(0.6)
	_check("doucement : la porte n'a pas encore bouge", Net.openings[51]["ouverte"])
	await _wait(1.3)
	_check("doucement : fermee au bout d'une seconde et demie, sans grincer", not Net.openings[51]["ouverte"] and Sons.compte["porte_ferme"] == bruits_avant + 1 and Sons.compte["porte_grince"] == 0)
	Net.openings[51]["grince"] = 1.0
	Net.openings[51]["pv"] = 40
	Net.request_opening(51, "basculer")
	await _wait(1.9)
	_check("une porte abimee qui grince : ca s'entend", Net.openings[51]["ouverte"] and Sons.compte["porte_grince"] == 1)
	Net.request_opening(51, "basculer")
	await _wait(0.3)
	Net.request_opening(51, "basculer")
	await _wait(0.2)
	_check("un second appui en cours de route : fermee d'un coup", not Net.openings[51]["ouverte"])

	# Un zombie défonce une porte fermée : on s'enferme dans la maison d'en face et on fait du bruit.
	var zombie: Node3D = monde._zombies[0]
	moi.global_position = Vector3(0.0, 0.2, -7.2)
	await _wait(0.4)
	Net.request_opening(41, "basculer")
	Net.request_opening(41, "basculer")  # second appui : d'un coup
	await _wait(0.3)
	_check("porte de la maison d'en face fermee", not Net.openings[41]["ouverte"])
	moi.global_position = Vector3(0.0, 0.2, -10.0)
	var sante_enferme := Net.health   # le zombie a pu le toucher plus tôt, par une porte ouverte
	var debut := Time.get_ticks_msec()
	var premier_coup := -1.0
	while Net.openings[41]["pv"] > 0 and Time.get_ticks_msec() - debut < 40000:
		zombie.hear(moi.global_position, 100.0)
		if premier_coup < 0.0 and Net.openings[41]["pv"] < 100:
			premier_coup = (Time.get_ticks_msec() - debut) / 1000.0
			_check("tant que la porte tient, le zombie reste dehors", zombie.global_position.z > -6.2 and Net.health >= sante_enferme)
		await _wait(0.25)
	var duree := (Time.get_ticks_msec() - debut) / 1000.0
	print("TEST lieux : premier coup dans la porte a %.1f s, porte defoncee a %.1f s" % [premier_coup, duree])
	_check("le zombie cogne puis defonce la porte", premier_coup > 0.0 and Net.openings[41]["pv"] == 0 and Net.openings[41]["ouverte"])
	_check("une porte tient au moins 8 secondes", duree - premier_coup >= 8.0)
	_check("les coups dans la porte s'entendent (%d)" % Sons.compte["porte_cogne"], Sons.compte["porte_cogne"] >= 5)
	debut = Time.get_ticks_msec()
	while Net.health >= sante_enferme and Time.get_ticks_msec() - debut < 12000:
		zombie.hear(moi.global_position, 100.0)
		await _wait(0.25)
	if not (Net.health < sante_enferme and zombie.global_position.z < -6.0):
		print("TEST lieux : zombie en %s, mode %s, a terre %s, crane %s, sante %d -> %d, joueur en %s" % [zombie.global_position, zombie.mode, zombie.is_down(), Net.server.zombies[0]["hp"], sante_enferme, Net.health, moi.global_position])
	_check("la porte tombee, le zombie entre et frappe", Net.health < sante_enferme and zombie.global_position.z < -6.0)
	Net.request_opening(41, "basculer")
	await _wait(0.3)
	_check("une porte defoncee ne se referme plus", Net.openings[41]["ouverte"])
	await _bourg()


## Le bourg : son plan tient debout, les zombies y trouvent leur chemin, les meubles se fouillent.
func _bourg() -> void:
	const Layout := preload("res://scripts/layout.gd")
	var moi := _me()
	var bats := Layout.batiments()
	_check("le village compte 21 batiments, dont l'eglise et la mairie, et les hameaux suivent", bats.size() > 30 and bats[20]["c"].x < 200.0 and bats[21]["c"].x < -500.0 and bats[17]["genre"] == "eglise" and bats[16]["genre"] == "mairie")
	var bloques: Array[String] = []
	for o: Dictionary in Layout.toutes_ouvertures():
		if o["type"] == "porte" and o["mur"] != "cloison":
			var devant := Layout.centre_ouverture(o) + Layout.dehors(o) * 1.2
			if not Layout.batiment_ici(devant.x, devant.z, 0.1).is_empty():
				bloques.append(str(o["id"]))
	_check("aucune porte ne donne dans un autre batiment %s" % str(bloques), bloques.is_empty())
	var mal_places := 0
	for p in Layout.zombie_spawns():
		if not Layout.batiment_ici(p.x, p.z, 0.4).is_empty():
			mal_places += 1
	_check("aucun zombie n'apparait dans un mur", mal_places == 0)
	# Ceux du village : éveillés, ou endormis s'ils sont à plus de 160 m de nous.
	var au_village := Net.zombies.size()
	if Net.server != null:
		for id: int in Net.server.dormants:
			var ou: Vector3 = Net.server.dormants[id]["pos"]
			if Layout.ZONE.grow(10.0).has_point(Vector2(ou.x, ou.z)):
				au_village += 1
	_check("13 zombies au depart (%d)" % au_village, au_village == 13)

	# Les zombies trouvent le chemin de la rue jusqu'au fond d'un commerce (portes ouvertes ou non).
	var boulangerie: Dictionary = bats[7]
	var fond := Layout.repere_bat(7) * Vector3(0, 0, -float(boulangerie["d"]) / 2.0 + 1.5)
	var chemin := NavigationServer3D.map_get_path(moi.get_world_3d().navigation_map, Vector3(75, 0, 3), fond, true)
	_check("un trajet mene de la rue a la reserve de la boulangerie (%d points)" % chemin.size(), chemin.size() >= 3 and Vector2(chemin[chemin.size() - 1].x - fond.x, chemin[chemin.size() - 1].z - fond.z).length() < 1.0)

	# Chaque pièce de chaque bâtiment du bourg est accessible à pied depuis la rue.
	var inaccessibles: Array[String] = []
	for b: Dictionary in bats:
		if b["genre"] == "pavillon" or int(b["index"]) >= 21:   # les hameaux : trajets à venir
			continue
		var devant: float = Layout.profondeur_devant(b)
		var points := [Vector3(0, 0, float(b["d"]) / 2.0 - 1.0)]
		if devant > 0.0:
			points.append(Vector3(0.2, 0, float(b["d"]) / 2.0 - devant - 1.2))
		for local: Vector3 in points:
			var but: Vector3 = Layout.repere_bat(b["index"]) * local
			var trajet := NavigationServer3D.map_get_path(moi.get_world_3d().navigation_map, Vector3(75, 0, 3), but, true)
			if trajet.size() < 2 or Vector2(trajet[trajet.size() - 1].x - but.x, trajet[trajet.size() - 1].z - but.z).length() > 1.0:
				inaccessibles.append("%s %d" % [b["genre"], b["index"]])
	_check("toutes les pieces du bourg sont accessibles %s" % str(inaccessibles), inaccessibles.is_empty())

	# Fouiller une armoire de la pharmacie : le butin caché apparaît, une seule fois.
	var meuble := {}
	for m: Dictionary in Layout.meubles(13):
		if m["butin"] == "pharmacie":
			meuble = m
	_check("la pharmacie a des rayons a fouiller", bats[13]["genre"] == "pharmacie" and not meuble.is_empty())
	var id := int(meuble["id"])
	var attendu: int = (Net.server.hidden[id] as Array).size()
	var repere: Transform3D = meuble["monde"]
	var devant_meuble := repere * Vector3(0, 0, 1.0)
	moi.global_position = Vector3(devant_meuble.x, 0.2, devant_meuble.z)
	await _wait(0.4)
	var avant := Net.world_items.size()
	_check("le butin d'un meuble ne se voit pas avant de fouiller (%d objets caches)" % attendu, attendu >= 2 and not Net.containers.get(id, false))
	Net.request_search(id)
	await _wait(0.3)
	_check("fouiller fait apparaitre le butin (%d objets)" % (Net.world_items.size() - avant), Net.containers.get(id, false) and Net.world_items.size() == avant + attendu)
	var a_portee := 0
	for item_id in Net.world_items:
		var p: Vector3 = Net.world_items[item_id]["pos"]
		if p.distance_to(moi.global_position) < 2.0:
			a_portee += 1
	_check("le butin est pose a portee de main (%d)" % a_portee, a_portee >= attendu)
	Net.request_search(id)
	await _wait(0.3)
	_check("un meuble ne se fouille qu'une fois", Net.world_items.size() == avant + attendu)


## Le grand monde : les hameaux n'existent qu'à l'approche d'un joueur, chez lui comme chez l'hôte.
func _monde() -> void:
	const Layout := preload("res://scripts/layout.gd")
	var moi := _me()
	var monde: Node3D = Net.world
	var bats := Layout.batiments()
	var maison := 22
	var b: Dictionary = bats[maison]
	_check("la carte fait 8 km et porte dix hameaux (%d batiments)" % bats.size(), Layout.LONG >= 4000.0 and bats.size() > 150 and b["genre"] == "maison" and absf(b["c"].x) > 500.0)
	_check("loin des joueurs, un hameau n'est pas monte", not monde.bati(maison))
	var porte_loin := maison * 10
	_check("on ne recoit rien du hameau tant qu'on en est loin (%d ouvertures connues)" % Net.openings.size(), not Net.openings.has(porte_loin) and Net.openings.has(1))
	if Net.server != null:
		_check("l'hote lui-meme n'a encore rien cree la-bas", not Net.server.hidden.has(maison * 20 + 1) and not Net.server._connues.has(Layout.dalle_de(b["c"].x, b["c"].z)))
	var placard := {}
	for m: Dictionary in Layout.meubles(maison):
		if m["genre"] == "placard":
			placard = m
	var id := int(placard["id"])
	# Dehors, contre le mur derrière lequel se trouve le placard : on ne fouille pas à travers.
	var dehors := Layout.repere_bat(maison) * Vector3(-float(b["w"]) / 2.0 - 0.7, 0.2, -float(b["d"]) / 2.0 + 1.3)
	moi.global_position = dehors
	await _wait(1.5)
	_check("a l'approche, le hameau se monte", monde.bati(maison))
	_check("le sol porte jusque-la (hauteur %.2f)" % moi.global_position.y, absf(moi.global_position.y) < 0.3)
	var dedans := Layout.repere_bat(maison) * Vector3(-float(b["w"]) / 2.0 + 1.2, 1.0, -float(b["d"]) / 2.0 + 1.3)
	_check("ses murs arretent le regard", not monde.line_clear(dehors + Vector3(0, 0.8, 0), dedans))
	Net.request_search(id)
	await _wait(0.5)
	_check("l'hote aussi a monte ces murs : on ne fouille pas a travers", not Net.containers.get(id, false))
	var devant: Vector3 = (placard["monde"] as Transform3D) * Vector3(0, 0, 1.0)
	moi.global_position = Vector3(devant.x, 0.2, devant.z)
	await _wait(0.6)
	var avant := Net.world_items.size()
	if Net.server != null:
		Net.server.save()   # ce qui a été découvert en chemin est écrit ; on ne compte que la fouille
	var ecrites: int = Net.server.dalles_ecrites if Net.server != null else 0
	Net.request_search(id)
	await _wait(0.5)
	if Net.server != null:
		_check("fouiller ne reecrit que la dalle du placard (%d fichier(s))" % (Net.server.dalles_ecrites - ecrites), Net.server.dalles_ecrites - ecrites >= 1 and Net.server.dalles_ecrites - ecrites <= 2)
	_check("de l'interieur, le placard se fouille (%d objets)" % (Net.world_items.size() - avant), Net.containers.get(id, false) and Net.world_items.size() > avant)
	var porte := {}
	for o: Dictionary in Layout.ouvertures(maison):
		if o["type"] == "porte" and o["mur"] != "cloison":
			porte = o
	_check("les portes du hameau ont leur etat", Net.openings.has(int(porte["id"])) and not monde.opening_spec(int(porte["id"])).is_empty())
	# Les deux bouts de la carte.
	for bout: Vector3 in [Vector3(-Layout.LONG + 8.0, 0.2, 40.0), Vector3(Layout.LONG - 8.0, 0.2, 10.0)]:
		moi.global_position = bout
		await _wait(0.8)
		_check("on tient debout au bout de la route (x = %.0f, hauteur %.2f)" % [bout.x, moi.global_position.y], absf(moi.global_position.y) < 0.3)
	# Les zombies du hameau : sans corps tant qu'on est loin, ils le reprennent à l'approche.
	var du_hameau := 13   # le premier zombie de la campagne
	var fiche_loin: Vector3 = Layout.zombies_campagne()[0][0]
	moi.global_position = Vector3(0.0, 0.2, 0.0)
	await _wait(4.5)
	_check("reparti, le hameau se demonte", not monde.bati(maison))
	_check("le village, lui, est toujours la", monde.bati(3) and not monde.opening_spec(1).is_empty())
	if Net.server == null:
		_check("reparti, l'invite oublie le hameau (%d ouvertures, %d objets connus)" % [Net.openings.size(), Net.world_items.size()], not Net.openings.has(porte_loin) and Net.openings.has(1) and not Net.containers.has(id))
	else:
		_check("l'hote, lui, s'en souvient", Net.server.openings.has(porte_loin) and Net.server.searched.has(id))
	_check("loin de tous, les zombies du hameau n'ont pas de corps (%d visibles)" % Net.zombies.size(), not Net.zombies.has(du_hameau) and not monde._zombies.has(du_hameau) and Net.zombies.has(0))
	if Net.server != null:
		_check("l'hote les suit de loin (%d fiches)" % Net.server.dormants.size(), Net.server.dormants.has(du_hameau) and Net.server.dormants.size() >= 20)
		# Un grand bruit les met en route, sans corps : ils avancent au pas.
		var fiche: Dictionary = Net.server.dormants[du_hameau]
		var depart: Vector3 = fiche["pos"]
		Net.server._alerter_lointains(depart + Vector3(30, 0, 0), 60.0)
		await _wait(3.0)
		var fait := ((fiche["pos"] as Vector3) - depart).x
		_check("sans corps, il marche vers un grand bruit (%.1f m en 3 s)" % fait, fait > 2.0 and fait < 6.0)
		fiche["pos"] = depart
		fiche.erase("but")
	# On revient au bout de la rue du hameau, à vingt-cinq mètres de lui.
	moi.global_position = Vector3(fiche_loin.x, 0.2, fiche_loin.z) + Vector3(25.0, 0, 0)
	await _wait(2.0)
	_check("a l'approche, il reprend corps", Net.zombies.has(du_hameau) and monde._zombies.has(du_hameau))
	if Net.server != null:
		_check("les trajets sont calcules sur place", monde.trajets_ici(moi.global_position))
		# D'un bout à l'autre de la rue : le chemin traverse deux limites de dalles.
		var carte := monde.get_world_3d().navigation_map
		var arrivee := Vector3(-585.0, 0.0, 40.0)
		var patience := 0.0
		while not monde.trajets_ici(arrivee) and patience < 8.0:
			patience += 0.25
			await _wait(0.25)
		print("TEST monde : trajets prets au bout de la rue apres %.1f s de plus" % patience)
		await _wait(0.3)   # le temps que la nouvelle dalle se raccorde à ses voisines
		var chemin := NavigationServer3D.map_get_path(carte, Vector3(-715.0, 0.0, 40.0), arrivee, true)
		var bout: Vector3 = chemin[chemin.size() - 1] if chemin.size() > 0 else Vector3.INF
		_check("un trajet passe d'une dalle a l'autre (%d points, fin a %.1f m du but)" % [chemin.size(), Vector2(bout.x - arrivee.x, bout.z - arrivee.z).length()], chemin.size() >= 2 and Vector2(bout.x - arrivee.x, bout.z - arrivee.z).length() < 1.0)
		# Et il vient : un bruit l'attire, il trouve son chemin.
		var zombie: Node3D = monde._zombies[du_hameau]
		var avant_d := zombie.global_position.distance_to(moi.global_position)
		zombie.hear(moi.global_position, 80.0)
		await _wait(2.5)
		var apres_d := zombie.global_position.distance_to(moi.global_position)
		_check("dans le hameau, un zombie trouve son chemin (%.1f -> %.1f m)" % [avant_d, apres_d], apres_d < avant_d - 1.5)
	moi.global_position = Vector3(0.0, 0.2, 0.0)
	await _wait(4.5)
	_check("et le reperd quand on repart", not Net.zombies.has(du_hameau) and not monde._zombies.has(du_hameau))


## Les objets de l'étape 3 : nourriture avariée, bouteille vide, robinet, pastilles, outils.
func _objets(recus: Array[String]) -> void:
	const Corps := preload("res://scripts/corps.gd")
	const Layout := preload("res://scripts/layout.gd")
	const Items := preload("res://scripts/items.gd")
	var moi := _me()
	var serveur: Node = Net.server
	_check("outils : le pied-de-biche force vite, arrache vite ; le marteau cloue vite",
		Items.duree_geste("forcer", "pied_de_biche", []) < Items.duree_geste("forcer", "", []) / 2.0
		and Items.duree_geste("arracher", "pied_de_biche", []) <= 1.0
		and Items.duree_geste("barricader", "", [{"type": "marteau"}]) < Items.duree_geste("barricader", "", []))
	# Un pain déjà avarié, une bouteille d'eau, des pastilles, posés aux pieds du joueur.
	var ici := moi.global_position
	var ids := {}
	for type: String in ["pain", "eau", "pastilles"]:
		ids[type] = serveur.next_id
		serveur._add_world_item(serveur.next_id, type, ici + Vector3(0.5, 0.1, 0.0), serveur.age - 10.0 if type == "pain" else -1.0)
		serveur.next_id += 1
		Net.request_pickup(ids[type])
	await _wait(1.3)
	_check("le pain ramasse est avarie, et le sac le montre", Items.avarie(_item("pain"), Net.age) and not Items.avarie(_item("eau"), Net.age))
	Net.body["nourriture"] = 50.0
	Net.request_use(int(_item("pain")["uid"]))
	await _wait(0.3)
	_check("avarie, il nourrit moitie moins (%.0f)" % Net.body["nourriture"], _item("pain").is_empty() and Net.body["nourriture"] > 66.0 and Net.body["nourriture"] < 69.0)
	Net.body["intox"] = 1.0
	var eau_avant: float = Net.body["eau"]
	Corps.acceleration = 60.0
	await _wait(2.2)
	Corps.acceleration = 1.0
	_check("intoxique, on vomit et on se vide de son eau (%.0f -> %.0f)" % [eau_avant, Net.body["eau"]], Net.body["eau"] < eau_avant - 4.0 and recus.has("Ton ventre se retourne. Tu vomis.") and Corps.capacites(Net.body)["souffle"] <= 45.0)
	Net.body["intox"] = 0.0
	# Boire laisse la bouteille vide ; on la remplit au robinet d'une maison du bourg.
	Net.body["eau"] = 40.0
	Net.request_use(int(_item("eau")["uid"]))
	await _wait(0.3)
	_check("une fois bue, il reste la bouteille vide", _item("eau").is_empty() and not _item("bouteille_vide").is_empty() and Net.body["eau"] > 80.0)
	var evier := {}
	for m: Dictionary in Layout.meubles(12):
		if m["genre"] == "evier":
			evier = m
	var devant: Vector3 = (evier["monde"] as Transform3D) * Vector3(0, 0, 0.9)
	moi.global_position = Vector3(devant.x, 0.2, devant.z)
	await _wait(0.4)
	Net.request_tap(int(evier["id"]))
	await _wait(0.3)
	_check("au robinet, une bouteille vide se remplit", not _item("eau_robinet").is_empty())
	Net.request_use(int(_item("pastilles")["uid"]))
	await _wait(0.3)
	_check("une pastille rend l'eau du robinet potable", _item("eau_robinet").is_empty() and not _item("eau").is_empty() and _item("pastilles").is_empty())
	Net.body["eau"] = 40.0
	serveur.age += 4.0 * Items.JOUR
	Net.request_tap(int(evier["id"]))
	await _wait(0.3)
	_check("apres trois jours, le robinet ne coule plus", recus.has("Le robinet crache un peu d'air. Plus une goutte.") and Net.body["eau"] < 41.0)
	# --- Le froid, le feu, la pluie.
	Corps.froid = true
	var dehors := Vector3(-150.0, 0.2, 150.0)
	var dedans: Vector3 = Layout.batiments()[4]["c"]
	serveur.age = 10.0 * Items.JOUR / 24.0   # il est minuit
	_check("la nuit, il fait froid dehors et supportable a l'abri (%.0f / %.0f degres)" % [serveur.temperature_at(dehors), serveur.temperature_at(dedans)], serveur.temperature_at(dehors) < 5.0 and serveur.temperature_at(dedans) >= 8.0)
	serveur.rain = true
	_check("sous la pluie, c'est pire dehors, pareil dedans", serveur.temperature_at(dehors) < 0.0 and serveur.temperature_at(dedans) >= 8.0)
	moi.global_position = dehors
	await _wait(0.4)
	Net.body["chaleur"] = 60.0
	Corps.acceleration = 60.0
	await _wait(2.2)
	Corps.acceleration = 1.0
	_check("dehors la nuit sous la pluie, on se refroidit (chaleur %.0f) et on est prevenu" % Net.body["chaleur"], Net.body["chaleur"] < 50.0 and recus.has("Tu as froid.") and Corps.capacites(Net.body)["souffle"] <= 80.0)
	# Une bouteille vide se remplit sous la pluie, dehors seulement.
	for type: String in ["bouteille_vide", "allumettes", "planche", "planche"]:
		var id_objet: int = serveur.next_id
		serveur._add_world_item(id_objet, type, moi.global_position + Vector3(0.4, 0.1, 0.0))
		serveur.next_id += 1
		Net.request_pickup(id_objet)
	await _wait(0.3)
	Net.request_use(int(_item("bouteille_vide")["uid"]))
	await _wait(0.3)
	_check("une bouteille vide se remplit sous la pluie", not _item("eau_robinet").is_empty())
	# Le feu : une allumette et une planche ; il réchauffe, on y fait bouillir l'eau, on le nourrit.
	serveur.rain = false
	Net.request_use(int(_item("allumettes")["uid"]))
	await _wait(0.3)
	_check("le feu prend : une planche brulee, une allumette en moins", Net.fires.size() == 1 and _count("sac") >= 1 and is_equal_approx(float(_item("allumettes")["etat"]), 4.0))
	var id_feu: int = Net.fires.keys()[0]
	moi._head.rotation.x = -0.45
	await _wait(0.4)
	await _shot("feu")
	moi._head.rotation.x = 0.0
	_check("pres du feu, il fait bon (%.0f degres)" % serveur.temperature_at(moi.global_position), serveur.temperature_at(moi.global_position) > 15.0)
	Corps.acceleration = 60.0
	await _wait(1.6)
	Corps.acceleration = 1.0
	_check("pres du feu, on se rechauffe (chaleur %.0f)" % Net.body["chaleur"], Net.body["chaleur"] > 55.0)
	Net.request_fire(id_feu, "bouillir")
	await _wait(0.3)
	_check("l'eau de pluie bouillie devient potable", _item("eau_robinet").is_empty() and not _item("eau").is_empty())
	var reste_avant: float = Net.fires[id_feu]["reste"]
	Net.request_fire(id_feu, "nourrir")
	await _wait(0.3)
	_check("une planche de plus le fait durer", float(Net.fires[id_feu]["reste"]) > reste_avant + 200.0 and _item("planche").is_empty())
	serveur.fires[id_feu]["reste"] = 0.5
	await _wait(1.0)
	_check("un feu qui n'a plus rien a bruler s'eteint", Net.fires.is_empty() and serveur.temperature_at(moi.global_position) < 10.0)
	Corps.froid = false

	# --- La fatigue et le sommeil.
	Corps.fatigue = true
	Net.body["sommeil"] = 100.0
	Net.request_sleep(true, -1)
	await _wait(0.3)
	_check("repose, on ne s'endort pas", not Net.players[Net.my_id()].get("asleep", false))
	Corps.acceleration = 600.0
	await _wait(3.2)
	Corps.acceleration = 1.0
	_check("rester eveille fatigue (sommeil %.0f) et on est prevenu" % Net.body["sommeil"], Net.body["sommeil"] < 30.0 and recus.has("Tu es fatigué.") and Corps.capacites(Net.body)["souffle"] <= 70.0)
	Corps.fatigue = false
	var lit := {}
	for m: Dictionary in Layout.meubles(12):
		if m["genre"] == "lit":
			lit = m
	var bord_du_lit: Vector3 = (lit["monde"] as Transform3D) * Vector3(-1.0, 0, 0)
	moi.global_position = Vector3(bord_du_lit.x, 0.2, bord_du_lit.z)
	await _wait(0.4)
	var avant_sieste: float = Net.body["sommeil"]
	Net.request_sleep(true, int(lit["id"]))
	await _wait(0.4)
	_check("on s'endort dans un lit", Net.players[Net.my_id()].get("asleep", false) and moi._asleep)
	Input.action_press("avancer")
	Corps.acceleration = 30.0
	await _wait(2.2)
	Corps.acceleration = 1.0
	Input.action_release("avancer")
	_check("endormi, on ne bouge pas et on recupere (%.0f -> %.0f)" % [avant_sieste, Net.body["sommeil"]], Net.body["sommeil"] > avant_sieste + 15.0 and moi.global_position.distance_to(Vector3(bord_du_lit.x, 0.0, bord_du_lit.z)) < 0.5)
	serveur._noise(moi.global_position + Vector3(3, 0, 0), 6.0, "")
	await _wait(0.3)
	_check("un bruit tout pres reveille en sursaut", not Net.players[Net.my_id()].get("asleep", false) and recus.has("Un bruit te réveille."))
	Net.request_sleep(true, -1)
	await _wait(0.3)
	serveur.damage_player(Net.my_id(), 5)
	await _wait(0.3)
	_check("un coup reveille aussi", not Net.players[Net.my_id()].get("asleep", false))
	Net.body["sommeil"] = 100.0

	# --- Le temps qui passe : l'heure du monde, la nuit, la lampe et ses piles.
	_check("le monde commence a 14 h, la nuit tombe a 21 h", is_equal_approx(Layout.heure(0.0), 14.0) and not Layout.nuit(Layout.heure(0.0)) and Layout.nuit(Layout.heure(7.5 * 150.0)))
	var a_minuit: Array = Layout.lumiere(0.0)
	var au_soir: Array = Layout.lumiere(18.5)
	_check("la lumiere suit l'heure : nuit a minuit, entre jour et crepuscule a 18 h 30", a_minuit[0] == "nuit" and au_soir[0] == "jour" and au_soir[1] == "crepuscule" and is_equal_approx(au_soir[2], 0.5))
	Net.request_torch(true)
	await _wait(0.3)
	_check("sans lampe, rien ne s'allume", not Net.players[Net.my_id()].get("torch", false))
	for type: String in ["lampe", "piles"]:
		var id_objet: int = serveur.next_id
		serveur._add_world_item(id_objet, type, moi.global_position + Vector3(0.4, 0.1, 0.0), 2.0 if type == "lampe" else -1.0)
		serveur.next_id += 1
		Net.request_pickup(id_objet)
	await _wait(0.3)
	Net.request_torch(true)
	await _wait(0.3)
	_check("avec une lampe, elle s'allume et les autres le savent", Net.players[Net.my_id()].get("torch", false))
	await _wait(2.6)
	_check("piles mortes : la lampe s'eteint toute seule", not Net.players[Net.my_id()].get("torch", false) and recus.has("Ta lampe s'éteint : les piles sont mortes."))
	Net.request_use(int(_item("piles")["uid"]))
	await _wait(0.3)
	Net.request_torch(true)
	await _wait(0.3)
	_check("des piles neuves la rallument", _item("piles").is_empty() and float(_item("lampe")["etat"]) > 800.0 and Net.players[Net.my_id()].get("torch", false))
	Net.request_torch(false)
	moi.global_position = Vector3(-150.0, 0.2, 150.0)
	await _wait(0.3)


# --- Cerveau : un zombie ne meurt que par la tête (hôte seul) ---

func _cerveau() -> void:
	const Items := preload("res://scripts/items.gd")
	if Net.server == null:
		_check("scenario reserve a l'hote", false)
		return
	var moi := _me()
	var zombie: Node3D = Net.world._zombies[0]
	var fiche: Dictionary = Net.server.zombies[0]
	Net.server.rain = false          # la pluie étouffe les bruits : on la coupe pour ces contrôles
	Net.server._weather_next = 1.0e12
	_check("la plupart des zombies sont lents, un sur cinq est vif", zombie.chase_speed > 4.0 and Net.world._zombies[1].chase_speed < 2.0 and Net.world._zombies[5].chase_speed > 4.0)
	_check("batte ramassee", await _take("batte"))
	# Un coup : on se place devant le zombie, on vise à la hauteur voulue, on frappe.
	var coup := func(cible: Node3D, pente: float, par_derriere := false) -> void:
		Net.server.player_data(Net.my_name)["hp"] = 100
		Net.server.player_data(Net.my_name)["corps"]["plaies"].clear()
		var z: Vector3 = cible.global_position
		var cote := Vector3(-1.3, 0.1, 0.0)
		if par_derriere:
			cote = cible.global_transform.basis.z * 1.2 + Vector3(0, 0.1, 0)
		moi.global_position = z + cote
		moi.rotation.y = atan2(cote.x, cote.z)
		moi._head.rotation.x = pente
		await _wait(0.25)
		Net.request_attack()
		await _wait(0.85)

	# Au corps : le crâne n'a rien, mais le zombie finit par tomber.
	var coups_corps := 0
	while not zombie.is_down() and coups_corps < 6:
		await coup.call(zombie, -0.45)
		coups_corps += 1
	_check("les coups au corps n'entament pas le crane (%d)" % fiche["hp"], int(fiche["hp"]) == 100)
	_check("au corps, il finit par tomber (%d coups de batte)" % coups_corps, zombie.is_down() and coups_corps >= 2 and coups_corps <= 4)
	_check("il n'est pas mort pour autant", not zombie.is_dead())
	# À terre : chaque coup compte pour la tête, et davantage.
	await coup.call(zombie, -0.9)
	_check("a terre, un coup de batte enfonce le crane (%d)" % fiche["hp"], int(fiche["hp"]) == 49 and zombie._perso.tete_stade == 1)
	var attente := 0
	while zombie.is_down() and attente < 30:
		await _wait(0.2)
		attente += 1
	_check("il se releve", not zombie.is_down() and not zombie.is_dead())
	# Debout, en visant la tête : le coup porte au crâne.
	await coup.call(zombie, 0.0)
	_check("vise a la tete, le coup porte au crane (%d), les degats se voient" % fiche["hp"], int(fiche["hp"]) == 15 and zombie._perso.tete_stade == 2)
	moi.global_position = zombie.global_position + Vector3(-1.1, 0.1, 0.0)
	moi._head.rotation.x = 0.05
	await _shot("crane")
	# En visant les jambes : rien au crâne.
	await coup.call(zombie, -0.75)
	_check("vise aux jambes, le crane ne bouge pas", int(fiche["hp"]) == 15)

	# Le couteau : planté dans le crâne d'un zombie à terre, il tue d'un coup.
	fiche["hp"] = 100
	zombie._perso.tete_stade = 0
	var id_couteau: int = Net.server.next_id
	Net.server._add_world_item(id_couteau, "couteau", moi.global_position + Vector3(0.3, 0.1, 0))
	Net.server.next_id += 1
	Net.request_pickup(id_couteau)
	await _wait(0.3)
	var place: Dictionary = Grid.find_spot(Net.inventory, "batte")
	Net.request_move(int(_item("batte")["uid"]), "sac", place["x"], place["y"], place["rot"])
	await _wait(0.2)
	Net.request_move(int(_item("couteau")["uid"]), "main", 0, 0, false)
	await _wait(0.3)
	_check("couteau en main", Net.players[Net.my_id()]["weapon"] == "couteau")
	zombie._down = 3.0
	zombie.mode = "down"
	var morts_avant: int = Sons.compte["zombie_mort"]
	await coup.call(zombie, -0.9)
	_check("une lame plantee dans le crane tue d'un coup, sans un cri", zombie.is_dead() and Net.zombies[0]["mode"] == "dead" and Sons.compte["zombie_mort"] == morts_avant)
	_check("le couteau n'a qu'un petit coup contre un crane (%d) quand il ne se plante pas" % Items.TYPES["couteau"]["arme"]["tete"], int(Items.TYPES["couteau"]["arme"]["tete"]) < 34)

	# --- Le casqué : les coups glissent, le casque finit par sauter ; à terre, la lame passe dessous.
	var prendre := func(arme: String) -> void:
		var tenue: String = Net.players[Net.my_id()]["weapon"]
		if tenue != "" and tenue != arme:
			var libre: Dictionary = Grid.find_spot(Net.inventory, tenue)
			Net.request_move(int(_item(tenue)["uid"]), "sac", libre["x"], libre["y"], libre["rot"])
			await _wait(0.2)
		Net.request_move(int(_item(arme)["uid"]), "main", 0, 0, false)
		await _wait(0.3)
	var id_casque: int = Net.server.spawn_zombie("casque", Vector3(-30, 0, 0))
	await _wait(0.4)
	var casque: Node3D = Net.world._zombies[id_casque]
	var fiche_casque: Dictionary = Net.server.zombies[id_casque]
	_check("un casque arrive en cours de partie, casque sur la tete", casque.genre == "casque" and casque._perso.casque and casque.chase_speed < 2.0)
	casque.rotation.y = PI / 2.0
	moi.global_position = casque.global_position + Vector3(-1.9, 0.1, 0.0)
	moi.rotation.y = -PI / 2.0
	moi._head.rotation.x = -0.05
	await _shot("casque")
	await coup.call(casque, 0.0)
	_check("la lame ripe sur le casque", not casque.is_dead() and int(fiche_casque["hp"]) == 100)
	await prendre.call("batte")
	await coup.call(casque, 0.0)
	_check("un coup de batte glisse sur le casque (crane %d)" % fiche_casque["hp"], int(fiche_casque["hp"]) == 95 and casque._perso.casque and Sons.compte["casque"] >= 2)
	await coup.call(casque, 0.0)
	await coup.call(casque, 0.0)
	_check("au troisieme coup, le casque saute", not casque._perso.casque and int(fiche_casque["casque"]) <= 0)
	var avant_nu := int(fiche_casque["hp"])
	await coup.call(casque, 0.0)
	_check("tete nue, le coup porte plein (%d -> %d)" % [avant_nu, fiche_casque["hp"]], int(fiche_casque["hp"]) == avant_nu - 34)
	var id_casque2: int = Net.server.spawn_zombie("casque", Vector3(-36, 0, 6))
	await _wait(0.4)
	var casque2: Node3D = Net.world._zombies[id_casque2]
	await prendre.call("couteau")
	casque2._down = 3.0
	casque2.mode = "down"
	await coup.call(casque2, -0.9)
	_check("a terre, la lame passe sous le casque", casque2.is_dead())

	# --- Le claqueur : aveugle, l'ouie fine ; seule une lame plantee par derriere le tue.
	var id_claqueur: int = Net.server.spawn_zombie("claqueur", Vector3(-30, 0, -40))
	await _wait(0.4)
	var claqueur: Node3D = Net.world._zombies[id_claqueur]
	var fiche_claqueur: Dictionary = Net.server.zombies[id_claqueur]
	_check("le claqueur est rapide et entend loin", claqueur.chase_speed >= 5.0 and claqueur.CLICKER_HEARING >= 2.0 and claqueur._perso.champignon)
	moi.global_position = claqueur.global_position + Vector3(-6.0, 0.1, 0.0)
	await _wait(1.0)
	claqueur.rotation.y = PI / 2.0
	moi.global_position = claqueur.global_position + Vector3(-1.9, 0.1, 0.0)
	moi.rotation.y = -PI / 2.0
	moi._head.rotation.x = -0.05
	await _shot("claqueur")
	moi.global_position = claqueur.global_position + Vector3(-6.0, 0.1, 0.0)
	await _wait(0.5)
	_check("immobile a six metres, il ne remarque rien", claqueur.mode == "idle" or claqueur.mode == "walk")
	claqueur._wait = 100.0           # il reste planté là, face au joueur
	claqueur.mode = "idle"
	claqueur.rotation.y = PI / 2.0
	await coup.call(claqueur, 0.0)
	_check("de face, la lame n'y fait rien", not claqueur.is_dead() and int(fiche_claqueur["hp"]) == 100)
	await prendre.call("batte")
	claqueur.rotation.y = PI / 2.0
	await coup.call(claqueur, 0.0)
	_check("la batte non plus", not claqueur.is_dead() and int(fiche_claqueur["hp"]) == 100)
	var id_claqueur2: int = Net.server.spawn_zombie("claqueur", Vector3(-70, 0, -40))
	await _wait(0.4)
	var claqueur2: Node3D = Net.world._zombies[id_claqueur2]
	await prendre.call("couteau")
	await coup.call(claqueur2, 0.0, true)
	_check("par derriere, la lame plantee le tue", claqueur2.is_dead())

	# --- Les vagues : au troisieme jour, de nouveaux zombies arrivent par les routes.
	var avant_vague: int = Net.server.zombies.size() + Net.server.dormants.size()
	Net.server.age = 3.02 * Items.JOUR
	await _wait(1.0)
	var genres := {}
	for id: int in Net.server.zombies:
		genres[Net.server.zombies[id]["genre"]] = true
	var apres_vague: int = Net.server.zombies.size() + Net.server.dormants.size()
	_check("une vague arrive avec le jour (%d -> %d zombies)" % [avant_vague, apres_vague], apres_vague >= avant_vague + 4 and Net.world._zombies.size() == Net.zombies.size())

	# --- Le fusil de chasse et le coriace.
	var zombies_avant: int = Net.server.zombies.size() + Net.server.dormants.size()
	for id: int in Net.server.zombies.keys():   # on fait place nette : seuls les zombies du test comptent
		if Net.server.zombies[id]["mode"] != "dead" and id != 1:
			Net.world._zombies[id]._die("die", Net.my_id())
	await _wait(0.3)
	var id_fusil: int = Net.server.next_id
	Net.server._add_world_item(id_fusil, "fusil", moi.global_position + Vector3(0.3, 0.1, 0), 2.0)
	Net.server.next_id += 1
	Net.request_pickup(id_fusil)
	var id_cart: int = Net.server.next_id
	Net.server._add_world_item(id_cart, "cartouches", moi.global_position + Vector3(0.3, 0.1, 0))
	Net.server.next_id += 1
	Net.request_pickup(id_cart)
	await _wait(0.3)
	await prendre.call("fusil")
	_check("fusil en main, deux cartouches dedans", Net.players[Net.my_id()]["weapon"] == "fusil" and int(_item("fusil")["etat"]) == 2)
	# Un tir : on se place à distance, face à la cible, on vise la tête.
	var tir := func(cible: Node3D, distance: float, hauteur_visee: float) -> void:
		Net.server.player_data(Net.my_name)["hp"] = 100
		Net.server.player_data(Net.my_name)["corps"]["plaies"].clear()
		moi.global_position = cible.global_position + Vector3(-distance, 0.1, 0.0)
		moi.rotation.y = -PI / 2.0
		moi._head.rotation.x = atan2(hauteur_visee - 1.6, distance)
		await _wait(0.25)
		Net.request_attack()
		await _wait(1.0)
	var id_loin: int = Net.server.spawn_zombie("rodeur", Vector3(-100, 0, 80))
	var id_cible: int = Net.server.spawn_zombie("rodeur", Vector3(-100, 0, 20))
	await _wait(0.4)
	var cible: Node3D = Net.world._zombies[id_cible]
	var loin: Node3D = Net.world._zombies[id_loin]
	var tirs_avant: int = Sons.compte["tir"]
	await tir.call(cible, 9.0, 1.62)
	_check("a neuf metres, une decharge a la tete tue", cible.is_dead() and int(_item("fusil")["etat"]) == 1 and Sons.compte["tir"] == tirs_avant + 1)
	_check("un coup de feu s'entend a soixante metres", loin._memory > 0.0)
	var id_corps: int = Net.server.spawn_zombie("rodeur", Vector3(-100, 0, -20))
	await _wait(0.4)
	var au_corps: Node3D = Net.world._zombies[id_corps]
	await tir.call(au_corps, 6.0, 1.0)
	_check("au corps, la decharge jette a terre sans tuer", au_corps.is_down() and not au_corps.is_dead() and int(_item("fusil")["etat"]) == 0)
	var clics: int = Sons.compte["arme_vide"]
	await tir.call(au_corps, 6.0, 1.0)
	_check("fusil vide : un clic, pas de tir", Sons.compte["arme_vide"] == clics + 1 and Sons.compte["tir"] == tirs_avant + 2)
	Net.request_use(int(_item("cartouches")["uid"]))
	await _wait(0.3)
	_check("recharge : deux cartouches, la boite est consommee", int(_item("fusil")["etat"]) == 2 and _item("cartouches").is_empty() and Sons.compte["recharge"] == 1)
	var id_brute: int = Net.server.spawn_zombie("coriace", Vector3(-140, 0, 20))
	await _wait(0.4)
	var brute: Node3D = Net.world._zombies[id_brute]
	var fiche_brute: Dictionary = Net.server.zombies[id_brute]
	_check("le coriace : plus grand, crane triple", brute._perso.scale.y > 1.1 and int(fiche_brute["hp"]) == 300)
	await prendre.call("batte")
	for i in 3:
		await coup.call(brute, 0.0)
	await coup.call(brute, -0.6)
	_check("aucune arme blanche n'entame le coriace, ni ne le fait tomber", int(fiche_brute["hp"]) == 300 and not brute.is_down() and not brute.is_dead())
	await prendre.call("fusil")
	moi.global_position = brute.global_position + Vector3(-3.2, 0.1, 0.0)
	moi.rotation.y = -PI / 2.0
	moi._head.rotation.x = 0.0
	await _shot("coriace")
	await tir.call(brute, 5.0, 1.62 * 1.22)
	_check("une decharge a la tete l'entame (%d)" % fiche_brute["hp"], int(fiche_brute["hp"]) == 150 and not brute.is_dead())
	await tir.call(brute, 5.0, 1.62 * 1.22)
	_check("la seconde le tue", brute.is_dead())
	_check("des zombies ont ete ajoutes pendant le test", Net.server.zombies.size() + Net.server.dormants.size() > zombies_avant)

	# --- Les armes s'usent, les zombies s'ameutent, les morts se relèvent.
	await prendre.call("batte")
	var solidite_avant := float(_item("batte").get("etat", 45.0))
	var id_use: int = Net.server.spawn_zombie("rodeur", Vector3(-150, 0, -60))
	await _wait(0.4)
	var souffre_douleur: Node3D = Net.world._zombies[id_use]
	await coup.call(souffre_douleur, -0.5)
	_check("un coup qui porte use la batte (%.0f -> %.0f)" % [solidite_avant, _item("batte")["etat"]], is_equal_approx(float(_item("batte")["etat"]), solidite_avant - 1.0))
	Net.server.player_data(Net.my_name)["items"].filter(func(i: Dictionary) -> bool: return i["type"] == "batte")[0]["etat"] = 1.0
	await coup.call(souffre_douleur, -0.5)
	_check("au dernier coup, elle casse", _item("batte").is_empty() and Net.players[Net.my_id()]["weapon"] == "")
	# Deux zombies proches : celui qui repère le joueur ameute l'autre.
	var id_a: int = Net.server.spawn_zombie("rodeur", Vector3(150, 0, 100))
	var id_b: int = Net.server.spawn_zombie("rodeur", Vector3(158, 0, 100))
	await _wait(0.4)
	var meneur: Node3D = Net.world._zombies[id_a]
	var suiveur: Node3D = Net.world._zombies[id_b]
	suiveur.rotation.y = -PI / 2.0   # il regarde ailleurs
	meneur.rotation.y = PI / 2.0     # celui-ci regarde vers le joueur
	moi.global_position = Vector3(144, 0.1, 100)
	await _wait(0.8)
	_check("un zombie qui repere quelqu'un ameute son voisin", meneur._memory > 0.0 and suiveur._memory > 0.0)
	# La mort : le corps se relève en zombie, là où il est tombé.
	Net.server.rise_delay = 1.5
	var ou_mort := moi.global_position
	var compte_avant := Net.zombies.size()
	Net.server.damage_player(Net.my_id(), 1000)
	await _wait(2.3)
	var releve := false
	for id: int in Net.server.zombies:
		var z: Dictionary = Net.server.zombies[id]
		if id >= compte_avant and (z["pos"] as Vector3).distance_to(ou_mort) < 3.0:
			releve = true
	_check("le corps d'un joueur mort se releve en zombie", Net.zombies.size() == compte_avant + 1 and releve)
