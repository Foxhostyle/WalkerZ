extends RefCounted
## Catalogue des objets : apparence, place dans l'inventaire et effets.
##   cases     : largeur x hauteur dans la grille de l'inventaire
##   arme      : dégâts, portée (m), délai entre deux coups (s), recul infligé au zombie (s)
##   mange     : {faim, eau} rendus par portion ; "cru" : rend malade si on le mange tel quel
##   boit      : soif rendue par gorgée
##   soin      : "bandage" (panse ; "force" : ce qu'il arrête de sang), "desinfectant", "antibio",
##               "thermometre", "suture" (recoud), "attelle", "antidouleur" ; voir sim/wounds.gd
##   vetement  : {isolation (°C), pluie (part de pluie arrêtée)} ; se porte. Pour ceux qui
##               protègent des dents et des griffes : couvre (parties du corps), protege (part
##               des coups arrêtés, de 0 à 1), tenue (nombre de coups avant d'être en lambeaux)
##   outil     : ce qu'il sait faire, pour la fabrication ("coupe", "frappe", "scie", "feu", "lie", "ouvre") ;
##               "levier" : arrache les clous et force une portière (sim/windows.gd, sim/containers.gd)
##   q         : quantité de départ (gorgées, doses, allumettes, clous…) ; l'objet disparaît ou se vide à 0
##   vide      : ce que devient l'objet une fois vidé
##   frais     : heures avant de se gâter
##   prix      : ce qu'il coûte au magasin, en vie normale
##
## Chaque exemplaire peut porter un "etat" : {q, eau, frais, livre, pile, qualite}.

const TYPES := {
	# --- Manger ---
	"conserve": {"nom": "Boîte de conserve", "court": "Conserve", "couleur": Color(0.75, 0.75, 0.78),
		"taille": Vector3(0.11, 0.13, 0.11), "cases": Vector2i(1, 1), "prix": 3},
	"conserve_ouverte": {"nom": "Conserve ouverte", "court": "Conserve", "couleur": Color(0.8, 0.55, 0.3),
		"taille": Vector3(0.11, 0.16, 0.11), "cases": Vector2i(1, 1), "mange": {"faim": 35.0, "eau": 6.0}, "frais": 20.0, "vide": "boite_vide"},
	"boite_vide": {"nom": "Boîte vide", "court": "Boîte", "couleur": Color(0.55, 0.55, 0.58),
		"taille": Vector3(0.11, 0.16, 0.11), "cases": Vector2i(1, 1)},
	"pain": {"nom": "Pain", "court": "Pain", "couleur": Color(0.78, 0.6, 0.35),
		"taille": Vector3(0.3, 0.1, 0.12), "cases": Vector2i(2, 1), "mange": {"faim": 14.0, "eau": 0.0}, "q": 2, "frais": 72.0, "prix": 2},
	"pomme": {"nom": "Pomme", "court": "Pomme", "couleur": Color(0.7, 0.2, 0.15),
		"taille": Vector3(0.08, 0.08, 0.08), "cases": Vector2i(1, 1), "mange": {"faim": 9.0, "eau": 6.0}, "frais": 150.0, "prix": 1},
	"barre": {"nom": "Barre de céréales", "court": "Barre", "couleur": Color(0.85, 0.7, 0.3),
		"taille": Vector3(0.12, 0.03, 0.04), "cases": Vector2i(1, 1), "mange": {"faim": 13.0, "eau": -2.0}, "prix": 2},
	"riz": {"nom": "Paquet de riz", "court": "Riz", "couleur": Color(0.92, 0.9, 0.8),
		"taille": Vector3(0.14, 0.2, 0.07), "cases": Vector2i(1, 2), "prix": 3},
	"riz_cuit": {"nom": "Casserole de riz", "court": "Riz cuit", "couleur": Color(0.95, 0.95, 0.9),
		"taille": Vector3(0.34, 0.12, 0.22), "cases": Vector2i(2, 2), "mange": {"faim": 22.0, "eau": 6.0}, "q": 3, "frais": 30.0, "vide": "casserole"},
	"viande": {"nom": "Viande crue", "court": "Viande", "couleur": Color(0.7, 0.25, 0.25),
		"taille": Vector3(0.18, 0.05, 0.14), "cases": Vector2i(1, 1), "mange": {"faim": 20.0, "eau": 2.0, "cru": true}, "frais": 30.0, "prix": 6},
	"viande_cuite": {"nom": "Viande cuite", "court": "Viande c.", "couleur": Color(0.45, 0.25, 0.15),
		"taille": Vector3(0.18, 0.05, 0.14), "cases": Vector2i(1, 1), "mange": {"faim": 40.0, "eau": 0.0}, "frais": 40.0},
	"croquettes": {"nom": "Croquettes", "court": "Croq.", "couleur": Color(0.5, 0.35, 0.2),
		"taille": Vector3(0.2, 0.28, 0.1), "cases": Vector2i(2, 2), "mange": {"faim": 8.0, "eau": -4.0}, "q": 6, "prix": 5},
	# --- Ce que donne la forêt (voir sim/forest.gd) ; "toxique" : heures de maladie à coup sûr ---
	"baies": {"nom": "Mûres", "court": "Mûres", "couleur": Color(0.14, 0.05, 0.16), "foret": true,
		"taille": Vector3(0.14, 0.05, 0.14), "cases": Vector2i(1, 1), "mange": {"faim": 5.0, "eau": 4.0}, "q": 3, "vide": "", "frais": 48.0},
	"cepe": {"nom": "Champignon à pied ventru", "court": "Champ. v.", "couleur": Color(0.42, 0.26, 0.13), "foret": true,
		"taille": Vector3(0.14, 0.14, 0.14), "cases": Vector2i(1, 1), "mange": {"faim": 9.0, "eau": 2.0}, "frais": 60.0},
	"amanite": {"nom": "Champignon à collerette", "court": "Champ. c.", "couleur": Color(0.62, 0.66, 0.42), "foret": true,
		"taille": Vector3(0.14, 0.15, 0.14), "cases": Vector2i(1, 1), "mange": {"faim": 6.0, "eau": 2.0, "lent": "amanite"}, "frais": 60.0},
	"noisettes": {"nom": "Noisettes", "court": "Noisettes", "couleur": Color(0.55, 0.36, 0.18), "foret": true,
		"taille": Vector3(0.13, 0.04, 0.13), "cases": Vector2i(1, 1), "mange": {"faim": 8.0, "eau": -1.0}, "q": 3, "vide": ""},
	"chataignes": {"nom": "Châtaignes", "court": "Châtaig.", "couleur": Color(0.33, 0.17, 0.08), "foret": true,
		"taille": Vector3(0.15, 0.05, 0.15), "cases": Vector2i(1, 1), "mange": {"faim": 7.0, "eau": 0.0}},
	"chataignes_grillees": {"nom": "Châtaignes grillées", "court": "Chât. gr.", "couleur": Color(0.2, 0.12, 0.07), "foret": true,
		"taille": Vector3(0.15, 0.05, 0.15), "cases": Vector2i(1, 1), "mange": {"faim": 16.0, "eau": -1.0}, "frais": 96.0},
	"plantain": {"nom": "Feuilles de plantain", "court": "Plantain", "couleur": Color(0.2, 0.36, 0.14), "foret": true,
		"taille": Vector3(0.16, 0.04, 0.2), "cases": Vector2i(1, 1), "soin": "bandage", "force": 2.5, "frais": 72.0},
	# --- Boire ---
	"eau": {"nom": "Bouteille d'eau", "court": "Eau", "couleur": Color(0.3, 0.6, 0.95),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2), "boit": 22.0, "q": 4, "vide": "bouteille", "prix": 1},
	"bouteille": {"nom": "Bouteille vide", "court": "Bout.", "couleur": Color(0.75, 0.85, 0.95),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2), "contenant": 4},
	"soda": {"nom": "Canette de soda", "court": "Soda", "couleur": Color(0.8, 0.1, 0.15),
		"taille": Vector3(0.07, 0.12, 0.07), "cases": Vector2i(1, 1), "boit": 20.0, "q": 1, "vide": "", "prix": 2},
	"alcool": {"nom": "Bouteille d'alcool fort", "court": "Alcool", "couleur": Color(0.75, 0.6, 0.25),
		"taille": Vector3(0.09, 0.3, 0.09), "cases": Vector2i(1, 2), "soin": "desinfectant", "q": 3, "vide": "", "prix": 14},
	# --- Soigner ---
	"bandage": {"nom": "Bandage", "court": "Bandage", "couleur": Color(0.95, 0.95, 0.9),
		"taille": Vector3(0.1, 0.09, 0.14), "cases": Vector2i(1, 1), "soin": "bandage", "prix": 4},
	"bandes": {"nom": "Bandes de tissu", "court": "Bandes", "couleur": Color(0.8, 0.78, 0.7),
		"taille": Vector3(0.16, 0.06, 0.16), "cases": Vector2i(1, 1), "soin": "bandage", "force": 3.5},
	"desinfectant": {"nom": "Désinfectant", "court": "Désinf.", "couleur": Color(0.55, 0.3, 0.65),
		"taille": Vector3(0.08, 0.16, 0.08), "cases": Vector2i(1, 1), "soin": "desinfectant", "q": 4, "vide": "", "prix": 6},
	"antibiotiques": {"nom": "Antibiotiques", "court": "Antibio.", "couleur": Color(0.9, 0.3, 0.3),
		"taille": Vector3(0.1, 0.14, 0.1), "cases": Vector2i(1, 1), "soin": "antibio", "q": 3, "vide": ""},
	"thermometre": {"nom": "Thermomètre", "court": "Thermo.", "couleur": Color(0.9, 0.9, 0.95),
		"taille": Vector3(0.14, 0.02, 0.03), "cases": Vector2i(1, 1), "soin": "thermometre", "prix": 9},
	"bandes_sales": {"nom": "Bandes sales", "court": "Bandes s.", "couleur": Color(0.5, 0.4, 0.32),
		"taille": Vector3(0.16, 0.06, 0.16), "cases": Vector2i(1, 1), "soin": "bandage", "force": 3.5},
	"antidouleur": {"nom": "Antidouleurs", "court": "Antidoul.", "couleur": Color(0.95, 0.85, 0.4),
		"taille": Vector3(0.1, 0.05, 0.06), "cases": Vector2i(1, 1), "soin": "antidouleur", "q": 6, "vide": "", "prix": 5},
	"attelle": {"nom": "Attelle", "court": "Attelle", "couleur": Color(0.55, 0.42, 0.26),
		"taille": Vector3(0.1, 0.06, 0.5), "cases": Vector2i(1, 2), "soin": "attelle"},
	# --- Outils et matériaux ---
	"couteau": {"nom": "Couteau de cuisine", "court": "Couteau", "couleur": Color(0.8, 0.8, 0.85),
		"taille": Vector3(0.04, 0.03, 0.32), "cases": Vector2i(1, 2), "allonge": true, "outil": ["coupe"], "prix": 12,
		"coups": 150, "arme": {"degats": 16, "portee": 1.5, "delai": 0.55, "recul": 0.0}},
	"ouvre_boite": {"nom": "Ouvre-boîte", "court": "Ouvre-b.", "couleur": Color(0.6, 0.6, 0.65),
		"taille": Vector3(0.05, 0.03, 0.16), "cases": Vector2i(1, 1), "outil": ["ouvre"], "prix": 5},
	"marteau": {"nom": "Marteau", "court": "Marteau", "couleur": Color(0.45, 0.35, 0.3),
		"taille": Vector3(0.1, 0.04, 0.32), "cases": Vector2i(1, 2), "allonge": true, "outil": ["frappe"], "prix": 15,
		"coups": 400, "arme": {"degats": 20, "portee": 1.6, "delai": 0.75, "recul": 0.25}},
	"pied_de_biche": {"nom": "Pied-de-biche", "court": "Pied-b.", "couleur": Color(0.16, 0.2, 0.42),
		"taille": Vector3(0.07, 0.04, 0.62), "cases": Vector2i(1, 3), "allonge": true, "outil": ["levier"], "prix": 22,
		"coups": 600, "arme": {"degats": 30, "portee": 1.8, "delai": 0.95, "recul": 0.35}},
	"scie": {"nom": "Scie", "court": "Scie", "couleur": Color(0.7, 0.7, 0.6),
		"taille": Vector3(0.12, 0.02, 0.55), "cases": Vector2i(1, 3), "allonge": true, "outil": ["scie"], "prix": 18},
	"hache": {"nom": "Hache", "court": "Hache", "couleur": Color(0.5, 0.3, 0.2),
		"taille": Vector3(0.16, 0.04, 0.7), "cases": Vector2i(1, 4), "allonge": true, "outil": ["coupe", "frappe"], "prix": 35,
		"coups": 300, "arme": {"balaie": true, "degats": 45, "portee": 1.9, "delai": 1.2, "recul": 0.45}},
	"allumettes": {"nom": "Allumettes", "court": "Allum.", "couleur": Color(0.6, 0.35, 0.15),
		"taille": Vector3(0.14, 0.05, 0.1), "cases": Vector2i(1, 1), "outil": ["feu"], "q": 8, "vide": "", "prix": 1},
	"cigarettes": {"nom": "Paquet de cigarettes", "court": "Cigar.", "couleur": Color(0.85, 0.82, 0.78),
		"taille": Vector3(0.06, 0.09, 0.025), "cases": Vector2i(1, 1), "q": 10, "vide": "", "prix": 9, "fume": true},
	"briquet": {"nom": "Briquet", "court": "Briquet", "couleur": Color(0.9, 0.5, 0.1),
		"taille": Vector3(0.03, 0.08, 0.02), "cases": Vector2i(1, 1), "outil": ["feu"], "q": 30, "vide": "", "prix": 2},
	"lampe": {"nom": "Lampe torche", "court": "Lampe", "couleur": Color(0.2, 0.2, 0.22),
		"taille": Vector3(0.06, 0.06, 0.2), "cases": Vector2i(1, 2), "allonge": true, "lumiere": true, "prix": 12},
	"piles": {"nom": "Piles", "court": "Piles", "couleur": Color(0.9, 0.7, 0.1),
		"taille": Vector3(0.12, 0.08, 0.08), "cases": Vector2i(1, 1), "prix": 5},
	"radio": {"nom": "Radio portative", "court": "Radio", "couleur": Color(0.3, 0.3, 0.32),
		"taille": Vector3(0.18, 0.26, 0.06), "cases": Vector2i(2, 1), "prix": 25},    # avec son antenne
	"montre": {"nom": "Montre", "court": "Montre", "couleur": Color(0.75, 0.7, 0.5),
		"taille": Vector3(0.05, 0.02, 0.2), "cases": Vector2i(1, 1), "prix": 20},    # bracelet à plat
	"telephone": {"nom": "Téléphone", "court": "Tél.", "couleur": Color(0.12, 0.12, 0.14),
		"taille": Vector3(0.07, 0.01, 0.15), "cases": Vector2i(1, 1)},
	"corde": {"nom": "Corde", "court": "Corde", "couleur": Color(0.7, 0.62, 0.4),
		"taille": Vector3(0.22, 0.08, 0.22), "cases": Vector2i(2, 1), "outil": ["lie"], "q": 3, "vide": "", "prix": 8},
	"ruban": {"nom": "Ruban adhésif", "court": "Ruban", "couleur": Color(0.55, 0.55, 0.5),
		"taille": Vector3(0.1, 0.05, 0.1), "cases": Vector2i(1, 1), "outil": ["lie"], "q": 5, "vide": "", "prix": 4},
	"clous": {"nom": "Boîte de clous", "court": "Clous", "couleur": Color(0.5, 0.5, 0.55),
		"taille": Vector3(0.1, 0.05, 0.07), "cases": Vector2i(1, 1), "q": 12, "vide": "", "prix": 3},
	"planche": {"nom": "Planche", "court": "Planche", "couleur": Color(0.65, 0.5, 0.3),
		"taille": Vector3(0.18, 0.03, 1.0), "cases": Vector2i(1, 4), "allonge": true, "prix": 4},
	"baton": {"nom": "Bâton", "court": "Bâton", "couleur": Color(0.45, 0.33, 0.2),
		"taille": Vector3(0.04, 0.04, 1.3), "cases": Vector2i(1, 4), "allonge": true,
		"coups": 30, "arme": {"degats": 10, "portee": 2.0, "delai": 0.7, "recul": 0.15}},
	"tissu": {"nom": "Tissu", "court": "Tissu", "couleur": Color(0.6, 0.6, 0.7),
		"taille": Vector3(0.25, 0.04, 0.2), "cases": Vector2i(2, 1), "prix": 3},
	"casserole": {"nom": "Casserole", "court": "Casser.", "couleur": Color(0.4, 0.4, 0.42),
		"taille": Vector3(0.34, 0.12, 0.22), "cases": Vector2i(2, 2), "prix": 10},
	"casserole_eau": {"nom": "Casserole d'eau", "court": "Cass. eau", "couleur": Color(0.35, 0.5, 0.7),
		"taille": Vector3(0.34, 0.12, 0.22), "cases": Vector2i(2, 2), "boit": 22.0, "q": 4, "vide": "casserole"},
	"bache": {"nom": "Bâche", "court": "Bâche", "couleur": Color(0.2, 0.4, 0.6),
		"taille": Vector3(0.3, 0.08, 0.25), "cases": Vector2i(2, 2), "prix": 9},
	"seau": {"nom": "Seau", "court": "Seau", "couleur": Color(0.3, 0.45, 0.3),
		"taille": Vector3(0.26, 0.26, 0.26), "cases": Vector2i(2, 2), "contenant": 8, "prix": 6},
	"fil": {"nom": "Fil et aiguille", "court": "Fil", "couleur": Color(0.9, 0.9, 0.95),
		"taille": Vector3(0.06, 0.03, 0.06), "cases": Vector2i(1, 1), "soin": "suture", "q": 4, "vide": "", "prix": 3},
	"essence": {"nom": "Bidon d'essence", "court": "Essence", "couleur": Color(0.75, 0.15, 0.1),
		"taille": Vector3(0.2, 0.3, 0.12), "cases": Vector2i(2, 2), "q": 2, "vide": "bidon"},
	"alarme": {"nom": "Alarme de fortune", "court": "Alarme", "couleur": Color(0.6, 0.6, 0.62),
		"taille": Vector3(0.3, 0.16, 0.14), "cases": Vector2i(2, 1)},
	# --- Ce qui s'installe par terre et ne se ramasse pas ---
	"feu": {"nom": "Feu", "court": "Feu", "couleur": Color(1.0, 0.45, 0.1),
		"taille": Vector3(0.5, 0.25, 0.5), "cases": Vector2i(2, 2), "fixe": true, "q": 120},
	"collecteur": {"nom": "Collecteur d'eau de pluie", "court": "Collect.", "couleur": Color(0.2, 0.4, 0.6),
		"taille": Vector3(0.5, 0.45, 0.5), "cases": Vector2i(2, 2), "fixe": true, "q": 0},
	# --- Armes ---
	"batte": {"nom": "Batte de baseball", "court": "Batte", "couleur": Color(0.72, 0.55, 0.32),
		"taille": Vector3(0.09, 0.09, 0.85), "cases": Vector2i(1, 4), "allonge": true, "prix": 30,
		"coups": 140, "arme": {"balaie": true, "degats": 25, "portee": 2.2, "delai": 0.9, "recul": 0.3}},
	"batte_cloutee": {"nom": "Batte cloutée", "court": "Batte cl.", "couleur": Color(0.55, 0.42, 0.28),
		"taille": Vector3(0.1, 0.1, 0.85), "cases": Vector2i(1, 4), "allonge": true,
		"coups": 90, "casse": "batte", "arme": {"balaie": true, "degats": 38, "portee": 2.2, "delai": 0.95, "recul": 0.35}},
	"lance": {"nom": "Lance taillée", "court": "Lance", "couleur": Color(0.5, 0.38, 0.22),
		"taille": Vector3(0.04, 0.04, 1.3), "cases": Vector2i(1, 4), "allonge": true,
		"coups": 22, "arme": {"degats": 22, "portee": 2.7, "delai": 0.85, "recul": 0.2}},
	"lance_couteau": {"nom": "Lance à lame", "court": "Lance l.", "couleur": Color(0.55, 0.45, 0.35),
		"taille": Vector3(0.04, 0.04, 1.5), "cases": Vector2i(1, 4), "allonge": true,
		"coups": 45, "casse": "couteau", "arme": {"degats": 34, "portee": 2.9, "delai": 0.9, "recul": 0.25}},
	# Armes à feu (sim/firearms.gd). "arme" : le coup de crosse, quand elle est vide ou enrayée.
	"pistolet": {"nom": "Pistolet", "court": "Pistolet", "couleur": Color(0.14, 0.14, 0.16),
		"taille": Vector3(0.14, 0.04, 0.2), "cases": Vector2i(2, 1),
		"arme": {"degats": 9, "portee": 1.5, "delai": 0.55, "recul": 0.1},
		"feu": {"munition": "balles", "chargeur": 8, "degats": 60.0, "plombs": 1, "portee": 45.0, "ecart": 0.006, "gerbe": 0.0,
			"bruit": 220.0, "delai": 0.5, "recharge": 1.5, "par_coup": true, "enraye": 0.002, "tete": 0.95}},
	"fusil": {"nom": "Fusil de chasse", "court": "Fusil", "couleur": Color(0.3, 0.2, 0.12),
		"taille": Vector3(0.1, 0.05, 1.15), "cases": Vector2i(1, 4), "allonge": true, "deux_mains": true,
		"arme": {"degats": 16, "portee": 1.8, "delai": 0.9, "recul": 0.3},
		"feu": {"munition": "cartouches", "chargeur": 2, "degats": 24.0, "plombs": 8, "portee": 35.0, "ecart": 0.008, "gerbe": 0.012,
			"bruit": 300.0, "delai": 0.8, "recharge": 1.5, "par_coup": true, "enraye": 0.0005, "tete": 0.5}},
	"balles": {"nom": "Boîte de balles", "court": "Balles", "couleur": Color(0.7, 0.55, 0.2),
		"taille": Vector3(0.09, 0.04, 0.06), "cases": Vector2i(1, 1), "q": 12, "vide": ""},
	"cartouches": {"nom": "Boîte de cartouches", "court": "Cartou.", "couleur": Color(0.65, 0.12, 0.1),
		"taille": Vector3(0.12, 0.07, 0.09), "cases": Vector2i(1, 1), "q": 8, "vide": ""},
	# Une clé : son état dit ce qu'elle ouvre (sim/locks.gd).
	"cle": {"nom": "Clé", "court": "Clé", "couleur": Color(0.75, 0.68, 0.4),
		"taille": Vector3(0.03, 0.01, 0.07), "cases": Vector2i(1, 1)},
	"torche": {"nom": "Torche", "court": "Torche", "couleur": Color(0.35, 0.25, 0.15),
		"taille": Vector3(0.09, 0.09, 0.7), "cases": Vector2i(1, 3), "allonge": true, "lumiere": true, "q": 60, "vide": "baton",
		"coups": 25, "arme": {"degats": 12, "portee": 1.8, "delai": 0.7, "recul": 0.3}},
	# --- Vêtements ---
	"veste": {"nom": "Veste chaude", "court": "Veste", "couleur": Color(0.25, 0.3, 0.2),
		"taille": Vector3(0.35, 0.1, 0.3), "cases": Vector2i(2, 2), "vetement": {"isolation": 7.0, "pluie": 0.3, "couvre": ["torse", "bras_g", "bras_d"], "protege": 0.35, "tenue": 10}, "prix": 40},
	"pull": {"nom": "Pull", "court": "Pull", "couleur": Color(0.5, 0.2, 0.2),
		"taille": Vector3(0.3, 0.08, 0.25), "cases": Vector2i(2, 2), "vetement": {"isolation": 4.0, "pluie": 0.0, "couvre": ["torse", "bras_g", "bras_d"], "protege": 0.12, "tenue": 5}, "prix": 20},
	"bonnet": {"nom": "Bonnet", "court": "Bonnet", "couleur": Color(0.2, 0.2, 0.35),
		"taille": Vector3(0.16, 0.08, 0.16), "cases": Vector2i(1, 1), "vetement": {"isolation": 2.0, "pluie": 0.0, "couvre": ["tete"], "protege": 0.1, "tenue": 4}, "prix": 8},
	"impermeable": {"nom": "Imperméable", "court": "Imper.", "couleur": Color(0.75, 0.7, 0.1),
		"taille": Vector3(0.3, 0.06, 0.25), "cases": Vector2i(2, 2), "vetement": {"isolation": 2.0, "pluie": 0.9}, "prix": 25},
	"lunettes": {"nom": "Lunettes", "court": "Lunettes", "couleur": Color(0.15, 0.15, 0.15),
		"taille": Vector3(0.14, 0.045, 0.14), "cases": Vector2i(1, 1), "vetement": {"isolation": 0.0, "pluie": 0.0}},    # branches dépliées
	# Ce qui arrête des dents : du cuir, de la toile épaisse. Rien n'arrête tout, et tout s'use.
	"blouson_cuir": {"nom": "Blouson de cuir", "court": "Blouson", "couleur": Color(0.16, 0.11, 0.08),
		"taille": Vector3(0.35, 0.1, 0.3), "cases": Vector2i(2, 2), "vetement": {"isolation": 5.0, "pluie": 0.4, "couvre": ["torse", "bras_g", "bras_d"], "protege": 0.7, "tenue": 24}, "prix": 120},
	"gants": {"nom": "Gants de travail", "court": "Gants", "couleur": Color(0.62, 0.5, 0.28),
		"taille": Vector3(0.2, 0.05, 0.12), "cases": Vector2i(1, 1), "vetement": {"isolation": 1.0, "pluie": 0.0, "couvre": ["main_g", "main_d"], "protege": 0.6, "tenue": 14}, "prix": 9},
	"jean_epais": {"nom": "Jean épais", "court": "Jean", "couleur": Color(0.16, 0.22, 0.38),
		"taille": Vector3(0.3, 0.08, 0.25), "cases": Vector2i(2, 2), "vetement": {"isolation": 2.0, "pluie": 0.0, "couvre": ["jambe_g", "jambe_d"], "protege": 0.45, "tenue": 14}, "prix": 35},
	"bottes": {"nom": "Bottes de cuir", "court": "Bottes", "couleur": Color(0.22, 0.14, 0.09),
		"taille": Vector3(0.3, 0.3, 0.14), "cases": Vector2i(2, 2), "vetement": {"isolation": 1.5, "pluie": 0.0, "couvre": ["pied_g", "pied_d"], "protege": 0.85, "tenue": 30}, "prix": 60},
	"casque": {"nom": "Casque de moto", "court": "Casque", "couleur": Color(0.7, 0.12, 0.1),
		"taille": Vector3(0.26, 0.26, 0.3), "cases": Vector2i(2, 2), "vetement": {"isolation": 2.0, "pluie": 0.0, "couvre": ["tete"], "protege": 0.9, "tenue": 40}, "prix": 90},
	# --- Sacs : se portent sur le dos ou à la taille ; leurs compartiments sont dans CONTENANTS ---
	"banane": {"nom": "Sacoche banane", "court": "Banane", "couleur": Color(0.55, 0.15, 0.2),
		"taille": Vector3(0.3, 0.12, 0.1), "cases": Vector2i(2, 1), "prix": 12},
	"sac_ecole": {"nom": "Sac d'écolier", "court": "Sac école", "couleur": Color(0.2, 0.3, 0.6),
		"taille": Vector3(0.3, 0.42, 0.18), "cases": Vector2i(2, 2), "prix": 25},
	"sac_sport": {"nom": "Sac de sport", "court": "Sac sport", "couleur": Color(0.12, 0.12, 0.14),
		"taille": Vector3(0.6, 0.28, 0.28), "cases": Vector2i(3, 2), "prix": 30},
	"sac_rando": {"nom": "Sac de randonnée", "court": "Sac rando", "couleur": Color(0.75, 0.4, 0.12),
		"taille": Vector3(0.34, 0.62, 0.24), "cases": Vector2i(3, 3), "prix": 80},
	"sac_militaire": {"nom": "Sac militaire", "court": "Sac milit", "couleur": Color(0.3, 0.33, 0.2),
		"taille": Vector3(0.38, 0.66, 0.28), "cases": Vector2i(3, 3)},
	# --- Lire ---
	"livre": {"nom": "Livre", "court": "Livre", "couleur": Color(0.35, 0.2, 0.15),
		"taille": Vector3(0.15, 0.04, 0.21), "cases": Vector2i(1, 2), "livre": true, "prix": 7},
	# --- Le remède ---
	"echantillon": {"nom": "Échantillons de sang", "court": "Échant.", "couleur": Color(0.5, 0.05, 0.08),
		"taille": Vector3(0.16, 0.1, 0.1), "cases": Vector2i(1, 1), "remede": true},
	"reactif": {"nom": "Réactif de synthèse", "court": "Réactif", "couleur": Color(0.2, 0.7, 0.5),
		"taille": Vector3(0.12, 0.2, 0.12), "cases": Vector2i(1, 2), "remede": true},
	"notes": {"nom": "Notes du Dr Aubrac", "court": "Notes", "couleur": Color(0.85, 0.8, 0.6),
		"taille": Vector3(0.21, 0.03, 0.3), "cases": Vector2i(2, 2), "livre": true, "remede": true, "outil": ["savoir"]},
	"centrifugeuse": {"nom": "Centrifugeuse de terrain", "court": "Centrif.", "couleur": Color(0.8, 0.8, 0.85),
		"taille": Vector3(0.3, 0.25, 0.3), "cases": Vector2i(2, 2), "remede": true, "outil": ["centrifuge"]},
	"remede": {"nom": "Remède", "court": "Remède", "couleur": Color(0.3, 0.9, 0.9),
		"taille": Vector3(0.1, 0.22, 0.1), "cases": Vector2i(1, 2), "remede": true, "q": 6, "vide": ""},
	# --- Vivre en autonomie : courant, eau, potager, pêche, collets, conserves ---
	# (les règles sont dans sim/power.gd, sim/garden.gd et sim/provisions.gd)
	"groupe": {"nom": "Groupe électrogène", "court": "Groupe é.", "couleur": Color(0.8, 0.45, 0.1),
		"taille": Vector3(0.62, 0.5, 0.44), "cases": Vector2i(5, 4), "prix": 400},
	"bidon": {"nom": "Bidon vide", "court": "Bidon", "couleur": Color(0.6, 0.2, 0.15),
		"taille": Vector3(0.2, 0.3, 0.12), "cases": Vector2i(2, 2), "prix": 8},
	"tuyau": {"nom": "Tuyau souple", "court": "Tuyau", "couleur": Color(0.2, 0.5, 0.25),
		"taille": Vector3(0.22, 0.06, 0.22), "cases": Vector2i(2, 1), "prix": 6},
	"huile": {"nom": "Huile moteur", "court": "Huile", "couleur": Color(0.85, 0.7, 0.15),
		"taille": Vector3(0.1, 0.24, 0.07), "cases": Vector2i(1, 2), "q": 2, "vide": "", "prix": 12},
	"pelle": {"nom": "Bêche", "court": "Bêche", "couleur": Color(0.4, 0.42, 0.38),
		"taille": Vector3(0.18, 0.04, 1.1), "cases": Vector2i(1, 4), "allonge": true, "outil": ["beche"], "prix": 22,
		"coups": 160, "arme": {"balaie": true, "degats": 24, "portee": 2.0, "delai": 1.0, "recul": 0.35}},
	"graines_carotte": {"nom": "Graines de carotte", "court": "Gr. car.", "couleur": Color(0.9, 0.55, 0.2),
		"taille": Vector3(0.08, 0.01, 0.12), "cases": Vector2i(1, 1), "prix": 2},
	"graines_chou": {"nom": "Graines de chou", "court": "Gr. chou", "couleur": Color(0.5, 0.7, 0.45),
		"taille": Vector3(0.08, 0.01, 0.12), "cases": Vector2i(1, 1), "prix": 2},
	"graines_tomate": {"nom": "Graines de tomate", "court": "Gr. tom.", "couleur": Color(0.85, 0.25, 0.2),
		"taille": Vector3(0.08, 0.01, 0.12), "cases": Vector2i(1, 1), "prix": 2},
	"haricots": {"nom": "Haricots secs", "court": "Haricots", "couleur": Color(0.85, 0.8, 0.65),
		"taille": Vector3(0.12, 0.05, 0.12), "cases": Vector2i(1, 1), "mange": {"faim": 9.0, "eau": -1.0, "cru": true}, "prix": 2},
	"pomme_de_terre": {"nom": "Pomme de terre", "court": "P. terre", "couleur": Color(0.62, 0.5, 0.3),
		"taille": Vector3(0.1, 0.07, 0.08), "cases": Vector2i(1, 1), "mange": {"faim": 10.0, "eau": 1.0, "cru": true}, "frais": 720.0, "prix": 1},
	"carotte": {"nom": "Carotte", "court": "Carotte", "couleur": Color(0.9, 0.5, 0.15),
		"taille": Vector3(0.04, 0.04, 0.18), "cases": Vector2i(1, 1), "mange": {"faim": 7.0, "eau": 2.0}, "frais": 240.0, "prix": 1},
	"chou": {"nom": "Chou", "court": "Chou", "couleur": Color(0.45, 0.65, 0.4),
		"taille": Vector3(0.18, 0.15, 0.18), "cases": Vector2i(1, 1), "mange": {"faim": 9.0, "eau": 3.0}, "frais": 200.0, "prix": 2},
	"tomate": {"nom": "Tomate", "court": "Tomate", "couleur": Color(0.82, 0.16, 0.12),
		"taille": Vector3(0.08, 0.07, 0.08), "cases": Vector2i(1, 1), "mange": {"faim": 6.0, "eau": 6.0}, "frais": 96.0, "prix": 1},
	"legumes": {"nom": "Légumes émincés", "court": "Légumes", "couleur": Color(0.6, 0.65, 0.3),
		"taille": Vector3(0.14, 0.05, 0.14), "cases": Vector2i(1, 1), "mange": {"faim": 8.0, "eau": 3.0}, "frais": 24.0},
	"pdt_cuite": {"nom": "Pomme de terre cuite", "court": "P.t.cuite", "couleur": Color(0.75, 0.62, 0.35),
		"taille": Vector3(0.1, 0.07, 0.08), "cases": Vector2i(1, 1), "mange": {"faim": 22.0, "eau": 1.0}, "frais": 48.0},
	# La soupe et le ragoût restent dans la casserole où ils ont cuit : on y mange part après
	# part, et la dernière rend la casserole (voir la clé "dans" des recettes).
	"soupe": {"nom": "Casserole de soupe", "court": "Soupe", "couleur": Color(0.7, 0.55, 0.2),
		"taille": Vector3(0.34, 0.12, 0.22), "cases": Vector2i(2, 2), "mange": {"faim": 20.0, "eau": 14.0}, "q": 3, "vide": "casserole", "frais": 36.0},
	"ragout": {"nom": "Casserole de ragoût", "court": "Ragoût", "couleur": Color(0.5, 0.3, 0.15),
		"taille": Vector3(0.34, 0.12, 0.22), "cases": Vector2i(2, 2), "mange": {"faim": 30.0, "eau": 8.0}, "q": 4, "vide": "casserole", "frais": 36.0},
	"bocal": {"nom": "Bocal vide", "court": "Bocal", "couleur": Color(0.8, 0.88, 0.85),
		"taille": Vector3(0.1, 0.16, 0.1), "cases": Vector2i(1, 2), "prix": 3},
	"bocal_legumes": {"nom": "Bocal de légumes", "court": "Bocal l.", "couleur": Color(0.55, 0.6, 0.3),
		"taille": Vector3(0.1, 0.16, 0.1), "cases": Vector2i(1, 2), "mange": {"faim": 16.0, "eau": 4.0}, "q": 2, "vide": "bocal"},
	"sel": {"nom": "Gros sel", "court": "Sel", "couleur": Color(0.92, 0.92, 0.95),
		"taille": Vector3(0.1, 0.16, 0.07), "cases": Vector2i(1, 1), "q": 6, "vide": "", "prix": 1},
	"viande_salee": {"nom": "Viande salée", "court": "Viande s.", "couleur": Color(0.6, 0.3, 0.3),
		"taille": Vector3(0.18, 0.05, 0.14), "cases": Vector2i(1, 1), "mange": {"faim": 30.0, "eau": -8.0}, "frais": 240.0},
	"viande_sechee": {"nom": "Viande séchée", "court": "V. séchée", "couleur": Color(0.35, 0.18, 0.12),
		"taille": Vector3(0.16, 0.03, 0.12), "cases": Vector2i(1, 1), "mange": {"faim": 28.0, "eau": -4.0}, "frais": 480.0},
	"poisson": {"nom": "Poisson", "court": "Poisson", "couleur": Color(0.55, 0.62, 0.68),
		"taille": Vector3(0.08, 0.05, 0.28), "cases": Vector2i(1, 2), "mange": {"faim": 16.0, "eau": 2.0, "cru": true}, "frais": 18.0},
	"poisson_cuit": {"nom": "Poisson grillé", "court": "Poiss. g.", "couleur": Color(0.5, 0.4, 0.25),
		"taille": Vector3(0.08, 0.05, 0.28), "cases": Vector2i(1, 2), "mange": {"faim": 30.0, "eau": 0.0}, "frais": 30.0},
	"poisson_fume": {"nom": "Poisson fumé", "court": "Poiss. f.", "couleur": Color(0.4, 0.28, 0.15),
		"taille": Vector3(0.08, 0.04, 0.26), "cases": Vector2i(1, 2), "mange": {"faim": 26.0, "eau": -4.0}, "frais": 360.0},
	"lapin": {"nom": "Lapin de garenne", "court": "Lapin", "couleur": Color(0.5, 0.42, 0.33),
		"taille": Vector3(0.14, 0.12, 0.36), "cases": Vector2i(2, 2), "frais": 24.0},
	"rat": {"nom": "Rat mort", "court": "Rat", "couleur": Color(0.33, 0.3, 0.27),
		"taille": Vector3(0.1, 0.06, 0.3), "cases": Vector2i(1, 1), "frais": 18.0},
	"corbeau": {"nom": "Corbeau mort", "court": "Corbeau", "couleur": Color(0.08, 0.08, 0.09),
		"taille": Vector3(0.12, 0.1, 0.4), "cases": Vector2i(1, 2), "frais": 24.0},
	"chevreuil": {"nom": "Chevreuil abattu", "court": "Chevreuil", "couleur": Color(0.5, 0.34, 0.2),
		"taille": Vector3(0.9, 0.34, 1.2), "cases": Vector2i(4, 6), "frais": 36.0, "fixe": true},
	"canne": {"nom": "Canne à pêche", "court": "Canne", "couleur": Color(0.5, 0.4, 0.22),
		"taille": Vector3(0.03, 0.03, 1.5), "cases": Vector2i(1, 4), "allonge": true},
	"hamecon": {"nom": "Hameçon", "court": "Hameçon", "couleur": Color(0.6, 0.6, 0.65),
		"taille": Vector3(0.04, 0.01, 0.05), "cases": Vector2i(1, 1)},
	"vers": {"nom": "Vers de terre", "court": "Vers", "couleur": Color(0.55, 0.32, 0.3),
		"taille": Vector3(0.08, 0.04, 0.08), "cases": Vector2i(1, 1), "q": 3, "vide": ""},
	"fil_fer": {"nom": "Fil de fer", "court": "Fil fer", "couleur": Color(0.5, 0.5, 0.52),
		"taille": Vector3(0.16, 0.04, 0.16), "cases": Vector2i(1, 1), "q": 3, "vide": "", "prix": 4},
	"collet": {"nom": "Collet", "court": "Collet", "couleur": Color(0.45, 0.45, 0.4),
		"taille": Vector3(0.14, 0.03, 0.14), "cases": Vector2i(1, 1)},
	"charbon": {"nom": "Charbon de bois", "court": "Charbon", "couleur": Color(0.1, 0.1, 0.1),
		"taille": Vector3(0.14, 0.08, 0.14), "cases": Vector2i(1, 1)},
	"filtre": {"nom": "Filtre de fortune", "court": "Filtre", "couleur": Color(0.55, 0.6, 0.6),
		"taille": Vector3(0.12, 0.3, 0.12), "cases": Vector2i(1, 2), "outil": ["filtre"], "q": 6, "vide": "bouteille"},
	"jerrican": {"nom": "Jerrican", "court": "Jerrican", "couleur": Color(0.25, 0.4, 0.7),
		"taille": Vector3(0.3, 0.42, 0.18), "cases": Vector2i(2, 3), "contenant": 20, "prix": 15},
	"jerrican_eau": {"nom": "Jerrican d'eau", "court": "Jerr. eau", "couleur": Color(0.25, 0.45, 0.85),
		"taille": Vector3(0.3, 0.42, 0.18), "cases": Vector2i(2, 3), "boit": 22.0, "q": 20, "vide": "jerrican"},
	"savon": {"nom": "Savon", "court": "Savon", "couleur": Color(0.9, 0.88, 0.7),
		"taille": Vector3(0.09, 0.03, 0.06), "cases": Vector2i(1, 1), "q": 8, "vide": "", "prix": 1},
	"buche": {"nom": "Bûche", "court": "Bûche", "couleur": Color(0.42, 0.3, 0.18),
		"taille": Vector3(0.14, 0.14, 0.4), "cases": Vector2i(1, 2)},
	# Ce qui s'installe et se manie sur place.
	"parcelle": {"nom": "Parcelle de potager", "court": "Parcelle", "couleur": Color(0.25, 0.17, 0.1),
		"taille": Vector3(1.2, 0.14, 1.2), "cases": Vector2i(2, 2), "fixe": true},
	"collet_pose": {"nom": "Collet tendu", "court": "Collet", "couleur": Color(0.45, 0.45, 0.4),
		"taille": Vector3(0.3, 0.3, 0.3), "cases": Vector2i(1, 1), "fixe": true},
	"pompe_main": {"nom": "Pompe à main", "court": "Pompe", "couleur": Color(0.15, 0.3, 0.2),
		"taille": Vector3(0.4, 1.3, 0.5), "cases": Vector2i(2, 2), "fixe": true},
	"poele": {"nom": "Poêle à bois", "court": "Poêle", "couleur": Color(0.12, 0.12, 0.13),
		"taille": Vector3(0.6, 0.85, 0.5), "cases": Vector2i(2, 2), "fixe": true},
}

## Ce qui a des poches. Chaque compartiment est une petite grille à lui.
##   place   : où ça se porte ("dos", "taille") ; "" pour un vêtement (un seul de chaque sorte)
##   confort : un sac bien fait répartit la charge ; le poids ressenti est divisé par ce nombre
##   poches  : {nom, cases (largeur x hauteur)} ; "long" : longueur (m) du plus long objet qu'on
##             peut y glisser (batte, planche…) ; "sangle" : ne tient que des objets longs
## "pantalon" n'est pas un objet : tout le monde en porte un.
const CONTENANTS := {
	"pantalon": {"nom": "Pantalon", "place": "", "confort": 1.0, "poches": [
		{"nom": "Gauche", "cases": Vector2i(1, 2)}, {"nom": "Droite", "cases": Vector2i(1, 2)}]},
	"veste": {"nom": "Veste", "place": "", "confort": 1.0, "poches": [
		{"nom": "Gauche", "cases": Vector2i(1, 2)}, {"nom": "Droite", "cases": Vector2i(1, 2)},
		{"nom": "Intér.", "cases": Vector2i(1, 1)}]},
	"impermeable": {"nom": "Imperméable", "place": "", "confort": 1.0, "poches": [
		{"nom": "Ventrale", "cases": Vector2i(2, 1)}]},
	"blouson_cuir": {"nom": "Blouson", "place": "", "confort": 1.0, "poches": [
		{"nom": "Gauche", "cases": Vector2i(1, 2)}, {"nom": "Droite", "cases": Vector2i(1, 2)}]},
	"banane": {"nom": "Banane", "place": "taille", "confort": 1.0, "poches": [
		{"nom": "Poche", "cases": Vector2i(3, 2)}, {"nom": "Devant", "cases": Vector2i(2, 1)}]},
	"sac_ecole": {"nom": "Sac d'écolier", "place": "dos", "confort": 1.0, "poches": [
		{"nom": "Principal", "cases": Vector2i(4, 4)}, {"nom": "Poche avant", "cases": Vector2i(3, 2)}]},
	"sac_sport": {"nom": "Sac de sport", "place": "dos", "confort": 0.8, "poches": [
		{"nom": "Principal", "cases": Vector2i(6, 3), "long": 1.0}, {"nom": "Poche de bout", "cases": Vector2i(2, 2)}]},
	"sac_rando": {"nom": "Sac de randonnée", "place": "dos", "confort": 1.3, "poches": [
		{"nom": "Principal", "cases": Vector2i(5, 5)}, {"nom": "Poche avant", "cases": Vector2i(3, 2)},
		{"nom": "Rabat", "cases": Vector2i(3, 1)},
		{"nom": "Côté g.", "cases": Vector2i(1, 3)}, {"nom": "Côté d.", "cases": Vector2i(1, 3)},
		{"nom": "Sangles", "cases": Vector2i(1, 4), "long": 2.0, "sangle": true}]},
	"sac_militaire": {"nom": "Sac militaire", "place": "dos", "confort": 1.2, "poches": [
		{"nom": "Principal", "cases": Vector2i(6, 5)}, {"nom": "Poche avant", "cases": Vector2i(4, 2)},
		{"nom": "Rabat", "cases": Vector2i(4, 1)},
		{"nom": "Côté g.", "cases": Vector2i(1, 3)}, {"nom": "Côté d.", "cases": Vector2i(1, 3)},
		{"nom": "Sangle g.", "cases": Vector2i(1, 4), "long": 2.0, "sangle": true},
		{"nom": "Sangle d.", "cases": Vector2i(1, 4), "long": 2.0, "sangle": true}]},
}

## Poids en kilos d'un exemplaire plein. Ce qui se vide (bouteille, bidon) s'allège à mesure.
## Un type absent de la table pèse selon la place qu'il prend (voir weight).
const POIDS := {
	"conserve": 0.45, "conserve_ouverte": 0.42, "boite_vide": 0.05, "pain": 0.4, "pomme": 0.15, "barre": 0.05,
	"riz": 1.0, "riz_cuit": 2.5, "viande": 0.4, "viande_cuite": 0.3, "croquettes": 2.0,
	"eau": 1.05, "bouteille": 0.04, "soda": 0.35, "alcool": 1.1,
	"bandage": 0.05, "bandes": 0.05, "desinfectant": 0.15, "antibiotiques": 0.03, "thermometre": 0.02,
	"couteau": 0.2, "ouvre_boite": 0.1, "marteau": 0.6, "pied_de_biche": 1.6, "scie": 0.5, "hache": 1.8, "allumettes": 0.02, "briquet": 0.02, "cigarettes": 0.03,
	"lampe": 0.3, "piles": 0.1, "radio": 0.5, "montre": 0.06, "telephone": 0.18, "corde": 0.8, "ruban": 0.15,
	"clous": 0.5, "planche": 2.5, "baton": 0.6, "tissu": 0.2, "casserole": 0.9, "casserole_eau": 2.9, "bache": 1.2,
	"seau": 0.6, "fil": 0.02, "essence": 4.5, "alarme": 0.4,
	"pistolet": 0.9, "fusil": 3.2, "balles": 0.15, "cartouches": 0.3, "cle": 0.02,
	"batte": 0.9, "batte_cloutee": 1.0, "lance": 0.6, "lance_couteau": 0.8, "torche": 0.7,
	"veste": 1.2, "pull": 0.5, "bonnet": 0.08, "impermeable": 0.4, "lunettes": 0.03,
	"blouson_cuir": 1.8, "gants": 0.2, "jean_epais": 0.8, "bottes": 1.4, "casque": 1.3,
	"bandes_sales": 0.06, "antidouleur": 0.03, "attelle": 0.5,
	"banane": 0.2, "sac_ecole": 0.6, "sac_sport": 0.8, "sac_rando": 1.8, "sac_militaire": 2.4,
	"baies": 0.15, "cepe": 0.1, "amanite": 0.08, "noisettes": 0.12, "chataignes": 0.3, "chataignes_grillees": 0.25, "plantain": 0.03,
	"livre": 0.4, "echantillon": 0.3, "reactif": 0.8, "notes": 0.3, "centrifugeuse": 6.0, "remede": 0.3,
	"groupe": 34.0, "bidon": 0.5, "tuyau": 0.4, "huile": 1.0, "pelle": 1.8,
	"graines_carotte": 0.02, "graines_chou": 0.02, "graines_tomate": 0.02, "haricots": 0.2,
	"pomme_de_terre": 0.2, "carotte": 0.1, "chou": 0.8, "tomate": 0.12, "legumes": 0.25, "pdt_cuite": 0.2,
	"soupe": 2.7, "ragout": 3.1, "bocal": 0.3, "bocal_legumes": 0.9, "sel": 0.5,
	"viande_salee": 0.35, "viande_sechee": 0.2, "poisson": 0.4, "poisson_cuit": 0.3, "poisson_fume": 0.25, "lapin": 1.6, "rat": 0.3, "corbeau": 0.5, "chevreuil": 22.0,
	"canne": 0.4, "hamecon": 0.01, "vers": 0.03, "fil_fer": 0.3, "collet": 0.05, "charbon": 0.15, "filtre": 0.3,
	"jerrican": 1.2, "jerrican_eau": 21.0, "savon": 0.1, "buche": 2.0,
}

## Sang séché sur un vêtement (etat["souille"], de 0 à 1) : à partir d'où il se voit, puis d'où
## il ne se voit plus que ça. Les règles sont dans sim/hygiene.gd.
const TACHE := 0.35
const RAIDE := 0.7

## Ce que vaut un coup à mains nues.
## Ce qu'on lit sur une clé, d'après ce qu'elle ouvre (etat["de"] : voir sim/locks.gd).
const CLES := {"chez_toi": "Clé de chez toi", "maison": "Clé de maison", "commerce": "Clé de commerce",
	"batiment": "Clé de bâtiment", "voiture": "Clé de voiture"}

const POINGS := {"degats": 6, "portee": 1.6, "delai": 0.6, "recul": 0.0}


static func nom(type: String) -> String:
	if TYPES.has(type):
		return TYPES[type]["nom"]
	return type


static func is_weapon(type: String) -> bool:
	return TYPES.has(type) and TYPES[type].has("arme")


## Ce qui se tient en main : une arme, une lampe, une torche.
static func is_holdable(type: String) -> bool:
	return TYPES.has(type) and (TYPES[type].has("arme") or TYPES[type].has("lumiere"))


## Vrai si l'objet ne se tient qu'à deux mains : ce qui est très lourd (une caisse, une
## centrifugeuse, un générateur), ce qui est long et pesant (hache, planche), un grand sac
## qu'on porte à bout de bras. "deux_mains" dans TYPES force la réponse dans un sens ou l'autre.
const DEUX_MAINS_KG := 5.0        # au-delà, une seule main ne suffit plus
const DEUX_MAINS_LONG_KG := 1.5   # pour ce qui est long (quatre cases et plus)

static func two_handed(type: String) -> bool:
	if not TYPES.has(type):
		return false
	var info: Dictionary = TYPES[type]
	if info.has("deux_mains"):
		return bool(info["deux_mains"])
	var cases: Vector2i = info.get("cases", Vector2i(1, 1))
	var kg := weight(type)
	if kg >= DEUX_MAINS_KG:
		return true
	if maxi(cases.x, cases.y) >= 4 and kg >= DEUX_MAINS_LONG_KG:
		return true
	return is_bag(type) and CONTENANTS[type]["place"] == "dos" and cases.x * cases.y >= 6


## Vrai si l'objet peut se ranger dans une poche ou un sac, ou se glisser sous ses sangles. Ce
## qui est trop lourd pour une main (groupe électrogène, centrifugeuse, jerrican plein) ne se
## porte qu'à bout de bras, sauf ce qui est marqué "pliable". Un sac vide se plie ; ce qui est
## long mais léger (hache, planche) passe sous les sangles d'un grand sac.
static func stowable(type: String) -> bool:
	if not TYPES.has(type):
		return false
	var info: Dictionary = TYPES[type]
	return bool(info.get("pliable", false)) or is_bag(type) or not (two_handed(type) and weight(type) >= DEUX_MAINS_KG)


## Vrai si ces deux objets se portent ensemble à pleins bras : deux pareils, longs (deux
## planches, en fagot). Ce qui est vraiment lourd, ou un grand sac, ne se double pas.
static func bundles(a: String, b: String) -> bool:
	return a == b and two_handed(a) and weight(a) < DEUX_MAINS_KG and not is_bag(a)


static func is_clothing(type: String) -> bool:
	return TYPES.has(type) and TYPES[type].has("vetement")


## Caractéristiques de combat de l'objet tenu ("" = mains nues).
static func arme(type: String) -> Dictionary:
	if is_weapon(type):
		return TYPES[type]["arme"]
	return POINGS


static func has_tool(type: String, usage: String) -> bool:
	return TYPES.has(type) and (TYPES[type].get("outil", []) as Array).has(usage)


## État de départ d'un exemplaire neuf (quantité, fraîcheur à partir de l'instant "t").
static func new_state(type: String, t := 0.0) -> Dictionary:
	var info: Dictionary = TYPES[type]
	var etat := {}
	if info.has("q"):
		etat["q"] = int(info["q"])
	if info.has("frais"):
		etat["frais"] = t + float(info["frais"]) * 3600.0
	if type == "eau" or type == "casserole_eau":
		etat["eau"] = "sure"
	if type == "lampe":
		etat["pile"] = 1.0
	if info.has("coups"):
		etat["usure"] = 0.0
	if info.has("feu"):
		etat["charge"] = 0
		etat["usure"] = 0.0
	return etat


## Quantité restante d'un exemplaire (1 s'il ne se compte pas).
static func quantity(type: String, etat: Dictionary) -> int:
	if etat.has("q"):
		return int(etat["q"])
	return int(TYPES[type].get("q", 1))


static func is_spoiled(etat: Dictionary, t: float) -> bool:
	return etat.has("frais") and t > float(etat["frais"])


## Nom affiché d'un exemplaire, avec ce qu'on en voit : quantité, fraîcheur, titre du livre.
static func label(type: String, etat: Dictionary, t := 0.0, titre := "") -> String:
	var texte := nom(type)
	if titre != "":
		texte = "« %s »" % titre
	var info: Dictionary = TYPES.get(type, {})
	if type == "cle" and etat.has("de"):
		texte = CLES.get(str(etat["de"]), texte)
	if info.has("feu"):
		# Ce qu'il reste dedans se compte, comme des clous ; une arme enrayée se voit.
		texte += " (%d)" % int(etat.get("charge", 0))
		if etat.get("enraye", false):
			texte += ", enrayé"
		elif float(etat.get("usure", 0.0)) > 0.6:
			texte += ", encrassé"
		return texte
	# Ce qui se compte d'ordinaire, et ce qu'un bon cuisinier a tiré en plus d'une seule pièce.
	if etat.has("q") and (info.has("q") or int(etat["q"]) > 1):
		var q := int(etat["q"])
		if info.has("boit"):
			texte += " (%s)" % ["vide", "presque vide", "à moitié", "presque pleine", "pleine"][clampi(int(ceil(q * 4.0 / float(info["q"]))), 0, 4)]
		else:
			texte += " (%d)" % q
	if float(etat.get("souille", 0.0)) >= TACHE:
		texte += ", raide de sang" if float(etat["souille"]) >= RAIDE else ", taché de sang"
	if etat.get("eau", "sure") == "robinet":
		texte += ", eau du robinet"
	elif etat.get("eau", "sure") == "riviere":
		texte += ", eau de rivière"
	elif etat.get("eau", "sure") == "pluie":
		texte += ", eau de pluie"
	elif etat.get("eau", "sure") == "filtree":
		texte += ", eau filtrée"
	elif etat.get("eau", "sure") == "puits":
		texte += ", eau de puits"
	if is_spoiled(etat, t):
		texte += ", ça sent mauvais"
	if etat.has("pile"):
		var pile := float(etat["pile"])
		if pile <= 0.0:
			texte += ", pile vide"
		elif pile < 0.25:
			texte += ", pile faible"
	if etat.has("contenu") and not (etat["contenu"] as Array).is_empty():
		texte += ", il y a des choses dedans"
	var usure := float(etat.get("usure", 0.0))
	if info.has("vetement"):
		# Un vêtement qui a pris des coups : il protège de moins en moins.
		if usure >= 1.0:
			texte += ", en lambeaux"
		elif usure > 0.5:
			texte += ", déchiré"
		elif usure > 0.15:
			texte += ", éraflé"
	elif usure > 0.85:
		texte += ", près de casser"
	elif usure > 0.5:
		texte += ", abîmé"
	elif usure > 0.2:
		texte += ", marqué par les coups"
	return texte


## Vrai si l'objet a des poches (sac, veste…).
static func is_container(type: String) -> bool:
	return CONTENANTS.has(type)


## Vrai pour un sac : il se porte à une place du corps ("dos", "taille").
static func is_bag(type: String) -> bool:
	return CONTENANTS.has(type) and CONTENANTS[type]["place"] != ""


## Vrai si l'objet se porte sur soi : vêtement ou sac.
static func is_wearable(type: String) -> bool:
	return is_clothing(type) or is_bag(type)


## Poids en kilos d'un exemplaire, sans ce qu'il contient. Ce qui se compte (gorgées, clous)
## s'allège à mesure qu'on s'en sert, jusqu'au poids de l'emballage vide.
static func weight(type: String, etat := {}) -> float:
	var info: Dictionary = TYPES.get(type, {})
	if info.has("fixe"):
		return 0.0
	var cases: Vector2i = info.get("cases", Vector2i(1, 1))
	var plein := float(POIDS.get(type, 0.25 * cases.x * cases.y))
	if not info.has("q") or not etat.has("q") or int(info["q"]) <= 0:
		return plein
	var reste: String = info.get("vide", "")
	var vide := float(POIDS[reste]) if POIDS.has(reste) else plein * 0.15
	return lerpf(minf(vide, plein), plein, clampf(float(etat["q"]) / float(info["q"]), 0.0, 1.0))


## Le poids dit en mots, pour l'infobulle de l'inventaire.
static func weight_word(kg: float) -> String:
	if kg < 0.12:
		return "ne pèse rien"
	if kg < 0.7:
		return "léger"
	if kg < 2.0:
		return "pèse un peu"
	if kg < 5.0:
		return "lourd"
	return "très lourd"


## Use l'arme d'un coup porté. "qualite" : soin mis à la fabriquer (1 = normal). Renvoie vrai si elle casse.
static func wear(type: String, etat: Dictionary, qualite := 1.0) -> bool:
	var info: Dictionary = TYPES.get(type, {})
	if not info.has("coups"):
		return false
	var q: float = maxf(0.4, qualite * float(etat.get("qualite", 1.0)))
	etat["usure"] = float(etat.get("usure", 0.0)) + 1.0 / (float(info["coups"]) * q)
	return float(etat["usure"]) >= 1.0


## Modèle 3D de l'objet (scripts/decor_objets.gd : un maillage par genre, partagé). Les objets
## longs sont créés debout, la poignée en bas. "en_main" : tourné pour être tenu.
static func make_mesh(type: String, en_main := false) -> MeshInstance3D:
	return (load("res://scripts/decor_objets.gd") as Script).creer(type, TYPES[type], en_main)
