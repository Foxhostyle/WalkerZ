extends Node3D
## La chute d'un corps. Le personnage (scripts/vitrine/personnage.gd) devient un pantin de onze
## corps rigides articulés que le moteur physique (Jolt) laisse tomber selon le coup reçu : il
## s'affale contre un mur, glisse sur des marches, bute sur un meuble. Au bout de quelques
## secondes le pantin se fige dans sa pose et les corps rigides disparaissent.
##
## Ce n'est que l'habillage : l'endroit où gît le corps (celui qu'on fouille, celui d'où le
## mort se relève) reste celui que l'hôte a décidé. La chute est tenue en laisse autour de ce
## point ("ancre"), et chaque joueur calcule la sienne. Pas plus d'une douzaine à la fois
## (Physique.CHUTES_MAX) : au-delà, le personnage se couche comme avant, d'un bloc.

const M := preload("res://scripts/vitrine/perso_maillage.gd")
const Physique := preload("res://scripts/sim/physique.gd")

static var actives := 0

var perso: Node3D
var ancre := Vector3.ZERO
var fige := false

var _corps: Array[RigidBody3D] = []
var _liens: Array = []          # par os : [corps rigide, pose de l'os dans le repère de ce corps], ou null
var _bassin: RigidBody3D
var _torse: RigidBody3D
var _t := 0.0
var _compte := false


## Fait tomber "perso" autour de "ancre". "dir" : sens (monde) dans lequel le coup pousse ;
## "degats" et "zone" ("tete", "torse", "jambes") : ce qu'était le coup. Renvoie la chute, ou
## null si elle n'est pas permise (trop de chutes en cours, trop loin de la caméra).
static func demarrer(personnage: Node3D, monde: Node, ou: Vector3, dir: Vector3, degats: float, zone: String) -> Node3D:
	if personnage == null or monde == null or not personnage.is_inside_tree() or personnage.desarticule:
		return null
	var camera := monde.get_viewport().get_camera_3d()
	var distance := camera.global_position.distance_to(ou) if camera != null and DisplayServer.get_name() != "headless" else 0.0
	if not Physique.fall_allowed(actives, distance):
		return null
	var chute: Node3D = new()
	chute.perso = personnage
	chute.ancre = ou
	monde.add_child(chute)
	chute._construire(dir, Physique.fall_push(degats, zone))
	return chute


func _construire(dir: Vector3, elan: Dictionary) -> void:
	actives += 1
	_compte = true
	perso.desarticule = true
	perso.tree_exiting.connect(queue_free)
	var os: Array[Transform3D] = perso.os()
	_liens.resize(os.size())
	var haut := Vector3.UP
	_bassin = _segment(os[M.BASSIN].origin - haut * 0.1, os[M.VENTRE].origin, 0.13, 13.0, [M.BASSIN], os)
	_torse = _segment(os[M.VENTRE].origin, os[M.POITRINE].origin + haut * 0.04, 0.15, 17.0, [M.VENTRE, M.POITRINE], os)
	var tete := _segment(os[M.POITRINE].origin + haut * 0.05, os[M.TETE].origin + haut * 0.1, 0.1, 5.0, [M.COU, M.TETE], os)
	# L'axe droite-gauche du personnage tel qu'il est : celui des coudes et des genoux.
	var droite := (os[M.CUISSE_D].origin - os[M.CUISSE_G].origin)
	droite.y = 0.0
	droite = droite.normalized() if droite.length() > 0.01 else Vector3.RIGHT
	_cone(_bassin, _torse, os[M.VENTRE].origin, haut, 25.0, 15.0)
	_cone(_torse, tete, os[M.POITRINE].origin + haut * 0.05, haut, 35.0, 30.0)
	var membres: Array[RigidBody3D] = []
	for k in 2:
		var epaule := os[M.BRAS_G + k].origin
		var coude := os[M.AVANT_G + k].origin
		var main := os[M.MAIN_G + k].origin
		var bras := _segment(epaule, coude, 0.05, 2.2, [M.BRAS_G + k], os)
		var avant := _segment(coude, main + (main - coude).normalized() * 0.08, 0.045, 1.6, [M.AVANT_G + k, M.MAIN_G + k] + ([M.BATTE] if k == 1 else []), os)
		_cone(_torse, bras, epaule, coude - epaule, 80.0, 40.0)
		_charniere(bras, avant, coude, droite, -5.0, 140.0)
		var hanche := os[M.CUISSE_G + k].origin
		var genou := os[M.TIBIA_G + k].origin
		var cheville := os[M.PIED_G + k].origin
		var cuisse := _segment(hanche, genou, 0.075, 7.0, [M.CUISSE_G + k], os)
		var tibia := _segment(genou, cheville - haut * 0.03, 0.06, 4.0, [M.TIBIA_G + k, M.PIED_G + k], os)
		_cone(_bassin, cuisse, hanche, genou - hanche, 50.0, 20.0)
		_charniere(cuisse, tibia, genou, droite, -130.0, 5.0)
		membres.append_array([bras, avant, cuisse, tibia])
	# L'élan du coup : là où il a porté, et un peu partout ailleurs.
	var d := Vector3(dir.x, 0.0, dir.z)
	d = d.normalized() if d.length() > 0.01 else Vector3.ZERO
	var v: float = elan["vitesse"]
	for body in _corps:
		body.linear_velocity = d * v * 0.35
	match str(elan["zone"]):
		"tete":
			tete.linear_velocity = d * v * 1.6
			_torse.linear_velocity = d * v * 0.8
		"jambes":
			membres[2].linear_velocity = d * v * 1.2
			membres[6].linear_velocity = d * v * 1.2
			membres[3].linear_velocity = d * v * 1.5
			membres[7].linear_velocity = d * v * 1.5
		_:
			_torse.linear_velocity = d * v
			_bassin.linear_velocity = d * v * 0.7


## Un corps rigide entre deux points du squelette : une capsule, qui emmène les os donnés.
func _segment(a: Vector3, b: Vector3, rayon: float, masse: float, os_tenus: Array, os: Array[Transform3D]) -> RigidBody3D:
	var axe := b - a
	var l := axe.length()
	if l < 0.02:
		axe = Vector3.UP
		l = 0.02
	var y := axe / l
	var x := y.cross(Vector3.FORWARD)
	if x.length() < 0.1:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var xf := Transform3D(Basis(x, y, x.cross(y)), (a + b) / 2.0)
	var body := RigidBody3D.new()
	body.collision_layer = 0       # personne ne bute dessus, aucun regard ne s'y arrête
	body.collision_mask = 1        # le décor : sol, murs, meubles, portes fermées
	body.mass = masse
	body.linear_damp = 0.2
	body.angular_damp = 2.5
	body.continuous_cd = true      # un mur fait vingt centimètres : une tête lancée ne doit pas le traverser
	var matiere := PhysicsMaterial.new()
	matiere.friction = 0.9
	matiere.bounce = 0.0
	body.physics_material_override = matiere
	var shape := CapsuleShape3D.new()
	shape.radius = rayon
	shape.height = maxf(l, rayon * 2.0 + 0.01)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)
	body.global_transform = xf
	for k: int in os_tenus:
		_liens[k] = [body, xf.affine_inverse() * os[k]]
	_corps.append(body)
	return body


func _repere(point: Vector3, axe: Vector3, vers_x: bool) -> Transform3D:
	var u := axe.normalized() if axe.length() > 0.001 else Vector3.UP
	var w := u.cross(Vector3.FORWARD)
	if w.length() < 0.1:
		w = u.cross(Vector3.RIGHT)
	w = w.normalized()
	var t := u.cross(w)
	# vers_x : "axe" devient l'axe x du repère (torsion d'une rotule) ; sinon son axe z (charnière).
	return Transform3D(Basis(u, w, t) if vers_x else Basis(w, t, u), point)


## Rotule (épaule, hanche, dos, cou) : "axe" est celui du membre ; elle s'en écarte de "ouvre"
## degrés au plus et tourne sur elle-même de "tord" degrés.
func _cone(a: RigidBody3D, b: RigidBody3D, point: Vector3, axe: Vector3, ouvre: float, tord: float) -> void:
	var j := ConeTwistJoint3D.new()
	add_child(j)
	j.global_transform = _repere(point, axe, true)
	j.swing_span = deg_to_rad(ouvre)
	j.twist_span = deg_to_rad(tord)
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)


## Charnière (coude, genou) autour de "axe", entre "bas" et "haut" degrés à partir de la pose de départ.
func _charniere(a: RigidBody3D, b: RigidBody3D, point: Vector3, axe: Vector3, bas: float, haut: float) -> void:
	var j := HingeJoint3D.new()
	add_child(j)
	j.global_transform = _repere(point, axe, false)
	j.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	j.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(bas))
	j.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(haut))
	j.node_a = j.get_path_to(a)
	j.node_b = j.get_path_to(b)


func _physics_process(delta: float) -> void:
	if fige or _bassin == null:
		return
	_t += delta
	# La laisse : le corps ne s'éloigne pas de l'endroit décidé par l'hôte.
	var p := _bassin.global_position
	var d := Vector3(ancre.x - p.x, 0.0, ancre.z - p.z)
	var trop := d.length() - Physique.CHUTE_LAISSE * 0.6
	if trop > 0.0:
		for body: RigidBody3D in [_bassin, _torse]:
			body.apply_central_force(d.normalized() * trop * 60.0 * body.mass)
	if _t >= Physique.CHUTE_SECONDES or (_t > 1.2 and _calme()):
		figer()


func _calme() -> bool:
	for body in _corps:
		if body.linear_velocity.length() > 0.08 or body.angular_velocity.length() > 0.3:
			return false
	return true


func _process(_delta: float) -> void:
	if not fige:
		_ecrire(Vector3.ZERO)


func _ecrire(decalage: Vector3) -> void:
	if not is_instance_valid(perso) or not perso.desarticule:
		return
	var os: Array[Transform3D] = perso.os()
	for k in os.size():
		if _liens[k] != null:
			var t: Transform3D = (_liens[k][0] as RigidBody3D).global_transform * (_liens[k][1] as Transform3D)
			t.origin += decalage
			os[k] = t
	perso.rafraichir()


## Où est le bassin du corps (pour les tests et la laisse).
func bassin() -> Vector3:
	return _fin if fige else (_bassin.global_position if _bassin != null else ancre)


var _fin := Vector3.ZERO
var ratee := false        # la chute a mal fini : le corps a été couché d'un bloc


## Vrai si le corps n'a pas fini là où un corps peut être : suspendu, ou de l'autre côté d'un mur.
func _ratee(p: Vector3) -> bool:
	if p.y > ancre.y + 0.6:
		return true
	var de := ancre + Vector3(0, 0.5, 0)
	var vers := Vector3(p.x, maxf(p.y, ancre.y + 0.15), p.z)
	if de.distance_to(vers) < 0.05:
		return false
	var q := PhysicsRayQueryParameters3D.create(de, vers, 1)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


## La chute est finie : la pose reste, ramenée s'il le faut dans la laisse ; le moteur physique
## n'a plus rien à calculer.
func figer() -> void:
	if fige:
		return
	var p := _bassin.global_position
	if _ratee(p):
		# Resté accroché en l'air ou passé derrière un mur : on le couche d'un bloc, à sa place.
		ratee = true
		_fin = ancre
		if is_instance_valid(perso):
			perso.desarticule = false
			perso.relever(ancre, perso.cap())
			perso.coucher()
	else:
		_fin = Physique.leash(p, ancre)
		_ecrire(_fin - p)
	fige = true
	_liberer()
	for enfant in get_children():
		enfant.queue_free()
	_corps.clear()
	_bassin = null
	_torse = null
	set_process(false)
	set_physics_process(false)


## Le corps se relève, ou change de pose : la chute n'a plus lieu d'être.
func arreter() -> void:
	_liberer()
	if is_instance_valid(perso):
		perso.desarticule = false
	queue_free()


func _liberer() -> void:
	if _compte:
		_compte = false
		actives -= 1


func _exit_tree() -> void:
	_liberer()
