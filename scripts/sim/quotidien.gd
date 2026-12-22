extends RefCounted
## La vie de tous les jours avant l'annonce, en règles seulement : où l'on se tient chez soi et
## au travail (assis dans le canapé, devant l'évier, à la fenêtre, derrière un comptoir), dans
## quel lit on dort, qui travaille où, à quelle heure et de quel pas. Tout vient des meubles du
## plan (les mêmes chez tous les joueurs) ; la population (population.gd) s'en sert, les
## personnages (actor.gd) prennent la pose.
##
## Une place : {pos (au sol, là où se tiennent les pieds), yaw, mode ("sit", "oeuvre", "idle"),
##   poids}. Dans un lit : {pos (au bord), mode "sleep", lit : {place (le bassin, sur le matelas), cap}}

const Layout := preload("res://scripts/layout.gd")
const Windows := preload("res://scripts/sim/windows.gd")

const CASE := 0.25             # pas de la grille qui dit où l'on peut se tenir
const CORPS := 0.32            # demi-largeur d'une personne
const DEVANT := 0.36           # distance des pieds au meuble
const DEBUT_TRAVAIL := 8.0
const FIN_TRAVAIL := 17.5
const RENTRE := 19.5           # le soir, chacun rentre chez soi
const RENTRE_TARD := 21.5      # … sauf ceux qui traînent au bar
const TRAJET := 95.0           # on travaille à deux pas

## Ce qu'on fait devant un meuble : [posture, envie].
const USAGES := {"canape": ["sit", 5.0], "lit": ["sit", 0.7], "evier": ["oeuvre", 2.0], "cuisiniere": ["oeuvre", 2.5], "placard": ["oeuvre", 1.0],
	"frigo": ["oeuvre", 0.8], "table": ["oeuvre", 1.2], "bureau": ["oeuvre", 2.0], "etabli": ["oeuvre", 2.5], "etagere": ["oeuvre", 1.0],
	"rayon": ["oeuvre", 1.0], "comptoir": ["idle", 5.0], "armoire": ["oeuvre", 0.5]}

static var _places: Dictionary = {}
static var _lits: Dictionary = {}
static var _genes: Array = []      # ce qui gêne dans le bâtiment qu'on calcule


# --- Les places ---

static func places(building_id: int) -> Array:
	if not _places.has(building_id):
		_calcule(building_id)
	return _places[building_id]


## Les places dans les lits (deux dans un grand lit).
static func beds(building_id: int) -> Array:
	if not _lits.has(building_id):
		_calcule(building_id)
	return _lits[building_id]


## Le lit de cette personne : ceux d'une même maison ont des numéros qui se suivent.
static func bed_of(building_id: int, id: int) -> Dictionary:
	var l := beds(building_id)
	return {} if l.is_empty() else l[posmod(id, l.size())]


## Le lit au bord duquel se trouve ce dormeur, ou {} (il dort par terre).
static func bed_at(pos: Vector3, id: int) -> Dictionary:
	var b := Layout.building_at(pos)
	var sien := bed_of(int(b.get("id", -1)), id) if not b.is_empty() else {}
	if not sien.is_empty() and Vector2((sien["pos"] as Vector3).x - pos.x, (sien["pos"] as Vector3).z - pos.z).length() < 0.9:
		return sien
	var mieux := {}
	var dmin := 0.75
	for p: Dictionary in (beds(int(b["id"])) if not b.is_empty() else []):
		var d := Vector2((p["pos"] as Vector3).x - pos.x, (p["pos"] as Vector3).z - pos.z).length()
		if d < dmin:
			dmin = d
			mieux = p
	return mieux


static func _calcule(building_id: int) -> void:
	_places[building_id] = []
	_lits[building_id] = []
	var b := Layout.building(building_id)
	if b.is_empty():
		return
	var libres := _libres(b)
	var c: Vector3 = b["c"]
	for f: Dictionary in Layout.furniture(b):
		var genre := str(f.get("var", f["type"]))
		if genre == "lit2":
			genre = "lit"
		if not USAGES.has(genre):
			genre = str(f["type"])
		if not USAGES.has(genre):
			continue
		var usage: Array = USAGES[genre]
		var t: Vector3 = f["size"]
		var q: Vector3 = f["pos"]
		if genre == "lit":
			_lit(building_id, f, libres, c, b)
		var trouvees := 0
		for n: Vector3 in _faces(t, q, c, genre):
			var bord := absf(n.x) * t.x / 2.0 + absf(n.z) * t.z / 2.0
			var long := t.z if n.x != 0.0 else t.x
			for dec: float in ([-long / 4.0, long / 4.0] if long > 1.5 else [0.0]):
				var p := Vector3(q.x, 0.0, q.z) + n * (bord + DEVANT) + Vector3(absf(n.z), 0, absf(n.x)) * dec
				if not _peut(libres, p):
					continue
				# Assis, on tourne le dos au meuble ; sinon on lui fait face.
				var regard := n if usage[0] == "sit" else -n
				_places[building_id].append({"pos": p, "yaw": atan2(-regard.x, -regard.z), "mode": usage[0], "poids": usage[1], "quoi": genre})
				trouvees += 1
			if trouvees > 0 and genre != "table":
				break
	for w: Dictionary in Windows.of_building(building_id):
		var n: Vector3 = w["n"]
		var p := (w["pos"] as Vector3) * Vector3(1, 0, 1) - n * 0.7
		if _peut(libres, p):
			_places[building_id].append({"pos": p, "yaw": atan2(-n.x, -n.z), "mode": "idle", "poids": 0.8, "quoi": "fenetre"})


## Les côtés d'un meuble, le meilleur d'abord : un canapé s'ouvre vers la pièce, un vendeur se
## tient derrière son comptoir.
static func _faces(t: Vector3, q: Vector3, c: Vector3, genre: String) -> Array:
	var out := [Vector3(0, 0, 1), Vector3(0, 0, -1)] if t.x >= t.z else [Vector3(1, 0, 0), Vector3(-1, 0, 0)]
	var vers := c - q
	out.sort_custom(func(a: Vector3, z: Vector3) -> bool: return a.dot(vers) > z.dot(vers))
	if genre == "comptoir":
		out.reverse()
	if not genre in ["canape", "lit", "comptoir"]:
		out.append_array([Vector3(1, 0, 0), Vector3(-1, 0, 0)] if t.x >= t.z else [Vector3(0, 0, 1), Vector3(0, 0, -1)])
	return out


static func _lit(building_id: int, f: Dictionary, libres: Dictionary, c: Vector3, b: Dictionary) -> void:
	var t: Vector3 = f["size"]
	var q: Vector3 = f["pos"]
	var axe := Vector3(0, 0, 1) if t.z >= t.x else Vector3(1, 0, 0)
	# La tête est contre le mur le plus proche.
	var vers := q - c
	var demi := float(b["d"]) / 2.0 if axe.z != 0.0 else float(b["w"]) / 2.0
	var tete := axe * (1.0 if vers.dot(axe) >= 0.0 else -1.0)
	if demi - absf(vers.dot(axe)) > maxf(t.x, t.z) / 2.0 + 1.2:
		tete = axe
	var travers := Vector3(axe.z, 0, axe.x)
	var large := minf(t.x, t.z)
	# On s'y couche depuis la place libre la plus proche du bord : un de chaque côté d'un grand lit.
	for cote: float in ([1.0, -1.0] if large > 1.2 else [0.0]):
		var milieu := Vector3(q.x, 0, q.z) + travers * cote * large / 4.0
		var p := _proche(libres, milieu, large / 2.0 + 1.1)
		if p == Vector3.INF:
			p = _proche(libres, Vector3(q.x, 0, q.z) - tete * 1.2, 1.4)
		if p != Vector3.INF:
			_lits[building_id].append({"pos": p, "mode": "sleep",
				"lit": {"place": milieu - tete * 0.2 + Vector3(0, q.y + t.y / 2.0, 0), "cap": atan2(tete.x, tete.z)}})


## Les cases où une personne tient et qu'elle peut atteindre depuis la porte.
static func _libres(b: Dictionary) -> Dictionary:
	var rects := []
	for v: Array in Layout.building_boxes(b):
		var t: Vector3 = v[0]
		var q: Vector3 = v[1]
		if q.y - t.y / 2.0 < 1.7:
			rects.append(Rect2(q.x - t.x / 2.0, q.z - t.z / 2.0, t.x, t.z).grow(CORPS))
	var debut := Layout.doorstep(b, -0.5)
	var vus := {}
	_genes = rects
	var file := [_case(debut)]
	vus[file[0]] = true
	var i := 0
	while i < file.size():
		var v: Vector2i = file[i]
		i += 1
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var u: Vector2i = v + d
			if vus.has(u):
				continue
			var p := Vector2(u) * CASE
			if not Layout.inside(b, Vector3(p.x, 0, p.y)) or rects.any(func(r: Rect2) -> bool: return r.has_point(p)):
				continue
			vus[u] = true
			file.append(u)
	return vus


static func _case(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CASE), roundi(p.z / CASE))


static func _peut(libres: Dictionary, p: Vector3) -> bool:
	var ici := Vector2(p.x, p.z)
	if _genes.any(func(g: Rect2) -> bool: return g.grow(-0.02).has_point(ici)):
		return false
	var v := _case(p)
	for i in range(-1, 2):
		for j in range(-1, 2):
			if libres.has(v + Vector2i(i, j)) and (Vector2(v + Vector2i(i, j)) * CASE).distance_to(ici) < 0.36:
				return true
	return false


## La case libre la plus proche de ce point (à moins de "rayon"), ou INF.
static func _proche(libres: Dictionary, p: Vector3, rayon: float) -> Vector3:
	var mieux := Vector3.INF
	for v: Vector2i in libres:
		var q := Vector3(v.x * CASE, 0.0, v.y * CASE)
		if q.distance_to(p) < rayon:
			rayon = q.distance_to(p)
			mieux = q
	return mieux


## Une place au hasard des envies, qui ne soit ni prise ni celle qu'on quitte. {} s'il n'y en a pas.
static func pick(building_id: int, prises: Array, r: RandomNumberGenerator) -> Dictionary:
	var choix := []
	var total := 0.0
	for p: Dictionary in places(building_id):
		if prises.any(func(o: Vector3) -> bool: return Vector2(o.x - (p["pos"] as Vector3).x, o.z - (p["pos"] as Vector3).z).length() < 0.8):
			continue
		choix.append(p)
		total += float(p["poids"])
	var tire := r.randf() * total
	for p: Dictionary in choix:
		tire -= float(p["poids"])
		if tire <= 0.0:
			return p
	return {} if choix.is_empty() else choix[-1]


# --- Les habitudes de chacun (toujours les mêmes pour une même personne) ---

static func _part(id: int, quoi: int) -> float:
	return float(absi(hash([id, quoi])) % 1000) / 1000.0


## Son pas : il y a des gens pressés et d'autres qui flânent.
static func pace(id: int) -> float:
	return lerpf(0.82, 1.18, _part(id, 11))


static func bedtime(id: int) -> float:
	return lerpf(21.75, 23.5, _part(id, 12))


static func wakes(id: int) -> float:
	return lerpf(6.0, 7.6, _part(id, 13))


static func asleep(id: int, h: float) -> bool:
	return h >= bedtime(id) or h < wakes(id)


## Vrai s'il est l'heure d'être chez soi.
static func evening_in(id: int, h: float) -> bool:
	return h >= (RENTRE_TARD if _part(id, 14) < 0.15 else RENTRE + _part(id, 15) - 0.5)


## Le bâtiment où il travaille, ou -1 : un peu moins d'un habitant de logement sur deux.
static func work_of(id: int, home_id: int) -> int:
	var home := Layout.building(home_id)
	if home.is_empty() or not Layout.is_home(home) or _part(id, 16) > 0.45:
		return -1
	var lieux := []
	for b: Dictionary in Layout.buildings():
		if b["zone"] == home["zone"] and not Layout.is_home(b) and (b["c"] as Vector3).distance_to(home["c"]) < TRAJET:
			lieux.append(int(b["id"]))
	return -1 if lieux.is_empty() else lieux[absi(hash([id, 17])) % lieux.size()]


static func at_work(id: int, h: float) -> bool:
	return h >= DEBUT_TRAVAIL - 0.5 + _part(id, 18) and h < FIN_TRAVAIL + _part(id, 19)
