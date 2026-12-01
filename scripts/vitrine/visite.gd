extends Node
## La visite guidée : la caméra parcourt seule les meilleurs points de vue, à hauteur d'œil,
## avec un champ serré et des mouvements lents. Elle boucle. Tout avance avec le temps simulé,
## jamais avec l'horloge : l'enregistrement image par image donne le même film qu'en direct.

signal lumiere_demandee(nom: String)
signal action(nom: String)      # jalons de la scène des personnages
signal boucle

## Chaque plan : durée, lumière, caméra de départ et d'arrivée [position, point regardé], champ.
## "fondu" : le plan s'ouvre depuis le noir (toujours le cas quand la lumière change).
const PLANS := [
	{"nom": "ouverture", "duree": 13.0, "lumiere": "crepuscule", "fondu": 2.5,
		"de": [Vector3(25.5, 1.62, 4.9), Vector3(-1.0, 2.3, -8.0)], "a": [Vector3(20.5, 1.62, 4.1), Vector3(-2.5, 2.1, -8.5)], "champ": [46.0, 44.0]},
	{"nom": "facade", "duree": 9.0, "lumiere": "crepuscule",
		"de": [Vector3(8.2, 1.5, -4.6), Vector3(3.8, 1.75, -9.6)], "a": [Vector3(5.4, 1.5, -5.0), Vector3(2.6, 1.65, -9.6)], "champ": [42.0, 42.0]},
	{"nom": "interieur", "duree": 9.0, "lumiere": "crepuscule",
		"de": [Vector3(2.2, 1.95, -10.9), Vector3(4.5, 1.2, -13.5)], "a": [Vector3(2.9, 1.8, -11.6), Vector3(4.45, 1.18, -13.5)], "champ": [48.0, 44.0]},
	{"nom": "sortie", "duree": 9.0, "lumiere": "crepuscule", "action": "sortie",
		"de": [Vector3(3.9, 1.95, -9.3), Vector3(0.6, 1.1, -3.0)], "a": [Vector3(4.2, 1.85, -8.7), Vector3(-0.6, 1.1, -1.0)], "champ": [46.0, 42.0]},
	{"nom": "rencontre", "duree": 12.0, "lumiere": "crepuscule", "action": "rencontre",
		"de": [Vector3(8.6, 1.4, -5.6), Vector3(1.9, 1.1, -3.2)], "a": [Vector3(7.6, 1.3, -5.2), Vector3(1.9, 0.9, -3.9)], "champ": [40.0, 37.0]},
	{"nom": "jour", "duree": 10.0, "lumiere": "jour", "fondu": 1.2, "action": "apres",
		"de": [Vector3(-14.0, 1.6, 6.5), Vector3(4.0, 2.0, -10.0)], "a": [Vector3(-10.5, 1.6, 5.2), Vector3(4.5, 1.9, -10.0)], "champ": [50.0, 48.0]},
	{"nom": "nuit", "duree": 13.0, "lumiere": "nuit", "fondu": 1.2, "lampe": true,
		"de": [Vector3(9.0, 1.62, 3.6), Vector3(3.5, 1.5, -6.0)], "a": [Vector3(3.2, 1.62, -4.6), Vector3(2.2, 1.45, -9.5)], "champ": [58.0, 56.0]},
]

var camera: Camera3D
var lampe: SpotLight3D
var voile: ColorRect       # fondu au noir
var actif := true
var temps := 0.0

var _plan := -1
var _debut := 0.0
var _noir := 1.0


func duree_totale() -> float:
	var t := 0.0
	for p: Dictionary in PLANS:
		t += p["duree"]
	return t


func debut_plan(nom: String) -> float:
	var t := 0.0
	for p: Dictionary in PLANS:
		if p["nom"] == nom:
			return t
		t += p["duree"]
	return 0.0


func recommencer(a: float = 0.0) -> void:
	temps = a
	_plan = -1


func _process(delta: float) -> void:
	if not actif:
		return
	temps += delta
	if temps >= duree_totale():
		temps = 0.0
		_plan = -1
		boucle.emit()
	var t := 0.0
	for i in PLANS.size():
		var p: Dictionary = PLANS[i]
		if temps < t + p["duree"]:
			if i != _plan:
				_plan = i
				_debut = t
				lumiere_demandee.emit(p["lumiere"])
				lampe.visible = p.get("lampe", false)
				if p.has("action"):
					action.emit(p["action"])
			_cadrer(p, temps - t)
			break
		t += p["duree"]


func _cadrer(p: Dictionary, local: float) -> void:
	var duree: float = p["duree"]
	var k := local / duree
	# Mouvement lent, à vitesse presque constante, qui s'adoucit aux extrémités.
	var e := lerpf(k, smoothstep(0.0, 1.0, k), 0.5)
	var pos: Vector3 = (p["de"][0] as Vector3).lerp(p["a"][0], e)
	var vise: Vector3 = (p["de"][1] as Vector3).lerp(p["a"][1], e)
	camera.global_position = pos
	camera.look_at(vise)
	camera.fov = lerpf(p["champ"][0], p["champ"][1], e)
	# Fondus : ouverture depuis le noir, et sortie vers le noir avant un plan qui s'ouvre en fondu.
	var noir := 0.0
	var ouvre: float = p.get("fondu", 0.0)
	if ouvre > 0.0:
		noir = maxf(noir, 1.0 - smoothstep(0.0, ouvre, local))
	var suivant: Dictionary = PLANS[(_plan + 1) % PLANS.size()]
	var ferme: float = suivant.get("fondu", 0.0)
	if ferme > 0.0:
		noir = maxf(noir, smoothstep(duree - minf(ferme, 1.0), duree - 0.05, local))
	voile.color = Color(0, 0, 0, noir)
