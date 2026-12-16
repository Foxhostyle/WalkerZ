extends RefCounted
## Ce qui pèse, se pousse, se lance et tombe : les règles, sans scène ni moteur physique.
## L'hôte les applique (server.gd) ; la chute des corps et la course des objets, elles, sont
## jouées par le moteur physique (Jolt) : scripts/chute.gd et world.gd.

# --- Meubles qu'on pousse ---

## Poids (kg) des meubles qui se déplacent, par genre ("var" du meuble, sinon son type). Ceux
## qui n'y sont pas sont fixés au mur ou au sol (évier, placard de cuisine, étagère, comptoir…).
const POIDS := {"pupitre": 12.0, "chevet": 9.0, "table": 28.0, "caisse": 35.0, "bureau": 45.0, "canape": 55.0,
	"casier": 60.0, "armoire": 85.0, "frigo": 95.0}
const A_DEUX := 90.0          # à partir de ce poids, il faut être deux
const PORTEE := 1.7           # distance au meuble (m) pour le pousser
const BRUIT_BASE := 3.0
const HAUT_PORTE := 0.7       # un meuble plus bas que ça ne cale pas une porte
const PASSAGE := 0.55         # largeur qu'il faut à un corps pour se glisser
const COGNE := 12.0           # ce qu'un mort seul arrache à un meuble coincé, à chaque poussée
const MARGE := 0.01


static func genre(f: Dictionary) -> String:
	return str(f.get("var", f.get("type", "")))


static func movable(f: Dictionary) -> bool:
	return POIDS.has(genre(f))


static func weight(f: Dictionary) -> float:
	return float(POIDS.get(genre(f), 0.0))


## Combien il faut être pour le déplacer. "force" : 1 pour un bras ordinaire, plus pour un costaud.
static func pushers_needed(kg: float, force := 1.0) -> int:
	return 2 if kg >= A_DEUX * maxf(force, 0.5) else 1


## Vitesse (m/s) d'un meuble qu'on pousse : un chevet suit le pas, une armoire se gagne
## centimètre par centimètre. À deux, on va plus vite, pas deux fois.
static func push_speed(kg: float, force := 1.0, pousseurs := 1) -> float:
	if kg <= 0.0 or pousseurs < pushers_needed(kg, force):
		return 0.0
	return clampf(1.4 * force * (1.0 + 0.6 * float(pousseurs - 1)) / (1.0 + kg / 22.0), 0.12, 1.2)


## Temps (s) pour le déplacer de "distance" mètres, ou INF si on n'est pas assez.
static func push_time(kg: float, distance: float, force := 1.0, pousseurs := 1) -> float:
	var v := push_speed(kg, force, pousseurs)
	return INF if v <= 0.0 else distance / v


## Distance (m) à laquelle on entend un meuble racler le sol.
static func push_noise(kg: float) -> float:
	return clampf(BRUIT_BASE + kg * 0.12, 4.0, 16.0)


## Ce qu'un groupe de morts pèse contre un obstacle (voir Horde.door_damage : même idée).
static func crowd(n: int) -> float:
	return 1.0 + 0.6 * float(clampi(n, 1, 5) - 1)


## De combien (m) les morts repoussent un meuble à chaque poussée.
static func shove(kg: float, n := 1) -> float:
	return clampf(0.7 * crowd(n) / (1.0 + kg / 18.0), 0.04, 0.6)


## Nombre de poussées qu'il faut aux morts pour le repousser de "distance" mètres.
static func shoves_needed(kg: float, distance: float, n := 1) -> int:
	return int(ceil(distance / shove(kg, n)))


## Ce qu'un meuble coincé (contre un mur, un autre meuble) encaisse avant de céder.
static func solidity(kg: float) -> float:
	return 25.0 + kg * 0.7


## Ce qu'il perd à chaque poussée quand il ne peut plus reculer.
static func shove_damage(n := 1) -> float:
	return COGNE * crowd(n)


## Ce que coûte à un mort, sur la grille de chemins, de passer par un meuble déplacé.
static func path_cost(kg: float) -> float:
	return 8.0 + kg * 0.5


## Vrai si ce meuble cale la porte : assez haut, tout contre elle, et ne laissant de part et
## d'autre aucun passage où un corps se glisse. Les portes sont toutes dans un mur le long de x.
static func blocks_door(size: Vector3, pos: Vector3, porte: Vector3, large: float) -> bool:
	if pos.y + size.y / 2.0 < HAUT_PORTE:
		return false
	if absf(pos.z - porte.z) - size.z / 2.0 > PASSAGE:
		return false
	var gauche := (pos.x - size.x / 2.0) - (porte.x - large / 2.0)
	var droite := (porte.x + large / 2.0) - (pos.x + size.x / 2.0)
	return maxf(gauche, droite) < PASSAGE


## Part des coups qu'encaisse encore une porte calée par un meuble de ce poids.
static func door_hold(kg: float) -> float:
	return 1.0 / (1.0 + kg / 60.0)


## Vrai si le meuble occupe l'endroit où l'on prend pied en enjambant une fenêtre.
static func blocks_landing(size: Vector3, pos: Vector3, pied: Vector3) -> bool:
	return absf(pied.x - pos.x) < size.x / 2.0 + 0.25 and absf(pied.z - pos.z) < size.z / 2.0 + 0.25


## Déplace un volume droit (taille, centre) de "delta" sur le plan, en glissant le long de ce
## qui l'arrête. "obstacles" : [taille, centre] ; "bornes" : rectangle (x, z) où son centre doit
## rester (Rect2 vide : pas de borne). Renvoie le nouveau centre.
static func slide(size: Vector3, pos: Vector3, delta: Vector3, obstacles: Array, bornes := Rect2()) -> Vector3:
	var out := pos
	for axe: int in [0, 2]:
		var d: float = delta[axe]
		if absf(d) < 0.00001:
			continue
		var autre := 2 - axe
		var but: float = out[axe] + d
		for o: Array in obstacles:
			var os: Vector3 = o[0]
			var op: Vector3 = o[1]
			if absf(op.y - out.y) >= (os.y + size.y) / 2.0 - MARGE:
				continue    # au-dessus ou en dessous
			if absf(op[autre] - out[autre]) >= (os[autre] + size[autre]) / 2.0 - MARGE:
				continue    # à côté
			var ecart: float = (os[axe] + size[axe]) / 2.0
			if absf(op[axe] - out[axe]) < ecart - MARGE * 2.0:
				continue    # déjà l'un dans l'autre : on ne s'y coince pas davantage
			if d > 0.0 and op[axe] > out[axe]:
				but = minf(but, op[axe] - ecart)
			elif d < 0.0 and op[axe] < out[axe]:
				but = maxf(but, op[axe] + ecart)
		# Jamais en arrière de là d'où l'on part.
		out[axe] = maxf(but, out[axe]) if d > 0.0 else minf(but, out[axe])
	if bornes.size != Vector2.ZERO:
		out.x = clampf(out.x, bornes.position.x, bornes.end.x)
		out.z = clampf(out.z, bornes.position.y, bornes.end.y)
	return out


## Où le centre d'un meuble peut aller dans un bâtiment de centre "c", large de "w" et profond
## de "d" (murs d'épaisseur "mur") : il ne sort pas, même par la porte.
static func bounds(c: Vector3, w: float, d: float, mur: float, size: Vector3) -> Rect2:
	var dx := maxf(0.0, w / 2.0 - mur / 2.0 - size.x / 2.0)
	var dz := maxf(0.0, d / 2.0 - mur / 2.0 - size.z / 2.0)
	return Rect2(c.x - dx, c.z - dz, dx * 2.0, dz * 2.0)


# --- Objets qu'on lance ---

const VERRE := ["alcool", "bocal", "bocal_legumes"]     # ce qui éclate en touchant le sol
const METAL := ["boite_vide", "conserve", "conserve_ouverte", "soda", "casserole", "casserole_eau", "seau", "marteau", "hache", "scie",
	"couteau", "ouvre_boite", "jerrican", "jerrican_eau", "pied_de_biche", "beche"]
const LANCER_MAX := 6.0       # au-delà (kg), on ne lance pas : on lâche
const LANCER_DELAI := 0.8     # secondes entre deux lancers
const GRAVITE := 9.8
const BRUIT_VERRE := 24.0
const BRUIT_METAL := 12.0


static func throwable(kg: float) -> bool:
	return kg > 0.0 and kg <= LANCER_MAX


## Vitesse (m/s) à laquelle l'objet quitte la main : une boîte vide part vite, une hache non.
static func throw_speed(kg: float, force := 1.0) -> float:
	return clampf(15.0 * force / (1.0 + kg * 0.55), 3.0, 16.0)


## Vitesse de départ, d'après le regard (lacet, tangage) : on lance un peu au-dessus de ce qu'on vise.
static func throw_velocity(yaw: float, pitch: float, vitesse: float) -> Vector3:
	var p := clampf(pitch + 0.12, -1.3, 1.3)
	return Vector3(-sin(yaw) * cos(p), sin(p), -cos(yaw) * cos(p)) * vitesse


## Portée (m) sur terrain plat d'un objet lancé de la hauteur "h" (sans frottement de l'air).
static func throw_range(vitesse: float, pitch: float, h := 1.5) -> float:
	var vy := vitesse * sin(pitch)
	var vx := vitesse * cos(pitch)
	return vx * (vy + sqrt(vy * vy + 2.0 * GRAVITE * maxf(h, 0.0))) / GRAVITE


## Vrai si l'objet se brise en touchant quelque chose à cette vitesse.
static func breaks(type: String, vitesse: float) -> bool:
	return VERRE.has(type) and vitesse >= 3.0


## Distance (m) à laquelle on entend l'objet toucher le sol ou un mur.
static func impact_noise(type: String, kg: float, vitesse: float) -> float:
	var elan := clampf(vitesse / 6.0, 0.3, 1.0)
	if breaks(type, vitesse):
		return BRUIT_VERRE
	if METAL.has(type):
		return BRUIT_METAL * elan
	return clampf(4.0 + kg * 4.0, 3.0, 12.0) * elan


## Ce qu'un objet lancé fait à qui le reçoit : rien s'il est léger, un peu s'il est lourd.
static func throw_damage(kg: float, vitesse: float) -> float:
	if kg < 0.4 or vitesse < 3.0:
		return 0.0
	return minf(25.0, kg * vitesse * 1.2)


# --- Corps qui tombent ---

const CHUTES_MAX := 12        # corps qui tombent en même temps chez un joueur ; les autres se couchent d'un bloc
const CHUTE_SECONDES := 4.0   # après quoi le corps se fige
const CHUTE_LAISSE := 0.9     # distance (m) dont le corps peut s'écarter de l'endroit décidé par l'hôte
const CHUTE_VUE := 45.0       # au-delà, on ne calcule pas la chute


## Élan (m/s) donné au corps par le coup qui l'abat, et où il porte : "tete", "torse", "jambes".
static func fall_push(degats: float, zone: String) -> Dictionary:
	var v := clampf(1.2 + degats * 0.05, 1.2, 4.5)
	if zone == "tete":
		v *= 1.3
	return {"vitesse": v, "zone": zone if zone in ["tete", "jambes"] else "torse"}


static func fall_allowed(actives: int, distance: float) -> bool:
	return actives < CHUTES_MAX and distance <= CHUTE_VUE


## Ramène un point dans le cercle de rayon "laisse" autour de l'ancre (sur le plan).
static func leash(pos: Vector3, ancre: Vector3, laisse := CHUTE_LAISSE) -> Vector3:
	var d := Vector3(pos.x - ancre.x, 0.0, pos.z - ancre.z)
	if d.length() <= laisse:
		return pos
	d = d.normalized() * laisse
	return Vector3(ancre.x + d.x, pos.y, ancre.z + d.z)
