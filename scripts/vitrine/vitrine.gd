extends Node3D
## La vitrine visuelle de Walker Z : un seul tableau (une maison, un bout de route, une vallée
## en fin d'automne) pour montrer jusqu'où l'image peut monter. Rien ici ne touche au jeu.
##   godot --path . res://scenes/vitrine.tscn
## Options (après "--"), surtout pour les captures :
##   --lumiere=crepuscule|jour|nuit  --qualite=1|2|3
##   --temps=12.5                    démarre la visite à cet instant
##   --cam=x,y,z,vx,vy,vz,champ      caméra fixe qui regarde le point v (arrête la visite)
##   --vues="nom:x,y,z,vx,vy,vz,champ;..."  plusieurs caméras fixes, une image chacune
##   --instants="nom:12.5;nom2:40"   une image de la visite à chacun de ces instants
##   --capture=fichier.png --images=45   attend N images puis enregistre et quitte
##   --sans-aide                     masque les textes (pour filmer)
##   --libre                         démarre en marche libre
##   --film-depuis=60                ne dessine la 3D qu'à partir de cet instant (pour refilmer une fin)

const Terrain := preload("res://scripts/vitrine/terrain.gd")
const Matieres := preload("res://scripts/vitrine/matieres.gd")
const Ambiance := preload("res://scripts/vitrine/ambiance.gd")
const Maison := preload("res://scripts/vitrine/maison.gd")
const Vegetation := preload("res://scripts/vitrine/vegetation.gd")
const Accessoires := preload("res://scripts/vitrine/accessoires.gd")
const Visite := preload("res://scripts/vitrine/visite.gd")
const Marcheur := preload("res://scripts/vitrine/marcheur.gd")
const Scene := preload("res://scripts/vitrine/scene.gd")

const GRAIN := """
shader_type canvas_item;
uniform float force = 0.014;
uniform float bords = 0.26;
float h(vec2 p){ vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
void fragment(){
	// Bords à peine assombris et grain léger : de quoi unifier l'image, sans se faire remarquer.
	vec2 c = UV - 0.5;
	float v = smoothstep(0.35, 0.95, length(c * vec2(1.0, 0.8))) * bords;
	float g = h(FRAGCOORD.xy + fract(TIME * 7.0) * 311.0) - 0.5;
	float ag = abs(g) * force * (1.0 - v);
	float alpha = v + ag;
	COLOR = vec4(vec3(g > 0.0 ? ag / max(alpha, 0.0001) : 0.0), alpha);
}
"""

const NOMS_LUMIERE := {"crepuscule": "crépuscule", "jour": "jour gris", "nuit": "nuit"}
const NOMS_QUALITE := ["", "basse", "moyenne", "haute"]

var ambiance: Node3D
var maison: RefCounted
var vegetation: RefCounted
var accessoires: RefCounted
var visite: Node
var marcheur: CharacterBody3D
var scene: Node3D
var camera: Camera3D       # caméra de la visite

var _args := {}
var _voile: ColorRect
var _aide: Label
var _etat: Label
var _libre := false
var _message := ""
var _message_t := 0.0
var _lampe_visite: SpotLight3D
var _pret := false


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		var parts := arg.trim_prefix("--").split("=", true, 1)
		_args[parts[0]] = parts[1] if parts.size() > 1 else ""
	# Un mot à l'écran pendant que le décor se construit (quelques secondes).
	var attente := CanvasLayer.new()
	var fond := ColorRect.new()
	fond.set_anchors_preset(Control.PRESET_FULL_RECT)
	fond.color = Color.BLACK
	attente.add_child(fond)
	var mot := Label.new()
	mot.text = "Walker Z  ·  la vitrine se prépare…"
	mot.set_anchors_preset(Control.PRESET_CENTER)
	mot.grow_horizontal = Control.GROW_DIRECTION_BOTH
	mot.add_theme_color_override("font_color", Color(0.75, 0.73, 0.68))
	attente.add_child(mot)
	add_child(attente)
	await get_tree().process_frame
	await get_tree().process_frame
	var t0 := Time.get_ticks_msec()

	ambiance = Ambiance.new()
	ambiance.lumiere = _args.get("lumiere", "crepuscule")
	add_child(ambiance)
	ambiance.regler_qualite(int(_args.get("qualite", "2")))
	_sol()
	maison = Maison.new()
	maison.construire(self)
	accessoires = Accessoires.new()
	accessoires.construire(self)
	vegetation = Vegetation.new()
	vegetation.construire(self)
	_troncs()
	ambiance.lampes_interieur = maison.lampes
	ambiance.flammes = maison.flammes
	ambiance.appliquer(ambiance.lumiere)

	camera = Camera3D.new()
	camera.far = 2500.0
	camera.near = 0.08
	add_child(camera)
	camera.make_current()
	_lampe_visite = _creer_lampe()
	camera.add_child(_lampe_visite)

	marcheur = Marcheur.new()
	marcheur.position = Vector3(12.0, Terrain.hauteur(12.0, 3.0) + 0.1, 3.0)
	marcheur.rotation.y = 0.9
	add_child(marcheur)

	scene = Scene.new()
	add_child(scene)

	_interface()
	visite = Visite.new()
	visite.camera = camera
	visite.lampe = _lampe_visite
	visite.voile = _voile
	visite.lumiere_demandee.connect(_sur_lumiere)
	visite.action.connect(scene.jouer)
	visite.boucle.connect(scene.remettre)
	visite.actif = false
	add_child(visite)
	print("vitrine construite en %d ms" % (Time.get_ticks_msec() - t0))
	# Quelques images sous le voile noir : les matières se compilent avant que la visite commence.
	for i in 8:
		await get_tree().process_frame
	attente.queue_free()
	_pret = true
	visite.actif = true
	scene.remettre()
	if _args.has("temps"):
		visite.recommencer(float(_args["temps"]))
	if _args.has("cam") or _args.has("vues"):
		visite.actif = false
		_voile.color = Color(0, 0, 0, 0)
		_cam_fixe(_args.get("cam", "20,1.65,4.5,0,2.2,-9,50"))
		_lampe_visite.visible = ambiance.lampe_voulue()
	if _args.has("libre"):
		_basculer_mode()
	if _args.has("capture"):
		_capturer()


func _creer_lampe() -> SpotLight3D:
	var l := SpotLight3D.new()
	l.position = Vector3(0.2, -0.25, 0.0)
	l.light_color = Color(1.0, 0.93, 0.8)
	l.light_energy = 7.0
	l.spot_range = 32.0
	l.spot_angle = 26.0
	l.spot_angle_attenuation = 0.7
	l.spot_attenuation = 1.3
	l.shadow_enabled = true
	l.shadow_bias = 0.04
	l.light_volumetric_fog_energy = 2.2
	l.visible = false
	return l


func _sol() -> void:
	var mi := MeshInstance3D.new()
	mi.name = "Sol"
	var mesh := Terrain.maillage(900.0, 0.5, 48.0)
	mesh.surface_set_material(0, Matieres.get_mat("sol"))
	mi.mesh = mesh
	add_child(mi)
	var corps := StaticBody3D.new()
	var forme := ConcavePolygonShape3D.new()
	forme.set_faces(mesh.get_faces())
	var col := CollisionShape3D.new()
	col.shape = forme
	corps.add_child(col)
	add_child(corps)


## Les troncs des arbres proches arrêtent le marcheur.
func _troncs() -> void:
	var corps := StaticBody3D.new()
	for t: Array in vegetation.troncs:
		var forme := CylinderShape3D.new()
		forme.radius = t[1]
		forme.height = 4.0
		var col := CollisionShape3D.new()
		col.shape = forme
		col.position = (t[0] as Vector3) + Vector3(0, 2.0, 0)
		corps.add_child(col)
	add_child(corps)


func _interface() -> void:
	var couche := CanvasLayer.new()
	add_child(couche)
	var grain := ColorRect.new()
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = GRAIN
	var mat := ShaderMaterial.new()
	mat.shader = sh
	grain.material = mat
	couche.add_child(grain)
	_voile = ColorRect.new()
	_voile.set_anchors_preset(Control.PRESET_FULL_RECT)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voile.color = Color(0, 0, 0, 1)
	couche.add_child(_voile)
	_aide = Label.new()
	_aide.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_aide.position = Vector2(18, -34)
	_aide.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_aide.add_theme_font_size_override("font_size", 13)
	_aide.add_theme_color_override("font_color", Color(0.85, 0.83, 0.78, 0.55))
	couche.add_child(_aide)
	_etat = Label.new()
	_etat.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_etat.position = Vector2(-18, 12)
	_etat.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_etat.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_etat.add_theme_font_size_override("font_size", 13)
	_etat.add_theme_color_override("font_color", Color(0.85, 0.83, 0.78, 0.55))
	couche.add_child(_etat)
	if _args.has("sans-aide"):
		_aide.visible = false
		_etat.visible = false
	_texte_aide()


func _texte_aide() -> void:
	var mode := "Tab : marche libre" if not _libre else "Tab : retour à la visite   ·   ZQSD + souris, Maj : presser le pas   ·   F4 : lampe"
	_aide.text = "%s   ·   F2 : lumière   ·   F3 : qualité   ·   1 à 5 : effets   ·   F1 : masquer   ·   Échap : quitter" % mode


func _process(delta: float) -> void:
	if not _pret:
		return
	if _args.has("film-depuis"):
		get_viewport().disable_3d = visite.temps < float(_args["film-depuis"])
	if _args.has("chrono") and Engine.get_process_frames() % 10 == 0:
		print("chrono t=%.1f image=%d reel=%d ms script=%.1f ms 3d=%s" % [visite.temps, Engine.get_process_frames(), Time.get_ticks_msec(), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, not get_viewport().disable_3d])
	_message_t = maxf(0.0, _message_t - delta)
	var texte := "%d images/s   ·   %s   ·   qualité %s" % [Engine.get_frames_per_second(), NOMS_LUMIERE[ambiance.lumiere], NOMS_QUALITE[ambiance.qualite()]]
	if _message_t > 0.0:
		texte += "\n" + _message
	_etat.text = texte


func _dire(texte: String) -> void:
	_message = texte
	_message_t = 3.0


func _sur_lumiere(nom: String) -> void:
	if ambiance.lumiere != nom:
		ambiance.appliquer(nom)


func _unhandled_input(event: InputEvent) -> void:
	if not _pret:
		return
	if event is InputEventMouseMotion and _libre:
		marcheur.tourner((event as InputEventMouseMotion).relative)
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_ESCAPE:
			get_tree().quit()
		KEY_TAB, KEY_SPACE, KEY_ENTER:
			_basculer_mode()
		KEY_F1:
			_aide.visible = not _aide.visible
			_etat.visible = _aide.visible
		KEY_F2:
			ambiance.suivante()
			marcheur.lampe.visible = _libre and ambiance.lampe_voulue()
			_dire("Lumière : %s" % NOMS_LUMIERE[ambiance.lumiere])
		KEY_F3:
			ambiance.regler_qualite(ambiance.qualite() % 3 + 1)
			_densite_herbe()
			_dire("Qualité %s" % NOMS_QUALITE[ambiance.qualite()])
		KEY_F4:
			if _libre:
				marcheur.lampe.visible = not marcheur.lampe.visible
		KEY_1, KEY_KP_1:
			_effet("sdfgi", "Lumière rebondie")
		KEY_2, KEY_KP_2:
			_effet("brume_volume", "Brume volumétrique")
		KEY_3, KEY_KP_3:
			_effet("ssao", "Ombres de contact")
		KEY_4, KEY_KP_4:
			_effet("ssil", "Lumière indirecte d'écran (qualité haute)")
		KEY_5, KEY_KP_5:
			_effet("reflets", "Reflets d'écran (qualité haute)")


func _effet(nom: String, libelle: String) -> void:
	var actif: bool = ambiance.basculer(nom)
	_dire("%s : %s" % [libelle, "activé" if actif else "coupé"])


func _densite_herbe() -> void:
	var mm: MultiMesh = vegetation.herbe.multimesh
	mm.visible_instance_count = -1 if ambiance.qualite() >= 2 else int(mm.instance_count * 0.45)


func _basculer_mode() -> void:
	_libre = not _libre
	visite.actif = not _libre
	marcheur.actif = _libre
	if _libre:
		marcheur.camera.make_current()
		_voile.color = Color(0, 0, 0, 0)
		_lampe_visite.visible = false
		marcheur.lampe.visible = ambiance.lampe_voulue()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		camera.make_current()
		marcheur.lampe.visible = false
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_texte_aide()


func _cam_fixe(texte: String) -> void:
	var v := texte.split_floats(",")
	camera.global_position = Vector3(v[0], v[1], v[2])
	camera.look_at(Vector3(v[3], v[4], v[5]))
	camera.fov = v[6] if v.size() > 6 else 50.0


func _capturer() -> void:
	var fichier: String = _args["capture"]
	var attente := int(_args.get("images", "45"))
	if _args.has("instants"):
		# La visite se déroule normalement ; on enregistre une image à chaque instant demandé.
		for item: String in (_args["instants"] as String).split(";", false):
			var parts := item.split(":")
			var t := float(parts[1])
			# Entre deux instants, on ne dessine pas la 3D : seule la simulation avance.
			while visite.temps < t:
				get_viewport().disable_3d = visite.temps < t - 1.3
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(fichier.replace(".png", "-%s.png" % parts[0]))
		get_tree().quit()
		return
	var vues: PackedStringArray = (_args.get("vues", "") as String).split(";", false)
	if vues.is_empty():
		vues = PackedStringArray([":" + _args.get("cam", "20,1.65,4.5,0,2.2,-9,50")])
	for vue in vues:
		var parts := vue.split(":")
		_cam_fixe(parts[1])
		for i in attente:
			await get_tree().process_frame
		attente = int(_args.get("images_suite", "24"))
		await RenderingServer.frame_post_draw
		var nom := fichier if parts[0] == "" else fichier.replace(".png", "-%s.png" % parts[0])
		get_viewport().get_texture().get_image().save_png(nom)
	get_tree().quit()
