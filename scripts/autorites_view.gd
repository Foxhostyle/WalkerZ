extends Node3D
## L'habillage des postes laissés par l'armée et les secours (sim/autorites.gd). Apparaît quand
## l'hôte annonce qu'ils sont en place (Net.flags["autorites"]).

const Autorites := preload("res://scripts/sim/autorites.gd")
const Geo := preload("res://scripts/vitrine/geo.gd")

const COUCHE := 64             # arrête les joueurs seulement : les morts, eux, passent entre les bâches


func _ready() -> void:
	name = "Autorites"
	for p: Dictionary in Autorites.posts():
		var g := Geo.new(700 + int(absf(p["pos"].x)))
		_poste(g, p)
		var n := Node3D.new()
		n.position = p["pos"]
		add_child(n)
		g.poser(n, "Poste")
		var corps := StaticBody3D.new()
		corps.collision_layer = COUCHE
		corps.collision_mask = 0
		for s: Array in Autorites.solids(p):
			var forme := CollisionShape3D.new()
			var boite := BoxShape3D.new()
			boite.size = s[0]
			forme.shape = boite
			forme.position = (s[1] as Vector3) - (p["pos"] as Vector3)
			corps.add_child(forme)
		n.add_child(corps)
		_panneau(n, p)


func _boite(g: Geo, taille: Vector3, ou: Vector3, mat: String, teinte: Color, base := Basis.IDENTITY) -> void:
	g.boite(taille, Transform3D(base, ou), mat, teinte, 0.01)


func _poste(g: Geo, p: Dictionary) -> void:
	var s := float(p["sens"])
	# La table pliante, partout la même.
	_boite(g, Vector3(2.4, 0.04, 0.7), Vector3(0, 0.74, s * 0.55), "plastique_noir", Color(3.2, 3.2, 3.0))
	for dx: float in [-1.1, 1.1]:
		for dz: float in [-0.28, 0.28]:
			_boite(g, Vector3(0.03, 0.72, 0.03), Vector3(dx, 0.36, s * 0.55 + dz), "fer", Color(1.4, 1.4, 1.4))
	match p["genre"]:
		"barrage":
			for dx: float in [-1.9, 1.9]:
				# Des séparateurs de béton, poussés sur le côté.
				_boite(g, Vector3(1.2, 0.3, 0.45), Vector3(dx, 0.15, s * 1.2), "beton", Color(0.75, 0.74, 0.7))
				_boite(g, Vector3(1.2, 0.5, 0.2), Vector3(dx, 0.55, s * 1.2), "beton", Color(0.8, 0.79, 0.75))
			for i in 5:
				var ou := Vector3(-2.0 + i * 1.0, 0.0, -s * 0.9)
				g.cylindre(ou, ou + Vector3(0, 0.03, 0), 0.18, 10, "plastique_noir")
				g.tube(PackedVector3Array([ou, ou + Vector3(0, 0.5, 0)]), PackedFloat32Array([0.13, 0.03]), 10, "peint", Color(0.85, 0.28, 0.06))
		"tri":
			_tente(g, 5.6, 2.8, Vector3(0, 0, -s * 0.5), Color(0.8, 0.8, 0.77))
			for dx: float in [-1.9, 0.0, 1.9]:
				_boite(g, Vector3(0.65, 0.05, 1.8), Vector3(dx, 0.42, -s * 0.75), "tissu", Color(0.33, 0.38, 0.28))
				for dz: float in [-0.7, 0.7]:
					_boite(g, Vector3(0.62, 0.4, 0.03), Vector3(dx, 0.2, -s * 0.75 + dz), "fer", Color(1.2, 1.2, 1.2))
			_boite(g, Vector3(0.63, 0.02, 0.8), Vector3(1.9, 0.46, -s * 0.6), "tissu", Color(0.32, 0.05, 0.04))
		"eau":
			for i in 3:
				var ou := Vector3(-0.9 + i * 0.9, 0.0, -s * 0.6)
				_boite(g, Vector3(0.8, 0.12, 0.8), ou + Vector3(0, 0.06, 0), "bois_gris", Color.WHITE)
				if i == 1:
					_boite(g, Vector3(0.7, 0.5, 0.7), ou + Vector3(0, 0.38, 0), "plastique_noir", Color(3.4, 4.2, 5.0))
			_boite(g, Vector3(0.5, 0.02, 0.4), Vector3(0.7, 0.14, -s * 0.5), "tissu", Color(0.7, 0.72, 0.75), Basis(Vector3.UP, 0.4))


func _tente(g: Geo, l: float, p: float, c: Vector3, teinte: Color) -> void:
	for dx: float in [-l / 2.0, 0.0, l / 2.0]:
		for dz: float in [-p / 2.0, p / 2.0]:
			_boite(g, Vector3(0.05, 2.0, 0.05), c + Vector3(dx, 1.0, dz), "fer", Color(1.4, 1.4, 1.4))
	var pente := atan2(0.7, p / 2.0)
	for dz: float in [-1.0, 1.0]:
		_boite(g, Vector3(l + 0.2, 0.03, p / 2.0 / cos(pente) + 0.1), c + Vector3(0, 2.35, dz * p / 4.0), "tissu", teinte, Basis(Vector3.RIGHT, dz * pente))
	for dx: float in [-l / 2.0, l / 2.0]:
		_boite(g, Vector3(0.03, 1.9, p), c + Vector3(dx, 1.05, 0), "tissu", teinte * 0.92)


func _panneau(n: Node3D, p: Dictionary) -> void:
	var e := Label3D.new()
	e.text = Autorites.PANNEAUX[p["genre"]]
	e.font_size = 40
	e.pixel_size = 0.0042
	e.modulate = Color(0.12, 0.1, 0.1)
	e.outline_modulate = Color(0.9, 0.88, 0.8)
	e.outline_size = 14
	var s := float(p["sens"])
	e.position = Vector3(0, 0.45, s * 0.92)
	e.rotation.y = 0.0 if s > 0.0 else PI
	e.double_sided = false
	n.add_child(e)
