extends RefCounted
## Les animations jouées par les personnages : des clips faits par un animateur (Universal
## Animation Library 1 et 2, Quaternius, CC0), convertis vers le squelette du jeu par
## modeles/sources/animations.gd et lus ici une fois, dans modeles/animations.bin.
##
## Un clip ne connaît que des orientations et des places en « hauteurs de hanche » : les
## longueurs viennent du corps qui le joue. Les pieds sont replacés là où le clip les met
## (genou calculé), donc un pied posé dans le clip reste posé quelle que soit la taille.

const M := preload("res://scripts/vitrine/perso_maillage.gd")
const CHEMIN := "res://modeles/animations.bin"
const NB_OS := 17

## Os du haut du corps : une action jouée en marchant ne prend que ceux-là.
const HAUT := [M.VENTRE, M.POITRINE, M.COU, M.TETE, M.BRAS_G, M.BRAS_D, M.AVANT_G, M.AVANT_D, M.MAIN_G, M.MAIN_D]

static var _lib: Dictionary = {}
static var _ips := 30.0
static var _lu := false
static var sans := false      # --sans-clips : l'ancienne animation calculée


## Une pose : l'orientation des os, le déplacement du bassin, la place des deux chevilles.
class Pose:
	var q: Array[Quaternion] = []
	var b := Vector3.ZERO
	var c: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]

	func _init() -> void:
		q.resize(NB_OS)
		for j in NB_OS:
			q[j] = Quaternion.IDENTITY

	func copier(p: Pose) -> void:
		for j in NB_OS:
			q[j] = p.q[j]
		b = p.b
		c[0] = p.c[0]
		c[1] = p.c[1]


static func disponible() -> bool:
	if not _lu:
		_lu = true
		var arbre := Engine.get_main_loop() as SceneTree
		if arbre != null and arbre.root.has_node("Net") and arbre.root.get_node("Net").options.has("sans-clips"):
			sans = true
		if not sans and FileAccess.file_exists(CHEMIN):
			var f := FileAccess.open(CHEMIN, FileAccess.READ)
			var d: Variant = f.get_var()
			if d is Dictionary and int((d as Dictionary).get("os", 0)) == NB_OS:
				_lib = d["clips"]
				_ips = float(d["ips"])
	return not _lib.is_empty()


static func a(nom: String) -> bool:
	return disponible() and _lib.has(nom)


static func duree(nom: String) -> float:
	return float(_lib[nom]["duree"]) if a(nom) else 0.0


## Vitesse naturelle d'une boucle de marche, en hauteurs de hanche par seconde.
static func vitesse(nom: String) -> float:
	return float(_lib[nom]["vitesse"]) if a(nom) else 0.0


## Instant (fraction du clip) où le pied gauche se pose.
static func pose_pied(nom: String) -> float:
	return float(_lib[nom].get("pose", 0.0)) if a(nom) else 0.0


## La pose du clip à l'instant t (secondes). Une boucle revient au début, le reste s'arrête à la fin.
static func lire(nom: String, t: float, vers: Pose) -> void:
	var clip: Dictionary = _lib[nom]
	var n: int = clip["n"]
	var x := t * _ips
	var i0: int
	var i1: int
	if bool(clip["boucle"]):
		x = fposmod(x, float(n))
		i0 = int(x) % n
		i1 = (i0 + 1) % n
	else:
		x = clampf(x, 0.0, float(n - 1))
		i0 = mini(int(x), n - 1)
		i1 = mini(i0 + 1, n - 1)
	var f := x - floorf(x)
	var q: PackedFloat32Array = clip["q"]
	var a0 := i0 * NB_OS * 4
	var a1 := i1 * NB_OS * 4
	for j in NB_OS:
		var qa := Quaternion(q[a0 + j * 4], q[a0 + j * 4 + 1], q[a0 + j * 4 + 2], q[a0 + j * 4 + 3])
		var qb := Quaternion(q[a1 + j * 4], q[a1 + j * 4 + 1], q[a1 + j * 4 + 2], q[a1 + j * 4 + 3])
		vers.q[j] = qa.slerp(qb, f)
	var b: PackedFloat32Array = clip["b"]
	vers.b = Vector3(b[i0 * 3], b[i0 * 3 + 1], b[i0 * 3 + 2]).lerp(Vector3(b[i1 * 3], b[i1 * 3 + 1], b[i1 * 3 + 2]), f)
	var c: PackedFloat32Array = clip["c"]
	for k in 2:
		var o0 := i0 * 6 + k * 3
		var o1 := i1 * 6 + k * 3
		vers.c[k] = Vector3(c[o0], c[o0 + 1], c[o0 + 2]).lerp(Vector3(c[o1], c[o1 + 1], c[o1 + 2]), f)


## Mélange "autre" dans "pose" avec le poids w ; "os" limite le mélange à quelques os (le bassin
## et les chevilles ne bougent alors pas).
static func meler(pose: Pose, autre: Pose, w: float, os: Array = []) -> void:
	if w <= 0.0:
		return
	if os.is_empty():
		for j in NB_OS:
			pose.q[j] = pose.q[j].slerp(autre.q[j], w)
		pose.b = pose.b.lerp(autre.b, w)
		pose.c[0] = pose.c[0].lerp(autre.c[0], w)
		pose.c[1] = pose.c[1].lerp(autre.c[1], w)
	else:
		for j: int in os:
			pose.q[j] = pose.q[j].slerp(autre.q[j], w)


## La pose dans laquelle est un corps, retrouvée d'après ses os dans le monde (l'inverse de
## poser) : sert à fondre d'une chute ou d'un geste coupé vers la suite.
static func relever_pose(os: Array[Transform3D], ici: Transform3D, m: Dictionary, repos: Array[Transform3D], vers: Pose) -> void:
	var hh: float = float(m["bassin_y"]) - float(m["hanche_bas"])
	var inv := ici.affine_inverse()
	for j in NB_OS:
		vers.q[j] = (inv.basis * os[j].basis).orthonormalized().get_rotation_quaternion()
	vers.b = (inv * os[M.BASSIN].origin - repos[M.BASSIN].origin) / hh
	for k in 2:
		var c := inv * os[M.PIED_G + k].origin
		vers.c[k] = Vector3(c.x, c.y - float(m["cheville"]), c.z) / hh


static func _arc(de: Vector3, vers: Vector3) -> Basis:
	var axe := de.cross(vers)
	if axe.length() < 0.00001:
		return Basis.IDENTITY
	return Basis(axe.normalized(), de.angle_to(vers))


## Écrit la pose dans le monde : "ici" est le repère du personnage (place au sol et cap), "m"
## ses mesures, "repos" ses poses de repos. "sol" (facultatif) donne, pour chaque cheville, de
## combien le terrain monte sous le pied par rapport au sol du personnage.
static func poser(pose: Pose, ici: Transform3D, m: Dictionary, repos: Array[Transform3D], os: Array[Transform3D],
		sol: Array = []) -> void:
	var hh: float = float(m["bassin_y"]) - float(m["hanche_bas"])
	var loc: Array[Transform3D] = []
	loc.resize(NB_OS)
	var r: Array[Basis] = []
	r.resize(NB_OS)
	for j in NB_OS:
		r[j] = Basis(pose.q[j].normalized())
	var bassin := repos[M.BASSIN].origin + pose.b * hh
	loc[M.BASSIN] = Transform3D(r[M.BASSIN], bassin)
	var ventre := bassin + r[M.BASSIN] * (repos[M.VENTRE].origin - repos[M.BASSIN].origin)
	loc[M.VENTRE] = Transform3D(r[M.VENTRE], ventre)
	var poitrine := ventre + r[M.VENTRE] * (repos[M.POITRINE].origin - repos[M.VENTRE].origin)
	loc[M.POITRINE] = Transform3D(r[M.POITRINE], poitrine)
	var cou := poitrine + r[M.POITRINE] * (repos[M.COU].origin - repos[M.POITRINE].origin)
	loc[M.COU] = Transform3D(r[M.COU], cou)
	loc[M.TETE] = Transform3D(r[M.TETE], cou + r[M.COU] * (repos[M.TETE].origin - repos[M.COU].origin))
	for k in 2:
		var epaule := poitrine + r[M.POITRINE] * (repos[M.BRAS_G + k].origin - repos[M.POITRINE].origin)
		var coude := epaule + r[M.BRAS_G + k].y * float(m["bras"])
		loc[M.BRAS_G + k] = Transform3D(r[M.BRAS_G + k], epaule)
		loc[M.AVANT_G + k] = Transform3D(r[M.AVANT_G + k], coude)
		loc[M.MAIN_G + k] = Transform3D(r[M.MAIN_G + k], coude + r[M.AVANT_G + k].y * float(m["avant"]))
		# La jambe : la cheville est là où le clip la met, le genou s'en déduit.
		var hanche := bassin + r[M.BASSIN] * (repos[M.CUISSE_G + k].origin - repos[M.BASSIN].origin)
		var l1: float = m["cuisse"]
		var l2: float = m["tibia"]
		var cheville := Vector3(pose.c[k].x * hh, float(m["cheville"]) + pose.c[k].y * hh, pose.c[k].z * hh)
		if sol.size() == 2:
			cheville.y += float(sol[k])
		var d := cheville - hanche
		var dist := d.length()
		var dir := d / dist if dist > 0.0001 else Vector3.DOWN
		var portee := clampf(dist, absf(l1 - l2) + 0.01, l1 + l2 - 0.002)
		cheville = hanche + dir * portee
		var le_long := (l1 * l1 - l2 * l2 + portee * portee) / (2.0 * portee)
		var ecart := sqrt(maxf(0.0, l1 * l1 - le_long * le_long))
		var vers_genou := r[M.CUISSE_G + k].y
		var pli := vers_genou - dir * vers_genou.dot(dir)
		if pli.length() < 0.001:
			pli = r[M.BASSIN] * Vector3.FORWARD
			pli -= dir * pli.dot(dir)
		var genou := hanche + dir * le_long + pli.normalized() * ecart
		var bc := _arc(r[M.CUISSE_G + k].y, (genou - hanche).normalized()) * r[M.CUISSE_G + k]
		var bt := _arc(r[M.TIBIA_G + k].y, (cheville - genou).normalized()) * r[M.TIBIA_G + k]
		loc[M.CUISSE_G + k] = Transform3D(bc, hanche)
		loc[M.TIBIA_G + k] = Transform3D(bt, genou)
		loc[M.PIED_G + k] = Transform3D(r[M.PIED_G + k], cheville)
	for j in NB_OS:
		os[j] = ici * loc[j]
