extends RefCounted
## L'allure commune des écrans : la police, les couleurs des boutons et des champs, les icônes
## des objets et le dessin d'une invite (« [E] Ouvrir la porte »).
##
## La police (interface/polices/, Barlow, licence OFL) et les icônes (interface/icones/, rendues
## depuis les formes du jeu par modeles/sources/icones.gd) sont lues au lancement, sans passer
## par l'importation de l'éditeur. Sans ces fichiers, on retombe sur la police de Godot et sur
## les petits dessins de l'inventaire.

const Reglages := preload("res://scripts/reglages.gd")
const DOSSIER := "res://interface/"
const C_FOND := Color(0.075, 0.08, 0.085, 0.94)
const C_BORD := Color(0.32, 0.33, 0.35)
const C_TEXTE := Color(0.9, 0.89, 0.84)
const C_SOURD := Color(0.6, 0.6, 0.57)
const C_ACCENT := Color(0.86, 0.72, 0.42)     # la touche à presser, le bouton survolé

static var _polices: Dictionary = {}
static var _icones: Dictionary = {}
static var _theme: Theme


static func police(grasse := false) -> Font:
	var nom := "Barlow-SemiBold" if grasse else "Barlow-Regular"
	if not _polices.has(nom):
		var f: Font = ThemeDB.fallback_font
		var chemin := DOSSIER + "polices/" + nom + ".ttf"
		if FileAccess.file_exists(chemin):
			var lue := FontFile.new()
			if lue.load_dynamic_font(chemin) == OK:
				lue.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
				lue.generate_mipmaps = true
				f = lue
		_polices[nom] = f
	return _polices[nom]


## L'image d'un objet, ou null si elle n'a pas été fabriquée.
static func icone(type: String) -> Texture2D:
	if not _icones.has(type):
		var tex: Texture2D = null
		var chemin := DOSSIER + "icones/" + type + ".png"
		if FileAccess.file_exists(chemin):
			var img := Image.load_from_file(chemin)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
		_icones[type] = tex
	return _icones[type]


static func _boite(fond: Color, bord: Color, rayon := 3, marge := 8.0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = fond
	s.border_color = bord
	s.set_border_width_all(1)
	s.set_corner_radius_all(rayon)
	s.content_margin_left = marge + 4.0
	s.content_margin_right = marge + 4.0
	s.content_margin_top = marge
	s.content_margin_bottom = marge
	return s


## Le thème de tous les écrans : à poser sur la fenêtre (root.theme).
static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = police()
	t.default_font_size = 17
	t.set_color("font_color", "Label", C_TEXTE)
	# Boutons : sombres, un liseré ; l'accent quand on les survole.
	t.set_stylebox("normal", "Button", _boite(Color(0.13, 0.135, 0.145, 0.95), C_BORD))
	t.set_stylebox("hover", "Button", _boite(Color(0.19, 0.185, 0.17, 0.97), C_ACCENT))
	t.set_stylebox("pressed", "Button", _boite(Color(0.25, 0.22, 0.16, 1.0), C_ACCENT))
	t.set_stylebox("disabled", "Button", _boite(Color(0.1, 0.1, 0.105, 0.8), Color(0.2, 0.2, 0.21)))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", C_TEXTE)
	t.set_color("font_hover_color", "Button", Color(1.0, 0.93, 0.76))
	t.set_color("font_pressed_color", "Button", Color(1.0, 0.93, 0.76))
	t.set_color("font_disabled_color", "Button", Color(0.42, 0.42, 0.42))
	t.set_font("font", "Button", police(true))
	for genre: String in ["OptionButton"]:
		for etat: String in ["normal", "hover", "pressed", "disabled", "focus"]:
			t.set_stylebox(etat, genre, t.get_stylebox(etat, "Button"))
	# Cases à cocher : une case et son texte, sans cadre de bouton autour.
	for etat: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var vide := StyleBoxEmpty.new()
		vide.set_content_margin_all(1.0)
		vide.content_margin_left = 2.0
		t.set_stylebox(etat, "CheckBox", vide)
	t.set_font("font", "CheckBox", police(false))
	t.set_color("checkbox_unchecked_color", "CheckBox", Color(0.75, 0.75, 0.75))
	t.set_color("checkbox_checked_color", "CheckBox", C_ACCENT)
	t.set_icon("unchecked", "CheckBox", _case(false))
	t.set_icon("checked", "CheckBox", _case(true))
	# Champs de saisie.
	t.set_stylebox("normal", "LineEdit", _boite(Color(0.05, 0.052, 0.058, 0.95), C_BORD, 3, 7.0))
	t.set_stylebox("focus", "LineEdit", _boite(Color(0.05, 0.052, 0.058, 0.95), C_ACCENT, 3, 7.0))
	t.set_color("font_color", "LineEdit", C_TEXTE)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.45, 0.45, 0.44))
	t.set_stylebox("panel", "PopupMenu", _boite(C_FOND, C_BORD, 3, 6.0))
	t.set_stylebox("panel", "PanelContainer", _boite(C_FOND, C_BORD, 4, 14.0))
	t.set_stylebox("panel", "TooltipPanel", _boite(C_FOND, C_BORD, 3, 5.0))
	_theme = t
	return t


## Découpe « [E] Ouvrir    [F] Rideau » en morceaux : [{touche, texte}], la touche vide pour
## un texte sans crochets.
static func morceaux(invite: String) -> Array:
	var res: Array = []
	for bout: String in invite.split("    ", false):
		var reste := bout.strip_edges()
		var premier := true
		while reste != "":
			var a := reste.find("[")
			var b := reste.find("]", a + 1) if a >= 0 else -1
			if a < 0 or b < 0 or b - a > 12:
				res.append({"touche": "", "texte": reste, "debut": premier})
				break
			if a > 0:
				res.append({"touche": "", "texte": reste.substr(0, a).strip_edges(), "debut": premier})
				premier = false
			var suite := reste.substr(b + 1)
			var fin := suite.find("[")
			var texte := (suite if fin < 0 else suite.substr(0, fin)).strip_edges()
			res.append({"touche": Reglages.cartouche(reste.substr(a + 1, b - a - 1)), "texte": texte, "debut": premier})
			premier = false
			reste = "" if fin < 0 else suite.substr(fin)
	return res


## Largeur et dessin d'une invite sur une ligne : chaque touche dans un cartouche, son geste à côté.
static func largeur_invite(parts: Array, taille: int) -> float:
	var w := 0.0
	for i in parts.size():
		var p: Dictionary = parts[i]
		if i > 0:
			w += taille * (1.3 if p["debut"] else 0.45)
		if p["touche"] != "":
			w += maxf(taille * 1.45, police(true).get_string_size(p["touche"], HORIZONTAL_ALIGNMENT_LEFT, -1, taille - 2).x + taille * 0.8) + taille * 0.4
		w += police().get_string_size(p["texte"], HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x
	return w


static func dessiner_invite(sur: CanvasItem, parts: Array, ou: Vector2, taille: int, alpha := 1.0) -> void:
	var x := ou.x
	var haut := taille * 1.45
	for i in parts.size():
		var p: Dictionary = parts[i]
		if i > 0:
			x += taille * (1.3 if p["debut"] else 0.45)
		if p["touche"] != "":
			var tw := police(true).get_string_size(p["touche"], HORIZONTAL_ALIGNMENT_LEFT, -1, taille - 2).x
			var cw := maxf(haut, tw + taille * 0.8)
			var cart := Rect2(x, ou.y - haut * 0.5, cw, haut)
			var boite := StyleBoxFlat.new()
			boite.bg_color = Color(0.1, 0.1, 0.105, 0.9 * alpha)
			boite.border_color = Color(C_ACCENT, 0.95 * alpha)
			boite.set_border_width_all(1)
			boite.border_width_bottom = 3
			boite.set_corner_radius_all(4)
			sur.draw_style_box(boite, cart)
			sur.draw_string(police(true), Vector2(x + (cw - tw) * 0.5, ou.y + taille * 0.3), p["touche"], HORIZONTAL_ALIGNMENT_LEFT, -1, taille - 2, Color(C_ACCENT, alpha))
			x += cw + taille * 0.4
		var texte: String = p["texte"]
		sur.draw_string_outline(police(), Vector2(x, ou.y + taille * 0.34), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, 5, Color(0, 0, 0, 0.85 * alpha))
		sur.draw_string(police(), Vector2(x, ou.y + taille * 0.34), texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille, Color(C_TEXTE, alpha))
		x += police().get_string_size(texte, HORIZONTAL_ALIGNMENT_LEFT, -1, taille).x


## Une case à cocher dessinée : un carré clair, plein quand elle est cochée.
static func _case(cochee: bool) -> ImageTexture:
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	im.fill_rect(Rect2i(1, 1, 14, 14), Color(1, 1, 1, 0.75))
	im.fill_rect(Rect2i(2, 2, 12, 12), Color(0.05, 0.052, 0.058, 1.0))
	if cochee:
		im.fill_rect(Rect2i(4, 4, 8, 8), Color.WHITE)
	return ImageTexture.create_from_image(im)
