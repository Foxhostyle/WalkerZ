extends RefCounted
## Catalogue des objets : apparence, place dans l'inventaire et effets.
##   cases : largeur x hauteur dans la grille de l'inventaire
##   effet : [ce que fait l'objet quand on l'utilise, valeur] (voir corps.gd, "soigner")
##   usage : le mot du menu ("Boire", "Manger"...)
##   poids : en kilos ; un sac lourd ralentit et essouffle
##   perime : durée de conservation en jours de jeu (un jour = une heure) ; passé ce délai,
##            l'objet est avarié et peut rendre malade
##   risque : chance de tomber malade en le consommant, même frais (l'eau du robinet)
##   vide  : ce qu'il reste en main après usage (la bouteille vide)
##   charge : pour la lampe, l'autonomie de piles neuves, en secondes
##   arme  : dégâts au corps (ils déséquilibrent), portée (m), délai entre deux coups (s),
##           recul infligé au zombie (s), "tete" : ce qu'un coup enlève au crâne (sur 100),
##           "pointe" : planté dans le crâne, il tue d'un coup ;
##           "solidite" : nombre de coups portés avant qu'elle casse ;
##           "feu" : arme à feu, qui tire à distance tant qu'elle est chargée ("coups" : sa contenance)

const TYPES := {
	"conserve": {"nom": "Boîte de conserve", "court": "Conserve", "couleur": Color(0.75, 0.75, 0.78),
		"taille": Vector3(0.14, 0.16, 0.14), "cases": Vector2i(1, 1), "poids": 0.45,
		"effet": ["manger", 40.0], "usage": "Manger"},
	"eau": {"nom": "Bouteille d'eau", "court": "Eau", "couleur": Color(0.3, 0.6, 0.95),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2), "poids": 1.0,
		"effet": ["boire", 45.0], "usage": "Boire", "vide": "bouteille_vide"},
	"eau_robinet": {"nom": "Bouteille d'eau du robinet", "court": "Eau rob.", "couleur": Color(0.45, 0.6, 0.7),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2), "poids": 1.0,
		"effet": ["boire", 45.0], "usage": "Boire (eau du robinet)", "vide": "bouteille_vide", "risque": 0.3},
	"bouteille_vide": {"nom": "Bouteille vide", "court": "Vide", "couleur": Color(0.7, 0.8, 0.85),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2), "poids": 0.05,
		"effet": ["pluie", 0.0], "usage": "Remplir sous la pluie"},
	"pastilles": {"nom": "Pastilles de purification", "court": "Pastilles", "couleur": Color(0.85, 0.85, 0.6),
		"taille": Vector3(0.08, 0.04, 0.06), "cases": Vector2i(1, 1), "poids": 0.02,
		"effet": ["purifier", 0.0], "usage": "Purifier une bouteille d'eau du robinet"},
	"pain": {"nom": "Pain", "court": "Pain", "couleur": Color(0.72, 0.52, 0.3),
		"taille": Vector3(0.35, 0.1, 0.12), "cases": Vector2i(2, 1), "poids": 0.4,
		"effet": ["manger", 35.0], "usage": "Manger", "perime": 1.5},
	"fruits": {"nom": "Fruits", "court": "Fruits", "couleur": Color(0.75, 0.3, 0.2),
		"taille": Vector3(0.14, 0.1, 0.14), "cases": Vector2i(1, 1), "poids": 0.3,
		"effet": ["manger", 18.0], "usage": "Manger", "perime": 2.5},
	"biscuits": {"nom": "Biscuits", "court": "Biscuits", "couleur": Color(0.8, 0.65, 0.35),
		"taille": Vector3(0.16, 0.06, 0.1), "cases": Vector2i(1, 1), "poids": 0.2,
		"effet": ["manger", 22.0], "usage": "Manger"},
	"bandage": {"nom": "Bandage", "court": "Bandage", "couleur": Color(0.95, 0.95, 0.9),
		"taille": Vector3(0.16, 0.1, 0.16), "cases": Vector2i(1, 1), "poids": 0.1,
		"effet": ["bande", 0.0], "usage": "Bander une plaie"},
	"piles": {"nom": "Piles", "court": "Piles", "couleur": Color(0.9, 0.7, 0.1),
		"taille": Vector3(0.12, 0.08, 0.08), "cases": Vector2i(1, 1), "poids": 0.1,
		"effet": ["piles", 0.0], "usage": "Changer les piles de la lampe"},
	"lampe": {"nom": "Lampe torche", "court": "Lampe", "couleur": Color(0.15, 0.15, 0.17),
		"taille": Vector3(0.06, 0.06, 0.2), "cases": Vector2i(1, 2), "poids": 0.3, "allonge": true, "charge": 900.0},
	"antibiotiques": {"nom": "Antibiotiques", "court": "Antibio.", "couleur": Color(0.9, 0.3, 0.3),
		"taille": Vector3(0.1, 0.14, 0.1), "cases": Vector2i(1, 1), "poids": 0.05,
		"effet": ["antibio", 0.0], "usage": "Avaler"},
	"allumettes": {"nom": "Allumettes", "court": "Allum.", "couleur": Color(0.6, 0.35, 0.15),
		"taille": Vector3(0.14, 0.05, 0.1), "cases": Vector2i(1, 1), "poids": 0.05,
		"effet": ["feu", 0.0], "usage": "Allumer un feu (avec une planche)", "coups": 5.0},
	"desinfectant": {"nom": "Désinfectant", "court": "Désinf.", "couleur": Color(0.45, 0.3, 0.6),
		"taille": Vector3(0.08, 0.18, 0.08), "cases": Vector2i(1, 1), "poids": 0.25,
		"effet": ["desinfecte", 0.0], "usage": "Nettoyer une plaie"},
	"attelle": {"nom": "Attelle", "court": "Attelle", "couleur": Color(0.55, 0.5, 0.42),
		"taille": Vector3(0.4, 0.06, 0.1), "cases": Vector2i(2, 1), "poids": 0.4,
		"effet": ["attelle", 0.0], "usage": "Immobiliser une fracture"},
	"planche": {"nom": "Planche", "court": "Planche", "couleur": Color(0.5, 0.4, 0.28),
		"taille": Vector3(0.14, 0.03, 0.9), "cases": Vector2i(1, 3), "poids": 1.5},
	"pied_de_biche": {"nom": "Pied-de-biche", "court": "Pied-biche", "couleur": Color(0.5, 0.12, 0.1),
		"taille": Vector3(0.06, 0.06, 0.7), "cases": Vector2i(1, 3), "allonge": true, "poids": 2.0,
		"arme": {"degats": 30, "portee": 2.0, "delai": 1.1, "recul": 0.35, "tete": 50, "solidite": 150}},
	"marteau": {"nom": "Marteau", "court": "Marteau", "couleur": Color(0.35, 0.3, 0.25),
		"taille": Vector3(0.1, 0.05, 0.32), "cases": Vector2i(1, 2), "allonge": true, "poids": 0.8,
		"arme": {"degats": 18, "portee": 1.7, "delai": 0.8, "recul": 0.2, "tete": 34, "solidite": 90}},
	"couteau": {"nom": "Couteau de cuisine", "court": "Couteau", "couleur": Color(0.75, 0.76, 0.78),
		"taille": Vector3(0.04, 0.03, 0.3), "cases": Vector2i(1, 2), "allonge": true, "poids": 0.2,
		"arme": {"degats": 20, "portee": 1.5, "delai": 0.5, "recul": 0.0, "tete": 20, "pointe": true, "solidite": 35}},
	"fusil": {"nom": "Fusil de chasse", "court": "Fusil", "couleur": Color(0.25, 0.18, 0.12),
		"taille": Vector3(0.06, 0.09, 1.1), "cases": Vector2i(1, 5), "allonge": true, "poids": 3.2,
		"arme": {"degats": 60, "portee": 40.0, "delai": 1.0, "recul": 0.4, "tete": 150, "feu": true, "coups": 2}},
	"cartouches": {"nom": "Deux cartouches", "court": "Cartouches", "couleur": Color(0.7, 0.15, 0.12),
		"taille": Vector3(0.07, 0.06, 0.07), "cases": Vector2i(1, 1), "poids": 0.1,
		"effet": ["recharger", 0.0], "usage": "Recharger le fusil"},
	"viande_crue": {"nom": "Viande crue", "court": "Viande crue", "couleur": Color(0.62, 0.16, 0.15),
		"taille": Vector3(0.22, 0.07, 0.15), "cases": Vector2i(2, 1), "poids": 0.8,
		"effet": ["manger", 30.0], "usage": "Manger crue (risqué)", "perime": 0.5, "risque": 0.45},
	"viande_cuite": {"nom": "Viande cuite", "court": "Viande cuite", "couleur": Color(0.42, 0.25, 0.15),
		"taille": Vector3(0.2, 0.06, 0.14), "cases": Vector2i(2, 1), "poids": 0.6,
		"effet": ["manger", 55.0], "usage": "Manger", "perime": 1.5},
	"batte": {"nom": "Batte de baseball", "court": "Batte", "couleur": Color(0.72, 0.55, 0.32),
		"taille": Vector3(0.09, 0.09, 0.85), "cases": Vector2i(1, 4), "allonge": true, "poids": 0.9,
		"arme": {"degats": 25, "portee": 2.2, "delai": 0.9, "recul": 0.3, "tete": 34, "solidite": 45}},
}

## Ce que vaut un coup à mains nues.
const POINGS := {"degats": 6, "portee": 1.6, "delai": 0.6, "recul": 0.0, "tete": 8}


static func nom(type: String) -> String:
	if TYPES.has(type):
		return TYPES[type]["nom"]
	return type


static func is_weapon(type: String) -> bool:
	return TYPES.has(type) and TYPES[type].has("arme")


## Vrai si cette arme s'use (toutes les armes blanches).
static func s_use(type: String) -> bool:
	return is_weapon(type) and TYPES[type]["arme"].has("solidite")


## Ce qu'il reste d'une arme blanche, en mots. "" pour ce qui ne s'use pas.
static func usure(it: Dictionary) -> String:
	if not s_use(it["type"]):
		return ""
	var plein := float(TYPES[it["type"]]["arme"]["solidite"])
	var reste := float(it.get("etat", plein)) / plein
	if reste > 0.75:
		return "bon état"
	if reste > 0.4:
		return "usée"
	if reste > 0.15:
		return "abîmée"
	return "près de casser"


static func is_gun(type: String) -> bool:
	return is_weapon(type) and TYPES[type]["arme"].get("feu", false)


## Caractéristiques de combat de l'objet tenu ("" = mains nues).
static func arme(type: String) -> Dictionary:
	if is_weapon(type):
		return TYPES[type]["arme"]
	return POINGS


const JOUR := 3600.0   # un jour de jeu, en secondes réelles


## Durée d'un geste long sur une porte ou une fenêtre, selon les outils qu'on a.
##   forcer une porte : 4 s, 1,5 s avec un pied-de-biche en main
##   arracher une planche : 3 s, 1 s avec un pied-de-biche en main
##   clouer une planche : 3 s, 1,5 s avec un marteau dans le sac ou en main
static func duree_geste(geste: String, en_main: String, inventaire: Array) -> float:
	match geste:
		"forcer":
			return 1.5 if en_main == "pied_de_biche" else 4.0
		"arracher":
			return 1.0 if en_main == "pied_de_biche" else 3.0
		"barricader":
			for it in inventaire:
				if it["type"] == "marteau":
					return 1.5
			return 3.0
	return 0.0


## Vrai si cet objet (avec son état) est avarié à cet âge du monde.
static func avarie(it: Dictionary, age: float) -> bool:
	return it.has("etat") and TYPES[it["type"]].has("perime") and age > float(it["etat"])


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
