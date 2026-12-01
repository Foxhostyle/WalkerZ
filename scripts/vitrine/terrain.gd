extends RefCounted
## Le relief de la vitrine : une fonction de hauteur unique, utilisée par le maillage du sol,
## le placement du décor et les pieds des personnages.
## Repère : la route suit l'axe x, le nord est vers -z, la maison est au nord de la route.

const ROUTE_LARGEUR := 5.0
const MAISON := Vector3(2.0, 0.0, -13.0)   # centre de la maison
const MAISON_L := 9.0                       # le long de la route (x)
const MAISON_P := 7.0                       # profondeur (z)

static var _bruit: FastNoiseLite


static func _noise() -> FastNoiseLite:
	if _bruit == null:
		_bruit = FastNoiseLite.new()
		_bruit.seed = 7
		_bruit.noise_type = FastNoiseLite.TYPE_SIMPLEX
		_bruit.frequency = 1.0
		_bruit.fractal_type = FastNoiseLite.FRACTAL_NONE
	return _bruit


static func bruit(x: float, z: float, freq: float) -> float:
	return _noise().get_noise_2d(x * freq, z * freq)


## Position (z) de l'axe de la route pour un x donné : elle serpente doucement.
static func route_z(x: float) -> float:
	return 2.6 * sin((x + 14.0) / 34.0) + 0.9 * sin(x / 13.0 + 1.0)


## Distance signée à l'axe de la route (positive vers le sud).
static func ecart_route(x: float, z: float) -> float:
	return z - route_z(x)


static func _smooth(a: float, b: float, v: float) -> float:
	return smoothstep(a, b, v)


## Masques du sol en un point : r = chaussée, g = terre battue / gravier, b = humidité (flaques).
static func masques(x: float, z: float) -> Color:
	var e := absf(ecart_route(x, z))
	var route := 1.0 - _smooth(ROUTE_LARGEUR * 0.5 - 0.15, ROUTE_LARGEUR * 0.5 + 0.15, e + bruit(x, z, 0.9) * 0.12)
	# Accotement, allée vers la porte, cour devant la maison et place de la camionnette.
	var terre := (1.0 - _smooth(ROUTE_LARGEUR * 0.5 + 0.2, ROUTE_LARGEUR * 0.5 + 1.3, e + bruit(x, z, 0.5) * 0.35)) * 0.8
	var allee := 1.0 - _smooth(0.7, 1.5, absf(x - (MAISON.x + bruit(z, 3.0, 0.2) * 0.3)) + bruit(x, z, 0.8) * 0.3)
	allee *= _smooth(MAISON.z + 3.2, MAISON.z + 3.8, z) * (1.0 - _smooth(-2.0, 0.0, ecart_route(x, z)))
	var cour_d := Vector2(x - 11.0, (z + 9.5) * 0.5).length()
	var cour := 1.0 - _smooth(2.6, 4.4, cour_d + bruit(x, z, 0.6) * 0.6)
	cour *= 1.0 - _smooth(-2.5, -0.5, ecart_route(x, z))
	var seuil := 1.0 - _smooth(MAISON_L * 0.5 + 0.3, MAISON_L * 0.5 + 1.2, absf(x - MAISON.x) + bruit(x, z, 0.7) * 0.3)
	seuil *= 1.0 - _smooth(MAISON_P * 0.5 + 0.2, MAISON_P * 0.5 + 1.1, absf(z - MAISON.z))
	terre = maxf(maxf(terre, allee), maxf(cour, seuil * 0.9))
	# Flaques : dans les creux du bruit, sur la route et la terre.
	var creux := _smooth(0.42, 0.62, -bruit(x + 40.0, z, 0.16) * 0.5 - bruit(x, z + 9.0, 0.45) * 0.5)
	var humide := creux * maxf(route * 0.9, terre)
	var fosse := 1.0 - _smooth(0.0, 0.7, absf(ecart_route(x, z) - (ROUTE_LARGEUR * 0.5 + 2.1)))
	humide = maxf(humide, fosse * 0.7)
	return Color(route, terre * (1.0 - route), humide, 1.0)


static func hauteur(x: float, z: float) -> float:
	var e := ecart_route(x, z)
	var ae := absf(e)
	# Relief général : la vallée monte vers le nord, doucement d'abord, puis franchement.
	var nord := maxf(0.0, -z - 24.0)
	var sud := maxf(0.0, z - 26.0)
	var h := pow(nord, 1.45) * 0.022 + pow(sud, 1.3) * 0.018
	h += bruit(x, z, 0.012) * 2.2 * _smooth(15.0, 80.0, absf(z))
	# Au loin, des crêtes et des combes : ce sont elles qu'on devine dans la brume.
	h += (bruit(x, z, 0.0032) * 38.0 + bruit(x + 300.0, z, 0.0011) * 70.0) * _smooth(90.0, 420.0, absf(z))
	h += maxf(0.0, bruit(x, z + 500.0, 0.0018)) * 45.0 * _smooth(160.0, 500.0, absf(x))
	h += bruit(x, z, 0.045) * 0.55 * _smooth(6.0, 30.0, ae)
	h += bruit(x, z, 0.21) * 0.10 * _smooth(3.0, 8.0, ae)
	# Le pré au sud descend un peu vers le fond de vallée.
	h -= _smooth(6.0, 26.0, e) * 1.1
	# Butte légère sous la maison.
	var dm := Vector2((x - MAISON.x) / (MAISON_L * 0.5 + 5.0), (z - MAISON.z) / (MAISON_P * 0.5 + 4.0)).length()
	var plat := 1.0 - _smooth(0.55, 1.25, dm)
	h = lerpf(h, 0.22, plat)
	# Chaussée bombée, accotement, puis fossé côté sud.
	var route_h := 0.07 * (1.0 - pow(ae / (ROUTE_LARGEUR * 0.5), 2.0))
	var bord := 1.0 - _smooth(ROUTE_LARGEUR * 0.5, ROUTE_LARGEUR * 0.5 + 2.2, ae)
	h = lerpf(h, maxf(route_h, -0.02), bord)
	var fosse := exp(-pow((e - (ROUTE_LARGEUR * 0.5 + 2.1)) / 0.75, 2.0))
	h -= fosse * 0.55
	# Petits défauts de la chaussée et de la terre.
	h += bruit(x, z, 0.8) * 0.012
	return h


static func normale(x: float, z: float) -> Vector3:
	var d := 0.25
	return Vector3(hauteur(x - d, z) - hauteur(x + d, z), 2.0 * d, hauteur(x, z - d) - hauteur(x, z + d)).normalized()


## Maillage du sol : fin près du tableau, grossier au loin. Couleur de sommet = masques.
static func maillage(demi: float, pas_fin: float, demi_fin: float) -> ArrayMesh:
	# Coordonnées de grille non uniformes : pas fin au centre, qui s'élargit vers les bords.
	var coords := PackedFloat32Array()
	var c := -demi_fin
	while c <= demi_fin + 0.001:
		coords.append(c)
		c += pas_fin
	var step := pas_fin
	var edge := demi_fin
	var outer := PackedFloat32Array()
	while edge < demi:
		step = minf(step * 1.22, 16.0)
		edge += step
		outer.append(edge)
	var all := PackedFloat32Array()
	for k in range(outer.size() - 1, -1, -1):
		all.append(-outer[k])
	all.append_array(coords)
	all.append_array(outer)
	var n := all.size()
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	verts.resize(n * n)
	norms.resize(n * n)
	cols.resize(n * n)
	for j in n:
		for i in n:
			var x := all[i]
			var z := all[j]
			verts[j * n + i] = Vector3(x, hauteur(x, z), z)
			norms[j * n + i] = normale(x, z)
			cols[j * n + i] = masques(x, z)
	for j in n - 1:
		for i in n - 1:
			var a := j * n + i
			idx.append(a); idx.append(a + 1); idx.append(a + n)
			idx.append(a + 1); idx.append(a + n + 1); idx.append(a + n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
