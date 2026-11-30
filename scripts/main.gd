extends Node
## Point d'entrée : touches, menu principal, lancement et arrêt d'une partie.
##
## Lancement rapide en ligne de commande (après "--") :
##   --host                héberger tout de suite
##   --join=ADRESSE        rejoindre tout de suite
##   --name=PSEUDO         pseudo à utiliser
##   --save=CHEMIN         fichier de sauvegarde de l'hôte
##   --test-pickup         test automatique du ramassage, puis quitte
##   --screenshot=CHEMIN   enregistre une capture d'écran après 1,5 s, puis quitte

const World := preload("res://scripts/world.gd")
const SETTINGS_FILE := "user://reglages.cfg"

var _world: Node3D
var _menu: Control
var _name_edit: LineEdit
var _ip_edit: LineEdit
var _status: Label


func _ready() -> void:
	_setup_inputs()
	_build_menu()
	_load_settings()
	Net.started.connect(_on_started)
	Net.connection_failed.connect(_back_to_menu.bind("Connexion impossible. Vérifie l'adresse et que l'hôte a lancé la partie."))
	Net.server_closed.connect(_back_to_menu.bind("L'hôte a fermé la partie."))
	_handle_args()


func _setup_inputs() -> void:
	# Touches physiques : ZQSD sur un clavier AZERTY, WASD sur un QWERTY.
	var keys := {
		"avancer": KEY_W, "reculer": KEY_S, "gauche": KEY_A, "droite": KEY_D,
		"sauter": KEY_SPACE, "courir": KEY_SHIFT, "interagir": KEY_E,
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = keys[action]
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

	var host_button := Button.new()
	host_button.text = "Héberger une partie"
	host_button.pressed.connect(_on_host_pressed)
	box.add_child(host_button)

	_ip_edit = LineEdit.new()
	_ip_edit.placeholder_text = "Adresse de l'hôte (ex. 192.168.1.20)"
	box.add_child(_ip_edit)

	var join_button := Button.new()
	join_button.text = "Rejoindre"
	join_button.pressed.connect(_on_join_pressed)
	box.add_child(join_button)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_status)


func _on_host_pressed() -> void:
	_save_settings()
	Net.my_name = _name_edit.text
	_status.text = Net.host()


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
	if args.has("test-pickup"):
		add_child(load("res://scripts/autotest.gd").new())
	if args.has("host"):
		_status.text = Net.host()
	elif args.has("join"):
		_status.text = Net.join(args["join"])
	if args.has("screenshot"):
		await get_tree().create_timer(1.5).timeout
		get_viewport().get_texture().get_image().save_png(args["screenshot"])
		get_tree().quit()
