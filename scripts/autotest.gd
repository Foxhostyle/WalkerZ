extends Node
## Tests automatiques, lancés avec --test=SCENARIO (voir main.gd). Le jeu tourne normalement
## et ce script joue à la place du joueur, puis affiche ce qui a réussi ou échoué.
##   combat       : ramasser, ranger, équiper, jeter, tuer le zombie, se soigner
##   mort         : se laisser tuer, vérifier que les objets tombent, réapparaître
##   persistance  : après "combat" et relance de l'hôte, tout doit être resté en l'état
##   poursuite    : le zombie contourne les murs pour rejoindre un joueur dans une maison
##   entrees      : simule le clavier et la souris (à lancer avec une fenêtre, pas en --headless)
##   vitrine-*    : met en scène une capture d'écran (avec --screenshot)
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
		_:
			_check("scenario connu", false)
	print("TEST termine : %d echec(s)" % _failed)
	get_tree().quit(_failed)


# --- Scénarios ---

func _combat() -> void:
	if Net.server != null:
		var nav: NavigationMesh = Net.world._decor.navigation_mesh
		_check("carte de deplacement du zombie (%d polygones)" % nav.get_polygon_count(), nav.get_polygon_count() > 10)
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
	_check("zombie tue a la batte", Net.zombies[0]["mode"] == "dead")
	_check("joueur encore en vie", Net.health > 0)

	if Net.health < 100:
		var before := Net.health
		Net.request_use(int(_item("bandage")["uid"]))
		await _wait(0.3)
		_check("bandage soigne (%d -> %d)" % [before, Net.health], Net.health > before and _item("bandage").is_empty())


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
	_check("reapparition : au point de depart", absf(spawn.z) < 1.0 and absf(spawn.x) < 4.0)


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
