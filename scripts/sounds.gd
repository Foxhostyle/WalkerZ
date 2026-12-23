extends Node
## Les sons du jeu. La plupart sont fabriqués par le code ; ceux qui ont des fichiers dans sons/
## (pas, coups, râles, portes, verre…) sont des enregistrements libres, lus à la place.
##
## Chaque son est calculé échantillon par échantillon (bruit filtré, sinus, dent de
## scie, enveloppes) la première fois qu'on le demande, puis gardé en mémoire.
## Format : 16 bits mono à 22050 Hz.
##
##   play("pas", position)      son placé dans l'espace (réserve de lecteurs 3D)
##   play("craft_ok")           son non spatialisé (interface, sons du joueur)
##   loop("pluie", true, -6.0)  ambiance en boucle ; loop("pluie", false) l'arrête
##
## Un nom inconnu ne fait rien. Ce fichier ne décide de rien dans la partie : il
## ne fait que jouer ce qu'on lui demande, chez le joueur qui l'appelle.

const RATE := 22050
const Layout := preload("res://scripts/layout.gd")
const POOL_3D := 16
const POOL_FLAT := 8
const POOL_PAS := 8          # les pas des autres ont leurs lecteurs : une foule ne coupe pas les autres sons
const PEAK := 0.8

## Sons en boucle : durée exacte et fondu enchaîné entre la fin et le début.
const LOOPS: Array[String] = ["pluie", "vent", "feu", "moteur", "nuit", "riviere"]

## Tous les noms connus.
const NAMES: Array[String] = [
	"pas", "pas_route", "pas_herbe", "pas_feuilles", "pas_eau", "riviere", "frappe_air", "coup", "chute",
	"rale", "grogne_zombie", "cri", "toux", "vomit",
	"aboie", "grogne_chien", "couine", "miaule",
	"croasse", "chevreuil", "couine_rat", "envol",
	"porte", "porte_cogne", "porte_casse", "vitre", "vitre_cogne",
	"explosion", "avion", "sirene", "radio", "tinte",
	"mange", "boit", "robinet", "ramasse", "tissu",
	"craft_frotte", "craft_frappe", "craft_tourne", "craft_taille", "craft_ok",
	"morsure", "battement", "essouffle", "page",
	"tir", "alarme", "clic", "demarreur",
	"pluie", "vent", "feu", "moteur", "nuit",
]

## Niveau de crête des sons qui doivent rester discrets (les autres : PEAK).
const QUIET := {
	"pas": 0.5, "pas_route": 0.5, "pas_herbe": 0.4, "pas_feuilles": 0.45, "pas_eau": 0.5, "riviere": 0.4, "ramasse": 0.35, "tissu": 0.4, "page": 0.4,
	"frappe_air": 0.5, "craft_frotte": 0.5, "craft_tourne": 0.5, "craft_taille": 0.5,
	"craft_ok": 0.6, "couine_rat": 0.35, "envol": 0.5, "mange": 0.5, "boit": 0.5, "robinet": 0.5, "battement": 0.7, "essouffle": 0.4, "clic": 0.4, "demarreur": 0.7,
	"pluie": 0.5, "vent": 0.5, "feu": 0.5, "moteur": 0.6, "nuit": 0.15,
}

## Jusqu'où (m) s'entendent les sons qui portent loin, et leur force : la distance où ils n'ont encore rien perdu.
const PORTEES := {
	"explosion": [2500.0, 90.0], "avion": [2500.0, 120.0], "sirene": [1500.0, 80.0], "tir": [700.0, 30.0], "alarme": [300.0, 18.0],
	"vitre": [110.0, 7.0], "porte_casse": [130.0, 8.0], "cri": [160.0, 10.0], "craft_frappe": [90.0, 6.0], "demarreur": [90.0, 6.0],
	"porte_cogne": [80.0, 6.0], "aboie": [140.0, 9.0], "chevreuil": [250.0, 14.0], "croasse": [150.0, 9.0],
}
const SON := 340.0           # vitesse du son (m/s) : un coup de feu lointain arrive après son éclair

var _cache := {}
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _pool_pas: Array[AudioStreamPlayer3D] = []
var _pool_flat: Array[AudioStreamPlayer] = []
var _next_3d := 0
var _next_flat := 0
var _loop_players := {}
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_bus()
	(load("res://scripts/reglages.gd") as Script).appliquer()
	for i in POOL_3D:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effets"
		p.unit_size = 6.0
		p.max_distance = 70.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool_3d.append(p)
	for i in POOL_PAS:
		var p := AudioStreamPlayer3D.new()
		p.bus = &"Effets"
		p.unit_size = 4.0
		p.max_distance = 25.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_pool_pas.append(p)
	for i in POOL_FLAT:
		var p := AudioStreamPlayer.new()
		p.bus = &"Effets"
		add_child(p)
		_pool_flat.append(p)


## Joue un son une fois. `pos` : un Vector3 pour le placer dans l'espace, sinon null.
func play(sound: String, pos: Variant = null, volume_db := 0.0, retarde := false) -> void:
	var volume_db_recu := volume_db
	var stream: AudioStream = _enregistre(sound)
	if stream != null:
		volume_db += linear_to_db(float(QUIET.get(sound, PEAK)) / PEAK) + float(NIVEAUX.get(sound, 0.0))
	else:
		stream = _get_stream(sound)
	if stream == null:
		return
	var pitch := randf_range(0.92, 1.08)
	if pos is Vector3:
		if _pool_3d.is_empty():
			return
		var portee: Array = PORTEES.get(sound, [70.0, 6.0])
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var loin := cam.global_position.distance_to(pos)
			if loin > float(portee[0]):
				return    # trop loin : inutile de prendre un lecteur
			if loin > 60.0 and not retarde:
				get_tree().create_timer(loin / SON).timeout.connect(func() -> void: play(sound, pos, volume_db_recu, true))
				return
		var p3 := _pick_3d()
		p3.max_distance = float(portee[0])
		p3.unit_size = float(portee[1])
		p3.stream = stream
		p3.volume_db = volume_db
		p3.pitch_scale = pitch
		p3.position = pos
		p3.bus = &"Etouffe" if _derriere_un_mur(pos) else &"Effets"
		p3.play()
	else:
		if _pool_flat.is_empty():
			return
		var p := _pick_flat()
		p.stream = stream
		p.volume_db = volume_db
		p.pitch_scale = pitch
		p.play()


# ─── Mixage ──────────────────────────────────────────────────────────────────
#
# Master
#  ├─ Ambiance : les boucles (pluie, vent, moteur…)
#  └─ Effets   : tout le reste, avec l'écho de la pièce quand on est à l'intérieur
#      └─ Etouffe : ce qu'un mur sépare de nous, sans ses aigus

static func _bus() -> void:
	for b: Array in [["Ambiance", "Master"], ["Effets", "Master"], ["Etouffe", "Effets"]]:
		if AudioServer.get_bus_index(b[0]) >= 0:
			continue
		var i := AudioServer.bus_count
		AudioServer.add_bus(i)
		AudioServer.set_bus_name(i, b[0])
		AudioServer.set_bus_send(i, b[1])
		if b[0] == "Effets":
			var echo := AudioEffectReverb.new()
			echo.room_size = 0.35
			echo.damping = 0.7
			echo.spread = 0.6
			echo.hipass = 0.2
			echo.dry = 1.0
			echo.wet = 0.0
			AudioServer.add_bus_effect(i, echo)
		elif b[0] == "Etouffe":
			var filtre := AudioEffectLowPassFilter.new()
			filtre.cutoff_hz = 900.0
			AudioServer.add_bus_effect(i, filtre)
	var limite := false
	for k in AudioServer.get_bus_effect_count(0):
		limite = limite or AudioServer.get_bus_effect(0, k) is AudioEffectHardLimiter
	if not limite:
		AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new())    # une foule qui râle ne sature pas


var _dedans := 0.0          # de 0 (dehors) à 1 (dans une pièce), lissé

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	_dans_quoi -= delta
	if _dans_quoi <= 0.0:
		_dans_quoi = 0.25
		_piece = not Layout.building_at(cam.global_position).is_empty()
	var avant := _dedans
	_dedans = move_toward(_dedans, 1.0 if _piece else 0.0, delta * 2.0)
	if avant != _dedans:
		var i := AudioServer.get_bus_index("Effets")
		if i >= 0 and AudioServer.get_bus_effect_count(i) > 0:
			(AudioServer.get_bus_effect(i, 0) as AudioEffectReverb).wet = 0.16 * _dedans

var _dans_quoi := 0.0
var _piece := false


## Vrai si un mur (ou une porte fermée) se dresse entre nous et ce bruit.
func _derriere_un_mur(pos: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	var monde := get_parent()
	if cam == null or monde == null or not monde.has_method("line_clear"):
		return false
	var vers := pos + Vector3(0, 0.6, 0) - cam.global_position
	var l := vers.length()
	# On s'arrête un peu avant : le bruit d'une porte ou d'une vitre naît dans le mur lui-même.
	return l > 1.5 and not monde.line_clear(cam.global_position, cam.global_position + vers * ((l - 0.7) / l))


## Un pas de quelqu'un d'autre. Quand tous les lecteurs de pas sont pris, il ne s'entend pas.
func play_step(sound: String, pos: Vector3, volume_db: float) -> void:
	for p in _pool_pas:
		if p.playing:
			continue
		var stream: AudioStream = _enregistre(sound)
		if stream != null:
			volume_db += linear_to_db(float(QUIET.get(sound, PEAK)) / PEAK)
		else:
			stream = _get_stream(sound)
		p.stream = stream
		p.volume_db = volume_db
		p.pitch_scale = randf_range(0.88, 1.05)
		p.position = pos
		p.bus = &"Etouffe" if _derriere_un_mur(pos) else &"Effets"
		p.play()
		return


## Démarre ou arrête un son en boucle, non spatialisé. Le rappeler alors qu'il
## tourne déjà ne fait qu'ajuster le volume.
func loop(sound: String, on: bool, volume_db := 0.0) -> void:
	var player: AudioStreamPlayer = _loop_players.get(sound)
	if not on:
		if player != null:
			player.stop()
		return
	if player == null:
		var stream := _get_loop_stream(sound)
		if stream == null or not is_inside_tree():
			return
		player = AudioStreamPlayer.new()
		player.bus = &"Ambiance"
		player.stream = stream
		add_child(player)
		_loop_players[sound] = player
	player.volume_db = volume_db
	if not player.playing:
		player.play()


func has_sound(sound: String) -> bool:
	return NAMES.has(sound) or not _fichiers(sound).is_empty()


# ─── Sons enregistrés ────────────────────────────────────────────────────────
#
# Un son dont le dossier sons/ contient des fichiers « nom_1.ogg », « nom_2.ogg »… est joué à
# partir d'eux (un au hasard, jamais deux fois le même de suite) à la place du son calculé.
# Provenance et licences : sons/LISEZMOI.md. Option --sans-sons : tout est calculé, comme avant.

const DOSSIER := "res://sons/"
## Réglage de niveau (dB) de certains sons enregistrés, tous ramenés au même volume à la conversion.
const NIVEAUX := {"rale": -4.0, "grogne_zombie": -2.0, "porte": -6.0, "coup": 2.0, "vitre": 2.0, "porte_casse": 2.0}

var _enregistres := {}     # nom -> Array[AudioStream] ([] : aucun fichier)
var _dernier := {}         # nom -> rang du dernier fichier joué


func _fichiers(sound: String) -> Array:
	if _enregistres.has(sound):
		return _enregistres[sound]
	var liste: Array = []
	var net := get_node_or_null("/root/Net")
	if net == null or not net.options.has("sans-sons"):
		var i := 1
		while FileAccess.file_exists("%s%s_%d.ogg" % [DOSSIER, sound, i]):
			var flux := AudioStreamOggVorbis.load_from_file("%s%s_%d.ogg" % [DOSSIER, sound, i])
			if flux != null:
				liste.append(flux)
			i += 1
	_enregistres[sound] = liste
	return liste


func _enregistre(sound: String) -> AudioStream:
	var liste := _fichiers(sound)
	if liste.is_empty():
		return null
	var k := randi() % liste.size()
	if liste.size() > 1 and k == int(_dernier.get(sound, -1)):
		k = (k + 1) % liste.size()
	_dernier[sound] = k
	return liste[k]


# ─── Lecteurs ────────────────────────────────────────────────────────────────

## Un lecteur libre s'il y en a un, sinon le plus anciennement utilisé.
func _pick_3d() -> AudioStreamPlayer3D:
	for i in _pool_3d.size():
		var p := _pool_3d[(_next_3d + i) % _pool_3d.size()]
		if not p.playing:
			_next_3d = (_next_3d + i + 1) % _pool_3d.size()
			return p
	var busy := _pool_3d[_next_3d]
	_next_3d = (_next_3d + 1) % _pool_3d.size()
	return busy


func _pick_flat() -> AudioStreamPlayer:
	for i in _pool_flat.size():
		var p := _pool_flat[(_next_flat + i) % _pool_flat.size()]
		if not p.playing:
			_next_flat = (_next_flat + i + 1) % _pool_flat.size()
			return p
	var busy := _pool_flat[_next_flat]
	_next_flat = (_next_flat + 1) % _pool_flat.size()
	return busy


# ─── Cache et fabrication des flux ───────────────────────────────────────────

func _get_stream(sound: String) -> AudioStreamWAV:
	if _cache.has(sound):
		return _cache[sound]
	if not NAMES.has(sound):
		return null
	_rng.seed = hash(sound)
	var buf := _build(sound)
	if buf.is_empty():
		return null
	_normalize(buf, QUIET.get(sound, PEAK))
	var stream := _to_stream(buf, LOOPS.has(sound))
	_cache[sound] = stream
	return stream


## Version bouclée d'un son : le flux lui-même pour les ambiances, une copie
## bouclée pour un son ponctuel qu'on demanderait en boucle.
func _get_loop_stream(sound: String) -> AudioStreamWAV:
	var stream := _get_stream(sound)
	if stream == null or LOOPS.has(sound):
		return stream
	var key := sound + "#boucle"
	if not _cache.has(key):
		var copy: AudioStreamWAV = stream.duplicate()
		copy.loop_mode = AudioStreamWAV.LOOP_FORWARD
		copy.loop_begin = 0
		copy.loop_end = copy.data.size() / 2
		_cache[key] = copy
	return _cache[key]


func _to_stream(buf: PackedFloat32Array, looped: bool) -> AudioStreamWAV:
	var n := buf.size()
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(buf[i], -1.0, 1.0) * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.stereo = false
	stream.data = bytes
	if looped:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = n
	return stream


# ─── Outils de synthèse ──────────────────────────────────────────────────────

func _n(seconds: float) -> int:
	return maxi(1, int(seconds * RATE))


func _silence(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(_n(seconds))
	return b


## Bruit blanc entre -1 et 1.
func _white(seconds: float) -> PackedFloat32Array:
	var n := _n(seconds)
	var b := PackedFloat32Array()
	b.resize(n)
	for i in n:
		b[i] = _rng.randf() * 2.0 - 1.0
	return b


func _pole(hz: float) -> float:
	return 1.0 - exp(-TAU * hz / RATE)


## Passe-bas à un pôle, sur place.
func _lowpass(b: PackedFloat32Array, hz: float) -> void:
	var a := _pole(hz)
	var y := 0.0
	for i in b.size():
		y += a * (b[i] - y)
		b[i] = y


## Passe-haut à un pôle, sur place.
func _highpass(b: PackedFloat32Array, hz: float) -> void:
	var a := _pole(hz)
	var y := 0.0
	for i in b.size():
		y += a * (b[i] - y)
		b[i] -= y


## Passe-bande : passe-haut à `lo` puis passe-bas à `hi`, en une seule passe.
func _bandpass(b: PackedFloat32Array, lo: float, hi: float) -> void:
	var a_lo := _pole(lo)
	var a_hi := _pole(hi)
	var y_lo := 0.0
	var y_hi := 0.0
	for i in b.size():
		var x := b[i]
		y_lo += a_lo * (x - y_lo)
		y_hi += a_hi * (x - y_lo - y_hi)
		b[i] = y_hi


## Bruit filtré. `lo` = 0 : passe-bas seul ; `hi` = 0 : passe-haut seul.
func _noise(seconds: float, lo: float, hi: float) -> PackedFloat32Array:
	var b := _white(seconds)
	if lo <= 0.0:
		_lowpass(b, hi)
	elif hi <= 0.0:
		_highpass(b, lo)
	else:
		_bandpass(b, lo, hi)
	return b


## Oscillateur dont la fréquence suit une liste de points répartis sur la durée
## (balayage, glissando). `saw` : dent de scie au lieu d'un sinus. Vibrato en option.
func _tone(seconds: float, freqs: Array[float], saw := false, vib_hz := 0.0, vib_depth := 0.0) -> PackedFloat32Array:
	var n := _n(seconds)
	var b := PackedFloat32Array()
	b.resize(n)
	var last := freqs.size() - 1
	var step := float(last) / float(n)
	var vib_step := TAU * vib_hz / RATE
	var phase := _rng.randf()
	for i in n:
		var f: float = freqs[0]
		if last > 0:
			var at := i * step
			var k := mini(int(at), last - 1)
			f = lerpf(freqs[k], freqs[k + 1], at - k)
		if vib_depth > 0.0:
			f *= 1.0 + vib_depth * sin(i * vib_step)
		phase += f / RATE
		if saw:
			b[i] = 2.0 * (phase - floorf(phase)) - 1.0
		else:
			b[i] = sin(TAU * phase)
	return b


## Enveloppe de percussion : attaque linéaire puis chute exponentielle
## (`sharp` grand = chute rapide), et retour à zéro garanti à la fin.
func _decay(b: PackedFloat32Array, attack := 0.003, sharp := 1.0) -> void:
	var n := b.size()
	var n_att := maxf(1.0, attack * RATE)
	var k := exp(-6.9 * sharp / n)
	var tail := mini(n, _n(0.008))
	var g := 1.0
	for i in n:
		var amp := g
		if i < n_att:
			amp *= i / n_att
		if i >= n - tail:
			amp *= float(n - 1 - i) / tail
		b[i] *= amp
		g *= k


## Enveloppe en cloche (monte puis redescend). `power` grand = cloche étroite.
func _bump(b: PackedFloat32Array, power := 1.0) -> void:
	var n := b.size()
	var step := PI / n
	for i in n:
		b[i] *= pow(sin(i * step), power)


## Fondus linéaires d'entrée et de sortie.
func _fade(b: PackedFloat32Array, fade_in: float, fade_out: float) -> void:
	var n := b.size()
	var n_in := mini(n, _n(fade_in))
	var n_out := mini(n, _n(fade_out))
	for i in n_in:
		b[i] *= float(i) / n_in
	for i in n_out:
		b[n - 1 - i] *= float(i) / n_out


## Rend le son rauque ou irrégulier : volume modulé par un bruit lent (`hz`).
func _rough(b: PackedFloat32Array, hz: float, depth: float) -> void:
	var a := _pole(hz)
	var scale := depth * 0.7 / (0.577 * sqrt(a / (2.0 - a)))
	var y := 0.0
	for i in b.size():
		y += a * (_rng.randf() * 2.0 - 1.0 - y)
		b[i] *= clampf(1.0 + y * scale, 0.0, 2.0)


## Ajoute `src` dans `dst` à partir de `at` secondes (ce qui dépasse est coupé).
func _mix(dst: PackedFloat32Array, src: PackedFloat32Array, gain := 1.0, at := 0.0) -> void:
	var start := int(at * RATE)
	var count := mini(src.size(), dst.size() - start)
	for i in count:
		dst[start + i] += src[i] * gain


## Ramène la crête au niveau voulu.
func _normalize(b: PackedFloat32Array, peak := PEAK) -> void:
	var top := 0.0
	for v in b:
		top = maxf(top, absf(v))
	if top < 0.00001:
		return
	var g := peak / top
	for i in b.size():
		b[i] *= g


## Rend un son bouclable sans clic : la fin (durée `fade`) est fondue dans le
## début, et le résultat est raccourci d'autant. `equal_power` pour du bruit,
## fondu linéaire pour un son périodique.
func _make_loop(b: PackedFloat32Array, fade: float, equal_power := true) -> PackedFloat32Array:
	var n_fade := mini(_n(fade), b.size() / 2)
	var n := b.size() - n_fade
	for i in n_fade:
		var t := float(i) / n_fade
		if equal_power:
			b[i] = b[i] * sqrt(t) + b[n + i] * sqrt(1.0 - t)
		else:
			b[i] = b[i] * t + b[n + i] * (1.0 - t)
	return b.slice(0, n)


## Coup sourd : sinus grave qui descend, chute rapide.
func _thump(seconds: float, f0: float, f1: float, sharp := 1.5) -> PackedFloat32Array:
	var b := _tone(seconds, [f0, f1])
	_decay(b, 0.002, sharp)
	return b


## Petit éclat de bruit filtré, à chute rapide.
func _click(seconds: float, lo: float, hi: float, sharp := 1.5) -> PackedFloat32Array:
	var b := _noise(seconds, lo, hi)
	_decay(b, 0.001, sharp)
	return b


# ─── Les sons ────────────────────────────────────────────────────────────────

func _build(sound: String) -> PackedFloat32Array:
	match sound:
		"pas", "pas_route":
			var b := _click(0.12, 0.0, 900.0, 2.0)
			_mix(b, _thump(0.1, 95.0, 50.0), 0.8)
			_mix(b, _click(0.02, 1500.0, 4000.0), 0.15)
			return b
		"pas_herbe":
			var b := _noise(0.15, 1200.0, 4500.0)
			_rough(b, 120.0, 0.6)
			_decay(b, 0.02, 1.0)
			_mix(b, _thump(0.1, 80.0, 50.0), 0.25)
			return b
		"pas_feuilles":
			# Feuilles mortes : un froissement sec, fait de petits craquements.
			var b := _noise(0.22, 1800.0, 7000.0)
			_rough(b, 55.0, 1.0)
			_decay(b, 0.015, 0.8)
			for i in 5:
				_mix(b, _click(_rng.randf_range(0.004, 0.012), 2500.0, 8000.0), _rng.randf_range(0.3, 0.8), _rng.randf_range(0.0, 0.15))
			_mix(b, _thump(0.1, 75.0, 45.0), 0.2)
			return b
		"pas_eau":
			# Un pied dans l'eau : clapotis et gouttes qui retombent.
			var b := _noise(0.4, 300.0, 2600.0)
			_rough(b, 22.0, 0.7)
			_decay(b, 0.03, 0.7)
			for i in 6:
				var goutte := _tone(0.03, [_rng.randf_range(900.0, 2200.0)])
				_bump(goutte, 1.0)
				_mix(b, goutte, _rng.randf_range(0.1, 0.3), _rng.randf_range(0.08, 0.34))
			_mix(b, _thump(0.12, 110.0, 60.0), 0.35)
			return b
		"riviere":
			# L'eau qui court sur les galets : un souffle continu, des glouglous par-dessus.
			var b := _noise(4.2, 700.0, 5200.0)
			_rough(b, 5.0, 0.25)
			var grave := _noise(4.2, 120.0, 520.0)
			_rough(grave, 2.3, 0.5)
			_mix(b, grave, 0.6)
			for i in 40:
				var bulle := _tone(_rng.randf_range(0.03, 0.07), [_rng.randf_range(420.0, 1300.0)])
				_bump(bulle, 1.0)
				_mix(b, bulle, _rng.randf_range(0.05, 0.16), _rng.randf_range(0.0, 4.1))
			return _make_loop(b, 0.4)
		"frappe_air":
			var b := _noise(0.25, 500.0, 2200.0)
			_bump(b, 2.5)
			var high := _noise(0.25, 2000.0, 5000.0)
			_bump(high, 5.0)
			_mix(b, high, 0.5)
			return b
		"coup":
			var b := _thump(0.2, 120.0, 45.0, 1.5)
			_mix(b, _click(0.08, 0.0, 600.0, 2.0), 0.7)
			_mix(b, _click(0.03, 300.0, 1800.0), 0.25)
			return b
		"chute":
			var b := _silence(0.5)
			_mix(b, _thump(0.25, 85.0, 35.0), 1.0)
			_mix(b, _click(0.12, 0.0, 450.0), 0.7)
			_mix(b, _thump(0.22, 70.0, 32.0), 0.55, 0.17)
			_mix(b, _click(0.1, 0.0, 350.0), 0.4, 0.17)
			var rustle := _noise(0.4, 600.0, 2500.0)
			_rough(rustle, 20.0, 0.8)
			_decay(rustle, 0.05, 0.8)
			_mix(b, rustle, 0.2, 0.08)
			return b
		"rale":
			var b := _tone(1.2, [70.0, 105.0, 110.0, 85.0, 72.0], true, 5.0, 0.05)
			_lowpass(b, 700.0)
			_rough(b, 35.0, 0.8)
			var breath := _noise(1.2, 300.0, 1400.0)
			_rough(breath, 18.0, 0.7)
			_mix(b, breath, 0.25)
			_bump(b, 0.8)
			return b
		"grogne_zombie":
			var b := _tone(0.5, [95.0, 145.0, 120.0, 85.0], true, 7.0, 0.06)
			_lowpass(b, 1000.0)
			_rough(b, 55.0, 0.9)
			var breath := _noise(0.5, 400.0, 2200.0)
			_rough(breath, 30.0, 0.7)
			_mix(b, breath, 0.3)
			_decay(b, 0.04, 0.6)
			return b
		"cri":
			var path: Array[float] = [600.0, 950.0, 1100.0, 1050.0, 900.0]
			var b := _tone(0.9, path, false, 7.0, 0.035)
			var voice := _tone(0.9, [300.0, 475.0, 550.0, 525.0, 450.0], true, 7.0, 0.035)
			_bandpass(voice, 500.0, 2600.0)
			_mix(b, voice, 1.2)
			_rough(b, 45.0, 0.35)
			var air := _noise(0.9, 1500.0, 4500.0)
			_mix(b, air, 0.06)
			_fade(b, 0.04, 0.3)
			return b
		"toux":
			var b := _silence(0.6)
			for at: float in [0.0, 0.3]:
				var burst := _noise(0.24, 350.0, 2400.0)
				_rough(burst, 60.0, 0.7)
				_decay(burst, 0.008, 1.0)
				_mix(b, burst, 1.0 if at == 0.0 else 0.8, at)
				_mix(b, _thump(0.1, 160.0, 90.0), 0.4, at)
			return b
		"vomit":
			var b := _noise(0.8, 0.0, 700.0)
			_rough(b, 14.0, 1.0)
			var throat := _tone(0.8, [140.0, 110.0, 90.0, 70.0], true, 11.0, 0.12)
			_lowpass(throat, 500.0)
			_rough(throat, 25.0, 0.8)
			_mix(b, throat, 0.25)
			var splash := _noise(0.45, 800.0, 3500.0)
			_rough(splash, 40.0, 0.9)
			_decay(splash, 0.1, 0.7)
			_mix(b, splash, 0.12, 0.3)
			_fade(b, 0.06, 0.25)
			return b
		"aboie":
			var b := _silence(0.5)
			for at: float in [0.0, 0.27]:
				var bark := _tone(0.17, [330.0, 460.0, 380.0, 250.0], true)
				_lowpass(bark, 1800.0)
				_rough(bark, 90.0, 0.6)
				var rasp := _noise(0.17, 500.0, 2600.0)
				_mix(bark, rasp, 0.2)
				_decay(bark, 0.012, 0.6)
				_mix(b, bark, 1.0 if at == 0.0 else 0.85, at)
			return b
		"grogne_chien":
			var b := _tone(0.9, [80.0, 90.0, 84.0, 76.0], true, 3.0, 0.04)
			_lowpass(b, 550.0)
			_rough(b, 28.0, 1.0)
			var rasp := _noise(0.9, 200.0, 900.0)
			_rough(rasp, 28.0, 0.9)
			_mix(b, rasp, 0.2)
			_bump(b, 0.7)
			return b
		"couine":
			var path: Array[float] = [1250.0, 1700.0, 1550.0, 1100.0]
			var b := _tone(0.5, path, false, 9.0, 0.03)
			var over := _tone(0.5, [2500.0, 3400.0, 3100.0, 2200.0], false, 9.0, 0.03)
			_mix(b, over, 0.2)
			_mix(b, _noise(0.5, 1500.0, 4000.0), 0.04)
			_bump(b, 0.9)
			return b
		"croasse":
			# Deux ou trois « croa » rauques : une voix nasale, cassée, qui porte loin.
			var b := _silence(1.1)
			for k in 3:
				var cri := _tone(0.24, [620.0, 560.0, 470.0], true, 30.0, 0.05)
				_bandpass(cri, 700.0, 2600.0)
				_rough(cri, 60.0, 1.0)
				var gorge := _noise(0.24, 900.0, 3000.0)
				_rough(gorge, 60.0, 0.9)
				_mix(cri, gorge, 0.35)
				_bump(cri, 0.8)
				_mix(b, cri, 1.0 - 0.15 * k, 0.33 * k)
			return b
		"chevreuil":
			# L'aboiement d'alarme du chevreuil : un « bô » rauque, sec, grave, répété.
			var b := _silence(1.0)
			for at: float in [0.0, 0.55]:
				var cri := _tone(0.22, [260.0, 310.0, 200.0], true)
				_lowpass(cri, 1400.0)
				_rough(cri, 45.0, 0.9)
				_mix(cri, _noise(0.22, 300.0, 1800.0), 0.35)
				_decay(cri, 0.02, 0.5)
				_mix(b, cri, 1.0, at)
			return b
		"couine_rat":
			var b := _silence(0.35)
			for at: float in [0.0, 0.14]:
				var cri := _tone(0.09, [3200.0, 4200.0, 3600.0], false, 40.0, 0.05)
				_bump(cri, 1.0)
				_mix(b, cri, 0.9, at)
			return b
		"envol":
			# Des battements d'ailes qui s'éloignent : des souffles brefs, de plus en plus faibles.
			var b := _silence(0.9)
			for k in 6:
				var aile := _noise(0.08, 250.0, 1800.0)
				_decay(aile, 0.01, 0.8)
				_mix(b, aile, 1.0 - 0.13 * k, 0.12 * k)
			return b
		"miaule":
			var path: Array[float] = [500.0, 800.0, 780.0, 450.0]
			var b := _tone(0.7, path, false, 6.0, 0.02)
			var nasal := _tone(0.7, path, true, 6.0, 0.02)
			_bandpass(nasal, 900.0, 2800.0)
			_mix(b, nasal, 0.8)
			_bump(b, 0.8)
			return b
		"porte":
			var b := _silence(0.4)
			var creak := _tone(0.26, [280.0, 390.0, 430.0], true, 13.0, 0.05)
			_bandpass(creak, 500.0, 2600.0)
			_rough(creak, 70.0, 1.0)
			_bump(creak, 1.0)
			_mix(b, creak, 0.35)
			_mix(b, _click(0.1, 0.0, 1600.0, 1.5), 1.0, 0.28)
			_mix(b, _thump(0.1, 160.0, 90.0), 0.7, 0.28)
			return b
		"porte_cogne":
			var b := _thump(0.3, 100.0, 55.0, 1.2)
			_mix(b, _click(0.12, 0.0, 380.0, 1.5), 0.8)
			var wood := _tone(0.2, [215.0, 205.0])
			_decay(wood, 0.002, 1.5)
			_mix(b, wood, 0.3)
			return b
		"porte_casse":
			var b := _silence(0.7)
			_mix(b, _click(0.3, 250.0, 4000.0, 1.0), 1.0)
			_mix(b, _thump(0.3, 110.0, 45.0), 0.9)
			for i in 9:
				var splinter := _click(_rng.randf_range(0.015, 0.05), 1200.0, 6000.0)
				_mix(b, splinter, _rng.randf_range(0.25, 0.7), _rng.randf_range(0.03, 0.5))
			var rattle := _noise(0.6, 150.0, 1200.0)
			_rough(rattle, 25.0, 1.0)
			_decay(rattle, 0.02, 0.7)
			_mix(b, rattle, 0.35, 0.08)
			return b
		"vitre":
			# Une vitre qui vole en éclats : un claquement sec, puis la pluie de verre.
			var b := _silence(1.0)
			_mix(b, _click(0.09, 2200.0, 9000.0, 1.0), 1.0)
			_mix(b, _thump(0.12, 240.0, 120.0), 0.5)
			for i in 18:
				var eclat := _click(_rng.randf_range(0.01, 0.04), 3000.0, 11000.0)
				_mix(b, eclat, _rng.randf_range(0.2, 0.7), _rng.randf_range(0.03, 0.85))
			return b
		"vitre_cogne":
			var b := _thump(0.25, 190.0, 95.0, 1.2)
			_mix(b, _click(0.05, 1500.0, 5000.0), 0.35)
			return b
		"explosion":
			var b := _noise(3.5, 0.0, 130.0)
			_rough(b, 6.0, 0.5)
			_decay(b, 0.01, 0.7)
			var body := _noise(1.6, 0.0, 600.0)
			_decay(body, 0.004, 1.0)
			_mix(b, body, 0.25)
			_mix(b, _click(0.12, 0.0, 5000.0, 1.2), 0.2)
			_mix(b, _thump(1.2, 60.0, 28.0, 1.0), 0.35)
			return b
		"avion":
			# Deux moteurs légèrement désaccordés (battement), hauteur qui baisse
			# au passage, volume en cloche.
			var b := _tone(6.0, [96.0, 97.0, 92.0, 80.0, 78.0], true)
			_mix(b, _tone(6.0, [99.0, 100.0, 95.0, 82.5, 80.5], true), 0.9)
			_lowpass(b, 420.0)
			var air := _noise(6.0, 0.0, 260.0)
			_mix(b, air, 0.25)
			_bump(b, 1.6)
			return b
		"tir":
			# Un coup de feu : le claquement, le souffle grave, puis l'écho qui roule.
			var b := _silence(1.3)
			_mix(b, _click(0.05, 600.0, 7000.0, 0.8), 1.0)
			_mix(b, _thump(0.25, 160.0, 40.0), 1.0)
			var echo := _noise(1.2, 120.0, 1800.0)
			_decay(echo, 0.01, 1.6)
			_mix(b, echo, 0.45, 0.03)
			return b
		"alarme":
			# Deux tons qui alternent, une seconde et demie : l'hôte la relance tant qu'elle sonne.
			var b := _silence(1.5)
			for i in 6:
				var ton := _tone(0.22, [1250.0 if i % 2 == 0 else 950.0], true)
				_fade(ton, 0.01, 0.02)
				_mix(b, ton, 0.8, 0.25 * float(i))
			_lowpass(b, 3500.0)
			return b
		"clic":
			# Le chien qui tombe à vide, une clé qui tourne, une culasse qu'on ramène.
			var b := _silence(0.16)
			_mix(b, _click(0.02, 1500.0, 6000.0), 1.0)
			_mix(b, _click(0.03, 500.0, 2500.0), 0.6, 0.07)
			return b
		"demarreur":
			# Le démarreur qui entraîne le moteur : un grognement haché.
			var b := _tone(1.0, [70.0, 78.0, 74.0, 82.0], true)
			_rough(b, 11.0, 1.0)
			_lowpass(b, 900.0)
			var grince := _noise(1.0, 400.0, 2400.0)
			_rough(grince, 11.0, 1.0)
			_mix(b, grince, 0.15)
			_fade(b, 0.03, 0.15)
			return b
		"sirene":
			var path: Array[float] = [300.0, 500.0, 590.0, 600.0, 600.0, 560.0, 430.0, 300.0]
			var b := _tone(9.0, path, true)
			_lowpass(b, 1500.0)
			_mix(b, _tone(9.0, path), 0.25)
			_fade(b, 0.6, 2.0)
			return b
		"radio":
			var b := _silence(0.8)
			var hiss := _noise(0.56, 900.0, 4200.0)
			_rough(hiss, 35.0, 0.9)
			_fade(hiss, 0.01, 0.05)
			_mix(b, hiss, 0.5)
			var beep := _tone(0.2, [1000.0])
			_fade(beep, 0.006, 0.012)
			_mix(b, beep, 0.5, 0.58)
			return b
		"tinte":
			var b := _silence(0.6)
			for i in 5:
				var at := _rng.randf_range(0.0, 0.34) if i > 0 else 0.0
				var base := _rng.randf_range(1700.0, 2900.0)
				var gain := _rng.randf_range(0.4, 1.0)
				var ring := _tone(0.2, [base])
				_mix(ring, _tone(0.2, [base * 1.59]), 0.6)
				_mix(ring, _tone(0.2, [base * 2.31]), 0.3)
				_decay(ring, 0.001, 1.6)
				_mix(b, ring, gain, at)
				_mix(b, _click(0.012, 1500.0, 6000.0), gain * 0.5, at)
			return b
		"mange":
			var b := _silence(0.5)
			for at: float in [0.0, 0.17, 0.34]:
				var crunch := _noise(0.11, 300.0, 1900.0)
				_rough(crunch, 110.0, 1.0)
				_decay(crunch, 0.01, 0.9)
				_mix(b, crunch, _rng.randf_range(0.7, 1.0), at)
			return b
		"boit":
			var b := _silence(0.8)
			for at: float in [0.0, 0.27, 0.54]:
				var gulp := _tone(0.14, [170.0, 210.0, 330.0])
				_bump(gulp, 1.2)
				_mix(b, gulp, _rng.randf_range(0.8, 1.0), at)
				var wet := _noise(0.1, 0.0, 500.0)
				_bump(wet, 1.0)
				_mix(b, wet, 0.25, at)
			return b
		"robinet":
			var b := _noise(1.2, 1300.0, 6000.0)
			var low := _noise(1.2, 0.0, 450.0)
			_rough(low, 16.0, 0.8)
			_mix(b, low, 0.6)
			_rough(b, 9.0, 0.25)
			_fade(b, 0.08, 0.25)
			return b
		"ramasse":
			var b := _noise(0.15, 1800.0, 6500.0)
			_rough(b, 80.0, 0.8)
			_bump(b, 1.2)
			return b
		"tissu":
			var b := _noise(0.3, 700.0, 3800.0)
			_rough(b, 28.0, 0.9)
			_bump(b, 1.0)
			return b
		"craft_frotte":
			var b := _noise(0.18, 1400.0, 5000.0)
			_rough(b, 95.0, 1.1)
			_bump(b, 0.8)
			return b
		"craft_frappe":
			var b := _tone(0.15, [2100.0])
			_mix(b, _tone(0.15, [3370.0]), 0.6)
			_mix(b, _tone(0.15, [5150.0]), 0.3)
			_decay(b, 0.0005, 2.2)
			_mix(b, _click(0.02, 800.0, 6000.0), 0.9)
			_mix(b, _thump(0.07, 190.0, 120.0), 0.6)
			return b
		"craft_tourne":
			var b := _silence(0.2)
			for i in 4:
				var at := 0.005 + i * 0.047
				_mix(b, _click(0.014, 1800.0, 6000.0), _rng.randf_range(0.7, 1.0), at)
				var tick := _tone(0.02, [2400.0])
				_decay(tick, 0.0005, 2.0)
				_mix(b, tick, 0.3, at)
			return b
		"craft_taille":
			var b := _noise(0.25, 1100.0, 5000.0)
			_rough(b, 150.0, 0.9)
			_fade(b, 0.17, 0.05)
			_mix(b, _click(0.03, 600.0, 3000.0), 0.5, 0.2)
			return b
		"craft_ok":
			var b := _silence(0.3)
			_mix(b, _click(0.03, 500.0, 4000.0), 1.0)
			_mix(b, _thump(0.09, 210.0, 140.0), 0.8)
			_mix(b, _click(0.02, 800.0, 5000.0), 0.6, 0.055)
			var ping := _tone(0.24, [880.0])
			_mix(ping, _tone(0.24, [1320.0]), 0.4)
			_decay(ping, 0.002, 1.4)
			_mix(b, ping, 0.3, 0.055)
			return b
		"morsure":
			var b := _silence(0.4)
			_mix(b, _click(0.035, 900.0, 5000.0), 0.9)
			_mix(b, _thump(0.1, 150.0, 80.0), 0.6)
			var wet := _noise(0.34, 200.0, 1100.0)
			_rough(wet, 32.0, 1.1)
			_decay(wet, 0.03, 0.7)
			_mix(b, wet, 0.8, 0.04)
			var growl := _tone(0.34, [110.0, 90.0], true)
			_lowpass(growl, 600.0)
			_rough(growl, 40.0, 0.9)
			_decay(growl, 0.03, 0.8)
			_mix(b, growl, 0.3, 0.04)
			return b
		"battement":
			var b := _silence(0.25)
			_mix(b, _thump(0.12, 62.0, 40.0, 1.2), 1.0)
			_mix(b, _thump(0.12, 52.0, 36.0, 1.2), 0.6, 0.11)
			_lowpass(b, 200.0)
			_fade(b, 0.004, 0.03)
			return b
		"essouffle":
			# Une inspiration courte et haute, une expiration plus longue et plus sourde.
			var b := _silence(0.95)
			var dedans := _noise(0.34, 900.0, 3200.0)
			_bump(dedans, 1.3)
			var dehors := _noise(0.5, 350.0, 1700.0)
			_bump(dehors, 1.1)
			_mix(b, dedans, 0.55)
			_mix(b, dehors, 1.0, 0.42)
			_fade(b, 0.01, 0.05)
			return b
		"page":
			var b := _noise(0.3, 1500.0, 6000.0)
			_rough(b, 55.0, 0.9)
			_bump(b, 1.4)
			_mix(b, _click(0.03, 1000.0, 5000.0), 0.6, 0.23)
			return b
		"pluie":
			var b := _noise(3.3, 1500.0, 7000.0)
			_mix(b, _noise(3.3, 0.0, 500.0), 0.8)
			_rough(b, 4.0, 0.2)
			for i in 90:
				var drop := _click(_rng.randf_range(0.004, 0.012), 2000.0, 7000.0)
				_mix(b, drop, _rng.randf_range(0.3, 1.0), _rng.randf_range(0.0, 3.25))
			return _make_loop(b, 0.3)
		"vent":
			var b := _noise(4.5, 0.0, 450.0)
			_rough(b, 0.7, 0.9)
			var whistle := _noise(4.5, 350.0, 900.0)
			_rough(whistle, 0.5, 1.2)
			_mix(b, whistle, 0.7)
			return _make_loop(b, 0.5)
		"feu":
			var b := _noise(3.3, 0.0, 320.0)
			_rough(b, 7.0, 0.7)
			var hiss := _noise(3.3, 1000.0, 4000.0)
			_rough(hiss, 12.0, 0.8)
			_mix(b, hiss, 0.05)
			for i in 55:
				var crack := _click(_rng.randf_range(0.004, 0.03), 900.0, 6000.0)
				var gain := _rng.randf_range(0.03, 0.22)
				_mix(b, crack, gain * gain * 9.0, _rng.randf_range(0.0, 3.25))
			return _make_loop(b, 0.3)
		"moteur":
			# Fréquences choisies pour faire un nombre entier de tours en 2 s.
			var b := _tone(2.2, [55.0], true)
			_mix(b, _tone(2.2, [27.5], true), 0.7)
			_mix(b, _tone(2.2, [82.5]), 0.4)
			_lowpass(b, 500.0)
			var rattle := _noise(2.2, 300.0, 2200.0)
			_rough(rattle, 27.5, 1.2)
			_mix(b, rattle, 0.06)
			return _make_loop(b, 0.2, false)
		"nuit":
			# Grillons : un sinus aigu haché en stridulations, trois par seconde.
			var b := _tone(4.0, [4200.0])
			var far := _tone(4.0, [3650.0])
			for i in b.size():
				var t := float(i) / RATE
				var chirp := fmod(t, 1.0 / 3.0) * 3.0
				var pulse := maxf(0.0, sin(TAU * 36.0 * t))
				var near_amp := pulse * (sin(PI * chirp / 0.45) if chirp < 0.45 else 0.0)
				var chirp_far := fmod(t + 0.19, 0.5) * 2.0
				var pulse_far := maxf(0.0, sin(TAU * 28.0 * t))
				var far_amp := pulse_far * (sin(PI * chirp_far / 0.35) if chirp_far < 0.35 else 0.0)
				b[i] = b[i] * near_amp + far[i] * far_amp * 0.35
			_mix(b, _noise(4.0, 0.0, 300.0), 0.15)
			return b
	return PackedFloat32Array()
