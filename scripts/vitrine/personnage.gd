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
const Clips := preload("res://scripts/vitrine/clips.gd")

var type := "zombie"
var graine := 0
var sol: Callable = Callable()
var direction_coup := Vector3.ZERO
var mort := false
## Mode « piloté » (le vrai jeu) : quelqu'un d'autre impose la position et le cap à chaque image
## avec suivre() ; le personnage en déduit sa vitesse, son pas et la pose de ses pieds.
var pilote := false
var batte_visible := true
var avec_sac := true      # à régler avant d'entrer dans la scène : faux, le survivant n'a rien sur le dos
var boiterie := 0.0       # de 0 à 1 : il boite, le corps plonge à chaque appui sur la jambe droite
var penche := 0.0         # de 0 à 1 : penché en avant, les genoux fléchis (il fouille)
var assis := 0.0          # de 0 à 1 : assis (dans une voiture) : le bassin bas, un demi-mètre en arrière des pieds, sans faire de pas
var mains_levees := 0.0   # de 0 à 1 : les mains en l'air, devant une arme (clips seulement)
var accroupi := 0.0       # de 0 à 1 : accroupi (clips seulement)
var rampe := 0.0          # à 1 : il rampe à plat ventre, tiré par les bras (clips seulement)
var pas_faits := 0        # combien de fois un pied s'est posé (clips seulement) : le jeu en tire le bruit des pas
var arme := ""            # ce qu'il tient en main droite : "" (rien, ou la batte sculptée), "objet", "feu" (clips seulement)
var couche := false       # endormi sur le dos (clips seulement ; sans eux, voir coucher)
var mains := ""           # assis : "cuisses" (les mains posées sur les cuisses) ou "volant" (elles le tiennent) ; "" : sur la batte
var volant := Transform3D.IDENTITY    # … le repère du volant dans le monde (x à droite, y vers le haut du cercle)
## Vrai : le corps tombe pour de bon (scripts/chute.gd), sa pose vient du moteur physique et
## le personnage ne calcule plus rien, jusqu'à relever().
var desarticule := false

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
	_fab.construire(type, graine, avec_sac)
	_m = _fab.m
	_sq = _fab.squelette
	add_child(_sq)
	_os.resize(M.NOMS.size())
	_clips = Clips.disponible()
	if _clips:
		_cl_pose = Clips.Pose.new()
		_cl_autre = Clips.Pose.new()
		_cl_trois = Clips.Pose.new()
		_cl_avant = Clips.Pose.new()
		_cl_phase = fposmod(float(graine) * 0.37, 1.0)
	_pieds[0].cote = -1.0
	_pieds[1].cote = 1.0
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
	if _clips and depart > 0.0:
		# "depart" est compté sur l'ancien geste : on garde le même délai avant l'impact.
		_ta = maxf(0.0, float(a.get("impact", 0.0)) - maxf(0.0, float(a.get("ancien", 0.0)) - depart))
	_cl_act = 0.0
	if _clips:
		_fondre({"frappe": 0.08, "leve": 0.35, "chute": 0.2}.get(action, 0.12))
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
	if mort or _chute or desarticule:
		return
	direction_coup = Vector3.ZERO
	jouer("chute")
	_cl_fondu = 0.0
	_ta = float(_act["duree"])
	for i in 50:
		_calculer(0.04)


## Remet debout un personnage tombé (réapparition).
func relever(ou: Vector3, cap_impose: float) -> void:
	if _clips and (_chute or desarticule):
		# Il part de la pose où il gît, vue depuis sa nouvelle place.
		_pos = ou
		_cap = cap_impose
		_fondre(0.45)
	desarticule = false
	mort = false
	_chute = false
	_action = ""
	_fini_emis = false
	_sq.transform = Transform3D.IDENTITY
	_mou[0] = type == "zombie"
	_mou[1] = false
	_main_pret = false
	for p in _pieds:
		p.decal = Vector2.ZERO
	_suivi_pos = ou
	_suivi_cap = cap_impose
	_y_pilote = ou.y
	placer(ou, cap_impose)


## Traîne un corps tombé sans le relever (un mort qui rampe) : "m" est le déplacement, dans le
## monde, à appliquer au corps tel qu'il est tombé.
func trainer(m: Transform3D) -> void:
	var ici := Transform3D(Basis(Vector3.UP, _cap), _pos)
	_sq.transform = ici.affine_inverse() * m * ici


## Les poses de tous les os dans le monde (dans l'ordre de perso_maillage.NOMS) : la chute les
## lit pour bâtir le pantin, puis les écrit à chaque image et appelle rafraichir().
func os() -> Array[Transform3D]:
	return _os


func rafraichir() -> void:
	_ecrire()


func position_sol() -> Vector3:
	return _pos


func cap() -> float:
	return _cap


func vitesse() -> float:
	return _vitesse


func en_action() -> bool:
	return _action != ""


## Pose d'un os dans le monde ("poitrine", "main_g", "batte"…) : le jeu y accroche ce que porte
## le personnage.
func os_monde(nom: String) -> Transform3D:
	var k := M.NOMS.find(nom)
	return _os[k] if k >= 0 and k < _os.size() else global_transform


## Points du corps dans le monde, pour le banc d'essai et la mise en scène.
func points() -> Dictionary:
	return _dbg


# --- Boucle ---

func _process(delta: float) -> void:
	var dt := minf(delta, 0.05)
	if dt <= 0.0 or desarticule:
		return
	_calculer(dt)


func _calculer(dt: float) -> void:
	_t += dt
	if _clips:
		if dt > 0.0:
			_maj_action(dt)
			if not _chute:
				_maj_deplacement(dt)
		_maj_clips(dt)
		_ecrire()
		return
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
	if assis > 0.0:
		# Assis : il est emporté tel quel, les pieds posés devant lui. Aucun pas, quelle que soit la vitesse.
		_r_main.x += _suivi_pos - _pos
		_y_pilote = _suivi_pos.y
		_pos = _suivi_pos
		_cap = _suivi_cap
		_cap_voulu = _cap
		_vel = Vector3.ZERO
		_vitesse = 0.0
		_accel = 0.0
		_marche = false
		for p in _pieds:
			p.pos = _repos_pied(p)
			p.lacet = _cap - p.cote * float(_dem["ouv"])
			p.tangage = 0.0
			p.en_vol = false
		return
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
	if penche > 0.0:
		a_poit.y += 0.55 * penche
		a_tete.y += 0.2 * penche
		d_bassin.y -= 0.14 * penche
	if assis > 0.0:
		# Les fesses au niveau du siège, en arrière des pieds ; le dos contre le dossier.
		d_bassin.y -= 0.6 * assis
		d_bassin.z -= 0.5 * assis
		a_poit.y -= 0.1 * assis
	if boiterie > 0.0 and _marche:
		# La jambe droite ne porte pas : dès qu'elle est seule au sol, le corps s'affaisse dessus.
		var appui := pd * (1.0 - pg) * boiterie
		d_bassin.y -= 0.07 * appui
		a_poit.z += 0.16 * appui
		a_poit.y += 0.1 * appui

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


# --- Bras ---

func _maj_bras(dt: float, b_poit: Basis, poitrine: Vector3) -> void:
	var ep: Vector3 = _m["epaule"]
	var lb: float = _m["bras"]
	var la: float = _m["avant"]
	var epaules: Array[Vector3] = [poitrine + b_poit * Vector3(-ep.x, ep.y, 0), poitrine + b_poit * Vector3(ep.x, ep.y, 0)]
	if type == "survivant" and not _chute and assis > 0.0 and mains != "":
		# Assis : les mains sur le volant, ou posées sur les cuisses.
		_mou_pret = false
		_os[M.BATTE] = Transform3D(b_poit, poitrine + b_poit * Vector3(0.0, -0.2, -0.2))
		for k in 2:
			var cote := -1.0 if k == 0 else 1.0
			var prise: Vector3
			var doigts: Vector3
			var paume: Vector3
			if mains == "volant":
				prise = volant * Vector3(cote * 0.155, 0.07, 0.0)
				doigts = (volant.basis * Vector3(-cote * 0.6, 0.8, -0.3)).normalized()
				paume = volant.basis.z
			else:
				var hanche := _os[M.CUISSE_G + k].origin
				var genou := _os[M.TIBIA_G + k].origin
				doigts = (genou - hanche).normalized()
				prise = hanche.lerp(genou, 0.62) + Vector3.UP * 0.085 + b_poit.x * cote * 0.01
				paume = Vector3.UP
			var poignet := prise - doigts * 0.06
			var portee := epaules[k].distance_to(poignet)
			if portee > lb + la - 0.001:
				poignet = epaules[k] + (poignet - epaules[k]) / portee * (lb + la - 0.001)
			var pole: Vector3 = b_poit * Vector3(cote * 0.8, -1.0, 0.5)
			var coude := _ik(epaules[k], poignet, lb, la, pole)
			_os[M.BRAS_G + k] = Transform3D(M.base(coude - epaules[k], pole), epaules[k])
			_os[M.AVANT_G + k] = Transform3D(M.base(poignet - coude, pole), coude)
			_os[M.MAIN_G + k] = Transform3D(M.base(doigts, paume), poignet)
		return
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
	if _clips:
		return _action_clip(nom)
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
		}, "evts": [[0.3, "pied", 1, Vector2(0.0, 0.2), 0.2], [0.52, "impact"], [0.9, "pied", 1, Vector2.ZERO, 0.3]]}
	if nom == "encaisse":
		return {"duree": 1.25 if type == "zombie" else 1.0, "pistes": {
			"choc": [[0.0, z], [0.09, Vector3(1.0, 0, 0)], [0.3, Vector3(0.55, 0, 0)], [0.7, Vector3(0.15, 0, 0)], [1.0, z]],
			"pousse": [[0.0, z], [0.12, Vector3(0.16, 0, 0)], [0.45, Vector3(0.36, 0, 0)], [0.7, Vector3(0.4, 0, 0)], [1.25, Vector3(0.4, 0, 0)]],
			"bassin_pos": [[0.0, z], [0.2, Vector3(0, -0.06, 0)], [0.6, Vector3(0, -0.03, 0)], [1.0, z]],
			"tete_rot": [[0.0, z], [0.12, Vector3(0.0, -0.25, 0.0)], [0.5, Vector3(0.0, 0.1, 0.0)], [1.0, z]],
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


# --- Animation par clips (scripts/vitrine/clips.gd) ---
#
# Les jambes jouent une boucle (sur place, marche, course) dont l'avance suit la distance
# parcourue : le pied posé ne glisse pas. Un geste (coup, encaissement) se joue par-dessus,
# sur tout le corps à l'arrêt, sur le haut du corps seulement en marchant.

var _clips := false
var _cl_pose: Clips.Pose
var _cl_autre: Clips.Pose
var _cl_trois: Clips.Pose
var _cl_phase := 0.0       # avance dans le cycle de pas, de 0 à 1 (0 : le pied gauche se pose)
var _cl_marche := 0.0      # de 0 (sur place) à 1 (en marche)
var _cl_bas := 0.0         # de 0 (debout) à 1 (accroupi)
var _cl_act := 0.0         # poids du geste en cours
var _cl_regard := Vector2.ZERO
var _cl_coups := 0
var _cl_avant: Clips.Pose     # la pose d'où l'on vient, quand un geste en coupe un autre
var _cl_fondu := 0.0          # temps qui reste pour la quitter
var _cl_fondu_total := 0.1


func clips_actifs() -> bool:
	return _clips


## Garde la pose affichée : la suite s'y fondra pendant "duree" secondes.
func _fondre(duree: float) -> void:
	if _os[M.BASSIN].basis.determinant() < 0.5 or _os[M.BASSIN].origin.distance_to(_pos) > 3.0:
		return    # pas encore posé, ou tombé trop loin
	Clips.relever_pose(_os, Transform3D(Basis(Vector3.UP, _cap), _pos), _m, _fab.repos, _cl_avant)
	_cl_fondu = duree
	_cl_fondu_total = duree

## Prise de la main droite : l'objet tenu, dans le repère de l'os de la main (y le long des doigts).
const PRISE := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0)), Vector3(0.0, 0.08, 0.1))

## Gestes : la suite de clips [nom, vitesse de lecture], l'instant de l'impact, et celui de
## l'ancien geste calculé ("ancien") pour garder les délais du jeu.
func _action_clip(nom: String) -> Dictionary:
	var suite: Array = []
	var impact_t := -1.0
	var fige := false
	var ancien := 0.5
	var zombie := type == "zombie"
	match nom:
		"frappe":
			if zombie:
				suite = [["Zombie_Scratch", 1.25]]
				impact_t = 0.44
				ancien = 0.52
			elif batte_visible or arme == "objet":
				# Sur place : les clips "Sword_Regular" avancent d'un mètre, ils ne conviennent pas.
				_cl_coups += 1
				if _cl_coups % 3 == 0:
					suite = [["Sword_Attack", 1.25, 0.1]]
					impact_t = 0.27
				else:
					suite = [["TreeChopping_Loop", 1.0, 0.82]]    # armé d'abord, puis le coup
					impact_t = 0.3
			else:
				_cl_coups += 1
				suite = [["Punch_Cross", 1.1]] if _cl_coups % 2 == 1 else [["Punch_Jab", 1.1]]
				impact_t = 0.23 if _cl_coups % 2 == 1 else 0.15
		"encaisse":
			# Une secousse ajoutée à ce qu'il fait (voir _secousse) : Hit_Knockback est une chute.
			_cl_coups += 1
			return {"duree": 0.55, "pistes": {}, "evts": [], "secousse": true, "fige": false, "impact": 0.0, "ancien": 0.0}
		"parle":
			suite = [["Idle_Talking_Loop", 1.0]]
		"salue":
			suite = [["Yes", 1.1]]
		"bricole":
			suite = [["Interact", 0.8]]
		"saisit":
			suite = [["PickUp_Table", 0.8]]
		"cogne":
			# Le poing s'arme, puis part : l'impact tombe sur sim/gens.gd (ELAN).
			suite = [["Punch_Enter", 2.1], ["Punch_Cross", 1.1]]
			impact_t = 0.62
		"chute":
			suite = [["Death01", 1.0]]
			fige = true
		"leve":
			suite = [["LayToIdle", 1.7]]
		"ramasse":
			suite = [["PickUp_Table", 1.0]]
		"agit":
			suite = [["Interact", 1.3]]
		"boit":
			suite = [["Consume", 1.0]]
		"pousse":
			suite = [["Punch_Cross", 1.3]]
			impact_t = 0.2
		"lance":
			suite = [["OverhandThrow", 1.1]]
			impact_t = 0.35
		"tire":
			suite = [["Pistol_Shoot", 1.0]]
			impact_t = 0.05
		"recharge":
			suite = [["Pistol_Reload", 1.0]]
	var clips: Array = []
	var t := 0.0
	for e: Array in suite:
		if not Clips.a(e[0]):
			continue
		var d := Clips.duree(e[0]) / float(e[1])
		clips.append([e[0], t, float(e[1]), d, float(e[2]) if e.size() > 2 else 0.0])
		t += d
	if clips.is_empty():
		return {}
	var evts: Array = []
	if impact_t >= 0.0:
		evts.append([impact_t, "impact"])
	return {"duree": t, "pistes": {}, "evts": evts, "clips": clips, "fige": fige, "impact": maxf(impact_t, 0.0), "ancien": ancien}


const BAS := [M.BASSIN, M.CUISSE_G, M.CUISSE_D, M.TIBIA_G, M.TIBIA_D, M.PIED_G, M.PIED_D]


## Un coup reçu : le buste plie dans le sens du coup, la tête suit avec un temps de retard, les
## bras s'ouvrent. S'ajoute à la pose, debout comme en marche : il ne tombe pas.
func _secousse(p: Clips.Pose, hh: float) -> void:
	var f := smoothstep(0.0, 0.07, _ta) * (1.0 - smoothstep(0.12, 0.55, _ta))
	var tete := smoothstep(0.03, 0.13, _ta) * (1.0 - smoothstep(0.18, 0.55, _ta))
	var sens := Vector3(_coup_local.x, 0.0, -_coup_local.y)
	if sens.length() < 0.1:
		sens = Vector3.BACK
	var axe := Vector3.UP.cross(sens).normalized()
	var vrille := 0.3 if _cl_coups % 2 == 0 else -0.3
	var ventre := Quaternion(axe, 0.22 * f) * Quaternion(Vector3.UP, vrille * 0.4 * f)
	var buste := Quaternion(axe, 0.5 * f) * Quaternion(Vector3.UP, vrille * f)
	var crane := Quaternion(axe, 0.25 * f + 0.55 * tete) * Quaternion(Vector3.UP, vrille * 1.6 * tete)
	p.q[M.VENTRE] = ventre * p.q[M.VENTRE]
	p.q[M.POITRINE] = buste * p.q[M.POITRINE]
	p.q[M.COU] = buste * p.q[M.COU]
	p.q[M.TETE] = crane * p.q[M.TETE]
	for k in 2:
		var ouvre := Quaternion(Vector3.FORWARD, (0.45 if k == 0 else -0.45) * f)
		for j: int in [M.BRAS_G + k, M.AVANT_G + k, M.MAIN_G + k]:
			p.q[j] = buste * ouvre * p.q[j]
	p.b += (sens * 0.09 + Vector3(0.0, -0.05, 0.0)) * f / hh


## Ramper : le corps à plat ventre (d'après le clip de nage), traîné par un bras puis par
## l'autre, les jambes qui suivent sans servir.
func _pose_rampe(p: Clips.Pose, hh: float) -> void:
	const NAGE := "Swim_Fwd_Loop"
	Clips.lire(NAGE, 0.5, p)
	for k in 2:
		Clips.lire(NAGE, 0.38 + (0.5 - 0.5 * cos(TAU * (_cl_phase + 0.5 * k))) * 0.45, _cl_autre)
		for j: int in [M.BRAS_G + k, M.AVANT_G + k, M.MAIN_G + k]:
			p.q[j] = _cl_autre.q[j]
	var roule := sin(TAU * _cl_phase)
	var tour := Quaternion(Vector3.UP, 0.12 * roule) * Quaternion(Vector3.FORWARD, 0.14 * roule)
	for j: int in [M.VENTRE, M.POITRINE]:
		p.q[j] = Quaternion(Vector3.RIGHT, 0.12) * tour * p.q[j]
	# Le ventre au sol, les pieds aussi ; le milieu du corps sur sa place.
	var bas := Vector3(0.0, (0.21 - float(_fab.repos[M.BASSIN].origin.y)) / hh, 0.35 / hh)
	var avant := p.b
	p.b = bas
	for k in 2:
		p.c[k] = Vector3(p.c[k].x * 1.3 - avant.x, 0.05 / hh, bas.z + 0.9 + 0.05 * (roule if k == 0 else -roule))
		p.q[M.PIED_G + k] = p.q[M.TIBIA_G + k]


## Un pied qui porte ne glisse pas : il reste où il s'est posé jusqu'à ce qu'il se lève, puis
## rejoint en l'air la place que lui donne le clip.
const PIED_ECART := 0.24       # au-delà, la jambe serait trop tendue : le pied glisse un peu
var _pied_bas: Array[float] = [0.0, 0.0]
var _pied_clip: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]    # la place que donnait le clip à l'image d'avant
var _pied_vu: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]      # où on l'a montré, à l'image d'avant
var _pied_ecart: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]   # entre le clip et ce qu'on montre

func _tenir_pieds(p: Clips.Pose, ici: Transform3D, hh: float, dt: float) -> void:
	var porte := _cl_marche > 0.3 and not _chute and rampe <= 0.0 and assis <= 0.0
	var inv := ici.basis.inverse()
	for k in 2:
		var brut := ici * (p.c[k] * hh)
		var haut := p.c[k].y * hh    # déjà compté depuis la cheville au repos
		# Chaque allure a son point bas (un mort traîne un pied plus haut que l'autre) : on le suit.
		_pied_bas[k] = minf(haut, _pied_bas[k] + 0.04 * dt)
		var e := _pied_ecart[k] * exp(-9.0 * dt)
		# Il porte s'il est bas et s'il recule sous le corps ; un pied qu'on traîne vers l'avant ne porte pas.
		var recule := dt > 0.0 and (ici.basis * (p.c[k] - _pied_clip[k])).dot(_vel) * hh < -0.3 * _vel.length_squared() * dt
		_pied_clip[k] = p.c[k]
		if porte and recule and haut < _pied_bas[k] + 0.035:
			var tenu := _pied_vu[k] - brut
			tenu.y = 0.0
			if tenu.length() < 0.6:    # sinon on l'a déplacé d'un coup
				e = tenu.limit_length(PIED_ECART)
		elif not porte and _cl_marche <= 0.0:
			e = Vector3.ZERO if e.length() < 0.004 else e
		_pied_ecart[k] = e
		_pied_vu[k] = brut + e
		p.c[k] += inv * e / hh

func _maj_clips(dt: float) -> void:
	var zombie := type == "zombie"
	var hh: float = float(_m["bassin_y"]) - float(_m["hanche_bas"])
	var p := _cl_pose
	var v := _vitesse
	var bouge := v > 0.15 and not _chute and assis <= 0.0 and rampe <= 0.0
	_cl_marche = move_toward(_cl_marche, 1.0 if bouge else 0.0, dt * (5.0 if bouge else 4.0))
	_cl_bas = move_toward(_cl_bas, clampf(accroupi, 0.0, 1.0), dt * 5.0)
	var bas := _cl_bas > 0.5 and not zombie
	var sur_place := "Zombie_Idle_Loop" if zombie else ("Crouch_Idle_Loop" if bas else "Idle_Loop")
	var lent := "Zombie_Walk_Fwd_Loop" if zombie else ("Crouch_Fwd_Loop" if bas else "Walk_Loop")
	Clips.lire(sur_place, _t + float(graine) * 0.61, p)
	if _cl_marche > 0.0:
		var vl := Clips.vitesse(lent) * hh
		var vr := Clips.vitesse("Jog_Fwd_Loop") * hh
		var vs := Clips.vitesse("Sprint_Loop") * hh
		var w1 := 0.0 if bas else smoothstep(vl * 1.5, vl * 2.7, v)      # de la marche à la course
		var w2 := 0.0 if bas else smoothstep(vr * 0.95, vs * 0.85, v)    # de la course au sprint
		var v0 := lerpf(lerpf(vl, vr, w1), vs, w2)
		var d0 := lerpf(lerpf(Clips.duree(lent), Clips.duree("Jog_Fwd_Loop"), w1), Clips.duree("Sprint_Loop"), w2)
		# Plus vite que le clip : un peu plus de cadence et un peu plus de foulée.
		var r := maxf(v, 0.05) / maxf(v0, 0.05)
		var cadence := clampf(sqrt(r), 0.7, 1.4)
		var foulee := clampf(r / cadence, 0.4, 1.3)
		cadence = clampf(r / foulee, 0.3, 2.2)
		var sens := -1.0 if pilote and _vel.dot(_avant()) < -0.3 * v else 1.0
		var phase0 := _cl_phase
		_cl_phase = fposmod(_cl_phase + sens * cadence * dt / d0, 1.0)
		if bouge and int(phase0 * 2.0) != int(_cl_phase * 2.0):
			pas_faits += 1
		var pm := _cl_autre
		Clips.lire(lent, (_cl_phase + Clips.pose_pied(lent)) * Clips.duree(lent), pm)
		if w1 > 0.0:
			Clips.lire("Jog_Fwd_Loop", (_cl_phase + Clips.pose_pied("Jog_Fwd_Loop")) * Clips.duree("Jog_Fwd_Loop"), _cl_trois)
			if zombie:
				# Un mort qui court garde ses bras et son buste de mort.
				for j: int in Clips.HAUT:
					_cl_trois.q[j] = _cl_trois.q[j].slerp(pm.q[j], 0.75)
			Clips.meler(pm, _cl_trois, w1)
		if w2 > 0.0:
			Clips.lire("Sprint_Loop", (_cl_phase + Clips.pose_pied("Sprint_Loop")) * Clips.duree("Sprint_Loop"), _cl_trois)
			Clips.meler(pm, _cl_trois, w2 * (0.5 if zombie else 1.0))
		for k in 2:
			pm.c[k].z *= foulee
		if boiterie > 0.0:
			# Il plonge à chaque appui sur la jambe droite.
			var appui := maxf(0.0, sin(TAU * (_cl_phase + 0.5))) * boiterie
			pm.b.y -= 0.05 * appui
			pm.q[M.POITRINE] = Quaternion(Vector3.FORWARD, -0.12 * appui) * pm.q[M.POITRINE]
		Clips.meler(p, pm, _cl_marche)
	if rampe > 0.0 and not _chute:
		_cl_phase = fposmod(_cl_phase + v * dt / 0.7, 1.0)    # une traction tous les 35 cm
		_pose_rampe(p, hh)
	# Postures tenues.
	if assis > 0.0 and not _chute:
		var siege := "Driving_Loop" if mains == "volant" else "Sitting_Idle_Loop"
		Clips.lire(siege, _t, _cl_autre)
		Clips.meler(p, _cl_autre, assis)
		# Le bassin sur le siège : bas, un demi-mètre en arrière de la place imposée.
		var dec := Vector3(0.0, -0.6 / hh - p.b.y, 0.5 / hh - p.b.z) * assis
		p.b += dec
		p.c[0] += dec
		p.c[1] += dec
	if couche and not _chute:
		Clips.lire("LayToIdle", 0.0, _cl_autre)    # sur le dos, le bassin à la place imposée
		Clips.meler(p, _cl_autre, 1.0)
	if penche > 0.0 and not _chute:
		Clips.lire("Interact", fposmod(_t, Clips.duree("Interact")), _cl_autre)
		Clips.meler(p, _cl_autre, penche * 0.85, Clips.HAUT)
		p.q[M.VENTRE] = Quaternion(Vector3.RIGHT, -0.35 * penche) * p.q[M.VENTRE]
		p.q[M.POITRINE] = Quaternion(Vector3.RIGHT, -0.5 * penche) * p.q[M.POITRINE]
		p.b.y -= 0.12 * penche / hh
	# Le geste en cours.
	if _action != "" and _act.has("clips"):
		var duree: float = _act["duree"]
		var seg: Array = _act["clips"][0]
		for e: Array in _act["clips"]:
			if _ta >= float(e[1]):
				seg = e
		Clips.lire(seg[0], (_ta - float(seg[1])) * float(seg[2]) + float(seg[4]), _cl_autre)
		var w := 1.0
		if not _chute:
			w = clampf((duree - _ta) / 0.22, 0.0, 1.0)    # l'entrée est fondue par _cl_avant
		_cl_act = w
		# Tout le corps à l'arrêt, le haut seulement en marche : on passe de l'un à l'autre en douceur.
		var jambes := 1.0 if _chute or _action == "leve" else (0.0 if assis > 0.0 else 1.0 - smoothstep(0.1, 0.7, _cl_marche))
		if jambes >= 1.0:
			Clips.meler(p, _cl_autre, w)
		else:
			Clips.meler(p, _cl_autre, w, Clips.HAUT)
			if jambes > 0.0:
				Clips.meler(p, _cl_autre, w * jambes, BAS)
				p.b = p.b.lerp(_cl_autre.b, w * jambes)
				p.c[0] = p.c[0].lerp(_cl_autre.c[0], w * jambes)
				p.c[1] = p.c[1].lerp(_cl_autre.c[1], w * jambes)
	elif _action != "" and _act.has("secousse"):
		_secousse(p, hh)
	if mains_levees > 0.0 and not _chute:
		# Les bras montent sur les côtés, les avant-bras droits, paumes vers l'arme.
		for k in 2:
			var cote := 1.0 if k == 0 else -1.0
			var haut := Quaternion(Vector3.FORWARD, 1.75 * cote)
			var bout := Quaternion(Vector3.FORWARD, 2.95 * cote)
			var bras: Quaternion = Quaternion(_fab.repos[M.BRAS_G + k].basis.orthonormalized())
			p.q[M.BRAS_G + k] = p.q[M.BRAS_G + k].slerp(haut * bras, mains_levees)
			p.q[M.AVANT_G + k] = p.q[M.AVANT_G + k].slerp(bout * bras, mains_levees)
			p.q[M.MAIN_G + k] = p.q[M.MAIN_G + k].slerp(bout * bras, mains_levees)
	# Le regard : la tête d'abord, le cou et la poitrine accompagnent.
	var vise := Vector2.ZERO
	if _regarde and not _chute:
		var ici_inv := Transform3D(Basis(Vector3.UP, _cap), _pos).affine_inverse()
		var d := ici_inv * _regard - Vector3(0.0, float(_m["bassin_y"]) + 0.62, 0.0)
		if d.length() > 0.2:
			d = d.normalized()
			vise = Vector2(clampf(atan2(-d.x, -d.z), -1.2, 1.2), clampf(asin(clampf(d.y, -1.0, 1.0)), -0.9, 0.8))
	_cl_regard = _cl_regard.lerp(vise, minf(1.0, 8.0 * dt)) if dt > 0.0 else vise
	if _cl_regard.length() > 0.005:
		for e: Array in [[M.POITRINE, 0.15], [M.COU, 0.35], [M.TETE, 0.5]]:
			var tour := Basis(Vector3.UP, _cl_regard.x * float(e[1])) * Basis(Vector3.RIGHT, _cl_regard.y * float(e[1]))
			p.q[e[0]] = Quaternion(tour) * p.q[e[0]]
	if _cl_fondu > 0.0:
		_cl_fondu = maxf(0.0, _cl_fondu - dt)
		Clips.meler(p, _cl_avant, smoothstep(0.0, 1.0, _cl_fondu / _cl_fondu_total))
	var ici := Transform3D(Basis(Vector3.UP, _cap), _pos)
	var sol: Array = []
	if not pilote and not _chute:
		# Sur un terrain en pente, chaque pied trouve le sol sous lui.
		var bas_sol := 0.0
		for k in 2:
			var ou := ici * Vector3(p.c[k].x * hh, 0.0, p.c[k].z * hh)
			sol.append(clampf(_sol(ou.x, ou.z) - _pos.y, -0.35, 0.35))
			bas_sol = minf(bas_sol, float(sol[k]))
		p.b.y += bas_sol / hh
	_tenir_pieds(p, ici, hh, dt)
	Clips.poser(p, ici, _m, _fab.repos, _os, sol)
	_os[M.BATTE] = _os[M.MAIN_D] * PRISE
	_dbg["bassin"] = _os[M.BASSIN].origin
	_dbg["poitrine"] = _os[M.POITRINE].origin
	_dbg["tete"] = _os[M.TETE].origin + _os[M.TETE].basis * Vector3(0, 0.075, 0)
	_dbg["phase"] = _cl_phase
	_dbg["marche"] = _cl_marche > 0.5
	for k in 2:
		var cle := "g" if k == 0 else "d"
		_dbg["hanche_" + cle] = _os[M.CUISSE_G + k].origin
		_dbg["genou_" + cle] = _os[M.TIBIA_G + k].origin
		_dbg["cheville_" + cle] = _os[M.PIED_G + k].origin
		_dbg["pose_" + cle] = p.c[k].y < 0.03
