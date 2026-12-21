extends SceneTree
## Convertit les animations libres (Universal Animation Library 1 et 2, Quaternius, CC0) vers le
## squelette du jeu, et écrit modeles/animations.bin, lu au lancement par scripts/vitrine/clips.gd.
##
##   godot --headless --path . --script res://modeles/sources/animations.gd -- UAL1.glb UAL2.glb
##
## Provenance des deux fichiers : voir modeles/sources/animations/LISEZMOI.md.
##
## Pour chaque image (30 par seconde) d'un clip, on garde :
##   q : l'orientation de chacun des dix-sept os du jeu (la batte exceptée), dans le repère du
##       personnage (il regarde vers -Z) ;
##   b : le déplacement du bassin depuis sa place de repos, en hauteurs de hanche ;
##   c : la place des deux chevilles, en hauteurs de hanche (y compté depuis la cheville au repos).
## Les longueurs viennent du corps qui joue le clip : un même clip sert à toutes les tailles.

const M := preload("res://scripts/vitrine/perso_maillage.gd")
const IPS := 30.0

# Os de la source pour chaque os du jeu, dans l'ordre de perso_maillage.NOMS (sans la batte).
const OS_1 := ["DEF-hips", "DEF-spine.001", "DEF-spine.003", "DEF-neck", "DEF-head",
		"DEF-upper_arm.L", "DEF-upper_arm.R", "DEF-forearm.L", "DEF-forearm.R", "DEF-hand.L", "DEF-hand.R",
		"DEF-thigh.L", "DEF-thigh.R", "DEF-shin.L", "DEF-shin.R", "DEF-foot.L", "DEF-foot.R"]
const DOIGT_1 := ["DEF-f_middle.01.L", "DEF-f_middle.01.R"]
const POINTE_1 := ["DEF-toe.L", "DEF-toe.R"]
const OS_2 := ["pelvis", "spine_01", "spine_03", "neck_01", "Head",
		"upperarm_l", "upperarm_r", "lowerarm_l", "lowerarm_r", "hand_l", "hand_r",
		"thigh_l", "thigh_r", "calf_l", "calf_r", "foot_l", "foot_r"]
const DOIGT_2 := ["middle_01_l", "middle_01_r"]
const POINTE_2 := ["ball_l", "ball_r"]

var _clips := {}


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 1:
		push_error("Donner le ou les fichiers .glb des animations.")
		quit(1)
		return
	for chemin in args:
		_convertir(chemin)
	var f := FileAccess.open("res://modeles/animations.bin", FileAccess.WRITE)
	f.store_var({"ips": IPS, "os": 17, "clips": _clips})
	f.close()
	print("%d clips écrits dans modeles/animations.bin" % _clips.size())
	quit(0)


func _trouver(n: Node, genre: String) -> Node:
	if n.is_class(genre):
		return n
	for e in n.get_children():
		var r := _trouver(e, genre)
		if r != null:
			return r
	return null


func _convertir(chemin: String) -> void:
	var doc := GLTFDocument.new()
	var etat := GLTFState.new()
	if doc.append_from_file(chemin, etat) != OK:
		push_error("Illisible : " + chemin)
		return
	var scene := doc.generate_scene(etat, IPS)
	var sq := _trouver(scene, "Skeleton3D") as Skeleton3D
	var ap := _trouver(scene, "AnimationPlayer") as AnimationPlayer
	if sq == null or ap == null:
		push_error("Ni squelette ni animations : " + chemin)
		return
	# Le repère du squelette dans la scène (échelle, rotation de l'armature).
	var xf := Transform3D.IDENTITY
	var n: Node = sq
	while n != scene and n != null:
		if n is Node3D:
			xf = (n as Node3D).transform * xf
		n = n.get_parent()
	var deux := sq.find_bone(OS_2[0]) >= 0
	var noms: Array = OS_2 if deux else OS_1
	var doigts: Array = DOIGT_2 if deux else DOIGT_1
	var pointes: Array = POINTE_2 if deux else POINTE_1
	var os: Array[int] = []
	for nom in noms:
		var k := sq.find_bone(nom)
		if k < 0:
			push_error("Os absent : " + nom)
			return
		os.append(k)
	var nb := sq.get_bone_count()
	# Pose de référence : la pose de repos du squelette (bras en A).
	var ref_loc: Array[Transform3D] = []
	for k in nb:
		ref_loc.append(sq.get_bone_rest(k))
	var ref := _globales(sq, ref_loc, xf)
	# La source regarde vers +Z ? Le jeu regarde vers -Z : demi-tour autour de la verticale.
	var pointe := sq.find_bone(pointes[0])
	var face := ref[pointe].origin.z - ref[os[M.PIED_G]].origin.z
	var tour := Basis(Vector3.UP, PI) if face > 0.0 else Basis.IDENTITY
	var demi := Transform3D(tour, Vector3.ZERO)
	for k in nb:
		ref[k] = demi * ref[k]
	# Longueurs de la source.
	var hanche: float = (ref[os[M.CUISSE_G]].origin.y + ref[os[M.CUISSE_D]].origin.y) * 0.5
	var cheville: float = (ref[os[M.PIED_G]].origin.y + ref[os[M.PIED_D]].origin.y) * 0.5
	var bassin0: Vector3 = ref[os[M.BASSIN]].origin
	# Pose de repos du jeu, et rotation qui met chaque membre du jeu dans la pose de référence.
	var repos := M.poses(M.mesures("survivant", 0))
	var enfant := {M.BRAS_G: os[M.AVANT_G], M.BRAS_D: os[M.AVANT_D], M.AVANT_G: os[M.MAIN_G], M.AVANT_D: os[M.MAIN_D],
			M.MAIN_G: sq.find_bone(doigts[0]), M.MAIN_D: sq.find_bone(doigts[1]),
			M.CUISSE_G: os[M.TIBIA_G], M.CUISSE_D: os[M.TIBIA_D], M.TIBIA_G: os[M.PIED_G], M.TIBIA_D: os[M.PIED_D]}
	var base: Array[Basis] = []     # inverse de la référence source, puis alignement, puis repos du jeu
	for j in 17:
		var b := repos[j].basis
		if enfant.has(j):
			var d: Vector3 = (ref[enfant[j]].origin - ref[os[j]].origin).normalized()
			var y := b.y.normalized()
			var axe := y.cross(d)
			if axe.length() > 0.0001:
				b = Basis(axe.normalized(), y.angle_to(d)) * b
		base.append(ref[os[j]].basis.orthonormalized().inverse() * b)
	# Pistes de chaque animation, par os.
	for nom_anim in ap.get_animation_list():
		var court := str(nom_anim).get_file()
		if court.ends_with("_RM") or court == "A_TPose":
			continue
		var anim := ap.get_animation(nom_anim)
		var p_pos := {}
		var p_rot := {}
		for t in anim.get_track_count():
			var piste := str(anim.track_get_path(t))
			var k := sq.find_bone(piste.get_slice(":", 1))
			if k < 0:
				continue
			match anim.track_get_type(t):
				Animation.TYPE_POSITION_3D: p_pos[k] = t
				Animation.TYPE_ROTATION_3D: p_rot[k] = t
		var boucle := court.ends_with("_Loop")
		var duree := anim.length
		var images := maxi(2, int(round(duree * IPS)) + (0 if boucle else 1))
		var q := PackedFloat32Array()
		var pb := PackedFloat32Array()
		var pc := PackedFloat32Array()
		var chev: Array = [[], []]
		for i in images:
			var t := minf(float(i) / IPS, duree)
			var loc: Array[Transform3D] = []
			for k in nb:
				var x := ref_loc[k]
				if p_pos.has(k):
					x.origin = anim.position_track_interpolate(p_pos[k], t)
				if p_rot.has(k):
					x.basis = Basis(anim.rotation_track_interpolate(p_rot[k], t)).scaled(ref_loc[k].basis.get_scale())
				loc.append(x)
			var g := _globales(sq, loc, xf)
			for j in 17:
				var r := (tour * g[os[j]].basis.orthonormalized()) * base[j]
				var quat := r.orthonormalized().get_rotation_quaternion()
				q.append_array([quat.x, quat.y, quat.z, quat.w])
			var bp := (tour * g[os[M.BASSIN]].origin - bassin0) / hanche
			pb.append_array([bp.x, bp.y, bp.z])
			for c in 2:
				var cp := tour * g[os[M.PIED_G + c]].origin
				cp.y -= cheville
				cp /= hanche
				pc.append_array([cp.x, cp.y, cp.z])
				chev[c].append(cp)
		# Vitesse naturelle d'une boucle : celle du pied posé, qui recule sous le corps.
		var vitesse := 0.0
		if boucle:
			var reculs: Array[float] = []
			for c in 2:
				for i in images:
					var dz: float = ((chev[c][(i + 1) % images] as Vector3).z - (chev[c][i] as Vector3).z) * IPS
					if dz > 0.05:
						reculs.append(dz)
			# Sur place, les pieds ne reculent presque jamais : pas de vitesse.
			if reculs.size() > images * 0.6:
				reculs.sort()
				vitesse = reculs[int(reculs.size() * 0.85)]
		# Où le pied gauche se pose (le plus en avant), en fraction du clip : deux boucles de marche
		# se mélangent en faisant coïncider cet instant.
		var pose := 0.0
		if vitesse > 0.0:
			var devant := 0
			for i in images:
				if (chev[0][i] as Vector3).z < (chev[0][devant] as Vector3).z:
					devant = i
			pose = float(devant) / images
		_clips[court] = {"n": images, "duree": duree, "boucle": boucle, "vitesse": vitesse, "pose": pose, "q": q, "b": pb, "c": pc}
		print("%-28s %3d images  %.2f s  vitesse %.2f  pose %.2f" % [court, images, duree, vitesse, pose])
	scene.free()


func _globales(sq: Skeleton3D, loc: Array[Transform3D], xf: Transform3D) -> Array[Transform3D]:
	var g: Array[Transform3D] = []
	g.resize(loc.size())
	var fait := PackedByteArray()
	fait.resize(loc.size())
	for k in loc.size():
		_globale(sq, loc, k, g, fait)
	for k in loc.size():
		g[k] = xf * g[k]
	return g


func _globale(sq: Skeleton3D, loc: Array[Transform3D], k: int, g: Array[Transform3D], fait: PackedByteArray) -> Transform3D:
	if fait[k] == 1:
		return g[k]
	var p := sq.get_bone_parent(k)
	g[k] = loc[k] if p < 0 else _globale(sq, loc, p, g, fait) * loc[k]
	fait[k] = 1
	return g[k]
