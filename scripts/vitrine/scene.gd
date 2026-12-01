extends Node3D
## La courte scène jouée par les personnages pendant la visite : le zombie erre sur la route,
## le survivant sort de la maison, le zombie le repère et le charge, prend deux coups de batte
## et tombe. Tout est minuté avec le temps simulé.

const Personnage := preload("res://scripts/vitrine/personnage.gd")
const Terrain := preload("res://scripts/vitrine/terrain.gd")

const PORTE := Vector3(2.0, 0.0, -8.75)       # devant la marche de la porte
const GARDE := Vector3(2.05, 0.0, -4.7)       # où le survivant s'arrête, dans l'allée
const PASSAGE := Vector3(1.95, 0.0, -1.5)     # devant le portillon, côté route

var zombie: Node3D
var survivant: Node3D

var _attente: Array = []    # [instant, action à faire]
var _temps := 0.0
var _coups := 0
var _charge := false


func _ready() -> void:
	remettre()


func _sol(x: float, z: float) -> float:
	return Terrain.hauteur(x, z)


func _au_sol(p: Vector3) -> Vector3:
	return Vector3(p.x, Terrain.hauteur(p.x, p.z), p.z)


## Remet la scène à son début : le zombie loin sur la route, le survivant encore dans la maison.
func remettre() -> void:
	_attente.clear()
	_temps = 0.0
	_coups = 0
	_charge = false
	if zombie != null:
		zombie.queue_free()
	if survivant != null:
		survivant.queue_free()
	zombie = Personnage.new()
	zombie.type = "zombie"
	zombie.sol = _sol
	add_child(zombie)
	zombie.placer(_au_sol(Vector3(-17.0, 0, Terrain.route_z(-17.0) + 0.4)), -PI / 2.0)
	zombie.aller(_au_sol(Vector3(-3.0, 0, Terrain.route_z(-3.0) - 0.3)), "erre")
	survivant = Personnage.new()
	survivant.type = "survivant"
	survivant.sol = _sol
	add_child(survivant)
	survivant.placer(_au_sol(PORTE), PI)
	survivant.visible = false
	survivant.impact.connect(_coup_porte)


func _apres(delai: float, quoi: Callable) -> void:
	_attente.append([_temps + delai, quoi])


func _process(delta: float) -> void:
	_temps += delta
	var i := 0
	while i < _attente.size():
		if _temps >= _attente[i][0]:
			var quoi: Callable = _attente[i][1]
			_attente.remove_at(i)
			quoi.call()
		else:
			i += 1
	# Le zombie charge : quand il arrive à portée, le survivant frappe.
	if _charge and _coups == 0 and not survivant.en_action():
		var d: float = zombie.position_sol().distance_to(survivant.position_sol())
		if d < 2.25:
			_charge = false
			survivant.jouer("frappe")


func jouer(nom: String) -> void:
	match nom:
		"sortie":
			survivant.visible = true
			survivant.placer(_au_sol(PORTE), PI)
			survivant.aller(_au_sol(GARDE), "marche")
			# Il a vu quelque chose sur la route : il s'arrête et regarde.
			_apres(3.6, func() -> void: survivant.regarder(zombie.position_sol() + Vector3(0, 1.4, 0)))
			_apres(5.0, func() -> void:
				zombie.arreter()
				zombie.regarder(survivant.position_sol() + Vector3(0, 1.5, 0)))
			_apres(6.4, func() -> void: zombie.tourner_vers(survivant.position_sol()))
		"rencontre":
			survivant.tourner_vers(_au_sol(PASSAGE))
			survivant.regarder(zombie.position_sol() + Vector3(0, 1.4, 0))
			zombie.regarder_devant()
			zombie.aller(_au_sol(PASSAGE), "chasse")
			if not zombie.arrive.is_connected(_zombie_au_passage):
				zombie.arrive.connect(_zombie_au_passage, CONNECT_ONE_SHOT)
		"apres":
			survivant.regarder_devant()
			survivant.aller(_au_sol(Vector3(16.0, 0, Terrain.route_z(16.0) + 0.6)), "marche")


func _zombie_au_passage() -> void:
	var s: Vector3 = survivant.position_sol()
	var vers: Vector3 = (zombie.position_sol() - s).normalized()
	zombie.aller(_au_sol(s + vers * 1.08), "chasse")
	_charge = true


## Le coup de batte touche : le zombie encaisse le premier, tombe au second.
func _coup_porte() -> void:
	_coups += 1
	var sens: Vector3 = (zombie.position_sol() - survivant.position_sol())
	sens.y = 0.0
	zombie.direction_coup = sens.normalized()
	zombie.arreter()
	if _coups == 1:
		zombie.jouer("encaisse")
		_apres(1.25, func() -> void: survivant.jouer("frappe"))
	else:
		zombie.jouer("chute")
		_apres(2.2, func() -> void: survivant.regarder(zombie.position_sol() + Vector3(0, 0.2, 0)))
