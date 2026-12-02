extends Node
## Le son du jeu. Chaque événement sonore (un pas sur la route, un râle de zombie, le vent...)
## a plusieurs variantes au choix : des enregistrements libres de droits rangés dans
## res://sons/<événement>/<variante>/, parfois une version fabriquée par le code ("synthese"),
## ou rien ("aucun"). Le joueur choisit et règle le volume dans Paramètres > Sons, pendant la
## partie ; ses choix sont gardés dans user://sons.cfg.
##
## Les fichiers sont lus directement (pas d'import par l'éditeur) : le jeu se lance depuis
## ses sources, sans étape de préparation.

signal reglages_changes
signal joue(ev: String, position: Variant)   # un son vient d'être demandé (pour les robots de test)

const Decor := preload("res://scripts/decor.gd")

const DOSSIER := "res://sons/"
const FICHIER := "user://sons.cfg"
const FREQ := 22050
## [identifiant, nom affiché, variante par défaut, volume de base en dB]
const EVENEMENTS := [
	["pas_route", "Pas sur la route", "sec", -8.0],
	["pas_herbe", "Pas dans l'herbe et la terre", "sable", -10.0],
	["pas_bois", "Pas sur le plancher", "plancher", -8.0],
	["souffle", "Souffle court", "essouffle", -6.0],
	["coeur", "Cœur qui bat", "lent", -6.0],
	["toux", "Toux", "toux_courte", -4.0],
	["douleur", "Cri de douleur", "cri", -6.0],
	["mort", "Dernier cri", "dernier_cri", -4.0],
	["coup_vide", "Coup dans le vide", "sifflement_a", -8.0],
	["coup_porte", "Coup qui porte", "choc_a", -5.0],
	["objet", "Ramasser un objet", "objets", -12.0],
	["boire", "Boire", "eau", -12.0],
	["soin", "Manger, se soigner", "papier", -12.0],
	["zombie_repos", "Zombie : râles", "rales_a", -5.0],
	["zombie_alerte", "Zombie : il t'a repéré", "cri_b", -4.0],
	["zombie_coup", "Zombie : il frappe", "grogne_a", -5.0],
	["zombie_mal", "Zombie : il encaisse", "douleur_a", -4.0],
	["zombie_mort", "Zombie : il meurt", "mort_a", -3.0],
	["tir", "Coup de fusil", "detonation_a", 3.0],
	["arme_vide", "Fusil vide", "clic_a", -8.0],
	["recharge", "Recharger le fusil", "culasse_a", -6.0],
	["claqueur", "Claqueur : ses claquements", "cliquetis_a", -3.0],
	["casque", "Coup sur un casque", "metal_a", -3.0],
	["porte_ouvre", "Porte qui s'ouvre", "porte_a", -8.0],
	["porte_ferme", "Porte qui se ferme", "porte_a", -6.0],
	["porte_grince", "Porte qui grince", "court", -4.0],
	["porte_force", "Porte forcée ou défoncée", "bois_qui_casse", -2.0],
	["porte_cogne", "Zombie qui cogne à une porte", "coups_c", -3.0],
	["verre", "Vitre brisée", "verre_a", -2.0],
	["planche", "Planche clouée ou arrachée", "marteau", -5.0],
	["pluie", "Pluie", "averse_a", -10.0],
	["feu", "Feu qui crépite", "crepitement", -6.0],
	["vent", "Vent", "synthese", -16.0],
]
const BOUCLES := ["souffle", "coeur", "vent", "pluie", "feu"]
const SYNTHESES := ["pas_route", "pas_herbe", "pas_bois", "souffle", "coeur", "coup_vide", "coup_porte", "vent"]

var general := 1.0
var compte: Dictionary = {}     # événement -> nombre de fois joué (pour les tests)

var _variantes: Dictionary = {} # événement -> [noms de variantes disponibles]
var _choix: Dictionary = {}     # événement -> variante choisie
var _volumes: Dictionary = {}   # événement -> volume (1 = normal)
var _base: Dictionary = {}      # événement -> dB de base
var _flux: Dictionary = {}      # "événement/variante" -> [AudioStream]
var _voix3d: Array[AudioStreamPlayer3D] = []
var _voix: Array[AudioStreamPlayer] = []
var _boucles: Dictionary = {}   # événement -> AudioStreamPlayer
var _forces: Dictionary = {}    # événement -> force voulue de la boucle (0 à 1)
var _rng := RandomNumberGenerator.new()
var _essai := 0.0               # secondes restantes d'écoute d'une boucle depuis les réglages
var _essai_ev := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_rng.randomize()
	for e: Array in EVENEMENTS:
		var ev: String = e[0]
		_base[ev] = e[3]
		var noms: Array[String] = []
		var dir := DirAccess.open(DOSSIER + ev)
		if dir != null:
			for d in dir.get_directories():
				noms.append(d)
		noms.sort()
		if SYNTHESES.has(ev):
			noms.append("synthese")
		noms.append("aucun")
		_variantes[ev] = noms
		_choix[ev] = e[2] if noms.has(e[2]) else noms[0]
		_volumes[ev] = 1.0
		compte[ev] = 0
	var cfg := ConfigFile.new()
	if cfg.load(FICHIER) == OK:
		general = cfg.get_value("sons", "general", 1.0)
		for ev: String in _choix:
			var v: String = cfg.get_value("variantes", ev, _choix[ev])
			if (_variantes[ev] as Array).has(v):
				_choix[ev] = v
			_volumes[ev] = cfg.get_value("volumes", ev, 1.0)
	for i in 14:
		var p := AudioStreamPlayer3D.new()
		p.unit_size = 3.0
		p.max_distance = 70.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_voix3d.append(p)
	for i in 6:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_voix.append(p)
	for ev: String in BOUCLES:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_boucles[ev] = p
		_forces[ev] = 0.0
	# Plusieurs sons forts en même temps ne doivent pas saturer.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())
	_appliquer_general()


# --- Jouer ---

## Joue un événement. Avec une position, le son vient de cet endroit et les murs l'étouffent ;
## sans position, il est dans la tête du joueur. "gain" en dB s'ajoute au volume réglé.
func jouer(ev: String, position: Variant = null, gain := 0.0) -> void:
	if not _choix.has(ev):
		return
	compte[ev] += 1
	joue.emit(ev, position)
	var flux := _un_flux(ev)
	if flux == null:
		return
	var db: float = float(_base[ev]) + gain + linear_to_db(maxf(float(_volumes[ev]), 0.0001))
	var hauteur := _rng.randf_range(0.94, 1.06)
	if position == null:
		var p := _libre(_voix)
		p.stream = flux
		p.volume_db = db
		p.pitch_scale = hauteur
		p.play()
		return
	var p3: AudioStreamPlayer3D = _libre(_voix3d)
	var ou: Vector3 = position
	p3.global_position = ou
	p3.stream = flux
	p3.pitch_scale = hauteur
	# Un mur entre la source et l'oreille : plus sourd et moins fort.
	var cam := get_viewport().get_camera_3d()
	var cache := false
	if cam != null and Net.world != null and cam.global_position.distance_to(ou) > 1.0:
		cache = not Net.world.line_clear(cam.global_position, ou)
	p3.volume_db = db - (9.0 if cache else 0.0)
	p3.attenuation_filter_cutoff_hz = 1300.0 if cache else 20500.0
	p3.play()


## Règle la force d'un son continu (souffle, cœur, vent) : 0 l'arrête, 1 le joue plein.
func boucle(ev: String, force: float) -> void:
	_forces[ev] = clampf(force, 0.0, 1.0)


func _process(delta: float) -> void:
	_essai = maxf(0.0, _essai - delta)
	for ev: String in BOUCLES:
		var p: AudioStreamPlayer = _boucles[ev]
		var force: float = _forces[ev]
		if _essai > 0.0 and _essai_ev == ev:
			force = 1.0
		if force <= 0.01:
			if p.playing:
				p.stop()
			continue
		var cle: String = ev + "/" + _choix[ev]
		if p.get_meta("cle", "") != cle or not p.playing:
			var flux := _un_flux(ev)
			if flux == null:
				p.stop()
				p.set_meta("cle", cle)
				continue
			p.stream = flux
			p.set_meta("cle", cle)
			p.play()
		p.volume_db = float(_base[ev]) + linear_to_db(maxf(float(_volumes[ev]) * force, 0.0001))


func _libre(voix: Array) -> Node:
	for p in voix:
		if not p.playing:
			return p
	return voix[_rng.randi() % voix.size()]


func _un_flux(ev: String) -> AudioStream:
	var variante: String = _choix[ev]
	if variante == "aucun":
		return null
	var cle := ev + "/" + variante
	if not _flux.has(cle):
		_flux[cle] = _charger(ev, variante)
	var liste: Array = _flux[cle]
	if liste.is_empty():
		return null
	return liste[_rng.randi() % liste.size()]


func _charger(ev: String, variante: String) -> Array:
	var en_boucle := BOUCLES.has(ev)
	if variante == "synthese":
		return _synthese(ev)
	var liste := []
	var chemin := DOSSIER + ev + "/" + variante + "/"
	var dir := DirAccess.open(chemin)
	if dir == null:
		return liste
	var fichiers := dir.get_files()
	fichiers.sort()
	for f in fichiers:
		if not f.ends_with(".ogg"):
			continue
		var flux := AudioStreamOggVorbis.load_from_file(chemin + f)
		if flux != null:
			flux.loop = en_boucle
			liste.append(flux)
	return liste


# --- Où marche-t-on ---

## L'événement de pas qui correspond au sol sous ce point.
func pas_ici(pos: Vector3) -> String:
	if Decor._dans_maison(pos.x, pos.z, 0.0):
		return "pas_bois"
	if Decor.detaille(pos.x, pos.z) and Decor.masques(pos.x, pos.z).r > 0.5:
		return "pas_route"
	return "pas_herbe"


## Vrai si ce point est à l'intérieur d'une maison (le vent s'y entend moins).
func a_l_interieur(pos: Vector3) -> bool:
	return Decor._dans_maison(pos.x, pos.z, 0.0)


# --- Réglages ---

func variantes(ev: String) -> Array:
	return _variantes[ev]


func choix(ev: String) -> String:
	return _choix[ev]


func volume(ev: String) -> float:
	return _volumes[ev]


func choisir(ev: String, variante: String) -> void:
	_choix[ev] = variante
	_enregistrer()


func regler_volume(ev: String, valeur: float) -> void:
	_volumes[ev] = valeur
	_enregistrer()


func regler_general(valeur: float) -> void:
	general = valeur
	_appliquer_general()
	_enregistrer()


## Fait entendre un événement depuis la fenêtre de réglage.
func ecouter(ev: String) -> void:
	if BOUCLES.has(ev):
		_essai = 4.0
		_essai_ev = ev
	else:
		jouer(ev)


func _appliquer_general() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(general, 0.0001)))


func _enregistrer() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("sons", "general", general)
	for ev: String in _choix:
		cfg.set_value("variantes", ev, _choix[ev])
		cfg.set_value("volumes", ev, _volumes[ev])
	cfg.save(FICHIER)
	reglages_changes.emit()


# --- Sons fabriqués par le code ---

func _synthese(ev: String) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = hash(ev)
	match ev:
		"pas_route":
			return [_pas(r, 0.09, 0.35, 0.0), _pas(r, 0.1, 0.3, 0.0), _pas(r, 0.085, 0.4, 0.0)]
		"pas_herbe":
			return [_pas(r, 0.16, 0.75, 0.0), _pas(r, 0.18, 0.7, 0.0), _pas(r, 0.15, 0.8, 0.0)]
		"pas_bois":
			return [_pas(r, 0.12, 0.2, 0.7), _pas(r, 0.13, 0.2, 0.6), _pas(r, 0.11, 0.25, 0.8)]
		"coup_vide":
			return [_souffle_bref(r, 0.16), _souffle_bref(r, 0.2)]
		"coup_porte":
			return [_choc(r, 70.0), _choc(r, 90.0)]
		"coeur":
			return [_coeur()]
		"souffle":
			return [_respiration(r)]
		"vent":
			return [_vent(r)]
	return []


func _onde(echantillons: PackedFloat32Array, boucle_de_son := false) -> AudioStreamWAV:
	var octets := PackedByteArray()
	octets.resize(echantillons.size() * 2)
	for i in echantillons.size():
		octets.encode_s16(i * 2, int(clampf(echantillons[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = FREQ
	w.stereo = false
	w.data = octets
	if boucle_de_son:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = echantillons.size()
	return w


## Un pas : un souffle de bruit bref. "clair" : part du bruit laissée aiguë (herbe, gravier) ;
## "creux" : résonance grave d'un plancher.
func _pas(r: RandomNumberGenerator, duree: float, clair: float, creux: float) -> AudioStreamWAV:
	var n := int(duree * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var bas := 0.0
	for i in n:
		var t := float(i) / float(n)
		var bruit := r.randf_range(-1.0, 1.0)
		bas = lerpf(bas, bruit, 0.12)
		var env := pow(1.0 - t, 2.5) * minf(1.0, t * 40.0)
		var v := lerpf(bas * 2.2, bruit, clair) * env
		v += sin(TAU * 95.0 * float(i) / FREQ) * creux * pow(1.0 - t, 4.0)
		s[i] = v * 0.8
	return _onde(s)


func _souffle_bref(r: RandomNumberGenerator, duree: float) -> AudioStreamWAV:
	var n := int(duree * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var bas := 0.0
	for i in n:
		var t := float(i) / float(n)
		bas = lerpf(bas, r.randf_range(-1.0, 1.0), lerpf(0.08, 0.5, sin(t * PI)))
		s[i] = bas * sin(t * PI) * 1.4
	return _onde(s)


func _choc(r: RandomNumberGenerator, grave: float) -> AudioStreamWAV:
	var n := int(0.22 * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / float(n)
		var v := sin(TAU * grave * (1.0 - 0.4 * t) * float(i) / FREQ) * pow(1.0 - t, 3.0)
		v += r.randf_range(-1.0, 1.0) * pow(1.0 - t, 14.0) * 0.7
		s[i] = v * 0.9
	return _onde(s)


func _coeur() -> AudioStreamWAV:
	var n := int(1.0 * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / FREQ
		var v := 0.0
		for depart: Array in [[0.0, 1.0, 55.0], [0.28, 0.7, 68.0]]:
			var d: float = t - float(depart[0])
			if d >= 0.0:
				v += sin(TAU * float(depart[2]) * d) * exp(-d * 22.0) * float(depart[1])
		s[i] = v * 0.9
	return _onde(s, true)


func _respiration(r: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(1.6 * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var bas := 0.0
	for i in n:
		var t := float(i) / float(n)
		# Une inspiration (courte, plus claire) puis une expiration (plus longue, plus sourde).
		var inspire := maxf(0.0, sin(clampf(t / 0.4, 0.0, 1.0) * PI))
		var expire := maxf(0.0, sin(clampf((t - 0.45) / 0.5, 0.0, 1.0) * PI))
		bas = lerpf(bas, r.randf_range(-1.0, 1.0), 0.35 if t < 0.42 else 0.18)
		s[i] = bas * (inspire * 0.7 + expire) * 0.9
	return _onde(s, true)


func _vent(r: RandomNumberGenerator) -> AudioStreamWAV:
	var n := int(8.0 * FREQ)
	var s := PackedFloat32Array()
	s.resize(n)
	var bas := 0.0
	var tres_bas := 0.0
	for i in n:
		var t := float(i) / float(n)
		# Des rafales lentes, dont la période tombe juste sur la boucle.
		var rafale := 0.55 + 0.3 * sin(TAU * t) + 0.15 * sin(TAU * 3.0 * t + 1.0)
		var bruit := r.randf_range(-1.0, 1.0)
		bas = lerpf(bas, bruit, 0.02 + 0.03 * rafale)
		tres_bas = lerpf(tres_bas, bruit, 0.004)
		s[i] = (bas * 2.5 + tres_bas * 5.0) * rafale * 0.5
	# Fondu enchaîné entre la fin et le début, pour que la boucle ne claque pas.
	var fondu := int(0.3 * FREQ)
	for i in fondu:
		var k := float(i) / float(fondu)
		s[i] = lerpf(s[n - fondu + i], s[i], k)
	s.resize(n - fondu)
	return _onde(s, true)
