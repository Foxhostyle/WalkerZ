extends RefCounted
## Les blessures : où elles sont, ce qu'elles font, comment elles guérissent et se soignent.
## Fonctions pures sur le dictionnaire du corps (voir body.gd), dont elles tiennent la liste
## body["plaies"]. Les durées sont en secondes de jeu.
##
## Une blessure :
##   id         : numéro (les morsures « exposées » de body["expo"] y renvoient par "plaie")
##   part       : partie du corps (PARTIES)
##   genre      : voir GENRES
##   grav       : gravité, de 0 (rien) à 1 (très grave)
##   sang       : saignement, en points de vie perdus par heure
##   soin       : guérison, de 0 (fraîche) à 1 (guérie : elle disparaît)
##   sale       : saleté de la plaie, de 0 à 1 ; c'est elle qui amène l'infection ordinaire
##   inf        : infection ordinaire : -1 = aucune, sinon de 0 à 100
##   pans       : pansement : "", "bandage", "bandes" ou "plantain"
##   pans_sale  : saleté du pansement, de 0 (propre) à 1 et plus (sale : à changer)
##   pans_tenue : soin mis à le poser (1 = normal) ; bien posé, il se salit moins vite
##   recousu, attelle, eclat : points de suture, attelle posée, éclat de verre resté dedans
##   age        : secondes depuis la blessure
##   ferme      : (plaie profonde pas recousue) de 0 à 1, ce que ses lèvres ont repris d'elles-mêmes
##                sous un pansement propre et au repos ; à 1 elle ne suinte plus
##
## L'infection ordinaire (plaie sale) n'a rien à voir avec celle des morts (body["infection"]) :
## elle se nettoie, se soigne aux antibiotiques, et ne fait relever personne.

const Traits := preload("res://scripts/traits.gd")
const Items := preload("res://scripts/items.gd")

const HOUR := 3600.0

const PARTIES := ["tete", "cou", "torse", "bras_g", "bras_d", "main_g", "main_d", "jambe_g", "jambe_d", "pied_g", "pied_d"]
const NOMS := {
	"tete": "Tête", "cou": "Cou", "torse": "Torse", "bras_g": "Bras gauche", "bras_d": "Bras droit",
	"main_g": "Main gauche", "main_d": "Main droite", "jambe_g": "Jambe gauche", "jambe_d": "Jambe droite",
	"pied_g": "Pied gauche", "pied_d": "Pied droit",
}
## « Il t'a mordu … »
const NOMS_AU := {
	"tete": "à la tête", "cou": "au cou", "torse": "au torse", "bras_g": "au bras gauche", "bras_d": "au bras droit",
	"main_g": "à la main gauche", "main_d": "à la main droite", "jambe_g": "à la jambe gauche", "jambe_d": "à la jambe droite",
	"pied_g": "au pied gauche", "pied_d": "au pied droit",
}
## Où un mort attrape et mord le plus souvent : les bras qu'on lui oppose, puis le haut du corps.
const CIBLES := {
	"bras_g": 18, "bras_d": 18, "main_g": 8, "main_d": 8, "torse": 20, "cou": 4, "tete": 6,
	"jambe_g": 8, "jambe_d": 8, "pied_g": 1, "pied_d": 1,
}

## Les genres de blessures.
##   sang    : saignement d'une blessure de gravité moyenne (pv/h)
##   caillot : ce que le saignement perd par heure quand il s'arrête seul
##   douleur : de 0 à 1, pour une blessure grave
##   sale    : saleté de départ (risque d'infection ordinaire)
##   heures  : temps de guérison, bien soignée
##   ouverte : la peau est ouverte (ça se nettoie, se panse, s'infecte)
##   gene    : ce que la blessure enlève au membre, de 0 à 1, pour une blessure grave
const GENRES := {
	"egratignure": {"nom": "égratignure", "sang": 0.6, "caillot": 1.0, "douleur": 0.08, "sale": 0.2, "heures": 24.0, "ouverte": true, "gene": 0.05},
	"griffure": {"nom": "griffure", "sang": 1.5, "caillot": 1.0, "douleur": 0.15, "sale": 0.35, "heures": 36.0, "ouverte": true, "gene": 0.15},
	"coupure": {"nom": "coupure", "sang": 2.0, "caillot": 0.5, "douleur": 0.15, "sale": 0.3, "heures": 48.0, "ouverte": true, "gene": 0.25},
	"laceration": {"nom": "plaie ouverte", "sang": 6.0, "caillot": 0.5, "douleur": 0.4, "sale": 0.5, "heures": 96.0, "ouverte": true, "gene": 0.5},
	"morsure": {"nom": "morsure", "sang": 3.0, "caillot": 0.5, "douleur": 0.45, "sale": 0.8, "heures": 120.0, "ouverte": true, "gene": 0.5},
	"verre": {"nom": "entaille", "sang": 3.5, "caillot": 0.5, "douleur": 0.35, "sale": 0.5, "heures": 72.0, "ouverte": true, "gene": 0.4},
	"brulure": {"nom": "brûlure", "sang": 0.0, "caillot": 1.0, "douleur": 0.5, "sale": 0.4, "heures": 120.0, "ouverte": true, "gene": 0.4},
	"contusion": {"nom": "bleu", "sang": 0.0, "caillot": 1.0, "douleur": 0.2, "sale": 0.0, "heures": 36.0, "ouverte": false, "gene": 0.25},
	"entorse": {"nom": "entorse", "sang": 0.0, "caillot": 1.0, "douleur": 0.45, "sale": 0.0, "heures": 72.0, "ouverte": false, "gene": 0.7},
	"fracture": {"nom": "os cassé", "sang": 0.0, "caillot": 1.0, "douleur": 0.8, "sale": 0.0, "heures": 1000.0, "ouverte": false, "gene": 1.0},
	# Ce que laisse une plaie profonde refermée sans points : le membre reste faible des jours.
	"cicatrice": {"nom": "cicatrice qui tire", "sang": 0.0, "caillot": 1.0, "douleur": 0.12, "sale": 0.0, "heures": 192.0, "ouverte": false, "gene": 0.35},
}

const SEUIL_CAILLOT := 4.0        # au-delà, une plaie nue ne s'arrête pas de saigner seule
const PROFONDE := 0.6             # gravité à partir de laquelle une plaie ouverte veut des points
const SUINTE := 0.8               # ce que perd encore, sous le pansement, une plaie profonde pas recousue
const FERME_HEURES := 36.0        # sous un pansement propre et au repos, elle cesse de suinter en un jour et demi
const EFFORT_ROUVRE := 0.7        # effort (Body.update) à partir duquel une plaie pas recousue se rouvre : la course
const ROUVRE_SANG := 2.5          # ce qu'elle saigne de nouveau, rouverte
const INFECTION_PAR_HEURE := 0.012  # chance par heure qu'une plaie tout à fait sale s'infecte
const INFECTION_HEURES := 60.0    # d'une plaie qui rougit à l'empoisonnement du sang, sans soin
const ANTIBIO_HEURES := 24.0      # temps qu'il faut aux antibiotiques pour venir à bout d'une plaie infectée
const PANS_HEURES := {"bandage": 24.0, "bandes": 16.0, "plantain": 8.0}   # avant d'être à changer
const AUTRE := 1.25               # soigner quelqu'un d'autre : on y voit, on a ses deux mains
const SEUL_BRAS := 0.8            # se soigner soi-même un bras ou une main : d'une seule main
const ANTIDOULEUR_HEURES := 6.0
const DISINFECT_FACTOR := 0.25    # une morsure désinfectée à temps : quatre fois moins de risque
const NETTOIE := {"desinfectant": 0.1, "eau": 0.25, "eau_douteuse": 0.85}   # ce qu'il reste de saleté


# Une artère ouverte : quelques minutes pour l'arrêter.
const JET := 150.0                # points de vie par heure : à peine plus d'une minute réelle
const JET_PRESSE := 0.35          # ce qu'il en reste après chaque bandage serré par-dessus
const JET_FINI := 8.0             # en dessous, ce n'est plus qu'une plaie qui saigne
const GARROT_HEURES := 3.0        # au-delà, le membre serré s'abîme
const TARD := 12.0 * HOUR         # une plaie plus vieille que cela ne se recoud pas sans risque


# --- Se blesser ---

## Cette blessure a-t-elle ouvert une artère ? Rare ; seulement là où il en passe de grosses.
static func artery(w: Dictionary, chance: float, rng: RandomNumberGenerator) -> bool:
	if rng == null or not w["part"] in ["cou", "bras_g", "bras_d", "jambe_g", "jambe_d"] or w.get("jet", false) or rng.randf() >= chance:
		return false
	w["jet"] = true
	w["sang"] = JET
	return true


## Tire une partie du corps au hasard, là où un mort attrape le plus souvent.
static func random_part(rng: RandomNumberGenerator) -> String:
	var total := 0
	for p: String in CIBLES:
		total += int(CIBLES[p])
	var tire := rng.randi() % total
	for p: String in CIBLES:
		tire -= int(CIBLES[p])
		if tire < 0:
			return p
	return "torse"


static func _list(body: Dictionary) -> Array:
	if not body.has("plaies"):
		body["plaies"] = []
	return body["plaies"]


## Ajoute une blessure et la renvoie. Une blessure du même genre, encore fraîche, au même
## endroit, s'aggrave au lieu de s'ajouter : la liste reste courte.
static func add(body: Dictionary, part: String, genre: String, grav: float, profile: Dictionary = {}) -> Dictionary:
	if not PARTIES.has(part):
		part = "torse"
	if not GENRES.has(genre):
		genre = "contusion"
	var g: Dictionary = GENRES[genre]
	grav = clampf(grav, 0.05, 1.0)
	var sang := float(g["sang"]) * (0.5 + grav) * Traits.factor(profile, "saignement")
	if part == "cou":
		sang *= 1.5
	for vieille: Dictionary in _list(body):
		if vieille["part"] == part and vieille["genre"] == genre and float(vieille["soin"]) < 0.3:
			vieille["grav"] = minf(1.0, maxf(float(vieille["grav"]), grav) + 0.12)
			vieille["sang"] = float(vieille["sang"]) + sang * 0.6
			vieille["sale"] = maxf(float(vieille["sale"]), float(g["sale"]))
			vieille["soin"] = 0.0
			vieille["recousu"] = false
			if g["ouverte"] and vieille["pans"] != "":
				vieille["pans_sale"] = maxf(float(vieille["pans_sale"]), 0.6)   # le pansement en a pris un coup
			return vieille
	var id := int(body.get("plaie_id", 0)) + 1
	body["plaie_id"] = id
	var w := {
		"id": id, "part": part, "genre": genre, "grav": grav, "sang": sang, "soin": 0.0,
		"sale": float(g["sale"]), "inf": -1.0, "pans": "", "pans_sale": 0.0, "pans_tenue": 1.0,
		"recousu": false, "attelle": false, "eclat": false, "age": 0.0,
	}
	# Un pansement déjà en place sur cette partie couvre aussi la nouvelle plaie… et s'en trouve sali.
	if g["ouverte"]:
		for autre: Dictionary in _list(body):
			if autre["part"] == part and autre["pans"] != "":
				w["pans"] = autre["pans"]
				w["pans_tenue"] = autre["pans_tenue"]
				autre["pans_sale"] = maxf(float(autre["pans_sale"]), 0.6)
				w["pans_sale"] = autre["pans_sale"]
				break
	_list(body).append(w)
	return w


## Un éclat de verre (fenêtre brisée qu'on enjambe, vitre qu'on casse du poing) : une entaille,
## et une fois sur deux l'éclat reste dedans. Tant qu'il y est, rien ne guérit.
static func glass(body: Dictionary, part: String, profile: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var w := add(body, part, "verre", rng.randf_range(0.3, 0.8), profile)
	if rng.randf() < 0.5:
		w["eclat"] = true
	body["cause"] = "hemorragie"
	return w


## Une brûlure (feu de camp, casserole).
static func burn(body: Dictionary, part: String, grav: float, profile: Dictionary = {}) -> Dictionary:
	body["cause"] = "feu"
	return add(body, part, "brulure", grav, profile)


## Le souffle d'une bombe, des gravats : d'autant pire qu'on était près ("force" de 0 à 1).
## Renvoie les blessures reçues.
static func blast(body: Dictionary, force: float, profile: Dictionary, rng: RandomNumberGenerator) -> Array:
	var out := []
	var coups := 1 + int(force * 3.0)
	for i in coups:
		var part: String = PARTIES[rng.randi() % PARTIES.size()]
		var tire := rng.randf()
		if tire < 0.25 * force and not part in ["cou", "tete"]:
			out.append(add(body, part, "fracture", rng.randf_range(0.5, 0.9), profile))
		elif tire < 0.5:
			out.append(add(body, part, "laceration", rng.randf_range(0.3, 0.5 + 0.5 * force), profile))
			artery(out[-1], 0.15 * force, rng)
		elif tire < 0.65:
			out.append(add(body, part, "brulure", rng.randf_range(0.2, 0.4 + 0.5 * force), profile))
		else:
			out.append(add(body, part, "contusion", rng.randf_range(0.3, 0.9), profile))
	return out


## Les blessures d'une partie du corps.
static func on(body: Dictionary, part: String) -> Array:
	var out := []
	for w: Dictionary in body.get("plaies", []):
		if w["part"] == part:
			out.append(w)
	return out


static func is_open(w: Dictionary) -> bool:
	return bool(GENRES[w["genre"]]["ouverte"])


## Une plaie qui veut des points de suture.
static func is_deep(w: Dictionary) -> bool:
	return w["genre"] in ["laceration", "verre", "coupure"] and float(w["grav"]) >= PROFONDE and not w["recousu"]


## Tout le sang que perdent les blessures (pv/h).
static func bleeding(body: Dictionary) -> float:
	var total := 0.0
	for w: Dictionary in body.get("plaies", []):
		if not w.has("garrot"):
			total += float(w["sang"])
	return total


# --- Le temps passe ---

## Fait vivre les blessures "dt" secondes. ctx : celui de Body.update (dort, profile, rng), plus
## ce que le corps sait déjà : "mouille", "affaibli" (faim ou soif au plus bas), "antibio",
## "salete" (par combien la saleté de la peau et du linge multiplie le risque d'infection).
## Renvoie {sang (pv/h perdus), poison (pv/h perdus par une plaie qui empoisonne le sang),
## fievre, events}. Les événements : "plaie_infectee:PARTIE", "plaie_guerie:PARTIE",
## "pansement_sale:PARTIE".
static func update(body: Dictionary, dt: float, ctx: Dictionary) -> Dictionary:
	var h := dt / HOUR
	var events: Array = []
	var profile: Dictionary = ctx.get("profile", {})
	var rng: RandomNumberGenerator = ctx.get("rng", null)
	var dort: bool = ctx.get("dort", false)
	var antibio: bool = ctx.get("antibio", false)
	var plaies := _list(body)
	var sang := 0.0
	var poison := 0.0
	var fievre := false
	for i in range(plaies.size() - 1, -1, -1):
		var w: Dictionary = plaies[i]
		var g: Dictionary = GENRES[w["genre"]]
		var ouverte: bool = g["ouverte"]
		w["age"] = float(w["age"]) + dt

		# Le sang : il s'arrête seul si la plaie est petite, sous un pansement sinon.
		var s := float(w["sang"])
		if w.has("garrot"):
			# Le garrot arrête tout, le mal comme le bien : trop longtemps serré, le membre meurt.
			var tenu := float(w["garrot"])
			w["garrot"] = tenu + dt
			if tenu < GARROT_HEURES * HOUR and tenu + dt >= GARROT_HEURES * HOUR:
				events.append("garrot_long:" + str(w["part"]))
				w["grav"] = 1.0
				w["inf"] = maxf(float(w["inf"]), 25.0)
		elif s > 0.0:
			sang += s
			var plancher := SUINTE * (1.0 - float(w.get("ferme", 0.0))) if (is_deep(w) and w["genre"] != "coupure") else 0.0
			if w["pans"] != "":
				s = maxf(plancher, s - float(g["caillot"]) * 3.0 * h)
			elif s <= SEUIL_CAILLOT and plancher == 0.0 and not w["eclat"]:
				s = maxf(0.0, s - float(g["caillot"]) * h)
			w["sang"] = s

		# Une plaie profonde pas recousue : sous un pansement propre et au repos, ses lèvres
		# finissent par tenir et elle cesse de suinter. Nue ou sous un pansement sale, rien ne
		# tient ; à forcer (courir), elle se rouvre.
		if is_deep(w) and not w["eclat"]:
			var ferme := float(w.get("ferme", 0.0))
			if float(ctx.get("effort", 0.0)) >= EFFORT_ROUVRE:
				if reopen(w):
					events.append("plaie_rouverte:" + str(w["part"]))
			elif w["pans"] != "" and float(w["pans_sale"]) < 1.0 and float(w["inf"]) < 0.0:
				w["ferme"] = minf(1.0, ferme + h / FERME_HEURES * (1.5 if dort else 1.0))
			elif ferme > 0.0:
				w["ferme"] = maxf(0.0, ferme - h / FERME_HEURES * 2.0)
				if w["genre"] != "coupure":
					w["sang"] = maxf(float(w["sang"]), SUINTE * (1.0 - float(w["ferme"])))

		# Le pansement se salit : plus vite sur une plaie qui saigne, sous la pluie, sur du pus.
		if w["pans"] != "":
			var avant := float(w["pans_sale"])
			var usure := 1.0 / float(PANS_HEURES.get(w["pans"], 16.0)) / maxf(0.5, float(w["pans_tenue"]))
			if float(w["sang"]) > 0.0:
				usure *= 2.0
			if float(ctx.get("mouille", 0.0)) > 0.5:
				usure *= 1.5
			if float(w["inf"]) >= 0.0:
				usure *= 1.5
			w["pans_sale"] = minf(2.0, avant + usure * h)
			if avant < 1.0 and float(w["pans_sale"]) >= 1.0:
				events.append("pansement_sale:" + str(w["part"]))

		# L'infection ordinaire : elle guette toute plaie ouverte tant qu'elle n'est pas refermée.
		var inf := float(w["inf"])
		if inf < 0.0:
			if ouverte and float(w["soin"]) < 0.6 and rng != null:
				# "salete" : ce que la crasse et le sang sur soi y ajoutent (sim/hygiene.gd).
				if rng.randf() < INFECTION_PAR_HEURE * dirt(w) * Traits.factor(profile, "infection") * float(ctx.get("salete", 1.0)) * h:
					w["inf"] = 0.0
					events.append("plaie_infectee:" + str(w["part"]))
		else:
			var propre: bool = float(w["sale"]) < 0.15 and w["pans"] != "" and float(w["pans_sale"]) < 1.0
			if antibio:
				inf -= 100.0 / ANTIBIO_HEURES * h
			elif propre and inf < 30.0:
				inf -= 100.0 / 96.0 * h      # propre et couverte, une rougeur passe toute seule
			else:
				inf += 100.0 / INFECTION_HEURES * (0.6 if propre else 1.0) * h
			if inf <= 0.0:
				w["inf"] = -1.0
				w["sale"] = minf(float(w["sale"]), 0.1)
			else:
				w["inf"] = minf(100.0, inf)
				if inf >= 30.0:
					fievre = true
				if inf >= 100.0:
					poison += 8.0
				elif inf >= 70.0:
					poison += 3.0

		# La guérison.
		if float(w["inf"]) < 0.0 and not w["eclat"]:
			var v := 1.0 / float(g["heures"])
			if dort:
				v *= 1.5
			if ctx.get("affaibli", false):
				v *= 0.5
			if ouverte:
				if is_deep(w):
					v *= 0.4       # les lèvres d'une plaie profonde ne se rejoignent pas seules
				if w["pans"] != "":
					v *= 1.3 if float(w["pans_sale"]) < 1.0 else 0.8
			elif w["genre"] == "fracture":
				v *= 1.0 if w["attelle"] else 0.35
			elif w["genre"] == "entorse":
				v *= 1.4 if (w["attelle"] or w["pans"] != "") else 1.0
			w["soin"] = float(w["soin"]) + v * h
			if float(w["soin"]) >= 1.0:
				events.append("plaie_guerie:" + str(w["part"]))
				if is_deep(w):
					# Refermée sans points : la peau a repris de travers, le membre reste faible.
					plaies[i] = {"id": w["id"], "part": w["part"], "genre": "cicatrice", "grav": w["grav"], "sang": 0.0, "soin": 0.0,
						"sale": 0.0, "inf": -1.0, "pans": "", "pans_sale": 0.0, "pans_tenue": 1.0,
						"recousu": false, "attelle": false, "eclat": false, "age": w["age"]}
				else:
					plaies.remove_at(i)
	return {"sang": sang, "poison": poison, "fievre": fievre, "events": events}


## Rouvre une plaie profonde pas recousue qui avait commencé à tenir : elle saigne de nouveau
## et tout est à reprendre. Renvoie vrai si elle s'est rouverte.
static func reopen(w: Dictionary) -> bool:
	if not is_deep(w) or float(w.get("ferme", 0.0)) <= 0.0:
		return false
	w["ferme"] = 0.0
	w["soin"] = float(w["soin"]) * 0.5
	w["sang"] = maxf(float(w["sang"]), ROUVRE_SANG)
	if w["pans"] != "":
		w["pans_sale"] = maxf(float(w["pans_sale"]), 0.6)
	return true


## Un effort brusque (un coup porté) : les plaies profondes pas recousues des bras, des mains
## et du torse qui commençaient à tenir se rouvrent une fois sur deux. Renvoie les parties
## rouvertes.
static func strain(body: Dictionary, rng: RandomNumberGenerator, chance := 0.5) -> Array:
	var out := []
	for w: Dictionary in body.get("plaies", []):
		if w["part"] in ["bras_g", "bras_d", "main_g", "main_d", "torse"] and float(w.get("ferme", 0.0)) > 0.0 \
				and (rng == null or rng.randf() < chance) and reopen(w):
			out.append(w["part"])
	return out


## Saleté qui compte pour l'infection : celle de la plaie, moins sous un pansement propre,
## bien plus sous un pansement sale.
static func dirt(w: Dictionary) -> float:
	var s := float(w["sale"])
	if w["eclat"]:
		s += 0.2
	if w["pans"] == "":
		return s
	if float(w["pans_sale"]) >= 1.0:
		return s * 1.6 + 0.3
	return s * 0.4


## Desserre un garrot (on récupère la corde). Sous un pansement qui a pris, ça ne coule plus guère.
static func untie(body: Dictionary, part: String) -> Dictionary:
	var fait := false
	for w: Dictionary in on(body, part):
		if w.has("garrot"):
			w.erase("garrot")
			fait = true
	return {"ok": fait, "msg": "Le garrot est desserré." if fait else "Il n'y a pas de garrot là.", "rend": ["corde"] if fait else []}


## Vrai si une plaie infectée donne de la fièvre.
static func fever(body: Dictionary) -> bool:
	for w: Dictionary in body.get("plaies", []):
		if float(w["inf"]) >= 30.0:
			return true
	return false


# --- Ce que ça fait ---

## Douleur d'une blessure, de 0 à 1.
static func _pain_of(w: Dictionary) -> float:
	var g: Dictionary = GENRES[w["genre"]]
	var remis := float(w["soin"])
	if w["genre"] == "fracture":
		remis = 1.0 - pow(1.0 - remis, 3.0)    # le plus dur passe en dix jours, l'os met six semaines
	var p := float(g["douleur"]) * (0.4 + 0.6 * float(w["grav"])) * (1.0 - 0.85 * remis)
	if w["attelle"]:
		p *= 0.6
	elif w["pans"] != "" and float(w["pans_sale"]) < 1.0:
		p *= 0.85
	if float(w["inf"]) >= 0.0:
		p += 0.1 + 0.25 * float(w["inf"]) / 100.0
	if w["eclat"]:
		p += 0.15
	return clampf(p, 0.0, 1.0)


## Douleur de tout le corps, de 0 à 1 ; les antidouleurs l'étouffent sans rien guérir.
static func pain(body: Dictionary) -> float:
	var reste := 1.0
	for w: Dictionary in body.get("plaies", []):
		reste *= 1.0 - _pain_of(w)
	var d := 1.0 - reste
	if float(body.get("antidouleur", 0.0)) > 0.0:
		d *= 0.35
	return d


## Ce que la blessure enlève à son membre, de 0 à 1.
static func _impact(w: Dictionary) -> float:
	var g: Dictionary = GENRES[w["genre"]]
	var x := float(g["gene"]) * (0.4 + 0.6 * float(w["grav"])) * pow(maxf(0.0, 1.0 - float(w["soin"])), 3.0 if w["genre"] == "fracture" else 0.8)
	if w["genre"] == "fracture" and w["attelle"]:
		x *= 0.6
	elif w["genre"] == "entorse" and (w["attelle"] or w["pans"] != ""):
		x *= 0.7
	if float(w["inf"]) >= 30.0:
		x += 0.15
	return clampf(x, 0.0, 1.0)


## Gêne de chaque région, de 0 à 1 : {jambes, bras_d, bras_g, tete, torse, douleur}.
static func handicap(body: Dictionary) -> Dictionary:
	var out := {"jambes": 0.0, "bras_d": 0.0, "bras_g": 0.0, "tete": 0.0, "torse": 0.0}
	for w: Dictionary in body.get("plaies", []):
		var x := _impact(w)
		var part: String = w["part"]
		var ou := ""
		match part:
			"jambe_g", "jambe_d":
				ou = "jambes"
			"pied_g", "pied_d":
				ou = "jambes"
				x *= 0.8
			"bras_d", "main_d":
				ou = "bras_d"
			"bras_g", "main_g":
				ou = "bras_g"
			"tete":
				ou = "tete"
			"torse", "cou":
				ou = "torse"
		out[ou] = maxf(float(out[ou]), x)
	out["douleur"] = pain(body)
	return out


## Applique les blessures aux effets du corps (voir Body.effects). Ajoute :
##   boite (0 à 1), course (part de la course encore possible), coup (force des coups),
##   coup_lent (délai entre deux coups), gestes (gestes de fabrication en plus), portage, douleur.
static func apply(effets: Dictionary, body: Dictionary) -> Dictionary:
	var h := handicap(body)
	var boite: float = h["jambes"]
	var bd: float = h["bras_d"]
	var bg: float = h["bras_g"]
	var douleur: float = h["douleur"]
	effets["vitesse"] = float(effets.get("vitesse", 1.0)) * (1.0 - 0.5 * boite)
	effets["endurance"] = float(effets.get("endurance", 1.0)) * (1.0 - 0.4 * float(h["torse"])) * (1.0 - 0.3 * douleur)
	effets["flou"] = maxf(float(effets.get("flou", 0.0)), 0.7 * float(h["tete"]))
	effets["tremble"] = maxf(float(effets.get("tremble", 0.0)), 0.5 * douleur)
	effets["boite"] = boite
	effets["course"] = clampf(1.0 - boite / 0.6, 0.0, 1.0)
	effets["coup"] = 1.0 - 0.5 * bd - 0.15 * bg
	effets["coup_lent"] = 1.0 + 0.6 * bd + 0.15 * bg
	effets["gestes"] = 1.0 + 0.8 * maxf(bd, bg) + 0.4 * minf(bd, bg)
	effets["portage"] = maxf(0.4, 1.0 - 0.3 * maxf(bd, bg) - 0.15 * minf(bd, bg) - 0.3 * float(h["torse"]))
	effets["douleur"] = douleur
	return effets


# --- Les vêtements ---

## Ce que les vêtements portés arrêtent sur cette partie du corps : {protege (0 à 1), uids}.
## Un vêtement abîmé protège moins ; deux épaisseurs valent mieux qu'une.
static func cover(inv: Array, part: String) -> Dictionary:
	var passe := 1.0
	var uids := []
	for it: Dictionary in inv:
		if it.get("slot", "") != "porte" or not Items.is_clothing(it["type"]):
			continue
		var v: Dictionary = Items.TYPES[it["type"]]["vetement"]
		if not (v.get("couvre", []) as Array).has(part):
			continue
		var usure := clampf(float((it.get("etat", {}) as Dictionary).get("usure", 0.0)), 0.0, 1.0)
		passe *= 1.0 - float(v.get("protege", 0.0)) * (1.0 - usure)
		uids.append(int(it["uid"]))
	return {"protege": 1.0 - passe, "uids": uids}


## Les vêtements qui couvrent cette partie prennent le coup : ils s'abîment ("force" : 1 pour
## une griffure, 2 pour une morsure). Renvoie les noms de ceux qui viennent de partir en lambeaux.
static func scuff(inv: Array, part: String, force := 1.0) -> Array:
	var finis := []
	for it: Dictionary in inv:
		if it.get("slot", "") != "porte" or not Items.is_clothing(it["type"]):
			continue
		var v: Dictionary = Items.TYPES[it["type"]]["vetement"]
		if not (v.get("couvre", []) as Array).has(part) or float(v.get("protege", 0.0)) <= 0.0:
			continue
		if not it.has("etat"):
			it["etat"] = {}
		var avant := float(it["etat"].get("usure", 0.0))
		it["etat"]["usure"] = minf(1.0, avant + force / float(v.get("tenue", 12)))
		if avant < 1.0 and float(it["etat"]["usure"]) >= 1.0:
			finis.append(Items.nom(it["type"]))
	return finis


# --- Soigner ---

## Ce qu'un objet permet de faire à une blessure : {action, …}, ou {} s'il ne soigne rien.
##   panser   : pans ("bandage", "bandes", "plantain"), force, sale
##   nettoyer : produit ("desinfectant", "eau", "eau_douteuse")
##   recoudre, attelle
##   avaler   : quoi ("antidouleur", "antibio")
static func care_of(type: String, etat: Dictionary = {}) -> Dictionary:
	var info: Dictionary = Items.TYPES.get(type, {})
	match info.get("soin", ""):
		"bandage":
			var pans := "bandage"
			if type == "plantain":
				pans = "plantain"
			elif type in ["bandes", "bandes_sales"]:
				pans = "bandes"
			return {"action": "panser", "pans": pans, "force": float(info.get("force", 6.0)), "sale": type == "bandes_sales"}
		"desinfectant":
			return {"action": "nettoyer", "produit": "desinfectant"}
		"suture":
			return {"action": "recoudre"}
		"attelle":
			return {"action": "attelle"}
		"antidouleur":
			return {"action": "avaler", "quoi": "antidouleur"}
		"antibio":
			return {"action": "avaler", "quoi": "antibio"}
	if type == "corde":
		return {"action": "garrot"}
	if info.has("boit") and type in ["eau", "casserole_eau"]:
		return {"action": "nettoyer", "produit": "eau" if etat.get("eau", "sure") == "sure" else "eau_douteuse"}
	return {}


## Ce qu'on peut faire à cette partie du corps, là, maintenant :
## {nettoyer, panser, changer, recoudre, attelle, retirer_pansement, retirer_eclat, retirer_attelle}.
static func options(body: Dictionary, part: String) -> Dictionary:
	var o := {"nettoyer": false, "panser": false, "changer": false, "recoudre": false, "attelle": false,
		"retirer_pansement": false, "retirer_eclat": false, "retirer_attelle": false, "garrot": false, "retirer_garrot": false}
	for w: Dictionary in on(body, part):
		var nu: bool = w["pans"] == ""
		if w.has("garrot"):
			o["retirer_garrot"] = true
		elif w.get("jet", false) and part != "cou":
			o["garrot"] = true
		if w["pans"] != "":
			o["retirer_pansement"] = true
			o["changer"] = true
		if w["eclat"] and nu:
			o["retirer_eclat"] = true
		if is_open(w) and nu:
			o["panser"] = true
			if float(w["soin"]) < 0.9:
				o["nettoyer"] = true
			if is_deep(w) and not w["eclat"]:
				o["recoudre"] = true
		if w["genre"] == "entorse" and nu and not w["attelle"]:
			o["panser"] = true     # un bandage serré tient une cheville
		if w["genre"] in ["fracture", "entorse"] and not part in ["tete", "cou", "torse"]:
			if w["attelle"]:
				o["retirer_attelle"] = true
			else:
				o["attelle"] = true
	return o


## Vrai si ce pansement tiendrait sur cette blessure (mêmes refus que treat).
static func holds(w: Dictionary, soin: Dictionary) -> bool:
	return (is_open(w) or w["genre"] == "entorse") and not w["eclat"] \
		and not (soin.get("pans", "") == "plantain" and float(w["sang"]) > 3.0)


## La partie du corps qui a le plus besoin de ce soin ("" si aucune) : pour « Utiliser »
## sans dire où.
static func best_part(body: Dictionary, soin: Dictionary) -> String:
	var best := ""
	var score := 0.0
	for part: String in PARTIES:
		var o := options(body, part)
		var s := 0.0
		for w: Dictionary in on(body, part):
			match soin.get("action", ""):
				"panser":
					if not holds(w, soin):
						pass      # un éclat dedans, ou trop de sang pour des feuilles : rien n'y tiendrait
					elif o["panser"] and w["pans"] == "" and is_open(w):
						s = maxf(s, 1.0 + float(w["sang"]) + float(w["grav"]))
					elif o["panser"] and w["pans"] == "" and w["genre"] == "entorse" and not w["attelle"]:
						s = maxf(s, 0.3 + 0.5 * float(w["grav"]))     # une cheville à bander : ça presse moins
					elif o["changer"] and w.get("jet", false):
						s = maxf(s, 1.0 + float(w["sang"]))
					elif o["changer"] and float(w["pans_sale"]) >= 0.5:
						s = maxf(s, 0.5 + float(w["pans_sale"]) * 0.4)
				"nettoyer":
					if o["nettoyer"] and is_open(w) and w["pans"] == "" and float(w["sale"]) >= 0.15:
						s = maxf(s, 1.0 + float(w["sale"]) + (1.0 if w["genre"] in ["morsure", "griffure"] and float(w["age"]) < HOUR else 0.0))
				"recoudre":
					if o["recoudre"] and is_deep(w) and w["pans"] == "" and not w["eclat"]:
						s = maxf(s, 1.0 + float(w["grav"]))
				"garrot":
					if o["garrot"]:
						s = maxf(s, 5.0)
				"attelle":
					if o["attelle"] and not w["attelle"]:
						s = maxf(s, (2.0 if w["genre"] == "fracture" else 1.0) + float(w["grav"]))
		if s > score:
			score = s
			best = part
	return best


## Soigne une partie du corps avec ce que permet un objet (voir care_of).
## opts : soigneur (sa fiche), autre (vrai si l'on soigne quelqu'un d'autre), rng,
##        adresse (ce que l'habitude de soigner ajoute : 1 pour un débutant).
## Renvoie {ok, msg, rend}. "rend" : ce qu'on retire au passage (un vieux pansement).
## Quand ok est faux, rien n'a changé et l'objet n'est pas entamé.
static func treat(body: Dictionary, part: String, soin: Dictionary, opts: Dictionary = {}) -> Dictionary:
	var soigneur: Dictionary = opts.get("soigneur", {})
	var autre: bool = opts.get("autre", false)
	var rng: RandomNumberGenerator = opts.get("rng", null)
	var main := Traits.factor(soigneur, "soin")
	var propre := Traits.factor(soigneur, "desinfection")
	# L'habitude de soigner (voir skills.gd) : 1 pour un débutant.
	main *= float(opts.get("adresse", 1.0))
	propre *= float(opts.get("adresse", 1.0))
	if autre:
		main *= AUTRE
		propre *= AUTRE
	elif part in ["bras_g", "bras_d", "main_g", "main_d"]:
		main *= SEUL_BRAS
	var action: String = soin.get("action", "")
	if action == "avaler":
		return swallow(body, str(soin.get("quoi", "")))
	if not PARTIES.has(part):
		return {"ok": false, "msg": "Où ça ?", "rend": []}
	var la := on(body, part)
	var o := options(body, part)
	var rend := []
	match action:
		"panser":
			if not o["panser"] and not o["changer"]:
				return {"ok": false, "msg": "Il n'y a rien à panser là.", "rend": []}
			# Avant de défaire l'ancien pansement : le nouveau tiendra-t-il sur une plaie au moins ?
			# Sinon rien ne change (on ne se retrouve pas la plaie à l'air, le pansement perdu).
			var feuilles: bool = soin.get("pans", "") == "plantain"
			var posable := la.any(func(x: Dictionary) -> bool:
				return (is_open(x) or x["genre"] == "entorse") and not x["eclat"] and not (feuilles and float(x["sang"]) > 3.0))
			if not posable:
				var verre := la.any(func(x: Dictionary) -> bool: return x["eclat"])
				return {"ok": false, "msg": "Il y a un éclat de verre dedans : il faut l'ôter d'abord." if verre else "Ça saigne trop pour des feuilles.", "rend": []}
			if o["changer"]:
				rend = undress(body, part)["rend"]
			var fait := false
			var traverse := false
			for w: Dictionary in la:
				if not is_open(w) and w["genre"] != "entorse":
					continue
				if w["eclat"]:
					continue
				if soin.get("pans", "") == "plantain" and float(w["sang"]) > 3.0:
					continue      # des feuilles ne tiennent pas une plaie qui pisse le sang
				w["pans"] = soin.get("pans", "bandage")
				w["pans_sale"] = 1.0 if soin.get("sale", false) else 0.0
				w["pans_tenue"] = main
				if w.get("jet", false):
					# Une artère : on appuie, on serre, et l'on recommence par-dessus.
					w["sang"] = float(w["sang"]) * (0.04 if w.has("garrot") else clampf(JET_PRESSE / main, 0.15, 0.7))
					w["pans_sale"] = 0.8
					if float(w["sang"]) < JET_FINI:
						w.erase("jet")
					else:
						traverse = true
				else:
					w["sang"] = maxf(0.0, float(w["sang"]) - float(soin.get("force", 6.0)) * main)
				fait = true
			if not fait:
				var eclat := la.any(func(x: Dictionary) -> bool: return x["eclat"])
				return {"ok": false, "msg": "Il y a un éclat de verre dedans : il faut l'ôter d'abord." if eclat else "Ça saigne trop pour des feuilles.", "rend": rend}
			if traverse:
				return {"ok": true, "msg": "Le sang traverse déjà. Il faut en remettre, et serrer plus fort.", "rend": rend}
			if soin.get("sale", false):
				return {"ok": true, "msg": "C'est pansé, mais ces bandes sont sales.", "rend": rend}
			return {"ok": true, "msg": "Le pansement est changé." if not rend.is_empty() else "C'est pansé.", "rend": rend}
		"nettoyer":
			if not o["nettoyer"]:
				if o["retirer_pansement"]:
					return {"ok": false, "msg": "Il faut d'abord retirer le pansement.", "rend": []}
				return {"ok": false, "msg": "Il n'y a pas de plaie à nettoyer là.", "rend": []}
			var produit: String = soin.get("produit", "eau")
			var reste := clampf(float(NETTOIE.get(produit, 0.85)) / propre, 0.02, 1.0)
			var ids := []
			for w: Dictionary in la:
				if not is_open(w) or w["pans"] != "":
					continue
				w["sale"] = float(w["sale"]) * reste
				ids.append(int(w["id"]))
				if produit == "desinfectant" and float(w["inf"]) >= 0.0 and float(w["inf"]) < 40.0:
					w["inf"] = float(w["inf"]) - 20.0 * propre
					if float(w["inf"]) <= 0.0:
						w["inf"] = -1.0
			if produit == "desinfectant":
				# Les règles de la morsure : désinfectée dans l'heure, elle s'infecte bien moins souvent.
				for e: Dictionary in body.get("expo", []):
					if ids.has(int(e.get("plaie", -1))) and not e.get("soignee", false):
						e["chance"] = float(e["chance"]) * DISINFECT_FACTOR / propre
						e["soignee"] = true
				return {"ok": true, "msg": "Ça brûle. La plaie est propre.", "rend": []}
			if produit == "eau":
				return {"ok": true, "msg": "La plaie est rincée. C'est mieux que rien.", "rend": []}
			return {"ok": true, "msg": "Cette eau-là ne nettoie pas grand-chose.", "rend": []}
		"recoudre":
			if not o["recoudre"]:
				if o["retirer_pansement"]:
					return {"ok": false, "msg": "Il faut d'abord retirer le pansement.", "rend": []}
				return {"ok": false, "msg": "Rien à recoudre là.", "rend": []}
			var enferme := false
			for w: Dictionary in la:
				if is_deep(w) and w["pans"] == "" and not w["eclat"]:
					# Vieille d'une demi-journée ou souillée, une plaie refermée garde la saleté dedans.
					if rng != null and float(w["inf"]) < 0.0 and (float(w["age"]) > TARD or float(w["sale"]) >= 0.3) and rng.randf() < 0.5:
						w["inf"] = 1.0
						enferme = true
					w["recousu"] = true
					w.erase("jet")
					w["sang"] = 0.0
					# Sans le coup de main, l'aiguille fait entrer autant de saleté qu'elle en ferme.
					if rng != null and rng.randf() < 0.35 / main:
						w["sale"] = minf(1.0, float(w["sale"]) + 0.25)
			if enferme:
				return {"ok": true, "msg": "La plaie est refermée, mais elle n'était pas nette : elle bat, dessous.", "rend": []}
			return {"ok": true, "msg": "Point après point, la plaie est refermée. Ça fait mal, ça tient.", "rend": []}
		"garrot":
			if not o["garrot"]:
				return {"ok": false, "msg": "Un garrot n'arrangerait rien là.", "rend": []}
			for w: Dictionary in la:
				if w.get("jet", false):
					w["garrot"] = 0.0
			return {"ok": true, "msg": "Tu serres jusqu'à ce que le sang s'arrête. Ça ne peut pas rester longtemps.", "rend": []}
		"attelle":
			if not o["attelle"]:
				return {"ok": false, "msg": "Une attelle ne servirait à rien là.", "rend": []}
			for w: Dictionary in la:
				if w["genre"] in ["fracture", "entorse"]:
					w["attelle"] = true
			return {"ok": true, "msg": "L'attelle tient le membre droit.", "rend": []}
	return {"ok": false, "msg": "Ça ne soigne pas ça.", "rend": []}


## Retire le pansement d'une partie du corps. Renvoie {ok, msg, rend} : des bandes sales,
## qu'on peut faire bouillir (les feuilles, elles, se jettent).
static func undress(body: Dictionary, part: String) -> Dictionary:
	var rend := []
	var fait := false
	for w: Dictionary in on(body, part):
		if w["pans"] == "":
			continue
		fait = true
		if w["pans"] != "plantain" and rend.is_empty():
			rend.append("bandes_sales")
		w["pans"] = ""
		w["pans_sale"] = 0.0
		w["pans_tenue"] = 1.0
	return {"ok": fait, "msg": "Le pansement est retiré." if fait else "Il n'y a pas de pansement là.", "rend": rend}


## Retire un éclat de verre, du bout des doigts : ça saigne un peu plus, mais ça pourra guérir.
static func extract(body: Dictionary, part: String) -> Dictionary:
	for w: Dictionary in on(body, part):
		if w["eclat"]:
			if w["pans"] != "":
				return {"ok": false, "msg": "Il faut d'abord retirer le pansement.", "rend": []}
			w["eclat"] = false
			w["sang"] = float(w["sang"]) + 1.0
			return {"ok": true, "msg": "L'éclat vient, avec un filet de sang.", "rend": []}
	return {"ok": false, "msg": "Il n'y a rien à ôter là.", "rend": []}


## Défait une attelle (on la récupère).
static func unsplint(body: Dictionary, part: String) -> Dictionary:
	var fait := false
	for w: Dictionary in on(body, part):
		if w["attelle"]:
			w["attelle"] = false
			fait = true
	return {"ok": fait, "msg": "L'attelle est défaite." if fait else "Il n'y a pas d'attelle là.", "rend": ["attelle"] if fait else []}


## Avaler un comprimé : antidouleur (la douleur s'étouffe quelques heures) ou antibiotique
## (voir Body.antibiotics, que l'hôte appelle pour celui-là).
static func swallow(body: Dictionary, quoi: String) -> Dictionary:
	if quoi == "antidouleur":
		body["antidouleur"] = minf(float(body.get("antidouleur", 0.0)) + ANTIDOULEUR_HEURES * HOUR, 2.0 * ANTIDOULEUR_HEURES * HOUR)
		return {"ok": true, "msg": "Dans un moment, ça fera moins mal.", "rend": []}
	if quoi == "antibio":
		return {"ok": true, "msg": "", "rend": [], "antibio": true}
	return {"ok": false, "msg": "Ça ne s'avale pas.", "rend": []}


# --- Ce qu'on en voit ---

static func _name_of(w: Dictionary) -> String:
	var grav := float(w["grav"])
	var part: String = w["part"]
	match w["genre"]:
		"laceration":
			if w["recousu"]:
				return "plaie recousue"
			return "plaie profonde" if grav >= PROFONDE else "plaie ouverte"
		"verre":
			if w["eclat"]:
				return "entaille, un éclat de verre dedans"
			if w["recousu"]:
				return "entaille recousue"
			return "entaille profonde" if grav >= PROFONDE else "entaille"
		"coupure":
			if w["recousu"]:
				return "coupure recousue"
			return "coupure profonde" if grav >= PROFONDE else "coupure"
		"morsure":
			return "morsure profonde" if grav >= 0.7 else "morsure"
		"griffure":
			return "griffure profonde" if grav >= 0.6 else "griffure"
		"brulure":
			if grav >= 0.65:
				return "brûlure grave, la peau cloque"
			return "brûlure" if grav >= 0.3 else "brûlure légère"
		"contusion":
			return "gros hématome" if grav >= 0.6 else "bleu"
		"entorse":
			if part in ["pied_g", "pied_d", "jambe_g", "jambe_d"]:
				return "cheville foulée"
			if part in ["main_g", "main_d", "bras_g", "bras_d"]:
				return "poignet foulé"
			return "muscle froissé"
		"fracture":
			return "côte cassée" if part == "torse" else "os cassé"
	return str(GENRES[w["genre"]]["nom"])


## Une blessure dite en mots : « morsure profonde, saigne, pansement sale ».
## Avec "precis" (savoir médical), l'infection est nommée.
static func words(w: Dictionary, precis := false) -> String:
	var mots: Array[String] = [_name_of(w)]
	var sang := float(w["sang"])
	if w.has("garrot"):
		mots.append("un garrot serre le membre" if float(w["garrot"]) < GARROT_HEURES * HOUR else "le garrot serre depuis trop longtemps, le membre est froid")
	elif w.get("jet", false):
		mots.append("le sang jaillit par saccades")
	elif w["pans"] == "":
		if sang > 3.0:
			mots.append("saigne beaucoup")
		elif sang > 0.0:
			mots.append("saigne")
	elif sang > 1.5:
		mots.append("le sang traverse")
	var inf := float(w["inf"])
	if inf >= 70.0:
		mots.append("des traînées rouges remontent le long du membre" if not precis else "infectée : le sang s'empoisonne")
	elif inf >= 30.0:
		mots.append("gonflée, elle suppure" if not precis else "infectée, elle suppure")
	elif inf >= 0.0:
		mots.append("rouge et chaude" if not precis else "rouge et chaude : elle s'infecte")
	elif is_open(w) and w["pans"] == "":
		if float(w["soin"]) >= 0.6:
			mots.append("presque refermée")
		elif float(w["sale"]) >= 0.4:
			mots.append("souillée")
		elif float(w["sale"]) < 0.15:
			mots.append("propre")
	if not is_open(w) and float(w["soin"]) >= 0.6:
		mots.append("ça se remet")
	if w["attelle"]:
		mots.append("attelle posée")
	elif w["genre"] == "fracture" and not w["part"] in ["tete", "cou", "torse"]:
		mots.append("le membre ballotte")
	if is_deep(w) and float(w.get("ferme", 0.0)) >= 1.0:
		mots.append("elle tient, sans points")
	if w["pans"] == "plantain":
		mots.append("feuilles flétries, à changer" if float(w["pans_sale"]) >= 1.0 else "feuilles de plantain")
	elif w["pans"] != "":
		if float(w["pans_sale"]) >= 1.0:
			mots.append("pansement sale")
		elif float(w["pans_sale"]) >= 0.5:
			mots.append("pansement taché")
		else:
			mots.append("pansement propre")
	return ", ".join(mots)


## L'état d'une partie du corps en mots ("" si elle n'a rien).
static func describe_part(body: Dictionary, part: String, precis := false) -> String:
	var mots: Array[String] = []
	for w: Dictionary in on(body, part):
		mots.append(words(w, precis))
	return " ; ".join(mots)


## Ce qui se voit d'une partie du corps, pour la dessiner :
## "" (rien), "plaie", "sang", "pansement", "pansement_sale", "infecte", "os", "attelle", "bleu".
static func look(body: Dictionary, part: String) -> String:
	var rang := ["", "bleu", "plaie", "os", "attelle", "pansement", "pansement_sale", "sang", "infecte"]
	var pire := 0
	for w: Dictionary in on(body, part):
		var vu := "bleu"
		if float(w["inf"]) >= 0.0:
			vu = "infecte"
		elif float(w["sang"]) > 0.0 and w["pans"] == "":
			vu = "sang"
		elif w["pans"] != "":
			vu = "pansement_sale" if float(w["pans_sale"]) >= 1.0 else "pansement"
		elif w["attelle"]:
			vu = "attelle"
		elif w["genre"] == "fracture":
			vu = "os"
		elif is_open(w):
			vu = "plaie"
		pire = maxi(pire, rang.find(vu))
	return rang[pire]


## Quelques phrases pour l'écran de jeu : ce qui gêne, ce qui presse. Le détail est dans le
## panneau de santé.
static func summary(body: Dictionary) -> Array[String]:
	var out: Array[String] = []
	if (body.get("plaies", []) as Array).is_empty():
		return out
	var h := handicap(body)
	var douleur: float = h["douleur"]
	if douleur >= 0.65:
		out.append("La douleur te coupe le souffle.")
	elif douleur >= 0.3:
		out.append("La douleur te lance.")
	if float(h["jambes"]) >= 0.55:
		out.append("Tu peux à peine poser le pied.")
	elif float(h["jambes"]) >= 0.15:
		out.append("Tu boites.")
	for cote: Array in [["bras_d", "droit"], ["bras_g", "gauche"]]:
		if float(h[cote[0]]) >= 0.5:
			out.append("Ton bras %s ne t'obéit plus guère." % cote[1])
		elif float(h[cote[0]]) >= 0.2:
			out.append("Ton bras %s te gêne." % cote[1])
	if float(h["tete"]) >= 0.25:
		out.append("Ta tête cogne, ta vue se dédouble.")
	if float(h["torse"]) >= 0.4:
		out.append("Respirer à fond te fait mal.")
	var inf := -1.0
	var sale := false
	var eclat := false
	for w: Dictionary in body["plaies"]:
		inf = maxf(inf, float(w["inf"]))
		sale = sale or (w["pans"] != "" and float(w["pans_sale"]) >= 1.0)
		eclat = eclat or bool(w["eclat"])
	if inf >= 70.0:
		out.append("Ta plaie empoisonne ton sang.")
	elif inf >= 30.0:
		out.append("Une plaie suppure.")
	elif inf >= 0.0:
		out.append("Une plaie est rouge et chaude.")
	if sale:
		out.append("Un pansement est à changer.")
	if eclat:
		out.append("Quelque chose est resté dans la plaie.")
	return out


## Complète une blessure venue d'une ancienne sauvegarde (ou écarte ce qui n'en est pas une).
static func repair(body: Dictionary) -> void:
	var garde := []
	for w: Variant in body.get("plaies", []):
		if typeof(w) != TYPE_DICTIONARY or not PARTIES.has(w.get("part", "")) or not GENRES.has(w.get("genre", "")):
			continue
		var modele := {"id": 0, "grav": 0.5, "sang": 0.0, "soin": 0.0, "sale": 0.0, "inf": -1.0, "pans": "",
			"pans_sale": 0.0, "pans_tenue": 1.0, "recousu": false, "attelle": false, "eclat": false, "age": 0.0}
		for cle: String in modele:
			if not w.has(cle):
				w[cle] = modele[cle]
		garde.append(w)
	body["plaies"] = garde
