extends RefCounted
## Les gens, de près : combien de temps ils s'arrêtent quand on leur parle, ce qu'ils font
## quand on les frappe, ce que fait celui qui a tout vu, par où l'on s'enfuit. Règles pures sur
## la fiche d'un habitant (sim/population.gd) ; l'hôte les applique (scripts/rencontres.gd).
##
## Ce que la fiche porte en plus, le temps d'une rencontre (secondes de jeu) :
##   parle, parle_a : il écoute ce joueur ; recule, recule_de : il s'écarte de cette arme

const Survivors := preload("res://scripts/sim/survivors.gd")

const REEL := 30.0             # secondes de jeu dans une seconde réelle (Clock.SCALE)
const ECOUTE := 7.0            # secondes réelles qu'il accorde à qui lui parle
const ECOUTE_PRESSE := 1.8     # … quand il a la mort aux trousses
const RESTE := 2.5             # … et tant qu'on reste devant lui, à le regarder
const PRES := 3.4              # au-delà, la conversation est finie
const RECULE := 1.3            # secondes réelles pendant lesquelles il s'écarte d'une arme

const MAL_EN_POINT := 0.35     # sous cette part de sa vie, plus personne ne se bat
const COURAGE := {"hostile": 90, "mefiant": 45, "serviable": 25, "desespere": 15, "apeure": 0}
const COURAGE_ARME := 0.35     # face à une arme à feu, il en reste cela
const TEMOIN_VOIT := 15.0      # distance à laquelle on voit frapper quelqu'un
const TEMOIN_CONF := -35.0     # ce qu'on en pense
const TEMOIN_MEURTRE := -80.0  # … quand quelqu'un en est mort
const ENFERME := 14400.0       # secondes de jeu : qui a vu tuer, avant l'annonce, reste chez lui quatre heures
## Aller au secours de quelqu'un n'est pas aimer se battre : sur cent, combien s'y jettent.
const ENTRAIDE := {"serviable": 70, "desespere": 45, "mefiant": 25, "hostile": 12, "apeure": 6}
const SIENS_AIDE := 35         # … et combien de plus quand c'est quelqu'un de chez eux
const SECOURS_VOIT := 12.0     # distance à laquelle on court tirer un mort de sur quelqu'un
const RUMEUR_SEUIL := 35.0     # au-delà, en bien ou en mal, on en parle aux autres
const RUMEUR_PART := 0.6       # ce que la parole d'un autre fait bouger l'opinion qu'on a
const FEMMES := ["Julie", "Nadia", "Inès", "Claire", "Léa", "Sophie", "Anne", "Maud", "Chloé", "Aline", "Marie", "Chloe"]
const AIDE_MAX := 2            # combien de témoins viennent aider, au plus
const COUP_DE_FEU := 45.0      # un tir fait fuir les passants de cette distance
const MEFIE := -40.0           # sous cette confiance, il ne laisse plus approcher ce joueur

const ELAN := 0.62             # secondes entre le poing qui s'arme et le coup : le temps de reculer
const FUITE_BOND := 18.0       # longueur d'une course avant de se retourner
const CAUSE_PRES := 2.3        # deux connaissances qui se croisent d'aussi près s'arrêtent parfois


## Combien de secondes réelles il s'arrête pour qui lui parle ; 0 : il ne s'arrête pas.
static func listens(a: Dictionary) -> float:
	if a.get("mode", "") in ["dead", "flee", "terre"] or a.get("etat", "") == "agresse":
		return 0.0
	return ECOUTE_PRESSE if a.get("etat", "") in ["alerte", "part", "pille"] else ECOUTE


## Un nombre de 0 à 99 propre à cet habitant : le même toute la partie.
static func nerve(a: Dictionary) -> int:
	return absi(hash([int(a.get("id", 0)), 6151])) % 100


static func dares(a: Dictionary, arme_a_feu := false) -> bool:
	var seuil := float(COURAGE.get(a.get("temp", "mefiant"), 30))
	if arme_a_feu:
		seuil *= COURAGE_ARME
	return float(nerve(a)) < seuil


## On vient de le frapper et il vit : "defendre" ou "fuir".
static func respond(a: Dictionary, vie_max: float, arme_a_feu := false) -> String:
	if float(a.get("hp", vie_max)) < vie_max * MAL_EN_POINT or a.get("sante", "") == "malade":
		return "fuir"
	return "defendre" if dares(a, arme_a_feu) else "fuir"


## Il voit frapper quelqu'un : "aider" ou "fuir". On se jette plus volontiers au secours des siens.
static func witness(a: Dictionary, victime: Dictionary, vie_max: float, arme_a_feu := false) -> String:
	if float(a.get("hp", vie_max)) < vie_max * MAL_EN_POINT or a.get("sante", "") == "malade":
		return "fuir"
	return "aider" if helps(a, kin(a, victime), arme_a_feu) else "fuir"


## Un nombre de 0 à 99, propre lui aussi, qui dit s'il se jette au secours des autres.
static func heart(a: Dictionary) -> int:
	return absi(hash([int(a.get("id", 0)), 2473])) % 100


static func helps(a: Dictionary, siens: bool, arme_a_feu := false) -> bool:
	var seuil := float(ENTRAIDE.get(a.get("temp", "mefiant"), 20)) + (SIENS_AIDE if siens else 0)
	if arme_a_feu:
		seuil *= COURAGE_ARME
	return float(heart(a)) < seuil


# --- Ceux d'un même toit ---

## Le logis : une maison, ou un seul appartement d'un immeuble.
static func household(a: Dictionary) -> int:
	return int(a.get("logis", int(a.get("home", -1)) * 8))


static func kin(a: Dictionary, b: Dictionary) -> bool:
	return int(a.get("home", -1)) >= 0 and int(a.get("home", -1)) == int(b.get("home", -2)) and household(a) == household(b)


static func woman(a: Dictionary) -> bool:
	return FEMMES.has(str(a.get("nom", "")).trim_prefix("Test ").get_slice(" ", 0))


static func age(a: Dictionary) -> int:
	return 19 + absi(hash([int(a.get("id", 0)), 907])) % 60


## Ce que "mort" est pour "a" : « mon mari », « ma fille »… ou "" (on dira son prénom).
static func tie(a: Dictionary, mort: Dictionary) -> String:
	if not a.has("rang") or not mort.has("rang") or a.get("venu", false) or mort.get("venu", false):
		return ""
	var elle := woman(mort)
	var ecart := age(mort) - age(a)
	if absi(ecart) >= 20:
		if ecart > 0:
			return "ma mère" if elle else "mon père"
		return "ma fille" if elle else "mon fils"
	if int(a["rang"]) < 2 and int(mort["rang"]) < 2 and woman(a) != elle:
		return "ma femme" if elle else "mon mari"
	return "ma sœur" if elle else "mon frère"


## Ce qu'il retient de cette mort, pour en parler plus tard.
static func grief(a: Dictionary, mort: Dictionary, chez: bool) -> Dictionary:
	return {"id": int(mort.get("id", -1)), "prenom": str(mort.get("nom", "")).trim_prefix("Test ").get_slice(" ", 0), "elle": woman(mort),
		"lien": tie(a, mort), "cause": mort.get("cause_mort", ""), "chez": chez}


## La phrase accordée à celui qu'il a perdu : {lui}, {Lui}, {il}, {Il}, {e}, {prenom}.
static func mourn(texte: String, d: Dictionary) -> String:
	var lui: String = d.get("lien", "")
	if lui == "":
		lui = d.get("prenom", "")
	if lui == "":
		lui = "mon frère"
	var elle: bool = d.get("elle", false)
	return texte.format({"lui": lui, "Lui": lui.left(1).to_upper() + lui.substr(1), "il": "elle" if elle else "il", "Il": "Elle" if elle else "Il",
		"e": "e" if elle else "", "prenom": d.get("prenom", lui)})


# --- Ce qui se dit ---

## "a" parle à "b" : ce qu'il pense d'un joueur, en bien ou en mal, se partage. Personne ne sait
## rien d'un acte sans l'avoir vu, ou sans qu'on le lui ait dit.
static func gossip(a: Dictionary, b: Dictionary) -> void:
	for pseudo: String in (a.get("conf", {}) as Dictionary).keys():
		var sien := float(a["conf"][pseudo])
		if absf(sien) < RUMEUR_SEUIL:
			continue
		var autre := Survivors.trust(b, pseudo)
		if (sien < 0.0 and sien < autre - 1.0) or (sien > 0.0 and sien > autre + 1.0 and autre > -20.0):
			Survivors.shift(b, pseudo, (sien - autre) * RUMEUR_PART)
			if sien < 0.0:
				var dits: Dictionary = b.get("on_dit", {})
				if not dits.has(pseudo):
					dits[pseudo] = true
				b["on_dit"] = dits


## Avant l'annonce : la catégorie de ce qu'il répond (Survivors.PHRASES), selon ce qu'il sait de vous.
static func everyday(a: Dictionary, pseudo: String, heure: float, pluie: bool) -> String:
	var conf := float((a.get("conf", {}) as Dictionary).get(pseudo, 0.0))
	if conf <= MEFIE:
		return "jour_ennemi"
	if conf <= -12.0:
		return "jour_froid"
	if a.get("sante", "") == "malade":
		return "malade"
	if heure >= 20.0 or heure < 6.0:
		return "jour_soir"
	return "jour_pluie" if pluie else "jour"


# --- Le premier mort ---

## Combien de secondes il reste planté là, la première fois qu'il en voit un debout.
static func stunned(a: Dictionary) -> float:
	var n := nerve(a)
	return 8.0 if n >= 92 else 1.0 + 3.0 * float(n) / 92.0


## Quelques-uns, au lieu de reculer, vont voir : ils croient à un blessé.
static func walks_up(a: Dictionary) -> bool:
	return a.get("temp", "") in ["serviable", "mefiant"] and heart(a) < 18


## Où courir : chez lui s'il peut y être avant celui qu'il fuit, sinon droit devant.
static func flee_to(pos: Vector3, de: Vector3, seuil := Vector3.INF, chez := Vector3.INF) -> Vector3:
	if seuil != Vector3.INF and _plat(pos, seuil) + 1.2 < _plat(de, seuil):
		return chez
	var loin := Vector3(pos.x - de.x, 0.0, pos.z - de.z)
	if loin.length() < 0.1:
		loin = Vector3(1, 0, 0)
	return pos + loin.normalized() * FUITE_BOND


static func _plat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()
