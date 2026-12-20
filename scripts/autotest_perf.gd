extends RefCounted
## Mesures de coût : rien n'est vérifié, on imprime des chiffres à comparer d'une version à l'autre.
## Appelé par scripts/autotest.gd (scénario « perf »), chez l'hôte. Chaque ligne commence par « PERF ».
##
## Sans fenêtre (--headless) : temps de chargement, mémoire, nœuds, puis le temps par image de la
## logique (server.gd, population, personnages incarnés, monde) au repos et avec soixante-dix
## morts incarnés qui poursuivent le joueur, puis les pics (sauvegarde, grilles de chemins, un
## chemin, accueil d'un joueur).
## Avec une fenêtre : objets, primitives et appels de dessin par image depuis cinq points de vue
## (cuisine de la maison, rue du lotissement, rue d'une ville, forêt, vue lointaine), ombres à
## part, lumières, et la qualité d'image du moment. Sans carte graphique, le temps d'une image
## rendue ne dit rien de la fluidité : il n'est pas imprimé.
##
##   godot --headless --path . -- --host --new --save=user://o_perf.sav --port=24300 --graine=7 --test=perf
##   godot --path . -- --host --new --save=user://o_perf.sav --port=24300 --graine=7 --heure=12 --test=perf --qualite=3
## (dans le cloud : sous xvfb et lavapipe, voir CLAUDE.md ; --resolution 960x540 avant « -- » va plus vite)
##   --qualite=1, 2 ou 3 fixe la qualité d'image ; sans elle, la qualité automatique s'ajuste (et
##     tombe au plus bas sans carte graphique : on vérifie ainsi ce qu'elle coupe)
##   --detail       ajoute, par vue, d'où viennent les triangles (familles de nœuds)
##   --screenshot=CHEMIN.png  enregistre aussi une image par vue (CHEMIN-vue.png), pour comparer
## Les durées dépendent de la machine et de sa charge : comparer deux versions sur la même
## machine, l'une après l'autre.

const Layout := preload("res://scripts/layout.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const NavGrid := preload("res://scripts/sim/navgrid.gd")

var test: Node          # le scénario qui nous appelle


func _wait(secondes: float) -> void:
	await test.get_tree().create_timer(secondes).timeout


func _moi() -> Node3D:
	return test.get_tree().get_first_node_in_group("local_player") as Node3D


func _aller(pos: Vector3) -> void:
	var moi := _moi()
	moi.global_position = Vector3(pos.x, maxf(pos.y, 0.2), pos.z)
	moi.set("velocity", Vector3.ZERO)


func mesurer() -> void:
	if Net.server == null:
		return
	var rendu := DisplayServer.get_name() != "headless"
	print("PERF mode=%s" % ("rendu" if rendu else "sans-fenetre"))
	print("PERF chargement_ms=%d (du lancement du moteur a la partie prete, attente d'une seconde comprise)" % Time.get_ticks_msec())
	await _wait(2.0)
	_etat("depart")
	if rendu:
		await _vues()
	else:
		await _images("repos", 240)
		await _charge()
		_pics()
		await _survivants()
	_etat("fin")


## Après la chute, toute la vallée terrée : ce que coûtent les survivants (scripts/habitants.gd).
## Un tour : chacun fait le point une fois, l'un après l'autre, en dix minutes de jeu (vingt secondes réelles).
func _survivants() -> void:
	var server: Node = Net.server
	var Timeline: Script = load("res://scripts/sim/timeline.gd")
	server.time = float(Timeline.times(server.normal_hours)["survie"]) + Clock.HOUR
	await _wait(0.5)
	for id in server.pop.actors:
		var a: Dictionary = server.pop.actors[id]
		if a["kind"] == "civil" and a["mode"] != "dead":
			a["etat"] = "cache"
	var h: RefCounted = server.habitants
	var t0 := Time.get_ticks_usec()
	h._refill()
	var refill := float(Time.get_ticks_usec() - t0) / 1000.0
	var n: int = h._file.size()
	var pas := PackedFloat64Array()
	while not h._file.is_empty():
		t0 = Time.get_ticks_usec()
		h.step(1.0 / h._rythme)    # juste de quoi en faire passer un
		pas.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	var total := refill
	for ms: float in pas:
		total += ms
	print("PERF survivants[tour] survivants=%d points=%d passage_sur_tous_ms=%.3f un_point_ms %s tour_entier_ms=%.2f (un tour toutes les 20 s reelles, un point par image au plus en temps normal)" % [n, pas.size(), refill, _stats(pas), total])
	var ticks := PackedFloat64Array()
	for i in 100:
		t0 = Time.get_ticks_usec()
		h.tick()
		ticks.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	print("PERF survivants[devant_un_joueur] ms %s (deux fois par seconde)" % _stats(ticks))
	await _images("survie", 240, true)


## Mémoire, nombre de nœuds et de corps physiques.
func _etat(quand: String) -> void:
	print("PERF etat[%s] memoire_Mo=%.1f objets=%d noeuds=%d ressources=%d corps_physiques_actifs=%d paires=%d iles=%d personnages=%d incarnes=%d objets_poses=%d" % [
		quand, float(OS.get_static_memory_usage()) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		int(Performance.get_monitor(Performance.PHYSICS_3D_ACTIVE_OBJECTS)), int(Performance.get_monitor(Performance.PHYSICS_3D_COLLISION_PAIRS)),
		int(Performance.get_monitor(Performance.PHYSICS_3D_ISLAND_COUNT)),
		Net.actors.size(), Net.world.get("_actors").size(), Net.world_items.size()])
	var genres := {}
	_compter(Net.world, genres)
	var lignes := []
	for g: String in genres:
		if int(genres[g]) >= 20:
			lignes.append("%s=%d" % [g, genres[g]])
	lignes.sort()
	print("PERF noeuds[%s] %s" % [quand, " ".join(lignes)])


func _compter(n: Node, genres: Dictionary) -> void:
	genres[n.get_class()] = int(genres.get(n.get_class(), 0)) + 1
	for c in n.get_children():
		_compter(c, genres)


## Statistiques d'une série de durées (ms).
func _stats(ms: PackedFloat64Array) -> String:
	if ms.is_empty():
		return "aucune"
	var tri := ms.duplicate()
	tri.sort()
	var somme := 0.0
	for v in tri:
		somme += v
	return "moy=%.3f p95=%.3f max=%.3f" % [somme / tri.size(), tri[int(tri.size() * 0.95)], tri[-1]]


## Le temps de la logique par image, sur `combien` images. La logique de l'hôte, du monde et des
## personnages incarnés est appelée d'ici, à la place du moteur, pour être chronométrée à part.
func _images(nom: String, combien: int, garder_en_vie := false) -> void:
	var tree := test.get_tree()
	var server: Node = Net.server
	var world: Node = Net.world
	var dormir := OS.low_processor_usage_mode_sleep_usec
	OS.low_processor_usage_mode_sleep_usec = 0
	server.set_process(false)
	world.set_process(false)
	var t_image := PackedFloat64Array()
	var t_server := PackedFloat64Array()
	var t_pop := PackedFloat64Array()
	var t_world := PackedFloat64Array()
	var t_acteurs := PackedFloat64Array()
	var t_physique := PackedFloat64Array()
	var incarnes := 0
	var dernier := Time.get_ticks_usec()
	var fiche: Dictionary = server.player_data(Net.my_name)
	for i in combien:
		await tree.physics_frame
		if garder_en_vie:
			fiche["hp"] = 100.0    # que la poursuite dure le temps de la mesure
		# Les personnages : leur _physics_process, appelé d'ici.
		var dp := test.get_physics_process_delta_time()
		var t0 := Time.get_ticks_usec()
		var corps: Dictionary = world.get("_actors")
		incarnes = corps.size()
		for id in corps:
			var a: Node = corps[id]
			if is_instance_valid(a) and a.is_inside_tree():
				a.set_physics_process(false)
				a._physics_process(dp)
		t_acteurs.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		await tree.process_frame
		var d := test.get_process_delta_time()
		t0 = Time.get_ticks_usec()
		server._process(d)
		t_server.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		t0 = Time.get_ticks_usec()
		world._process(d)
		t_world.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		# La population seule : un pas de plus, à vide (dt nul : personne n'avance). C'est une part
		# de ce que coûte server._process, comptée ici une seconde fois pour la connaître.
		t0 = Time.get_ticks_usec()
		server.pop.step(0.0, server.time, server.phase, {"line_clear": Callable(), "players": [_moi().global_position], "owners": {}, "calme": {}, "ouvert": server._building_open})
		t_pop.append(float(Time.get_ticks_usec() - t0) / 1000.0)
		t_physique.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		var maintenant := Time.get_ticks_usec()
		t_image.append(float(maintenant - dernier) / 1000.0)
		dernier = maintenant
	server.set_process(true)
	world.set_process(true)
	for id in world.get("_actors"):
		var a: Node = world.get("_actors")[id]
		if is_instance_valid(a):
			a.set_physics_process(true)
	OS.low_processor_usage_mode_sleep_usec = dormir
	print("PERF images[%s] personnages=%d incarnes=%d" % [nom, Net.actors.size(), incarnes])
	print("PERF images[%s] image_entiere_ms %s (calee sur les 60 pas de physique par seconde : ne dit que les depassements)" % [nom, _stats(t_image)])
	print("PERF images[%s] server_process_ms %s" % [nom, _stats(t_server)])
	print("PERF images[%s] world_process_ms %s" % [nom, _stats(t_world)])
	print("PERF images[%s] acteurs_physics_ms %s" % [nom, _stats(t_acteurs)])
	print("PERF images[%s] moteur_physique_ms(pire de la seconde) %s" % [nom, _stats(t_physique)])
	print("PERF images[%s] dont population_ms (pas a vide) %s" % [nom, _stats(t_pop)])


## Soixante-dix morts autour du joueur, dans la rue : la charge la plus lourde que le monde admette.
func _charge() -> void:
	var server: Node = Net.server
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	_aller(Layout.doorstep(chez, 6.0))
	await _wait(0.5)
	var centre := _moi().global_position
	var r := RandomNumberGenerator.new()
	r.seed = 11
	var nes := []
	for i in 70:
		var a := r.randf() * TAU
		var d := r.randf_range(8.0, 22.0)
		var z: Dictionary = server.pop.spawn_zombie(Vector3(centre.x + cos(a) * d, 0.0, centre.z + sin(a) * d * 0.4), 80.0 * Clock.HOUR)
		z["hp"] = 100000.0
		z["hp_max"] = 100000.0
		nes.append(int(z["id"]))
	await _wait(3.0)
	_etat("charge")
	await _images("charge-70", 300, true)
	for id: int in nes:
		server.pop.actors.erase(id)
	await _wait(1.0)
	if Net.players[Net.my_id()]["dead"]:
		print("PERF attention : le joueur est mort pendant la mesure en charge")
		Net.request_respawn()
		await _wait(1.0)


## Les pics : ce qui arrive d'un coup, de temps en temps.
func _pics() -> void:
	var server: Node = Net.server
	var world: Node = Net.world
	var ms := PackedFloat64Array()
	for i in 5:
		var t0 := Time.get_ticks_usec()
		server.save()
		ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	# Entre deux sauvegardes, un joueur a fouillé un meuble : seul ce meuble est remis en texte.
	var un_meuble: int = server.stores.keys()[0] if not server.stores.is_empty() else -1
	if un_meuble >= 0:
		(server.stores[un_meuble] as Array).append({"type": "conserve", "etat": {}, "perf": true})
		var t2 := Time.get_ticks_usec()
		server.save()
		print("PERF pic[sauvegarde] apres un meuble change : ms=%.1f" % (float(Time.get_ticks_usec() - t2) / 1000.0))
		(server.stores[un_meuble] as Array).pop_back()
		server.save()
	var taille := 0
	var f := FileAccess.open(server.save_file, FileAccess.READ)
	if f != null:
		taille = int(f.get_length())
	print("PERF pic[sauvegarde] les cinq, en ms : ", ms)
	print("PERF pic[sauvegarde] ms %s taille_ko=%.0f (toutes les %.0f s)" % [_stats(ms), float(taille) / 1024.0, float(server.AUTOSAVE_SECONDS)])
	# Le fichier écrit se relit, et le texte que l'hôte compose (server._save_text) est bien, au
	# caractère près, celui que var_to_str aurait donné.
	if f != null:
		var texte := f.get_as_text()
		var relu: Variant = str_to_var(texte)
		print("PERF verif[sauvegarde] relue=%s texte_identique_a_var_to_str=%s personnages=%s" % [relu is Dictionary,
			relu is Dictionary and server.has_method("_save_text") and server._save_text(relu) == var_to_str(relu),
			relu is Dictionary and (relu["actors"] as Dictionary).size() == (server.pop.actors as Dictionary).size()])
	# Les grilles de chemins : refaites comme au lancement.
	var grilles: Array = world.get("_grids")
	var gardees := grilles.duplicate()
	grilles.clear()
	var t1 := Time.get_ticks_usec()
	world._build_grids()
	print("PERF pic[grilles_de_chemins] ms=%.0f zones=%d" % [float(Time.get_ticks_usec() - t1) / 1000.0, grilles.size()])
	grilles.clear()
	grilles.append_array(gardees)
	# Un chemin d'un bout à l'autre du lotissement.
	ms = PackedFloat64Array()
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	for i in 20:
		var t0 := Time.get_ticks_usec()
		world.find_path(Vector3(-50.0 + float(i), 0.0, 20.0), Layout.standing_spot(chez, 0))
		ms.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	print("PERF pic[chemin] ms %s" % _stats(ms))
	# L'accueil d'un joueur : ce que l'hôte lui envoie d'un coup.
	var accueil := var_to_bytes([Net.players, Net.world_items, Net.doors, Net.windows, Net.ruins, Net.meubles, Net.autos]).size()
	print("PERF pic[accueil] octets=%d objets=%d portes=%d fenetres=%d" % [accueil, Net.world_items.size(), Net.doors.size(), Net.windows.size()])
	# Dix fois par seconde et par joueur : les personnages proches.
	var proches := 0
	var centre := _moi().global_position
	for id in Net.actors:
		var p: Vector3 = Net.actors[id]["pos"]
		if absf(p.x - centre.x) <= Net.ACTOR_RANGE and absf(p.z - centre.z) <= Net.ACTOR_RANGE:
			proches += 1
	print("PERF reseau[personnages] proches=%d octets_par_envoi~%d (10 par seconde et par joueur)" % [proches, proches * 22 + 40])


## Ce que le moteur dessine, depuis quatre endroits.
func _vues() -> void:
	var chez: Dictionary = Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = chez["c"]
	var dir := float(chez["dir"])
	var vues := [
		["maison", Vector3(c.x - 0.6, 1.55, c.z - dir * 1.0), Vector3(c.x - 2.0, 0.75, c.z - dir * 3.6)],
		["rue-lotissement", Vector3(-20.0, 1.6, 0.5), Vector3(20.0, 1.2, 0.0)],
		["rue-ville", Vector3(-560.0, 1.6, 0.5), Vector3(-500.0, 2.0, 0.0)],
		["foret", Vector3(90.0, 1.6, 70.0), Vector3(120.0, 2.0, 110.0)],
		["lointaine", Vector3(-420.0, 45.0, 60.0), Vector3(-520.0, 0.0, 0.0)],
	]
	var moi := _moi()
	if moi.get("hud") is CanvasLayer:
		(moi.hud as CanvasLayer).visible = false
	var cam := Camera3D.new()
	var ancienne := test.get_viewport().get_camera_3d()
	if ancienne != null:
		cam.fov = ancienne.fov
		cam.near = ancienne.near
		cam.far = ancienne.far
		cam.attributes = ancienne.attributes
		cam.environment = ancienne.environment
	test.add_child(cam)
	for v: Array in vues:
		var de: Vector3 = v[1]
		_aller(Vector3(de.x, 0.2, de.z))
		cam.look_at_from_position(de, v[2])
		cam.make_current()
		await _wait(1.5)
		for i in 6:
			await RenderingServer.frame_post_draw
			cam.make_current()
		var vp := test.get_viewport().get_viewport_rid()
		print("PERF vue[%s] objets=%d primitives=%d appels_de_dessin=%d | visible seul : objets=%d primitives=%d appels=%d | ombres : objets=%d primitives=%d appels=%d | memoire_video_Mo=%.0f textures_Mo=%.0f tampons_Mo=%.0f noeuds=%d" % [
			v[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
			float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)) / 1048576.0,
			float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)) / 1048576.0,
			float(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)) / 1048576.0,
			int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
		var lumieres := 0
		var ombres := 0
		for l: Node in test.get_tree().root.find_children("*", "Light3D", true, false):
			if (l as Light3D).is_visible_in_tree():
				lumieres += 1
				ombres += 1 if (l as Light3D).shadow_enabled else 0
		# La qualité d'image du moment (scripts/decor.gd, F3) : en automatique, elle baisse d'elle-même
		# quand l'image coûte trop cher. C'est le cas ici, sans carte graphique.
		var decor: Node = Net.world.get("decor")
		var qualite: int = decor.ambiance.qualite() if decor != null else 0
		var env: Environment = decor.ambiance.env if decor != null else null
		print("PERF vue[%s] lumieres_visibles=%d avec_ombre=%d | qualite=%d echelle_3d=%.2f sdfgi=%s brume_volume=%s ssil=%s reflets=%s msaa=%d ombre_soleil_m=%.0f" % [v[0], lumieres, ombres,
			qualite, test.get_viewport().scaling_3d_scale, env != null and env.sdfgi_enabled, env != null and env.volumetric_fog_enabled,
			env != null and env.ssil_enabled, env != null and env.ssr_enabled, test.get_viewport().msaa_3d,
			decor.ambiance.soleil.directional_shadow_max_distance if decor != null else 0.0])
		# Plus tard, sans que rien ait bougé : ce qui reste est redessiné à chaque image (les
		# ombres des lampes fixes, elles, ne sont refaites que si quelque chose bouge près d'elles).
		for i in 6:
			await RenderingServer.frame_post_draw
		print("PERF vue[%s] six images plus tard : primitives=%d appels_de_dessin=%d | ombres : primitives=%d appels=%d" % [
			v[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)])
		await _cadence(str(v[0]))
		if Net.options.has("detail"):
			_detail(str(v[0]), cam)
		if str(test.screenshot) != "":
			var chemin := "%s-%s.png" % [str(test.screenshot).get_basename(), v[0]]
			test.get_viewport().get_texture().get_image().save_png(chemin)
			print("PERF image ", chemin)


## Le temps d'une image, synchronisation verticale coupée : ce que la carte graphique tient
## vraiment. Avec un rendu logiciel (pas de carte graphique), ce chiffre ne vaut rien : on le dit.
func _cadence(nom: String) -> void:
	var carte := RenderingServer.get_video_adapter_name()
	var logiciel := carte.to_lower().contains("llvmpipe") or carte.to_lower().contains("swiftshader") or carte.to_lower().contains("software")
	var avant := DisplayServer.window_get_vsync_mode()
	var plafond := Engine.max_fps
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var vp := test.get_viewport().get_viewport_rid()
	var ms := PackedFloat64Array()
	var cpu := 0.0
	var gpu := 0.0
	var combien := 4 if logiciel else 120
	await RenderingServer.frame_post_draw
	var dernier := Time.get_ticks_usec()
	for i in combien:
		await RenderingServer.frame_post_draw
		var maintenant := Time.get_ticks_usec()
		ms.append(float(maintenant - dernier) / 1000.0)
		dernier = maintenant
		cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp) / float(combien)
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp) / float(combien)
	DisplayServer.window_set_vsync_mode(avant)
	Engine.max_fps = plafond
	var tri := ms.duplicate()
	tri.sort()
	var somme := 0.0
	for v in tri:
		somme += v
	var moy := somme / float(tri.size())
	print("PERF cadence[%s] %s image_ms moy=%.2f p95=%.2f max=%.2f soit %.0f images/s | rendu : processeur %.2f ms, carte %.2f ms | carte=\"%s\"" % [
		nom, "RENDU LOGICIEL, CHIFFRES SANS VALEUR :" if logiciel else "", moy, tri[int(tri.size() * 0.95)], tri[-1], 1000.0 / maxf(moy, 0.001), cpu, gpu, carte])


## Avec --detail : d'où viennent les triangles et les objets d'une vue, par famille de nœuds.
## Compté d'ici (volume de la caméra et distances d'affichage), sans les ombres : un ordre de grandeur.
func _detail(nom: String, cam: Camera3D) -> void:
	var plans := cam.get_frustum()
	var ou := cam.global_position
	var par := {}
	var tailles := {}
	for n: Node in test.get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		var g := n as GeometryInstance3D
		if not g.is_visible_in_tree():
			continue
		var boite := g.global_transform * g.get_aabb()
		var dehors := false
		for pl: Plane in plans:
			# Tous les coins du même côté d'un plan : hors du volume.
			var c := boite.get_support(-pl.normal)
			if pl.is_point_over(c):
				dehors = true
				break
		if dehors:
			continue
		var d := ou.distance_to(g.global_position)
		if g.visibility_range_end > 0.0 and d > g.visibility_range_end + g.visibility_range_end_margin:
			continue
		if g.visibility_range_begin > 0.0 and d < g.visibility_range_begin - g.visibility_range_begin_margin:
			continue
		var tris := 0
		var surfaces := 0
		var mesh: Mesh = null
		var fois := 1
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh != null:
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			fois = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mesh != null:
			var rid := mesh.get_rid()
			if not tailles.has(rid):
				var t := 0
				var ns := RenderingServer.mesh_get_surface_count(rid)
				for i in ns:
					var surf := RenderingServer.mesh_get_surface(rid, i)
					t += int(surf.get("index_count", 0)) / 3 if int(surf.get("index_count", 0)) > 0 else int(surf.get("vertex_count", 0)) / 3
				tailles[rid] = [t, ns]
			tris = int(tailles[rid][0]) * fois
			surfaces = int(tailles[rid][1])
		# La famille : les deux premiers étages sous le monde, sans les numéros.
		var chemin := str(Net.world.get_path_to(g)) if Net.world.is_ancestor_of(g) else str(g.get_path())
		var morceaux := chemin.split("/")
		var cle := "/".join(morceaux.slice(0, 2))
		var sans := ""
		for ch in cle:
			sans += ch if not (ch >= "0" and ch <= "9") else ""
		cle = "%s (%s)" % [sans, g.get_class().replace("Instance3D", "")]
		var e: Array = par.get(cle, [0, 0, 0])
		e[0] = int(e[0]) + 1
		e[1] = int(e[1]) + surfaces
		e[2] = int(e[2]) + tris
		par[cle] = e
	var cles := par.keys()
	cles.sort_custom(func(a: String, b: String) -> bool: return int(par[a][2]) > int(par[b][2]))
	for cle: String in cles:
		print("PERF detail[%s] %-46s objets=%-5d surfaces=%-5d triangles=%d" % [nom, cle, par[cle][0], par[cle][1], par[cle][2]])
