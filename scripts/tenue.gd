extends RefCounted
## La tenue d'un joueur : quelques vêtements dont il choisit la couleur, et sa silhouette.
## Ce sont de simples numéros (une case de la palette), choisis dans le menu, envoyés à l'hôte
## à la connexion et montrés aux autres joueurs. On ne se voit pas soi-même en jeu.
##
## La palette suit la direction du jeu : des teintes ternes, et pas de rouge (réservé au sang).

const TEINTES: Array[Color] = [
	Color(0.2, 0.205, 0.155),    # olive
	Color(0.17, 0.175, 0.18),    # anthracite
	Color(0.22, 0.18, 0.14),     # brun
	Color(0.14, 0.165, 0.2),     # bleu nuit
	Color(0.2, 0.24, 0.3),       # bleu délavé
	Color(0.15, 0.18, 0.16),     # vert-de-gris
	Color(0.25, 0.25, 0.19),     # kaki
	Color(0.29, 0.25, 0.18),     # terre
	Color(0.33, 0.27, 0.17),     # ocre terni
	Color(0.3, 0.28, 0.23),      # beige sale
	Color(0.33, 0.33, 0.32),     # gris
	Color(0.1, 0.1, 0.105),      # noir délavé
]
const COIFFES := ["capuche", "bonnet", "nu"]
const NOMS_COIFFES := ["Capuche", "Bonnet", "Tête nue"]
const SILHOUETTES := 24

## Les réglages, dans l'ordre du menu : [clé, nom affiché, nombre de choix].
const REGLAGES := [
	["veste", "Veste", 12], ["pantalon", "Pantalon", 12], ["sac", "Sac", 12],
	["coiffe", "Coiffe", 3], ["bonnet", "Bonnet", 12], ["corps", "Silhouette", 24],
]


## Une tenue tirée au sort, toujours la même pour une même graine.
static func au_hasard(graine: int) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([graine, "tenue"])
	var out := {}
	for reglage: Array in REGLAGES:
		out[reglage[0]] = r.randi() % int(reglage[2])
	return out


## Rend une tenue sûre à partir de ce qu'un joueur envoie : chaque numéro est ramené dans
## ses bornes, et ce qui manque est tiré au sort d'après la graine.
static func nettoyer(recue: Variant, graine: int) -> Dictionary:
	var out := au_hasard(graine)
	if recue is Dictionary:
		for reglage: Array in REGLAGES:
			var valeur: Variant = recue.get(reglage[0])
			if valeur is int or valeur is float:
				out[reglage[0]] = clampi(int(valeur), 0, int(reglage[2]) - 1)
	return out
