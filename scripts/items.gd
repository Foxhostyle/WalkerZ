extends RefCounted
## Catalogue des objets : apparence, place dans l'inventaire et effets.
##   cases : largeur x hauteur dans la grille de l'inventaire
##   effet : [ce que fait l'objet quand on l'utilise, valeur] (voir corps.gd, "soigner")
##   usage : le mot du menu ("Boire", "Manger"...)
##   poids : en kilos ; un sac lourd ralentit et essouffle
##   arme  : dégâts, portée (m), délai entre deux coups (s), recul infligé au zombie (s)

const TYPES := {
	"conserve": {"nom": "Boîte de conserve", "court": "Conserve", "couleur": Color(0.75, 0.75, 0.78),
		"taille": Vector3(0.14, 0.16, 0.14), "cases": Vector2i(1, 1), "poids": 0.45,
		"effet": ["manger", 40.0], "usage": "Manger"},
	"eau": {"nom": "Bouteille d'eau", "court": "Eau", "couleur": Color(0.3, 0.6, 0.95),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2), "poids": 1.0,
		"effet": ["boire", 45.0], "usage": "Boire"},
	"bandage": {"nom": "Bandage", "court": "Bandage", "couleur": Color(0.95, 0.95, 0.9),
		"taille": Vector3(0.16, 0.1, 0.16), "cases": Vector2i(1, 1), "poids": 0.1,
		"effet": ["bande", 0.0], "usage": "Bander une plaie"},
	"piles": {"nom": "Piles", "court": "Piles", "couleur": Color(0.9, 0.7, 0.1),
		"taille": Vector3(0.12, 0.08, 0.08), "cases": Vector2i(1, 1), "poids": 0.1},
	"antibiotiques": {"nom": "Antibiotiques", "court": "Antibio.", "couleur": Color(0.9, 0.3, 0.3),
		"taille": Vector3(0.1, 0.14, 0.1), "cases": Vector2i(1, 1), "poids": 0.05,
		"effet": ["antibio", 0.0], "usage": "Avaler"},
	"allumettes": {"nom": "Allumettes", "court": "Allum.", "couleur": Color(0.6, 0.35, 0.15),
		"taille": Vector3(0.14, 0.05, 0.1), "cases": Vector2i(1, 1), "poids": 0.05},
	"desinfectant": {"nom": "Désinfectant", "court": "Désinf.", "couleur": Color(0.45, 0.3, 0.6),
		"taille": Vector3(0.08, 0.18, 0.08), "cases": Vector2i(1, 1), "poids": 0.25,
		"effet": ["desinfecte", 0.0], "usage": "Nettoyer une plaie"},
	"attelle": {"nom": "Attelle", "court": "Attelle", "couleur": Color(0.55, 0.5, 0.42),
		"taille": Vector3(0.4, 0.06, 0.1), "cases": Vector2i(2, 1), "poids": 0.4,
		"effet": ["attelle", 0.0], "usage": "Immobiliser une fracture"},
	"planche": {"nom": "Planche", "court": "Planche", "couleur": Color(0.5, 0.4, 0.28),
		"taille": Vector3(0.14, 0.03, 0.9), "cases": Vector2i(1, 3), "poids": 1.5},
	"batte": {"nom": "Batte de baseball", "court": "Batte", "couleur": Color(0.72, 0.55, 0.32),
		"taille": Vector3(0.09, 0.09, 0.85), "cases": Vector2i(1, 4), "allonge": true, "poids": 0.9,
		"arme": {"degats": 25, "portee": 2.2, "delai": 0.9, "recul": 0.3}},
}

## Ce que vaut un coup à mains nues.
const POINGS := {"degats": 6, "portee": 1.6, "delai": 0.6, "recul": 0.0}


static func nom(type: String) -> String:
	if TYPES.has(type):
		return TYPES[type]["nom"]
	return type


static func is_weapon(type: String) -> bool:
	return TYPES.has(type) and TYPES[type].has("arme")


## Caractéristiques de combat de l'objet tenu ("" = mains nues).
static func arme(type: String) -> Dictionary:
	if is_weapon(type):
		return TYPES[type]["arme"]
	return POINGS


## Poids total d'un inventaire, en kilos.
static func poids(inventaire: Array) -> float:
	var total := 0.0
	for it in inventaire:
		total += float(TYPES[it["type"]].get("poids", 0.2))
	return total


## Modèle 3D de l'objet. La batte est créée debout, la poignée en bas.
static func make_mesh(type: String) -> MeshInstance3D:
	var info: Dictionary = TYPES[type]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = info["couleur"]
	var visual := MeshInstance3D.new()
	if type == "batte":
		var bat := CylinderMesh.new()
		bat.height = 0.85
		bat.top_radius = 0.036
		bat.bottom_radius = 0.017
		bat.radial_segments = 12
		bat.material = mat
		visual.mesh = bat
	else:
		var box := BoxMesh.new()
		box.size = info["taille"]
		box.material = mat
		visual.mesh = box
	return visual
