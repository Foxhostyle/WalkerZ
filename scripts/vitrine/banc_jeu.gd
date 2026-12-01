extends Node3D
## Banc d'essai « comme dans le jeu » : les personnages sont pilotés de l'extérieur, image par
## image. A : zombie côté hôte (position à 60 Hz). B : même zombie vu d'un client (lerp 15*delta).
## C : marionnette de joueur vue d'un client. Mesure le glissement des pieds posés.
## Options (après "--") : --cible=A|B|C  --instants=1.0,2.5  --sortie=DOSSIER/prefixe  --fin=14

const Personnage := preload("res://scripts/vitrine/personnage.gd")

var _args := {}
var _p: Array = []          # personnages
var _src: Array = []        # position/cap « autorité » (60 Hz)
var _vu: Array = []         # position/cap affichés
var _t := 0.0
var _tp := 0.0
var _cam: Camera3D
var _instants: Array = []
var _glisse := [0.0, 0.0, 0.0]
var _etire := [0.0, 0.0, 0.0]
var _avant_pieds: Array = []
var _faits := {}


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	for s in String(_args.get("instants", "")).split(",", false):
		var morceaux := s.split("@")      # "A@2.0" : cible, instant
		_instants.append([morceaux[0], float(morceaux[1])])
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.55, 0.6, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.65, 0.75)
	env.ambient_light_energy = 0.7
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var sol := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(80, 80)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.36, 0.37, 0.35)
	pm.material = mat
	sol.mesh = pm
	add_child(sol)
	for k in 3:
		var p: Node3D = Personnage.new()
		p.type = "survivant" if k == 2 else "zombie"
		p.graine = 3 if k < 2 else 2
		add_child(p)
		var d := Vector3(0, 0, -3.0 * k)
		_src.append([d, -PI / 2.0])
		_vu.append([d, -PI / 2.0])
		p.suivre(d, -PI / 2.0)
		_p.append(p)
		_avant_pieds.append([null, null])
	_cam = Camera3D.new()
	_cam.fov = 38.0
	add_child(_cam)
	_cam.current = true


## Vitesse imposée (repère monde) au temps t, comme le ferait la logique du jeu.
func _vit(k: int, t: float) -> Vector3:
	var x := Vector3.RIGHT
	if k < 2:
		if t < 4.0:
			return x * 0.9
		if t < 5.0:
			return Vector3.ZERO
		if t < 8.0:
			return x * 4.2
		if t >= 9.5 and t < 9.8:
			return -x * 2.0 * (1.0 - (t - 9.5) / 0.3)   # recul du coup reçu
		return Vector3.ZERO
	if t < 3.0:
		return x * 3.5
	if t < 4.5:
		return Vector3(0, 0, 1) * 3.5      # pas de côté, sans tourner
	if t < 5.5:
		return -x * 3.5                    # à reculons
	if t < 7.5:
		return x * 6.0
	return Vector3.ZERO


func _physics_process(delta: float) -> void:
	_tp += delta
	for k in 3:
		var v := _vit(k, _tp)
		var pos: Vector3 = _src[k][0] + v * delta
		if k == 2:
			var tj := _tp - 9.0
			pos.y = maxf(0.0, 4.5 * tj - 4.9 * tj * tj) if tj > 0.0 else 0.0
			if _tp >= 13.0 and _tp - delta < 13.0:
				pos = Vector3(0, 0, -6.0)      # réapparition : téléportation
		_src[k][0] = pos


func _evt(t0: float, delta: float) -> bool:
	return _t >= t0 and _t - delta < t0


func _process(delta: float) -> void:
	_t += delta
	for k in 3:
		if k == 0:
			_vu[k] = [_src[k][0], _src[k][1]]
		else:
			var cible: Vector3 = _src[k][0]
			var pos: Vector3 = _vu[k][0]
			pos = cible if pos.distance_to(cible) > 5.0 else pos.lerp(cible, minf(1.0, 15.0 * delta))
			_vu[k] = [pos, lerp_angle(_vu[k][1], _src[k][1], minf(1.0, 15.0 * delta))]
		_p[k].suivre(_vu[k][0], _vu[k][1])
	for k in 2:
		if _evt(8.2, delta):
			_p[k].jouer("frappe", 0.07)
		if _evt(9.5, delta):
			_p[k].jouer("encaisse")
		if _evt(11.0, delta):
			_p[k].jouer("chute")
	if _evt(8.0, delta):
		_p[2].jouer("frappe", 0.42)
	if _evt(10.5, delta):
		_p[2].jouer("chute")
	if _evt(13.0, delta):
		_p[2].relever(_src[2][0], _src[2][1])
		_vu[2] = [_src[2][0], _src[2][1]]
	var lettre := "A"
	for inst: Array in _instants:
		if not _faits.has(inst):
			lettre = inst[0]
			break
	var ci := "ABC".find(lettre)
	var c: Vector3 = _vu[ci][0]
	_cam.global_position = c + Vector3(1.6, 1.5, 4.6)
	_cam.look_at(c + Vector3(0, 0.95, 0))
	call_deferred("_mesurer")


func _mesurer() -> void:
	for k in 3:
		var p = _p[k]
		if p._chute:
			continue
		for j in 2:
			var pied = p._pieds[j]
			var av = _avant_pieds[k][j]
			if not pied.en_vol and av != null:
				var d: float = Vector2(pied.pos.x - av.x, pied.pos.z - av.z).length()
				if d > 0.001 and _args.has("bavard"):
					print("glisse t=%.2f %s pied=%d d=%.4f" % [_t, "ABC"[k], j, d])
				if d < 0.5:      # hors téléportation
					_glisse[k] = maxf(_glisse[k], d)
			_avant_pieds[k][j] = pied.pos if not pied.en_vol else null
			var e := float(p.points().get("etire_" + ("g" if j == 0 else "d"), 0.0))
			if e > 1.02 and _args.has("bavard"):
				print("etire t=%.2f %s pied=%d e=%.3f" % [_t, "ABC"[k], j, e])
			_etire[k] = maxf(_etire[k], e)
	if _args.has("dbg") and _t > 5.0 and _t < 7.0 and int(_t * 30.0 + 0.5) % 6 == 0:
		var q = _p[0]
		var M = q.M
		print("t=%.2f v=%.2f marche=%s phase=%.2f bassin_y=%.2f poitY=%s mainG=%s mainD=%s pieds=%s %s vol=%s %s" % [_t, q._vitesse, q._marche, q._phase, q._os[M.BASSIN].origin.y, (q._os[M.POITRINE].basis.y).snapped(Vector3.ONE * 0.01), (q._os[M.MAIN_G].origin - q._os[M.POITRINE].origin).snapped(Vector3.ONE * 0.01), (q._os[M.MAIN_D].origin - q._os[M.POITRINE].origin).snapped(Vector3.ONE * 0.01), (q._pieds[0].pos - q._pos).snapped(Vector3.ONE * 0.01), (q._pieds[1].pos - q._pos).snapped(Vector3.ONE * 0.01), q._pieds[0].en_vol, q._pieds[1].en_vol])
	for inst: Array in _instants:
		if _t >= float(inst[1]) and not _faits.has(inst):
			_faits[inst] = true
			await RenderingServer.frame_post_draw
			var nom := "%s-%s-%05.2f.png" % [_args.get("sortie", "banc"), inst[0], inst[1]]
			get_viewport().get_texture().get_image().save_png(nom)
	if _t >= float(_args.get("fin", "14")):
		print("GLISSEMENT max par image (mm) A=%.2f B=%.2f C=%.2f" % [_glisse[0] * 1000, _glisse[1] * 1000, _glisse[2] * 1000])
		print("ETIREMENT max jambe A=%.4f B=%.4f C=%.4f" % _etire)
		get_tree().quit()
