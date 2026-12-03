extends Node3D
## Un personnage de la vitrine : zombie ou survivant, corps et animation générés par le code.
##
## Mode d'emploi (pour la mise en scène) :
##   var p := Personnage.new()
##   p.type = "zombie"            # ou "survivant" ; à régler AVANT add_child
##   p.graine = 0                 # 0 : gabarit de référence ; autre valeur : taille et corpulence variées
##   p.sol = func(x, z): return 0.0   # hauteur du terrain ; plat à 0 par défaut
##   add_child(p) ; p.placer(Vector3(...), cap)   # cap en radians, 0 = regarde vers -Z
##   p.aller(point, "erre")       # zombie : "erre", "chasse" ; survivant : "marche", "course"
##   p.arreter()                  # s'arrête (finit son pas)
##   p.regarder(point)            # tête et buste ; p.regarder_devant() pour relâcher
##   p.tourner_vers(point)        # pivote sur place, en repositionnant ses pieds
##   p.jouer("frappe")            # aussi "encaisse" et, pour le zombie, "chute"
##   p.direction_coup = Vector3   # sens (monde) dans lequel le coup pousse ; à régler avant "encaisse" / "chute"
## Signaux : arrive, impact (instant où le coup touche), action_finie(action).
##
## Principe de l'animation : rien n'est une boucle jouée sur place. La phase du pas avance
## avec la distance parcourue, un pied posé reste fixe dans le monde jusqu'à ce qu'il décolle,
## et la hauteur du bassin se déduit de la longueur des jambes au-dessus des pieds posés.
## Tout avance avec delta : à pas de temps fixe, le résultat est identique d'une fois à l'autre.

signal arrive
signal impact
signal action_finie(action: String)

const M := preload("res://scripts/vitrine/perso_maillage.gd")

var type := "zombie"
var graine := 0
## Tenue choisie par un joueur (scripts/tenue.gd) ; vide : vêtements tirés de la graine. À régler AVANT add_child.
var tenue := {}
var sol: Callable = Callable()
var direction_coup := Vector3.ZERO
var mort := false
## Mode « piloté » (le vrai jeu) : quelqu'un d'autre impose la position et le cap à chaque image
## avec suivre() ; le personnage en déduit sa vitesse, son pas et la pose de ses pieds.
var pilote := false
var batte_visible := true
## Dégâts visibles à la tête : 0 intacte, 1 entamée, 2 enfoncée, 3 défoncée.
var tete_stade := 0
var casque := false       # un casque militaire sur la tête
var champignon := false   # la tête d'un claqueur, couverte d'excroissances pâles

# Démarches : deux par personnage, mélangées selon la vitesse.
# pose_* : phase où le pied se pose ; vol_* : part du cycle passée en l'air ; biais_* : décalage
# du point de pose vers l'avant (m) ; garde_* : hauteur de passage du pied.
const DEMARCHES := {
	"marche": {"v": 1.25, "foulee": 1.3, "pose_g": 1.0, "vol_g": 0.38, "pose_d": 0.5, "vol_d": 0.38,
		"biais_g": -0.05, "biais_d": -0.05, "garde_g": 0.085, "garde_d": 0.085, "ecart": 0.075,
		"talon": 0.3, "pousse": -0.5, "ouv": 0.1, "bascule": 0.42, "rot": 0.2, "roulis": 0.05,
		"penche": 0.07, "tendu": 0.994, "flex": 0.013, "contre": 1.3, "rebond": 0.0, "bras": 0.3},
	"course": {"v": 3.4, "foulee": 2.3, "pose_g": 1.0, "vol_g": 0.7, "pose_d": 0.5, "vol_d": 0.7,
		"biais_g": 0.06, "biais_d": 0.06, "garde_g": 0.2, "garde_d": 0.2, "ecart": 0.05,
		"talon": 0.12, "pousse": -0.6, "ouv": 0.05, "bascule": 0.3, "rot": 0.14, "roulis": 0.04,
		"penche": 0.24, "tendu": 0.982, "flex": 0.035, "contre": 1.5, "rebond": 0.035, "bras": 0.8},
	"erre": {"v": 0.42, "foulee": 0.72, "pose_g": 1.0, "vol_g": 0.2, "pose_d": 0.62, "vol_d": 0.42,
		"biais_g": 0.07, "biais_d": -0.1, "garde_g": 0.045, "garde_d": 0.012, "ecart": 0.105,
		"talon": 0.06, "pousse": -0.3, "ouv": 0.22, "bascule": 0.8, "rot": 0.3, "roulis": 0.09,
		"penche": 0.4, "tendu": 0.984, "flex": 0.012, "contre": 0.5, "rebond": 0.0, "bras": 0.0},
	"chasse": {"v": 2.3, "foulee": 1.45, "pose_g": 1.0, "vol_g": 0.43, "pose_d": 0.56, "vol_d": 0.47,
		"biais_g": 0.08, "biais_d": -0.08, "garde_g": 0.11, "garde_d": 0.04, "ecart": 0.12,
		"talon": 0.05, "pousse": -0.5, "ouv": 0.2, "bascule": 0.75, "rot": 0.26, "roulis": 0.1,
		"penche": 0.62, "tendu": 0.965, "flex": 0.03, "contre": 0.8, "rebond": 0.0, "bras": 0.0},
}

class Ressort:
	var x := 0.0
	var v := 0.0
	func pas(cible: float, f: float, z: float, dt: float) -> float:
		var w := TAU * f
		v = (v + dt * w * w * (cible - x)) / (1.0 + 2.0 * dt * z * w + dt * dt * w * w)
		x += v * dt
		return x

class Ressort3:
	var x := Vector3.ZERO
	var v := Vector3.ZERO
	func pas(cible: Vector3, f: float, z: float, dt: float) -> Vector3:
		var w := TAU * f
		v = (v + dt * w * w * (cible - x)) / (1.0 + 2.0 * dt * z * w + dt * dt * w * w)
		x += v * dt
		return x

class Pied:
	var cote := -1.0
	var pos := Vector3.ZERO     # point de la semelle sous la cheville, pied à plat (monde)
	var lacet := 0.0
	var tangage := 0.0          # > 0 : pointe levée (pivot au talon) ; < 0 : talon levé (pivot à la pointe)
	var en_vol := false
	var au_temps := false       # pas chronométré (repos, rattrapage) plutôt que lié à la phase
	var u := 0.0
	var u0 := 0.0
	var duree := 0.35
	var garde := 0.05
	var dep_pos := Vector3.ZERO
	var dep_lacet := 0.0
	var dep_tangage := 0.0
	var cib_pos := Vector3.ZERO
	var cib_lacet := 0.0
	var cib_tangage := 0.0
	var pente := 0.0            # pente du sol sous le pied, dans son axe
	var dep_pente := 0.0
	var decal := Vector2.ZERO   # décalage de la position de repos (droite, avant), posé par les actions

var _fab: RefCounted
var _m: Dictionary
var _sq: Skeleton3D
var _t := 0.0

# Déplacement
var _pos := Vector3.ZERO
var _cap := 0.0
var _vitesse := 0.0
var _accel := 0.0
var _but := Vector3.ZERO
var _a_but := false
var _allure := ""
var _cap_voulu := 0.0
var _pivote := false
var _marche := false
var _phase := 0.0
var _pieds: Array[Pied] = [Pied.new(), Pied.new()]
var _attente_pas := 0.0
var _dem: Dictionary = {}
var _lente := ""
var _rapide := ""

# Corps
var _r_lat := Ressort.new()
var _r_av := Ressort.new()
var _r_y := Ressort.new()
var _r_lacet := Ressort.new()
var _r_roulis := Ressort.new()
var _r_poit := Ressort3.new()   # (lacet, tangage, roulis) de la poitrine, relatifs au cap
var _r_tete := Ressort3.new()
var _r_batte_k := Ressort3.new()
var _r_batte_d := Ressort3.new()
var _r_main := Ressort3.new()
var _y_pret := false
var _dernier_y := 0.0
var _regard := Vector3.ZERO
var _regarde := false
var _pole_genou := [Vector3.FORWARD, Vector3.FORWARD]

# Bras mous (chaîne de deux segments, intégration de Verlet)
var _mou := [false, false]
var _coude := [Vector3.ZERO, Vector3.ZERO]
var _coude_av := [Vector3.ZERO, Vector3.ZERO]
var _poignet := [Vector3.ZERO, Vector3.ZERO]
var _poignet_av := [Vector3.ZERO, Vector3.ZERO]
var _mou_pret := false

# Action en cours
var _action := ""
var _ta := 0.0
var _act: Dictionary = {}
var _evt := 0
var _pousse_av := 0.0
var _coup_local := Vector2.ZERO
var _coup_monde := Vector3.ZERO
var _chute := false
var _chute_pos := Vector3.ZERO
var _chute_y0 := 0.0
var _chute_dir := Vector3.BACK

# Poses écrites dans le squelette (repère monde), et points utiles au banc d'essai.
var _os: Array[Transform3D] = []
var _dbg: Dictionary = {}


func _ready() -> void:
	_fab = M.new()
	_fab.construire(type, graine, tenue)
	_m = _fab.m
	_sq = _fab.squelette
	add_child(_sq)
	_os.resize(M.NOMS.size())
	_pieds[0].cote = -1.0
	_pieds[1].cote = 1.0
	_hasard_visage.seed = hash([type, graine, 31])
	_clin_attente = _hasard_visage.randf_range(0.5, 4.0)
	if type == "zombie":
		_lente = "erre"
		_rapide = "chasse"
		_mou[0] = true
	else:
		_lente = "marche"
		_rapide = "course"
	_allure = _lente
	placer(global_position, rotation.y)


# --- Interface ---

## Pose le personnage à un endroit, debout, immobile.
func placer(ou: Vector3, cap: float) -> void:
	_pos = Vector3(ou.x, _sol(ou.x, ou.z), ou.z)
	_cap = cap
	_cap_voulu = cap
	_vitesse = 0.0
	_marche = false
	_a_but = false
	_dem = _demarche(0.0)
	for p in _pieds:
		var c := _repos_pied(p)
		p.pos = c
		p.lacet = _cap - p.cote * float(_dem["ouv"])
		p.tangage = 0.0
		p.pente = _pente(p.pos, p.lacet)
		p.en_vol = false
	_y_pret = false
	_mou_pret = false
	_r_lat = Ressort.new()
	_r_av = Ressort.new()
	_r_lacet = Ressort.new()
	_r_roulis = Ressort.new()
	_r_poit = Ressort3.new()
	_r_tete = Ressort3.new()
	var pp := _posture()
	_r_poit.x = pp[0]
	_r_tete.x = pp[1]
	_calculer(0.0)


func aller(point: Vector3, allure: String) -> void:
	if mort:
		return
	_but = point
	_a_but = true
	_pivote = false
	_allure = allure if DEMARCHES.has(allure) else _lente


func arreter() -> void:
	_a_but = false
	_pivote = false


func tourner_vers(point: Vector3) -> void:
	var d := point - _pos
	if Vector2(d.x, d.z).length() > 0.01:
		_cap_voulu = atan2(-d.x, -d.z)
		_pivote = true
		_a_but = false


func regarder(point: Vector3) -> void:
	_regard = point
	_regarde = true


func regarder_devant() -> void:
	_regarde = false


func jouer(action: String, depart := 0.0) -> void:
	if mort or (_chute and action != "chute"):
		return
	var a := _definir_action(action)
	if a.is_empty():
		return
	_action = action
	_act = a
	_ta = depart
	_evt = 0
	_pousse_av = 0.0
	_fini_emis = false
	var d := direction_coup
	d.y = 0.0
	if d.length() < 0.01:
		d = -_avant()
	d = d.normalized()
	_coup_monde = d
	_coup_local = Vector2(d.dot(_droite()), d.dot(_avant()))
	if action == "chute":
		_chute = true
		_a_but = false
		_marche = false
		_vitesse = 0.0
		_chute_pos = _os[M.BASSIN].origin
		_chute_y0 = _chute_pos.y - _sol(_chute_pos.x, _chute_pos.z)
		_chute_dir = (d * 0.55 - _avant() * 0.8).normalized()
		for k in 2:
			if not _mou[k] or type != "zombie":
				_poignet[k] = _os[M.MAIN_G + k].origin
				_poignet_av[k] = _poignet[k]
				_coude[k] = _os[M.AVANT_G + k].origin
				_coude_av[k] = _coude[k]
		_mou[0] = true
		_mou[1] = true
		for p in _pieds:
			p.en_vol = false


## Mode piloté : position au sol et cap imposés pour cette image (à appeler à chaque image).
func suivre(ou: Vector3, cap_impose: float) -> void:
	if not _suivi_pret:
		_suivi_pret = true
		pilote = true
		top_level = true
		_y_pilote = ou.y
		placer(ou, cap_impose)
	_suivi_pos = ou
	_suivi_cap = cap_impose


## Couché tout de suite, sans jouer la chute (corps déjà mort au chargement).
func coucher() -> void:
	if mort or _chute:
		return
	direction_coup = Vector3.ZERO
	jouer("chute")
	_ta = float(_act["duree"])
	for i in 50:
		_calculer(0.04)


## Remet debout un personnage tombé (réapparition).
func relever(ou: Vector3, cap_impose: float) -> void:
	mort = false
	_chute = false
	_action = ""
	_fini_emis = false
	_mou[0] = type == "zombie"
	_mou[1] = false
	_main_pret = false
	for p in _pieds:
		p.decal = Vector2.ZERO
	_suivi_pos = ou
	_suivi_cap = cap_impose
	_y_pilote = ou.y
	placer(ou, cap_impose)


func position_sol() -> Vector3:
	return _pos


func cap() -> float:
	return _cap


func vitesse() -> float:
	return _vitesse


func en_action() -> bool:
	return _action != ""


## Points du corps dans le monde, pour le banc d'essai et la mise en scène.
func points() -> Dictionary:
	return _dbg


# --- Boucle ---

## Le corps est recalculé à chaque image de près. De loin ou hors du champ de la caméra, une
## image sur deux, quatre ou huit suffit : c'est ce calcul qui coûte quand les zombies sont nombreux.
var economie := true
var _du := 0.0
var _tour := 0


func _process(delta: float) -> void:
	_du += delta
	_tour += 1
	var pas := _cadence()
	if pas > 1 and (_tour + get_instance_id()) % pas != 0:
		return
	var dt := minf(_du, 0.05 if pas == 1 else 0.14)
	_du = 0.0
	if dt <= 0.0:
		return
	_calculer(dt)


## Toutes les combien d'images on recalcule ce personnage.
func _cadence() -> int:
	if not economie or _action != "" or _chute:
		return 1
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 1
	var ou := _pos + Vector3(0, 1.0, 0)
	var d := camera.global_position.distance_to(ou)
	if d < 12.0:
		return 1
	if not camera.is_position_in_frustum(ou):
		return 12
	return 1 if d < 30.0 else (2 if d < 60.0 else (4 if d < 95.0 else 8))


func _calculer(dt: float) -> void:
	_t += dt
	if dt > 0.0:
		_maj_action(dt)
		if not _chute:
			_maj_deplacement(dt)
			_maj_pieds(dt)
	_maj_corps(dt)
	_ecrire()


func _sol(x: float, z: float) -> float:
	if pilote:
		return _y_pilote
	return float(sol.call(x, z)) if sol.is_valid() else 0.0


func _avant() -> Vector3:
	return Vector3(-sin(_cap), 0.0, -cos(_cap))


func _droite() -> Vector3:
	return Vector3(cos(_cap), 0.0, -sin(_cap))


## Bruit lisse et reproductible, entre -1 et 1.
func _bruit(t: float, canal: float) -> float:
	var g := float(graine) * 1.7 + canal * 3.1
	return 0.5 * sin(t * 1.0 + g) + 0.3 * sin(t * 2.3 + g * 1.9 + 1.3) + 0.2 * sin(t * 4.1 + g * 0.7 + 4.0)


# --- Démarche ---

## Paramètres de la démarche à une vitesse donnée : mélange des deux allures du personnage.
func _demarche(v: float) -> Dictionary:
	var a: Dictionary = DEMARCHES[_lente]
	var b: Dictionary = DEMARCHES[_rapide]
	var v0: float = a["v"]
	var k := clampf((v - v0) / (float(b["v"]) - v0), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var out := {}
	for cle in a:
		out[cle] = lerpf(a[cle], b[cle], k)
	# En dessous de l'allure lente : pas plus courts, pied moins déroulé.
	var bas := clampf(v / v0, 0.0, 1.0)
	out["foulee"] = float(out["foulee"]) * (0.42 + 0.58 * bas)
	out["talon"] = float(out["talon"]) * bas
	out["pousse"] = float(out["pousse"]) * (0.35 + 0.65 * bas)
	out["cadence_min"] = 0.55 * v0 / float(a["foulee"])
	# Au-delà de l'allure rapide (vitesses du jeu) : foulée plus longue, appuis plus brefs.
	var ex := v / float(b["v"])
	if ex > 1.0:
		out["foulee"] = float(out["foulee"]) * pow(ex, 0.6)
		out["vol_g"] = 1.0 - (1.0 - float(out["vol_g"])) / ex
		out["vol_d"] = 1.0 - (1.0 - float(out["vol_d"])) / ex
	return out


var _suivi_pret := false
var _suivi_pos := Vector3.ZERO
var _suivi_cap := 0.0
var _y_pilote := 0.0
var _vel := Vector3.ZERO
var _dir := Vector3.ZERO     # sens du déplacement (mode piloté : pas forcément le cap)


func _maj_pilote(dt: float) -> void:
	var dep := _suivi_pos - _pos
	var dy := dep.y
	dep.y = 0.0
	if dep.length() > 1.5 or absf(dy) > 1.5:
		# Téléportation : on repart debout à l'arrivée, sans étirer les jambes.
		_y_pilote = _suivi_pos.y
		_vel = Vector3.ZERO
		placer(_suivi_pos, _suivi_cap)
		return
	# La hauteur imposée (saut, marche) emporte les pieds avec le corps.
	if dy != 0.0:
		_y_pilote = _suivi_pos.y
		for p in _pieds:
			p.pos.y += dy
			p.dep_pos.y += dy
			p.cib_pos.y += dy
		_r_y.x += dy
	# Ce qui est simulé dans le monde (main crispée, bras ballant) est porté par le corps :
	# sans cela les bras traînent loin derrière aux vitesses du jeu.
	var porte := _suivi_pos - _pos
	_r_main.x += porte
	for k in 2:
		if _mou[k]:
			_coude[k] += porte * 0.85
			_coude_av[k] += porte * 0.85
			_poignet[k] += porte * 0.85
			_poignet_av[k] += porte * 0.85
	_vel = _vel.lerp(dep / dt, minf(1.0, 10.0 * dt))
	_pos = _suivi_pos
	_cap = _suivi_cap
	_cap_voulu = _cap
	var avant_v := _vitesse
	var v := _vel.length()
	_dir = _vel / v if v > 0.05 else _avant()
	# Le jeu peut imposer la pleine vitesse d'un coup : on lance le pas même si un pied rattrape.
	if not _marche and v > 0.25:
		_demarrer_marche()
	if _marche:
		_vitesse = v
		if v < 0.12:
			_arreter_marche()
	else:
		_vitesse = 0.0
	_accel = lerpf(_accel, (_vitesse - avant_v) / dt, minf(1.0, 8.0 * dt))
	_v_cible = _vitesse


func _maj_deplacement(dt: float) -> void:
	if pilote:
		_maj_pilote(dt)
		return
	_dir = _avant()
	var lent: Dictionary = DEMARCHES[_lente]
	var zombie := type == "zombie"
	var acc := 1.6 if zombie else 2.6
	var dec := 2.2 if zombie else 3.2
	var vir := 1.7 if zombie else 3.2
	var v_cible := 0.0
	var bloque := _action != "" and bool(_act.get("fige", true))
	if _a_but and not bloque:
		var vers := _but - _pos
		vers.y = 0.0
		var dist := vers.length()
		if dist < 0.07:
			_a_but = false
			arrive.emit()
		else:
			_cap_voulu = atan2(-vers.x, -vers.z)
			var ecart := wrapf(_cap_voulu - _cap, -PI, PI)
			var vmax: float = DEMARCHES[_allure]["v"]
			v_cible = vmax * clampf(1.25 - absf(ecart) / 0.9, 0.0, 1.0)
			v_cible = minf(v_cible, sqrt(2.0 * dec * 0.6 * dist) + 0.12)
			var taux := vir * (1.0 if _marche else 0.55)
			if _vitesse > float(lent["v"]) * 1.5:
				taux *= 0.75
			_cap += clampf(ecart, -taux * dt, taux * dt)
	elif _pivote and not bloque:
		var ecart2 := wrapf(_cap_voulu - _cap, -PI, PI)
		var taux2 := vir * 0.55
		_cap += clampf(ecart2, -taux2 * dt, taux2 * dt)
		if absf(ecart2) < 0.01:
			_pivote = false

	# On ne prend de la vitesse qu'une fois le cycle de pas lancé.
	if not _marche and v_cible > 0.05 and not _pieds[0].en_vol and not _pieds[1].en_vol:
		_demarrer_marche()
	var avant_v := _vitesse
	if _marche:
		_vitesse = move_toward(_vitesse, v_cible, (acc if v_cible > _vitesse else dec) * dt)
		if v_cible <= 0.0 and _vitesse < 0.06:
			_arreter_marche()
	_accel = lerpf(_accel, (_vitesse - avant_v) / dt, minf(1.0, 8.0 * dt))
	_pos += _avant() * _vitesse * dt
	_pos.y = _sol(_pos.x, _pos.z)
	_v_cible = v_cible

var _v_cible := 0.0


func _demarrer_marche() -> void:
	_marche = true
	_dem = _demarche(0.0)
	# Le pied le plus en arrière part le premier ; à égalité, la bonne jambe du zombie.
	var av := _dir if pilote else _avant()
	var g := (_pieds[0].pos - _pos).dot(av)
	var d := (_pieds[1].pos - _pos).dot(av)
	var premier := 0 if g <= d + 0.02 else 1
	var cle := "g" if premier == 0 else "d"
	_phase = fposmod(float(_dem["pose_" + cle]) - float(_dem["vol_" + cle]), 1.0)


func _arreter_marche() -> void:
	_marche = false
	_vitesse = 0.0
	for p in _pieds:
		if p.en_vol and not p.au_temps:
			# Finit son pas au chronomètre, depuis là où il est.
			var q := _progres(p)
			p.au_temps = true
			p.dep_pos = p.pos
			p.dep_pos.y = _sol(p.pos.x, p.pos.z)
			p.dep_lacet = p.lacet
			p.dep_tangage = p.tangage
			p.dep_pente = p.pente
			p.garde = maxf(0.0, p.pos.y - p.dep_pos.y) * 1.2
			p.u = 0.5
			p.u0 = 0.0
			p.duree = 0.3 * (1.0 - q) + 0.16
			p.cib_tangage = 0.0


func _repos_pied(p: Pied) -> Vector3:
	var e: float = float(DEMARCHES[_lente]["ecart"]) + 0.02
	var c := _pos + _droite() * (p.cote * e + p.decal.x) + _avant() * p.decal.y
	c.y = _sol(c.x, c.z)
	return c


func _progres(p: Pied) -> float:
	return clampf((p.u - p.u0) / maxf(1.0 - p.u0, 0.001), 0.0, 1.0)


func _maj_pieds(dt: float) -> void:
	_dem = _demarche(_vitesse)
	var av := _dir if pilote and _dir != Vector3.ZERO else _avant()
	var dr := _droite()
	var zombie := type == "zombie"
	var cadence := 0.0
	if _marche:
		cadence = maxf(_vitesse / float(_dem["foulee"]), float(_dem["cadence_min"]))
		_phase = fposmod(_phase + cadence * dt, 1.0)

	for k in 2:
		var p := _pieds[k]
		var autre := _pieds[1 - k]
		var cle := "g" if k == 0 else "d"
		var vol: float = _dem["vol_" + cle]
		var pose: float = _dem["pose_" + cle]
		var w := fposmod(_phase - (pose - vol), 1.0)
		var dans := _marche and w < vol
		if _marche and not p.en_vol and dans and w < vol * 0.8 and (not autre.en_vol or vol > 0.5):
			_decoller(p, false, w / vol, float(_dem["garde_" + cle]), 0.0)
		if p.en_vol and not p.au_temps:
			if not _marche:
				pass
			elif not dans:
				if _progres(p) < 0.85:
					p.au_temps = true      # la fenêtre de vol s'est refermée trop tôt : finir au chronomètre
					p.dep_pos = p.pos
					p.dep_pos.y = _sol(p.pos.x, p.pos.z)
					p.dep_lacet = p.lacet
					p.dep_tangage = p.tangage
					p.dep_pente = p.pente
					p.garde = maxf(0.0, p.pos.y - p.dep_pos.y)
					p.u = 0.5
					p.u0 = 0.0
					p.duree = 0.2
				else:
					_atterrir(p)
			else:
				p.u = maxf(p.u, w / vol)
				# Point de pose prévu : là où sera le corps à l'atterrissage, plus une demi-longueur d'appui.
				var t_rest := (1.0 - w / vol) * vol / maxf(cadence, 0.01)
				var acc := 1.6 if zombie else 2.6
				var v_att := move_toward(_vitesse, _v_cible, acc * t_rest)
				var dm := _demarche(v_att)
				var appui: float = (1.0 - float(dm["vol_" + cle])) * float(dm["foulee"])
				var avance: float = appui * 0.5 + float(dm["biais_" + cle]) * clampf(v_att / float(DEMARCHES[_lente]["v"]), 0.0, 1.0)
				var c := _pos + av * ((_vitesse + v_att) * 0.5 * t_rest + avance) + dr * p.cote * float(dm["ecart"])
				c.y = _sol(c.x, c.z)
				p.cib_pos = c
				p.cib_lacet = _cap - p.cote * float(dm["ouv"])
				p.cib_tangage = float(dm["talon"])
		if p.en_vol and p.au_temps:
			p.u += dt / p.duree
			if not _marche or pilote:
				p.cib_pos = _repos_pied(p)
				if _marche:
					p.cib_pos += av * _vitesse * 0.12
				p.cib_lacet = _cap - p.cote * float(_dem["ouv"])
			if p.u >= 1.0:
				_atterrir(p)
		if p.en_vol:
			_poser_en_vol(p)
		else:
			# Pied posé : il ne bouge plus. Seul son déroulé (talon, puis pointe) évolue.
			var cible_t := 0.0
			if _marche:
				var s := fposmod(_phase - pose, 1.0) / maxf(1.0 - vol, 0.01)
				var talon: float = _dem["talon"]
				var pousse: float = _dem["pousse"]
				if s < 0.16:
					cible_t = talon * (1.0 - smoothstep(0.0, 0.16, s))
				elif s > 0.6:
					cible_t = pousse * smoothstep(0.6, 1.0, s)
				# Vers la cible sans jamais sauter : le déroulé reste continu même si la phase se décale.
				p.tangage = move_toward(p.tangage, cible_t, 6.0 * cadence * dt + 0.5 * dt)
			else:
				p.tangage = move_toward(p.tangage, 0.0, 2.5 * dt)

	# À l'arrêt : un pied trop loin de sa place fait un pas de rattrapage, un seul à la fois.
	_attente_pas = maxf(0.0, _attente_pas - dt)
	if not _marche and not _pieds[0].en_vol and not _pieds[1].en_vol and _attente_pas <= 0.0:
		var pire := -1
		var pire_e := 0.0
		for k in 2:
			var p := _pieds[k]
			var h := _repos_pied(p)
			var e := Vector2(p.pos.x - h.x, p.pos.z - h.z).length()
			e = maxf(e, absf(wrapf(p.lacet - (_cap - p.cote * float(_dem["ouv"])), -PI, PI)) * 0.25)
			if e > pire_e:
				pire_e = e
				pire = k
		var tol := 0.07 if _action != "" else 0.1
		if pire >= 0 and pire_e > tol:
			var presse := _action != ""
			_decoller(_pieds[pire], true, 0.0, 0.035 if zombie else 0.05, (0.2 if presse else (0.42 if zombie else 0.32)))
			_attente_pas = 0.05


func _decoller(p: Pied, au_temps: bool, u0: float, garde: float, duree: float) -> void:
	p.en_vol = true
	p.au_temps = au_temps
	p.u0 = u0 if not au_temps else 0.0
	p.u = p.u0
	p.garde = garde
	p.duree = maxf(duree, 0.05)
	p.dep_pos = p.pos
	p.dep_lacet = p.lacet
	p.dep_tangage = p.tangage
	p.dep_pente = p.pente
	p.dep_pente = p.pente
	p.cib_pos = _repos_pied(p)
	p.cib_lacet = _cap - p.cote * float(_dem["ouv"])
	p.cib_tangage = 0.0


func _atterrir(p: Pied) -> void:
	p.en_vol = false
	p.au_temps = false
	p.pos = p.cib_pos
	p.pos.y = _sol(p.pos.x, p.pos.z)
	p.lacet = p.cib_lacet
	p.tangage = p.cib_tangage
	p.pente = _pente(p.pos, p.lacet)


func _poser_en_vol(p: Pied) -> void:
	var q := _progres(p)
	var e := q * q * (3.0 - 2.0 * q)
	var bas := p.dep_pos.lerp(p.cib_pos, e)
	bas.y = lerpf(p.dep_pos.y, p.cib_pos.y, e)
	bas.y = maxf(bas.y, _sol(bas.x, bas.z))
	# Le pied monte vite après la poussée et redescend doucement vers le sol.
	var h := p.garde * sin(PI * pow(q, 0.8))
	p.pos = bas + Vector3(0, h, 0)
	p.lacet = lerp_angle(p.dep_lacet, p.cib_lacet, e)
	p.tangage = lerpf(p.dep_tangage, p.cib_tangage, smoothstep(0.1, 0.95, q))
	p.pente = lerpf(p.dep_pente, _pente(p.cib_pos, p.cib_lacet), e)
	# Ni le talon ni la pointe ne passent sous le sol.
	var c := _cheville(p)
	var bp := _base_pied(p)
	var pt: Vector3 = c - bp.z * float(_m["pointe"]) - bp.y * float(_m["cheville"])
	var tl: Vector3 = c + bp.z * float(_m["talon"]) - bp.y * float(_m["cheville"])
	var manque := maxf(_sol(pt.x, pt.z) - pt.y, _sol(tl.x, tl.z) - tl.y)
	if manque > 0.0:
		p.pos.y += manque


## Axes du pied posé à plat sur la pente : [avant, haut].
func _axes_pied(p: Pied) -> Array[Vector3]:
	var f0 := Vector3(-sin(p.lacet), 0.0, -cos(p.lacet))
	var f := (f0 + Vector3.UP * p.pente).normalized()
	return [f, f0.cross(Vector3.UP).cross(f).normalized()]


func _pente(ou: Vector3, lacet: float) -> float:
	var f0 := Vector3(-sin(lacet), 0.0, -cos(lacet))
	var a: Vector3 = ou + f0 * float(_m["pointe"])
	var b: Vector3 = ou - f0 * float(_m["talon"])
	return clampf((_sol(a.x, a.z) - _sol(b.x, b.z)) / (float(_m["pointe"]) + float(_m["talon"])), -0.6, 0.6)


## Position de la cheville, compte tenu du déroulé du pied autour du talon ou de la pointe.
func _cheville(p: Pied) -> Vector3:
	var ax := _axes_pied(p)
	var f := ax[0]
	var up := ax[1]
	var ct := cos(p.tangage)
	var st := sin(p.tangage)
	var h: float = _m["cheville"]
	if p.tangage >= 0.0:
		var a: float = _m["talon"]
		var pivot := p.pos - f * a
		return pivot + (f * ct + up * st) * a + (up * ct - f * st) * h
	var b: float = _m["pointe"]
	var pivot2 := p.pos + f * b
	return pivot2 - (f * ct + up * st) * b + (up * ct - f * st) * h


func _base_pied(p: Pied) -> Basis:
	var ax := _axes_pied(p)
	var ct := cos(p.tangage)
	var st := sin(p.tangage)
	var f2 := ax[0] * ct + ax[1] * st
	var u2 := ax[1] * ct - ax[0] * st
	return Basis(f2.cross(u2), u2, -f2)


# --- Posture et corps ---

## Angles de base (lacet, tangage vers l'avant, roulis vers la droite) de la poitrine et de la tête.
func _posture() -> Array:
	if type == "zombie":
		var k := clampf((_vitesse - 0.42) / 1.9, 0.0, 1.0)
		return [Vector3(0.0, lerpf(0.38, 0.6, k), -0.13), Vector3(0.1, lerpf(0.5, -0.1, k), lerpf(0.3, 0.2, k))]
	var c := clampf((_vitesse - 1.25) / 2.1, 0.0, 1.0)
	return [Vector3(0.0, lerpf(0.07, 0.26, c), 0.0), Vector3(0.0, lerpf(0.04, 0.02, c), 0.0)]


static func _angles(a: Vector3) -> Basis:
	return Basis(Vector3.UP, a.x) * Basis(Vector3.RIGHT, -a.y) * Basis(Vector3.BACK, -a.z)


static func _smin(a: float, b: float, k: float) -> float:
	var h := clampf(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
	return lerpf(b, a, h) - k * h * (1.0 - h)


func _maj_corps(dt: float) -> void:
	var zombie := type == "zombie"
	var av := _avant()
	var dr := _droite()
	var g := _dem
	var jambe: float = _m["jambe"]
	var hx: float = _m["hanche_x"]
	var hb: float = _m["hanche_bas"]
	var pg := 0.0 if _pieds[0].en_vol else 1.0
	var pd := 0.0 if _pieds[1].en_vol else 1.0
	var chev := [_cheville(_pieds[0]), _cheville(_pieds[1])]

	var a_bassin := _piste("bassin_rot")
	var a_poit := _piste("poitrine_rot")
	var a_tete := _piste("tete_rot")
	var d_bassin := _piste("bassin_pos")   # (droite, haut, avant)
	var choc := _piste("choc").x

	var bassin: Vector3
	var b_bassin: Basis
	var b_poit: Basis
	var b_tete: Basis
	var alpha_chute := 0.0

	if _chute:
		# Le bassin suit une trajectoire écrite ; les pieds restent où ils étaient tant que la jambe suit.
		var axe := Vector3.UP.cross(_chute_dir).normalized()
		var cd := _piste("c_dist").x
		var chh := _piste("c_haut").x
		var ang := _piste("c_angles")      # bascule du bassin, de la poitrine, de la tête
		var tors := _piste("c_torsion")    # roulis du bassin, torsion du buste, tête
		alpha_chute = ang.x
		bassin = _chute_pos + _chute_dir * cd
		bassin.y = _sol(bassin.x, bassin.z) + lerpf(_chute_y0, chh, clampf(_piste("c_mix").x, 0.0, 1.0))
		b_bassin = Basis(axe, ang.x) * Basis(Vector3.UP, _cap) * Basis(Vector3.BACK, -tors.x)
		b_poit = Basis(axe, ang.y) * Basis(Vector3.UP, _cap + tors.y) * _angles(Vector3(0, _r_poit.x.y * maxf(0.0, 1.0 - ang.y), tors.x * 0.5))
		b_tete = Basis(axe, ang.z) * Basis(Vector3.UP, _cap + tors.y + tors.z) * _angles(Vector3(0, 0.1, 0.25))
	else:
		# Appui : le bassin se décale vers le pied qui porte.
		var lat_g := (_pieds[0].pos - _pos).dot(dr)
		var lat_d := (_pieds[1].pos - _pos).dot(dr)
		var lat_c := 0.0
		if pg + pd > 0.0:
			lat_c = (pg * lat_g + pd * lat_d) / (pg + pd)
		var bascule: float = g["bascule"]
		var av_c := 0.0
		if not _marche:
			bascule *= 0.5
			av_c = ((_pieds[0].pos + _pieds[1].pos) * 0.5 - _pos).dot(av) * 0.6
			if zombie:
				lat_c += 0.05 * _bruit(_t * 0.5, 1.0)   # se balance d'un pied sur l'autre
		var cad := maxf(_vitesse / float(g["foulee"]), 0.5)
		var lat := _r_lat.pas(lat_c * bascule + d_bassin.x, clampf(cad * 1.6, 1.0, 3.2), 0.9, dt)
		var avn := _r_av.pas(av_c + d_bassin.z, 2.5, 1.0, dt)
		# Le bassin tourne avec la jambe qui avance et s'abaisse du côté du pied levé.
		var sep := (_pieds[1].pos - _pieds[0].pos).dot(av)
		var lacet_b := _r_lacet.pas(clampf(sep * float(g["rot"]), -0.3, 0.3), 3.5, 0.9, dt)
		var roulis_b := _r_roulis.pas(float(g["roulis"]) * (pg - pd) * (1.0 if _marche else 0.0), 3.0, 0.9, dt)
		var tang_b := float(g["penche"]) * 0.3 + clampf(_accel * 0.025, -0.08, 0.08)
		b_bassin = _angles(Vector3(_cap + lacet_b + a_bassin.x, tang_b + a_bassin.y, roulis_b + a_bassin.z))
		var pxz := _pos + dr * lat + av * avn

		# Hauteur : sous chaque pied posé, la jambe (presque tendue) fixe le plafond du bassin.
		var y_cible := INF
		var y_max := INF
		var poses := 0
		for k in 2:
			var p := _pieds[k]
			var hr := b_bassin * Vector3(p.cote * hx, -hb, 0.0)
			var hxz := pxz + hr
			var dh := Vector2(hxz.x - chev[k].x, hxz.z - chev[k].z).length()
			var tendu: float = g["tendu"]
			var flex := 0.0
			if not p.en_vol:
				poses += 1
				if _marche:
					var cle := "g" if k == 0 else "d"
					var s := fposmod(_phase - float(g["pose_" + cle]), 1.0) / maxf(1.0 - float(g["vol_" + cle]), 0.01)
					flex = float(g["flex"]) * sin(PI * clampf(s / 0.4, 0.0, 1.0))
					if float(g["rebond"]) > 0.001:
						flex = float(g["flex"]) * sin(PI * clampf(s, 0.0, 1.0))
			# Le pied en l'air compte aussi : le bassin commence à descendre quand la jambe
			# se tend vers son point de pose, au lieu de tomber d'un coup au contact.
			var le := jambe * (tendu - flex)
			var yi: float = chev[k].y + sqrt(maxf(le * le - dh * dh, 0.01)) - hr.y
			y_cible = yi if y_cible == INF else _smin(y_cible, yi, 0.035)
			var lm := jambe * 0.9985
			y_max = minf(y_max, chev[k].y + sqrt(maxf(lm * lm - dh * dh, 0.0025)) - hr.y)
			if dh > jambe * 0.985 and not p.en_vol and not _marche:
				_decoller(p, true, 0.0, 0.03, 0.18)   # jambe hors de portée : pas d'urgence
			if pilote and _marche and dh > jambe * 0.78 and not p.en_vol:
				_decoller(p, true, 0.0, 0.06, 0.14)   # départ ou arrêt brutal imposé par le jeu : le pied rattrape
		# Jamais plus haut que debout, jambes tendues.
		y_cible = minf(y_cible, _pos.y + float(_m["cheville"]) + jambe * float(g["tendu"]) + hb + float(g["rebond"]))
		y_cible += d_bassin.y
		if not _y_pret:
			_r_y.x = y_cible
			_r_y.v = 0.0
			_y_pret = true
		var y := _r_y.pas(y_cible, 5.5, 1.0, dt)
		if y > y_max:
			y = y_max
			_r_y.x = y
			_r_y.v = minf(_r_y.v, 0.0)
		bassin = Vector3(pxz.x, y, pxz.z)

		# Buste : contre-rotation des épaules, retard par ressort ; la tête suit avec son propre retard.
		var pp := _posture()
		var respir := 0.012 * sin(_t * TAU * (0.28 if _vitesse < 2.0 else 0.6))
		var c_poit: Vector3 = pp[0] + a_poit
		c_poit.x += -lacet_b * float(g["contre"])
		c_poit.y += respir + clampf(_accel * 0.03, -0.1, 0.1) + choc * _coup_local.y * 0.85
		c_poit.z += -roulis_b * 0.7 + lat * (1.4 if zombie else 0.25) + choc * _coup_local.x * 0.75
		c_poit.x += choc * _coup_local.x * 0.6
		var c_tete: Vector3 = pp[1] + a_tete
		if zombie:
			c_tete.x += 0.25 * _bruit(_t * 0.35, 2.0)
			c_tete.z += 0.08 * _bruit(_t * 0.6, 3.0)
		else:
			c_tete.x += 0.3 * _bruit(_t * 0.3, 2.0) * (1.0 if _action == "" else 0.0)   # il surveille les alentours
		if _regarde:
			var cible := _regard - (bassin + Vector3(0, 0.6, 0))
			var cap_r := wrapf(atan2(-cible.x, -cible.z) - _cap, -PI, PI)
			var haut := atan2(cible.y, Vector2(cible.x, cible.z).length())
			c_tete.x = clampf(cap_r, -1.2, 1.2) * 0.8
			c_tete.y = -clampf(haut, -0.6, 0.6) + (0.1 if zombie else 0.0)
			c_poit.x += clampf(cap_r, -1.2, 1.2) * 0.25
		var f_p := 1.5 if zombie else 2.6
		var z_p := 0.45 if zombie else 0.8
		if _action != "":
			f_p = 4.0
			z_p = 0.75
		var poit := _r_poit.pas(c_poit, f_p, z_p, dt)
		# La tête est entraînée par le buste : chez le zombie elle ballotte, chez le survivant elle reste stable.
		var suit := 0.8 if zombie else 0.25
		c_tete.x += poit.x * suit
		c_tete.y += (poit.y - float(pp[0].y)) * suit
		c_tete.z += poit.z * suit
		var tete := _r_tete.pas(c_tete, 1.3 if zombie else 3.0, 0.35 if zombie else 0.85, dt)
		b_poit = _angles(Vector3(_cap + poit.x, poit.y, poit.z))
		b_tete = _angles(Vector3(_cap + tete.x, tete.y, tete.z))

	var b_ventre := b_bassin.slerp(b_poit, 0.5)
	var b_cou := b_poit.slerp(b_tete, 0.5)
	var ventre := bassin + b_bassin * Vector3(0, float(_m["ventre"]), 0)
	var poitrine := ventre + b_ventre * Vector3(0, float(_m["poitrine"]), 0)
	var cou := poitrine + b_poit * Vector3(0, float(_m["cou"]), 0)
	var tete_p := cou + b_cou * Vector3(0, float(_m["tete"]), 0)
	_os[M.BASSIN] = Transform3D(b_bassin, bassin)
	_os[M.VENTRE] = Transform3D(b_ventre, ventre)
	_os[M.POITRINE] = Transform3D(b_poit, poitrine)
	_os[M.COU] = Transform3D(b_cou, cou)
	_os[M.TETE] = Transform3D(b_tete, tete_p)
	_maj_visage(dt, b_tete, tete_p)

	# Jambes : cinématique inverse à deux os, du bassin vers la cheville.
	for k in 2:
		var p := _pieds[k]
		var hanche := bassin + b_bassin * Vector3(p.cote * hx, -hb, 0.0)
		var c: Vector3 = chev[k]
		var dist := hanche.distance_to(c)
		var lmax := jambe * 0.9995
		if dist > lmax:
			# Hors de portée (chute, bousculade) : le pied est traîné.
			c = hanche + (c - hanche) / dist * lmax
			if _chute or not p.en_vol:
				p.pos += c - chev[k]
				p.pos.y = maxf(p.pos.y, _sol(p.pos.x, p.pos.z))
				c = _cheville(p)
		if _chute:
			var cible_t := 1.05 if k == 0 else 0.25
			var cible_l := _cap - p.cote * (0.75 if k == 0 else 0.3)
			var av_chute := smoothstep(0.3, 1.0, alpha_chute)
			p.tangage = move_toward(p.tangage, cible_t * av_chute, 2.5 * dt)
			p.lacet = lerp_angle(p.lacet, cible_l, minf(1.0, 2.0 * dt) * av_chute)
			if k == 0 and av_chute > 0.0:
				# La jambe gauche se détend : le pied glisse jusqu'à ce qu'elle soit allongée.
				var loin := hanche - _chute_dir * jambe * 1.1
				loin.y = _sol(loin.x, loin.z)
				p.pos = p.pos.lerp(loin, minf(1.0, 3.5 * dt) * av_chute)
			c = _cheville(p)
			var d2 := hanche.distance_to(c)
			if d2 > lmax:
				c = hanche + (c - hanche) / d2 * lmax
		var f := Vector3(-sin(p.lacet), 0.0, -cos(p.lacet))
		var pole: Vector3 = f * 0.6 + (-b_bassin.z) * 0.5 + b_bassin.x * p.cote * (0.2 if zombie else 0.1)
		if _chute:
			pole = pole.lerp(Vector3.UP + av * 0.3, smoothstep(0.3, 1.2, alpha_chute))
		_pole_genou[k] = pole
		var genou := _ik(hanche, c, float(_m["cuisse"]), float(_m["tibia"]), pole)
		_os[M.CUISSE_G + k] = Transform3D(M.base(genou - hanche, pole), hanche)
		_os[M.TIBIA_G + k] = Transform3D(M.base(c - genou, pole), genou)
		_os[M.PIED_G + k] = Transform3D(_base_pied(p), c)
		var cle := "g" if k == 0 else "d"
		var bpied := _base_pied(p)
		var fp: Vector3 = -bpied.z
		var up: Vector3 = bpied.y
		_dbg["hanche_" + cle] = hanche
		_dbg["genou_" + cle] = genou
		_dbg["cheville_" + cle] = c
		_dbg["talon_" + cle] = c - fp * float(_m["talon"]) - up * float(_m["cheville"])
		_dbg["pointe_" + cle] = c + fp * float(_m["pointe"]) - up * float(_m["cheville"])
		_dbg["pose_" + cle] = not p.en_vol
		_dbg["tangage_" + cle] = p.tangage
		_dbg["etire_" + cle] = dist / jambe
	_dbg["bassin"] = bassin
	_dbg["poitrine"] = poitrine
	_dbg["tete"] = tete_p + b_tete * Vector3(0, 0.075, 0)
	_dbg["phase"] = _phase
	_dbg["marche"] = _marche

	_maj_bras(dt, b_poit, poitrine)


func _ik(a: Vector3, c: Vector3, l1: float, l2: float, pole: Vector3) -> Vector3:
	var ac := c - a
	var long := ac.length()
	if long < 0.0001:
		return a + pole.normalized() * l1
	var dir := ac / long
	var d := clampf(long, absf(l1 - l2) + 0.001, l1 + l2 - 0.0005)
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(l1 * l1 - x * x, 0.0))
	var perp := pole - dir * pole.dot(dir)
	if perp.length() < 0.0001:
		perp = dir.cross(Vector3.RIGHT)
	return a + dir * x + perp.normalized() * h


# --- Visage ---

var _r_machoire := Ressort.new()
var _clin_attente := 1.0    # temps avant le prochain clignement
var _clin := 0.0            # temps restant du clignement en cours
var _yeux := Vector2.ZERO   # direction du regard, de -1 à 1 (droite, haut)
var _yeux_cible := Vector2.ZERO
var _yeux_attente := 0.0
var _hasard_visage := RandomNumberGenerator.new()
var _visage_ecrit := Vector4(-1.0, 0.0, 0.0, 0.0)


## La mâchoire, les paupières et le regard. Le mort ne cligne pas et fixe ; sa mâchoire pend,
## s'ouvre quand il chasse et claque quand il frappe. Le vivant cligne, regarde autour de lui,
## serre les yeux sous le coup et ouvre la bouche dans l'effort.
func _maj_visage(dt: float, b_tete: Basis, tete_p: Vector3) -> void:
	var zombie := type == "zombie"
	var repos_m := 0.0
	if zombie:
		var chasse := clampf((_vitesse - 0.42) / 1.4, 0.0, 1.0)
		repos_m = 0.07 + 0.05 * _bruit(_t * 0.8, 9.0) + 0.15 * chasse * (0.7 + 0.3 * _bruit(_t * 2.3, 10.0))
		if _chute:
			repos_m = 0.3
	else:
		repos_m = 0.05 * clampf((_vitesse - 2.0) / 2.0, 0.0, 1.0) * (1.0 + _bruit(_t * 3.0, 9.0))   # souffle court
		if _chute:
			repos_m = 0.15
	var ouverture := clampf(_r_machoire.pas(_piste("machoire", Vector3(repos_m, 0, 0)).x, 5.0, 0.6, dt), 0.0, 0.45)
	var pivot: Vector3 = _fab.repos[M.MACHOIRE].origin - _fab.repos[M.TETE].origin
	_os[M.MACHOIRE] = Transform3D(b_tete * Basis(Vector3.RIGHT, -ouverture), tete_p + b_tete * pivot)

	var ferme := 0.0
	if zombie:
		if _chute:
			ferme = 0.35 * smoothstep(0.5, 1.6, _ta)
	else:
		_clin_attente -= dt
		if _clin_attente <= 0.0:
			_clin = 0.16
			_clin_attente = _hasard_visage.randf_range(1.6, 6.0)
		if _clin > 0.0:
			_clin = maxf(0.0, _clin - dt)
			ferme = sin(PI * (1.0 - _clin / 0.16))
		ferme = maxf(ferme, _piste("yeux").x)
		if _chute:
			ferme = maxf(ferme, 0.8 * smoothstep(0.3, 1.3, _ta))

	# Le regard précède la tête : les yeux vont d'un coup vers ce qui les attire.
	_yeux_attente -= dt
	if _regarde:
		var vers := (b_tete.inverse() * (_regard - (tete_p + b_tete * Vector3(0, 0.09, 0)))).normalized()
		_yeux_cible = Vector2(clampf(vers.x * 1.6, -1.0, 1.0), clampf(vers.y * 1.6, -1.0, 1.0))
	elif _yeux_attente <= 0.0:
		_yeux_attente = _hasard_visage.randf_range(2.0, 6.0) if zombie else _hasard_visage.randf_range(0.4, 2.4)
		var large := 0.25 if zombie else 0.65
		_yeux_cible = Vector2(_hasard_visage.randf_range(-large, large), _hasard_visage.randf_range(-0.3, 0.2) * large * 2.0)
		if _action != "" and not zombie:
			_yeux_cible = Vector2.ZERO
	_yeux = _yeux.lerp(_yeux_cible, minf(1.0, (2.0 if zombie else 22.0) * dt))
	var v := Vector4(ferme, ouverture, _yeux.x, _yeux.y)
	if not v.is_equal_approx(_visage_ecrit):
		_visage_ecrit = v
		_fab.corps.set_instance_shader_parameter("visage", v)


# --- Bras ---

func _maj_bras(dt: float, b_poit: Basis, poitrine: Vector3) -> void:
	var ep: Vector3 = _m["epaule"]
	var lb: float = _m["bras"]
	var la: float = _m["avant"]
	var epaules: Array[Vector3] = [poitrine + b_poit * Vector3(-ep.x, ep.y, 0), poitrine + b_poit * Vector3(ep.x, ep.y, 0)]
	if type == "survivant" and not _chute:
		# Les deux mains tiennent la batte ; elle suit le buste avec un léger retard.
		var cap_course := clampf((_vitesse - 1.25) / 2.1, 0.0, 1.0)
		var k_base := Vector3(0.06, -0.21, -0.25).lerp(Vector3(0.1, -0.2, -0.22), cap_course)
		var d_base := Vector3(0.42, 0.88, -0.08).lerp(Vector3(0.75, 0.55, -0.3), cap_course)
		var kk := _piste("batte_k", k_base)
		var dd := _piste("batte_d", d_base).normalized()
		var raide := 7.0 if _action == "" else 14.0
		if not _mou_pret:
			_r_batte_k.x = poitrine + b_poit * kk
			_r_batte_d.x = b_poit * dd
			_mou_pret = true
		var pommeau := _r_batte_k.pas(poitrine + b_poit * kk, raide, 0.8, dt)
		# La batte ne peut pas s'éloigner du buste plus que les bras ne le permettent.
		var rel := pommeau - (poitrine + b_poit * kk)
		if rel.length() > 0.05:
			pommeau = poitrine + b_poit * kk + rel.normalized() * 0.05
			_r_batte_k.x = pommeau
		var axe := _r_batte_d.pas(b_poit * dd, raide, 0.75, dt).normalized()
		_os[M.BATTE] = Transform3D(M.base(axe, b_poit.z), pommeau)
		_dbg["batte_bout"] = pommeau + axe * float(_m["batte"])
		for k in 2:
			var cote := -1.0 if k == 0 else 1.0
			var prise := pommeau + axe * (0.07 if k == 0 else 0.17)
			var vers := (prise - epaules[k]).normalized()
			var doigts := vers - axe * vers.dot(axe)
			doigts = doigts.normalized() if doigts.length() > 0.01 else b_poit.z * -1.0
			var poignet := prise - doigts * 0.05
			var pole: Vector3 = b_poit * Vector3(cote * 0.7, -1.0, 0.45)
			var coude := _ik(epaules[k], poignet, lb, la, pole)
			var portee := epaules[k].distance_to(poignet)
			if portee > lb + la - 0.001:
				poignet = epaules[k] + (poignet - epaules[k]) / portee * (lb + la - 0.001)
			_os[M.BRAS_G + k] = Transform3D(M.base(coude - epaules[k], pole), epaules[k])
			_os[M.AVANT_G + k] = Transform3D(M.base(poignet - coude, pole), coude)
			_os[M.MAIN_G + k] = Transform3D(M.base(doigts, axe), poignet)
			_dbg["main_" + ("g" if k == 0 else "d")] = prise.distance_to(poignet + doigts * 0.05)
		return

	# Zombie : un bras ballant, l'autre crispé (ou tendu vers sa proie).
	if not _mou_pret:
		for k in 2:
			var d0 := (b_poit * Vector3((-1.0 if k == 0 else 1.0) * 0.1, -1.0, -0.05)).normalized()
			_coude[k] = epaules[k] + d0 * lb
			_coude_av[k] = _coude[k]
			_poignet[k] = _coude[k] + d0 * la
			_poignet_av[k] = _poignet[k]
		_mou_pret = true
	for k in 2:
		var cote := -1.0 if k == 0 else 1.0
		var pole: Vector3 = b_poit * Vector3(cote * 0.6, -0.5, 1.0)
		if _mou[k]:
			_verlet(k, epaules[k], dt, b_poit, poitrine)
			var coude: Vector3 = _coude[k]
			var poignet: Vector3 = _poignet[k]
			_os[M.BRAS_G + k] = Transform3D(M.base(coude - epaules[k], b_poit.z), epaules[k])
			_os[M.AVANT_G + k] = Transform3D(M.base(poignet - coude, b_poit.z), coude)
			_os[M.MAIN_G + k] = Transform3D(M.base(poignet - coude, b_poit.z), poignet)
			if type == "survivant" and k == 1:
				# La batte reste dans la main droite, le long du sol.
				var axe_b := (poignet - coude).normalized()
				_os[M.BATTE] = Transform3D(M.base(axe_b, Vector3.UP), poignet - axe_b * 0.1)
		else:
			var chasse := clampf((_vitesse - 0.42) / 1.4, 0.0, 1.0)
			var base_m := Vector3(0.16, -0.2, -0.2).lerp(Vector3(0.1, 0.12, -0.5), chasse)
			base_m += Vector3(0.02 * _bruit(_t * 1.3, 5.0), 0.03 * _bruit(_t * 1.1, 6.0), 0.0)
			var cible := poitrine + b_poit * _piste("main_d", base_m)
			if not _main_pret:
				_r_main.x = cible
				_main_pret = true
			var poignet := _r_main.pas(cible, 3.0 if _action == "" else 9.0, 0.55, dt)
			var portee := epaules[k].distance_to(poignet)
			if portee > lb + la - 0.002:
				poignet = epaules[k] + (poignet - epaules[k]) / portee * (lb + la - 0.002)
			var coude := _ik(epaules[k], poignet, lb, la, pole)
			var av_bras := (poignet - coude).normalized()
			var doigts := (av_bras + Vector3.DOWN * 0.7).normalized()   # main qui pend au bout du poignet
			_os[M.BRAS_G + k] = Transform3D(M.base(coude - epaules[k], pole), epaules[k])
			_os[M.AVANT_G + k] = Transform3D(M.base(poignet - coude, pole), coude)
			_os[M.MAIN_G + k] = Transform3D(M.base(doigts, pole), poignet)
			_coude[k] = coude
			_coude_av[k] = coude
			_poignet[k] = poignet
			_poignet_av[k] = poignet

var _main_pret := false


## Bras ballant : deux segments soumis à la pesanteur, accrochés à l'épaule.
func _verlet(k: int, epaule: Vector3, dt: float, b_poit: Basis, poitrine: Vector3) -> void:
	var lb: float = _m["bras"]
	var la: float = _m["avant"]
	var n := int(ceil(dt / 0.009))
	var h := dt / n
	var amorti := pow(0.12, h)
	var axe_a := _os[M.BASSIN].origin
	var axe_b := poitrine + b_poit * Vector3(0, 0.12, 0)
	for i in n:
		var c: Vector3 = _coude[k]
		var w: Vector3 = _poignet[k]
		var nc: Vector3 = c + (c - _coude_av[k]) * amorti + Vector3.DOWN * 9.8 * h * h
		var nw: Vector3 = w + (w - _poignet_av[k]) * amorti + Vector3.DOWN * 9.8 * h * h
		_coude_av[k] = c
		_poignet_av[k] = w
		for it in 3:
			nc = epaule + (nc - epaule).normalized() * lb
			var d := nw - nc
			nw = nc + d.normalized() * la
			# Ne traverse ni le tronc ni le sol.
			nc = _hors_tronc(nc, axe_a, axe_b, 0.19)
			nw = _hors_tronc(nw, axe_a, axe_b, 0.2)
			nc.y = maxf(nc.y, _sol(nc.x, nc.z) + 0.05)
			nw.y = maxf(nw.y, _sol(nw.x, nw.z) + 0.035)
		nc = epaule + (nc - epaule).normalized() * lb
		nw = nc + (nw - nc).normalized() * la
		_coude[k] = nc
		_poignet[k] = nw


func _hors_tronc(p: Vector3, a: Vector3, b: Vector3, r: float) -> Vector3:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
	var proche := a + ab * t
	var d := p - proche
	var l := d.length()
	if l < r and l > 0.0001:
		return proche + d / l * r
	return p


# --- Écriture dans le squelette ---

func _ecrire() -> void:
	global_position = _pos
	rotation = Vector3(0, _cap, 0)
	var inv := Transform3D(Basis(Vector3.UP, _cap), _pos).affine_inverse()
	for k in _os.size():
		var loc := inv * _os[k]
		_sq.set_bone_pose_position(k, loc.origin)
		_sq.set_bone_pose_rotation(k, loc.basis.orthonormalized().get_rotation_quaternion())
	if type == "survivant":
		_sq.set_bone_pose_scale(M.BATTE, Vector3.ONE if batte_visible else Vector3.ONE * 0.001)
	if _tete_faite != tete_stade + (10 if casque else 0) + (20 if champignon else 0):
		_maj_tete()
	if tete_stade >= 3:
		_sq.set_bone_pose_scale(_sq.find_bone("tete"), Vector3(1.12, 0.74, 1.06))


# --- Actions ---

## Valeur d'une piste de l'action en cours (courbe lisse passant par les clés).
func _piste(nom: String, defaut := Vector3.ZERO) -> Vector3:
	if _action == "" or not _act["pistes"].has(nom):
		return defaut
	var cles: Array = _act["pistes"][nom]
	var n := cles.size()
	var t := _ta
	var val := func(i: int) -> Vector3:
		var v = cles[i][1]
		return defaut if v == null else v
	if t <= float(cles[0][0]):
		return val.call(0)
	if t >= float(cles[n - 1][0]):
		return val.call(n - 1)
	var i := 0
	while i < n - 2 and t > float(cles[i + 1][0]):
		i += 1
	var t0: float = cles[i][0]
	var t1: float = cles[i + 1][0]
	var p0: Vector3 = val.call(i)
	var p1: Vector3 = val.call(i + 1)
	var m0 := Vector3.ZERO
	var m1 := Vector3.ZERO
	if i > 0:
		m0 = (p1 - val.call(i - 1)) / (t1 - float(cles[i - 1][0]))
	if i < n - 2:
		m1 = (val.call(i + 2) - p0) / (float(cles[i + 2][0]) - t0)
	var d := t1 - t0
	var s := (t - t0) / d
	var s2 := s * s
	var s3 := s2 * s
	return p0 * (2 * s3 - 3 * s2 + 1) + m0 * d * (s3 - 2 * s2 + s) + p1 * (-2 * s3 + 3 * s2) + m1 * d * (s3 - s2)


func _maj_action(dt: float) -> void:
	if _action == "":
		return
	_ta += dt
	var evts: Array = _act.get("evts", [])
	while _evt < evts.size() and _ta >= float(evts[_evt][0]):
		var e: Array = evts[_evt]
		_evt += 1
		match e[1]:
			"impact":
				impact.emit()
			"pied":
				var p := _pieds[int(e[2])]
				p.decal = e[3]
				if not p.en_vol and not _marche:
					_decoller(p, true, 0.0, 0.05, float(e[4]))
	# Bousculade : le corps est déplacé, les pieds rattrapent.
	if _act["pistes"].has("pousse") and not _chute and not pilote:
		var x := _piste("pousse").x
		_pos += _coup_monde * (x - _pousse_av)
		_pousse_av = x
	if _act["pistes"].has("avance") and not _chute and not pilote:
		var x2 := _piste("avance").x
		_pos += _avant() * (x2 - _pousse_av)
		_pousse_av = x2
	if _ta >= float(_act["duree"]):
		var nom := _action
		if nom == "chute":
			mort = true
			_ta = float(_act["duree"])
			if not _fini_emis:
				_fini_emis = true
				action_finie.emit(nom)
			return
		_action = ""
		for p in _pieds:
			p.decal = Vector2.ZERO
		action_finie.emit(nom)

var _fini_emis := false


func _definir_action(nom: String) -> Dictionary:
	var z := Vector3.ZERO
	if nom == "frappe" and type == "survivant":
		# Coup de batte de droitier : armer à droite, les hanches partent avant les épaules,
		# la batte fouette à l'horizontale, puis accompagne et revient.
		return {"duree": 1.45, "pistes": {
			"bassin_rot": [[0.0, z], [0.3, Vector3(-0.3, 0.0, 0.0)], [0.4, Vector3(-0.2, 0.03, 0.0)], [0.5, Vector3(0.4, 0.06, 0.0)], [0.7, Vector3(0.5, 0.05, 0.0)], [1.0, Vector3(0.2, 0.0, 0.0)], [1.45, z]],
			"bassin_pos": [[0.0, z], [0.3, Vector3(0.05, -0.04, -0.07)], [0.5, Vector3(-0.03, -0.07, 0.1)], [0.7, Vector3(-0.05, -0.05, 0.12)], [1.45, z]],
			"poitrine_rot": [[0.0, z], [0.32, Vector3(-0.85, -0.02, 0.05)], [0.42, Vector3(-0.7, 0.05, 0.0)], [0.5, Vector3(0.35, 0.16, -0.05)], [0.62, Vector3(0.95, 0.14, -0.08)], [0.85, Vector3(1.0, 0.1, -0.05)], [1.15, Vector3(0.3, 0.03, 0.0)], [1.45, z]],
			"tete_rot": [[0.0, z], [0.3, Vector3(0.0, 0.05, 0.0)], [0.6, Vector3(0.1, 0.1, 0.0)], [1.45, z]],
			"batte_k": [[0.0, null], [0.32, Vector3(0.2, 0.06, -0.14)], [0.42, Vector3(0.2, 0.04, -0.18)], [0.5, Vector3(0.04, -0.04, -0.4)], [0.62, Vector3(-0.16, 0.0, -0.3)], [0.85, Vector3(-0.2, 0.04, -0.2)], [1.15, Vector3(-0.04, -0.14, -0.24)], [1.45, null]],
			"machoire": [[0.0, null], [0.3, Vector3(0.02, 0, 0)], [0.46, Vector3(0.2, 0, 0)], [0.7, Vector3(0.12, 0, 0)], [1.1, Vector3(0.03, 0, 0)], [1.45, null]],
			"yeux": [[0.0, z], [0.42, z], [0.5, Vector3(0.45, 0, 0)], [0.75, Vector3(0.2, 0, 0)], [1.0, z]],
			"batte_d": [[0.0, null], [0.32, Vector3(0.25, 0.8, 0.55)], [0.42, Vector3(0.6, 0.5, 0.62)], [0.5, Vector3(0.3, 0.12, -0.95)], [0.62, Vector3(-0.85, 0.2, -0.3)], [0.85, Vector3(-0.7, 0.45, 0.55)], [1.15, Vector3(-0.1, 0.9, 0.2)], [1.45, null]],
		}, "evts": [[0.2, "pied", 0, Vector2(-0.03, 0.3), 0.22], [0.5, "impact"], [0.95, "pied", 0, Vector2.ZERO, 0.3]]}
	if nom == "frappe":
		# Zombie : le bras droit se lève et s'abat en travers, tout le buste part avec.
		return {"duree": 1.5, "pistes": {
			"bassin_rot": [[0.0, z], [0.35, Vector3(-0.15, -0.05, 0.0)], [0.55, Vector3(0.25, 0.1, 0.0)], [1.5, z]],
			"bassin_pos": [[0.0, z], [0.35, Vector3(0.0, 0.0, -0.05)], [0.55, Vector3(0.0, -0.06, 0.12)], [0.9, Vector3(0.0, -0.04, 0.05)], [1.5, z]],
			"poitrine_rot": [[0.0, z], [0.35, Vector3(-0.5, -0.3, 0.1)], [0.52, Vector3(0.4, 0.3, -0.15)], [0.75, Vector3(0.55, 0.38, -0.2)], [1.1, Vector3(0.15, 0.1, 0.0)], [1.5, z]],
			"tete_rot": [[0.0, z], [0.35, Vector3(0.0, -0.3, 0.0)], [0.55, Vector3(0.0, 0.1, 0.0)], [1.5, z]],
			"main_d": [[0.0, null], [0.35, Vector3(0.36, 0.34, 0.02)], [0.52, Vector3(0.0, 0.1, -0.58)], [0.72, Vector3(-0.26, -0.28, -0.3)], [1.1, Vector3(0.05, -0.3, -0.2)], [1.5, null]],
			"avance": [[0.0, z], [0.3, z], [0.56, Vector3(0.22, 0, 0)], [1.5, Vector3(0.22, 0, 0)]],
			# La gueule s'ouvre en grand pendant que le bras se lève, et claque quand le coup tombe.
			"machoire": [[0.0, null], [0.2, Vector3(0.3, 0, 0)], [0.42, Vector3(0.42, 0, 0)], [0.55, Vector3(0.03, 0, 0)], [0.8, Vector3(0.22, 0, 0)], [1.5, null]],
		}, "evts": [[0.3, "pied", 1, Vector2(0.0, 0.2), 0.2], [0.52, "impact"], [0.9, "pied", 1, Vector2.ZERO, 0.3]]}
	if nom == "encaisse":
		return {"duree": 1.25 if type == "zombie" else 1.0, "pistes": {
			"choc": [[0.0, z], [0.09, Vector3(1.0, 0, 0)], [0.3, Vector3(0.55, 0, 0)], [0.7, Vector3(0.15, 0, 0)], [1.0, z]],
			"pousse": [[0.0, z], [0.12, Vector3(0.16, 0, 0)], [0.45, Vector3(0.36, 0, 0)], [0.7, Vector3(0.4, 0, 0)], [1.25, Vector3(0.4, 0, 0)]],
			"bassin_pos": [[0.0, z], [0.2, Vector3(0, -0.06, 0)], [0.6, Vector3(0, -0.03, 0)], [1.0, z]],
			"tete_rot": [[0.0, z], [0.12, Vector3(0.0, -0.25, 0.0)], [0.5, Vector3(0.0, 0.1, 0.0)], [1.0, z]],
			"machoire": [[0.0, null], [0.08, Vector3(0.3, 0, 0)], [0.35, Vector3(0.2, 0, 0)], [0.9, null]],
			"yeux": [[0.0, z], [0.07, Vector3(1.0, 0, 0)], [0.32, Vector3(1.0, 0, 0)], [0.6, z]],
		}, "evts": []}
	if nom == "chute":
		# Le coup fait partir le haut du corps, les genoux cèdent, le bassin tombe en arrière,
		# puis le dos, puis la tête. Un genou reste relevé, l'autre jambe s'allonge.
		return {"duree": 2.6, "fige": true, "pistes": {
			"c_mix": [[0.0, z], [0.12, Vector3(0.0, 0, 0)], [0.45, Vector3(1.0, 0, 0)], [2.6, Vector3(1.0, 0, 0)]],
			"c_dist": [[0.0, z], [0.2, Vector3(0.06, 0, 0)], [0.5, Vector3(0.24, 0, 0)], [0.8, Vector3(0.5, 0, 0)], [1.05, Vector3(0.6, 0, 0)], [1.4, Vector3(0.63, 0, 0)], [2.6, Vector3(0.63, 0, 0)]],
			"c_haut": [[0.0, Vector3(0.9, 0, 0)], [0.45, Vector3(0.74, 0, 0)], [0.68, Vector3(0.42, 0, 0)], [0.88, Vector3(0.16, 0, 0)], [1.0, Vector3(0.125, 0, 0)], [1.12, Vector3(0.14, 0, 0)], [1.3, Vector3(0.125, 0, 0)], [2.6, Vector3(0.125, 0, 0)]],
			"c_angles": [[0.0, z], [0.15, Vector3(0.1, 0.38, 0.5)], [0.45, Vector3(0.3, 0.2, 0.15)], [0.7, Vector3(0.62, 0.35, 0.3)], [0.9, Vector3(0.95, 0.75, 0.6)], [1.1, Vector3(1.3, 1.25, 1.0)], [1.28, Vector3(1.5, 1.56, 1.45)], [1.4, Vector3(1.52, 1.52, 1.62)], [1.6, Vector3(1.52, 1.54, 1.55)], [2.6, Vector3(1.52, 1.54, 1.55)]],
			"c_torsion": [[0.0, z], [0.3, Vector3(0.05, 0.2, 0.3)], [0.9, Vector3(0.2, 0.35, 0.3)], [1.3, Vector3(0.3, 0.3, 0.55)], [1.7, Vector3(0.3, 0.28, 0.75)], [2.6, Vector3(0.3, 0.28, 0.75)]],
		}, "evts": []}
	return {}


# --- Dégâts à la tête ---

var _tete_faite := 0
var _plaies_tete: Node3D


## Montre le crâne qui s'abîme : une plaie sombre qui grandit, du sang qui coule sur le visage,
## puis la boîte crânienne qui s'affaisse. Les pièces suivent l'os de la tête.
func _maj_tete() -> void:
	_tete_faite = tete_stade + (10 if casque else 0) + (20 if champignon else 0)
	if _sq == null:
		return
	if _plaies_tete == null:
		var attache := BoneAttachment3D.new()
		attache.bone_name = "tete"
		_sq.add_child(attache)
		_plaies_tete = Node3D.new()
		attache.add_child(_plaies_tete)
		var sang := StandardMaterial3D.new()
		sang.albedo_color = Color(0.2, 0.015, 0.012)
		sang.roughness = 0.35
		var chair := StandardMaterial3D.new()
		chair.albedo_color = Color(0.32, 0.06, 0.05)
		chair.roughness = 0.7
		# [stade minimal, centre, taille, matière] dans le repère de la tête (crâne vers +y, visage vers -z).
		var pieces := [
			[1, Vector3(0.045, 0.15, -0.02), Vector3(0.11, 0.05, 0.11), chair],
			[1, Vector3(0.07, 0.09, -0.085), Vector3(0.03, 0.11, 0.02), sang],
			[2, Vector3(-0.01, 0.155, 0.0), Vector3(0.17, 0.06, 0.16), chair],
			[2, Vector3(0.0, 0.06, -0.098), Vector3(0.1, 0.16, 0.02), sang],
			[2, Vector3(-0.085, 0.08, 0.0), Vector3(0.02, 0.13, 0.09), sang],
			[3, Vector3(0.0, 0.13, 0.0), Vector3(0.2, 0.09, 0.2), sang],
			[3, Vector3(0.03, 0.0, -0.1), Vector3(0.13, 0.09, 0.03), chair],
		]
		var kaki := StandardMaterial3D.new()
		kaki.albedo_color = Color(0.16, 0.19, 0.12)
		kaki.roughness = 0.6
		kaki.metallic = 0.3
		var pale := StandardMaterial3D.new()
		pale.albedo_color = Color(0.72, 0.64, 0.46)
		pale.roughness = 0.9
		# Stade 10 : le casque. Stade 20 : les excroissances du claqueur, qui lui mangent le visage.
		pieces.append([10, Vector3(0.0, 0.135, 0.01), Vector3(0.25, 0.2, 0.28), kaki])
		pieces.append([10, Vector3(0.0, 0.085, 0.0), Vector3(0.27, 0.05, 0.3), kaki])
		for lobe: Array in [[0.0, 0.16, -0.05, 0.2], [0.07, 0.12, -0.08, 0.15], [-0.08, 0.13, -0.07, 0.16], [0.02, 0.07, -0.1, 0.13], [-0.03, 0.19, 0.03, 0.17], [0.09, 0.17, 0.02, 0.13]]:
			pieces.append([20, Vector3(lobe[0], lobe[1], lobe[2]), Vector3(lobe[3], lobe[3] * 0.8, lobe[3]), pale])
		for p: Array in pieces:
			var bille := SphereMesh.new()
			bille.radius = 0.5
			bille.height = 1.0
			bille.radial_segments = 10
			bille.rings = 5
			bille.material = p[3]
			var mi := MeshInstance3D.new()
			mi.mesh = bille
			mi.position = p[1]
			mi.scale = p[2]
			mi.set_meta("stade", p[0])
			_plaies_tete.add_child(mi)
	for mi in _plaies_tete.get_children():
		var stade := int(mi.get_meta("stade"))
		if stade == 10:
			(mi as Node3D).visible = casque
		elif stade == 20:
			(mi as Node3D).visible = champignon
		else:
			(mi as Node3D).visible = tete_stade >= stade
