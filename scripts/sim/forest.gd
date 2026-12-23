extends RefCounted
## La forêt qui remplit la vallée entre les lieux habités, et la rivière qui longe la route.
##
## Tout ce qui compte pour la partie est ici, sans nœud ni hasard non semé : où sont les
## troncs (des obstacles, les mêmes chez tous les joueurs), où coule la rivière, où l'on est
## « en forêt », ce qu'on y voit, et ce qu'on y cueille. L'affichage est dans forest_view.gd.
##
## La forêt s'arrête d'elle-même au bord des zones de Layout.zones() : si une ville
## s'agrandit, les arbres reculent.
##
## Deux usages :
##   - les fonctions « static » décrivent le terrain (elles ne dépendent de rien d'autre) ;
##   - une instance (Forest.new()) tient, chez l'hôte, l'état de la cueillette : ce qui a été
##     pris, quand cela repousse, et quels objets sont posés près des joueurs.

const Layout := preload("res://scripts/layout.gd")

# --- Mesures ---

const ROAD_HALF := 3.0        # demi-largeur de la chaussée
const VERGE := 7.5            # aucun tronc à moins de cette distance de l'axe de la route
const RIVER_Z := maxf(80.0, Layout.ZONE_DEPTH + 46.0)   # ligne moyenne de la rivière, au sud de la route
const RIVER_SWING := 10.0     # elle serpente d'autant de part et d'autre
const RIVER_HALF := 3.4       # demi-largeur du lit
const RIVER_BANK := 2.4       # largeur de la berge, du lit au sol de la forêt
const RIVER_DEPTH := 0.9      # profondeur du lit au milieu
const WATER_Y := -0.45        # niveau de l'eau (le sol de la vallée est à 0)
const LIMIT_Z := RIVER_Z + 40.0   # demi-largeur de la vallée où l'on marche (murs invisibles)
const BAND_Z0 := RIVER_Z - RIVER_SWING - 8.0   # bande où le sol est creusé par la rivière
const BAND_Z1 := RIVER_Z + RIVER_SWING + 8.0
const DECOR_HALF := 62.0      # le lotissement des Tilleuls garde son terrain soigné jusque-là
const ZONE_MARGIN := 7.0      # aucun tronc à moins de cela d'un lieu habité
const EDGE := 24.0            # la lisière s'épaissit sur cette distance
const TILE := 32.0            # la forêt se calcule par dalles carrées
const CELL := 3.2             # au plus un tronc par case
const FORD_STEP := 260.0      # un gué (et un sentier qui y mène) tous les 260 m
const FORD_X0 := 130.0
const FORD_HALF := 5.0

## Essences et obstacles. "r" : rayon du tronc par mètre de hauteur.
const KINDS := ["chene", "hetre", "bouleau", "chataignier", "epicea", "pin", "rocher", "souche"]
const K_CHENE := 0
const K_HETRE := 1
const K_BOULEAU := 2
const K_CHATAIGNIER := 3
const K_EPICEA := 4
const K_PIN := 5
const K_ROCHER := 6
const K_SOUCHE := 7
const HAUTEURS := [[13.0, 20.0], [15.0, 22.0], [9.0, 15.0], [12.0, 17.0], [14.0, 24.0], [14.0, 20.0]]
const RAYONS := [0.019, 0.014, 0.0105, 0.02, 0.0125, 0.013]
const STRIDE := 6             # une dalle : [x, z, rayon, hauteur, genre, graine] par obstacle

## Ce qu'on cueille : objet donné, et heures de jeu avant que cela repousse.
## En automne, un roncier cueilli l'est jusqu'à l'an prochain ; un champignon attend la pluie.
const REPOUSSE := {"baton": 60.0, "baies": 8760.0, "cepe": 400.0, "amanite": 400.0, "noisettes": 8760.0, "chataignes": 8760.0, "plantain": 96.0}
const MURIT_MAX := 48.0       # ce qui n'est pas encore mûr au départ l'est dans les deux jours
const APRES_PLUIE := [20.0, 48.0]   # heures entre une pluie et les champignons
const POSE_PRES := 46.0       # hôte : un objet à cueillir est posé quand un joueur approche à cette distance
const POSE_LOIN := 70.0       # … et retiré (sans être perdu) quand tous sont plus loin
const POSE_MAX := 14          # au plus tant d'objets posés par passe

# --- Vue ---
const COVER_FULL := 40.0      # mètres de sous-bois qui réduiraient la vue à rien (elle est plafonnée avant)
const SIGHT_MIN := 0.45

static var _rects: Array = []
static var _tiles: Dictionary = {}
static var _spots: Dictionary = {}


# --- Hasard semé ---

## Nombre entre 0 et 1 tiré de trois entiers, toujours le même.
static func _h(a: int, b: int, c: int) -> float:
	var n := ((a * 73856093) ^ (b * 19349663) ^ (c * 83492791)) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	n = n ^ (n >> 16)
	return float(n & 0xFFFFFF) / 16777216.0


## Bruit lisse entre 0 et 1.
static func _vnoise(x: float, z: float, graine: int) -> float:
	var ix := floori(x)
	var iz := floori(z)
	var fx := x - float(ix)
	var fz := z - float(iz)
	fx = fx * fx * (3.0 - 2.0 * fx)
	fz = fz * fz * (3.0 - 2.0 * fz)
	var a := lerpf(_h(ix, iz, graine), _h(ix + 1, iz, graine), fx)
	var b := lerpf(_h(ix, iz + 1, graine), _h(ix + 1, iz + 1, graine), fx)
	return lerpf(a, b, fz)


# --- Lieux habités ---

## Rectangles (x, z) où la forêt n'entre pas : les zones de Layout, le terrain du lotissement,
## et tout bâtiment qui dépasserait de sa zone.
static func exclusions() -> Array:
	if _rects.is_empty():
		for z: Dictionary in Layout.zones():
			_rects.append(z["rect"])
		_rects.append(Rect2(-DECOR_HALF, -DECOR_HALF, DECOR_HALF * 2.0, DECOR_HALF * 2.0))
		for b: Dictionary in Layout.buildings():
			var c: Vector3 = b["c"]
			var r := Rect2(c.x - float(b["w"]) / 2.0 - 4.0, c.z - float(b["d"]) / 2.0 - 4.0, float(b["w"]) + 8.0, float(b["d"]) + 8.0)
			var dedans := false
			for e: Rect2 in _rects:
				if e.encloses(r):
					dedans = true
					break
			if not dedans:
				_rects.append(r)
	return _rects


## Distance (au sol) au lieu habité le plus proche ; 0 si l'on est dedans.
static func town_gap(x: float, z: float) -> float:
	var best := 1e9
	for r: Rect2 in exclusions():
		var dx := maxf(maxf(r.position.x - x, x - r.end.x), 0.0)
		var dz := maxf(maxf(r.position.y - z, z - r.end.y), 0.0)
		var d := maxf(dx, dz)
		if d < best:
			best = d
			if d <= 0.0:
				return 0.0
	return best


# --- La rivière ---

## Position (z) du milieu de la rivière pour un x donné.
static func river_z(x: float) -> float:
	return RIVER_Z + RIVER_SWING * (0.62 * sin(x / 71.0 + 0.6) + 0.38 * sin(x / 29.0 + 2.1))


## Abscisse du gué le plus proche.
static func ford_x(x: float) -> float:
	return roundf((x - FORD_X0) / FORD_STEP) * FORD_STEP + FORD_X0


## 1 au milieu d'un gué, 0 ailleurs.
static func ford(x: float) -> float:
	return 1.0 - smoothstep(FORD_HALF * 0.5, FORD_HALF, absf(x - ford_x(x)))


## Creux du sol à cet endroit, en mètres (0 hors du lit et des berges).
static func river_depth(x: float, z: float) -> float:
	if z < BAND_Z0 or z > BAND_Z1:
		return 0.0
	var d := absf(z - river_z(x))
	if d >= RIVER_HALF + RIVER_BANK:
		return 0.0
	var fond := lerpf(RIVER_DEPTH, 0.62, ford(x))
	return fond * (1.0 - smoothstep(RIVER_HALF - 0.6, RIVER_HALF + 1.6, d))


## Hauteur du sol : 0 partout, sauf dans le lit de la rivière.
static func ground_y(x: float, z: float) -> float:
	return -river_depth(x, z)


## Profondeur d'eau à cet endroit (0 au sec).
static func water_depth(pos: Vector3) -> float:
	return maxf(0.0, river_depth(pos.x, pos.z) + WATER_Y)


static func in_water(pos: Vector3) -> bool:
	return water_depth(pos) > 0.03


## Vrai si l'on a l'eau à portée de main (pour boire, remplir).
static func near_water(pos: Vector3, portee := 2.2) -> bool:
	return absf(pos.z - river_z(pos.x)) < RIVER_HALF + portee


## Allure dans l'eau : on patauge. 1 au sec.
static func wade(pos: Vector3) -> float:
	var p := water_depth(pos)
	if p <= 0.03:
		return 1.0
	return lerpf(0.9, 0.55, clampf((p - 0.05) / 0.25, 0.0, 1.0))


# --- Sentiers ---

static func trail_north_z(x: float) -> float:
	return -(LIMIT_Z * 0.42 + 15.0 * sin(x / 61.0) + 7.0 * sin(x / 23.0 + 2.0))


static func trail_south_z(x: float) -> float:
	return RIVER_Z * 0.5 + 9.0 * sin(x / 53.0 + 1.0) + 4.0 * sin(x / 17.0)


## Distance au sentier le plus proche : deux sentiers longent la vallée, et une traverse
## descend de l'un à l'autre à chaque gué, jusque sur l'autre rive.
static func path_distance(x: float, z: float) -> float:
	var d := minf(absf(z - trail_north_z(x)), absf(z - trail_south_z(x)))
	var fx := ford_x(x)
	var dx := absf(x - fx)
	if dx < d and z > trail_north_z(fx) - 1.0 and z < river_z(fx) + RIVER_HALF + 14.0 and absf(z) > ROAD_HALF:
		d = dx
	return d


# --- Où pousse la forêt ---

## Vrai si ce point est dans la vallée où l'on marche (entre les murs invisibles).
static func in_valley(x: float, z: float) -> bool:
	return absf(z) < LIMIT_Z and absf(x) < Layout.WORLD_X + 15.0


## Densité du peuplement entre 0 (rien) et 1 (futaie serrée). Nulle sur la route, dans la
## rivière, sur les sentiers, dans les lieux habités et à leurs abords immédiats.
static func density(x: float, z: float) -> float:
	var az := absf(z)
	if az < VERGE or az > LIMIT_Z - 1.2 or absf(x) > Layout.WORLD_X + 12.0:
		return 0.0
	var rd := absf(z - river_z(x))
	if rd < RIVER_HALF + RIVER_BANK + 0.7:
		return 0.0
	var gap := town_gap(x, z)
	if gap < ZONE_MARGIN:
		return 0.0
	if path_distance(x, z) < 1.5:
		return 0.0
	var d := lerpf(0.3, 1.0, smoothstep(VERGE, VERGE + 14.0, az))
	d *= lerpf(0.25, 1.0, smoothstep(ZONE_MARGIN, ZONE_MARGIN + EDGE, gap))
	d *= lerpf(0.55, 1.0, smoothstep(6.5, 14.0, rd))
	d *= 1.0 - clearing(x, z)
	d *= 0.6 + 0.4 * _vnoise(x / 17.0, z / 17.0, 5)
	return d


## 1 au cœur d'une clairière, 0 sous les arbres.
static func clearing(x: float, z: float) -> float:
	return smoothstep(0.64, 0.73, _vnoise(x / 46.0, z / 46.0, 11))


## Vrai si ce point est en forêt : sous les arbres ou dans une clairière, hors de la route,
## de la rivière et des lieux habités.
static func in_forest(pos: Vector3) -> bool:
	var az := absf(pos.z)
	if az < VERGE or az > LIMIT_Z or absf(pos.x) > Layout.WORLD_X + 15.0:
		return false
	if town_gap(pos.x, pos.z) < ZONE_MARGIN:
		return false
	return river_depth(pos.x, pos.z) <= 0.0


## Couvert au-dessus de la tête, de 0 (ciel ouvert) à 1 (sous la futaie).
static func canopy(pos: Vector3) -> float:
	var s := density(pos.x, pos.z) * 2.0
	for o: Vector2 in [Vector2(5, 0), Vector2(-5, 0), Vector2(0, 5), Vector2(0, -5)]:
		s += density(pos.x + o.x, pos.z + o.y)
	return clampf(s / 4.2, 0.0, 1.0)


## Nature du sol sous les pieds, pour le bruit des pas : "eau", "feuilles" ou "".
static func ground(pos: Vector3) -> String:
	if in_water(pos):
		return "eau"
	if in_forest(pos) and clearing(pos.x, pos.z) < 0.5 and path_distance(pos.x, pos.z) > 1.0:
		return "feuilles"
	return ""


## Ce que le bruit des pas devient ici : les feuilles mortes craquent, l'eau clapote.
static func noise_factor(pos: Vector3) -> float:
	match ground(pos):
		"eau":
			return 1.5
		"feuilles":
			return 1.2
	return 1.0


# --- Arbres et obstacles ---

static func tile_of(v: float) -> int:
	return floori(v / TILE)


## Obstacles d'une dalle : troncs, rochers et souches, à plat dans un tableau
## [x, z, rayon, hauteur, genre, graine, …]. Le calcul est gardé en mémoire.
static func tile_trees(tx: int, tz: int) -> PackedFloat32Array:
	var cle := Vector2i(tx, tz)
	if _tiles.has(cle):
		return _tiles[cle]
	var out := PackedFloat32Array()
	var n := int(round(TILE / CELL))
	var x0 := float(tx) * TILE
	var z0 := float(tz) * TILE
	if absf(z0 + TILE * 0.5) < LIMIT_Z + TILE and absf(x0 + TILE * 0.5) < Layout.WORLD_X + TILE:
		for j in n:
			for i in n:
				var gx := tx * n + i
				var gz := tz * n + j
				var x := x0 + (float(i) + 0.2 + 0.6 * _h(gx, gz, 1)) * CELL
				var z := z0 + (float(j) + 0.2 + 0.6 * _h(gx, gz, 2)) * CELL
				var dens := density(x, z)
				var tirage := _h(gx, gz, 3)
				if dens > 0.0 and tirage < dens * 0.54:
					var genre := _species(x, z, dens, _h(gx, gz, 4))
					var hs: Array = HAUTEURS[genre]
					var h := lerpf(hs[0], hs[1], _h(gx, gz, 5))
					if _h(gx, gz, 6) < 0.24:
						h *= lerpf(0.38, 0.6, _h(gx, gz, 7))   # un jeune arbre
					out.append_array([x, z, maxf(0.06, h * float(RAYONS[genre])), h, float(genre), float(1 + int(_h(gx, gz, 8) * 9999.0))])
				elif tirage > 0.975 and _clear_ground(x, z, 2.5):
					# Un rocher (même dans une clairière) ou une souche (sous les arbres).
					if tirage > 0.988:
						var r := lerpf(0.45, 1.05, _h(gx, gz, 5))
						out.append_array([x, z, r, r * lerpf(0.9, 1.3, _h(gx, gz, 7)), float(K_ROCHER), float(1 + int(_h(gx, gz, 8) * 9999.0))])
					elif dens > 0.2:
						out.append_array([x, z, lerpf(0.2, 0.38, _h(gx, gz, 5)), lerpf(0.35, 0.7, _h(gx, gz, 7)), float(K_SOUCHE), float(1 + int(_h(gx, gz, 8) * 9999.0))])
	_tiles[cle] = out
	return out


## Vrai si rien de construit, ni route, ni rivière, ni sentier, n'est à moins de "marge".
static func _clear_ground(x: float, z: float, marge: float) -> bool:
	var az := absf(z)
	if az < VERGE or az > LIMIT_Z - 2.0 or absf(x) > Layout.WORLD_X + 10.0:
		return false
	if town_gap(x, z) < ZONE_MARGIN or path_distance(x, z) < marge:
		return false
	return absf(z - river_z(x)) > RIVER_HALF + RIVER_BANK + marge


## L'essence qui pousse ici : des peuplements de résineux par plaques, des bouleaux en lisière
## et au bord des clairières, chênes, hêtres et châtaigniers ailleurs.
static func _species(x: float, z: float, dens: float, tirage: float) -> int:
	var resineux := smoothstep(0.52, 0.66, _vnoise(x / 58.0, z / 58.0, 23))
	if tirage < resineux * 0.85:
		return K_EPICEA if _h(floori(x * 7.0), floori(z * 7.0), 31) < 0.7 else K_PIN
	var t := _h(floori(x * 5.0), floori(z * 5.0), 37)
	var lisiere := 1.0 - smoothstep(0.3, 0.62, dens)
	if t < 0.14 + 0.5 * lisiere:
		return K_BOULEAU
	if t < 0.55 + 0.2 * lisiere:
		return K_CHENE
	if t < 0.86:
		return K_HETRE
	return K_CHATAIGNIER


## Obstacles dont le centre est à moins de "rayon" : [[x, z, r, h, genre, graine], …].
static func trees_near(x: float, z: float, rayon: float) -> Array:
	var out := []
	for tz in range(tile_of(z - rayon), tile_of(z + rayon) + 1):
		for tx in range(tile_of(x - rayon), tile_of(x + rayon) + 1):
			var t := tile_trees(tx, tz)
			var i := 0
			while i < t.size():
				var dx := t[i] - x
				var dz := t[i + 1] - z
				if dx * dx + dz * dz <= rayon * rayon:
					out.append([t[i], t[i + 1], t[i + 2], t[i + 3], int(t[i + 4]), int(t[i + 5])])
				i += STRIDE
	return out


## Indices (tx, tz) de toutes les dalles de la vallée.
static func all_tiles() -> Array:
	var out := []
	for tz in range(tile_of(-LIMIT_Z), tile_of(LIMIT_Z - 0.01) + 1):
		for tx in range(tile_of(-Layout.WORLD_X - 12.0), tile_of(Layout.WORLD_X + 12.0) + 1):
			out.append(Vector2i(tx, tz))
	return out


## Un endroit où se tenir près de "pos" : s'il tombe dans un tronc, on le pousse dehors.
static func free_spot(pos: Vector3, rayon := 0.35) -> Vector3:
	for t: Array in trees_near(pos.x, pos.z, 2.0):
		var d := Vector2(pos.x - float(t[0]), pos.z - float(t[1]))
		var mini := float(t[2]) + rayon
		if d.length() < mini:
			if d.length() < 0.01:
				d = Vector2(1, 0)
			var p := Vector2(t[0], t[1]) + d.normalized() * (mini + 0.05)
			return Vector3(p.x, pos.y, p.y)
	return pos


## Direction à prendre pour avancer vers "dir" sans buter contre un tronc : on le contourne
## du côté le plus court. "dir" est à plat et de longueur 1 ; le résultat aussi.
static func steer(pos: Vector3, dir: Vector3, rayon := 0.3) -> Vector3:
	if dir.length_squared() < 0.0001:
		return dir
	var pire := 1e9
	var tourne := 0.0
	var force := 0.0
	for tz in range(tile_of(pos.z - 2.6), tile_of(pos.z + 2.6) + 1):
		for tx in range(tile_of(pos.x - 2.6), tile_of(pos.x + 2.6) + 1):
			var t := tile_trees(tx, tz)
			var i := 0
			while i < t.size():
				var rx := t[i] - pos.x
				var rz := t[i + 1] - pos.z
				var r := t[i + 2] + rayon + 0.12
				i += STRIDE
				var devant := rx * dir.x + rz * dir.z
				if devant < -0.1 or devant > r + 1.5 or devant >= pire:
					continue
				var cote := rx * dir.z - rz * dir.x     # > 0 : l'obstacle est à gauche de la marche
				if absf(cote) >= r:
					continue
				pire = devant
				tourne = 1.0 if cote > 0.0 else -1.0
				if absf(cote) < 0.02:
					tourne = 1.0 if int(t[i - 1]) % 2 == 0 else -1.0
				force = clampf(1.6 - devant / (r + 1.5), 0.5, 1.6) * (1.0 - 0.5 * absf(cote) / r)
	if tourne == 0.0:
		return dir
	# La droite de la marche est (-dir.z, 0, dir.x) ; on s'écarte de l'obstacle.
	var ecart := Vector3(-dir.z, 0.0, dir.x) * tourne
	return (dir + ecart * force).normalized()


# --- Ce qu'on voit à travers le sous-bois ---

## Mètres de sous-bois entre deux points. Qui s'accroupit dans les fougères compte double.
static func cover(a: Vector3, b: Vector3, accroupi := false) -> float:
	var d := Vector2(b.x - a.x, b.z - a.z)
	var longueur := d.length()
	if longueur < 0.5:
		return 0.0
	var n := maxi(1, int(ceil(longueur / 3.0)))
	var pas := longueur / float(n)
	var total := 0.0
	for i in n:
		var t := (float(i) + 0.5) / float(n)
		total += minf(1.0, density(a.x + d.x * t, a.z + d.y * t) * 1.4) * pas
	if accroupi and density(b.x, b.z) > 0.25:
		total *= 2.0
	return total


## Part de la portée de vue qui reste quand on regarde de "a" vers "b" (de 1 à SIGHT_MIN).
static func sight_factor(a: Vector3, b: Vector3, accroupi := false) -> float:
	return clampf(1.0 - cover(a, b, accroupi) / COVER_FULL, SIGHT_MIN, 1.0)


## Ce que la forêt coupe du vent, en degrés ressentis. Elle n'abrite pas de la pluie.
static func wind_shelter(pos: Vector3) -> float:
	return 2.0 * canopy(pos)


# --- Cueillette : où ---

## Points de cueillette d'une dalle : [{id, type, pos}]. Les branches mortes et les champignons
## sont au pied des arbres ; les mûres et les noisettes en lisière ; le plantain au bord des
## sentiers et dans les clairières.
static func tile_spots(tx: int, tz: int) -> Array:
	var cle := Vector2i(tx, tz)
	if _spots.has(cle):
		return _spots[cle]
	var out := []
	var base := ((tx + 64) * 64 + (tz + 32)) * 64
	var arbres := tile_trees(tx, tz)
	var i := 0
	while i < arbres.size() and out.size() < 40:
		var genre := int(arbres[i + 4])
		var graine := int(arbres[i + 5])
		var x := arbres[i]
		var z := arbres[i + 1]
		var r := arbres[i + 2]
		var grand := arbres[i + 3] > 11.0
		i += STRIDE
		if genre > K_PIN or not grand:
			continue
		var type := ""
		var dist := 0.0
		var t := _h(graine, genre, 41)
		if genre == K_CHATAIGNIER and t < 0.4:
			type = "chataignes"
			dist = lerpf(1.2, 2.6, _h(graine, 2, 43))
		elif genre in [K_CHENE, K_HETRE] and t < 0.05:
			type = "amanite"
			dist = r + lerpf(0.5, 1.1, _h(graine, 2, 43))
		elif genre in [K_CHENE, K_HETRE, K_CHATAIGNIER, K_EPICEA] and t < 0.13:
			type = "cepe"
			dist = r + lerpf(0.5, 1.2, _h(graine, 2, 43))
		elif genre != K_EPICEA and t > 0.84:
			type = "baton"
			dist = r + lerpf(1.0, 2.6, _h(graine, 2, 43))
		if type == "":
			continue
		var angle := _h(graine, 3, 43) * TAU
		_add_spot(out, base, type, x + cos(angle) * dist, z + sin(angle) * dist)
	# En lisière et dans les clairières, par carrés de 8 m.
	var m := int(TILE / 8.0)
	for j in m:
		for k in m:
			if out.size() >= 48:
				break
			var gx := tx * m + k
			var gz := tz * m + j
			var x := (float(gx) + 0.15 + 0.7 * _h(gx, gz, 51)) * 8.0
			var z := (float(gz) + 0.15 + 0.7 * _h(gx, gz, 52)) * 8.0
			var t := _h(gx, gz, 53)
			var dens := density(x, z)
			var clair := clearing(x, z)
			if dens > 0.03 and dens < 0.55 and t < 0.45:
				_add_spot(out, base, "baies" if t < 0.28 else "noisettes", x, z)
			elif (clair > 0.5 or path_distance(x, z) < 4.0) and t > 0.8:
				_add_spot(out, base, "plantain", x, z)
	_spots[cle] = out
	return out


static func _add_spot(out: Array, base: int, type: String, x: float, z: float) -> void:
	if not _clear_ground(x, z, 0.6) or absf(z) > LIMIT_Z - 3.0:
		return
	for t: Array in trees_near(x, z, 1.6):
		if Vector2(x - float(t[0]), z - float(t[1])).length() < float(t[2]) + 0.3:
			return
	out.append({"id": base + out.size(), "type": type, "pos": Vector3(x, 0.0, z)})


## Les points de cueillette à moins de "rayon" d'un endroit.
static func spots_near(pos: Vector3, rayon: float) -> Array:
	var out := []
	for tz in range(tile_of(pos.z - rayon), tile_of(pos.z + rayon) + 1):
		for tx in range(tile_of(pos.x - rayon), tile_of(pos.x + rayon) + 1):
			for s: Dictionary in tile_spots(tx, tz):
				var p: Vector3 = s["pos"]
				if Vector2(p.x - pos.x, p.z - pos.z).length() <= rayon:
					out.append(s)
	return out


# --- Cueillette : quand (état tenu par l'hôte) ---

var depart := 0.0             # heure du jeu à la création du monde
var pris: Dictionary = {}     # id du point -> heure à laquelle il aura repoussé
var poses: Dictionary = {}    # id du point -> id de l'objet posé dans le monde


func _init(t0 := 0.0) -> void:
	depart = t0


## Heure à partir de laquelle ce point donne quelque chose. Au début de la partie, trois sur
## quatre sont déjà bons à cueillir ; les autres mûrissent dans les jours qui suivent.
func ready_at(spot: Dictionary) -> float:
	var id := int(spot["id"])
	if pris.has(id):
		return float(pris[id])
	if _h(id, 7, 61) < 0.75:
		return 0.0
	return depart + _h(id, 8, 61) * minf(MURIT_MAX, float(REPOUSSE[spot["type"]])) * 3600.0


## Durée de la repousse de ce point, en secondes de jeu (d'un point à l'autre, plus ou moins un tiers).
static func regrow_seconds(spot: Dictionary) -> float:
	return float(REPOUSSE[spot["type"]]) * 3600.0 * lerpf(0.7, 1.3, _h(int(spot["id"]), 9, 61))


## Il vient de pleuvoir : les champignons cueillis ressortiront dans un jour ou deux.
func after_rain(t: float) -> void:
	for id: int in pris:
		var s := _spot(id)
		if s.get("type", "") in ["cepe", "amanite"]:
			pris[id] = minf(float(pris[id]), t + lerpf(APRES_PLUIE[0], APRES_PLUIE[1], _h(id, 10, 61)) * 3600.0)


## Une passe de l'hôte. "joueurs" : positions des joueurs vivants ; "objets" : les objets posés
## dans le monde (id -> …). Renvoie {"poser": [point…], "retirer": [id d'objet…]}.
## Un objet posé qui n'est plus dans le monde a été cueilli : le point repoussera plus tard.
func step(t: float, joueurs: Array, objets: Dictionary) -> Dictionary:
	var retirer := []
	var connus := {}
	for id: int in poses.keys():
		var objet := int(poses[id])
		if not objets.has(objet):
			poses.erase(id)
			pris[id] = t + regrow_seconds(_spot(id))
			continue
		connus[id] = true
	var proches := {}
	var poser := []
	for p: Vector3 in joueurs:
		for s: Dictionary in spots_near(p, POSE_LOIN):
			var id := int(s["id"])
			proches[id] = true
			if connus.has(id) or poser.size() >= POSE_MAX:
				continue
			var sp: Vector3 = s["pos"]
			if Vector2(sp.x - p.x, sp.z - p.z).length() <= POSE_PRES and t >= ready_at(s):
				poser.append(s)
				connus[id] = true
	for id: int in poses.keys():
		if not proches.has(id):
			retirer.append(int(poses[id]))
			poses.erase(id)
	# On oublie les repousses terminées depuis longtemps.
	if pris.size() > 400:
		for id: int in pris.keys():
			if float(pris[id]) < t:
				pris.erase(id)
	return {"poser": poser, "retirer": retirer}


## Un joueur vient de ramasser l'objet "objet". S'il venait d'un point de cueillette, le point
## est cueilli sur-le-champ (il repoussera) et l'objet n'est plus à la forêt : reposé par terre,
## il ne sera ni recompté comme une cueillette ni retiré quand tout le monde s'éloigne.
## Renvoie vrai si c'en était un.
func picked(objet: int, t: float) -> bool:
	for id: int in poses.keys():
		if int(poses[id]) == objet:
			poses.erase(id)
			pris[id] = t + regrow_seconds(_spot(id))
			return true
	return false


## L'hôte vient de poser l'objet "objet" pour ce point.
func placed(spot_id: int, objet: int) -> void:
	poses[spot_id] = objet


func _spot(id: int) -> Dictionary:
	var dalle := id / 64
	var tx := dalle / 64 - 64
	var tz := dalle % 64 - 32
	for s: Dictionary in tile_spots(tx, tz):
		if int(s["id"]) == id:
			return s
	return {"id": id, "type": "baton", "pos": Vector3.ZERO}


func save_data() -> Dictionary:
	return {"depart": depart, "pris": pris, "poses": poses}


func load_data(data: Dictionary) -> void:
	depart = float(data.get("depart", depart))
	pris = data.get("pris", {})
	poses = data.get("poses", {})
