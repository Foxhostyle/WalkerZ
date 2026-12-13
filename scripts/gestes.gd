extends RefCounted
## Reconnaît les gestes de fabrication faits à la souris, bouton enfoncé :
##   "tourner"  : des cercles (un tour complet = un geste)
##   "frotter"  : des va-et-vient à plat (chaque aller ou retour = un geste)
##   "frapper"  : un trait sec vers le bas, relâché aussitôt
##   "tailler"  : un long trait droit, posé, relâché au bout
## Aucun affichage ici : on donne les positions du curseur et l'heure, on reçoit le nom du geste
## quand il vient d'être fait une fois. Les tests s'en servent tel quel.

const STEP := 8.0          # on ne regarde le mouvement que tous les 8 pixels
const RUB_LEG := 50.0      # longueur minimale d'un aller de frottement
const STROKE := 100.0      # longueur minimale d'un trait (frapper, tailler)
const HIT_TIME := 0.22     # au-delà, un trait n'est plus un coup sec

var _down := false
var _start := Vector2.ZERO
var _start_t := 0.0
var _last := Vector2.ZERO
var _length := 0.0
var _prev_dir := Vector2.ZERO
var _angle := 0.0
var _leg := 0.0            # sens du va-et-vient en cours (-1, 0, +1)
var _leg_x := 0.0
var _leg_min := 0.0
var _leg_max := 0.0
var _units := 0


func press(pos: Vector2, t: float) -> void:
	_down = true
	_start = pos
	_start_t = t
	_last = pos
	_length = 0.0
	_prev_dir = Vector2.ZERO
	_angle = 0.0
	_leg = 0.0
	_units = 0


## Le curseur a bougé. Renvoie "tourner" ou "frotter" si un geste vient de se terminer, "" sinon.
func move(pos: Vector2, _t: float) -> String:
	if not _down:
		return ""
	var d := pos - _last
	if d.length() < STEP:
		return ""
	var out := ""
	_length += d.length()
	var dir := d.normalized()
	# Tourner : on additionne les petits changements de direction ; un demi-tour brusque remet à zéro.
	if _prev_dir != Vector2.ZERO:
		var da := _prev_dir.angle_to(dir)
		if absf(da) < 1.2:
			_angle += da
		else:
			_angle = 0.0
		if absf(_angle) >= TAU:
			_angle -= signf(_angle) * TAU
			out = "tourner"
	_prev_dir = dir
	# Frotter : un aller à plat, puis un retour immédiat dans l'autre sens.
	if absf(d.y) > absf(d.x) * 1.5:
		_leg = 0.0   # ça monte ou ça descend : ce n'est pas un frottement (c'est peut-être un cercle)
	elif absf(d.x) > absf(d.y) * 1.5:
		var sens := signf(d.x)
		if _leg == 0.0:
			_begin_leg(sens)
		elif sens != _leg:
			var longueur := absf(_last.x - _leg_x)
			if longueur >= RUB_LEG and _leg_max - _leg_min < 0.4 * longueur and out == "":
				out = "frotter"
			_begin_leg(sens)
	_leg_min = minf(_leg_min, pos.y)
	_leg_max = maxf(_leg_max, pos.y)
	_last = pos
	if out != "":
		_units += 1
	return out


func _begin_leg(sens: float) -> void:
	_leg = sens
	_leg_x = _last.x
	_leg_min = _last.y
	_leg_max = _last.y


## Le bouton est relâché. Renvoie "frapper" ou "tailler" si le trait en était un, "" sinon.
func release(pos: Vector2, t: float) -> String:
	if not _down:
		return ""
	_down = false
	_length += (pos - _last).length()
	var d := pos - _start
	var duree := t - _start_t
	if _units > 0 or d.length() < STROKE or d.length() < 0.8 * _length:
		return ""
	if duree <= HIT_TIME:
		return "frapper" if d.y > 0.75 * d.length() else ""
	return "tailler" if duree < 2.5 else ""
