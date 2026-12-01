extends RefCounted
## Catalogue des objets : apparence, place dans l'inventaire et effets.
##   cases : largeur x hauteur dans la grille de l'inventaire
##   soin  : points de vie rendus quand on l'utilise
##   arme  : dégâts, portée (m), délai entre deux coups (s), recul infligé au zombie (s)

const TYPES := {
	"conserve": {"nom": "Boîte de conserve", "court": "Conserve", "couleur": Color(0.75, 0.75, 0.78),
		"taille": Vector3(0.14, 0.16, 0.14), "cases": Vector2i(1, 1)},
	"eau": {"nom": "Bouteille d'eau", "court": "Eau", "couleur": Color(0.3, 0.6, 0.95),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2)},
	"bandage": {"nom": "Bandage", "court": "Bandage", "couleur": Color(0.95, 0.95, 0.9),
		"taille": Vector3(0.16, 0.1, 0.16), "cases": Vector2i(1, 1), "soin": 30},
	"piles": {"nom": "Piles", "court": "Piles", "couleur": Color(0.9, 0.7, 0.1),
		"taille": Vector3(0.12, 0.08, 0.08), "cases": Vector2i(1, 1)},
	"antibiotiques": {"nom": "Antibiotiques", "court": "Antibio.", "couleur": Color(0.9, 0.3, 0.3),
		"taille": Vector3(0.1, 0.14, 0.1), "cases": Vector2i(1, 1)},
	"allumettes": {"nom": "Allumettes", "court": "Allum.", "couleur": Color(0.6, 0.35, 0.15),
		"taille": Vector3(0.14, 0.05, 0.1), "cases": Vector2i(1, 1)},
	"batte": {"nom": "Batte de baseball", "court": "Batte", "couleur": Color(0.72, 0.55, 0.32),
		"taille": Vector3(0.09, 0.09, 0.85), "cases": Vector2i(1, 4), "allonge": true,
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
