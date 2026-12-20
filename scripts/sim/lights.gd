extends RefCounted
## Les lumières de la vallée, en règles seulement : quand les lampadaires s'allument, quelles
## fenêtres sont éclairées, ce que donne la lune selon le temps qu'il fait. Tout dépend du
## courant (flags["courant"]) : à la coupure, tout s'éteint. L'affichage est dans eclairage.gd.

const Layout := preload("res://scripts/layout.gd")
const Windows := preload("res://scripts/sim/windows.gd")

const SOIR := 18.5            # les lampadaires s'allument (c'est l'heure où le jeu passe au crépuscule)
const MATIN := 6.5            # … et s'éteignent
const COUCHER := 23.5         # la plupart des gens éteignent
const PART_ALLUMEE := 4       # une fenêtre de logement sur quatre est éclairée le soir
const PART_VEILLE := 5        # parmi elles, une sur cinq reste allumée toute la nuit
const TETE := 4.2             # hauteur de la lanterne d'un lampadaire

## Ce que donne la lune : 1 = la nuit d'avant (presque noire en forêt). Par temps clair elle
## éclaire assez pour deviner les troncs ; sous la pluie ou dans le brouillard, presque rien.
const LUNE := {"clair": 2.6, "couvert": 1.3, "pluie": 0.8, "brouillard": 1.0}

static var _lampadaires: PackedVector3Array = PackedVector3Array()


## Vrai s'il fait assez sombre pour que les lumières des rues et des maisons soient allumées.
static func is_evening(heure: float) -> bool:
	return heure >= SOIR or heure < MATIN


## Vrai si les lampadaires éclairent : le soir et la nuit, tant qu'il y a du courant.
static func street_on(heure: float, courant: bool) -> bool:
	return courant and is_evening(heure)


## Positions des lanternes des lampadaires (les villes en ont, le lotissement non).
static func street_lamps() -> PackedVector3Array:
	if _lampadaires.is_empty():
		for z: Dictionary in Layout.ZONES:
			for o: Dictionary in Layout.street_plan(z["id"])["objets"]:
				if o["t"] == "lampadaire":
					var p: Vector3 = o["pos"]
					# La lanterne est au bout de la crosse, tournée vers la chaussée.
					var vers_route := -signf(p.z) if absf(p.z) < 12.0 else 0.0
					_lampadaires.append(Vector3(p.x, TETE, p.z + vers_route * 0.7))
	return _lampadaires


## Vrai si cette fenêtre est éclairée de l'intérieur à cette heure : un logement, du courant,
## pas une ruine. Une sur quatre le soir ; quelques-unes veillent toute la nuit. Le choix ne
## dépend que du numéro de la fenêtre : tous les joueurs voient les mêmes.
static func window_lit(id: int, heure: float, courant: bool, ruine := false) -> bool:
	if not courant or ruine or not is_evening(heure):
		return false
	var b := Layout.building(id / Windows.PAR_BATIMENT)
	if b.is_empty() or not Layout.is_home(b) or int(b["id"]) == Layout.PLAYER_HOME:
		return false
	var tirage := absi(hash([id, 977]))
	if tirage % PART_ALLUMEE != 0:
		return false
	if heure >= SOIR and heure < COUCHER:
		return true
	return (tirage / PART_ALLUMEE) % PART_VEILLE == 0


## Les fenêtres éclairées en ce moment (leur numéro). "etats" : celles qui ont changé (une
## fenêtre barricadée ou au rideau tiré ne montre rien) ; "ruines" : bâtiments détruits.
static func lit_windows(heure: float, courant: bool, etats := {}, ruines := {}) -> Array:
	var out := []
	if not courant or not is_evening(heure):
		return out
	for w: Dictionary in Windows.all():
		var id := int(w["id"])
		if not window_lit(id, heure, courant, ruines.has(id / Windows.PAR_BATIMENT)):
			continue
		if etats.has(id) and Windows.blocks_sight(etats[id]):
			continue
		out.append(id)
	return out


## Les fenêtres où veille un survivant (bougie, lampe : pas besoin de courant) : une par maison
## de "maisons", la première que rien ne masque. Barricadée ou rideau tiré, on ne voit rien.
static func glow_windows(maisons: Array, heure: float, etats := {}) -> Array:
	var out := []
	if not is_evening(heure):
		return out
	for b in maisons:
		for w: Dictionary in Windows.of_building(int(b)):
			var id := int(w["id"])
			if etats.has(id) and Windows.blocks_sight(etats[id]):
				continue
			out.append(id)
			break
	return out


## Le clair de lune selon le temps : facteur appliqué à la lumière de la nuit (voir LUNE).
static func moonlight(meteo: String) -> float:
	return float(LUNE.get(meteo, 1.0))


## Parmi des points, les "n" plus proches de "pos" à moins de "rayon" mètres : là où l'on pose
## les quelques vraies lumières (les autres lanternes ne sont que des points lumineux).
static func nearest(points: PackedVector3Array, pos: Vector3, n: int, rayon: float) -> Array:
	var proches := []
	for p: Vector3 in points:
		var d := Vector2(p.x - pos.x, p.z - pos.z).length()
		if d <= rayon:
			proches.append([d, p])
	proches.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out := []
	for i in mini(n, proches.size()):
		out.append(proches[i][1])
	return out
