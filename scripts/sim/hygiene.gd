extends RefCounted
## La propreté : la crasse des jours, le sang des morts et le sien, sur la peau et sur le linge.
## Ici seulement les règles ; l'hôte les applique (server.gd, autonomie.gd).
##
## Sur le corps (clés facultatives, absentes d'une ancienne sauvegarde : on est propre) :
##   crasse   : sueur et poussière, de 0 à 1 ; monte avec les jours, plus vite à l'effort
##   souille  : sang sur la peau, de 0 à 1 ; chaque coup porté de près, chaque plaie qui saigne
##   linge    : ce que l'hôte a relevé sur les vêtements portés (voir clothes), pour le dire en mots
## Sur un vêtement porté : etat["souille"], de 0 à 1.
##
## Être sale ne tue pas : une plaie ouverte s'infecte plus souvent (infection_factor), et l'on
## se supporte moins bien (gloom_level). L'eau seule rince ; le savon lave ; l'eau qui coule
## (robinet, pompe, rivière) emporte aussi ce qui est sur le linge, et laisse trempé.

const Items := preload("res://scripts/items.gd")

const HOUR := 3600.0
const CRASSE_PAR_HEURE := 1.0 / 72.0   # trois jours sans se laver, et l'on est franchement sale
const CRASSE_EFFORT := 2.0             # à pleine course, la sueur va trois fois plus vite
const SANG_COUP := 0.05                # un coup qui porte sur un mort, à bout de bras
const SANG_TUE := 0.12                 # celui qui l'abat
const SANG_FOUILLE := 0.04             # retourner un cadavre pour lui faire les poches
const SANG_PLAIE := 0.02               # par point de vie perdu à saigner
const LINGE := 0.8                     # part de ce qui éclabousse qui va sur les vêtements
const SEUIL_SALE := Items.TACHE        # à partir de là, on le sent et on le dit
const SEUIL_SOUILLE := Items.RAIDE     # … et là, on ne pense plus qu'à ça
const INFECTION_MAX := 2.5             # couvert de sang et de crasse : une plaie s'infecte d'autant plus souvent
const PART_CRASSE := 0.6               # la crasse seule ne pèse jamais autant que le sang : on reste « sale », pas « souillé »
const RINCE := 0.45                    # ce qu'il reste après l'eau seule
const TREMPE := 0.5                    # se laver tout habillé à l'eau qui coule : on en sort mouillé


static func _is_clothing(it: Dictionary) -> bool:
	return it.get("slot", "") == "porte" and Items.is_clothing(it["type"])


## Ce qu'il y a sur les vêtements qu'on porte, de 0 à 1 : la moyenne ; rien sans vêtement.
static func clothes(inv: Array) -> float:
	var total := 0.0
	var n := 0
	for it: Dictionary in inv:
		if _is_clothing(it):
			total += float(it.get("etat", {}).get("souille", 0.0))
			n += 1
	return total / float(n) if n > 0 else 0.0


## La saleté qui compte, de 0 à 1 : la peau (crasse et sang s'ajoutent), ou le linge s'il est
## pire ; un linge souillé sur une peau propre compte un peu moins.
static func filth(body: Dictionary) -> float:
	var peau := clampf(float(body.get("crasse", 0.0)) * PART_CRASSE + float(body.get("souille", 0.0)), 0.0, 1.0)
	return maxf(peau, float(body.get("linge", 0.0)) * 0.8)


## Du sang gicle : sur la peau, et sur ce qu'on porte.
static func stain(body: Dictionary, inv: Array, quantite: float) -> void:
	body["souille"] = clampf(float(body.get("souille", 0.0)) + quantite, 0.0, 1.0)
	for it: Dictionary in inv:
		if _is_clothing(it):
			if not it.has("etat"):
				it["etat"] = {}    # un vêtement venu d'une vieille sauvegarde, sans état
			var etat: Dictionary = it["etat"]
			etat["souille"] = clampf(float(etat.get("souille", 0.0)) + quantite * LINGE, 0.0, 1.0)
	body["linge"] = clothes(inv)


## Le temps passe : on transpire (plus à l'effort, "effort" de 0 à 1), et le sang qu'on perd
## ("saigne" : points de vie par heure) tache la peau et le linge.
static func tick(body: Dictionary, inv: Array, dt: float, effort := 0.0, saigne := 0.0) -> void:
	var h := dt / HOUR
	body["crasse"] = clampf(float(body.get("crasse", 0.0)) + CRASSE_PAR_HEURE * (1.0 + CRASSE_EFFORT * clampf(effort, 0.0, 1.0)) * h, 0.0, 1.0)
	if saigne > 0.0:
		stain(body, inv, saigne * SANG_PLAIE * h)
	else:
		body["linge"] = clothes(inv)


## Par combien la saleté multiplie le risque qu'une plaie ouverte s'infecte : rien tant qu'on
## est à peu près propre, puis de plus en plus.
static func infection_factor(body: Dictionary) -> float:
	var s := filth(body)
	if s <= SEUIL_SALE * 0.5:
		return 1.0
	return lerpf(1.0, INFECTION_MAX, clampf((s - SEUIL_SALE * 0.5) / (1.0 - SEUIL_SALE * 0.5), 0.0, 1.0))


## Ce que la saleté pèse sur le moral : 0 (rien), 1 (sale), 2 (couvert de sang).
static func gloom_level(body: Dictionary) -> int:
	var s := filth(body)
	if s >= SEUIL_SOUILLE:
		return 2
	return 1 if s >= SEUIL_SALE else 0


## Se laver. "savon" : avec du savon ; "courante" : à l'eau qui coule (robinet, pompe, rivière),
## et non avec le fond d'une bouteille. Renvoie {etait (0 à 2 : comme gloom_level, avant),
## propre (vrai s'il ne reste rien à redire), linge (vrai si les vêtements y sont passés)}.
static func wash(body: Dictionary, inv: Array, t: float, savon: bool, courante: bool) -> Dictionary:
	var etait := gloom_level(body)
	var reste := 0.0 if savon else RINCE
	body["crasse"] = float(body.get("crasse", 0.0)) * reste
	body["souille"] = float(body.get("souille", 0.0)) * reste
	var linge := false
	if courante:
		for it: Dictionary in inv:
			if _is_clothing(it) and float((it.get("etat", {}) as Dictionary).get("souille", 0.0)) > 0.0:
				it["etat"]["souille"] = float(it["etat"]["souille"]) * reste
				if float(it["etat"]["souille"]) < 0.02:
					it["etat"].erase("souille")
				linge = true
		if linge and body.has("mouille"):
			body["mouille"] = maxf(float(body["mouille"]), TREMPE)
	body["linge"] = clothes(inv)
	if savon:
		body["lave"] = t
	return {"etait": etait, "propre": gloom_level(body) == 0 and filth(body) < SEUIL_SALE * 0.5, "linge": linge}


## Ce qu'on se dit après s'être lavé (voir wash), en mots.
static func wash_words(r: Dictionary, savon: bool) -> String:
	if savon:
		if int(r["etait"]) >= 1:
			return "Tu te laves. L'eau part rouge, puis claire. Ça fait du bien." if int(r["etait"]) >= 2 else "Tu te laves. Ça fait du bien."
		return "Tu te laves. Tu n'en avais pas grand besoin."
	if r["propre"]:
		return "Tu te rinces. Ça suffit pour cette fois."
	return "Tu te rinces. L'eau seule ne vient pas à bout de tout : il faudrait du savon."


## L'état de propreté dit en mots, sans chiffre. Rien quand on est à peu près propre.
static func words(body: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var sang := float(body.get("souille", 0.0))
	var crasse := float(body.get("crasse", 0.0))
	if sang >= SEUIL_SOUILLE:
		out.append("Tu es couvert de sang.")
	elif sang >= SEUIL_SALE:
		out.append("Tu as du sang sur les mains et les bras.")
	elif crasse >= 0.9:
		out.append("Tu es crasseux : tu te sens toi-même.")
	elif crasse >= SEUIL_SALE / PART_CRASSE:
		out.append("Tu aurais besoin de te laver.")
	var linge := float(body.get("linge", 0.0))
	if linge >= SEUIL_SOUILLE:
		out.append("Tes vêtements sont raides de sang séché.")
	elif linge >= SEUIL_SALE:
		out.append("Tes vêtements sont tachés de sang.")
	return out


## Ce qu'on voit sur un vêtement ("" s'il est propre) : pour son nom dans l'inventaire.
static func cloth_word(etat: Dictionary) -> String:
	var s := float(etat.get("souille", 0.0))
	if s >= SEUIL_SOUILLE:
		return "raide de sang"
	if s >= SEUIL_SALE:
		return "taché de sang"
	return ""
