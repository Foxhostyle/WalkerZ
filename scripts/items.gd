extends RefCounted
## Catalogue des objets ramassables.

const TYPES := {
	"conserve": {"nom": "Boîte de conserve", "couleur": Color(0.75, 0.75, 0.78), "taille": Vector3(0.14, 0.16, 0.14)},
	"eau": {"nom": "Bouteille d'eau", "couleur": Color(0.3, 0.6, 0.95), "taille": Vector3(0.12, 0.3, 0.12)},
	"bandage": {"nom": "Bandage", "couleur": Color(0.95, 0.95, 0.9), "taille": Vector3(0.16, 0.1, 0.16)},
	"piles": {"nom": "Piles", "couleur": Color(0.9, 0.7, 0.1), "taille": Vector3(0.12, 0.08, 0.08)},
	"antibiotiques": {"nom": "Antibiotiques", "couleur": Color(0.9, 0.3, 0.3), "taille": Vector3(0.1, 0.14, 0.1)},
	"allumettes": {"nom": "Allumettes", "couleur": Color(0.6, 0.35, 0.15), "taille": Vector3(0.14, 0.05, 0.1)},
}


static func nom(type: String) -> String:
	if TYPES.has(type):
		return TYPES[type]["nom"]
	return type
