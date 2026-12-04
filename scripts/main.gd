extends Node
## Point d'entrée : touches, menu principal, lancement et arrêt d'une partie.
##
## Options de lancement (après "--"), utiles pour les tests :
##   --host                héberger tout de suite
##   --new                 avec --host : repartir d'un monde neuf
##   --join=ADRESSE        rejoindre tout de suite
##   --name=PSEUDO         pseudo à utiliser
##   --tenue=a,b,c,d,e,f   tenue à utiliser : veste, pantalon, sac, coiffe, bonnet, silhouette (numéros)
##   --save=CHEMIN         fichier de sauvegarde de l'hôte
##   --jour=N              faire démarrer le monde au jour N (pour voir arriver claqueurs et casqués)
##   --robot=DOSSIER       un programme pilote le joueur par fichiers (voir tests/robots/LISEZMOI.md)
##   --port=NUMERO         port réseau (pour tester sans gêner une partie déjà ouverte)
##   --test=SCENARIO       lance un scénario de scripts/autotest.gd, puis quitte
##   --screenshot=CHEMIN   enregistre une capture d'écran, puis quitte
##   --delay=SECONDES      attente avant la capture (2 par défaut)

const World := preload("res://scripts/world.gd")
const Reglages := preload("res://scripts/reglages.gd")
const Tenue := preload("res://scripts/tenue.gd")
const Personnage := preload("res://scripts/vitrine/personnage.gd")
const SETTINGS_FILE := "user://reglages.cfg"

var _world: Node3D
var _menu: Control
var _name_edit: LineEdit
var _ip_edit: LineEdit
var _host_button: Button
var _new_button: Button
var _status: Label
var _confirm_new := false
var _reglages: CanvasLayer

# Personnalisation : la tenue choisie, ses boutons, et l'aperçu du personnage.
var _tenue := {}
var _cases := {}            # clé du réglage -> boutons de couleur
var _choix := {}            # clé du réglage -> étiquette du choix (coiffe, silhouette)
var _lignes := {}           # clé du réglage -> ligne du menu
var _apercu: SubViewport
var _apercu_cam: Camera3D
var _apercu_perso: Node3D
var _apercu_angle := 0.5


func _ready() -> void:
	_setup_inputs()
	_reglages = Reglages.new()
	add_child(_reglages)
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
		"sauter": [KEY_SPACE], "courir": [KEY_SHIFT], "interagir": [KEY_E],
		"accroupir": [KEY_C, KEY_CTRL], "action2": [KEY_F], "dormir": [KEY_B], "vent": [KEY_V],
		"inventaire": [KEY_TAB, KEY_I],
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
	_menu.color = Color(0.07, 0.08, 0.08)
	add_child(_menu)
	_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	_menu.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var colonnes := HBoxContainer.new()
	colonnes.add_theme_constant_override("separation", 48)
	center.add_child(colonnes)

	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 360
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10)
	colonnes.add_child(box)
	_build_tenue(colonnes)

	var title := Label.new()
	title.text = "WALKER Z"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	box.add_child(title)

	_name_edit = LineEdit.new()
	_name_edit.placeholder_text = "Ton pseudo"
	_name_edit.max_length = 20
	box.add_child(_name_edit)

	_host_button = Button.new()
	_host_button.pressed.connect(_on_host_pressed)
	box.add_child(_host_button)

	_new_button = Button.new()
	_new_button.pressed.connect(_on_new_pressed)
	box.add_child(_new_button)

	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "Adresse de l'hôte (ex. 192.168.1.20)"
	box.add_child(_ip_edit)

	var join_button := Button.new()
	join_button.text = "Rejoindre"
	join_button.pressed.connect(_on_join_pressed)
	box.add_child(join_button)

	var settings_button := Button.new()
	settings_button.text = "Paramètres"
	settings_button.pressed.connect(_reglages.ouvrir)
	box.add_child(settings_button)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)


# --- Personnalisation du personnage ---

func _build_tenue(parent: Control) -> void:
	_tenue = Tenue.au_hasard(randi())
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	parent.add_child(box)

	var titre := Label.new()
	titre.text = "Ton personnage"
	titre.add_theme_font_size_override("font_size", 20)
	box.add_child(titre)

	var cadre := SubViewportContainer.new()
	cadre.custom_minimum_size = Vector2(300, 330)
	cadre.stretch = true
	box.add_child(cadre)
	_apercu = SubViewport.new()
	_apercu.own_world_3d = true
	_apercu.msaa_3d = Viewport.MSAA_4X
	cadre.add_child(_apercu)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.1, 0.11, 0.115)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.75, 0.85)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	_apercu.add_child(we)
	var soleil := DirectionalLight3D.new()
	soleil.rotation_degrees = Vector3(-40, 30, 0)
	soleil.light_energy = 0.9
	_apercu.add_child(soleil)
	_apercu_cam = Camera3D.new()
	_apercu_cam.fov = 30
	_apercu.add_child(_apercu_cam)

	for reglage: Array in Tenue.REGLAGES:
		var cle: String = reglage[0]
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 4)
		box.add_child(ligne)
		_lignes[cle] = ligne
		var nom := Label.new()
		nom.text = reglage[1]
		nom.custom_minimum_size.x = 86
		ligne.add_child(nom)
		if cle == "coiffe" or cle == "corps":
			# Un choix parmi une liste : précédent, nom, suivant.
			var moins := Button.new()
			moins.text = "<"
			moins.pressed.connect(_regler_tenue.bind(cle, -1, true))
			ligne.add_child(moins)
			var valeur := Label.new()
			valeur.custom_minimum_size.x = 96
			valeur.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			ligne.add_child(valeur)
			_choix[cle] = valeur
			var plus := Button.new()
			plus.text = ">"
			plus.pressed.connect(_regler_tenue.bind(cle, 1, true))
			ligne.add_child(plus)
		else:
			# Une couleur parmi la palette.
			_cases[cle] = []
			for k in Tenue.TEINTES.size():
				var b := Button.new()
				b.custom_minimum_size = Vector2(17, 22)
				b.focus_mode = Control.FOCUS_NONE
				b.pressed.connect(_regler_tenue.bind(cle, k, false))
				ligne.add_child(b)
				_cases[cle].append(b)

	var note := Label.new()
	note.text = "C'est ainsi que les autres te verront."
	note.add_theme_font_size_override("font_size", 12)
	note.modulate = Color(1, 1, 1, 0.55)
	box.add_child(note)


## Change un réglage de la tenue : une case de couleur, ou un pas dans une liste.
func _regler_tenue(cle: String, valeur: int, pas: bool) -> void:
	if pas:
		var n := 0
		for reglage: Array in Tenue.REGLAGES:
			if reglage[0] == cle:
				n = reglage[2]
		valeur = posmod(int(_tenue[cle]) + valeur, n)
	_tenue[cle] = valeur
	_montrer_tenue()


## Met à jour les boutons et reconstruit le personnage de l'aperçu.
func _montrer_tenue() -> void:
	for cle: String in _cases:
		for k in _cases[cle].size():
			var b: Button = _cases[cle][k]
			var choisi: bool = int(_tenue[cle]) == k
			var style := StyleBoxFlat.new()
			var c: Color = Tenue.TEINTES[k]
			style.bg_color = Color(c.r * 1.6, c.g * 1.6, c.b * 1.6)   # éclairée, comme sur le personnage
			style.set_border_width_all(2 if choisi else 0)
			style.border_color = Color(0.92, 0.9, 0.85)
			style.set_corner_radius_all(2)
			for etat: String in ["normal", "hover", "pressed"]:
				b.add_theme_stylebox_override(etat, style)
	_choix["coiffe"].text = Tenue.NOMS_COIFFES[int(_tenue["coiffe"])]
	_choix["corps"].text = "%d / %d" % [int(_tenue["corps"]) + 1, Tenue.SILHOUETTES]
	# La couleur du bonnet ne sert que si l'on en porte un.
	_lignes["bonnet"].modulate = Color(1, 1, 1, 1.0 if _tenue["coiffe"] == 1 else 0.3)
	if _apercu_perso != null:
		_apercu_perso.queue_free()
	_apercu_perso = Personnage.new()
	_apercu_perso.type = "survivant"
	_apercu_perso.graine = int(_tenue["corps"])
	_apercu_perso.tenue = _tenue.duplicate()
	_apercu.add_child(_apercu_perso)
	_apercu_perso.placer(Vector3.ZERO, PI)


## La caméra de l'aperçu tourne lentement autour du personnage.
func _process(delta: float) -> void:
	if _apercu_cam == null or not _menu.visible:
		return
	_apercu_angle += delta * 0.45
	_apercu_cam.position = Vector3(sin(_apercu_angle) * 3.7, 1.15, cos(_apercu_angle) * 3.7)
	_apercu_cam.look_at(Vector3(0, 0.93, 0))


## L'aperçu ne coûte rien pendant la partie : on l'arrête et on libère son personnage.
func _apercu_actif(actif: bool) -> void:
	_apercu.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE if actif else SubViewport.UPDATE_DISABLED
	if actif:
		_montrer_tenue()
	elif _apercu_perso != null:
		_apercu_perso.queue_free()
		_apercu_perso = null


func _refresh_menu() -> void:
	_confirm_new = false
	_host_button.text = "Continuer la partie" if Net.has_save() else "Héberger une partie"
	_new_button.text = "Nouveau monde"
	_new_button.visible = Net.has_save()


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
	Net.my_tenue = _tenue.duplicate()
	_status.text = Net.host(new_world)


func _on_join_pressed() -> void:
	_save_settings()
	Net.my_name = _name_edit.text
	Net.my_tenue = _tenue.duplicate()
	var ip := _ip_edit.text.strip_edges()
	if ip == "":
		ip = "127.0.0.1"
	var error := Net.join(ip)
	_status.text = error if error != "" else "Connexion à %s…" % ip


func _on_started() -> void:
	_menu.hide()
	_apercu_actif(false)
	_world = World.new()
	add_child(_world)


func _back_to_menu(message: String) -> void:
	if _world != null:
		_world.queue_free()
		_world = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu.show()
	_apercu_actif(true)
	_refresh_menu()
	_status.text = message


func _load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_FILE) == OK:
		_name_edit.text = cfg.get_value("joueur", "pseudo", "")
		_ip_edit.text = cfg.get_value("joueur", "adresse", "")
		_tenue = Tenue.nettoyer(cfg.get_value("joueur", "tenue", {}), randi())
	_montrer_tenue()


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("joueur", "pseudo", _name_edit.text)
	cfg.set_value("joueur", "adresse", _ip_edit.text)
	cfg.set_value("joueur", "tenue", _tenue)
	cfg.save(SETTINGS_FILE)


func _handle_args() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if args.has("name"):
		Net.my_name = args["name"]
	if args.has("tenue"):
		var nums: PackedStringArray = String(args["tenue"]).split(",")
		var voulue := {}
		for k in mini(nums.size(), Tenue.REGLAGES.size()):
			voulue[Tenue.REGLAGES[k][0]] = int(nums[k])
		_tenue = Tenue.nettoyer(voulue, 0)
		Net.my_tenue = _tenue.duplicate()
		_montrer_tenue()
	if args.has("save"):
		Net.save_file = args["save"]
	if args.has("jour"):
		Net.start_day = float(args["jour"])
	if args.has("port"):
		Net.port = int(args["port"])
	if args.has("robot"):
		# Un programme joue à la place du joueur (voir scripts/robot.gd et tests/robots/).
		Net.robot = true
		var robot: Node = load("res://scripts/robot.gd").new()
		robot.dossier = args["robot"]
		add_child(robot)
	if args.has("test"):
		var test: Node = load("res://scripts/autotest.gd").new()
		test.scenario = args["test"]
		test.screenshot = args.get("screenshot", "")
		add_child(test)
	if args.has("host"):
		_status.text = Net.host(args.has("new"))
	elif args.has("join"):
		_status.text = Net.join(args["join"])
	if args.has("screenshot") and not args.has("test"):
		await get_tree().create_timer(float(args.get("delay", "2"))).timeout
		get_viewport().get_texture().get_image().save_png(args["screenshot"])
		get_tree().quit()
