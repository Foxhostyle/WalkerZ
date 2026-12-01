extends Node
## Point d'entrée : touches, menu principal, lancement et arrêt d'une partie.
##
## Options de lancement (après "--"), utiles pour les tests :
##   --host                héberger tout de suite
##   --new                 avec --host : repartir d'un monde neuf
##   --join=ADRESSE        rejoindre tout de suite
##   --name=PSEUDO         pseudo à utiliser
##   --save=CHEMIN         fichier de sauvegarde de l'hôte
##   --jour=N              faire démarrer le monde au jour N (pour voir arriver claqueurs et casqués)
##   --port=NUMERO         port réseau (pour tester sans gêner une partie déjà ouverte)
##   --test=SCENARIO       lance un scénario de scripts/autotest.gd, puis quitte
##   --screenshot=CHEMIN   enregistre une capture d'écran, puis quitte
##   --delay=SECONDES      attente avant la capture (2 par défaut)

const World := preload("res://scripts/world.gd")
const Reglages := preload("res://scripts/reglages.gd")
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
		"accroupir": [KEY_C, KEY_CTRL], "action2": [KEY_F],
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

	var box := VBoxContainer.new()
	box.custom_minimum_size.x = 360
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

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
	_status.text = Net.host(new_world)


func _on_join_pressed() -> void:
	_save_settings()
	Net.my_name = _name_edit.text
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


func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("joueur", "pseudo", _name_edit.text)
	cfg.set_value("joueur", "adresse", _ip_edit.text)
	cfg.save(SETTINGS_FILE)


func _handle_args() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	if args.has("name"):
		Net.my_name = args["name"]
	if args.has("save"):
		Net.save_file = args["save"]
	if args.has("jour"):
		Net.start_day = float(args["jour"])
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
	if args.has("screenshot") and not args.has("test"):
		await get_tree().create_timer(float(args.get("delay", "2"))).timeout
		get_viewport().get_texture().get_image().save_png(args["screenshot"])
		get_tree().quit()
