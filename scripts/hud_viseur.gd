extends Control
## Le centre de l'écran : le point de visée, qui s'ouvre en anneau sur ce qu'on peut toucher,
## et l'invite de ce qu'on regarde, chaque touche dans son cartouche.

const Interface := preload("res://scripts/interface.gd")

var _parts: Array = []
var _cible := 0.0        # de 0 (rien devant) à 1 (quelque chose à portée) : lissé
var _voulu := 0.0
var _touche := 0.0       # un coup vient de porter : quatre traits autour du point
var _texte := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func montrer(texte: String) -> void:
	_voulu = 0.0 if texte == "" else 1.0
	if texte == _texte:
		return
	_texte = texte
	if texte != "":
		_parts = Interface.morceaux(texte)
	queue_redraw()


func coup_porte() -> void:
	_touche = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	var avant := _cible
	_cible = move_toward(_cible, _voulu, delta * 7.0)
	if _touche > 0.0:
		_touche = maxf(0.0, _touche - delta * 3.5)
		queue_redraw()
	if avant != _cible:
		queue_redraw()


func _draw() -> void:
	var c := (size * 0.5).floor()
	# Le point, discret ; l'anneau s'ouvre quand il y a quelque chose à faire.
	draw_circle(c, 2.6, Color(0, 0, 0, 0.35))
	draw_circle(c, 1.6, Color(0.95, 0.95, 0.9, 0.7))
	if _cible > 0.01:
		draw_arc(c, 4.0 + 5.0 * _cible, 0.0, TAU, 28, Color(0.95, 0.93, 0.85, 0.55 * _cible), 1.5, true)
	if _touche > 0.0:
		var r0 := 7.0 + (1.0 - _touche) * 5.0
		for d: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n := d.normalized()
			draw_line(c + n * r0, c + n * (r0 + 7.0), Color(1.0, 0.95, 0.85, _touche), 2.0, true)
	if _cible > 0.01 and not _parts.is_empty():
		var taille := 17
		var w := Interface.largeur_invite(_parts, taille)
		var ou := Vector2(c.x - w * 0.5, c.y + 52.0 + (1.0 - _cible) * 6.0)
		var fond := StyleBoxFlat.new()
		fond.bg_color = Color(0.03, 0.03, 0.035, 0.5 * _cible)
		fond.set_corner_radius_all(6)
		draw_style_box(fond, Rect2(ou.x - 14.0, ou.y - 19.0, w + 28.0, 38.0))
		Interface.dessiner_invite(self, _parts, ou, taille, _cible)
