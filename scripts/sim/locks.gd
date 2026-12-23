extends RefCounted
## Les serrures des portes de bâtiments, les clés, et les alarmes des commerces. Ici seulement
## les règles ; l'hôte les applique (server.gd) et garde l'état dans la fiche de chaque porte :
##   verrou : vrai si elle est fermée à clé (absent : non)
##   force  : vrai si la serrure a été forcée ou arrachée : elle ne se verrouille plus
##   alarme : heure du jeu (s) à laquelle l'alarme du commerce se taira (absent : elle se tait)
##   sonne  : vrai une fois que l'alarme a été déclenchée (elle ne repart pas)
## Une porte ne peut être fermée à clé que fermée et entière. Les morts ne font pas la
## différence : ils enfoncent (server.bash_door). De l'intérieur, un verrou se tourne sans clé.
##
## Une clé est un objet "cle" dont l'état dit ce qu'elle ouvre : {porte: numéro du bâtiment} ou
## {voiture: numéro de la voiture}, et "de" : le mot qu'on lit ("maison", "commerce"…).

const Layout := preload("res://scripts/layout.gd")
const Towns := preload("res://scripts/towns.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Grid := preload("res://scripts/grid.gd")
const Items := preload("res://scripts/items.gd")

const LAISSER := -1
const OUVRIR := 0
const VERROUILLER := 1

const OUVERTURE := 8.0         # les commerces ouvrent
const FERMETURE := 19.5        # … et ferment
const BUREAUX_FIN := 18.0      # école, mairie, poste de police, entrepôt
const NUIT_DEBUT := 22.0       # chez soi, on tourne la clé pour la nuit
const NUIT_FIN := 6.5
const COMMERCE_FERME := 0.4    # part des commerces dont le rideau tombe à l'annonce
const MAISON_FERMEE := 0.6     # part des maisons que leurs habitants ferment à clé en fuyant
const CLE_SUR_SOI := 0.7       # part des habitants qui ont leur clé en poche
const CLE_CHEZ_SOI := 0.5      # part des logements où traîne un double
const CLE_VOITURE_MAISON := 0.6  # part des voitures garées dont la clé est dans la maison la plus proche
const CLE_VOITURE_DEDANS := 0.25 # part des voitures restées ouvertes dont la clé est dans la boîte à gants

const FORCE_EFFORTS := 9       # efforts au pied-de-biche avant que la serrure d'une porte cède
const BRUIT_FORCE := 12.0      # chaque effort s'entend à cette distance
const COUP := 0.8              # part des dégâts d'une arme qu'encaisse une porte qu'on défonce
const BRUIT_COUP := 16.0
const BRUIT_POIGNEE := 3.0     # secouer une porte fermée à clé

const ALARME_GENRES := ["superette", "pharmacie", "quincaillerie", "garage", "magasin", "police"]
const ALARME_PART := 0.6       # part de ces bâtiments qui ont une alarme
const ALARME_MINUTES := 40.0   # minutes de jeu avant qu'elle se taise d'elle-même
const ALARME_BRUIT := 90.0     # distance à laquelle elle s'entend
const ALARME_CADENCE := 1.5    # secondes (réelles) entre deux hurlements entendus par les morts



## Un tirage entre 0 et 1, toujours le même pour ce numéro, cette partie et ce sujet.
static func chance(numero: int, graine: int, sujet: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([numero, graine, sujet])
	return rng.randf()


## Ce qu'est ce bâtiment pour ses serrures : "chez_soi" (la maison des joueurs : eux seuls en
## décident), "libre" (les grands bâtiments du remède, jamais fermés à clé), "logement",
## "commerce" ou "public".
static func kind(b: Dictionary) -> String:
	if b.is_empty():
		return "libre"
	if int(b["id"]) == Layout.PLAYER_HOME:
		return "chez_soi"
	if Layout.BATIMENTS_CLES.has(b["kind"]):
		return "libre"
	if Layout.is_home(b):
		return "logement"
	if Layout.is_shop(b):
		return "commerce"
	return "public"


static func night(heure: float) -> bool:
	return heure >= NUIT_DEBUT or heure < NUIT_FIN


static func shop_open(heure: float) -> bool:
	return heure >= OUVERTURE and heure < FERMETURE


## Ce que ceux qui vivent ou travaillent là font de leur serrure, maintenant.
## ctx : phase, heure (0 à 24), dedans (vivants chez eux en ce moment), vivants (ceux du lieu
## encore en vie dans la vallée), partis (vrai si le dernier vient de sortir), graine.
## Un lieu sans personne pour tourner la clé reste comme il est.
static func wanted(b: Dictionary, ctx: Dictionary) -> int:
	var genre := kind(b)
	if genre in ["chez_soi", "libre"]:
		return LAISSER
	var heure := float(ctx.get("heure", 12.0))
	var dedans := int(ctx.get("dedans", 0))
	var vivants := int(ctx.get("vivants", 0))
	if str(ctx.get("phase", "normal")) == "normal":
		if vivants <= 0:
			return LAISSER
		match genre:
			"commerce":
				return OUVRIR if shop_open(heure) else VERROUILLER
			"public":
				return OUVRIR if heure >= OUVERTURE and heure < BUREAUX_FIN else VERROUILLER
		# Chez soi : fermé à clé quand il n'y a personne, et pour la nuit.
		return VERROUILLER if dedans <= 0 or night(heure) else OUVRIR
	# Après l'annonce : qui se terre chez lui s'enferme ; qui s'en va ferme derrière lui, ou pas.
	if genre != "logement":
		return LAISSER
	if dedans > 0:
		return VERROUILLER
	if ctx.get("partis", false):
		return VERROUILLER if chance(int(b["id"]), int(ctx.get("graine", 0)), 61) < MAISON_FERMEE else OUVRIR
	return LAISSER


## Les gens tournent leur clé au moment où ils le décident (l'heure de fermer, le dernier qui
## sort, le premier qui rentre), pas à chaque minute : une porte qu'un joueur a ouverte depuis
## n'est pas refermée par personne. "memo" (numéro de lieu -> dernière décision appliquée) est
## tenu par l'hôte ; renvoie "voulu" si c'est une décision nouvelle, LAISSER sinon.
static func decide(memo: Dictionary, id: int, voulu: int, dedans: int) -> int:
	var cle := voulu * 2 + (1 if dedans > 0 else 0)
	if voulu == LAISSER or int(memo.get(id, -1)) == cle:
		return LAISSER
	memo[id] = cle
	return voulu


## À l'annonce, une partie des commerçants baissent le rideau avant de partir.
static func at_announcement(b: Dictionary, vivants: int, graine: int) -> int:
	if kind(b) != "commerce" or vivants <= 0:
		return LAISSER
	return VERROUILLER if chance(int(b["id"]), graine, 67) < COMMERCE_FERME else LAISSER


## Vrai si cette porte est fermée à clé (une porte ouverte ou tombée ne l'est jamais).
static func locked(d: Dictionary) -> bool:
	return bool(d.get("verrou", false)) and not d.get("open", false) and float(d.get("hp", 0.0)) > 0.0


## Vrai si sa serrure peut encore être tournée.
static func can_lock(d: Dictionary) -> bool:
	return not d.get("open", false) and float(d.get("hp", 0.0)) > 0.0 and not d.get("force", false)


## Tourne la serrure. Renvoie "" si c'est fait, sinon ce qui l'empêche.
static func turn(d: Dictionary, on: bool) -> String:
	if d.get("open", false) or float(d.get("hp", 0.0)) <= 0.0:
		return "Il faut d'abord la fermer."
	if d.get("force", false):
		return "La serrure est cassée."
	if on:
		d["verrou"] = true
	else:
		d.erase("verrou")
	return ""


## La serrure cède ou saute : la porte ne se fermera plus jamais à clé.
static func break_lock(d: Dictionary) -> void:
	d.erase("verrou")
	d["force"] = true


## Un effort de plus au pied-de-biche sur une porte qui en a déjà subi "deja" : {efforts, cede}.
static func force(deja: int) -> Dictionary:
	var n := maxi(0, deja) + 1
	return {"efforts": n, "cede": n >= FORCE_EFFORTS}


## Ce qu'un coup d'arme enlève à une porte qu'on défonce.
static func hit_damage(degats: float) -> float:
	return maxf(1.0, degats * COUP)


# --- Clés ---

## L'état d'une clé de porte : ce qu'elle ouvre, et le mot qu'on en lit.
static func door_key(building_id: int) -> Dictionary:
	var genre := kind(Layout.building(building_id))
	return {"porte": building_id, "de": {"chez_soi": "chez_toi", "logement": "maison", "commerce": "commerce"}.get(genre, "batiment")}


static func car_key(car: int) -> Dictionary:
	return {"voiture": car, "de": "voiture"}


## Le nom qu'on lit sur une clé.
static func key_name(etat: Dictionary) -> String:
	return Items.CLES.get(str(etat.get("de", "")), "Clé")


## Vrai si cet inventaire contient la clé de cette porte ("quoi" : "porte" ou "voiture").
static func has_key(inv: Array, numero: int, quoi := "porte") -> bool:
	for it: Dictionary in inv:
		if it.get("type", "") == "cle" and int((it.get("etat", {}) as Dictionary).get(quoi, -1)) == numero:
			return true
	return false


## La clé qu'un mort avait en poche : l'état de la clé, ou {}. "a" : sa fiche (id, home).
static func corpse_key(a: Dictionary, graine: int) -> Dictionary:
	var home := int(a.get("home", -1))
	if home < 0 or a.get("joueur", false) or kind(Layout.building(home)) in ["chez_soi", "libre"]:
		return {}
	if chance(int(a.get("id", 0)), graine, 71) >= CLE_SUR_SOI:
		return {}
	return door_key(home)


## Les meubles d'un bâtiment où une clé peut traîner, les petits tiroirs d'abord.
static func key_spots(b: Dictionary) -> Array:
	var devant := []
	var ensuite := []
	var meubles := Layout.furniture(b)
	for i in meubles.size():
		var g := Containers.genre(meubles[i])
		if g == "" or g in ["frigo", "cuisiniere", "evier", "lit"]:
			continue
		if g in ["chevet", "bureau", "comptoir", "pupitre"]:
			devant.append(Layout.store_key(int(b["id"]), i))
		else:
			ensuite.append(Layout.store_key(int(b["id"]), i))
	devant.append_array(ensuite)
	return devant


## Le logement le plus proche d'une voiture garée : c'est là que vit celui qui la conduit.
static func car_home(pos: Vector3) -> Dictionary:
	var best := {}
	var dmin := 60.0 * 60.0
	for b: Dictionary in Layout.buildings():
		if not Layout.is_home(b) or int(b["id"]) == Layout.PLAYER_HOME:
			continue
		var d := (b["c"] as Vector3).distance_squared_to(Vector3(pos.x, 0.0, pos.z))
		if d < dmin:
			dmin = d
			best = b
	return best


## Les clés rangées dans les meubles à la création du monde : [{etat, meubles: [numéros où
## l'essayer, dans l'ordre]}]. Un double dans une partie des logements ; la clé d'une voiture
## garée dans la maison la plus proche, ou dans sa boîte à gants si elle est restée ouverte.
## Les autres voitures n'ont plus de clé nulle part.
static func key_plan(graine: int) -> Array:
	var out := []
	for b: Dictionary in Layout.buildings():
		var genre := kind(b)
		if genre == "logement" and chance(int(b["id"]), graine, 73) < CLE_CHEZ_SOI:
			out.append({"etat": door_key(int(b["id"])), "meubles": key_spots(b)})
		elif genre == "commerce":
			out.append({"etat": door_key(int(b["id"])), "meubles": key_spots(b)})    # sous le comptoir
	var autos: Dictionary = Layout.vehicles()
	for key: int in autos:
		if autos[key]["type"] != "voiture":
			continue
		if Containers.car_locked("voiture", key, graine):
			var chez := car_home(autos[key]["pos"])
			if not chez.is_empty() and chance(key, graine, 79) < CLE_VOITURE_MAISON:
				out.append({"etat": car_key(key), "meubles": key_spots(chez)})
		elif chance(key, graine, 83) < CLE_VOITURE_DEDANS:
			out.append({"etat": car_key(key), "meubles": [key]})
	return out


## Là où pend la clé de la maison des joueurs : au mur, à côté de la porte, à l'intérieur.
static func home_key_spot() -> Vector3:
	var b := Layout.building(Layout.PLAYER_HOME)
	var c: Vector3 = b["c"]
	var dir: float = b["dir"]
	return Vector3(c.x + float(b.get("px", 0.0)) + Layout.DOOR_W / 2.0 + 0.35, 1.35, c.z + dir * (float(b["d"]) / 2.0 - Layout.WALL - 0.06))


# --- Ce qu'on lit devant une porte ---

## Ce que la touche F fait de cette porte fermée, pour celui-là : "forcer" (un levier en main),
## "verrouiller" ou "deverrouiller" (de l'intérieur, ou la clé sur soi), ou "".
static func work(d: Dictionary, inv: Array, dedans: bool, door_id: int) -> String:
	if d.is_empty() or d.get("open", false) or float(d.get("hp", 0.0)) <= 0.0:
		return ""
	for it: Dictionary in inv:
		if Grid.MAINS.has(it.get("slot", "")) and Containers.levers(it["type"]):
			return "forcer"
	if d.get("force", false) or not (dedans or has_key(inv, door_id)):
		return ""
	return "deverrouiller" if d.get("verrou", false) else "verrouiller"


static func work_prompt(geste: String) -> String:
	return {"forcer": "[F] Forcer la porte (tenir)", "verrouiller": "[F] Verrouiller", "deverrouiller": "[F] Déverrouiller"}.get(geste, "")


# --- Alarmes des commerces ---

## Vrai si ce bâtiment a une alarme (elle ne sonne que tant qu'il a du courant).
static func has_alarm(b: Dictionary, graine: int) -> bool:
	return not b.is_empty() and ALARME_GENRES.has(b["kind"]) and chance(int(b["id"]), graine, 89) < ALARME_PART


## Une porte forcée, défoncée ou enfoncée, une vitre brisée : l'alarme part-elle ? Elle ne part
## qu'une fois, s'il y a du courant. Si oui, la fiche de la porte retient jusqu'à quand.
static func trip(d: Dictionary, b: Dictionary, graine: int, courant: bool, t: float) -> bool:
	if d.get("sonne", false) or not courant or not has_alarm(b, graine):
		return false
	d["sonne"] = true
	d["alarme"] = t + ALARME_MINUTES * 60.0
	return true


## Vrai si l'alarme de cette porte hurle encore. Plus de courant, ou le temps passé : elle se tait.
static func rings(d: Dictionary, courant: bool, t: float) -> bool:
	return courant and d.has("alarme") and t < float(d["alarme"])
