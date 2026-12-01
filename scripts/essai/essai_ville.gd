extends Node3D
## Essai technique : une ville factice et des zombies en nombre, pour savoir si le moteur et
## la machine tiennent 60 images par seconde. Tout se déroule seul ; le résultat s'affiche et
## s'écrit dans essai-ville-resultat.txt, à côté du projet. Échap quitte.
##
## Options (après "--") : --rapide (un seul palier court), --capture=CHEMIN (image puis suite).

const Ambiance := preload("res://scripts/vitrine/ambiance.gd")
const Geo := preload("res://scripts/vitrine/geo.gd")
const Ville := preload("res://scripts/essai/ville.gd")
const Personnage := preload("res://scripts/vitrine/personnage.gd")

const ZOMBIES := [50, 150, 300, 600]
const QUALITES := [1, 2, 3]
const NOMS_QUALITE := ["", "basse", "moyenne", "haute"]
const DUREE := 15.0          # secondes par palier
const REPOS := 3.0           # début de palier non mesuré (le temps que l'image se stabilise)
const CORPS_ANIMES := 40     # zombies montrés avec le corps animé du jeu, les plus proches
const PORTEE_ANIMES := 45.0
const FICHIER := "essai-ville-resultat.txt"

var _ambiance: Node3D
var _ville: Node3D
var _camera: Camera3D
var _texte: Label
var _titre: Label

# Zombies : simulation légère (position, cap, rue suivie) pour tous ; corps animé pour les proches.
var _pos := PackedVector3Array()
var _dir := PackedVector2Array()
var _vit := PackedFloat32Array()
var _actifs := 0
var _corps: Array[Node3D] = []
var _corps_de: PackedInt32Array = []   # indice du zombie montré par chaque corps, -1 si aucun
var _lointains: MultiMesh
var _tri := 0.0
var _rng := RandomNumberGenerator.new()

# Parcours de caméra : [position, point regardé], interpolés.
var _parcours: Array = []

var _paliers: Array = []
var _palier := -1
var _t := 0.0
var _mesures: Array = []        # durées d'image du palier (ms)
var _cpu := 0.0
var _gpu := 0.0
var _info := [0.0, 0.0, 0.0]
var _n_info := 0
var _resultats: Array = []
var _fini := false
var _rapide := false
var _capture := ""
var _dernier_us := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--rapide":
			_rapide = true
		elif arg.begins_with("--capture="):
			_capture = arg.trim_prefix("--capture=")
	_interface()
	_titre.text = "Walker Z - essai de ville : construction..."
	await get_tree().process_frame
	await get_tree().process_frame
	_rng.seed = 7
	_ambiance = Ambiance.new()
	add_child(_ambiance)
	_ville = Ville.new()
	add_child(_ville)
	_camera = Camera3D.new()
	_camera.fov = 68.0
	_camera.near = 0.1
	_camera.far = 1500.0
	add_child(_camera)
	_camera.make_current()
	_preparer_parcours()
	_preparer_zombies()
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	if _rapide:
		_paliers = [[150, 2]]
	else:
		for q in QUALITES:
			for z in ZOMBIES:
				_paliers.append([z, q])
	_palier_suivant()


func _interface() -> void:
	var couche := CanvasLayer.new()
	add_child(couche)
	_titre = Label.new()
	_titre.position = Vector2(20, 14)
	_titre.add_theme_font_size_override("font_size", 20)
	_titre.add_theme_color_override("font_outline_color", Color.BLACK)
	_titre.add_theme_constant_override("outline_size", 6)
	couche.add_child(_titre)
	_texte = Label.new()
	_texte.position = Vector2(20, 50)
	_texte.add_theme_font_size_override("font_size", 16)
	_texte.add_theme_color_override("font_outline_color", Color.BLACK)
	_texte.add_theme_constant_override("outline_size", 6)
	var police := SystemFont.new()
	police.font_names = PackedStringArray(["Consolas", "DejaVu Sans Mono", "Courier New", "monospace"])
	_texte.add_theme_font_override("font", police)
	couche.add_child(_texte)


# --- Parcours : une rue de pavillons, un carrefour, puis le boulevard vers le centre ---

func _preparer_parcours() -> void:
	var z0 := Ville.axe_rue(1)                 # rue est-ouest entre pavillons
	var x1 := Ville.axe_rue(2)                 # boulevard nord-sud qui longe le centre
	var y := 1.65
	_parcours = [
		[Vector3(x1 - 95.0, y, z0 + 1.0), Vector3(x1, y, z0)],
		[Vector3(x1 - 30.0, y, z0 + 1.0), Vector3(x1 + 10.0, y, z0 + 4.0)],
		[Vector3(x1 - 2.0, y, z0 + 2.0), Vector3(x1 + 2.0, y + 2.0, z0 + 60.0)],
		[Vector3(x1 + 1.0, y, z0 + 45.0), Vector3(x1 + 6.0, y + 6.0, z0 + 140.0)],
		[Vector3(x1 + 1.0, y, z0 + 110.0), Vector3(x1 + 30.0, y + 8.0, z0 + 190.0)],
	]


func _cadrer(k: float) -> void:
	var n := _parcours.size() - 1
	var f := clampf(k, 0.0, 1.0) * float(n)
	var i := mini(int(f), n - 1)
	var u := smoothstep(0.0, 1.0, f - float(i))
	u = lerpf(f - float(i), u, 0.5)
	var a: Array = _parcours[i]
	var b: Array = _parcours[i + 1]
	_camera.look_at_from_position((a[0] as Vector3).lerp(b[0], u), (a[1] as Vector3).lerp(b[1], u))


# --- Zombies ---

func _preparer_zombies() -> void:
	var total: int = ZOMBIES[ZOMBIES.size() - 1]
	_pos.resize(total)
	_dir.resize(total)
	_vit.resize(total)
	var centre: Vector3 = _parcours[2][0]
	for i in total:
		# Les rues autour du parcours sont les plus peuplées : c'est là que la caméra passe.
		var rue := _rng.randi_range(0, Ville.PATES)
		var le_long := centre.x + _rng.randfn(0.0, 110.0) if i % 2 == 0 else centre.z + _rng.randfn(0.0, 110.0)
		le_long = clampf(le_long, -Ville.cote() * 0.5, Ville.cote() * 0.5)
		var travers := Ville.axe_rue(rue) + _rng.randf_range(-3.5, 3.5)
		if i % 4 < 2:
			travers = (Ville.axe_rue(1) if i % 2 == 0 else Ville.axe_rue(2)) + _rng.randf_range(-3.5, 3.5)
		var sens := 1.0 if _rng.randf() < 0.5 else -1.0
		if i % 2 == 0:
			_pos[i] = Vector3(le_long, 0, travers)
			_dir[i] = Vector2(sens, 0)
		else:
			_pos[i] = Vector3(travers, 0, le_long)
			_dir[i] = Vector2(0, sens)
		_vit[i] = _rng.randf_range(0.5, 1.2)
	# Corps animés (ceux du jeu), réutilisés pour les zombies les plus proches de la caméra.
	for k in CORPS_ANIMES:
		var p: Node3D = Personnage.new()
		p.type = "zombie"
		p.graine = k
		add_child(p)
		p.visible = false
		p.process_mode = Node.PROCESS_MODE_DISABLED
		_corps.append(p)
		_corps_de.append(-1)
	# Silhouette simple pour tous les autres : un seul lot d'instances.
	var g := Geo.new(3)
	g.boite(Vector3(0.42, 0.62, 0.24), Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(0, 1.16, 0)), "tissu", Color(0.3, 0.32, 0.28), 0.04)
	g.boite(Vector3(0.2, 0.24, 0.21), Transform3D(Basis.IDENTITY, Vector3(0, 1.62, -0.05)), "tissu", Color(0.45, 0.5, 0.4), 0.05)
	for s: float in [-1.0, 1.0]:
		g.boite(Vector3(0.15, 0.86, 0.17), Transform3D(Basis(Vector3.RIGHT, 0.08 * s), Vector3(0.11 * s, 0.43, 0)), "tissu", Color(0.16, 0.17, 0.2), 0.03)
		g.boite(Vector3(0.1, 0.62, 0.11), Transform3D(Basis(Vector3.RIGHT, 0.25), Vector3(0.27 * s, 1.12, -0.06)), "tissu", Color(0.45, 0.5, 0.4), 0.03)
	_lointains = MultiMesh.new()
	_lointains.transform_format = MultiMesh.TRANSFORM_3D
	_lointains.mesh = g.maillage("tissu")
	_lointains.instance_count = total
	_lointains.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _lointains
	mmi.custom_aabb = AABB(Vector3(-600, -2, -600), Vector3(1200, 8, 1200))
	add_child(mmi)


func _avancer_zombies(delta: float) -> void:
	var demi := Ville.cote() * 0.5 - 2.0
	for i in _actifs:
		var p := _pos[i]
		var d := _dir[i]
		p.x += d.x * _vit[i] * delta
		p.z += d.y * _vit[i] * delta
		# Au bord de la ville, demi-tour. À un carrefour, parfois un virage.
		if absf(p.x) > demi or absf(p.z) > demi:
			d = -d
			p.x = clampf(p.x, -demi, demi)
			p.z = clampf(p.z, -demi, demi)
		elif _rng.randf() < delta * 0.02:
			var le_long := p.x if d.x != 0.0 else p.z
			var pres := fposmod(le_long + Ville.cote() * 0.5 - Ville.RUE * 0.5 + 3.0, Ville.PAS)
			if pres < 6.0:
				d = Vector2(d.y, d.x) * (1.0 if _rng.randf() < 0.5 else -1.0)
		_pos[i] = p
		_dir[i] = d


func _montrer_zombies(delta: float) -> void:
	# De temps en temps, on choisit les zombies assez proches pour mériter un corps animé.
	_tri -= delta
	if _tri <= 0.0:
		_tri = 0.4
		var cam := _camera.global_position
		var proches: Array = []
		for i in _actifs:
			var d2 := cam.distance_squared_to(_pos[i])
			if d2 < PORTEE_ANIMES * PORTEE_ANIMES:
				proches.append([d2, i])
		proches.sort()
		var voulus := {}
		for k in mini(proches.size(), CORPS_ANIMES):
			voulus[proches[k][1]] = true
		var libres: Array[int] = []
		for k in CORPS_ANIMES:
			if _corps_de[k] >= 0 and voulus.has(_corps_de[k]):
				voulus.erase(_corps_de[k])
			else:
				_corps_de[k] = -1
				libres.append(k)
		for i: int in voulus:
			if libres.is_empty():
				break
			_corps_de[libres.pop_back()] = i
		for k in CORPS_ANIMES:
			var actif := _corps_de[k] >= 0
			_corps[k].visible = actif
			_corps[k].process_mode = Node.PROCESS_MODE_INHERIT if actif else Node.PROCESS_MODE_DISABLED
	var anime := {}
	for k in CORPS_ANIMES:
		var i := _corps_de[k]
		if i >= 0 and i < _actifs:
			anime[i] = true
			_corps[k].suivre(_pos[i], atan2(-_dir[i].x, -_dir[i].y))
	var n := 0
	for i in _actifs:
		if anime.has(i):
			continue
		_lointains.set_instance_transform(n, Transform3D(Basis(Vector3.UP, atan2(-_dir[i].x, -_dir[i].y)), _pos[i]))
		n += 1
	_lointains.visible_instance_count = n


# --- Paliers et mesures ---

func _palier_suivant() -> void:
	_palier += 1
	if _palier >= _paliers.size():
		_terminer()
		return
	_actifs = _paliers[_palier][0]
	_ambiance.regler_qualite(_paliers[_palier][1])
	for k in CORPS_ANIMES:
		_corps_de[k] = -1
	_tri = 0.0
	_t = 0.0
	_mesures.clear()
	_cpu = 0.0
	_gpu = 0.0
	_info = [0.0, 0.0, 0.0]
	_n_info = 0
	_dernier_us = Time.get_ticks_usec()


func _process(delta: float) -> void:
	if _fini or _palier < 0:
		return
	var duree := 3.0 if _rapide else DUREE
	var repos := 1.0 if _rapide else REPOS
	_t += delta
	_cadrer(_t / duree)
	_avancer_zombies(delta)
	_montrer_zombies(delta)
	var maintenant := Time.get_ticks_usec()
	var ms := float(maintenant - _dernier_us) / 1000.0
	_dernier_us = maintenant
	if _t > repos:
		_mesures.append(ms)
		var vp := get_viewport().get_viewport_rid()
		_cpu += RenderingServer.viewport_get_measured_render_time_cpu(vp)
		_gpu += RenderingServer.viewport_get_measured_render_time_gpu(vp)
		_info[0] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		_info[1] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		_info[2] += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		_n_info += 1
	_titre.text = "Walker Z - essai de ville    palier %d / %d : %d zombies, qualité %s    %d images/s    (Échap pour quitter)" % [
		_palier + 1, _paliers.size(), _actifs, NOMS_QUALITE[_paliers[_palier][1]], roundi(1000.0 / maxf(ms, 0.01))]
	if _capture != "" and _t > duree * 0.55:
		var chemin := _capture
		_capture = ""
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(chemin)
	if _t >= duree:
		_noter()
		_palier_suivant()


func _noter() -> void:
	if _mesures.is_empty():
		return
	var tri := _mesures.duplicate()
	tri.sort()
	var somme := 0.0
	for m: float in tri:
		somme += m
	var moyenne := somme / float(tri.size())
	# Le 1 % d'images les plus lentes : c'est lui qu'on ressent comme des saccades.
	var n_lent := maxi(1, tri.size() / 100)
	var lent := 0.0
	for k in n_lent:
		lent += tri[tri.size() - 1 - k]
	lent /= float(n_lent)
	var n := float(maxi(_n_info, 1))
	_resultats.append({
		"zombies": _actifs, "qualite": _paliers[_palier][1], "ips": 1000.0 / moyenne, "ips_lent": 1000.0 / lent,
		"cpu": _cpu / n, "gpu": _gpu / n, "objets": _info[0] / n, "triangles": _info[1] / n, "appels": _info[2] / n,
		"memoire": RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
	})


func _verdict(r: Dictionary) -> String:
	if r["ips_lent"] >= 55.0:
		return "tient 60"
	if r["ips"] >= 60.0:
		return "60 en moyenne, avec des saccades"
	return "ne tient pas 60"


func _terminer() -> void:
	_fini = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED)
	# La taille réelle de la fenêtre : c'est elle qui compte pour la carte graphique.
	var taille := Vector2(DisplayServer.window_get_size())
	var l: Array[String] = []
	l.append("WALKER Z - ESSAI DE VILLE")
	l.append("Date : %s" % Time.get_datetime_string_from_system(false, true))
	l.append("Carte graphique : %s (%s)" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor()])
	l.append("Processeur : %s, %d coeurs" % [OS.get_processor_name(), OS.get_processor_count()])
	l.append("Systeme : %s   Moteur : Godot %s" % [OS.get_name(), Engine.get_version_info()["string"]])
	l.append("Image : %d x %d" % [int(taille.x), int(taille.y)])
	l.append("Ville : %d m de cote, %d batiments (%d pavillons, %d immeubles)" % [int(Ville.cote()), _ville.nb_batiments, _ville.nb_pavillons, _ville.nb_immeubles])
	if _rapide:
		l.append("ATTENTION : essai rapide, un seul palier court. Ces chiffres ne valent rien.")
	l.append("")
	l.append("zombies  qualite   images/s  1% lent   proc. ms  carte ms  objets  triangles  appels  mem. Mo  verdict")
	for r: Dictionary in _resultats:
		l.append("%7d  %-8s  %8.1f  %7.1f  %8.2f  %8.2f  %6d  %9d  %6d  %7d  %s" % [
			r["zombies"], NOMS_QUALITE[r["qualite"]], r["ips"], r["ips_lent"], r["cpu"], r["gpu"],
			int(r["objets"]), int(r["triangles"]), int(r["appels"]), int(r["memoire"]), _verdict(r)])
	l.append("")
	l.append("images/s : moyenne. 1% lent : vitesse pendant les pires images (les saccades).")
	l.append("proc. / carte ms : temps de calcul d'une image. Pour 60 images/s, le total doit rester sous 16,7 ms.")
	var texte := "\n".join(l)
	var chemin := ProjectSettings.globalize_path("res://").path_join(FICHIER)
	var f := FileAccess.open(chemin, FileAccess.WRITE)
	if f == null:
		chemin = ProjectSettings.globalize_path("user://").path_join(FICHIER)
		f = FileAccess.open(chemin, FileAccess.WRITE)
	if f != null:
		f.store_string(texte + "\n")
		f.close()
	print(texte)
	print("Resultat ecrit dans : %s" % chemin)
	_titre.text = "Essai terminé. Résultat écrit dans : %s    (Échap pour quitter)" % chemin
	_texte.text = texte
	var fond := ColorRect.new()
	fond.color = Color(0, 0, 0, 0.72)
	_texte.get_parent().add_child(fond)
	_texte.get_parent().move_child(fond, 0)
	fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if _rapide:
		await get_tree().create_timer(0.5).timeout
		get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and key.keycode == KEY_ESCAPE:
		get_tree().quit()
