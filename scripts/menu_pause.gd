extends CanvasLayer
## Le menu d'Échap : reprendre, régler, quitter. Seul dans sa partie, le temps s'arrête ;
## à plusieurs, la partie continue derrière. Sert aussi de page de réglages au menu d'accueil.

signal quitter_partie

const Interface := preload("res://scripts/interface.gd")
const Reglages := preload("res://scripts/reglages.gd")

var _fond: ColorRect
var _accueil: Control          # les quatre boutons
var _page: Control             # les réglages
var _note: Label
var _attend := ""              # action dont on attend la nouvelle touche
var _boutons_touches: Dictionary = {}
var _souris_avant := Input.MOUSE_MODE_VISIBLE
var _depuis_menu := false      # ouvert depuis le menu d'accueil : on n'y montre que les réglages


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_fond = ColorRect.new()
	_fond.color = Color(0.02, 0.022, 0.025, 0.72)
	_fond.theme = Interface.theme()
	_fond.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fond)
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_construire_accueil()
	_construire_page()
	visible = false
	Net.players_changed.connect(_tenir_pause)


func est_ouvert() -> bool:
	return visible


func ouvrir(reglages_seuls := false) -> void:
	if visible:
		return
	_depuis_menu = reglages_seuls
	_souris_avant = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	visible = true
	Reglages.menu_ouvert = true
	_montrer(reglages_seuls)
	_tenir_pause()


func fermer() -> void:
	if not visible:
		return
	_attend = ""
	visible = false
	Reglages.menu_ouvert = false
	Reglages.enregistrer()
	Input.mouse_mode = _souris_avant
	_tenir_pause()


## Seul chez soi, le jeu s'arrête pour de bon ; dès qu'un ami est là, il continue.
func _tenir_pause() -> void:
	get_tree().paused = visible and not _depuis_menu and Net.server != null and Net.players.size() <= 1
	_note.text = "" if get_tree().paused or _depuis_menu else "La partie continue."


func _montrer(page: bool) -> void:
	_accueil.visible = not page
	_page.visible = page


func _input(event: InputEvent) -> void:
	if not visible:
		return
	var key := event as InputEventKey
	if key == null:
		return
	if _attend != "":
		if key.pressed and not key.echo:
			if key.physical_keycode != KEY_ESCAPE:
				Reglages.changer_touche(_attend, int(key.physical_keycode))
			_attend = ""
			_relire_touches()
		get_viewport().set_input_as_handled()
		return
	if key.is_action_pressed("ui_cancel"):
		if _page.visible and not _depuis_menu:
			_montrer(false)
		else:
			fermer()
		get_viewport().set_input_as_handled()
	elif key.is_action("inventaire"):
		get_viewport().set_input_as_handled()    # le sac ne s'ouvre pas derrière


func _unhandled_input(event: InputEvent) -> void:
	# Personne n'a voulu d'Échap (ni la console, ni le sac) : c'est pour nous.
	if not visible and event.is_action_pressed("ui_cancel") and Net.world != null:
		ouvrir()
		get_viewport().set_input_as_handled()


# --- Construction ---

func _panneau(large: float) -> VBoxContainer:
	var centre := CenterContainer.new()
	_fond.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := PanelContainer.new()
	centre.add_child(cadre)
	var boite := VBoxContainer.new()
	boite.custom_minimum_size.x = large
	boite.add_theme_constant_override("separation", 10)
	cadre.add_child(boite)
	return boite


func _titre(texte: String, taille: int) -> Label:
	var l := Label.new()
	l.text = texte
	l.add_theme_font_override("font", Interface.police(true))
	l.add_theme_font_size_override("font_size", taille)
	l.add_theme_color_override("font_color", Interface.C_ACCENT)
	return l


func _bouton(texte: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = texte
	b.pressed.connect(action)
	return b


func _construire_accueil() -> void:
	var boite := _panneau(320.0)
	_accueil = boite.get_parent().get_parent()
	boite.add_child(_titre("PAUSE", 30))
	boite.add_child(_bouton("Reprendre", fermer))
	boite.add_child(_bouton("Réglages", _montrer.bind(true)))
	boite.add_child(_bouton("Quitter la partie", func() -> void:
		_souris_avant = Input.MOUSE_MODE_VISIBLE
		fermer()
		quitter_partie.emit()))
	boite.add_child(_bouton("Quitter le jeu", func() -> void:
		fermer()
		Net.leave()    # l'hôte enregistre
		get_tree().quit()))
	_note = Label.new()
	_note.add_theme_color_override("font_color", Interface.C_SOURD)
	_note.add_theme_font_size_override("font_size", 14)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	boite.add_child(_note)


func _construire_page() -> void:
	var boite := _panneau(860.0)
	_page = boite.get_parent().get_parent()
	boite.add_child(_titre("RÉGLAGES", 26))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 40)
	boite.add_child(cols)
	var g := VBoxContainer.new()
	var d := VBoxContainer.new()
	for c: VBoxContainer in [g, d]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.add_theme_constant_override("separation", 7)
		cols.add_child(c)
	g.add_child(_titre("Souris et vue", 17))
	_curseur(g, "Sensibilité", "souris", 0.1, 4.0, 0.05)
	_case(g, "Inverser haut et bas", "souris_inversee")
	_curseur(g, "Champ de vision", "champ", 60.0, 100.0, 1.0)
	_case(g, "La vue balance en marchant", "balancement")
	g.add_child(_titre("Son", 17))
	_curseur(g, "Tout", "son", 0.0, 1.0, 0.02)
	_curseur(g, "Bruits", "son_effets", 0.0, 1.0, 0.02)
	_curseur(g, "Ambiance", "son_ambiance", 0.0, 1.0, 0.02)
	g.add_child(_titre("Écran", 17))
	_case(g, "Plein écran", "plein_ecran")
	_case(g, "Synchroniser avec l'écran", "synchro")
	d.add_child(_titre("Touches", 17))
	for a: String in Reglages.ACTIONS:
		var ligne := HBoxContainer.new()
		var l := Label.new()
		l.text = Reglages.ACTIONS[a]
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.add_theme_font_size_override("font_size", 15)
		ligne.add_child(l)
		var b := Button.new()
		b.custom_minimum_size = Vector2(130, 0)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", 14)
		for etat: String in ["normal", "hover", "pressed"]:
			var st: StyleBoxFlat = Interface.theme().get_stylebox(etat, "Button").duplicate()
			st.content_margin_top = 2.0
			st.content_margin_bottom = 2.0
			b.add_theme_stylebox_override(etat, st)
		b.pressed.connect(func() -> void:
			_attend = a
			_relire_touches())
		ligne.add_child(b)
		_boutons_touches[a] = b
		d.add_child(ligne)
	d.add_child(_bouton("Touches d'origine", func() -> void:
		Reglages.touches_d_origine()
		_relire_touches()))
	boite.add_child(_bouton("Retour", func() -> void:
		if _depuis_menu:
			fermer()
		else:
			Reglages.enregistrer()
			_montrer(false)))
	_relire_touches()


func _relire_touches() -> void:
	for a: String in _boutons_touches:
		(_boutons_touches[a] as Button).text = "Appuie…" if a == _attend else Reglages.nom_touche(a)


func _curseur(dans: Control, nom: String, quoi: String, mini: float, maxi: float, pas: float) -> void:
	var ligne := HBoxContainer.new()
	var l := Label.new()
	l.text = nom
	l.custom_minimum_size.x = 140
	l.add_theme_font_size_override("font_size", 15)
	ligne.add_child(l)
	var c := HSlider.new()
	c.min_value = mini
	c.max_value = maxi
	c.step = pas
	c.value = Reglages.lire(quoi)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.value_changed.connect(func(v: float) -> void: _regler(quoi, v))
	ligne.add_child(c)
	dans.add_child(ligne)


func _case(dans: Control, nom: String, quoi: String) -> void:
	var c := CheckBox.new()
	c.text = nom
	c.add_theme_font_size_override("font_size", 15)
	c.button_pressed = Reglages.lire(quoi)
	c.toggled.connect(func(oui: bool) -> void: _regler(quoi, oui))
	dans.add_child(c)


func _regler(quoi: String, v: Variant) -> void:
	Reglages.valeurs[quoi] = v
	Reglages.appliquer()
