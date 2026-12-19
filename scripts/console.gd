extends Control
## La console du mode test (voir triches.gd) : ² ou F1 l'ouvre, Entrée envoie la ligne à
## l'hôte, Échap la ferme. Elle n'existe que si l'hôte a lancé la partie en mode test.

var _ligne: LineEdit
var _journal: Label
var _lignes: Array[String] = []
var _historique: Array[String] = []
var _rang := 0
var _souris_avant := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	visible = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fond := ColorRect.new()
	fond.color = Color(0.0, 0.0, 0.0, 0.62)
	fond.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fond)
	fond.anchor_right = 1.0
	fond.anchor_bottom = 0.45
	_journal = Label.new()
	_journal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_journal.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_journal.clip_text = true
	_journal.add_theme_font_size_override("font_size", 15)
	_journal.add_theme_color_override("font_color", Color(0.85, 0.95, 0.8))
	add_child(_journal)
	_journal.anchor_right = 1.0
	_journal.anchor_bottom = 0.45
	_journal.offset_left = 12
	_journal.offset_right = -12
	_journal.offset_top = 8
	_journal.offset_bottom = -40
	_ligne = LineEdit.new()
	_ligne.placeholder_text = "Mode test : tape « aide » puis Entrée"
	_ligne.max_length = 64
	add_child(_ligne)
	_ligne.anchor_top = 0.45
	_ligne.anchor_bottom = 0.45
	_ligne.anchor_right = 1.0
	_ligne.offset_left = 8
	_ligne.offset_right = -8
	_ligne.offset_top = -36
	_ligne.offset_bottom = -6
	_ligne.text_submitted.connect(_envoie)
	_ligne.gui_input.connect(_touche_ligne)
	Net.notice.connect(_note)


func is_open() -> bool:
	return visible


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	var bascule := key.physical_keycode == KEY_QUOTELEFT or key.keycode == KEY_F1
	if bascule and bool(Net.flags.get("triche", false)):
		if visible:
			_ferme()
		else:
			_ouvre()
		get_viewport().set_input_as_handled()
	elif visible and key.keycode == KEY_ESCAPE:
		_ferme()
		get_viewport().set_input_as_handled()


func _ouvre() -> void:
	visible = true
	_souris_avant = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_ligne.clear()
	_ligne.grab_focus.call_deferred()


func _ferme() -> void:
	visible = false
	_ligne.release_focus()
	Input.mouse_mode = _souris_avant


func _envoie(texte: String) -> void:
	texte = texte.strip_edges()
	_ligne.clear()
	if texte == "":
		return
	_historique.append(texte)
	_rang = _historique.size()
	_note("> " + texte)
	Net.request("triche", [texte])


## Flèches haut et bas : les lignes déjà tapées.
func _touche_ligne(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or _historique.is_empty():
		return
	if key.keycode == KEY_UP:
		_rang = maxi(0, _rang - 1)
	elif key.keycode == KEY_DOWN:
		_rang = mini(_historique.size(), _rang + 1)
	else:
		return
	_ligne.text = _historique[_rang] if _rang < _historique.size() else ""
	_ligne.caret_column = _ligne.text.length()
	_ligne.accept_event()


func _note(texte: String) -> void:
	for l: String in texte.split("\n"):
		_lignes.append(l)
	while _lignes.size() > 40:
		_lignes.pop_front()
	_journal.text = "\n".join(_lignes)
