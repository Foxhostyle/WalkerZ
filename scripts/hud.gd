extends CanvasLayer
## Affichage en jeu. L'écran reste nu : un viseur, ce qu'on peut faire de ce qu'on regarde,
## et quelques mots sur son état quand quelque chose ne va pas. Pas de jauges.
## S'y ajoutent les messages, la radio, l'écran de mort, le sommeil et l'inventaire.

const Reglages := preload("res://scripts/reglages.gd")
const Clock := preload("res://scripts/sim/clock.gd")
const Items := preload("res://scripts/items.gd")
const Layout := preload("res://scripts/layout.gd")
const Windows := preload("res://scripts/sim/windows.gd")
const Containers := preload("res://scripts/sim/containers.gd")
const Grid := preload("res://scripts/grid.gd")
const Recipes := preload("res://scripts/recipes.gd")
const Provisions := preload("res://scripts/sim/provisions.gd")
const Body := preload("res://scripts/sim/body.gd")
const InventoryUI := preload("res://scripts/inventory_ui.gd")
const Locks := preload("res://scripts/sim/locks.gd")
const Vehicles := preload("res://scripts/sim/vehicles.gd")

var inventory: Control
var console: Control          # la console du mode test (console.gd)

var _prompt: Label
var _players: Label
var _feed: Label
var _state: Label
var _flash: ColorRect
var _vision: ColorRect
var _tunnel: TextureRect         # la panique rétrécit la vue : les bords s'assombrissent
var _sleep: Control
var _sleep_text: Label
var _death: Control
var _death_cause: Label
var _radio: PanelContainer
var _radio_text: Label
var _ending: Label
var _messages: Array[String] = []
var _radio_until := 0.0
var _pulse := 0.0


var _viseur: Control


func _ready() -> void:
	# Voile sombre quand la vue se brouille (fatigue, soif, fièvre).
	_vision = ColorRect.new()
	_vision.color = Color(0.02, 0.02, 0.03, 0.0)
	add_child(_vision)
	_vision.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Les bords de la vue, qui se ferment quand la peur monte.
	var degrade := Gradient.new()
	degrade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	degrade.colors = PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.92)])
	var halo := GradientTexture2D.new()
	halo.gradient = degrade
	halo.fill = GradientTexture2D.FILL_RADIAL
	halo.fill_from = Vector2(0.5, 0.5)
	halo.fill_to = Vector2(1.0, 0.5)
	halo.width = 256
	halo.height = 256
	_tunnel = TextureRect.new()
	_tunnel.texture = halo
	_tunnel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_tunnel.stretch_mode = TextureRect.STRETCH_SCALE
	_tunnel.modulate.a = 0.0
	add_child(_tunnel)
	_tunnel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Voile rouge quand on prend un coup.
	_flash = ColorRect.new()
	_flash.color = Color(0.7, 0.0, 0.0, 0.0)
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Le point de visée et l'invite se dessinent (hud_viseur.gd) ; ce texte-ci ne se voit pas,
	# il garde ce que l'invite dit.
	_viseur = preload("res://scripts/hud_viseur.gd").new()
	add_child(_viseur)
	_prompt = _label("", Control.PRESET_CENTER)
	_prompt.visible = false

	_players = _label("", Control.PRESET_TOP_RIGHT)
	_players.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_players.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_players.position += Vector2(-16, 12)

	# Le rappel des touches : là au début, puis il s'efface (les touches sont dans les réglages, Échap).
	var hint := _label("%s  sac et établi      %s / %s  agir      Clic  frapper      %s  courir      %s  s'accroupir      F4  lampe      Échap  réglages" % [
		Reglages.nom_touche("inventaire"), Reglages.nom_touche("interagir"), Reglages.nom_touche("interagir2"), Reglages.nom_touche("courir"), Reglages.nom_touche("accroupi")], Control.PRESET_BOTTOM_RIGHT)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.position += Vector2(-18, -14)
	hint.modulate.a = 0.5
	hint.add_theme_font_size_override("font_size", 13)
	var efface := hint.create_tween()
	efface.tween_interval(40.0)
	efface.tween_property(hint, "modulate:a", 0.0, 6.0)

	_build_state_column()
	_build_radio()
	_build_sleep()
	_build_death_screen()
	_ending = _label("", Control.PRESET_CENTER_TOP)
	_ending.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ending.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ending.position.y += 120
	_ending.add_theme_font_size_override("font_size", 30)
	_ignore_mouse(self)

	inventory = InventoryUI.new()
	add_child(inventory)
	console = preload("res://scripts/console.gd").new()   # mode test : rien tant qu'il n'est pas ouvert
	add_child(console)

	# Un calque coupe l'héritage du thème de la fenêtre : on le pose sur chaque écran.
	for c in get_children():
		if c is Control:
			(c as Control).theme = preload("res://scripts/interface.gd").theme()
	Net.players_changed.connect(_refresh_players)
	Net.health_changed.connect(_on_health_changed)
	Net.status_changed.connect(_refresh_state)
	Net.notice.connect(_add_message)
	Net.radio.connect(_on_radio)
	Net.died.connect(_on_died)
	_refresh_players()
	_refresh_state()


## Vrai pendant qu'on tape dans la console du mode test : le joueur ne bouge plus.
func console_open() -> bool:
	return console != null and console.is_open()


func _process(delta: float) -> void:
	if _radio.visible and Time.get_ticks_msec() / 1000.0 > _radio_until:
		_radio.visible = false
	var effets: Dictionary = Net.status.get("effets", {})
	var flou := float(effets.get("flou", 0.0))
	# La vue se brouille par vagues plutôt qu'en continu.
	_pulse += delta
	var cible := flou * (0.35 + 0.25 * sin(_pulse * 1.3))
	# La douleur bat aux tempes : un voile rougeâtre qui va et vient, plus vite que la fatigue.
	var douleur := float(effets.get("douleur", 0.0))
	cible = maxf(cible, douleur * (0.1 + 0.14 * maxf(0.0, sin(_pulse * 4.2))))
	_vision.color = Color(0.02 + 0.2 * douleur, 0.02, 0.03, lerpf(_vision.color.a, cible, minf(1.0, 3.0 * delta)))
	# La panique : la vue se resserre, et bat avec le cœur.
	var tunnel := float(effets.get("tunnel", 0.0))
	_tunnel.modulate.a = lerpf(_tunnel.modulate.a, tunnel * (0.8 + 0.2 * sin(_pulse * 6.0)), minf(1.0, 2.0 * delta))
	var dort := bool(Net.status.get("dort", false))
	_sleep.visible = dort
	if dort:
		var seul := Net.time_rate > Clock.SCALE * 1.5
		_sleep_text.text = "%s\n%s\n\n[E] Se lever" % ["Tu dors." if seul else "Tu somnoles : la nuit ne file que si tout le monde dort.", InventoryUI.time_text()]


## Ce qu'on peut faire de ce qu'on regarde.
## Ce qu'on peut faire d'une fenêtre, selon son état et le côté où l'on se tient.
func _window_prompt(id: int) -> String:
	var s: Dictionary = Windows.state(Net.windows, id)
	var w: Dictionary = Windows.get_window(id)
	var dedans: bool = not w.is_empty() and Net.states.has(Net.my_id()) and Windows.side(w, Net.states[Net.my_id()]["pos"]) < 0.0
	var gestes := ""
	var ouvrage := Windows.work_prompt(Windows.work(s, Net.inventory)) if dedans else ""
	if ouvrage != "":
		gestes = ("[E] Ouvrir    " if s["etat"] == "intacte" and int(s["planches"]) == 0 and Windows.leaning(s) == 0 else "") + ouvrage
	elif int(s["planches"]) == 0:
		match s["etat"]:
			"intacte":
				gestes = "[E] Ouvrir    [F] Rideau" if dedans else ""
			"ouverte":
				gestes = "[E] Fermer    [F] Enjamber"
			"brisee":
				gestes = "[E] Dégager le verre    [F] Enjamber" if s["eclats"] else "[F] Enjamber"
	elif dedans and s["etat"] == "intacte":
		gestes = "[F] Rideau"
	return Windows.describe(s) + ("    " + gestes if gestes != "" else "")


func show_target(target: Dictionary, asleep: bool) -> void:
	var text := ""
	if asleep or target.is_empty():
		_prompt.text = ""
		_viseur.montrer("")
		return
	match target["kind"]:
		"item":
			var id: int = target["id"]
			if Net.world_items.has(id):
				var def: Dictionary = Net.world_items[id]
				var type: String = def["type"]
				var etat: Dictionary = def.get("etat", {})
				var titre := Recipes.book_title(str(etat.get("livre", ""))) if type == "livre" else ""
				if type == "feu":
					text = "[E] Nourrir le feu"
				elif type == "collecteur":
					text = "[E] Collecteur d'eau de pluie"
				elif Provisions.prompt(type, etat, Net.time) != "":
					text = Provisions.prompt(type, etat, Net.time)   # parcelle, groupe, collet, pompe, poêle
				else:
					text = "[E] Prendre : %s%s" % [Items.label(type, etat, Net.time, titre), InventoryUI.toxic_word(type)]
					if def.get("vente", false) and Net.phase == "normal":
						text += "  —  %d €" % int(Items.TYPES[type].get("prix", 0))
		"door":
			var d: Dictionary = Net.doors.get(target["id"], {})
			if not d.is_empty() and float(d["hp"]) > 0.0:
				var ouvrage := "" if d["open"] else Windows.work_prompt(Windows.work(d, Net.inventory))
				if int(d["planches"]) > 0 and not d["open"]:
					text = "Porte barricadée"
				else:
					text = "[E] Fermer la porte" if d["open"] else "[E] Ouvrir la porte"
				if Windows.leaning(d) > 0:
					text += ", " + Windows.leaning_words(d)
				if ouvrage != "":
					text += "    " + ouvrage
				elif int(d["planches"]) == 0:
					# La serrure : on ne sait pas d'avance si elle est fermée, on le saura en essayant.
					var moi: Dictionary = Net.states.get(Net.my_id(), {})
					var dedans: bool = not moi.is_empty() and int(Layout.building_at(moi["pos"]).get("id", -1)) == int(target["id"])
					var serrure := Locks.work_prompt(Locks.work(d, Net.inventory, dedans, int(target["id"])))
					if serrure != "":
						text += "    " + serrure
		"siege":
			if Net.autos.has(target["key"]):
				text = Vehicles.seat_prompt(Net.autos[target["key"]], int(target["siege"]))
		"terre":
			text = "On te traîne." if target.get("traine", false) else "À terre. Tu ne te relèveras pas seul."
		"traine":
			text = "[F] Lâcher"
		"player":
			if target.get("terre", false):
				text = "[E] Appuyer sur la plaie, longtemps    [F] Le traîner"
			elif not (Grid.held(Net.inventory, "main").is_empty() and Grid.held(Net.inventory, "main2").is_empty()):
				text = "[F] Tendre"
		"lamp":
			text = "[E] Éteindre" if Net.lampes.has(int(target["id"])) else "[E] Allumer"
		"window":
			text = _window_prompt(int(target["id"]))
		"furniture":
			match target["type"]:
				"lit":
					text = "[E] Regarder sous le lit" if target.get("accroupi", false) else "[E] Dormir"
				"canape":
					text = "[E] S'allonger"
				"evier":
					text = "[E] Fouiller sous l'évier" if target.get("accroupi", false) else "[E] Boire au robinet    [F] Remplir un récipient, se laver"
				"riviere":
					text = "[E] Boire à la rivière    [F] Remplir un récipient, se laver"
				"cuve":
					text = "[E] La cuve du réseau d'eau"
				"generateur":
					text = "[E] Générateur"
				_:
					var cle := int(target.get("cle", Layout.store_key(int(target["building"]), int(target.get("meuble", -1)))))
					var meuble: Dictionary = Layout.store_at(cle)
					if not meuble.is_empty():
						text = Containers.prompt(meuble["genre"])
						var forcer := Containers.lever_prompt(meuble["genre"], Net.inventory)
						if meuble["genre"] == "voiture" and Grid.holds(Net.inventory, "essence"):
							text += "    [F] Verser l'essence"
						elif forcer != "" and not Net.autos.get(cle, {}).get("ouverte", false):
							text += "    " + forcer
						elif meuble["genre"] == "voiture":
							text += "    " + Vehicles.door_prompt()
					# Une table, un comptoir : ce qu'on tient s'y pose.
					if int(target.get("meuble", -1)) >= 0:
						var en_main := not Grid.held(Net.inventory, "main").is_empty() or not Grid.held(Net.inventory, "main2").is_empty()
						var poser := Containers.top_prompt(Net.furniture_now(cle).get("f", {}), en_main)
						if poser != "":
							text = poser if text == "" else text + "    " + poser
		"actor":
			var a: Dictionary = Net.actors.get(target["id"], {})
			if not a.is_empty() and a["mode"] == "dead" and a["kind"] in ["zombie", "civil"]:
				text = "[E] Fouiller le corps"
			elif not a.is_empty() and a["mode"] != "dead":
				if a["kind"] == "civil":
					text = "[E] Parler    [F] Tendre" if not (Grid.held(Net.inventory, "main").is_empty() and Grid.held(Net.inventory, "main2").is_empty()) else "[E] Parler    [F] Faire signe"
				elif a["kind"] in ["chien", "chat"]:
					text = "[E] Caresser, nourrir    [F] Reste / viens"
	_prompt.text = text
	_viseur.montrer(text)


## On vient d'être touché depuis cette direction (0 : devant, positif : à droite).
func blesse(angle: float) -> void:
	_viseur.blesse(angle)


## Un coup du joueur vient de porter : le point de visée le marque.
func coup_porte() -> void:
	_viseur.coup_porte()


## Une explosion : la vue tremble d'autant plus qu'elle est proche.
func shake(pos: Vector3) -> void:
	var me: Node = Net.world.player_node(Net.my_id()) if Net.world != null else null
	if me != null:
		var d: float = (me as Node3D).global_position.distance_to(pos)
		me.shake(clampf(1.5 - d / 60.0, 0.0, 1.5))


func show_ending(texte: String) -> void:
	# Un paragraphe après l'autre.
	var lu := ""
	for ligne: String in texte.split("\n\n"):
		lu += ("\n\n" if lu != "" else "") + ligne
		_ending.text = lu
		await get_tree().create_timer(4.0).timeout
	await get_tree().create_timer(14.0).timeout
	_ending.text = ""


func _label(text: String, preset: Control.LayoutPreset) -> Label:
	var l := Label.new()
	l.text = text
	_outline(l)
	add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	return l


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 5)


## En bas à gauche : les messages, puis l'état du corps en quelques mots. (Le souffle s'entend.)
func _build_state_column() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_feed = Label.new()
	_outline(_feed)
	column.add_child(_feed)
	_state = Label.new()
	_outline(_state)
	_state.modulate = Color(0.95, 0.9, 0.8)
	column.add_child(_state)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.position += Vector2(16, -16)


func _build_radio() -> void:
	_radio = PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.03, 0.03, 0.03, 0.8)
	style.set_content_margin_all(14)
	_radio.add_theme_stylebox_override("panel", style)
	_radio_text = Label.new()
	_radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_radio_text.custom_minimum_size.x = 620
	_radio.add_child(_radio_text)
	add_child(_radio)
	_radio.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_radio.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_radio.position.y += 40
	_radio.visible = false


func _build_sleep() -> void:
	_sleep = Control.new()
	add_child(_sleep)
	_sleep.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.94)
	_sleep.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_sleep.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sleep_text = Label.new()
	_sleep_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center.add_child(_sleep_text)
	_sleep.visible = false


func _build_death_screen() -> void:
	_death = Control.new()
	add_child(_death)
	_death.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var veil := ColorRect.new()
	veil.color = Color(0.2, 0.0, 0.0, 0.65)
	_death.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	_death.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	center.add_child(box)
	var title := Label.new()
	title.text = "TU ES MORT"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 56)
	box.add_child(title)
	_death_cause = Label.new()
	_death_cause.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_death_cause)
	var sub := Label.new()
	sub.text = "Ce que tu portais est resté là où tu es tombé.\nQuelqu'un d'autre finira par arriver, à pied, par la route : Entrée."
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(sub)
	_death.visible = false


## Rien de cet affichage ne doit intercepter les clics : ils servent à frapper.
func _ignore_mouse(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			child.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_ignore_mouse(child)


func _refresh_players() -> void:
	var lines: Array[String] = []
	if Net.players.size() > 1:
		for id in Net.players:
			var info: Dictionary = Net.players[id]
			lines.append(str(info["name"]))    # ceux de la partie ; rien ne dit d'ici s'ils vivent encore
	_players.text = "\n".join(lines)
	var me: Dictionary = Net.players.get(Net.my_id(), {})
	_death.visible = bool(me.get("dead", false))


func _refresh_state() -> void:
	if not Net.status.has("corps"):
		_state.text = ""
		return
	if int(Net.status.get("hp", 1)) <= 0:
		# Mort : plus rien à dire de son corps. Revenu dans la partie déjà mort, on n'a pas reçu
		# l'annonce de sa mort : l'écran dit quand même de quoi (Body.death_text).
		_state.text = ""
		if _death_cause.text == "":
			_death_cause.text = Body.death_text(str(Net.status["corps"].get("cause", "")))
		return
	var mots: Array[String] = Body.describe(Net.status["corps"], float(Net.health), Net.status.get("precis", false), Net.status.get("profil", {}))
	var effets: Dictionary = Net.status.get("effets", {})
	if effets.get("peur", false) and not mots.has("La peur te serre le ventre.") and not mots.has("Tu paniques : tes mains ne t'obéissent plus."):
		mots.append("La peur te serre le ventre.")
	if effets.get("myope", false):
		mots.append("Sans tes lunettes, tout est flou au loin.")
	var charge := Body.burden_words(float(effets.get("charge", 0.0)), effets.get("sac", false))
	if charge != "":
		mots.append(charge)
	_state.text = "\n".join(mots)


func _on_health_changed(previous: int) -> void:
	if Net.health < previous - 1:
		_flash.color.a = 0.45
		create_tween().tween_property(_flash, "color:a", 0.0, 0.6)


func _on_died(text: String) -> void:
	_death_cause.text = text


func _on_radio(text: String, alerte: bool) -> void:
	_radio_text.text = ("" if alerte else "— Radio —\n") + text
	_radio.visible = true
	_radio_until = Time.get_ticks_msec() / 1000.0 + 14.0
	if Net.world != null:
		Net.world.sound("sirene" if alerte else "radio", null, -4.0)


func _add_message(text: String) -> void:
	_messages.append(text)
	_feed.text = "\n".join(_messages)
	await get_tree().create_timer(7.0).timeout
	_messages.pop_front()
	_feed.text = "\n".join(_messages)
