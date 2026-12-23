extends Node
## Point d'entrée : touches, menu principal, lancement et arrêt d'une partie.
##
## Options de lancement (après "--"), utiles pour les tests :
##   --host                héberger tout de suite
##   --new                 avec --host : repartir d'un monde neuf
##   --join=ADRESSE        rejoindre tout de suite
##   --name=PSEUDO         pseudo à utiliser
##   --save=CHEMIN         fichier de sauvegarde de l'hôte
##   --port=NUMERO         port réseau (pour tester sans gêner une partie déjà ouverte)
##   --test=SCENARIO       lance un scénario de scripts/autotest.gd, puis quitte
##   --screenshot=CHEMIN   enregistre une capture d'écran, puis quitte
##   --delay=SECONDES      attente avant la capture (2 par défaut)
##   --profil=METIER:TRAIT,TRAIT:ANIMAL   personnage (ex. infirmier:discret,fumeur:chien)
##   --heure=17.5          avec --new : heure de départ du monde (7 par défaut)
##   --vie-normale=HEURES  avec --new : durée de la vie normale avant l'annonce (11 par défaut)
##   --temps=FACTEUR       fait passer le temps du jeu plus vite (pour les tests)
##   --graine=NOMBRE       avec --new : graine du monde
##   --sans-habitants      avec --new : un monde vide (pour les tests)
##   --sans-faune          sans bêtes sauvages (chevreuils, lapins, rats, corbeaux)
##   --cam=x,y,z,vx,vy,vz  pour les captures : le joueur est posé en x,z et une caméra fixe, en x,y,z,
##                         regarde vers vx,vy,vz
##   --meteo=brouillard    pour les captures, chez l'hôte : impose le temps qu'il fait
##   --reglages[=pause]    ouvre les réglages (ou le menu d'Échap) au lancement (pour les captures)
##   --fiche               ouvre la fiche de personnage au lancement (pour les captures)
##   --sans-modeles        les objets dessinés par le code, sans les modèles de modeles/ (pour comparer)
##   --sans-clips          les personnages animés par le calcul, sans les clips de modeles/animations.bin (pour comparer)
##   --sans-sons           tous les sons fabriqués par le code, sans les enregistrements de sons/ (pour comparer)
##   --triche              chez l'hôte : mode test, console ² ou F1 (voir scripts/triches.gd)

const World := preload("res://scripts/world.gd")
const Reglages := preload("res://scripts/reglages.gd")
const Traits := preload("res://scripts/traits.gd")
const SETTINGS_FILE := "user://reglages.cfg"

var _world: Node3D
var _menu: Control
var _name_edit: LineEdit
var _ip_edit: LineEdit
var _host_button: Button
var _new_button: Button
var _status: Label
var _confirm_new := false
var _profile: Dictionary = Traits.default_profile()
var _sheet: Control
var _sheet_points: Label
var _sheet_ok: Button
var _trait_boxes: Dictionary = {}
var _metier_pick: OptionButton
var _animal_pick: OptionButton
var _profile_button: Button
var _triche_box: CheckBox
var _pause: CanvasLayer        # menu d'Échap et réglages (scripts/menu_pause.gd)


func _ready() -> void:
	_setup_inputs()
	Reglages.charger()
	Reglages.appliquer()
	_pause = preload("res://scripts/menu_pause.gd").new()
	add_child(_pause)
	_pause.quitter_partie.connect(func() -> void:
		Net.leave()    # l'hôte enregistre en partant
		_back_to_menu(""))
	_build_menu()
	_load_settings()
	Net.started.connect(_on_started)
	Net.connection_failed.connect(_back_to_menu.bind("Connexion impossible. Vérifie l'adresse et que l'hôte a lancé la partie."))
	Net.server_closed.connect(_back_to_menu.bind("L'hôte a fermé la partie."))
	_handle_args()
	_refresh_menu()


func _setup_inputs() -> void:
	# Touches physiques : ZQSD sur un clavier AZERTY, WASD sur un QWERTY.
	var keys := {
		"avancer": [KEY_W], "reculer": [KEY_S], "gauche": [KEY_A], "droite": [KEY_D],
		"sauter": [KEY_SPACE], "courir": [KEY_SHIFT], "interagir": [KEY_E], "interagir2": [KEY_F], "accroupi": [KEY_CTRL], "echanger": [KEY_X],
		"inventaire": [KEY_TAB, KEY_I], "pousser": [KEY_G], "tirer": [KEY_H], "lancer": [KEY_R], "repousser": [KEY_V], "trotter": [KEY_C],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			InputMap.action_add_event(action, ev)


func _build_menu() -> void:
	_menu = ColorRect.new()
	_menu.theme = preload("res://scripts/interface.gd").theme()    # posé ici : un nœud ordinaire n'en transmet pas
	_menu.color = Color(0.07, 0.08, 0.08)
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 360
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	var title := Label.new()
	title.text = "WALKER Z"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 64)
	title.add_theme_font_override("font", preload("res://scripts/interface.gd").police(true))
	title.add_theme_color_override("font_color", Color(0.86, 0.72, 0.42))
	box.add_child(title)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Ton pseudo"
	_name_edit.max_length = 20
	box.add_child(_name_edit)

	_profile_button = Button.new()
	_profile_button.pressed.connect(_open_sheet)
	box.add_child(_profile_button)

	_host_button = Button.new()
	_host_button.pressed.connect(_on_host_pressed)
	box.add_child(_host_button)

	_new_button = Button.new()
	_new_button.pressed.connect(_on_new_pressed)
	box.add_child(_new_button)

	# Le mode test : seulement pour qui héberge, et seulement pour ce lancement.
	var triche := CheckBox.new()
	_triche_box = triche
	triche.text = "Mode test (console ² : objets, morts, vol, invincible…)"
	triche.button_pressed = Net.options.has("triche")
	triche.toggled.connect(func(oui: bool) -> void:
		if oui:
			Net.options["triche"] = ""
		else:
			Net.options.erase("triche"))
	box.add_child(triche)

	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "Adresse de l'hôte (ex. 192.168.1.20)"
	box.add_child(_ip_edit)

	var join_button := Button.new()
	join_button.text = "Rejoindre"
	join_button.pressed.connect(_on_join_pressed)
	box.add_child(join_button)

	var bas := HBoxContainer.new()
	bas.add_theme_constant_override("separation", 10)
	for paire: Array in [["Réglages", func() -> void: _pause.ouvrir(true)], ["Quitter", func() -> void: get_tree().quit()]]:
		var b := Button.new()
		b.text = paire[0]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(paire[1])
		bas.add_child(b)
	box.add_child(bas)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)
	_build_sheet()


# --- Création du personnage ---

## Qui on était avant : un métier, des qualités payées par des défauts, un animal.
## La fiche ne sert qu'à la création du personnage dans un monde ; ensuite, il reste ce qu'il est.
func _build_sheet() -> void:
	_sheet = ColorRect.new()
	_sheet.theme = preload("res://scripts/interface.gd").theme()
	(_sheet as ColorRect).color = Color(0.07, 0.08, 0.08)
	_menu.add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sheet.visible = false
	var center := CenterContainer.new()
	_sheet.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 1120
	box.add_theme_constant_override("separation", 8)
	center.add_child(box)
	var title := Label.new()
	title.text = "QUI ÉTAIS-TU, AVANT ?"
	title.add_theme_font_size_override("font_size", 28)
	box.add_child(title)

	_metier_pick = OptionButton.new()
	for id: String in Traits.METIERS:
		_metier_pick.add_item("%s — %s" % [Traits.METIERS[id]["nom"], Traits.METIERS[id]["desc"]])
		_metier_pick.set_item_metadata(_metier_pick.item_count - 1, id)
	_metier_pick.item_selected.connect(func(_i: int) -> void: _read_sheet())
	box.add_child(_metier_pick)
	_animal_pick = OptionButton.new()
	for id: String in Traits.ANIMAUX:
		var a: Dictionary = Traits.ANIMAUX[id]
		_animal_pick.add_item(a["nom"] + (" — " + a["desc"] if a.has("desc") else ""))
		_animal_pick.set_item_metadata(_animal_pick.item_count - 1, id)
	_animal_pick.item_selected.connect(func(_i: int) -> void: _read_sheet())
	box.add_child(_animal_pick)

	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 30)
	box.add_child(cols)
	var qualites := VBoxContainer.new()
	var defauts := VBoxContainer.new()
	for col: VBoxContainer in [qualites, defauts]:
		col.custom_minimum_size.x = 545
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(qualites)
	cols.add_child(defauts)
	var tq := Label.new()
	tq.text = "Qualités (coûtent des points)"
	qualites.add_child(tq)
	var td := Label.new()
	td.text = "Défauts (rendent des points, %d au plus)" % Traits.MAX_DEFAUTS
	defauts.add_child(td)
	for id: String in Traits.TRAITS:
		var t: Dictionary = Traits.TRAITS[id]
		var check := CheckBox.new()
		check.text = "%s (%+d) — %s" % [t["nom"], -int(t["cout"]), t["desc"]]
		check.add_theme_font_size_override("font_size", 14)
		check.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		check.add_theme_color_override("font_color", Color(0.72, 0.72, 0.7))
		check.add_theme_color_override("font_pressed_color", Color(1.0, 0.86, 0.55))
		check.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.9, 0.65))
		check.toggled.connect(func(_on: bool) -> void: _read_sheet())
		(qualites if int(t["cout"]) > 0 else defauts).add_child(check)
		_trait_boxes[id] = check

	_sheet_points = Label.new()
	box.add_child(_sheet_points)
	_sheet_ok = Button.new()
	_sheet_ok.text = "Valider"
	_sheet_ok.pressed.connect(_close_sheet)
	box.add_child(_sheet_ok)


func _open_sheet() -> void:
	for i in _metier_pick.item_count:
		if _metier_pick.get_item_metadata(i) == _profile["metier"]:
			_metier_pick.select(i)
	for i in _animal_pick.item_count:
		if _animal_pick.get_item_metadata(i) == _profile["animal"]:
			_animal_pick.select(i)
	for id: String in _trait_boxes:
		(_trait_boxes[id] as CheckBox).set_pressed_no_signal((_profile["traits"] as Array).has(id))
	_sheet.visible = true
	_read_sheet()


## Relit les cases cochées et dit si la fiche tient dans le budget.
func _read_sheet() -> void:
	var p := {"metier": _metier_pick.get_selected_metadata(), "animal": _animal_pick.get_selected_metadata(), "traits": []}
	for id: String in _trait_boxes:
		if (_trait_boxes[id] as CheckBox).button_pressed:
			p["traits"].append(id)
	var points := Traits.points(p)
	var trop := Traits.defauts(p) > Traits.MAX_DEFAUTS
	var allergie: bool = Traits.has(p, "sans_animal") and p["animal"] != "aucun"
	_sheet_points.text = "Points restants : %d" % points
	if trop:
		_sheet_points.text += "    Trop de défauts."
	if allergie:
		_sheet_points.text += "    Allergique : pas d'animal."
	_sheet_ok.disabled = points < 0 or trop or allergie
	if not _sheet_ok.disabled:
		_profile = p


func _close_sheet() -> void:
	_sheet.visible = false
	_save_settings()
	_refresh_menu()


func _profile_text() -> String:
	var noms: Array[String] = []
	for t: String in _profile["traits"]:
		noms.append(Traits.TRAITS[t]["nom"])
	var texte: String = "Personnage : %s" % Traits.METIERS[_profile["metier"]]["nom"]
	if not noms.is_empty():
		texte += " · " + ", ".join(noms)
	if _profile["animal"] != "aucun":
		texte += " · " + str(Traits.ANIMAUX.get(_profile["animal"], {}).get("nom", _profile["animal"]))    # son nom, pas son identifiant
	return texte


func _refresh_menu() -> void:
	_confirm_new = false
	_host_button.text = "Continuer la partie" if Net.has_save() else "Héberger une partie"
	_new_button.text = "Nouveau monde"
	_new_button.visible = Net.has_save()
	_profile_button.text = _profile_text()


func _on_host_pressed() -> void:
	_start_host(false)


## Un monde neuf efface l'ancien : on demande un second clic pour confirmer.
func _on_new_pressed() -> void:
	if not _confirm_new:
		_confirm_new = true
		_new_button.text = "Confirmer : effacer le monde actuel"
		return
	_start_host(true)


func _start_host(new_world: bool) -> void:
	_save_settings()
	Net.my_name = _name_edit.text
	Net.my_profile = _profile
	_status.text = Net.host(new_world)


func _on_join_pressed() -> void:
	_save_settings()
	Net.my_name = _name_edit.text
	Net.my_profile = _profile
	var ip := _ip_edit.text.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	var error := Net.join(ip)
	_status.text = error if error != "" else "Connexion à %s…" % ip


func _on_started() -> void:
	_menu.hide()
	_world = World.new()
	add_child(_world)


func _back_to_menu(message: String) -> void:
	_pause.fermer()
	if _world != null:
		_world.queue_free()
		_world = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.show()
	_refresh_menu()
	_status.text = message


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_FILE) == OK:
		_name_edit.text = cfg.get_value("joueur", "pseudo", "")
		_ip_edit.text = cfg.get_value("joueur", "adresse", "")
		_profile = Traits.sanitize(cfg.get_value("joueur", "profil", {}))


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS_FILE)    # ne pas effacer ce que d'autres y ont écrit
	cfg.set_value("joueur", "pseudo", _name_edit.text)
	cfg.set_value("joueur", "adresse", _ip_edit.text)
	cfg.set_value("joueur", "profil", _profile)
	cfg.save(SETTINGS_FILE)


func _handle_args() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	Net.options = args
	_triche_box.set_pressed_no_signal(args.has("triche"))
	Net.my_profile = _profile
	if args.has("profil"):
		var morceaux: PackedStringArray = str(args["profil"]).split(":")
		var p := {"metier": morceaux[0], "traits": [], "animal": morceaux[2] if morceaux.size() > 2 else "aucun"}
		if morceaux.size() > 1 and morceaux[1] != "":
			p["traits"] = Array(morceaux[1].split(","))
		Net.my_profile = Traits.sanitize(p)
	if args.has("name"):
		Net.my_name = args["name"]
	if args.has("save"):
		Net.save_file = args["save"]
	if args.has("port"):
		Net.port = int(args["port"])
	if args.has("test"):
		var test: Node = load("res://scripts/autotest.gd").new()
		test.scenario = args["test"]
		test.screenshot = args.get("screenshot", "")
		add_child(test)
	if args.has("host"):
		_status.text = Net.host(args.has("new"))
	elif args.has("join"):
		_status.text = Net.join(args["join"])
	if args.has("fiche"):
		_open_sheet()
	if args.has("reglages"):
		_pause.ouvrir(args["reglages"] != "pause")
	if args.has("cam"):
		_place_camera(str(args["cam"]), str(args.get("meteo", "")))
	if args.has("screenshot") and not args.has("test"):
		await get_tree().create_timer(float(args.get("delay", "2"))).timeout
		get_viewport().get_texture().get_image().save_png(args["screenshot"])
		get_tree().quit()


## Pour les captures (--cam) : pose le joueur à cet endroit et regarde par une caméra fixe.
func _place_camera(texte: String, meteo: String) -> void:
	var n := texte.split_floats(",")
	if n.size() < 6:
		return
	await Net.started
	await get_tree().create_timer(0.6).timeout
	if meteo != "" and Net.server != null:
		Net.server.meteo = meteo
	var joueur := get_tree().get_first_node_in_group("local_player") as Node3D
	var ancienne := get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	if ancienne != null:
		cam.fov = ancienne.fov
		cam.near = ancienne.near
		cam.far = ancienne.far
		cam.attributes = ancienne.attributes
		cam.environment = ancienne.environment
	add_child(cam)
	cam.look_at_from_position(Vector3(n[0], n[1], n[2]), Vector3(n[3], n[4], n[5]))
	if joueur != null:
		joueur.global_position = Vector3(n[0], 0.2, n[2])
		joueur.set("velocity", Vector3.ZERO)
	cam.make_current()
