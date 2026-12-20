extends RefCounted
## Carte des déplacements d'une zone : une grille où chaque case est libre ou occupée,
## calculée à partir des volumes du plan (murs, meubles, arbres). Elle ne dépend ni de
## l'affichage ni de la physique : elle marche aussi dans les tests.

const CELL := 0.4
const RADIUS := 0.3   # demi-largeur d'un personnage

const WINDOW_COST := 5.0   # enjamber une fenêtre coûte : à trajet égal, on prend la porte

var rect := Rect2()
var grid := AStarGrid2D.new()

## Une porte fermée se paie aussi, pour les morts : il faudra l'enfoncer. À détour égal, un mort
## prend la porte ouverte ou la fenêtre brisée ; il ne s'attaque à la porte solide que si le
## détour est vraiment long (une trentaine de mètres pour une porte neuve, plus si elle est clouée).
const DOOR_COST := 60.0        # poids des cases d'une porte fermée et intacte
const PLANK_COST := 20.0       # … en plus, par planche clouée
const DOOR_HP := 60.0          # solidité d'une porte neuve (voir server.gd)

var _windows: Dictionary = {}   # id de fenêtre -> cases du mur qu'elle traverse
var _open: Dictionary = {}      # id -> vrai : brisée ou ouverte, sans planche
var _doors: Dictionary = {}     # id de porte -> cases de son passage
var _door_cost: Dictionary = {} # id de porte -> poids de ces cases pour un mort (absent : 1)
var _pour_morts := false        # vrai si les poids des portes sont posés sur la grille

## Les meubles qui se poussent (sim/physique.gd). À sa place d'origine, un meuble est un mur
## comme un autre. Une fois déplacé, il reste un mur pour les vivants ; les morts, eux, peuvent
## le repousser : pour eux ses cases se paient, d'autant plus qu'il est lourd.
var _meubles: Dictionary = {}   # numéro du meuble -> {cells, cout, bouge}
var _compte: Dictionary = {}    # case -> nombre de meubles mobiles qui l'occupent
var _fixes: Dictionary = {}     # case -> nombre de ceux-là qui n'ont pas bougé : un mur pour tout le monde, morts compris
var _sauve: Dictionary = {}     # pendant le calcul du chemin d'un mort : poids d'origine des cases ouvertes


## "solids" : [taille, centre] ; "doors" : positions au sol des portes, toujours franchissables
## (une porte percée dans un mur qui longe z se donne avec sa normale : [position, Vector3(1, 0, 0)]).
## "mobiles" : les meubles qui se poussent, [numéro, taille, centre] (ils ne sont pas dans "solids").
func build(zone_rect: Rect2, solids: Array, doors: Array, mobiles: Array = []) -> void:
	rect = zone_rect
	grid.region = Rect2i(0, 0, int(ceil(rect.size.x / CELL)), int(ceil(rect.size.y / CELL)))
	grid.cell_size = Vector2(CELL, CELL)
	grid.offset = rect.position + Vector2(CELL, CELL) * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
	grid.update()
	for s: Array in solids:
		var size: Vector3 = s[0]
		var pos: Vector3 = s[1]
		# Ce qui est au-dessus des têtes (plafonds, linteaux) ne gêne pas.
		if pos.y - size.y / 2.0 > 1.7 or pos.y + size.y / 2.0 < 0.05:
			continue
		var a := _cell(Vector3(pos.x - size.x / 2.0 - RADIUS, 0, pos.z - size.z / 2.0 - RADIUS))
		var b := _cell(Vector3(pos.x + size.x / 2.0 + RADIUS, 0, pos.z + size.z / 2.0 + RADIUS))
		for y in range(maxi(a.y, 0), mini(b.y, grid.region.size.y - 1) + 1):
			for x in range(maxi(a.x, 0), mini(b.x, grid.region.size.x - 1) + 1):
				var centre := _center(Vector2i(x, y))
				if absf(centre.x - pos.x) <= size.x / 2.0 + RADIUS and absf(centre.y - pos.z) <= size.z / 2.0 + RADIUS:
					grid.set_point_solid(Vector2i(x, y), true)
	# Les meubles mobiles : on retient les cases que chacun occupe en plus des murs.
	var libres := {}
	for m: Array in mobiles:
		var cells: Array[Vector2i] = []
		for c: Vector2i in _footprint(m[1], m[2]):
			if libres.has(c) or not grid.is_point_solid(c):
				libres[c] = true
				cells.append(c)
				_compte[c] = int(_compte.get(c, 0)) + 1
				_fixes[c] = int(_fixes.get(c, 0)) + 1
		_meubles[int(m[0])] = {"cells": cells, "cout": 1.0, "bouge": false}
	for c: Vector2i in libres:
		grid.set_point_solid(c, true)
	# Une porte est un passage : on rouvre les cases de part et d'autre du mur.
	for porte: Variant in doors:
		# On compte en cases à partir de celle de la porte : ajouter des mètres puis arrondir
		# sautait une case quand la porte tombe juste sur une limite de case. On traverse le mur
		# dans le sens de la porte : le long de z, ou de x si sa normale le dit.
		var d: Vector3 = porte[0] if typeof(porte) == TYPE_ARRAY else porte
		var le_long_x: bool = typeof(porte) == TYPE_ARRAY and absf((porte[1] as Vector3).x) > absf((porte[1] as Vector3).z)
		var seuil := _cell(d)
		for k in range(-2, 3):
			var c := Vector2i(seuil.x + k, seuil.y) if le_long_x else Vector2i(seuil.x, seuil.y + k)
			if grid.is_in_boundsv(c):
				grid.set_point_solid(c, false)


## Les cases qu'un volume occupe (élargi de la demi-largeur d'un personnage), ou aucune s'il
## est au-dessus des têtes.
func _footprint(size: Vector3, pos: Vector3) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if pos.y - size.y / 2.0 > 1.7 or pos.y + size.y / 2.0 < 0.05:
		return out
	var a := _cell(Vector3(pos.x - size.x / 2.0 - RADIUS, 0, pos.z - size.z / 2.0 - RADIUS))
	var b := _cell(Vector3(pos.x + size.x / 2.0 + RADIUS, 0, pos.z + size.z / 2.0 + RADIUS))
	for y in range(maxi(a.y, 0), mini(b.y, grid.region.size.y - 1) + 1):
		for x in range(maxi(a.x, 0), mini(b.x, grid.region.size.x - 1) + 1):
			var centre := _center(Vector2i(x, y))
			if absf(centre.x - pos.x) <= size.x / 2.0 + RADIUS and absf(centre.y - pos.z) <= size.z / 2.0 + RADIUS:
				out.append(Vector2i(x, y))
	return out


func has_furniture(key: int) -> bool:
	return _meubles.has(key)


## Vrai si ce meuble a quitté sa place (les morts peuvent alors le repousser).
func furniture_moved(key: int) -> bool:
	return _meubles.has(key) and _meubles[key]["bouge"]


## Un meuble mobile a changé de place : ses anciennes cases se libèrent (sauf mur ou autre
## meuble), les nouvelles se ferment. "cout" : ce qu'il coûte aux morts (Physique.path_cost).
func move_furniture(key: int, size: Vector3, pos: Vector3, cout: float) -> void:
	if not _meubles.has(key):
		return
	_release(key)
	var cells: Array[Vector2i] = []
	for c: Vector2i in _footprint(size, pos):
		var n := int(_compte.get(c, 0))
		if n == 0 and grid.is_point_solid(c):
			continue    # un mur, un meuble fixe
		_compte[c] = n + 1
		cells.append(c)
		grid.set_point_solid(c, true)
	_meubles[key] = {"cells": cells, "cout": maxf(cout, 1.0), "bouge": true}


## Un mobile vient se poser là, qu'il ait été déclaré ici ou non (une voiture arrivée d'une
## autre zone) : il y devient un obstacle, au prix "cout" pour les morts.
func place_mobile(key: int, size: Vector3, pos: Vector3, cout: float) -> void:
	if not _meubles.has(key):
		_meubles[key] = {"cells": [] as Array[Vector2i], "cout": 1.0, "bouge": false}
	move_furniture(key, size, pos, cout)


## Un meuble mobile n'arrête plus personne (brisé par les morts).
func remove_furniture(key: int) -> void:
	if not _meubles.has(key):
		return
	_release(key)
	_meubles[key] = {"cells": [] as Array[Vector2i], "cout": 1.0, "bouge": false}


func _release(key: int) -> void:
	var fixe: bool = not _meubles[key]["bouge"]
	for c: Vector2i in _meubles[key]["cells"]:
		if fixe:
			var f := int(_fixes.get(c, 0)) - 1
			if f <= 0:
				_fixes.erase(c)
			else:
				_fixes[c] = f
		var n := int(_compte.get(c, 0)) - 1
		if n <= 0:
			_compte.erase(c)
			grid.set_point_solid(c, false)
		else:
			_compte[c] = n


## Pour le chemin d'un mort : les meubles déplacés ne sont plus des murs mais des cases chères.
func _carve_furniture(on: bool) -> void:
	if on:
		for key in _meubles:
			var m: Dictionary = _meubles[key]
			if not m["bouge"]:
				continue
			for c: Vector2i in m["cells"]:
				if _fixes.has(c):
					continue    # un meuble resté à sa place occupe aussi cette case : elle reste un mur
				if not _sauve.has(c):
					_sauve[c] = grid.get_point_weight_scale(c)
				grid.set_point_solid(c, false)
				grid.set_point_weight_scale(c, float(_sauve[c]) + float(m["cout"]))
	else:
		for c: Vector2i in _sauve:
			grid.set_point_solid(c, true)
			grid.set_point_weight_scale(c, float(_sauve[c]))
		_sauve.clear()


func _any_moved() -> bool:
	for key in _meubles:
		if _meubles[key]["bouge"]:
			return true
	return false


## Déclare une fenêtre (après build) : "pos" au sol dans l'axe du mur, "n" vers le dehors.
## Elle reste un mur tant qu'on ne dit pas qu'elle est franchissable (set_window_open).
func add_window(id: int, pos: Vector3, n: Vector3) -> void:
	var cells: Array[Vector2i] = []
	# Par demi-cases : un mur posé juste sur une limite de case en ferait sauter une.
	for k in range(-5, 6):
		var c := _cell(pos + n * (float(k) * CELL * 0.5))
		if grid.is_in_boundsv(c) and grid.is_point_solid(c) and not cells.has(c):
			cells.append(c)
			grid.set_point_weight_scale(c, WINDOW_COST)
	_windows[id] = cells


## Une fenêtre devient franchissable (brisée ou ouverte, sans planche), ou cesse de l'être.
func set_window_open(id: int, open: bool) -> void:
	if not _windows.has(id):
		return
	if open:
		_open[id] = true
	else:
		_open.erase(id)


func window_open(id: int) -> bool:
	return _open.has(id)


func has_window(id: int) -> bool:
	return _windows.has(id)


## Ce que coûte à un mort le passage d'une porte, d'après son état réel : rien si elle est
## ouverte ou tombée ; fermée, d'autant plus qu'elle est solide et clouée.
static func door_cost(open: bool, hp: float, planches: int) -> float:
	if open or hp <= 0.0:
		return 1.0
	return 1.0 + DOOR_COST * clampf(hp / DOOR_HP, 0.2, 1.0) + PLANK_COST * float(planches)


## Déclare une porte (après build) : "pos" au sol, au milieu du passage. "large" : sa largeur.
## "n" : sa normale (par défaut le long de z, comme toutes les portes d'entrée du plan).
func add_door(id: int, pos: Vector3, large := 1.2, n := Vector3(0, 0, 1)) -> void:
	var cells: Array[Vector2i] = []
	var seuil := _cell(pos)
	var demi := int(ceil(large / 2.0 / CELL))
	var le_long_x := absf(n.x) > absf(n.z)
	for dy in range(-1, 2):
		for dx in range(-demi, demi + 1):
			var c := Vector2i(seuil.x + dy, seuil.y + dx) if le_long_x else Vector2i(seuil.x + dx, seuil.y + dy)
			var ecart := absf(_center(c).y - pos.z) if le_long_x else absf(_center(c).x - pos.x)
			if grid.is_in_boundsv(c) and not grid.is_point_solid(c) and ecart <= large / 2.0:
				cells.append(c)
	_doors[id] = cells


func has_door(id: int) -> bool:
	return _doors.has(id)


## L'état d'une porte a changé : ce qu'elle coûte désormais à un mort (voir door_cost).
func set_door_cost(id: int, cost: float) -> void:
	if not _doors.has(id):
		return
	if cost <= 1.0:
		_door_cost.erase(id)
	else:
		_door_cost[id] = cost
	if _pour_morts:
		for c: Vector2i in _doors[id]:
			grid.set_point_weight_scale(c, maxf(cost, 1.0))


var _sans_couper := false    # pendant le calcul du chemin d'un mort : ne pas couper par une porte fermée

## Pose ou retire le poids des portes fermées. Les vivants ouvrent les portes : pour eux elles
## ne coûtent rien. On ne touche à la grille que si le genre de marcheur change.
func _weigh_doors(on: bool) -> void:
	if on == _pour_morts:
		return
	_pour_morts = on
	for id in _door_cost:
		for c: Vector2i in _doors[id]:
			grid.set_point_weight_scale(c, float(_door_cost[id]) if on else 1.0)


func _carve_windows(on: bool) -> void:
	for id in _open:
		for c: Vector2i in _windows[id]:
			grid.set_point_solid(c, not on)


func contains(pos: Vector3) -> bool:
	return rect.has_point(Vector2(pos.x, pos.z))


func is_free(pos: Vector3) -> bool:
	var c := _cell(pos)
	return grid.is_in_boundsv(c) and not grid.is_point_solid(c)


## Le point libre le plus proche de "pos" (lui-même s'il est libre).
func nearest_free(pos: Vector3) -> Vector3:
	var c := _cell(pos)
	c.x = clampi(c.x, 0, grid.region.size.x - 1)
	c.y = clampi(c.y, 0, grid.region.size.y - 1)
	if not grid.is_point_solid(c):
		return Vector3(pos.x, 0.0, pos.z) if contains(pos) else _world(c)
	for rayon in range(1, 12):
		var best := Vector2i(-1, -1)
		var dmin := INF
		for y in range(c.y - rayon, c.y + rayon + 1):
			for x in range(c.x - rayon, c.x + rayon + 1):
				var q := Vector2i(x, y)
				if maxi(absi(x - c.x), absi(y - c.y)) != rayon or not grid.is_in_boundsv(q) or grid.is_point_solid(q):
					continue
				var d := _center(q).distance_squared_to(Vector2(pos.x, pos.z))
				if d < dmin:
					dmin = d
					best = q
		if best.x >= 0:
			return _world(best)
	return Vector3(pos.x, 0.0, pos.z)


## Trajet de "from" à "to" : points de passage au sol, sans le point de départ.
## Vide si aucun chemin n'existe. "par_fenetres" : le trajet peut enjamber les fenêtres
## franchissables (les morts le font ; les habitants passent par les portes).
func path(from: Vector3, to: Vector3, par_fenetres := false) -> PackedVector3Array:
	_weigh_doors(par_fenetres)
	if not par_fenetres:
		return _path(from, to)
	# Le raccourci en ligne droite ne doit pas ramener le mort à la porte fermée qu'il contourne.
	var meubles := _any_moved()
	_sans_couper = not _door_cost.is_empty() or meubles
	_carve_windows(true)
	if meubles:
		_carve_furniture(true)
	var out := _path(from, to)
	if meubles:
		_carve_furniture(false)
	_carve_windows(false)
	_sans_couper = false
	return out


func _path(from: Vector3, to: Vector3) -> PackedVector3Array:
	var a := _cell(nearest_free(from))
	var b := _cell(nearest_free(to))
	var out := PackedVector3Array()
	if not grid.is_in_boundsv(a) or not grid.is_in_boundsv(b):
		return out
	var cells := grid.get_id_path(a, b)
	if cells.is_empty():
		return out
	# On ne garde que les points utiles : on saute ceux qu'on peut rejoindre en ligne droite.
	var i := 0
	while i < cells.size() - 1:
		var j := cells.size() - 1
		while j > i + 1 and not _clear(cells[i], cells[j]):
			j -= 1
		out.append(_world(cells[j]))
		i = j
	if out.is_empty():
		out.append(_world(cells[cells.size() - 1]))
	# Le dernier point est la destination exacte si elle est libre.
	if is_free(to):
		out[out.size() - 1] = Vector3(to.x, 0.0, to.z)
	return out


## Vrai si la ligne droite entre deux points au sol ne traverse aucune case occupée.
func line_free(from: Vector3, to: Vector3) -> bool:
	return _clear(_cell(from), _cell(to))


func _clear(a: Vector2i, b: Vector2i) -> bool:
	var steps := maxi(absi(b.x - a.x), absi(b.y - a.y)) * 2
	if steps == 0:
		return true
	for k in steps + 1:
		var t := float(k) / float(steps)
		var q := Vector2i(roundi(lerpf(a.x, b.x, t)), roundi(lerpf(a.y, b.y, t)))
		if not grid.is_in_boundsv(q) or grid.is_point_solid(q):
			return false
		if _sans_couper and grid.get_point_weight_scale(q) > WINDOW_COST:
			return false
	return true


func _cell(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor((pos.x - rect.position.x) / CELL)), int(floor((pos.z - rect.position.y) / CELL)))


func _center(c: Vector2i) -> Vector2:
	return rect.position + (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _world(c: Vector2i) -> Vector3:
	var p := _center(c)
	return Vector3(p.x, 0.0, p.y)
