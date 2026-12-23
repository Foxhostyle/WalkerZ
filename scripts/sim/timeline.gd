extends RefCounted
## Le déroulé de la partie : vie normale, annonce de l'épidémie, bombardement, puis survie.
## L'hôte appelle step() ; ce fichier ne fait que dire quoi déclencher et quand.

const Clock := preload("res://scripts/sim/clock.gd")

const PHASES := ["normal", "annonce", "bombardement", "survie", "remede"]
const NOMS := {
	"normal": "Vie normale", "annonce": "Premier jour de l'épidémie",
	"bombardement": "Bombardement", "survie": "Survie", "remede": "Le remède est répandu",
}

const NORMAL_HOURS := 11.0     # vie normale : de 07 h à 18 h le premier jour
const PANIC_HOURS := 18.0      # de l'annonce au bombardement : jusqu'au lendemain midi
const BOMBING_HOURS := 1.5

## Bulletins de radio : [heures avant (-) ou après (+) l'annonce, texte].
const BULLETINS := [
	[-9.0, "Radio : « L'agence régionale de santé signale une hausse des cas de fièvre. En cas de symptômes, appelez votre médecin et restez chez vous. »"],
	[-5.0, "Radio : « Des analyses du réseau d'eau sont en cours par mesure de précaution. L'eau reste potable. »"],
	[-2.0, "Radio : « Plusieurs soignants ont été agressés aux urgences de Sarcy. Les visites y sont suspendues jusqu'à nouvel ordre. »"],
	[-0.5, "Radio : « Le préfet s'exprimera d'ici quelques minutes. »"],
	[0.0, "ALERTE : « Préfecture. Risque sanitaire majeur. Rentrez et restez chez vous. Ne buvez plus l'eau du robinet. N'approchez aucune personne fiévreuse ou agressive, même un proche. »"],
	[1.0, "Radio : « Toute personne mordue doit être isolée sans délai. N'appelez pas les secours : ils ne se déplacent plus. »"],
	[3.0, "Radio : « Des points d'eau et des postes de tri sont ouverts à l'entrée des villes. Présentez-vous seul, les mains visibles. »"],
	[6.0, "Radio : « Les routes sont saturées. Le confinement est prolongé pour la nuit. Fermez les volets, coupez la lumière. »"],
	[10.0, "Radio : « Les postes de tri sont fermés. Le personnel est évacué. Ne vous y rendez pas. »"],
	[12.0, "ALERTE : « Ordre d'évacuation. Quittez les villes et les habitations avant midi. Gagnez les bois, loin de la route. Ceci n'est pas un exercice. »"],
	[14.0, "Radio : « L'ordre d'évacuation est maintenu. L'aviation traitera les zones habitées à partir de midi. N'attendez pas d'être secouru. »"],
	[17.5, "Radio : « Dernier message. Éloignez-vous des bâtiments. Couchez-vous à terre. Bonne chance. »"],
	# Après les bombes, plus de radio officielle : seulement une voix, de loin en loin, pour qui a un poste à piles.
	[23.0, "Radio, une voix lasse sur une fréquence vide : « Ici le docteur Aubrac. Ce n'est pas dans l'air, c'est dans l'eau. Si quelqu'un m'entend : j'ai laissé une copie de mon carnet à l'hôpital de Sarcy. Tout y est. »"],
	[38.0, "Radio, la même voix : « …le carnet, à l'hôpital de Sarcy. Il faut tout réunir à la station des eaux. Je ne tiendrai plus longtemps. »"],
	[62.0, "Radio, presque inaudible : « …Sarcy… le carnet… la station des eaux… »"],
]

## Le robinet : la part de risque d'une gorgée monte dans la journée, elle ne saute pas à l'annonce.
const EAU_AVANT := 0.04
const EAU_APRES := 0.2
const EAU_MONTE := [-5.0, 5.0] # heures, par rapport à l'annonce

const RUEE := [0.7, 1.6, 3.0, 5.0]   # heures après l'annonce où les rayons se vident encore d'un coup
const VACILLE := 0.4           # heures après la première bombe : la lumière vacille
const COUPURE := 1.0           # … puis plus de courant ; l'eau, sans pompe, ne fait plus que cracher
const RESEAU_MEURT := 9.0      # heures après l'annonce : les antennes ne répondent plus
const BATTERIE := 30.0         # heures que tient un téléphone sans être branché


## Le risque d'une gorgée du robinet à cet instant.
static func tap_risk(t: float, normal_hours: float, phase := "") -> float:
	if phase == "remede":
		return 0.0
	var h := (t - float(times(normal_hours)["annonce"])) / Clock.HOUR
	return lerpf(EAU_AVANT, EAU_APRES, clampf(inverse_lerp(EAU_MONTE[0], EAU_MONTE[1], h), 0.0, 1.0))


## Combien de fois la foule est passée dans les commerces entre ces deux instants.
static func rushes_between(avant: float, apres: float, normal_hours: float) -> int:
	var annonce: float = times(normal_hours)["annonce"]
	return RUEE.filter(func(h: float) -> bool: return annonce + h * Clock.HOUR > avant and annonce + h * Clock.HOUR <= apres).size()


## Ce que donne le courant pendant les bombes : "", "vacille" ou "coupe".
static func grid_state(t: float, normal_hours: float) -> String:
	var h := (t - float(times(normal_hours)["bombardement"])) / Clock.HOUR
	return "" if h < VACILLE else ("vacille" if h < COUPURE else "coupe")


static func phone_dead(etat: Dictionary, t: float) -> bool:
	return t - float(etat.get("charge_t", Clock.START)) > BATTERIE * Clock.HOUR


## Ce qu'affiche un téléphone encore chargé.
static func phone_text(t: float, normal_hours: float) -> Array:
	var h := (t - float(times(normal_hours)["annonce"])) / Clock.HOUR
	if h >= RESEAU_MEURT:
		return ["« Aucun service. »", "Pas de réseau. Tu relis les derniers messages.", "Rien. L'écran éclaire tes doigts, c'est tout."]
	if h >= 2.0:
		return ["Tu appelles. Ça sonne occupé, partout.", "Un message arrivé il y a une heure : « On part chez ta tante. Réponds. »", "« Tous nos correspondants sont en ligne. »"]
	if h >= 0.0:
		return ["Tout le monde appelle en même temps. Rien ne passe.", "Quarante messages d'un coup. Les gens filment. On ne comprend rien à ce qu'on voit."]
	if h >= -3.0:
		return ["Une vidéo tourne : un couloir d'hôpital, des cris. Puis elle est supprimée.", "« Tu as entendu, pour Sarcy ? Rappelle-moi. »"]
	return ["Un message : « Tu passes dimanche ? »", "Rien de neuf.", "Météo : couvert. Risque de grippe : élevé."]


## Instants clés (secondes de jeu) pour une vie normale de "normal_hours" heures.
static func times(normal_hours: float) -> Dictionary:
	var annonce := Clock.START + normal_hours * Clock.HOUR
	var bombes := annonce + PANIC_HOURS * Clock.HOUR
	return {"annonce": annonce, "bombardement": bombes, "survie": bombes + BOMBING_HOURS * Clock.HOUR}


## Phase à cet instant ("remede" ne vient jamais du temps : il faut le fabriquer).
static func phase_at(t: float, normal_hours: float) -> String:
	var k := times(normal_hours)
	if t < float(k["annonce"]):
		return "normal"
	if t < float(k["bombardement"]):
		return "annonce"
	if t < float(k["survie"]):
		return "bombardement"
	return "survie"


## Bulletins dont l'heure tombe dans ]avant, apres].
static func bulletins_between(avant: float, apres: float, normal_hours: float) -> Array:
	var out := []
	var annonce: float = times(normal_hours)["annonce"]
	for b: Array in BULLETINS:
		var quand: float = annonce + float(b[0]) * Clock.HOUR
		if quand > avant and quand <= apres:
			out.append(b[1])
	return out


# --- Après ---

## Ce qui arrive encore, des jours après, à heures dites : [heures après l'annonce, quoi].
const APRES := [[74.0, "helico"], [88.0, "colis"], [104.0, "horde"], [122.0, "froid"], [150.0, "helico"], [152.0, "colis"]]
const APRES_BOUCLE := [[176.0, 96.0, "horde"], [200.0, 120.0, "colis"], [230.0, 144.0, "froid"]]    # puis [première fois, tous les…, quoi]
const FROID_HEURES := 40.0
const FROID_DEGRES := 6.0

## Ce qui arrive dans ]avant, apres].
static func events_between(avant: float, apres: float, normal_hours: float) -> Array:
	var annonce: float = times(normal_hours)["annonce"]
	var a := (avant - annonce) / Clock.HOUR
	var b := (apres - annonce) / Clock.HOUR
	var out := []
	for e: Array in APRES:
		if float(e[0]) > a and float(e[0]) <= b:
			out.append(e[1])
	for e: Array in APRES_BOUCLE:
		if b >= float(e[0]) and floorf((b - float(e[0])) / float(e[1])) > floorf((a - float(e[0])) / float(e[1])):
			out.append(e[2])
	return out


## Degrés à retirer à l'air : une vague de froid descend sur la vallée.
static func cold(t: float, normal_hours: float) -> float:
	var h := (t - float(times(normal_hours)["annonce"])) / Clock.HOUR
	var depuis := INF
	for e: Array in APRES:
		if e[1] == "froid" and h >= float(e[0]):
			depuis = minf(depuis, h - float(e[0]))
	for e: Array in APRES_BOUCLE:
		if e[2] == "froid" and h >= float(e[0]):
			depuis = minf(depuis, fposmod(h - float(e[0]), float(e[1])))
	return FROID_DEGRES if depuis < FROID_HEURES else 0.0


## La fin, en quelques phrases. "faits" : jours (depuis l'annonce), vivants (habitants), tombes
## (joueurs morts en route), noms (ceux qui sont là).
static func epilogue(faits: Dictionary) -> String:
	var lignes := ["Le remède coule dans le réseau.\nPlus personne ne se relèvera."]
	var jours := int(faits.get("jours", 0))
	lignes.append("Cela aura pris moins de trois jours." if jours < 3 else ("Cela aura pris une semaine à peine." if jours <= 7 else ("Cela aura pris des semaines." if jours < 45 else "On avait cessé de compter les jours.")))
	var vivants := int(faits.get("vivants", 0))
	lignes.append("Il ne reste personne d'autre pour boire cette eau." if vivants == 0 else ("Derrière quelques volets, une poignée de gens ouvrira un robinet, sans oser y croire." if vivants < 12 else "Un à un, derrière les volets, les gens de la vallée rouvriront leurs robinets."))
	var tombes := int(faits.get("tombes", 0))
	if tombes == 1:
		lignes.append("L'un des vôtres n'aura pas vu ce jour.")
	elif tombes > 1:
		lignes.append("Plusieurs des vôtres n'auront pas vu ce jour.")
	var noms: Array = faits.get("noms", [])
	if noms.size() == 1:
		lignes.append("%s est là, au bord de la cuve, et il n'y a personne à qui le dire." % noms[0])
	elif noms.size() > 1:
		lignes.append("%s et %s sont là pour le raconter." % [", ".join(noms.slice(0, noms.size() - 1)), noms[-1]])
	lignes.append("Les morts marchent encore dehors. Eux, il faudra les coucher un par un.")
	return "\n\n".join(lignes)
