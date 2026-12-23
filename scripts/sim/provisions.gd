extends RefCounted
## Vivre sans magasin ni robinet : la pêche, les collets, le bois, les pompes à main, le poêle,
## l'essence qu'on tire des voitures, la toilette. Ici seulement les règles ; l'hôte les
## applique (scripts/autonomie.gd).

const Layout := preload("res://scripts/layout.gd")
const Forest := preload("res://scripts/sim/forest.gd")
const Garden := preload("res://scripts/sim/garden.gd")
const Power := preload("res://scripts/sim/power.gd")

const HOUR := 3600.0

## Ce qu'on fait de certains objets qu'on a sur soi, là où l'on se tient (le mot du menu).
const USAGES := {"canne": "Pêcher ici", "collet": "Tendre ici", "hache": "Fendre une souche", "scie": "Scier une souche",
	"tuyau": "Tirer de l'essence", "savon": "Se laver"}

# --- La pêche ---
const PECHE_ATTENTE := [20.0, 45.0]   # secondes réelles avant de savoir si ça mord
const PECHE_APPAT := 0.17             # chance de prise avec un ver à l'hameçon, à une heure ordinaire
const PECHE_NU := 0.03                # … avec l'hameçon nu
const PECHE_PORTEE := 3.5             # distance à l'eau pour lancer la ligne
const PECHE_USURE := 0.06             # chance que la ligne casse à chaque prise

## Par combien l'heure et le temps qu'il fait changent les chances : le poisson mord à l'aube
## et au crépuscule, boude en plein midi, et sort sous la pluie.
static func fishing_hour(heure: float, meteo: String) -> float:
	var f := 0.7
	if (heure >= 6.0 and heure < 9.0) or (heure >= 17.0 and heure < 20.0):
		f = 1.8
	elif heure >= 11.0 and heure < 15.0:
		f = 0.5
	elif heure >= 9.0 and heure < 17.0:
		f = 1.0
	if meteo == "pluie":
		f *= 1.2
	return f


static func bite_chance(heure: float, meteo: String, appat: bool) -> float:
	return clampf((PECHE_APPAT if appat else PECHE_NU) * fishing_hour(heure, meteo), 0.0, 0.95)


## Ce qu'on fait en attendant sur place (pêcher, débiter une souche, siphonner) ne continue
## que si l'on a encore l'outil sur soi : la canne lancée (celle-là, pas une autre), la hache ou
## la scie, le tuyau. "t" : la tâche {quoi, uid, outil} ; "inv" : l'inventaire de celui qui la fait.
static func task_goes_on(t: Dictionary, inv: Array) -> bool:
	for it: Dictionary in inv:
		match str(t.get("quoi", "")):
			"peche":
				if it.get("type", "") == "canne" and int(it.get("uid", -1)) == int(t.get("uid", -2)):
					return true
			"coupe", "depece":
				if it.get("type", "") == str(t.get("outil", "")):
					return true
			"siphon":
				if it.get("type", "") == "tuyau":
					return true
	return false


static func fishing_wait(rng: RandomNumberGenerator) -> float:
	return rng.randf_range(PECHE_ATTENTE[0], PECHE_ATTENTE[1])


# --- Les collets ---
const COLLET_ATTENTE := 10.0 * HOUR   # avant, rien n'a eu le temps de passer
const COLLET_PLEIN := 24.0 * HOUR     # après une nuit et un jour, la chance est au plus haut
const COLLET_CHANCE := 0.2            # chance de prise au bout de COLLET_PLEIN, en forêt
const COLLET_PERDU := 60.0 * HOUR     # passé ce délai, une prise a été mangée par autre chose
const COLLET_LISIERE := 0.35          # hors du couvert, le gibier passe moins

## Ce que dit un collet posé à l'instant "t0" quand on le relève à "t" : "tot" (rien encore),
## "prise", "vide", "ronge" (il y a eu une prise, il n'en reste rien). "tirage" : de 0 à 1,
## tiré une fois à la pose (etat["chance"]) pour que regarder deux fois ne change rien.
static func snare_result(t0: float, t: float, tirage: float, couvert: bool) -> String:
	var attente := t - t0
	if attente < COLLET_ATTENTE:
		return "tot"
	var chance := COLLET_CHANCE * clampf(attente / COLLET_PLEIN, 0.0, 1.0) * (1.0 if couvert else COLLET_LISIERE)
	if tirage >= chance:
		return "vide"
	return "ronge" if attente > COLLET_PERDU else "prise"


# --- Le chevreuil ---
const DEPECE_SECONDES := 24.0      # secondes réelles pour en venir à bout : une petite demi-heure de jeu
const DEPECE_BRUIT := 9.0

# --- Le bois ---
const COUPE_SECONDES := {"hache": 10.0, "scie": 16.0}   # secondes réelles pour débiter une souche
const COUPE_BRUIT := {"hache": 32.0, "scie": 10.0}
const COUPE_BUCHES := 2            # bûches tirées d'une souche ; après, il n'y a plus de souche
const COUPE_PORTEE := 2.6
const BUCHE_MINUTES := 90.0       # ce qu'une bûche fait durer un feu
const POELE_ECONOMIE := 2.0        # dans un poêle, le bois dure deux fois plus
const POELE_MAX := 720.0           # minutes de feu qu'un poêle bien chargé contient
const POELE_AIR := 18.0            # température d'une maison dont le poêle ronfle
## Ce qui nourrit un feu, en minutes.
const COMBUSTIBLE := {"buche": BUCHE_MINUTES, "planche": 45.0, "baton": 20.0, "livre": 15.0, "charbon": 60.0}


## La souche la plus proche à portée : {pos, cle} ou {}. "cle" la désigne dans ce qui est retenu.
static func stump_near(pos: Vector3, portee := COUPE_PORTEE) -> Dictionary:
	var best := {}
	var dmin := portee
	for tr: Array in Forest.trees_near(pos.x, pos.z, portee + 1.0):
		if int(tr[4]) != Forest.K_SOUCHE:
			continue
		var p := Vector3(float(tr[0]), 0.0, float(tr[1]))
		var d := maxf(0.0, Vector2(p.x - pos.x, p.z - pos.z).length() - float(tr[2]))
		if d < dmin:
			dmin = d
			best = {"pos": p, "cle": "%d_%d" % [int(round(p.x * 10.0)), int(round(p.z * 10.0))]}
	return best


## Vrai si cette maison a un poêle à bois : une sur trois, jamais celle des joueurs.
static func has_stove(b: Dictionary) -> bool:
	return b.get("kind", "") == "maison" and int(b["id"]) % 3 == 0 and int(b["id"]) != Layout.PLAYER_HOME


## Où il est : contre un mur, dans un coin libre de meubles, loin de la porte.
static func stove_spot(b: Dictionary) -> Vector3:
	var c: Vector3 = b["c"]
	var w := float(b["w"]) / 2.0 - 0.75
	var d := float(b["d"]) / 2.0 - 0.75
	var dir := float(b.get("dir", 1.0))
	var meubles := Layout.furniture(b)
	for coin: Vector2 in [Vector2(-w, -d * dir), Vector2(w, -d * dir), Vector2(-w, 0.0), Vector2(w, 0.0), Vector2(0.0, -d * dir), Vector2(-w, d * dir), Vector2(w, d * dir)]:
		var p := Vector3(c.x + coin.x, 0.0, c.z + coin.y)
		var libre := true
		for f: Dictionary in meubles:
			var size: Vector3 = f["size"]
			var fp: Vector3 = f["pos"]
			if absf(p.x - fp.x) < size.x / 2.0 + 0.55 and absf(p.z - fp.z) < size.z / 2.0 + 0.55:
				libre = false
				break
		if libre:
			return p
	# Aucun coin libre : contre la façade ou le fond, entre le milieu et un coin, jamais devant la
	# porte. (Ces places-là ne sont essayées qu'ensuite : les poêles déjà placés ne bougent pas.)
	var porte := c.x + float(b.get("px", 0.0))
	for coin: Vector2 in [Vector2(w * 0.3, d * dir), Vector2(-w * 0.3, d * dir), Vector2(w * 0.3, -d * dir), Vector2(-w * 0.3, -d * dir)]:
		var p := Vector3(c.x + coin.x, 0.0, c.z + coin.y)
		if coin.y * dir > 0.0 and absf(p.x - porte) < 1.6:
			continue
		if _stove_fits(p, meubles):
			return p
	return Layout.standing_spot(b, 4)


static func _stove_fits(p: Vector3, meubles: Array) -> bool:
	for f: Dictionary in meubles:
		var size: Vector3 = f["size"]
		var fp: Vector3 = f["pos"]
		if absf(p.x - fp.x) < size.x / 2.0 + 0.55 and absf(p.z - fp.z) < size.z / 2.0 + 0.55:
			return false
	return true


## Ce qui est scellé au sol : on ne le traverse pas, et les chemins le contournent.
const SCELLES := ["poele", "pompe_main"]

# --- La cuisinière ---
const CUISINIERE_PORTEE := 2.2     # distance à laquelle on cuisine dessus
const GAZ_PART := 0.5              # part des cuisinières qui marchent à la bouteille de gaz
const GAZ_CUISSONS := [6, 14]      # cuissons que donne encore la bouteille, selon la maison

## "gaz" ou "electrique" : fixé par la maison et la partie, le même chez tous.
static func cooker_kind(building_id: int, graine: int) -> String:
	return "gaz" if _cooker_draw(building_id, graine).randf() < GAZ_PART else "electrique"


## Ce que la bouteille d'une cuisinière à gaz contient au début de la partie, en cuissons.
static func cooker_bottle(building_id: int, graine: int) -> int:
	var rng := _cooker_draw(building_id, graine)
	rng.randf()
	return rng.randi_range(int(GAZ_CUISSONS[0]), int(GAZ_CUISSONS[1]))


static func _cooker_draw(building_id: int, graine: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = graine * 71 + building_id * 1013 + 3
	return rng


## Vrai si elle chauffe : l'électrique tant que le bâtiment a du courant (réseau ou groupe), celle
## à gaz tant que sa bouteille n'est pas vide — coupure ou pas. "faites" : cuissons déjà tirées.
static func cooker_works(genre: String, courant: bool, faites: int, bouteille: int) -> bool:
	return faites < bouteille if genre == "gaz" else courant


## Ce qu'on se dit devant une cuisinière qui ne chauffe pas.
static func cooker_refusal(genre: String) -> String:
	return "Le brûleur ne s'allume plus : la bouteille de gaz est vide." if genre == "gaz" else "La plaque reste froide : il n'y a pas de courant."


# --- L'eau ---
const POMPE_RISQUE := 0.08         # l'eau d'un puits rend rarement malade
const FILTRE_RISQUE := 0.22        # l'eau de rivière filtrée, encore un peu
const FILTRE_USAGES := 6
const TOILETTE_GORGEES := 2        # ce qu'une toilette demande d'eau, faute de rivière ou de pompe
const PROPRE_HEURES := 48.0        # on reste propre deux jours

## Où sont les pompes à main : une sur la placette du lotissement, une dans chaque ville, à un
## endroit libre derrière les maisons. Les mêmes chez tous (elles sont posées par l'hôte).
static func pump_spots() -> Array:
	var out: Array = []
	for zone: Dictionary in Layout.zones():
		if zone["id"] == "station":
			continue
		var cx: float = zone["cx"]
		var candidats := [Vector3(cx + 20.0, 0.0, -17.0), Vector3(cx - 20.0, 0.0, 17.0), Vector3(cx + 6.0, 0.0, 19.0),
			Vector3(cx - 6.0, 0.0, -19.0), Vector3(cx + 33.0, 0.0, 16.0), Vector3(cx - 33.0, 0.0, -16.0)]
		for p: Vector3 in candidats:
			if _free(zone["id"], p):
				out.append(p)
				break
	return out


static func _free(zone_id: String, p: Vector3) -> bool:
	for b: Dictionary in Layout.buildings():
		if Layout.inside(b, p, 1.2):
			return false
	for s: Array in Layout.street_solids(zone_id):
		var size: Vector3 = s[0]
		var c: Vector3 = s[1]
		if absf(p.x - c.x) < size.x / 2.0 + 0.9 and absf(p.z - c.z) < size.z / 2.0 + 0.9:
			return false
	return true


## Le risque de tomber malade en buvant cette eau telle quelle (hors mal des morts).
static func water_risk(source: String) -> float:
	return {"riviere": 0.3, "filtree": FILTRE_RISQUE, "puits": POMPE_RISQUE, "pluie": 0.03}.get(source, 0.0)


## Se laver : on retient quand. D'autres règles (plaies, moral) peuvent s'appuyer dessus.
static func wash(body: Dictionary, t: float) -> void:
	body["lave"] = t


## Vrai si l'on s'est lavé depuis moins de deux jours.
static func is_clean(body: Dictionary, t: float) -> bool:
	return body.has("lave") and t - float(body["lave"]) < PROPRE_HEURES * HOUR


# --- L'essence des voitures ---
const SIPHON_SECONDES := 12.0      # secondes réelles pour tirer une unité
const SIPHON_PORTEE := 1.6       # distance à la carrosserie
const SIPHON_BRUIT := 4.0

## La voiture garée la plus proche dont on peut atteindre le réservoir : {cle, pos} ou {}.
## Les épaves ont brûlé : il n'y a rien à en tirer. Les voitures sont celles de Layout.vehicles.
## "ailleurs" : celles qui ont roulé, là où elles sont maintenant (numéro -> {type, size, pos}).
static func car_near(pos: Vector3, portee := SIPHON_PORTEE, ailleurs: Dictionary = {}) -> Dictionary:
	var best := {}
	var dmin := portee
	var autos: Dictionary = Layout.vehicles()
	for key: int in autos:
		var f: Dictionary = ailleurs.get(key, autos[key])
		if f["type"] == "epave" or absf((f["pos"] as Vector3).x - pos.x) > 8.0:
			continue
		var size: Vector3 = f["size"]
		var c: Vector3 = f["pos"]
		var d := Vector2(maxf(0.0, absf(pos.x - c.x) - size.x / 2.0), maxf(0.0, absf(pos.z - c.z) - size.z / 2.0)).length()
		if d < dmin:
			dmin = d
			best = {"cle": str(key), "pos": c}
	return best


## Ce qu'une voiture a dans son réservoir au départ, en unités : une sur trois est à sec.
static func car_fuel(cle: String, graine: int) -> int:
	var r := RandomNumberGenerator.new()
	r.seed = hash("%s/%d" % [cle, graine])
	return [0, 0, 1, 1, 2, 3][r.randi() % 6]


# --- Ce qu'on lit en visant une installation ---

## L'invite d'un objet posé qui se manie sur place ("" : rien de particulier). Des mots seulement.
static func prompt(type: String, etat: Dictionary, t: float) -> String:
	match type:
		"parcelle":
			var action := "[E] Semer, arroser"
			if Garden.is_ripe(etat):
				action = "[E] Récolter"
			elif Garden.is_dead(etat):
				action = "[E] Arracher"
			return "%s  —  %s" % [action, Garden.describe(etat)]
		"groupe":
			return "[E] Prendre    [F] %s  —  Groupe électrogène : %s" % ["Couper" if etat.get("marche", false) else "Lancer", Power.describe(etat)]
		"collet_pose":
			return "[E] Relever le collet"
		"pompe_main":
			return "[E] Pomper : boire, remplir    [F] Se laver"
		"poele":
			return "[E] Poêle à bois : %s" % stove_word(etat)
	return ""


static func stove_word(etat: Dictionary) -> String:
	var q := float(etat.get("q", 0.0))
	if q <= 0.0:
		return "froid"
	if q < 45.0:
		return "des braises"
	return "il ronfle" if q > 240.0 else "il brûle"


# --- Mélanger deux eaux ---

## Du moins sûr au plus douteux, pour le ventre. L'eau du robinet est à part : son mal est
## celui des morts, il s'ajoute au reste (voir tap_in_mix).
const EAUX := ["sure", "robinet", "pluie", "filtree", "puits", "riviere"]


## Ce que devient une eau "avant" qu'on complète avec "source" : la plus douteuse des deux.
## De l'eau de rivière complétée au robinet reste de l'eau de rivière.
static func mix_water(avant: String, source: String) -> String:
	return avant if EAUX.find(avant) > EAUX.find(source) else source


## Vrai si ce mélange contient de l'eau du robinet sans en porter le nom : elle garde son
## risque propre, en plus de celui de l'autre eau.
static func tap_in_mix(avant: String, source: String, deja := false) -> bool:
	return mix_water(avant, source) != "robinet" and (deja or avant == "robinet" or source == "robinet")
