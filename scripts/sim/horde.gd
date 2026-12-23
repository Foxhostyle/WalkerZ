extends RefCounted
## Les morts ne se ressemblent pas, et ils ne restent pas seuls. Ici, les règles sans corps ni
## scène : ce qu'un mort devient selon la façon dont la personne est morte, comment il se
## dégrade avec les jours, où porte un coup, ce que pèse un groupe contre une porte, la
## grille qui évite de comparer tout le monde à tout le monde, et ce qui les empêche de se
## marcher dessus.
##
## Ce qu'un zombie a en plus dans sa fiche (voir population.gd) :
##   genre    : "traine" (la plupart), "vif" (court, les premières heures), "rampant"
##   hp_max   : sa solidité (carrure de la personne, état du corps)
##   vue, ouie: entre 0,7 et 1,3 : certains voient ou entendent mieux que d'autres
##   jambes   : dégâts reçus aux jambes ; au-delà d'un seuil, il ne se relève plus : il rampe
##   rapide   : petite différence d'allure d'un mort à l'autre

const Clock := preload("res://scripts/sim/clock.gd")

const HP := 100.0
const FRESH_HOURS := 10.0      # un « vif » court pendant ces heures-là
const SETTLE_HOURS := 24.0     # … puis ralentit jusqu'à traîner comme les autres
const ROT_HOURS := 96.0        # au bout de quatre jours, un mort est au plus bas
const RUN_SPEED := 4.4
const SHAMBLE_SPEED := 1.9
const CRAWL_SPEED := 0.7
const ROT_SPEED := 0.6         # part de son allure qu'il garde une fois dégradé
const ROT_SENSES := 0.75       # part de sa vue et de son ouïe
const ROT_DAMAGE := 1.3        # un corps pourri encaisse moins bien
const LEGS_LIMIT := 0.6        # part de sa solidité en coups aux jambes : il ne tient plus debout

const HEAD := 1.8              # un coup à la tête compte presque double
const LEGS := 0.5
const GROUND := 1.5            # frapper un mort à terre, de haut en bas
const HEAD_LOW := 1.45         # hauteur visée, sur un mort debout, pour toucher la tête
const HEAD_HIGH := 1.95
const HEAD_WIDTH := 0.22       # … et écart toléré de part et d'autre : il faut viser juste
const LEGS_HIGH := 0.75
const LYING_HIGH := 1.1        # au-dessus, le coup passe par-dessus un mort à terre

const ECART := 0.75            # deux morts plus proches que ça se gênent (m) : la largeur d'un corps
const POUSSEE := 1.4           # allure (m/s) à laquelle ils s'écartent quand ils sont l'un sur l'autre
const ECART_CADENCE := 0.1     # un corps refait ce calcul tous les dixièmes de seconde
const ECART_CALME := 0.06      # en deçà, la poussée ne vaut pas un pas : il reste où il est
const FERMETE := 3.0           # serré au tiers, il ne peut plus du tout avancer vers celui qui le gêne

const CASE := 16.0             # côté d'une case de la grille (m)
const DRIFT := 1.0             # dérive à chaque nouvelle errance (m) ; le double en groupe : un lieu par jour environ
const COHESION := 20.0         # distance à laquelle des morts font groupe


# --- Qui il devient ---

## Tire ce qui distingue un mort qui se relève. "cause" : "maladie" (mort de la fièvre, le
## corps intact), "devore" (tué par les morts : abîmé, souvent les jambes), "route" (un inconnu
## arrivé de loin, déjà usé).
static func profile(rng: RandomNumberGenerator, cause := "maladie") -> Dictionary:
	var genre := "traine"
	var tirage := rng.randf()
	var rampants: float = {"maladie": 0.04, "devore": 0.25, "route": 0.1}.get(cause, 0.04)
	var vifs: float = {"maladie": 0.18, "devore": 0.08, "route": 0.0}.get(cause, 0.1)
	if tirage < rampants:
		genre = "rampant"
	elif tirage < rampants + vifs:
		genre = "vif"
	# La carrure : des corps frêles, des corps massifs. Un corps dévoré a déjà beaucoup perdu.
	var carrure := rng.randf_range(0.65, 1.5)
	if cause == "devore":
		carrure *= 0.8
	var hp_max := snappedf(HP * carrure, 1.0)
	return {"genre": genre, "hp_max": hp_max, "hp": hp_max, "vue": rng.randf_range(0.7, 1.3), "ouie": rng.randf_range(0.7, 1.3),
		"jambes": hp_max * LEGS_LIMIT if genre == "rampant" else 0.0, "rapide": rng.randf_range(0.85, 1.15)}


## De 0 (tout juste relevé) à 1 (au plus bas) : les jours l'abîment.
static func rot(a: Dictionary) -> float:
	var heures := float(a.get("age", 0.0)) / Clock.HOUR
	return clampf((heures - FRESH_HOURS) / (ROT_HOURS - FRESH_HOURS), 0.0, 1.0)


## Allure de poursuite (m/s).
static func speed(a: Dictionary) -> float:
	var k := rot(a)
	var use := lerpf(1.0, ROT_SPEED, k) * float(a.get("rapide", 1.0))
	match a.get("genre", "traine"):
		"rampant":
			return CRAWL_SPEED * use
		"vif":
			var heures := float(a.get("age", 0.0)) / Clock.HOUR
			var frais := 1.0 - clampf((heures - FRESH_HOURS) / (SETTLE_HOURS - FRESH_HOURS), 0.0, 1.0)
			return lerpf(SHAMBLE_SPEED * use, RUN_SPEED * float(a.get("rapide", 1.0)), frais)
	# Des jambes abîmées le ralentissent avant de le jeter à terre.
	var boite := 1.0 - 0.4 * clampf(float(a.get("jambes", 0.0)) / maxf(1.0, float(a.get("hp_max", HP)) * LEGS_LIMIT), 0.0, 1.0)
	return SHAMBLE_SPEED * use * boite


static func sight_factor(a: Dictionary) -> float:
	return float(a.get("vue", 1.0)) * lerpf(1.0, ROT_SENSES, rot(a)) * (0.6 if a.get("genre", "") == "rampant" else 1.0)


static func hearing_factor(a: Dictionary) -> float:
	return float(a.get("ouie", 1.0)) * lerpf(1.0, ROT_SENSES, rot(a))


static func crawls(a: Dictionary) -> bool:
	return a.get("genre", "") == "rampant"


# --- Le corps à corps ---

const PRISE := 0.34            # part de ses assauts où il agrippe au lieu de frapper
const PRISE_MORSURE := 1.5     # secondes tenu avant la morsure : le temps de le repousser
const PRISE_LACHE := 2.1       # au-delà de cette distance, la prise est rompue
const PRISE_DEGATS := 14.0
const PRISE_ALLURE := 0.3      # ce qui reste d'allure à celui qu'on tient
const MORD_AU_VOL := 0.1       # part de ses coups qui mordent sans prise : rare, il faut tenir pour mordre
const POUSSE_PORTEE := 1.6
const POUSSE_DELAI := 0.9
const POUSSE_CHUTE := 0.25     # chance qu'un mort repoussé tombe
const POUSSE_RECUL := 4.6      # élan donné (m/s) : un bon mètre de gagné


## Vrai si cet assaut est une prise. Un mort qui rampe n'agrippe pas : il griffe et mord les jambes.
static func grabs(a: Dictionary, rng: RandomNumberGenerator) -> bool:
	return not crawls(a) and rng.randf() < PRISE


## Chance de se défaire d'une prise d'une poussée, seul, tenu par "combien" morts.
static func break_free(combien: int, force := 1.0) -> float:
	return clampf((0.8 if combien <= 1 else 0.25) * force, 0.05, 0.95)


# --- Les coups ---

const BALAYAGE := 0.4          # ce que vaut le coup d'une arme longue et lourde sur un second mort

## Ce qu'un coup atteint, parmi ce qui est à portée : [{i, part}]. Le premier (le mieux en face,
## puis le plus proche) prend tout ; une arme qui balaie en touche un second, bien moins fort.
## "a_portee" : [{i, dist, angle}] (angle : écart au regard, en radians, positif).
static func struck(a_portee: Array, balaie: bool) -> Array:
	var tri := a_portee.duplicate()
	tri.sort_custom(func(x: Dictionary, y: Dictionary) -> bool:
		return float(x["dist"]) + 1.5 * float(x["angle"]) < float(y["dist"]) + 1.5 * float(y["angle"]))
	var out := []
	for k in mini(tri.size(), 2 if balaie else 1):
		out.append({"i": tri[k]["i"], "part": 1.0 if k == 0 else BALAYAGE})
	return out


## Où porte un coup, d'après la hauteur visée sur le mort et l'écart de côté (m) :
## "tete", "torse", "jambes", "sol" (un mort à terre, frappé de haut en bas) ou "rate".
static func hit_zone(hauteur: float, ecart: float, a_terre: bool) -> String:
	if a_terre:
		return "sol" if hauteur <= LYING_HIGH else "rate"
	if hauteur > HEAD_HIGH + 0.35:
		return "rate"
	if hauteur >= HEAD_LOW and hauteur <= HEAD_HIGH and absf(ecart) <= HEAD_WIDTH:
		return "tete"
	if hauteur < LEGS_HIGH:
		return "jambes"
	return "torse"


## Applique un coup à la fiche d'un mort. Renvoie {degats, mort, tombe (secondes à terre),
## rampant (vrai s'il vient de perdre ses jambes)}. Seul un coup à la tête, ou sur un mort à
## terre, tue à coup sûr : un mort abattu d'un coup au corps peut n'être que sonné.
static func hit(a: Dictionary, zone: String, degats: float, rng: RandomNumberGenerator) -> Dictionary:
	var out := {"degats": 0.0, "mort": false, "tombe": 0.0, "rampant": false}
	if zone == "rate":
		return out
	var hp_max := float(a.get("hp_max", HP))
	var d := degats * lerpf(1.0, ROT_DAMAGE, rot(a))
	match zone:
		"tete":
			d *= HEAD
		"sol":
			d *= GROUND
		"jambes":
			d *= LEGS
			a["jambes"] = float(a.get("jambes", 0.0)) + degats
			if not crawls(a) and float(a["jambes"]) >= hp_max * LEGS_LIMIT:
				a["genre"] = "rampant"
				out["rampant"] = true
				out["tombe"] = 2.0
			elif rng.randf() < 0.35:
				out["tombe"] = rng.randf_range(2.0, 5.0)
		_:
			if rng.randf() < 0.12:
				out["tombe"] = rng.randf_range(2.0, 4.0)
	out["degats"] = d
	a["hp"] = float(a["hp"]) - d
	if float(a["hp"]) <= 0.0:
		if zone in ["torse", "jambes"] and not a.get("sonne", false) and rng.randf() < 0.3:
			# Il tombe comme mort. Il ne l'est pas : il se relèvera, une seule fois.
			a["hp"] = hp_max * 0.2
			a["sonne"] = true
			out["tombe"] = rng.randf_range(15.0, 35.0)
		else:
			out["mort"] = true
	return out


## Ce que vaut le coup d'un mort contre une porte ou une fenêtre quand d'autres poussent avec
## lui : un groupe enfonce bien plus vite qu'un seul.
static func door_damage(base: float, pressing: int) -> float:
	return base * (1.0 + 0.15 * float(clampi(pressing, 1, 6) - 1))


# --- La grille : qui est près de qui ---

static func cell(pos: Vector3) -> Vector2i:
	return Vector2i(int(floor(pos.x / CASE)), int(floor(pos.z / CASE)))


## Range les personnages debout par genre et par case : {kind: {case: [fiches]}}.
static func build_grid(actors: Dictionary) -> Dictionary:
	var out := {"zombie": {}, "civil": {}}
	for id in actors:
		var a: Dictionary = actors[id]
		if a["mode"] == "dead" or not out.has(a["kind"]):
			continue
		var cases: Dictionary = out[a["kind"]]
		var c := cell(a["pos"])
		if cases.has(c):
			cases[c].append(a)
		else:
			cases[c] = [a]
	return out


## Les fiches de ce genre rangées dans les cases que touche le cercle (à trier par distance).
static func grid_near(grid: Dictionary, kind: String, pos: Vector3, rayon: float) -> Array:
	var cases: Dictionary = grid.get(kind, {})
	var out := []
	if cases.is_empty():
		return out
	var x0 := int(floor((pos.x - rayon) / CASE))
	var x1 := int(floor((pos.x + rayon) / CASE))
	var z0 := int(floor((pos.z - rayon) / CASE))
	var z1 := int(floor((pos.z + rayon) / CASE))
	for cx in range(x0, x1 + 1):
		for cz in range(z0, z1 + 1):
			var c := Vector2i(cx, cz)
			if cases.has(c):
				out.append_array(cases[c])
	return out


# --- Ne pas se marcher dessus ---

## Ce que chaque voisin trop proche pèse sur un mort : pour chacun, un vecteur au sol qui
## l'en éloigne, d'autant plus long (jusqu'à 1) qu'il est près ; rien au-delà d'ECART. À deux,
## les poussées sont égales et opposées. "voisins" : les fiches des morts alentour, lui compris
## ou non (grid_near). Ceux qui gisent ou enjambent une fenêtre ne gênent pas.
static func press(a: Dictionary, voisins: Array, ecart := ECART) -> PackedVector3Array:
	var out := PackedVector3Array()
	var pos: Vector3 = a["pos"]
	var id := int(a["id"])
	var e2 := ecart * ecart
	for v: Dictionary in voisins:
		var p: Vector3 = v["pos"]
		var dx := pos.x - p.x
		var dz := pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 >= e2:
			continue
		var autre := int(v["id"])
		if autre == id or v["mode"] in ["dead", "down", "climb"]:
			continue
		var d := sqrt(d2)
		if d < 0.01:
			# Exactement au même endroit : chacun part de son côté, dans un sens tiré de leurs numéros.
			var angle := float(hash(Vector2i(mini(id, autre), maxi(id, autre))) % 628) / 100.0
			var sens := 1.0 if id < autre else -1.0
			dx = cos(angle) * sens
			dz = sin(angle) * sens
			d = 0.0
		else:
			dx /= d
			dz /= d
		var force := 1.0 - d / ecart
		out.append(Vector3(dx * force, 0.0, dz * force))
	return out


## La poussée d'ensemble : la somme de celles des voisins, de longueur 1 au plus, nulle quand
## elle ne vaut pas un pas (personne à moins d'ECART, ou cerné de tous côtés à égale distance).
static func separation(a: Dictionary, voisins: Array, ecart := ECART) -> Vector3:
	return _sum(press(a, voisins, ecart))


static func _sum(poussees: PackedVector3Array) -> Vector3:
	var total := Vector3.ZERO
	for p: Vector3 in poussees:
		total += p
	if total.length() < ECART_CALME:
		return Vector3.ZERO
	return total.limit_length(1.0)


const MEME_ENDROIT := 1.5      # deux buts plus proches que ça sont le même endroit (m)

## Vrai si un mort qui a déjà gagné "ici", et n'y a rien trouvé, n'a pas à suivre un voisin
## encore excité : celui-ci va au même endroit et ne voit personne. Sans cela, un seul
## retardataire tient toute une foule en éveil.
static func already_there(cherche: bool, ici: Vector3, son_but: Vector3, il_voit: bool) -> bool:
	return cherche and not il_voit and Vector2(ici.x - son_but.x, ici.z - son_but.z).length() < MEME_ENDROIT


## L'allure réelle d'un mort serré par d'autres. "move" : là où il voulait aller (m/s) ;
## "poussees" : ce que rend press. Il ne marche pas à travers ceux qui le touchent : la part de
## son élan dirigée vers chacun est retenue, d'autant plus qu'il en est près (il piétine
## derrière, ou glisse de côté), et l'ensemble l'écarte à l'allure POUSSEE. Devant une porte,
## c'est ce qui les fait s'entasser côte à côte au lieu de se fondre en un seul.
static func jostle(move: Vector3, poussees: PackedVector3Array) -> Vector3:
	if poussees.is_empty():
		return move
	for p: Vector3 in poussees:
		var force := p.length()
		if force <= 0.0:
			continue
		var n := p / force
		var contre := move.dot(n)
		if contre < 0.0:
			move -= n * (contre * minf(1.0, force * FERMETE))
	return move + _sum(poussees) * POUSSEE


# --- La dérive des groupes ---

## Où un mort sans proie va traîner ensuite : vers les siens s'il en a autour de lui, et dans
## le sens où son groupe dérive ce jour-là (le long de la route, d'un lieu vers l'autre).
## "voisins" : les fiches des morts proches (lui compris ou non).
static func wander_goal(a: Dictionary, voisins: Array, jour: int, rng: RandomNumberGenerator) -> Vector3:
	var pos: Vector3 = a["pos"]
	var centre := pos
	var meneur := int(a["id"])
	var n := 1
	for v: Dictionary in voisins:
		if v["mode"] == "dead" or int(v["id"]) == int(a["id"]):
			continue
		var p: Vector3 = v["pos"]
		if Vector2(p.x - pos.x, p.z - pos.z).length() > COHESION:
			continue
		centre += p
		n += 1
		meneur = mini(meneur, int(v["id"]))
	centre /= float(n)
	var sens := drift_dir(meneur, jour)
	# Seul, il tourne en rond ; à plusieurs, ils se resserrent et le groupe avance.
	var but := pos.lerp(centre, 0.6) if n > 1 else pos
	var ampleur := 8.0 if n > 1 else 12.0
	return Vector3(but.x + sens.x * DRIFT * (2.0 if n > 1 else 1.0) + rng.randf_range(-ampleur, ampleur), 0.0, but.z + sens.z * DRIFT + rng.randf_range(-ampleur, ampleur))


## Le sens de dérive d'un groupe pour la journée : vers l'est ou vers l'ouest, un peu de biais.
static func drift_dir(meneur: int, jour: int) -> Vector3:
	var h := hash(Vector2i(meneur, jour))
	return Vector3(1.0 if h % 2 == 0 else -1.0, 0.0, float((h / 2) % 5 - 2) * 0.15)
