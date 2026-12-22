extends RefCounted
## Les gens, de près : combien de temps ils s'arrêtent quand on leur parle, ce qu'ils font
## quand on les frappe, ce que fait celui qui a tout vu, par où l'on s'enfuit. Règles pures sur
## la fiche d'un habitant (sim/population.gd) ; l'hôte les applique (scripts/rencontres.gd).
##
## Ce que la fiche porte en plus, le temps d'une rencontre (secondes de jeu) :
##   parle, parle_a : il écoute ce joueur ; recule, recule_de : il s'écarte de cette arme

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
	if respond(a, vie_max, arme_a_feu) != "defendre":
		return "fuir"
	var siens := int(a.get("home", -1)) >= 0 and int(a.get("home", -1)) == int(victime.get("home", -2))
	return "aider" if siens or nerve(a) < 15 else "fuir"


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
