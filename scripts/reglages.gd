extends CanvasLayer
## Le menu des paramètres : qualité d'image, distance de vue, affichage, résolution,
## compteur d'images par seconde. Il existe dès le menu principal et s'ouvre en jeu avec Échap.
## Les choix sont gardés dans user://image.cfg ; l'habillage du jeu (decor.gd) les relit
## quand le signal "change" part.

signal change

const FICHIER := "user://image.cfg"
const QUALITES := ["Automatique (vise 60 images/s)", "Basse", "Moyenne", "Haute"]
const DISTANCES := [[100, "Courte (100 m)"], [200, "Moyenne (200 m)"], [400, "Longue (400 m)"], [1000, "Très longue (1 km)"], [2500, "Maximale"]]
const HAUTEURS := [0, 2160, 1440, 1080, 900, 720]   # 0 : la taille de l'écran

var qualite := 0
var distance := 2500
var plein_ecran := true
var hauteur := 0
var compteur := false
## Part de la résolution de l'écran réellement calculée pour la 3D (1 = tout).
var echelle := 1.0
## Mise à l'échelle : la 3D est calculée plus petite puis reconstruite (FSR). Voir ECHELLES.
var mise_echelle := 0
## [nom affiché, mode (0 : aucun, 1 : FSR 1, 2 : FSR 2), part de l'image calculée]
const ECHELLES := [
	["Aucune", 0, 1.0],
	["FSR 2 — qualité (image calculée à 67 %)", 2, 0.67],
	["FSR 2 — équilibré (59 %)", 2, 0.59],
	["FSR 2 — performance (50 %)", 2, 0.5],
	["FSR 2 — sans réduction (anticrénelage seul)", 2, 1.0],
	["FSR 1 — qualité (77 %)", 1, 0.77],
	["FSR 1 — performance (59 %)", 1, 0.59],
]

var _fond: ColorRect
var _fond_sons: ColorRect   # la fenêtre des sons
var _fps: Label
var _pire := 0.0
var _pire_affiche := 0.0
var _chrono_pire := 0.0
var _choix_qualite: OptionButton
var _choix_distance: OptionButton
var _choix_mode: OptionButton
var _choix_resolution: OptionButton
var _choix_echelle: OptionButton
var _case_fps: CheckBox
var _hauteurs: Array[int] = []
var _mode_voulu := false     # vrai si le joueur a choisi lui-même plein écran ou fenêtre
var _chrono := 0.0
var _sans_ecran := false


func _ready() -> void:
	layer = 20
	add_to_group("reglages")
	_sans_ecran = DisplayServer.get_name() == "headless"
	_lire()
	_construire()
	_appliquer_affichage()
	# Pour les captures : --parametres ouvre le menu d'emblée, compteur affiché.
	if OS.get_cmdline_user_args().has("--parametres"):
		compteur = true
		_fps.visible = true
		_case_fps.set_pressed_no_signal(true)
		_fond.visible = not OS.get_cmdline_user_args().has("--sons")
		_fond_sons.visible = not _fond.visible


func _lire() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FICHIER)
	qualite = clampi(cfg.get_value("image", "qualite", 0), 0, 3)
	distance = cfg.get_value("image", "distance", 2500)
	compteur = cfg.get_value("image", "compteur", false)
	hauteur = cfg.get_value("image", "hauteur", 0)
	mise_echelle = clampi(cfg.get_value("image", "mise_echelle", 0), 0, ECHELLES.size() - 1)
	_mode_voulu = cfg.has_section_key("image", "plein_ecran")
	plein_ecran = cfg.get_value("image", "plein_ecran", true)


## Enregistre sans effacer ce que d'autres ont écrit dans le même fichier (la lumière, par exemple).
func _ecrire() -> void:
	var cfg := ConfigFile.new()
	cfg.load(FICHIER)
	cfg.set_value("image", "qualite", qualite)
	cfg.set_value("image", "distance", distance)
	cfg.set_value("image", "compteur", compteur)
	cfg.set_value("image", "hauteur", hauteur)
	cfg.set_value("image", "mise_echelle", mise_echelle)
	if _mode_voulu:
		cfg.set_value("image", "plein_ecran", plein_ecran)
	cfg.save(FICHIER)


func _construire() -> void:
	_fps = Label.new()
	_fps.position = Vector2(14, 10)
	_fps.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps.add_theme_constant_override("outline_size", 6)
	_fps.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fps)

	_fond = ColorRect.new()
	_fond.color = Color(0, 0, 0, 0.6)
	_fond.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fond)
	_fond.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	_fond.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := PanelContainer.new()
	centre.add_child(cadre)
	var marge := MarginContainer.new()
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 22)
	cadre.add_child(marge)
	var boite := VBoxContainer.new()
	boite.custom_minimum_size.x = 430
	boite.add_theme_constant_override("separation", 10)
	marge.add_child(boite)

	var titre := Label.new()
	titre.text = "PARAMÈTRES"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.add_theme_font_size_override("font_size", 26)
	boite.add_child(titre)

	_choix_qualite = _liste(boite, "Qualité graphique")
	for nom: String in QUALITES:
		_choix_qualite.add_item(nom)
	_choix_distance = _liste(boite, "Distance de vue")
	for d: Array in DISTANCES:
		_choix_distance.add_item(d[1])
	_choix_mode = _liste(boite, "Affichage")
	_choix_mode.add_item("Plein écran")
	_choix_mode.add_item("Fenêtre")
	_choix_resolution = _liste(boite, "Résolution")
	var ecran := DisplayServer.screen_get_size() if not _sans_ecran else Vector2i(1920, 1080)
	for h: int in HAUTEURS:
		if h == 0:
			_hauteurs.append(0)
			_choix_resolution.add_item("Celle de l'écran (%d x %d)" % [ecran.x, ecran.y])
		elif h <= ecran.y:
			_hauteurs.append(h)
			_choix_resolution.add_item("%d x %d" % [roundi(h * float(ecran.x) / float(ecran.y) / 2.0) * 2, h])
	_choix_echelle = _liste(boite, "Mise à l'échelle")
	for e: Array in ECHELLES:
		_choix_echelle.add_item(e[0])
	_case_fps = CheckBox.new()
	_case_fps.text = "Afficher le nombre d'images par seconde"
	boite.add_child(_case_fps)

	var aide := Label.new()
	aide.text = "Une résolution plus basse et une distance plus courte font gagner des images par seconde. La mise à l'échelle (FSR) calcule l'image plus petite puis la reconstruit : plus d'images par seconde, pour une image un peu moins nette. Le FSR 2 est le plus beau ; le FSR 1 est plus léger."
	aide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	aide.modulate.a = 0.65
	aide.add_theme_font_size_override("font_size", 13)
	boite.add_child(aide)
	var sons := Button.new()
	sons.text = "Sons : choisir et régler chaque son…"
	sons.pressed.connect(func() -> void:
		_fond.visible = false
		_fond_sons.visible = true)
	boite.add_child(sons)
	var fermer := Button.new()
	fermer.text = "Fermer"
	fermer.pressed.connect(fermer_menu)
	boite.add_child(fermer)
	_construire_sons()

	_montrer_choix()
	_choix_qualite.item_selected.connect(func(i: int) -> void:
		qualite = i
		_valider())
	_choix_distance.item_selected.connect(func(i: int) -> void:
		distance = DISTANCES[i][0]
		_valider())
	_choix_mode.item_selected.connect(func(i: int) -> void:
		plein_ecran = i == 0
		_mode_voulu = true
		_valider())
	_choix_resolution.item_selected.connect(func(i: int) -> void:
		hauteur = _hauteurs[i]
		_valider())
	_choix_echelle.item_selected.connect(func(i: int) -> void:
		mise_echelle = i
		_valider())
	_case_fps.toggled.connect(func(coche: bool) -> void:
		compteur = coche
		_valider())
	_fond.visible = false


## La fenêtre des sons : pour chaque son du jeu, la variante, le volume, et un bouton pour
## l'écouter. Tout s'applique tout de suite : on choisit, on ferme, on entend en jeu.
func _construire_sons() -> void:
	_fond_sons = ColorRect.new()
	_fond_sons.color = Color(0, 0, 0, 0.6)
	_fond_sons.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_fond_sons)
	_fond_sons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var centre := CenterContainer.new()
	_fond_sons.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cadre := PanelContainer.new()
	centre.add_child(cadre)
	var marge := MarginContainer.new()
	for cote in ["left", "right", "top", "bottom"]:
		marge.add_theme_constant_override("margin_" + cote, 18)
	cadre.add_child(marge)
	var boite := VBoxContainer.new()
	boite.add_theme_constant_override("separation", 8)
	marge.add_child(boite)
	var titre := Label.new()
	titre.text = "SONS"
	titre.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	titre.add_theme_font_size_override("font_size", 24)
	boite.add_child(titre)

	var ligne_generale := HBoxContainer.new()
	boite.add_child(ligne_generale)
	var lg := Label.new()
	lg.text = "Volume général"
	lg.custom_minimum_size.x = 250
	ligne_generale.add_child(lg)
	var general := _curseur(Sons.general)
	general.custom_minimum_size.x = 420
	general.value_changed.connect(func(v: float) -> void: Sons.regler_general(v))
	ligne_generale.add_child(general)

	var defilement := ScrollContainer.new()
	defilement.custom_minimum_size = Vector2(860, 430)
	defilement.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	boite.add_child(defilement)
	var lignes := VBoxContainer.new()
	lignes.add_theme_constant_override("separation", 4)
	lignes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	defilement.add_child(lignes)
	for e: Array in Sons.EVENEMENTS:
		var ev: String = e[0]
		var ligne := HBoxContainer.new()
		ligne.add_theme_constant_override("separation", 8)
		lignes.add_child(ligne)
		var nom := Label.new()
		nom.text = e[1]
		nom.custom_minimum_size.x = 250
		ligne.add_child(nom)
		var choix := OptionButton.new()
		choix.custom_minimum_size.x = 210
		var noms: Array = Sons.variantes(ev)
		for v: String in noms:
			choix.add_item(_nom_variante(v))
		choix.selected = maxi(noms.find(Sons.choix(ev)), 0)
		choix.item_selected.connect(func(i: int) -> void:
			Sons.choisir(ev, noms[i])
			Sons.ecouter(ev))
		ligne.add_child(choix)
		var vol := _curseur(Sons.volume(ev))
		vol.custom_minimum_size.x = 200
		vol.value_changed.connect(func(v: float) -> void: Sons.regler_volume(ev, v))
		ligne.add_child(vol)
		var ecouter := Button.new()
		ecouter.text = "Écouter"
		ecouter.pressed.connect(func() -> void: Sons.ecouter(ev))
		ligne.add_child(ecouter)

	var aide := Label.new()
	aide.text = "Choisir une variante la fait entendre. Les réglages s'appliquent tout de suite en jeu et sont gardés."
	aide.modulate.a = 0.65
	aide.add_theme_font_size_override("font_size", 13)
	boite.add_child(aide)
	var bas := HBoxContainer.new()
	bas.alignment = BoxContainer.ALIGNMENT_CENTER
	bas.add_theme_constant_override("separation", 12)
	boite.add_child(bas)
	var retour := Button.new()
	retour.text = "Retour aux paramètres"
	retour.pressed.connect(func() -> void:
		_fond_sons.visible = false
		_fond.visible = true)
	bas.add_child(retour)
	var fermer := Button.new()
	fermer.text = "Fermer et jouer"
	fermer.pressed.connect(fermer_menu)
	bas.add_child(fermer)
	_fond_sons.visible = false


func _curseur(valeur: float) -> HSlider:
	var c := HSlider.new()
	c.min_value = 0.0
	c.max_value = 1.5
	c.step = 0.05
	c.value = valeur
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return c


func _nom_variante(v: String) -> String:
	if v == "synthese":
		return "Fabriqué par le code"
	if v == "aucun":
		return "Aucun son"
	return v.replace("_", " ").capitalize()


func _liste(boite: VBoxContainer, nom: String) -> OptionButton:
	var ligne := HBoxContainer.new()
	boite.add_child(ligne)
	var l := Label.new()
	l.text = nom
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ligne.add_child(l)
	var choix := OptionButton.new()
	choix.custom_minimum_size.x = 250
	ligne.add_child(choix)
	return choix


func _montrer_choix() -> void:
	_choix_qualite.selected = qualite
	var i := 0
	for k in DISTANCES.size():
		if DISTANCES[k][0] == distance:
			i = k
	distance = DISTANCES[i][0]
	_choix_distance.selected = i
	_choix_mode.selected = 0 if plein_ecran else 1
	var r := maxi(_hauteurs.find(hauteur), 0)
	hauteur = _hauteurs[r]
	_choix_resolution.selected = r
	_choix_echelle.selected = mise_echelle
	_case_fps.set_pressed_no_signal(compteur)


func _valider() -> void:
	_ecrire()
	_appliquer_affichage()
	change.emit()


## Fenêtre, plein écran et résolution. En plein écran, une résolution plus basse que celle de
## l'écran se traduit par une 3D calculée sur moins de points, puis agrandie : l'interface reste nette.
func _appliquer_affichage() -> void:
	_fps.visible = compteur
	echelle = 1.0
	if _sans_ecran:
		return
	var ecran := DisplayServer.screen_get_size()
	if _mode_voulu:
		var mode := DisplayServer.window_get_mode()
		var en_plein := mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
		if plein_ecran and not en_plein:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		elif not plein_ecran and en_plein:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	var mode_actuel := DisplayServer.window_get_mode()
	var plein := mode_actuel == DisplayServer.WINDOW_MODE_FULLSCREEN or mode_actuel == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if plein:
		if hauteur > 0 and ecran.y > 0:
			echelle = clampf(float(hauteur) / float(ecran.y), 0.25, 1.0)
	elif hauteur > 0 and _mode_voulu:
		var taille := Vector2i(roundi(hauteur * float(ecran.x) / float(ecran.y) / 2.0) * 2, hauteur)
		DisplayServer.window_set_size(taille)
		DisplayServer.window_set_position(DisplayServer.screen_get_position() + (ecran - taille) / 2)


func ouvrir() -> void:
	_lire()   # la qualité a pu être changée en jeu avec F3
	_montrer_choix()
	_fond.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func fermer_menu() -> void:
	_fond.visible = false
	_fond_sons.visible = false
	if Net.world != null:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func ouvert() -> bool:
	return _fond.visible or _fond_sons.visible


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or key.keycode != KEY_ESCAPE:
		return
	if ouvert():
		fermer_menu()
		get_viewport().set_input_as_handled()
	elif Net.world != null:
		ouvrir()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not compteur:
		return
	_chrono += delta
	# L'image la plus lente des cinq dernières secondes : c'est elle qu'on sent, quand ça accroche.
	_pire = maxf(_pire, delta)
	_chrono_pire += delta
	if _chrono_pire >= 5.0:
		_chrono_pire = 0.0
		_pire_affiche = _pire
		_pire = 0.0
	if _chrono >= 0.25:
		_chrono = 0.0
		_fps.text = "%d images/s   (la plus lente : %d ms)" % [roundi(Engine.get_frames_per_second()), roundi(maxf(_pire, _pire_affiche) * 1000.0)]
