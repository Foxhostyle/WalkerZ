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
	[-9.0, "Radio : « Les urgences de la région signalent une forte hausse des cas de fièvre. »"],
	[-5.0, "Radio : « Des analyses du réseau d'eau sont en cours. Les autorités appellent au calme. »"],
	[-2.0, "Radio : « Plusieurs patients fiévreux auraient agressé des soignants. L'hôpital n'accepte plus d'entrées. »"],
	[-0.5, "Radio : « Le préfet s'exprimera d'ici quelques minutes. »"],
	[0.0, "ALERTE : « Une maladie contagieuse se répand. Restez chez vous. Ne buvez plus l'eau du robinet. Éloignez-vous de toute personne fiévreuse ou agressive. »"],
	[1.0, "Radio : « Les malades mordent. Toute personne mordue doit être isolée. Les secours ne se déplacent plus. »"],
	[6.0, "Radio : « Les routes sont saturées. Ceux qui le peuvent doivent se barricader pour la nuit. »"],
	[14.0, "Radio : « L'armée annonce le traitement des zones habitées à midi. Éloignez-vous des bâtiments. »"],
	[17.5, "Radio : « Dernier message. Frappes dans quelques minutes. Abritez-vous loin des rues. Bonne chance. »"],
	# Après les bombes, plus de radio officielle : seulement une voix, de loin en loin, pour qui a un poste à piles.
	[23.0, "Radio, une voix lasse sur une fréquence vide : « Ici le docteur Aubrac. Ce n'est pas dans l'air, c'est dans l'eau. Si quelqu'un m'entend : j'ai laissé une copie de mon carnet à l'hôpital de Sarcy. Tout y est. »"],
	[38.0, "Radio, la même voix : « …le carnet, à l'hôpital de Sarcy. Il faut tout réunir à la station des eaux. Je ne tiendrai plus longtemps. »"],
	[62.0, "Radio, presque inaudible : « …Sarcy… le carnet… la station des eaux… »"],
]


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
