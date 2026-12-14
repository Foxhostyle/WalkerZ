extends RefCounted
## Ce qu'on voit de la vie en autonomie : la parcelle et ce qui y pousse, le groupe électrogène,
## le collet, la pompe à main, le poêle, et la lumière d'une maison branchée sur un groupe.
## Rien ici ne décide de quoi que ce soit : tout est dessiné d'après l'état donné par l'hôte.

const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Garden := preload("res://scripts/sim/garden.gd")
const Power := preload("res://scripts/sim/power.gd")

const DESSINES := ["parcelle", "groupe", "collet_pose", "pompe_main", "poele"]
const MOTEUR_PORTEE := 34.0

const VERT := Color(0.2, 0.42, 0.14)
const VERT_PALE := Color(0.5, 0.66, 0.4)
const FANE := Color(0.42, 0.33, 0.16)


static func has(type: String) -> bool:
	return DESSINES.has(type)


## Le modèle d'un objet posé, centré comme sa boîte (voir Items.TYPES[…]["taille"]).
static func build(def: Dictionary) -> MeshInstance3D:
	var etat: Dictionary = def.get("etat", {})
	match def["type"]:
		"parcelle":
			return _plot(etat)
		"groupe":
			return _generator(etat)
		"collet_pose":
			return _snare()
		"pompe_main":
			return _pump()
		"poele":
			return _stove(etat)
	return Items.make_mesh(def["type"])


static func _mat(couleur: Color, rugosite := 0.9, lueur := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = couleur
	m.roughness = rugosite
	if lueur > 0.0:
		m.emission_enabled = true
		m.emission = couleur
		m.emission_energy_multiplier = lueur
	return m


static func _box(parent: Node3D, taille: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = taille
	b.material = mat
	n.mesh = b
	n.position = pos
	n.rotation = rot
	if parent != null:
		parent.add_child(n)
	return n


static func _cyl(parent: Node3D, rayon: float, hauteur: float, pos: Vector3, mat: Material, rot := Vector3.ZERO, haut := -1.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.bottom_radius = rayon
	c.top_radius = rayon if haut < 0.0 else haut
	c.height = hauteur
	c.radial_segments = 10
	c.rings = 1
	c.material = mat
	n.mesh = c
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	return n


static func _ball(parent: Node3D, rayon: float, pos: Vector3, mat: Material, aplati := 1.0) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = rayon
	s.height = rayon * 2.0 * aplati
	s.radial_segments = 10
	s.rings = 5
	s.material = mat
	n.mesh = s
	n.position = pos
	parent.add_child(n)
	return n


# --- La parcelle ---

static func _plot(etat: Dictionary) -> MeshInstance3D:
	var eau := float(etat.get("eau", 0.3))
	var terre := Color(0.3, 0.22, 0.14).lerp(Color(0.13, 0.09, 0.06), clampf(eau, 0.0, 1.0))
	var racine := _box(null, Vector3(1.2, 0.08, 1.2), Vector3.ZERO, _mat(terre))
	# Les billons : quatre rangs de terre relevée.
	var mat_billon := _mat(terre.lightened(0.06))
	for i in 4:
		_box(racine, Vector3(1.12, 0.07, 0.16), Vector3(0.0, 0.06, -0.42 + 0.28 * float(i)), mat_billon)
	var plante: String = etat.get("plante", "")
	var stade := Garden.stage(etat)
	if plante == "" or stade == "nue":
		return racine
	var pousse := clampf(float(etat.get("pousse", 0.0)), 0.0, 1.0)
	var morte := stade == "morte"
	var feuille := FANE if morte else VERT.lerp(FANE, 0.45 if etat.get("malade", false) else 0.0)
	var r := RandomNumberGenerator.new()
	r.seed = hash(plante) + 7
	for rang in 4:
		for k in 4:
			var p := Vector3(-0.42 + 0.28 * float(k) + r.randf_range(-0.03, 0.03), 0.1, -0.42 + 0.28 * float(rang) + r.randf_range(-0.02, 0.02))
			if morte and r.randf() < 0.4:
				continue
			_plant(racine, plante, stade, pousse, p, feuille, r, morte)
	return racine


static func _plant(racine: Node3D, plante: String, stade: String, pousse: float, p: Vector3, feuille: Color, r: RandomNumberGenerator, morte: bool) -> void:
	var m := _mat(feuille)
	if stade == "semis":
		# Deux petites feuilles qui sortent à peine.
		_box(racine, Vector3(0.05, 0.012, 0.02), p + Vector3(0.0, 0.02 + 0.03 * pousse, 0.0), m, Vector3(0.0, r.randf() * PI, 0.4))
		return
	var k := (0.35 + 0.65 * pousse) * (0.6 if morte else 1.0)
	var mur := stade in ["mur", "graine"] and not morte
	match plante:
		"chou":
			_ball(racine, 0.13 * k, p + Vector3(0.0, 0.07 * k, 0.0), _mat(feuille.lerp(VERT_PALE, 0.6 if mur else 0.2)), 0.8)
			for a in 4:
				_box(racine, Vector3(0.16 * k, 0.012, 0.11 * k), p + Vector3(cos(a * PI / 2.0) * 0.09 * k, 0.04, sin(a * PI / 2.0) * 0.09 * k), m, Vector3(0.0, -a * PI / 2.0, 0.35))
		"carotte":
			for a in 5:
				_cyl(racine, 0.006, 0.22 * k, p + Vector3(r.randf_range(-0.03, 0.03), 0.11 * k, r.randf_range(-0.03, 0.03)), m, Vector3(r.randf_range(-0.35, 0.35), 0.0, r.randf_range(-0.35, 0.35)), 0.02)
			if mur:
				_cyl(racine, 0.022, 0.04, p + Vector3(0.0, 0.01, 0.0), _mat(Color(0.9, 0.45, 0.1)))
		"pomme_de_terre":
			for a in 3:
				_ball(racine, 0.085 * k, p + Vector3(r.randf_range(-0.05, 0.05), 0.08 * k + 0.04 * float(a) * k, r.randf_range(-0.05, 0.05)), _mat(feuille.darkened(0.12 * float(a % 2))), 0.75)
		"haricot", "tomate":
			# Un tuteur, et la plante qui s'y accroche.
			var h := 0.55 if plante == "tomate" else 0.7
			_cyl(racine, 0.008, h, p + Vector3(0.0, h / 2.0, 0.0), _mat(Color(0.5, 0.4, 0.25)))
			for a in 4:
				var y := h * k * (0.2 + 0.2 * float(a))
				_ball(racine, 0.06 * k + 0.015, p + Vector3(r.randf_range(-0.04, 0.04), y, r.randf_range(-0.04, 0.04)), m, 0.9)
				if mur and plante == "tomate" and a < 3:
					_ball(racine, 0.028, p + Vector3(0.06 * (1.0 if a % 2 == 0 else -1.0), y - 0.02, 0.03), _mat(Color(0.85, 0.12, 0.08), 0.4))
				if mur and plante == "haricot" and a > 0:
					_box(racine, Vector3(0.012, 0.09, 0.012), p + Vector3(0.05 * (1.0 if a % 2 == 0 else -1.0), y - 0.05, 0.02), _mat(VERT_PALE))
	if stade == "graine" and not morte:
		# Montée en graine : une hampe pâle au-dessus du feuillage.
		_cyl(racine, 0.006, 0.3, p + Vector3(0.0, 0.3, 0.0), _mat(VERT_PALE))
		_ball(racine, 0.03, p + Vector3(0.0, 0.46, 0.0), _mat(Color(0.85, 0.8, 0.5)))


# --- Le groupe électrogène ---

static func _generator(etat: Dictionary) -> MeshInstance3D:
	var noir := _mat(Color(0.08, 0.08, 0.09), 0.6)
	var cadre := _mat(Color(0.75, 0.4, 0.08), 0.5)
	# Le bloc moteur, au centre de la boîte de l'objet (0,62 × 0,50 × 0,44).
	var racine := _box(null, Vector3(0.3, 0.26, 0.3), Vector3(0.08, -0.07, 0.0), noir)
	_box(racine, Vector3(0.2, 0.2, 0.26), Vector3(-0.26, 0.0, 0.0), _mat(Color(0.25, 0.25, 0.27), 0.5))      # l'alternateur
	_box(racine, Vector3(0.5, 0.1, 0.3), Vector3(-0.08, 0.2, 0.0), _mat(Color(0.8, 0.12, 0.08), 0.4))          # le réservoir
	_cyl(racine, 0.03, 0.02, Vector3(-0.2, 0.26, 0.0), noir)                                                   # son bouchon
	_cyl(racine, 0.035, 0.2, Vector3(0.16, 0.05, -0.19), _mat(Color(0.35, 0.35, 0.36), 0.4), Vector3(0.0, 0.0, PI / 2.0))   # l'échappement
	# Le cadre en tube.
	for sz: float in [-0.2, 0.2]:
		_box(racine, Vector3(0.62, 0.025, 0.025), Vector3(-0.08, -0.17, sz), cadre)
		_box(racine, Vector3(0.62, 0.025, 0.025), Vector3(-0.08, 0.3, sz), cadre)
		for sx: float in [-0.38, 0.22]:
			_box(racine, Vector3(0.025, 0.47, 0.025), Vector3(sx, 0.065, sz), cadre)
	for sx: float in [-0.38, 0.22]:
		_box(racine, Vector3(0.025, 0.025, 0.4), Vector3(sx, 0.3, 0.0), cadre)
	# Deux roues et une poignée.
	for sz: float in [-0.23, 0.23]:
		_cyl(racine, 0.09, 0.04, Vector3(0.18, -0.09, sz), noir, Vector3(PI / 2.0, 0.0, 0.0))
	_box(racine, Vector3(0.2, 0.02, 0.02), Vector3(-0.47, 0.2, 0.0), cadre)
	# Le voyant : vert s'il tourne.
	if etat.get("marche", false):
		_ball(racine, 0.018, Vector3(-0.26, 0.06, 0.135), _mat(Color(0.2, 1.0, 0.3), 0.3, 4.0))
	return racine


# --- Le collet, la pompe, le poêle ---

static func _snare() -> MeshInstance3D:
	var bois := _mat(Color(0.4, 0.3, 0.18))
	var racine := _box(null, Vector3(0.02, 0.3, 0.02), Vector3(-0.12, 0.0, 0.0), bois)
	_box(racine, Vector3(0.02, 0.3, 0.02), Vector3(0.24, 0.0, 0.0), bois)
	var boucle := MeshInstance3D.new()
	var tore := TorusMesh.new()
	tore.inner_radius = 0.075
	tore.outer_radius = 0.082
	tore.rings = 12
	tore.ring_segments = 4
	tore.material = _mat(Color(0.55, 0.55, 0.52), 0.4)
	boucle.mesh = tore
	boucle.rotation.z = PI / 2.0
	boucle.position = Vector3(0.12, -0.04, 0.0)
	racine.add_child(boucle)
	return racine


static func _pump() -> MeshInstance3D:
	var fonte := _mat(Color(0.12, 0.28, 0.18), 0.6)
	# La boîte de l'objet fait 1,3 m de haut : le socle est en bas.
	var racine := _box(null, Vector3(0.5, 0.12, 0.6), Vector3(0.0, -0.59, 0.0), _mat(Color(0.5, 0.5, 0.48)))
	_cyl(racine, 0.07, 1.0, Vector3(0.0, 0.03, 0.0), fonte)
	_cyl(racine, 0.09, 0.14, Vector3(0.0, 0.56, 0.0), fonte, Vector3.ZERO, 0.05)
	_box(racine, Vector3(0.05, 0.05, 0.3), Vector3(0.0, 0.3, 0.2), fonte)                       # le bec
	_box(racine, Vector3(0.03, 0.03, 0.7), Vector3(0.0, 0.5, -0.3), fonte, Vector3(-0.6, 0.0, 0.0))   # le bras
	return racine


static func _stove(etat: Dictionary) -> MeshInstance3D:
	var fonte := _mat(Color(0.07, 0.07, 0.08), 0.55)
	var allume := float(etat.get("q", 0.0)) > 0.0
	# La boîte de l'objet fait 0,85 m de haut : le corps du poêle est posé sur quatre pieds.
	var racine := _box(null, Vector3(0.56, 0.62, 0.46), Vector3(0.0, 0.03, 0.0), fonte)
	for sx: float in [-0.23, 0.23]:
		for sz: float in [-0.18, 0.18]:
			_box(racine, Vector3(0.05, 0.12, 0.05), Vector3(sx, -0.34, sz), fonte)
	_box(racine, Vector3(0.62, 0.04, 0.52), Vector3(0.0, 0.36, 0.0), fonte)
	_cyl(racine, 0.07, 1.75, Vector3(0.0, 1.25, -0.1), _mat(Color(0.15, 0.15, 0.16), 0.5))       # le tuyau, jusqu'au plafond
	_box(racine, Vector3(0.3, 0.24, 0.02), Vector3(0.0, 0.02, 0.235), _mat(Color(1.0, 0.45, 0.1), 0.5, 3.0) if allume else _mat(Color(0.02, 0.02, 0.02), 0.3))
	if allume:
		var lueur := OmniLight3D.new()
		lueur.light_color = Color(1.0, 0.55, 0.25)
		lueur.light_energy = 1.4
		lueur.omni_range = 5.0
		lueur.position = Vector3(0.0, 0.1, 0.5)
		racine.add_child(lueur)
	return racine


# --- La maison branchée sur un groupe ---

## Allume les pièces des bâtiments alimentés par un groupe (flags["alimentes"]) et éteint les
## autres. "monde" : le nœud qui porte les lumières.
static func sync_power(monde: Node3D, flags: Dictionary) -> void:
	var voulu: Array = flags.get("alimentes", [])
	if flags.get("courant", true):
		voulu = []     # tant que le réseau marche, l'éclairage ordinaire s'en charge
	var porte: Node3D = monde.get_node_or_null("CourantDesGroupes")
	if porte == null:
		if voulu.is_empty():
			return
		porte = Node3D.new()
		porte.name = "CourantDesGroupes"
		monde.add_child(porte)
	if porte.get_meta("alimentes", []) == voulu:
		return
	porte.set_meta("alimentes", voulu.duplicate())
	for n in porte.get_children():
		n.queue_free()
	for id: int in voulu:
		var b := Layout.building(id)
		if b.is_empty():
			continue
		var c: Vector3 = b["c"]
		var w := float(b["w"])
		var d := float(b["d"])
		var places := [Vector3(c.x, 2.35, c.z)] if w < 10.0 else [Vector3(c.x - w / 4.0, 2.35, c.z), Vector3(c.x + w / 4.0, 2.35, c.z)]
		for p: Vector3 in places:
			var lampe := OmniLight3D.new()
			lampe.light_color = Color(1.0, 0.8, 0.55)
			lampe.light_energy = 2.6
			lampe.omni_range = maxf(w, d) * 0.75 + 3.0
			lampe.omni_attenuation = 1.2
			lampe.shadow_enabled = true
			lampe.position = p
			porte.add_child(lampe)
			# L'ampoule elle-même, qu'on voit par la fenêtre.
			var ampoule := _ball(porte, 0.06, p + Vector3(0.0, 0.2, 0.0), _mat(Color(1.0, 0.85, 0.6), 0.3, 6.0))
			ampoule.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## Vrai si un groupe tourne assez près de ce point pour qu'on l'entende.
static func motor_near(pos: Vector3, objets: Dictionary) -> bool:
	for id in objets:
		var def: Dictionary = objets[id]
		if def["type"] == "groupe" and (def.get("etat", {}) as Dictionary).get("marche", false) \
				and (def["pos"] as Vector3).distance_to(pos) < MOTEUR_PORTEE:
			return true
	return false
