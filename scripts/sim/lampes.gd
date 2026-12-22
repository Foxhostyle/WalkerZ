extends RefCounted
## L'éclairage intérieur, en règles seulement : les pièces de chaque bâtiment, le plafonnier et
## l'interrupteur de chacune (les mêmes chez tous les joueurs, au centimètre), qui allume à
## quelle heure. Un interrupteur reste où on l'a laissé, courant ou pas : une pièce n'est
## éclairée que s'il est levé ET que le bâtiment a du courant. L'hôte tient les interrupteurs
## (interrupteurs.gd) ; l'affichage est dans eclairage.gd.
##
## Une pièce : {id, building, cases (Rect2 au sol, en x et z), lampes (sous le plafond), inter
##   (l'interrupteur, au mur), n (vers la pièce), fenetres (numéros), neon}

const Layout := preload("res://scripts/layout.gd")
const Windows := preload("res://scripts/sim/windows.gd")

const PAR_BATIMENT := 16       # numéro d'une pièce : bâtiment * PAR_BATIMENT + rang
const PASSAGE := 1.75          # un trou plus étroit entre deux cloisons est un passage, pas une ouverture
const HAUTEUR := 1.15          # hauteur de l'interrupteur
const SUSPENDUE := 2.45        # hauteur de l'ampoule d'un logement
const NEON := 2.86             # hauteur d'un tube au plafond
const ECART := 6.5             # au plus, entre deux tubes d'une grande salle
const ECART_LOGEMENT := 8.5    # chez soi, une seule ampoule au milieu de la pièce
const VISEE := 0.17            # à combien du bouton le regard le prend encore
const PORTEE := 5.5            # jusqu'où un plafonnier donne assez de lumière pour lire
const SOMBRE := 0.45           # en dessous de cette clarté dehors, on allume
const OUBLI := 9               # un logement sur neuf laisse une lampe toute la nuit

## Ouverture au public ou au travail, par genre de bâtiment : [de, à].
const HORAIRES := {"magasin": [8.0, 20.0], "superette": [8.0, 21.0], "pharmacie": [8.5, 19.5], "quincaillerie": [8.0, 19.0],
	"garage": [8.0, 19.0], "bar": [9.0, 25.0], "ecole": [7.5, 18.0], "mairie": [8.0, 18.0], "universite": [7.5, 21.0],
	"entrepot": [6.0, 21.0], "usine": [5.5, 22.0]}
## Ceux qui ne ferment pas : on y veille toute la nuit.
const JOUR_ET_NUIT := ["hopital", "police", "caserne", "station"]

static var _all: Array = []
static var _by_id: Dictionary = {}
static var _by_building: Dictionary = {}
static var _by_window: Dictionary = {}


# --- Où elles sont ---

static func all() -> Array:
	if _all.is_empty():
		for b: Dictionary in Layout.buildings():
			_by_building[int(b["id"])] = _pieces(b)
			for p: Dictionary in _by_building[int(b["id"])]:
				_all.append(p)
				_by_id[int(p["id"])] = p
				for w: int in p["fenetres"]:
					_by_window[w] = int(p["id"])
	return _all


static func get_room(id: int) -> Dictionary:
	all()
	return _by_id.get(id, {})


static func of_building(building_id: int) -> Array:
	all()
	return _by_building.get(building_id, [])


## La pièce derrière cette fenêtre, ou -1.
static func of_window(window_id: int) -> int:
	all()
	return _by_window.get(window_id, -1)


## Le numéro de la pièce où se trouve ce point, ou -1.
static func room_at(pos: Vector3) -> int:
	var b := Layout.building_at(pos)
	return -1 if b.is_empty() else _room_in(of_building(int(b["id"])), pos)


static func _room_in(pieces: Array, pos: Vector3) -> int:
	var mieux := -1
	var dmin := 0.4      # dans l'épaisseur d'un mur : la pièce la plus proche
	for p: Dictionary in pieces:
		for r: Rect2 in p["cases"]:
			var d := Vector2(maxf(maxf(r.position.x - pos.x, pos.x - r.end.x), 0.0), maxf(maxf(r.position.y - pos.z, pos.z - r.end.y), 0.0)).length()
			if d < dmin:
				dmin = d
				mieux = int(p["id"])
	return mieux


## L'interrupteur que touche ce point du mur, ou -1.
static func switch_at(point: Vector3) -> int:
	if absf(point.y - HAUTEUR) > VISEE:
		return -1
	var b := Layout.building_at(point)
	for p: Dictionary in of_building(int(b.get("id", -1))):
		if (p["inter"] as Vector3).distance_to(point) <= VISEE:
			return int(p["id"])
	return -1


# --- Découpe d'un bâtiment en pièces ---

## Les cloisons laissent des passages : on les bouche pour savoir où finit une pièce, et c'est
## au bord de ces passages qu'on pose les interrupteurs.
static func _pieces(b: Dictionary) -> Array:
	var c: Vector3 = b["c"]
	var demi := Vector2(float(b["w"]), float(b["d"])) / 2.0 - Vector2.ONE * Layout.WALL / 2.0
	var x0 := c.x - demi.x
	var x1 := c.x + demi.x
	var z0 := c.z - demi.y
	var z1 := c.z + demi.y
	# Chaque cloison : [debout (le long de z), place, début, fin].
	var murs := []
	for m: Array in Layout.partitions(b):
		var t: Vector3 = m[0]
		var p: Vector3 = m[1]
		if t.z > t.x:
			murs.append([true, p.x, p.z - t.z / 2.0, p.z + t.z / 2.0])
		else:
			murs.append([false, p.z, p.x - t.x / 2.0, p.x + t.x / 2.0])
	var passages := []       # [debout, place, début, fin]
	for m: Array in murs:
		# De chaque bout, vers la première chose rencontrée : un mur, une autre cloison.
		for sens: float in [-1.0, 1.0]:
			var bout: float = m[2] if sens < 0.0 else m[3]
			var arret: float = (z0 if m[0] else x0) if sens < 0.0 else (z1 if m[0] else x1)
			for autre: Array in murs:
				var ou := INF
				if autre[0] == m[0]:
					if autre != m and absf(float(autre[1]) - float(m[1])) < 0.05:
						ou = autre[3] if sens < 0.0 else autre[2]
				elif float(m[1]) > float(autre[2]) - PASSAGE and float(m[1]) < float(autre[3]) + PASSAGE:
					ou = autre[1]
				if ou != INF and (ou - bout) * sens > -0.12 and (ou - arret) * sens < 0.0:
					arret = ou
			var trou := (arret - bout) * sens
			if trou > 0.12 and trou <= PASSAGE:
				passages.append([m[0], m[1], minf(bout, arret), maxf(bout, arret)])
	var bouche := murs + passages
	var xs := [x0, x1]
	var zs := [z0, z1]
	for m: Array in bouche:
		(xs if m[0] else zs).append(m[1])
		for k in [2, 3]:
			(zs if m[0] else xs).append(m[k])
	xs = _coupes(xs, x0, x1)
	zs = _coupes(zs, z0, z1)
	var nx := xs.size() - 1
	var nz := zs.size() - 1
	var numero := {}
	var groupes := []
	for i in nx:
		for j in nz:
			if numero.has(Vector2i(i, j)):
				continue
			var file := [Vector2i(i, j)]
			numero[file[0]] = groupes.size()
			var k := 0
			while k < file.size():
				var v: Vector2i = file[k]
				k += 1
				for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
					var u: Vector2i = v + d
					if u.x < 0 or u.y < 0 or u.x >= nx or u.y >= nz or numero.has(u):
						continue
					var debout := d.x != 0
					var place: float = xs[maxi(u.x, v.x)] if debout else zs[maxi(u.y, v.y)]
					var milieu: float = (zs[v.y] + zs[v.y + 1]) / 2.0 if debout else (xs[v.x] + xs[v.x + 1]) / 2.0
					if not bouche.any(func(m: Array) -> bool: return m[0] == debout and absf(float(m[1]) - place) < 0.1 and milieu > float(m[2]) and milieu < float(m[3])):
						numero[u] = groupes.size()
						file.append(u)
			groupes.append(file)
	# De la plus près de l'entrée à la plus au fond ; un recoin de moins de deux mètres carrés n'est pas une pièce.
	var porte := Vector3(c.x + float(b.get("px", 0.0)), 0.0, c.z + float(b["dir"]) * demi.y)
	var out := []
	for file: Array in groupes:
		var cases := []
		var aire := 0.0
		for v: Vector2i in file:
			var r := Rect2(xs[v.x], zs[v.y], xs[v.x + 1] - xs[v.x], zs[v.y + 1] - zs[v.y])
			cases.append(r)
			aire += r.get_area()
		if aire >= 2.0:
			out.append({"cases": cases, "building": int(b["id"]), "neon": not Layout.is_home(b)})
	for p: Dictionary in out:
		p["loin"] = _ecart(p["cases"], porte)
	out.sort_custom(func(a: Dictionary, z: Dictionary) -> bool: return a["loin"] < z["loin"])
	for i in out.size():
		out[i]["id"] = int(b["id"]) * PAR_BATIMENT + i
		out[i]["fenetres"] = []
		out[i]["lampes"] = _plafonniers(out[i])
	for w: Dictionary in Windows.of_building(int(b["id"])):
		var chez := _room_in(out, (w["pos"] as Vector3) - (w["n"] as Vector3) * 0.5)
		if chez >= 0:
			out[chez % PAR_BATIMENT]["fenetres"].append(int(w["id"]))
	for p: Dictionary in out:
		_interrupteur(b, p, porte, murs, passages)
	return out


static func _coupes(v: Array, de: float, a: float) -> Array:
	v.sort()
	var out := [de]
	for x: float in v:
		if x > float(out[-1]) + 0.12 and x < a - 0.12:
			out.append(x)
	out.append(a)
	return out


static func _ecart(cases: Array, p: Vector3) -> float:
	var d := INF
	for r: Rect2 in cases:
		d = minf(d, Vector2(maxf(maxf(r.position.x - p.x, p.x - r.end.x), 0.0), maxf(maxf(r.position.y - p.z, p.z - r.end.y), 0.0)).length())
	return d


## Les plafonniers : au milieu du plus grand rectangle de la pièce, puis de ce qui reste (une
## pièce en L en a deux) ; une grande salle en a une rangée.
static func _plafonniers(p: Dictionary) -> PackedVector3Array:
	var reste: Array = (p["cases"] as Array).duplicate()
	var y := NEON if p["neon"] else SUSPENDUE
	var pas := ECART if p["neon"] else ECART_LOGEMENT
	var out := PackedVector3Array()
	while not reste.is_empty():
		var mieux := Rect2()
		for a: Rect2 in reste:
			for z: Rect2 in reste:
				var r := a.merge(z)
				var plein := 0.0
				for k: Rect2 in reste:
					plein += k.intersection(r).get_area()
				if plein > r.get_area() - 0.05 and r.get_area() > mieux.get_area():
					mieux = r
		if out.size() > 0 and (mieux.get_area() < 7.0 or minf(mieux.size.x, mieux.size.y) < 1.5):
			break
		var nx := int(ceil(mieux.size.x / pas))
		var nz := int(ceil(mieux.size.y / pas))
		for i in nx:
			for j in nz:
				out.append(Vector3(mieux.position.x + mieux.size.x * (i + 0.5) / nx, y, mieux.position.y + mieux.size.y * (j + 0.5) / nz))
		reste = reste.filter(func(k: Rect2) -> bool: return not mieux.grow(0.01).encloses(k))
	return out


## L'interrupteur : au bord de l'entrée de la pièce, du côté de la poignée, là où rien ne le
## cache (ni meuble haut, ni fenêtre).
static func _interrupteur(b: Dictionary, p: Dictionary, porte: Vector3, murs: Array, passages: Array) -> void:
	var c: Vector3 = b["c"]
	var essais := []        # [place, vers la pièce]
	if float(p["loin"]) < 0.3:
		for dx: float in [0.24, 0.36, 0.5, -0.24, -0.36, -0.5]:
			essais.append([Vector3(porte.x + dx + signf(dx) * Layout.DOOR_W / 2.0, HAUTEUR, porte.z), Vector3(0, 0, -float(b["dir"]))])
	for t: Array in passages:
		for ecart: float in [0.2, 0.32, 0.45]:
			for bord in [2, 3]:
				var le_long: float = float(t[bord]) + (-ecart if bord == 2 else ecart)
				if not murs.any(func(m: Array) -> bool: return m[0] == t[0] and absf(float(m[1]) - float(t[1])) < 0.05 and le_long > float(m[2]) + 0.06 and le_long < float(m[3]) - 0.06):
					continue
				for cote: float in [-1.0, 1.0]:
					var n := Vector3(cote, 0, 0) if t[0] else Vector3(0, 0, cote)
					var m := Vector3(t[1], HAUTEUR, le_long) if t[0] else Vector3(le_long, HAUTEUR, t[1])
					essais.append([m + n * Layout.Towns.CLOISON / 2.0, n])
	# À défaut, n'importe quel pan de mur du bâtiment qui borde la pièce.
	var dx := float(b["w"]) / 2.0 - Layout.WALL
	var dz := float(b["d"]) / 2.0 - Layout.WALL
	for i in 24:
		var k := (i + 0.5) / 12.0 - 1.0
		for s: float in [-1.0, 1.0]:
			essais.append([Vector3(c.x + k * dx, HAUTEUR, c.z + s * dz), Vector3(0, 0, -s)])
			essais.append([Vector3(c.x + s * dx, HAUTEUR, c.z + k * dz), Vector3(-s, 0, 0)])
	for e: Array in essais:
		var ou: Vector3 = e[0]
		if _room_in([p], ou + (e[1] as Vector3) * 0.25) >= 0 and _ecart(p["cases"], ou + (e[1] as Vector3) * 0.25) < 0.01 and _libre(b, ou, e[1], porte):
			p["inter"] = _au_nu(b, ou, e[1])
			p["n"] = e[1]
			return
	p["inter"] = (p["lampes"][0] as Vector3) * Vector3(1, 0, 1) + Vector3(0, HAUTEUR, 0)
	p["n"] = Vector3.FORWARD
	p["perdu"] = true


## Le long d'un mur extérieur, la plaque se pose sur sa face intérieure.
static func _au_nu(b: Dictionary, ou: Vector3, n: Vector3) -> Vector3:
	var c: Vector3 = b["c"]
	var dx := float(b["w"]) / 2.0 - Layout.WALL
	var dz := float(b["d"]) / 2.0 - Layout.WALL
	if n.z != 0.0 and absf(absf(ou.z - c.z) - dz) < 0.12:
		ou.z = c.z + signf(ou.z - c.z) * dz
	elif n.x != 0.0 and absf(absf(ou.x - c.x) - dx) < 0.12:
		ou.x = c.x + signf(ou.x - c.x) * dx
	return ou


static func _libre(b: Dictionary, ou: Vector3, n: Vector3, porte: Vector3) -> bool:
	if absf(ou.x - porte.x) < Layout.DOOR_W / 2.0 + 0.1 and absf(ou.z - porte.z) < 0.3:
		return false
	var devant := ou + n * 0.3
	for f: Dictionary in Layout.furniture(b):
		var t: Vector3 = f["size"]
		var q: Vector3 = f["pos"]
		if q.y + t.y / 2.0 > 1.0 and absf(devant.x - q.x) < t.x / 2.0 + 0.2 and absf(devant.z - q.z) < t.z / 2.0 + 0.2:
			return false
	for w: Dictionary in Windows.of_building(int(b["id"])):
		var d: Vector3 = (w["pos"] as Vector3) - ou
		if Vector2(d.x, d.z).length() < float(w["l"]) / 2.0 + 0.2:
			return false
	return true


# --- Ce qui éclaire ---

## Vrai si cette pièce est éclairée. "leves" : les interrupteurs levés ; "alimentes" : les
## bâtiments branchés sur un groupe électrogène.
static func lit(id: int, leves: Dictionary, flags: Dictionary, ruines := {}) -> bool:
	var b := id / PAR_BATIMENT
	return leves.has(id) and not ruines.has(b) and (flags.get("courant", true) or (flags.get("alimentes", []) as Array).has(b))


## Vrai si un plafonnier allumé donne sur ce point : on y voit assez pour lire et fouiller.
static func light_at(pos: Vector3, leves: Dictionary, flags: Dictionary, ruines := {}) -> bool:
	var ici := room_at(pos)
	if ici < 0:
		return false
	if lit(ici, leves, flags, ruines):
		return true
	for p: Dictionary in of_building(ici / PAR_BATIMENT):
		if lit(int(p["id"]), leves, flags, ruines):
			for l: Vector3 in p["lampes"]:
				if Vector2(l.x - pos.x, l.z - pos.z).length() < PORTEE:
					return true
	return false


## Les fenêtres éclairées de l'intérieur (leur numéro) : barricadée ou rideau tiré, rien ne se voit.
static func lit_windows(leves: Dictionary, flags: Dictionary, etats := {}, ruines := {}) -> Array:
	var out := []
	for id: int in leves:
		if not lit(id, leves, flags, ruines):
			continue
		for w: int in get_room(id).get("fenetres", []):
			if not etats.has(w) or not Windows.blocks_sight(etats[w]):
				out.append(w)
	return out


# --- Qui allume, et quand ---

static func _ouvert(genre: String, h: float) -> bool:
	if JOUR_ET_NUIT.has(genre):
		return true
	var de_a: Array = HORAIRES.get(genre, [8.0, 19.0])
	return (h >= float(de_a[0]) and h < float(de_a[1])) or h + 24.0 < float(de_a[1])


## Ce que veulent les gens du lieu pour cette pièce : 1 allumée, 0 éteinte, -1 personne ne s'en
## occupe (l'interrupteur reste comme il est). "jour" : clarté dehors, de 0 à 1.
## "gens" (logement) : {vivants : ceux qui habitent là, eveilles : ceux qui y sont, éveillés,
## pieces : les pièces où ils se tiennent}.
static func wish(p: Dictionary, heure: float, jour: float, gens: Dictionary) -> int:
	var b := Layout.building(int(p["building"]))
	var id := int(p["id"])
	if int(b["id"]) == Layout.PLAYER_HOME:
		return -1
	var sombre: bool = jour < SOMBRE or (p["fenetres"] as Array).is_empty()
	if not Layout.is_home(b):
		if not _ouvert(b["kind"], heure):
			return 0
		return 1
	if int(gens.get("vivants", 0)) <= 0:
		return -1
	var tirage := absi(hash([id, 977]))
	if int(gens.get("eveilles", 0)) <= 0:
		# Personne, ou tout le monde dort : une lampe oubliée ici ou là.
		return 1 if jour < SOMBRE and id % PAR_BATIMENT == 0 and tirage % OUBLI == 0 else 0
	if not sombre:
		return 0
	if (gens.get("pieces", {}) as Dictionary).has(id) or (jour < SOMBRE and id % PAR_BATIMENT == 0):
		return 1
	return 1 if jour < SOMBRE and tirage % 3 == 0 else 0
