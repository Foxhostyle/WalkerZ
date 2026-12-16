extends RefCounted
## Plan des quatre villes : rues, îlots, bâtiments à plusieurs pièces, clôtures et mobilier de
## rue. Logique pure et déterministe : le même plan chez tous les joueurs, au centimètre.
## layout.gd s'en sert pour les bâtiments, world.gd pour les collisions et les chemins,
## decor_ville.gd pour ce qui se voit.
##
## Repère d'une ville : x le long de la route de la vallée (0 = milieu de la ville), z de part
## et d'autre (côté +1 = nord, -1 = sud). De la route vers le versant, chaque côté a :
##   la chaussée (3,5 m), un trottoir (jusqu'à 5,5 m), un premier rang de bâtiments,
##   une rue de derrière (22,5 à 27,5 m), un second rang, puis le pied du versant.
## Des rues transversales relient la route à la rue de derrière. Devant le grand bâtiment de la
## ville, le premier rang laisse la place à une place, un parking ou une cour.
##
## Repère d'un bâtiment : u de gauche à droite le long de la façade (0 à w), v de la façade vers
## le fond (0 à d). La porte est dans la façade, qui regarde toujours la route.

const DEMI := 70.0           # demi-longueur d'une ville
const PROFONDEUR := 46.0     # demi-profondeur jouable d'une ville
const CHAUSSEE := 3.5        # demi-largeur de la route
const TROTTOIR := 5.5        # bord extérieur du trottoir de la route
const RUE_Z0 := 22.5         # rue de derrière : de RUE_Z0 à RUE_Z1
const RUE_Z1 := 27.5
const FOND_AVANT := 21.0     # fond des terrains du premier rang
const FACADE_ARRIERE := 30.0 # façades du second rang
const FOND_ARRIERE := 45.3
const RUE_DEMI := 2.5        # demi-largeur d'une rue transversale
const CLOISON := 0.14
const MUR := 0.2
const H := 3.0

## Meubles : nom -> [type pour le jeu, taille (long côté le long de la façade si rot = 0)].
const MEUBLES := {
	"table": ["table", Vector3(1.6, 0.8, 0.8)],
	"etagere": ["etagere", Vector3(2.0, 1.8, 0.4)],
	"lit": ["lit", Vector3(0.9, 0.5, 2.0)],
	"lit2": ["lit", Vector3(1.5, 0.5, 2.0)],
	"lit_hopital": ["lit", Vector3(0.9, 0.6, 2.0)],
	"evier": ["evier", Vector3(1.0, 0.9, 0.6)],
	"comptoir": ["comptoir", Vector3(2.4, 1.0, 0.7)],
	"frigo": ["frigo", Vector3(0.7, 1.8, 0.7)],
	"placard": ["placard", Vector3(1.8, 0.9, 0.6)],
	"armoire": ["armoire", Vector3(1.2, 1.9, 0.6)],
	"canape": ["canape", Vector3(2.0, 0.8, 0.9)],
	"bureau": ["bureau", Vector3(1.4, 0.75, 0.7)],
	"rayon": ["rayon", Vector3(3.0, 1.5, 0.5)],
	"etabli": ["etabli", Vector3(2.0, 0.9, 0.7)],
	"casier": ["casier", Vector3(1.0, 1.8, 0.5)],
	"caisse": ["caisse", Vector3(1.2, 1.0, 1.2)],
	"pupitre": ["pupitre", Vector3(1.2, 0.7, 0.6)],
	"chevet": ["chevet", Vector3(0.5, 0.5, 0.4)],
	"machine": ["machine", Vector3(2.4, 1.6, 1.2)],
	"cuisiniere": ["cuisiniere", Vector3(0.6, 0.9, 0.6)],
}
## Nombre d'objets qu'on peut poser sur un meuble.
const DESSUS := {"table": 2, "comptoir": 2, "etagere": 3, "placard": 2, "bureau": 2, "rayon": 3, "etabli": 2,
	"caisse": 1, "pupitre": 1, "chevet": 1}

## Les plans de bâtiments.
##   genre  : genre du bâtiment pour le jeu (butin, population, bombardement)
##   w, d   : largeur de façade, profondeur
##   porte  : position de la porte le long de la façade
##   recul  : distance de la façade à l'axe de la route, au premier rang
##   lot    : largeur du terrain (celle du bâtiment si absent)
##   murs   : cloisons [u0, v0, u1, v1] ; les passages sont les trous entre deux cloisons
##   meubles: [nom, u, v, rot (0 ou 1), table de butin de la pièce (facultatif), tirage à part
##            (facultatif : 1, avec les dessous d'évier ; 2, le troisième tirage, pour ce qui est
##            venu encore après — les cuisinières des maisons)]
##   tenir  : [u, v, pas] centre des six places où l'on se tient debout
##   sol    : endroits du sol où du butin peut traîner
##   toit   : "pignon" (faîtage dans la profondeur), "long" (faîtage le long de la rue), "plat", "tole", "sheds"
##   etages : étages dessinés au-dessus du rez-de-chaussée (on n'y monte pas)
const PLANS := {
	"m_petite": {"genre": "maison", "w": 8.0, "d": 8.0, "porte": 2.5, "recul": 7.5, "toit": "pignon",
		"murs": [[3.5, 4.7, 4.0, 4.7], [5.5, 4.7, 7.9, 4.7], [3.5, 4.7, 3.5, 7.9]],
		"meubles": [["placard", 2.35, 7.58, 0, "cuisine"], ["table", 5.2, 2.2, 0, "cuisine"], ["etagere", 6.4, 0.32, 0, "salon"],
			["chevet", 6.6, 7.68, 0, "chambre"], ["evier", 0.8, 7.58, 0], ["frigo", 0.47, 6.1, 0], ["canape", 7.43, 2.4, 1],
			["lit", 7.43, 6.85, 0], ["armoire", 4.35, 7.58, 0], ["cuisiniere", 0.42, 6.85, 0, "cuisine", 2]],
		"tenir": [2.3, 2.6], "sol": [[1.0, 4.2], [6.5, 3.9]]},
	"m_moyenne": {"genre": "maison", "w": 10.0, "d": 8.0, "porte": 4.0, "recul": 7.5, "toit": "long",
		"murs": [[0.1, 4.6, 1.2, 4.6], [2.7, 4.6, 6.3, 4.6], [7.8, 4.6, 9.9, 4.6], [5.0, 4.6, 5.0, 7.9]],
		"meubles": [["placard", 9.58, 2.5, 1, "cuisine"], ["table", 7.2, 2.3, 0, "cuisine"], ["etagere", 0.32, 3.0, 1, "salon"],
			["bureau", 7.6, 7.53, 0, "chambre"], ["chevet", 2.0, 7.68, 0, "chambre"], ["evier", 9.58, 1.0, 1], ["frigo", 9.53, 4.1, 0],
			["canape", 1.5, 0.57, 0], ["lit2", 0.87, 6.88, 0], ["armoire", 3.9, 7.58, 0], ["lit", 9.43, 6.85, 0], ["lit", 5.55, 6.85, 0],
			["cuisiniere", 7.4, 0.42, 0, "cuisine", 2]],
		"tenir": [4.2, 2.6], "sol": [[2.5, 2.9], [6.0, 3.8]]},
	"m_grande": {"genre": "maison", "w": 12.0, "d": 10.0, "porte": 6.0, "recul": 7.5, "toit": "long",
		"murs": [[7.5, 0.1, 7.5, 2.5], [7.5, 4.0, 7.5, 5.5], [0.1, 5.5, 1.5, 5.5], [3.0, 5.5, 5.5, 5.5], [7.0, 5.5, 9.5, 5.5],
			[11.0, 5.5, 11.9, 5.5], [4.45, 5.5, 4.45, 9.9], [8.45, 5.5, 8.45, 9.9]],
		"meubles": [["placard", 10.6, 0.42, 0, "cuisine"], ["table", 9.8, 3.4, 0, "cuisine"], ["etagere", 2.5, 0.32, 0, "salon"],
			["table", 3.6, 3.8, 0, "salon"], ["chevet", 1.1, 9.68, 0, "chambre"],
			["bureau", 6.45, 9.53, 0, "chambre"], ["etabli", 10.2, 9.53, 0, "atelier"], ["etagere", 11.68, 7.2, 1, "atelier"],
			["evier", 9.0, 0.42, 0], ["frigo", 11.53, 1.6, 0], ["canape", 0.57, 2.5, 1], ["lit2", 2.25, 8.88, 0],
			["armoire", 4.07, 7.0, 1], ["lit", 5.0, 8.88, 0], ["lit", 7.9, 8.88, 0], ["cuisiniere", 8.05, 0.42, 0, "cuisine", 2]],
		"tenir": [6.0, 2.0], "sol": [[2.0, 4.6], [8.6, 4.6]]},
	"m_longue": {"genre": "maison", "w": 12.0, "d": 7.0, "porte": 4.5, "recul": 7.5, "toit": "long",
		"murs": [[7.0, 0.1, 7.0, 2.6], [7.0, 4.1, 7.0, 6.9], [0.1, 4.2, 2.2, 4.2]],
		"meubles": [["placard", 2.4, 6.58, 0, "cuisine"], ["table", 4.6, 5.0, 0, "cuisine"], ["etagere", 6.71, 5.5, 1, "salon"],
			["chevet", 8.7, 6.68, 0, "chambre"], ["bureau", 11.53, 2.6, 1, "chambre"], ["evier", 0.8, 6.58, 0], ["frigo", 0.47, 4.9, 0],
			["canape", 1.3, 0.57, 0], ["lit2", 10.0, 5.88, 0], ["armoire", 9.5, 0.42, 0], ["lit", 7.6, 1.2, 0],
			["cuisiniere", 0.42, 5.75, 0, "cuisine", 2]],
		"tenir": [4.5, 2.3], "sol": [[2.8, 3.0], [8.5, 3.3]]},
	"m_ouvriere": {"genre": "maison", "w": 6.5, "d": 9.0, "porte": 1.6, "recul": 6.5, "toit": "long",
		"murs": [[2.3, 4.5, 3.9, 4.5], [5.4, 4.5, 6.4, 4.5], [3.2, 4.5, 3.2, 8.9]],
		"meubles": [["placard", 0.42, 6.6, 1, "cuisine"], ["table", 4.2, 2.9, 0, "cuisine"], ["etagere", 6.18, 3.0, 1, "salon"],
			["chevet", 5.1, 8.68, 0, "chambre"], ["evier", 0.8, 8.58, 0], ["frigo", 2.75, 8.53, 0], ["canape", 4.6, 0.57, 0],
			["lit", 5.93, 7.88, 0], ["armoire", 4.0, 8.58, 0], ["cuisiniere", 1.8, 8.58, 0, "cuisine", 2]],
		"tenir": [1.9, 2.4], "sol": [[1.2, 3.8], [4.6, 5.6]]},
	"immeuble": {"genre": "immeuble", "w": 14.0, "d": 10.0, "porte": 7.0, "recul": 6.5, "toit": "plat", "etages": 2,
		"murs": [[6.0, 0.1, 6.0, 2.0], [6.0, 3.5, 6.0, 6.5], [6.0, 8.0, 6.0, 9.9], [8.0, 0.1, 8.0, 2.0], [8.0, 3.5, 8.0, 6.5],
			[8.0, 8.0, 8.0, 9.9], [0.1, 5.0, 6.0, 5.0], [8.0, 5.0, 13.9, 5.0]],
		"meubles": [["placard", 3.8, 0.42, 0, "cuisine"], ["table", 3.0, 3.2, 0, "cuisine"], ["placard", 3.8, 9.58, 0, "cuisine"],
			["table", 3.0, 6.8, 0, "salon"], ["etagere", 0.32, 6.4, 1, "salon"], ["placard", 10.2, 0.42, 0, "cuisine"],
			["table", 11.0, 3.2, 0, "chambre"], ["placard", 10.2, 9.58, 0, "cuisine"], ["table", 11.0, 6.8, 0, "cuisine"],
			["etagere", 13.68, 6.4, 1, "salon"], ["lit", 0.57, 1.12, 0], ["evier", 2.2, 0.42, 0], ["armoire", 0.42, 3.9, 1],
			["lit", 0.57, 8.88, 0], ["evier", 2.2, 9.58, 0], ["lit", 13.43, 1.12, 0], ["evier", 11.8, 0.42, 0],
			["armoire", 13.58, 3.9, 1], ["lit", 13.43, 8.88, 0], ["evier", 11.8, 9.58, 0],
			# Un frigo par logement, au bout du plan de travail. Ajoutés en fin de liste (le rang
			# des autres meubles ne bouge pas) et remplis à part (sixième valeur : voir Layout.initial_loot).
			["frigo", 5.3, 0.47, 0, "cuisine", 1], ["frigo", 5.3, 9.53, 0, "cuisine", 1],
			["frigo", 8.7, 0.47, 0, "cuisine", 1], ["frigo", 8.7, 9.53, 0, "cuisine", 1]],
		"tenir": [7.0, 5.2, 0.55], "sol": [[7.0, 8.8], [4.9, 2.4]]},
	"epicerie": {"genre": "magasin", "w": 10.0, "d": 8.0, "porte": 5.0, "recul": 6.0, "toit": "pignon",
		"murs": [],
		"meubles": [["comptoir", 2.2, 2.4, 0], ["etagere", 2.0, 7.68, 0], ["etagere", 5.0, 7.68, 0], ["etagere", 8.0, 7.68, 0],
			["rayon", 6.9, 4.6, 0], ["rayon", 9.63, 2.5, 1], ["frigo", 0.47, 5.5, 0]],
		"tenir": [5.0, 2.2], "sol": [[1.2, 6.6], [8.6, 6.2]]},
	"superette": {"genre": "superette", "w": 16.0, "d": 10.0, "porte": 8.0, "recul": 6.0, "toit": "plat",
		"murs": [[0.1, 7.5, 12.0, 7.5], [13.5, 7.5, 15.9, 7.5]],
		"meubles": [["comptoir", 5.2, 1.5, 1], ["comptoir", 11.0, 1.5, 1], ["rayon", 3.0, 4.1, 0], ["rayon", 8.0, 4.1, 0],
			["rayon", 13.0, 4.1, 0], ["rayon", 3.0, 5.9, 0], ["rayon", 8.0, 5.9, 0], ["rayon", 13.0, 5.9, 0], ["etagere", 2.0, 9.68, 0], ["etagere", 5.0, 9.68, 0], ["etagere", 14.5, 9.68, 0],
			["caisse", 8.0, 9.28, 0], ["caisse", 9.4, 9.28, 0], ["frigo", 0.47, 1.0, 0], ["frigo", 0.47, 1.8, 0]],
		"tenir": [8.0, 2.2], "sol": [[2.0, 2.0], [14.0, 2.0]]},
	"pharmacie": {"genre": "pharmacie", "w": 9.0, "d": 8.0, "porte": 4.5, "recul": 6.0, "toit": "pignon",
		"murs": [[0.1, 5.4, 5.5, 5.4], [7.0, 5.4, 8.9, 5.4]],
		"meubles": [["comptoir", 3.0, 3.0, 0], ["etagere", 2.5, 5.11, 0], ["etagere", 0.32, 2.2, 1], ["etagere", 8.68, 2.2, 1],
			["etagere", 1.5, 7.68, 0], ["etagere", 4.0, 7.68, 0], ["bureau", 7.6, 7.53, 0], ["evier", 0.42, 6.3, 1]],
		"tenir": [4.5, 1.6], "sol": [[6.5, 2.0], [5.8, 6.6]]},
	"quincaillerie": {"genre": "quincaillerie", "w": 12.0, "d": 9.0, "porte": 6.0, "recul": 6.0, "toit": "plat",
		"murs": [],
		"meubles": [["comptoir", 2.4, 2.2, 0], ["rayon", 3.0, 4.6, 0], ["rayon", 8.6, 4.6, 0], ["rayon", 3.0, 6.2, 0],
			["rayon", 8.6, 6.2, 0], ["etabli", 2.0, 8.53, 0], ["etagere", 5.0, 8.68, 0], ["etagere", 7.5, 8.68, 0],
			["etabli", 10.4, 8.53, 0], ["rayon", 11.63, 2.5, 1], ["caisse", 0.72, 7.0, 0]],
		"tenir": [6.0, 2.2], "sol": [[9.0, 2.2], [5.8, 7.4]]},
	"garage": {"genre": "garage", "w": 10.0, "d": 7.0, "porte": 3.0, "recul": 13.5, "lot": 18.0, "toit": "plat",
		"murs": [[5.5, 0.1, 5.5, 3.0], [5.5, 4.5, 5.5, 6.9]],
		"meubles": [["etabli", 8.8, 6.53, 0], ["comptoir", 1.4, 4.6, 0], ["etagere", 1.2, 6.68, 0], ["etagere", 3.4, 6.68, 0],
			["etagere", 9.68, 2.5, 1], ["caisse", 6.3, 6.2, 0], ["frigo", 4.95, 1.0, 0]],
		"tenir": [2.6, 2.2], "sol": [[3.6, 5.6], [7.4, 2.0]]},
	"ecole": {"genre": "ecole", "w": 20.0, "d": 10.0, "porte": 10.0, "recul": 7.5, "toit": "long",
		"murs": [[8.0, 0.1, 8.0, 3.5], [8.0, 5.0, 8.0, 9.9], [12.0, 0.1, 12.0, 3.5], [12.0, 5.0, 12.0, 9.9]],
		"meubles": [["bureau", 3.6, 1.2, 0], ["pupitre", 1.6, 3.4, 0], ["pupitre", 3.6, 3.4, 0], ["pupitre", 5.6, 3.4, 0],
			["pupitre", 1.6, 5.6, 0], ["pupitre", 3.6, 5.6, 0], ["pupitre", 5.6, 5.6, 0], ["etagere", 3.0, 9.68, 0],
			["bureau", 16.4, 1.2, 0], ["pupitre", 18.4, 3.4, 0], ["pupitre", 16.4, 3.4, 0], ["pupitre", 14.4, 3.4, 0],
			["pupitre", 18.4, 5.6, 0], ["pupitre", 16.4, 5.6, 0], ["pupitre", 14.4, 5.6, 0], ["etagere", 17.0, 9.68, 0],
			["armoire", 0.42, 8.6, 1], ["armoire", 19.58, 8.6, 1], ["evier", 9.0, 9.58, 0], ["casier", 11.2, 9.63, 0]],
		"tenir": [10.0, 2.4], "sol": [[10.0, 7.5], [6.9, 1.5]]},
	"bar": {"genre": "bar", "w": 10.0, "d": 9.0, "porte": 3.0, "recul": 6.0, "toit": "long",
		"murs": [[0.1, 6.0, 6.5, 6.0], [8.0, 6.0, 9.9, 6.0]],
		"meubles": [["comptoir", 2.0, 4.6, 0], ["comptoir", 4.4, 4.6, 0], ["etagere", 2.0, 5.71, 0], ["table", 7.5, 1.6, 0],
			["table", 7.5, 3.8, 0], ["placard", 4.0, 8.58, 0, "cuisine"], ["canape", 9.43, 2.7, 1], ["evier", 1.0, 8.58, 0],
			["cuisiniere", 2.2, 8.58, 0], ["frigo", 9.53, 8.53, 0], ["frigo", 8.7, 8.53, 0]],
		"tenir": [3.0, 2.0], "sol": [[1.0, 2.6], [6.0, 7.2]]},
	"police": {"genre": "police", "w": 12.0, "d": 9.0, "porte": 3.5, "recul": 6.0, "toit": "plat",
		"murs": [[7.0, 0.1, 7.0, 3.4], [0.1, 5.0, 1.0, 5.0], [2.5, 5.0, 5.4, 5.0], [6.9, 5.0, 9.5, 5.0],
			[11.0, 5.0, 11.9, 5.0], [5.0, 5.0, 5.0, 8.9], [8.5, 5.0, 8.5, 8.9]],
		"meubles": [["comptoir", 5.9, 2.2, 1], ["bureau", 9.5, 1.4, 0], ["bureau", 10.4, 3.4, 0], ["etagere", 11.68, 1.6, 1],
			["etagere", 4.71, 7.4, 1], ["canape", 1.2, 0.57, 0], ["casier", 0.62, 8.63, 0], ["casier", 1.7, 8.63, 0],
			["casier", 2.8, 8.63, 0], ["lit", 5.55, 7.88, 0], ["lit", 11.43, 7.88, 0]],
		"tenir": [3.4, 2.0], "sol": [[1.5, 3.6], [9.6, 6.2]]},
	"mairie": {"genre": "mairie", "w": 14.0, "d": 10.0, "porte": 7.0, "recul": 6.5, "toit": "long", "etages": 1,
		"murs": [[5.0, 0.1, 5.0, 4.0], [5.0, 5.5, 5.0, 9.9], [9.5, 0.1, 9.5, 2.0], [9.5, 3.5, 9.5, 6.0], [9.5, 7.5, 9.5, 9.9],
			[9.5, 5.0, 13.9, 5.0]],
		"meubles": [["comptoir", 7.25, 6.0, 0], ["table", 2.5, 3.0, 0], ["table", 2.5, 3.8, 0], ["etagere", 2.5, 9.68, 0],
			["etagere", 0.32, 7.0, 1], ["etagere", 7.25, 9.68, 0], ["bureau", 12.0, 2.2, 0], ["etagere", 12.0, 0.32, 0],
			["bureau", 12.0, 7.5, 0], ["etagere", 12.0, 9.68, 0], ["armoire", 13.58, 4.0, 1]],
		"tenir": [7.25, 2.2], "sol": [[6.0, 8.2], [3.8, 1.2]]},
	"entrepot": {"genre": "entrepot", "w": 16.0, "d": 12.0, "porte": 8.0, "recul": 7.5, "toit": "tole",
		"murs": [[12.0, 0.1, 12.0, 4.0], [12.0, 4.0, 14.2, 4.0]],
		"meubles": [["rayon", 3.0, 4.0, 1], ["rayon", 3.0, 8.5, 1], ["rayon", 6.0, 4.0, 1], ["rayon", 6.0, 8.5, 1],
			["rayon", 10.0, 8.5, 1], ["caisse", 13.5, 6.0, 0], ["caisse", 14.9, 6.0, 0], ["caisse", 14.0, 11.28, 0],
			["caisse", 12.6, 11.28, 0], ["caisse", 0.72, 11.28, 0], ["etabli", 9.0, 11.53, 0], ["bureau", 14.0, 1.2, 0],
			["etagere", 12.29, 2.0, 1]],
		"tenir": [8.0, 2.2], "sol": [[4.5, 1.5], [13.0, 8.5]]},
	# --- Les quatre grands bâtiments. Le premier meuble porte ce qu'on vient y chercher. ---
	"hopital": {"genre": "hopital", "w": 26.0, "d": 14.0, "porte": 13.0, "toit": "plat", "etages": 1,
		"murs": [[9.0, 0.1, 9.0, 6.0], [17.0, 0.1, 17.0, 6.0], [0.1, 6.0, 3.0, 6.0], [4.5, 6.0, 9.0, 6.0], [17.0, 6.0, 21.5, 6.0],
			[23.0, 6.0, 25.9, 6.0], [0.1, 8.0, 2.0, 8.0], [3.5, 8.0, 8.5, 8.0], [10.0, 8.0, 15.5, 8.0], [17.0, 8.0, 21.5, 8.0],
			[23.0, 8.0, 25.9, 8.0], [6.5, 8.0, 6.5, 13.9], [13.0, 8.0, 13.0, 13.9], [19.5, 8.0, 19.5, 13.9]],
		"meubles": [["table", 21.5, 3.2, 0], ["etagere", 19.0, 0.32, 0], ["etagere", 21.5, 0.32, 0], ["etagere", 24.0, 0.32, 0],
			["bureau", 18.5, 4.9, 0], ["comptoir", 10.5, 3.6, 0], ["etagere", 8.71, 2.5, 1], ["table", 2.5, 4.6, 0],
			["chevet", 2.8, 13.68, 0], ["chevet", 9.4, 13.68, 0], ["chevet", 15.9, 13.68, 0], ["chevet", 22.4, 13.68, 0],
			["frigo", 25.53, 2.0, 0], ["canape", 15.6, 0.57, 0], ["lit_hopital", 1.0, 1.2, 0], ["lit_hopital", 3.0, 1.2, 0],
			["lit_hopital", 5.0, 1.2, 0], ["evier", 7.2, 0.42, 0], ["lit_hopital", 1.2, 12.88, 0], ["lit_hopital", 4.4, 12.88, 0],
			["lit_hopital", 7.8, 12.88, 0], ["lit_hopital", 11.0, 12.88, 0], ["lit_hopital", 14.3, 12.88, 0],
			["lit_hopital", 17.5, 12.88, 0], ["lit_hopital", 20.8, 12.88, 0], ["lit_hopital", 24.0, 12.88, 0], ["armoire", 0.42, 9.4, 1]],
		"tenir": [13.0, 2.2], "sol": [[13.0, 7.0], [5.0, 7.0]]},
	"usine": {"genre": "usine", "w": 30.0, "d": 14.0, "porte": 15.0, "toit": "sheds",
		"murs": [[22.0, 0.1, 22.0, 2.5], [22.0, 4.0, 22.0, 9.5], [22.0, 11.0, 22.0, 13.9], [22.0, 7.0, 29.9, 7.0]],
		"meubles": [["table", 26.0, 3.0, 0], ["etagere", 26.0, 0.32, 0], ["etagere", 28.6, 0.32, 0], ["etabli", 3.0, 13.53, 0],
			["etabli", 7.0, 13.53, 0], ["etabli", 11.0, 13.53, 0], ["etagere", 0.32, 3.0, 1], ["etagere", 0.32, 7.0, 1],
			["etagere", 0.32, 11.0, 1], ["table", 15.0, 7.0, 0], ["etagere", 6.0, 0.32, 0], ["etagere", 19.0, 0.32, 0],
			["caisse", 19.5, 12.6, 0], ["caisse", 21.2, 12.6, 0], ["bureau", 28.0, 9.5, 0], ["etagere", 29.68, 12.0, 1],
			["machine", 4.0, 5.0, 0], ["machine", 4.0, 9.0, 0], ["machine", 10.0, 5.0, 0], ["machine", 10.0, 9.0, 0],
			["machine", 17.5, 9.0, 0], ["evier", 29.58, 4.5, 1], ["frigo", 29.53, 6.0, 0], ["casier", 23.0, 13.63, 0],
			["casier", 24.1, 13.63, 0], ["casier", 25.2, 13.63, 0]],
		"tenir": [15.0, 2.2], "sol": [[13.0, 11.0], [8.0, 2.5]]},
	"universite": {"genre": "universite", "w": 26.0, "d": 14.0, "porte": 13.0, "toit": "long", "etages": 1,
		"murs": [[10.0, 0.1, 10.0, 4.0], [10.0, 5.5, 10.0, 13.9], [16.0, 0.1, 16.0, 2.5], [16.0, 4.0, 16.0, 9.5],
			[16.0, 11.0, 16.0, 13.9], [16.0, 7.0, 25.9, 7.0]],
		"meubles": [["bureau", 21.0, 11.0, 0], ["etagere", 19.0, 13.68, 0], ["etagere", 21.5, 13.68, 0], ["etagere", 24.0, 13.68, 0],
			["table", 18.5, 8.5, 0], ["etagere", 2.0, 3.0, 0], ["etagere", 5.5, 3.0, 0], ["etagere", 2.0, 5.5, 0],
			["etagere", 5.5, 5.5, 0], ["etagere", 2.0, 8.0, 0], ["etagere", 5.5, 8.0, 0], ["etagere", 2.0, 10.5, 0],
			["etagere", 5.5, 10.5, 0], ["etagere", 2.0, 13.68, 0], ["etagere", 5.0, 13.68, 0], ["etagere", 8.0, 13.68, 0],
			["table", 8.3, 8.5, 0], ["table", 8.3, 11.0, 0], ["bureau", 8.5, 1.5, 0], ["comptoir", 13.0, 8.0, 0],
			["etagere", 13.0, 13.68, 0], ["bureau", 21.0, 0.9, 0], ["pupitre", 18.5, 3.0, 0], ["pupitre", 20.5, 3.0, 0],
			["pupitre", 22.5, 3.0, 0], ["pupitre", 24.5, 3.0, 0], ["pupitre", 18.5, 5.0, 0], ["pupitre", 20.5, 5.0, 0],
			["pupitre", 22.5, 5.0, 0], ["pupitre", 24.5, 5.0, 0], ["canape", 25.43, 9.5, 1]],
		"tenir": [13.0, 2.2], "sol": [[13.0, 5.0], [12.0, 11.0]]},
	"caserne": {"genre": "caserne", "w": 24.0, "d": 14.0, "porte": 12.0, "toit": "plat",
		"murs": [[8.0, 0.1, 8.0, 5.0], [8.0, 6.5, 8.0, 13.9], [16.0, 0.1, 16.0, 2.5], [16.0, 4.0, 16.0, 9.5],
			[16.0, 11.0, 16.0, 13.9], [16.0, 7.0, 23.9, 7.0]],
		"meubles": [["table", 20.0, 10.5, 0], ["etagere", 18.0, 13.68, 0], ["etagere", 20.5, 13.68, 0], ["rayon", 20.0, 0.37, 0],
			["rayon", 23.63, 3.5, 1], ["caisse", 17.0, 5.9, 0], ["caisse", 18.4, 5.9, 0], ["etabli", 21.0, 6.53, 0],
			["table", 12.0, 9.0, 0], ["etagere", 10.0, 13.68, 0], ["etagere", 14.0, 13.68, 0], ["table", 4.5, 12.8, 0],
			["lit_hopital", 23.43, 12.88, 0], ["evier", 22.2, 13.58, 0], ["lit", 1.12, 1.5, 1], ["lit", 1.12, 3.5, 1],
			["lit", 1.12, 5.5, 1], ["lit", 1.12, 7.5, 1], ["lit", 1.12, 9.5, 1], ["lit", 1.12, 11.5, 1], ["casier", 7.66, 1.5, 1],
			["casier", 7.66, 3.0, 1], ["casier", 7.66, 8.5, 1], ["casier", 7.66, 10.0, 1], ["casier", 7.66, 11.5, 1]],
		"tenir": [12.0, 2.2], "sol": [[12.0, 6.0], [4.5, 6.0]]},
}

## Les villes.
##   rues   : rues transversales [x, côté]
##   place  : devant le grand bâtiment {cote, x0, x1, genre}
##   cle    : [plan, x, côté] : le grand bâtiment, au second rang
##   rangs  : [côté, rang (0 = sur la route, 1 = sur la rue de derrière), x0, x1, [plans]]
##   clotures : ce qui borde les jardins, tiré dans cette liste
const VILLES := {
	"sarcy": {"graine": 11, "clotures": ["haie", "cloture", "muret", "haie"],
		"rues": [[-19.5, 1.0], [19.5, 1.0], [-30.0, -1.0], [10.0, -1.0]],
		"place": {"cote": 1.0, "x0": -16.0, "x1": 16.0, "genre": "parking"},
		"cle": ["hopital", 0.0, 1.0],
		"rangs": [
			[1.0, 0, -69.0, -23.0, ["m_grande", "m_moyenne", "pharmacie"]],
			[1.0, 0, 23.0, 69.0, ["ecole", "m_moyenne", "m_petite"]],
			[1.0, 1, -69.0, -15.0, ["m_grande", "m_moyenne", "m_longue", "m_petite"]],
			[1.0, 1, 15.0, 69.0, ["immeuble", "m_moyenne", "m_grande"]],
			[-1.0, 0, -69.0, -33.5, ["m_moyenne", "m_petite", "m_moyenne"]],
			[-1.0, 0, -26.5, 6.5, ["epicerie", "bar", "m_petite"]],
			[-1.0, 0, 13.5, 69.0, ["m_grande", "m_moyenne", "m_longue", "m_petite"]],
			[-1.0, 1, -69.0, 69.0, ["m_petite", "m_grande", "m_moyenne", "immeuble", "m_longue", "m_moyenne", "m_petite", "m_grande"]],
		]},
	"bremont": {"graine": 23, "clotures": ["cloture", "muret", "cloture", "grillage"],
		"rues": [[-19.5, 1.0], [23.0, 1.0], [6.5, -1.0], [53.5, -1.0]],
		"place": {"cote": -1.0, "x0": 10.0, "x1": 50.0, "genre": "cour"},
		"cle": ["usine", 30.0, -1.0],
		"rangs": [
			[1.0, 0, -69.0, -23.0, ["m_ouvriere", "m_ouvriere", "m_ouvriere", "m_ouvriere", "m_ouvriere", "m_ouvriere"]],
			[1.0, 0, -16.0, 19.5, ["bar", "epicerie", "quincaillerie"]],
			[1.0, 0, 26.5, 69.0, ["m_ouvriere", "m_ouvriere", "m_ouvriere", "m_ouvriere", "m_ouvriere"]],
			[1.0, 1, -69.0, 69.0, ["m_petite", "m_ouvriere", "m_moyenne", "immeuble", "m_petite", "m_ouvriere", "m_moyenne",
				"immeuble", "m_ouvriere", "m_moyenne", "m_petite"]],
			[-1.0, 0, -69.0, 3.0, ["garage", "entrepot", "m_ouvriere", "m_ouvriere", "m_ouvriere", "m_petite"]],
			[-1.0, 0, 57.0, 69.0, ["m_petite"]],
			[-1.0, 1, -69.0, 12.0, ["entrepot", "m_moyenne", "m_ouvriere", "m_ouvriere", "m_ouvriere", "m_petite"]],
			[-1.0, 1, 48.0, 69.0, ["m_moyenne", "m_petite"]],
		]},
	"aurele": {"graine": 37, "clotures": ["muret", "haie", "cloture", "muret"],
		"rues": [[-10.0, 1.0], [34.0, 1.0], [-29.5, -1.0], [9.5, -1.0]],
		"place": {"cote": -1.0, "x0": -26.0, "x1": 6.0, "genre": "square"},
		"cle": ["universite", -10.0, -1.0],
		"rangs": [
			[1.0, 0, -69.0, -13.5, ["immeuble", "bar", "superette"]],
			[1.0, 0, -6.5, 30.5, ["mairie", "epicerie", "m_moyenne"]],
			[1.0, 0, 37.5, 69.0, ["m_grande", "m_moyenne"]],
			[1.0, 1, -69.0, 69.0, ["immeuble", "m_moyenne", "m_grande", "immeuble", "m_petite", "m_longue", "m_moyenne", "m_grande", "m_petite"]],
			[-1.0, 0, -69.0, -33.0, ["bar", "m_petite", "m_moyenne"]],
			[-1.0, 0, 13.0, 69.0, ["immeuble", "pharmacie", "m_moyenne", "m_longue"]],
			[-1.0, 1, -69.0, -25.0, ["immeuble", "m_moyenne", "m_petite"]],
			[-1.0, 1, 5.0, 69.0, ["m_grande", "immeuble", "m_moyenne", "m_longue", "m_petite"]],
		]},
	"valdor": {"graine": 53, "clotures": ["haie", "haie", "muret", "cloture"],
		"rues": [[26.5, 1.0], [-20.0, -1.0], [30.0, -1.0]],
		"place": {"cote": 1.0, "x0": 30.0, "x1": 66.0, "genre": "armes"},
		"cle": ["caserne", 48.0, 1.0],
		"rangs": [
			[1.0, 0, -69.0, 23.0, ["garage", "superette", "police", "bar", "m_grande", "m_moyenne"]],
			[1.0, 1, -69.0, 34.0, ["m_grande", "m_longue", "m_moyenne", "m_grande", "m_longue", "m_moyenne", "m_grande"]],
			[-1.0, 0, -69.0, -23.5, ["m_grande", "m_longue", "m_moyenne"]],
			[-1.0, 0, -16.5, 26.5, ["epicerie", "m_moyenne", "m_petite", "m_moyenne"]],
			[-1.0, 0, 33.5, 69.0, ["m_longue", "m_grande"]],
			[-1.0, 1, -69.0, 69.0, ["m_grande", "m_moyenne", "m_longue", "m_petite", "m_grande", "immeuble", "m_moyenne", "m_longue", "m_grande"]],
		]},
}

## Genres où l'on habite, où l'on vend.
const LOGEMENTS := ["maison", "immeuble"]
const COMMERCES := ["magasin", "superette", "pharmacie", "quincaillerie", "garage", "bar"]

## Mobilier de rue : type -> volume qu'on ne traverse pas (absent : on passe).
const OBJETS := {
	"lampadaire": Vector3(0.24, 4.0, 0.24), "voiture": Vector3(4.2, 1.4, 1.8), "banc": Vector3(1.6, 0.5, 0.5),
	"poubelle": Vector3(0.5, 0.9, 0.5), "abribus": Vector3(3.2, 2.3, 0.14), "arbre": Vector3(0.4, 4.0, 0.4),
	"panneau": Vector3(0.14, 2.4, 0.14), "pompe": Vector3(0.7, 1.5, 0.5), "benne": Vector3(1.8, 1.2, 1.0),
	"palettes": Vector3(1.2, 1.0, 1.2), "camion": Vector3(7.0, 2.8, 2.5), "fontaine": Vector3(2.6, 1.0, 2.6),
	"mat": Vector3(0.2, 6.0, 0.2), "guerite": Vector3(1.6, 2.4, 1.6), "poteau": Vector3(0.3, 3.4, 0.3),
	"boite_lettres": Vector3(0.5, 1.2, 0.4), "totem": Vector3(0.5, 4.0, 0.3), "jardiniere": Vector3(1.6, 0.5, 0.5),
}
## Clôtures : genre -> [épaisseur, hauteur].
const CLOTURES := {"haie": [0.6, 1.4], "cloture": [0.12, 1.3], "muret": [0.25, 0.8], "grillage": [0.08, 1.9]}

static var _plans: Dictionary = {}   # id de zone -> aménagement


static func est_ville(zone_id: String) -> bool:
	return VILLES.has(zone_id)


# --- Bâtiments ---

## Les bâtiments d'une ville, dans un ordre fixe : {kind, plan, c, w, d, px, miroir, rang}.
static func batiments(zone_id: String, cx: float) -> Array:
	var ville: Dictionary = VILLES[zone_id]
	var out := []
	var n := 0
	for rang: Array in ville["rangs"]:
		var cote: float = rang[0]
		var plans: Array = rang[4]
		var total := 0.0
		for nom: String in plans:
			total += _lot(PLANS[nom])
		var jeu: float = (float(rang[3]) - float(rang[2]) - total) / float(plans.size() + 1)
		var x: float = float(rang[2])
		for nom: String in plans:
			var plan: Dictionary = PLANS[nom]
			x += jeu
			var facade: float = FACADE_ARRIERE if int(rang[1]) == 1 else float(plan["recul"])
			out.append(_batiment(nom, cx + snappedf(x + _lot(plan) / 2.0, 0.05), cote, facade, 1.0 if n % 2 == 0 else -1.0, int(rang[1])))
			x += _lot(plan)
			n += 1
	var cle: Array = ville["cle"]
	out.append(_batiment(cle[0], cx + float(cle[1]), float(cle[2]), FACADE_ARRIERE, 1.0, 1))
	return out


static func _lot(plan: Dictionary) -> float:
	return float(plan.get("lot", plan["w"]))


static func _batiment(nom: String, x: float, cote: float, facade: float, miroir: float, rang: int) -> Dictionary:
	var plan: Dictionary = PLANS[nom]
	var w: float = plan["w"]
	var d: float = plan["d"]
	return {"kind": plan["genre"], "plan": nom, "c": Vector3(x, 0.0, cote * (facade + d / 2.0)), "w": w, "d": d,
		"miroir": miroir, "px": miroir * (float(plan["porte"]) - w / 2.0), "rang": rang}


## Passe du repère du bâtiment (u, v) au monde.
static func monde(b: Dictionary, u: float, v: float, y := 0.0) -> Vector3:
	var c: Vector3 = b["c"]
	return Vector3(c.x + float(b["miroir"]) * (u - float(b["w"]) / 2.0), y, c.z + float(b["dir"]) * (float(b["d"]) / 2.0 - v))


## Meubles : [{type, var, size, pos, butin}].
static func meubles(b: Dictionary) -> Array:
	var out := []
	for m: Array in PLANS[b["plan"]]["meubles"]:
		var def: Array = MEUBLES[m[0]]
		var taille: Vector3 = def[1]
		if int(m[3]) == 1:
			taille = Vector3(taille.z, taille.y, taille.x)
		var f := {"type": def[0], "var": m[0], "size": taille, "pos": monde(b, m[1], m[2], taille.y / 2.0), "rot": int(m[3])}
		if m.size() > 4:
			f["butin"] = m[4]
		if m.size() > 5:
			f["apres"] = true
			if int(m[5]) == 2:
				f["tard"] = true
		out.append(f)
	return out


## Cloisons : volumes [taille, centre], du sol au plafond.
static func cloisons(b: Dictionary) -> Array:
	var out := []
	for m: Array in PLANS[b["plan"]]["murs"]:
		var a := monde(b, m[0], m[1], H / 2.0)
		var z := monde(b, m[2], m[3], H / 2.0)
		out.append([Vector3(absf(z.x - a.x) + CLOISON, H, absf(z.z - a.z) + CLOISON), (a + z) / 2.0])
	return out


## Une place où se tenir debout (n = 0 à 5).
static func tenir(b: Dictionary, n: int) -> Vector3:
	var t: Array = PLANS[b["plan"]]["tenir"]
	var pas: float = t[2] if t.size() > 2 else 0.9
	return monde(b, float(t[0]) + float(n % 3 - 1) * pas, float(t[1]) - 0.5 + float((n / 3) % 2))


## Endroits du sol où du butin traîne.
static func sols(b: Dictionary) -> Array:
	var out := []
	for s: Array in PLANS[b["plan"]]["sol"]:
		out.append(monde(b, s[0], s[1]))
	return out


## Combien d'habitants (ou d'employés) : [au moins, au plus].
static func habitants(b: Dictionary) -> Array:
	match b["kind"]:
		"maison":
			return [1, 2] if b.get("plan", "") in ["m_petite", "m_ouvriere"] else [2, 3]
		"immeuble":
			return [5, 6]
		"station", "superette", "ecole", "police", "mairie":
			return [2, 2]
		"hopital", "usine", "universite", "caserne":
			return [4, 4]
	return [1, 1]


# --- Rues, clôtures, mobilier ---

## Tout ce qui entoure les bâtiments d'une ville :
##   sols     : [{g (genre), r (Rect2 en x, z), y}]
##   clotures : [{g, size, pos}]
##   objets   : [{t, pos, rot (quarts de tour)} + ce qui sert au dessin]
static func amenagement(zone_id: String, cx: float, batis: Array) -> Dictionary:
	if _plans.has(zone_id):
		return _plans[zone_id]
	var ville: Dictionary = VILLES[zone_id]
	var rng := RandomNumberGenerator.new()
	rng.seed = int(ville["graine"])
	var e := {"sols": [], "clotures": [], "objets": [], "pris": [], "cx": cx, "rng": rng}
	_sols(e, ville)
	# Ce que le mobilier doit laisser libre : les bâtiments et le devant de leur porte.
	for b: Dictionary in batis:
		var c: Vector3 = b["c"]
		e["pris"].append(Rect2(c.x - float(b["w"]) / 2.0 - 0.5, c.z - float(b["d"]) / 2.0 - 0.5, float(b["w"]) + 1.0, float(b["d"]) + 1.0))
		var px: float = c.x + float(b["px"])
		var z0: float = c.z + float(b["dir"]) * float(b["d"]) / 2.0
		var z1: float = signf(c.z) * (TROTTOIR - 2.2 if int(b["rang"]) == 0 else RUE_Z1 - 0.4)
		e["pris"].append(Rect2(px - 1.3, minf(z0, z1), 2.6, absf(z1 - z0)))
	_terrains(e, ville, batis)
	_place(e, ville)
	_rue(e, ville, batis)
	e.erase("pris")
	e.erase("rng")
	_plans[zone_id] = e
	return e


## Volumes qu'on ne traverse pas : [taille, centre].
static func solides(zone_id: String, cx: float, batis: Array) -> Array:
	var e := amenagement(zone_id, cx, batis)
	var out := []
	for c: Dictionary in e["clotures"]:
		out.append([c["size"], c["pos"]])
	for o: Dictionary in e["objets"]:
		var s := volume(o)
		if s != Vector3.ZERO:
			out.append([s, Vector3((o["pos"] as Vector3).x, s.y / 2.0, (o["pos"] as Vector3).z)])
	return out


## Volume d'un objet de rue, tourné comme lui (zéro si on passe à travers).
static func volume(o: Dictionary) -> Vector3:
	if not OBJETS.has(o["t"]):
		return Vector3.ZERO
	var s: Vector3 = OBJETS[o["t"]]
	return Vector3(s.z, s.y, s.x) if int(o["rot"]) % 2 == 1 else s


static func _sol(e: Dictionary, genre: String, x0: float, z0: float, x1: float, z1: float, y: float) -> void:
	var cx: float = e["cx"]
	e["sols"].append({"g": genre, "r": Rect2(cx + minf(x0, x1), minf(z0, z1), absf(x1 - x0), absf(z1 - z0)), "y": y})


## Morceaux de [x0, x1] que les rues transversales d'un côté ne coupent pas.
static func _entre_rues(ville: Dictionary, cote: float, x0: float, x1: float, demi: float) -> Array:
	var xs := []
	for r: Array in ville["rues"]:
		if float(r[1]) == cote:
			xs.append(float(r[0]))
	xs.sort()
	var out := []
	var debut := x0
	for x: float in xs:
		if x - demi > debut:
			out.append([debut, x - demi])
		debut = x + demi
	if x1 > debut:
		out.append([debut, x1])
	return out


static func _sols(e: Dictionary, ville: Dictionary) -> void:
	var bout := DEMI + 2.0
	_sol(e, "herbe", -bout, -50.0, bout, 50.0, 0.0)
	_sol(e, "chaussee", -bout, -CHAUSSEE, bout, CHAUSSEE, 0.02)
	for cote: float in [1.0, -1.0]:
		for m: Array in _entre_rues(ville, cote, -bout, bout, RUE_DEMI):
			_sol(e, "trottoir", m[0], cote * CHAUSSEE, m[1], cote * TROTTOIR, 0.06)
		_sol(e, "chaussee", -DEMI + 2.0, cote * RUE_Z0, DEMI - 2.0, cote * RUE_Z1, 0.02)
		_sol(e, "trottoir", -DEMI + 2.0, cote * RUE_Z1, DEMI - 2.0, cote * (RUE_Z1 + 1.0), 0.06)
		for m: Array in _entre_rues(ville, cote, -DEMI + 2.0, DEMI - 2.0, RUE_DEMI):
			_sol(e, "trottoir", m[0], cote * (RUE_Z0 - 1.0), m[1], cote * RUE_Z0, 0.06)
	for r: Array in ville["rues"]:
		var x: float = r[0]
		var cote: float = r[1]
		_sol(e, "chaussee", x - RUE_DEMI, cote * CHAUSSEE, x + RUE_DEMI, cote * RUE_Z0, 0.02)
		for bord: float in [-1.0, 1.0]:
			_sol(e, "trottoir", x + bord * RUE_DEMI, cote * TROTTOIR, x + bord * (RUE_DEMI + 1.0), cote * (RUE_Z0 - 1.0), 0.06)


static func _cloture(e: Dictionary, genre: String, x0: float, z0: float, x1: float, z1: float) -> void:
	var def: Array = CLOTURES[genre]
	var ep: float = def[0]
	var h: float = def[1]
	var cx: float = e["cx"]
	var size := Vector3(absf(x1 - x0) + ep, h, absf(z1 - z0) + ep)
	if maxf(size.x, size.z) < 1.0:
		return
	var pos := Vector3(cx + (x0 + x1) / 2.0, h / 2.0, (z0 + z1) / 2.0)
	e["clotures"].append({"g": genre, "size": size, "pos": pos})
	e["pris"].append(Rect2(pos.x - size.x / 2.0 - 0.2, pos.z - size.z / 2.0 - 0.2, size.x + 0.4, size.z + 0.4))


## Pose un objet s'il ne gêne rien. Renvoie vrai s'il est posé.
static func _objet(e: Dictionary, type: String, x: float, z: float, rot := 0, plus := {}) -> bool:
	var cx: float = e["cx"]
	var o := {"t": type, "pos": Vector3(cx + x, 0.0, z), "rot": rot}
	o.merge(plus)
	var s := volume(o)
	if s == Vector3.ZERO:
		s = Vector3(0.6, 1.0, 0.6)
	var r := Rect2(cx + x - s.x / 2.0 - 0.35, z - s.z / 2.0 - 0.35, s.x + 0.7, s.z + 0.7)
	for p: Rect2 in e["pris"]:
		if p.intersects(r):
			return false
	e["pris"].append(r)
	e["objets"].append(o)
	return true


## Les terrains : allée jusqu'à la porte, jardin clos des logements, cour des commerces.
static func _terrains(e: Dictionary, ville: Dictionary, batis: Array) -> void:
	var cx: float = e["cx"]
	var rng: RandomNumberGenerator = e["rng"]
	var genres: Array = ville["clotures"]
	var k := 0
	for rang: Array in ville["rangs"]:
		var cote: float = rang[0]
		var arriere := int(rang[1]) == 1
		var n: int = (rang[4] as Array).size()
		var fond: float = cote * (FOND_ARRIERE if arriere else FOND_AVANT)
		var bord: float = cote * (RUE_Z1 + 1.0 if arriere else TROTTOIR)
		var limites := [float(rang[2])]
		for i in n - 1:
			var a: Dictionary = batis[k + i]
			var b: Dictionary = batis[k + i + 1]
			limites.append(((a["c"] as Vector3).x + float(a["w"]) / 2.0 + (b["c"] as Vector3).x - float(b["w"]) / 2.0) / 2.0 - cx)
		limites.append(float(rang[3]))
		for i in n:
			var b: Dictionary = batis[k + i]
			var c: Vector3 = b["c"]
			var x: float = c.x - cx
			var w: float = b["w"]
			var facade: float = c.z + float(b["dir"]) * float(b["d"]) / 2.0
			var dos: float = c.z - float(b["dir"]) * float(b["d"]) / 2.0
			var logement: bool = b["kind"] in LOGEMENTS
			# Devant : une allée pour les logements, un parvis pour le reste.
			if logement:
				_sol(e, "dalle", x + float(b["px"]) - 0.8, bord, x + float(b["px"]) + 0.8, facade, 0.04)
			elif b["kind"] == "garage":
				_sol(e, "chaussee", limites[i] + 0.5, bord, limites[i + 1] - 0.5, facade, 0.03)
			else:
				_sol(e, "dalle", x - w / 2.0 - 0.3, bord, x + w / 2.0 + 0.3, facade, 0.04)
			if not logement:
				_sol(e, "cour", x - w / 2.0 - 0.3, dos, x + w / 2.0 + 0.3, fond, 0.03)
				if absf(fond - dos) > 3.2:
					_objet(e, "benne", x + w / 2.0 - 1.4, dos + cote * 1.6, 0)
				if absf(fond - dos) > 3.2 and b["kind"] in ["entrepot", "quincaillerie", "superette"]:
					_objet(e, "palettes", x - w / 2.0 + 1.2, dos + cote * 1.8, 0)
				continue
			# Le jardin : clos sur les côtés et au fond.
			var genre: String = genres[rng.randi() % genres.size()]
			var fin := "cloture" if genre == "haie" else genre
			_cloture(e, genre, limites[i] + 0.3, fond, limites[i + 1] - 0.3, fond)
			for cote_lot: int in [0, 1]:
				var limite: float = limites[i + cote_lot]
				var voisin: Dictionary = {} if (i + cote_lot == 0 or i + cote_lot == n) else batis[k + i + cote_lot - (1 if cote_lot == 0 else 0)]
				# Entre deux logements, c'est celui de gauche qui pose la clôture.
				if cote_lot == 0 and not voisin.is_empty() and voisin["kind"] in LOGEMENTS:
					continue
				var jeu: float = absf(limite - (x + (float(cote_lot) - 0.5) * w))
				var depart := facade
				if not voisin.is_empty():
					var vc: Vector3 = voisin["c"]
					jeu = minf(jeu, absf(limite - (vc.x - cx - (float(cote_lot) - 0.5) * float(voisin["w"]))))
					if jeu < 1.7:
						var vdos: float = vc.z - float(voisin["dir"]) * float(voisin["d"]) / 2.0
						depart = cote * maxf(absf(dos), absf(vdos))
				elif jeu < 1.7:
					depart = dos
				_cloture(e, genre if jeu >= 1.7 else fin, limite, depart, limite, fond - cote * 0.2)
			# Un arbre ou des buissons dans le jardin.
			var profond: float = absf(fond - dos)
			if profond > 5.0 and rng.randf() < 0.55:
				_objet(e, "arbre", x + rng.randf_range(-0.3, 0.3) * w, dos + cote * rng.randf_range(2.5, profond - 2.0), 0, {"h": rng.randf_range(6.0, 9.5), "graine": rng.randi() % 1000})
			for j in rng.randi_range(0, 2):
				_objet(e, "buisson", x + rng.randf_range(-0.45, 0.45) * w, dos + cote * rng.randf_range(1.5, maxf(1.6, profond - 1.0)), 0, {"h": rng.randf_range(0.8, 1.5)})
		k += n
	# Le grand bâtiment : un parvis jusqu'à la rue de derrière.
	var cle: Dictionary = batis[batis.size() - 1]
	var cc: Vector3 = cle["c"]
	_sol(e, "dalle", cc.x - cx - float(cle["w"]) / 2.0 - 1.0, signf(cc.z) * (RUE_Z1 + 1.0), cc.x - cx + float(cle["w"]) / 2.0 + 1.0, cc.z + float(cle["dir"]) * float(cle["d"]) / 2.0, 0.04)


## La place devant le grand bâtiment, selon la ville.
static func _place(e: Dictionary, ville: Dictionary) -> void:
	var rng: RandomNumberGenerator = e["rng"]
	var p: Dictionary = ville["place"]
	var cote: float = p["cote"]
	var x0: float = p["x0"]
	var x1: float = p["x1"]
	var z0: float = cote * TROTTOIR
	var z1: float = cote * (RUE_Z0 - 1.0)
	var mx := (x0 + x1) / 2.0
	match p["genre"]:
		"parking":
			_sol(e, "chaussee", x0, z0, x1, z1, 0.03)
			# Deux rangées de places en épi droit, quelques voitures restées là.
			for rangee: float in [9.0, 17.5]:
				var x := x0 + 2.2
				while x < x1 - 1.5:
					if absf(x - mx) > 2.5 and rng.randf() < 0.5:
						_objet(e, "voiture", x, cote * rangee, 1, {"teinte": rng.randi() % 8, "cap": rng.randf_range(-0.04, 0.04) + (PI if rng.randf() < 0.5 else 0.0)})
					x += 2.9
			_objet(e, "voiture", mx + 5.0, cote * 13.3, 0, {"teinte": 8, "cap": 0.1, "ambulance": true})
			for x: float in [x0 + 0.6, x1 - 0.6]:
				_objet(e, "lampadaire", x, cote * 13.2, 0)
				_objet(e, "arbre", x, cote * 7.0, 0, {"h": 7.5, "graine": rng.randi() % 1000})
				_objet(e, "arbre", x, cote * 19.5, 0, {"h": 8.0, "graine": rng.randi() % 1000})
			_objet(e, "panneau", x0 + 1.5, z0 + cote * 0.6, 0, {"texte": "H", "fond": Color(0.2, 0.35, 0.7)})
			_objet(e, "banc", mx - 4.0, z1 - cote * 0.8, 0)
			_objet(e, "poubelle", mx - 2.4, z1 - cote * 0.8, 0)
		"cour":
			_sol(e, "cour", x0, z0, x1, z1, 0.03)
			_enceinte(e, x0, x1, z0, z1, mx)
			_objet(e, "camion", x0 + 6.5, cote * 11.0, 0, {"teinte": 2})
			_objet(e, "camion", x1 - 5.0, cote * 15.0, 1, {"teinte": 5})
			for i in 7:
				_objet(e, "palettes", rng.randf_range(x0 + 2.0, x1 - 2.0), cote * rng.randf_range(8.0, 19.5), 0, {"h": rng.randf_range(0.5, 1.4)})
			_objet(e, "benne", mx + 9.0, cote * 19.0, 0)
			_objet(e, "benne", mx - 12.0, cote * 8.5, 1)
			_objet(e, "lampadaire", mx - 5.0, cote * 13.0, 0)
			_objet(e, "lampadaire", mx + 8.0, cote * 13.0, 0)
		"square":
			_sol(e, "dalle", x0, z0, x1, z1, 0.04)
			_sol(e, "herbe2", x0 + 2.0, z0 + cote * 2.0, mx - 3.5, z1 - cote * 2.0, 0.07)
			_sol(e, "herbe2", mx + 3.5, z0 + cote * 2.0, x1 - 2.0, z1 - cote * 2.0, 0.07)
			_objet(e, "fontaine", mx, cote * 13.5, 0)
			for dx: float in [-11.0, -6.5, 6.5, 11.0]:
				for dz: float in [8.5, 13.5, 18.5]:
					if rng.randf() < 0.75:
						_objet(e, "arbre", mx + dx + rng.randf_range(-0.5, 0.5), cote * dz, 0, {"h": rng.randf_range(7.0, 10.0), "graine": rng.randi() % 1000})
			for dz: float in [9.5, 17.5]:
				_objet(e, "banc", mx - 2.6, cote * dz, 1)
				_objet(e, "banc", mx + 2.6, cote * dz, 1)
			_objet(e, "poubelle", mx - 2.6, cote * 11.2, 0)
			_objet(e, "lampadaire", x0 + 1.0, cote * 6.4, 0)
			_objet(e, "lampadaire", x1 - 1.0, cote * 6.4, 0)
			_objet(e, "lampadaire", x0 + 1.0, cote * 20.6, 0)
			_objet(e, "lampadaire", x1 - 1.0, cote * 20.6, 0)
			_objet(e, "panneau", mx + 5.0, z0 + cote * 0.5, 0, {"texte": "Université", "fond": Color(0.45, 0.3, 0.2)})
		"armes":
			_sol(e, "cour", x0, z0, x1, z1, 0.03)
			_enceinte(e, x0, x1, z0, z1, mx)
			_objet(e, "guerite", mx + 4.6, z0 + cote * 2.4, 0)
			_objet(e, "mat", mx - 4.6, z0 + cote * 2.2, 0)
			_objet(e, "camion", x0 + 6.0, cote * 16.5, 0, {"teinte": 9})
			_objet(e, "camion", x0 + 6.0, cote * 12.0, 0, {"teinte": 9})
			_objet(e, "voiture", x1 - 4.0, cote * 9.5, 0, {"teinte": 9, "cap": 0.03})
			for i in 5:
				_objet(e, "palettes", rng.randf_range(mx + 2.0, x1 - 2.0), cote * rng.randf_range(13.0, 19.5), 0, {"h": rng.randf_range(0.6, 1.2)})
			_objet(e, "lampadaire", x0 + 1.2, cote * 20.0, 0)
			_objet(e, "lampadaire", x1 - 1.2, cote * 20.0, 0)


## Un grillage autour d'une cour, avec un portail de six mètres sur la route.
static func _enceinte(e: Dictionary, x0: float, x1: float, z0: float, z1: float, mx: float) -> void:
	var cote := signf(z0)
	var z := z0 + cote * 0.3
	_cloture(e, "grillage", x0 + 0.3, z, mx - 3.0, z)
	_cloture(e, "grillage", mx + 3.0, z, x1 - 0.3, z)
	_cloture(e, "grillage", x0 + 0.3, z, x0 + 0.3, z1)
	_cloture(e, "grillage", x1 - 0.3, z, x1 - 0.3, z1)


## Le mobilier de la rue : lampadaires, voitures, bancs, poubelles, abribus, station-service.
static func _rue(e: Dictionary, ville: Dictionary, batis: Array) -> void:
	var cx: float = e["cx"]
	var rng: RandomNumberGenerator = e["rng"]
	var place: Dictionary = ville["place"]
	# La station-service : un auvent sur quatre poteaux, deux pompes, un totem.
	for b: Dictionary in batis:
		var c: Vector3 = b["c"]
		var cote := signf(c.z)
		var x: float = c.x - cx
		match b["kind"]:
			"garage":
				# L'auvent est du côté opposé à la porte de la boutique.
				var s := -signf(float(b["px"]))
				var xa := x + s * 3.5
				for dx: float in [-3.4, 3.4]:
					for dz: float in [7.4, 10.6]:
						_objet(e, "poteau", xa + dx, cote * dz, 0)
				_objet(e, "pompe", xa - 1.6, cote * 9.0, 1)
				_objet(e, "pompe", xa + 1.6, cote * 9.0, 1)
				_objet(e, "auvent", xa, cote * 9.0, 0, {"l": 8.4, "p": 4.6})
				_objet(e, "totem", x - s * 7.8, cote * 6.4, 0)
				_objet(e, "voiture", x - s * 6.6, cote * 11.6, 1, {"teinte": rng.randi() % 8, "cap": 0.05})
			"mairie":
				_objet(e, "boite_lettres", x + 5.6, cote * (TROTTOIR - 0.55), 0)
				_objet(e, "mat", x - 5.6, cote * (TROTTOIR - 0.5), 0)
			"bar":
				_objet(e, "jardiniere", x + float(b["px"]) + float(b["miroir"]) * 3.4, cote * (TROTTOIR - 0.65), 0)
			"ecole":
				_objet(e, "panneau", x - 11.5, cote * (TROTTOIR - 0.4), 0, {"texte": "ÉCOLE", "fond": Color(0.75, 0.6, 0.15)})
	# Un abribus par ville, sur le trottoir d'en face de la place.
	var abri: float = -float(place["cote"])
	for essai in 120:
		var x: float = (float(place["x0"]) + float(place["x1"])) / 2.0 + float((essai + 1) / 2) * (0.75 if essai % 2 == 0 else -0.75)
		if absf(x) < DEMI - 6.0 and _hors_rues(ville, abri, x, 4.5) and _objet(e, "abribus", x, abri * (TROTTOIR - 0.6), 0):
			break
	# Deux épaves en travers de la route : on passe à côté.
	for i in 2:
		var x := (-34.0 if i == 0 else 41.0) + rng.randf_range(-6.0, 6.0)
		_objet(e, "voiture", x, (1.3 if i == 0 else -1.2), 1, {"teinte": rng.randi() % 8, "cap": rng.randf_range(-0.25, 0.25), "epave": true})
	# Lampadaires en quinconce, voitures le long du trottoir, bancs et poubelles.
	var n := 0
	var x := -DEMI + 6.0
	while x < DEMI - 4.0:
		var cote := 1.0 if n % 2 == 0 else -1.0
		if _hors_rues(ville, cote, x, RUE_DEMI + 0.6):
			_objet(e, "lampadaire", x, cote * (CHAUSSEE + 0.3), 0)
		n += 1
		x += 17.0
	for cote: float in [1.0, -1.0]:
		x = -DEMI + 9.0
		while x < DEMI - 8.0:
			if rng.randf() < 0.45 and _hors_rues(ville, cote, x, RUE_DEMI + 3.0):
				_objet(e, "voiture", x, cote * 2.5, 0, {"teinte": rng.randi() % 8, "cap": rng.randf_range(-0.04, 0.04) + (PI if cote < 0.0 else 0.0)})
			x += 9.0 + rng.randf_range(0.0, 3.0)
		x = -DEMI + 8.0
		while x < DEMI - 8.0:
			if rng.randf() < 0.22:
				_objet(e, "voiture", x, cote * (RUE_Z1 - 1.0), 0, {"teinte": rng.randi() % 8, "cap": rng.randf_range(-0.05, 0.05)})
			if rng.randf() < 0.3:
				_objet(e, "lampadaire", x + 4.0, cote * (RUE_Z0 - 0.5), 0)
			x += 11.0 + rng.randf_range(0.0, 3.0)
		x = -DEMI + 12.0
		while x < DEMI - 10.0:
			if _hors_rues(ville, cote, x, RUE_DEMI + 1.6):
				var tirage := rng.randf()
				if tirage < 0.4:
					_objet(e, "banc", x, cote * (TROTTOIR - 0.7), 0)
				elif tirage < 0.8:
					_objet(e, "poubelle", x, cote * (TROTTOIR - 0.7), 0)
			x += 13.0 + rng.randf_range(0.0, 5.0)


## Vrai si x n'est pas dans une rue transversale de ce côté (à "marge" près).
static func _hors_rues(ville: Dictionary, cote: float, x: float, marge: float) -> bool:
	for r: Array in ville["rues"]:
		if float(r[1]) == cote and absf(x - float(r[0])) < marge:
			return false
	return true
