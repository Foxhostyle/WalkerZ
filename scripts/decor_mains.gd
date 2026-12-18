extends RefCounted
## Les mains et les avant-bras qu'on voit par ses propres yeux : une main fermée sur ce qu'elle
## tient (un manche, une crosse, une boîte), une main à plat sous ce qui est trop gros pour
## être empoigné, et un avant-bras, nu ou dans la manche du vêtement porté.
##
## Économie : ces formes n'existent que chez le joueur local (deux mains, deux avant-bras) ;
## un maillage par prise, gardé en cache, et les matières communes des objets.
##
## Repère d'une main DROITE fermée : ce qu'elle tient passe par l'origine, le long de l'axe y ;
## la paume est du côté +x, les doigts font le tour par -z, le poignet part vers +z. La main
## gauche est la même, retournée (échelle x = -1).
## Repère d'une main à plat : la paume vers le haut, à l'origine, les doigts vers -z.

const DecorObjets := preload("res://scripts/decor_objets.gd")

const PEAU := Color(0.85, 0.68, 0.55)
const LONG_BRAS := 0.5          # longueur du maillage d'avant-bras (le coude est hors de l'écran)

# Le volant d'une voiture, dans le repère de la carrosserie (avant vers -z, conduite à gauche).
const VOLANT := Vector3(-0.4, 0.93, -0.7)
const VOLANT_PENTE := 0.42      # l'axe de la colonne remonte vers le conducteur (rad)
const VOLANT_RAYON := 0.17

static var _cache: Dictionary = {}


## Le repère du volant : x vers la droite, y vers le haut du cercle, z le long de la colonne,
## vers le conducteur.
static func volant() -> Transform3D:
	return Transform3D(Basis(Vector3.RIGHT, -VOLANT_PENTE), VOLANT)


## Le repère du volant de cette voiture dans le monde. Le nœud d'une voiture est au centre de
## son volume ; sa carrosserie, elle, est posée sur le sol (y = 0).
static func volant_de(auto: Node3D) -> Transform3D:
	var t := auto.global_transform
	return Transform3D(t.basis, Vector3(t.origin.x, 0.0, t.origin.z)) * volant()


static func _finir(cle: String, f: DecorObjets.Forme) -> ArrayMesh:
	var fait := f.maillage(Transform3D.IDENTITY)
	var mesh: ArrayMesh = fait[0]
	for i in (fait[1] as Array).size():
		mesh.surface_set_material(i, DecorObjets.matiere(fait[1][i]))
	_cache[cle] = mesh
	return mesh


## Où part le poignet d'une main fermée sur un objet de ce rayon (repère de la main droite).
static func poignet_ferme(rayon: float) -> Vector3:
	return Vector3(rayon + 0.014, -0.004, 0.088)


## Où part le poignet d'une main à plat.
static func poignet_plat() -> Vector3:
	return Vector3(0.0, -0.016, 0.075)


## Main fermée autour d'un objet de ce rayon (de 1,5 à 5 cm). "peau" : sa couleur (un gant).
static func fermee(rayon: float, peau := PEAU) -> ArrayMesh:
	return _fermee(snappedf(clampf(rayon, 0.015, 0.05), 0.005), peau)


## Le poing nu : la même main, refermée sur rien.
const RAYON_POING := 0.007

static func poing(peau := PEAU) -> ArrayMesh:
	return _fermee(RAYON_POING, peau)


static func _fermee(r: float, peau: Color) -> ArrayMesh:
	var cle := "f%.3f:%s" % [r, peau.to_html(false)]
	if _cache.has(cle):
		return _cache[cle]
	var f := DecorObjets.Forme.new()
	var ombre := peau.darkened(0.12)
	# Le dos de la main et la paume, contre l'objet ; le talon de la main, vers le poignet.
	f.b(Vector3(0.026, 0.086, 0.078), Vector3(r + 0.014, 0.0, 0.026), peau, "mat", Vector3.ZERO, 0.011)
	f.c(Vector3(r + 0.014, -0.004, 0.05), poignet_ferme(r), 0.029, peau, "mat", 8, 0.027)
	# Quatre doigts qui font le tour par l'avant ; le petit doigt est plus court.
	var tour := r + 0.0095
	for k in 4:
		var y := -0.031 + 0.0207 * float(k)
		var part := clampf(0.036 / (TAU * tour) * (2.6 if k > 0 else 2.2), 0.3, 0.7)
		f.o(Vector3(0.0, y, 0.0), tour, 0.0098, peau if k % 2 == 0 else ombre.lerp(peau, 0.6), "mat", Vector3.UP, 12, 5, part, PI / 2.0 - 0.25 - TAU * part)
		# La jointure, sur le dos de la main.
		f.s(Vector3(r + 0.02, y, -0.012), Vector3(0.012, 0.0105, 0.014), peau, "mat", 6)
	# (Dans ce repère, l'angle 0 de l'anneau est vers -z, un quart de tour vers +x.)
	# Le pouce, de l'autre côté, posé en travers au-dessus de l'index.
	var part_pouce := clampf(0.03 / (TAU * tour) * 2.0, 0.2, 0.42)
	f.o(Vector3(0.0, 0.041, 0.004), tour + 0.001, 0.0115, peau, "mat", Vector3(0.0, 1.0, 0.12), 10, 5, part_pouce, PI / 2.0 + 0.2)
	f.s(Vector3(r + 0.01, 0.036, 0.03), Vector3(0.017, 0.016, 0.022), peau, "mat", 6)
	return _finir(cle, f)


## Main à plat, la paume vers le haut : elle porte par-dessous.
static func plate(peau := PEAU) -> ArrayMesh:
	var cle := "p:%s" % peau.to_html(false)
	if _cache.has(cle):
		return _cache[cle]
	var f := DecorObjets.Forme.new()
	f.b(Vector3(0.086, 0.024, 0.09), Vector3(0.0, -0.013, 0.022), peau, "mat", Vector3.ZERO, 0.01)
	f.c(Vector3(0.0, -0.016, 0.05), poignet_plat(), 0.029, peau, "mat", 8, 0.027)
	for k in 4:
		var x := 0.0315 - 0.021 * float(k)
		var long := [0.062, 0.078, 0.072, 0.052][k] as float
		# Deux phalanges : la seconde remonte un peu, les doigts se referment sur le bord.
		f.c(Vector3(x, -0.012, -0.018), Vector3(x, -0.01, -0.018 - long * 0.6), 0.0098, peau, "mat", 6)
		f.c(Vector3(x, -0.01, -0.018 - long * 0.6), Vector3(x, 0.006, -0.018 - long), 0.0092, peau.darkened(0.05), "mat", 6, 0.008)
	# Le pouce, écarté sur le côté.
	f.c(Vector3(0.04, -0.014, 0.04), Vector3(0.068, -0.004, 0.0), 0.0125, peau, "mat", 6, 0.01)
	f.c(Vector3(0.068, -0.004, 0.0), Vector3(0.07, 0.01, -0.03), 0.0105, peau, "mat", 6, 0.009)
	return _finir(cle, f)


## L'avant-bras, du poignet (origine) vers le coude (+z). "manche" : la couleur du vêtement
## porté, ou rien (alpha nul) pour un bras nu.
static func avant_bras(manche: Color, peau := PEAU) -> ArrayMesh:
	var nu := manche.a < 0.5
	var cle := "a:%s:%s" % ["nu" if nu else manche.to_html(false), peau.to_html(false)]
	if _cache.has(cle):
		return _cache[cle]
	var f := DecorObjets.Forme.new()
	var couche := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3.ZERO)    # l'axe y du profil part vers +z
	if nu:
		f.t([0.0, 0.027, 0.03, 0.028, 0.2, 0.042, LONG_BRAS, 0.048], peau, "mat", 10, couche)
	else:
		# Un bout de poignet, puis la manche : un revers plus sombre et le tissu qui s'élargit.
		f.t([0.0, 0.027, 0.05, 0.029], peau, "mat", 10, couche, false)
		f.t([0.022, 0.036, 0.03, 0.039, 0.055, 0.039, 0.06, 0.037], manche.darkened(0.25), "mat", 10, couche)
		f.t([0.058, 0.037, 0.22, 0.05, LONG_BRAS, 0.058], manche, "mat", 10, couche)
	return _finir(cle, f)
