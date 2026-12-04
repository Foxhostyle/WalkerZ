extends CanvasLayer
## Affichage en jeu : invite de ramassage, messages, écran de mort et inventaire.
## Pas de jauges : l'état du corps se lit dans l'image (souffle court, sang perdu, fièvre) et
## dans les phrases. F1 réaffiche les aides (viseur, barre de santé, rappel des touches).

const Items := preload("res://scripts/items.gd")
const InventoryUI := preload("res://scripts/inventory_ui.gd")

## Ce que le corps fait à la vue : bords qui s'assombrissent quand le souffle manque, rouge qui
## bat quand on saigne, couleurs qui s'éteignent quand le sang manque, image qui flotte avec la fièvre.
const SENSATIONS := """
shader_type canvas_item;
uniform sampler2D ecran : hint_screen_texture, filter_linear;
uniform float sombre = 0.0;
uniform float rouge = 0.0;
uniform float gris = 0.0;
uniform float trouble = 0.0;
void fragment(){
	vec2 uv = SCREEN_UV;
	vec2 c = UV - 0.5;
	uv += trouble * 0.006 * vec2(sin(TIME * 1.3 + UV.y * 9.0), cos(TIME * 1.1 + UV.x * 7.0));
	vec3 col = texture(ecran, uv).rgb;
	if (trouble > 0.0) {
		col = mix(col, 0.5 * (texture(ecran, uv + vec2(0.004, 0.0) * trouble).rgb + texture(ecran, uv - vec2(0.004, 0.0) * trouble).rgb), 0.6);
	}
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(l), gris);
	float bord = smoothstep(0.25, 0.8, length(c * vec2(1.0, 0.85)));
	col *= clamp(1.0 - bord * sombre - max(sombre - 1.0, 0.0), 0.0, 1.0);
	col = mix(col, vec3(0.35, 0.0, 0.0), bord * rouge);
	COLOR = vec4(col, 1.0);
}
"""

const BAR_SIZE := Vector2(260, 22)

var inventory: Control

var _prompt: Label
var _players: Label
var _feed: Label
var _health_fill: ColorRect
var _health_text: Label
var _flash: ColorRect
var _death: Control
var _messages: Array[String] = []
var _sensations: ShaderMaterial
var _voile: ColorRect
var _aides: Array[Control] = []   # ce que F1 affiche ou masque
var _temps := 0.0


func _ready() -> void:
	var sh := Shader.new()
	sh.code = SENSATIONS
	_sensations = ShaderMaterial.new()
	_sensations.shader = sh
	_voile = ColorRect.new()
	_voile.material = _sensations
	add_child(_voile)
	_voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Voile rouge quand on prend un coup.
	_flash = ColorRect.new()
	_flash.color = Color(0.7, 0.0, 0.0, 0.0)
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Un point à peine visible au centre : où part le coup. C'est la seule aide permanente.
	var point := ColorRect.new()
	point.color = Color(1, 1, 1, 0.38)
	point.size = Vector2(3, 3)
	add_child(point)
	point.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	point.position -= Vector2(1.5, 1.5)

	var cross := _label("+", Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_aides.append(cross)

	_prompt = _label("", Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y += 40

	_players = _label("", Control.PRESET_TOP_RIGHT)
	_players.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_players.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_players.position += Vector2(-16, 12)

	var hint := _label("Tab : sac et état    Clic : frapper    E : prendre, ouvrir, fouiller, dormir    F : verrouiller, clouer    B : dormir par terre    V : sentir le vent    Maj : courir    C : s'accroupir    F1 : aides    F2 : lumière    F4 : lampe    Échap : paramètres", Control.PRESET_BOTTOM_RIGHT)
	_aides.append(hint)
	hint.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	hint.grow_vertical = Control.GROW_DIRECTION_BEGIN
	hint.position += Vector2(-16, -12)
	hint.modulate.a = 0.7

	_build_health_column()
	_build_death_screen()
	_ignore_mouse(self)

	inventory = InventoryUI.new()
	add_child(inventory)

	Net.players_changed.connect(_refresh_players)
	Net.health_changed.connect(_on_health_changed)
	Net.notice.connect(_add_message)
	_refresh_players()
	_refresh_health()
	for a in _aides:
		a.visible = false


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo and key.keycode == KEY_F1:
		for a in _aides:
			a.visible = not a.visible


func _process(delta: float) -> void:
	_temps += delta
	var corps: Dictionary = Net.body
	var moi := get_tree().get_first_node_in_group("local_player")
	var souffle := 100.0
	if moi != null:
		souffle = moi.breath
	var sang := 100.0
	var saigne := 0.0
	var mal := 0.0
	var soif := 100.0
	if not corps.is_empty():
		sang = corps["sang"]
		soif = corps["eau"]
		mal = maxf(float(corps["fievre"]), maxf(0.0, float(corps["infection"])))
		for p: Dictionary in corps["plaies"]:
			if not p["bandee"]:
				saigne += float(p["saigne"])
	if Net.health <= 0:
		saigne = 0.0
	# Le souffle court bat au rythme de la respiration ; le sang qui coule, au rythme du cœur.
	var respire := 0.75 + 0.25 * sin(_temps * 5.0)
	var coeur := 0.6 + 0.4 * absf(sin(_temps * 3.6))
	var sombre := clampf(1.0 - souffle / 45.0, 0.0, 1.0) * 0.55 * respire + clampf((70.0 - sang) / 40.0, 0.0, 1.0) * 0.5
	var rouge := clampf(saigne / 7.0, 0.0, 1.0) * 0.5 * coeur + clampf((45.0 - Net.health) / 45.0, 0.0, 1.0) * 0.35
	var gris := maxf(clampf((80.0 - sang) / 45.0, 0.0, 1.0), clampf((25.0 - soif) / 25.0, 0.0, 1.0) * 0.6)
	_sensations.set_shader_parameter("sombre", clampf(sombre, 0.0, 3.0))
	_sensations.set_shader_parameter("rouge", clampf(rouge, 0.0, 0.8))
	_sensations.set_shader_parameter("gris", gris)
	var trouble := clampf((mal - 0.2) / 0.6, 0.0, 1.0)
	# Le sommeil : les paupières tombent quand on n'en peut plus ; endormi, tout est noir.
	var sommeil: float = corps.get("sommeil", 100.0) if not corps.is_empty() else 100.0
	sombre += clampf((14.0 - sommeil) / 14.0, 0.0, 1.0) * 0.45 * (0.6 + 0.4 * sin(_temps * 0.9))
	if bool(Net.players.get(Net.my_id(), {}).get("asleep", false)):
		sombre = 3.0
	_sensations.set_shader_parameter("trouble", trouble)
	# Quand tout va bien, ce voile ne coûte rien : il n'est pas dessiné.
	_voile.visible = sombre + rouge + gris + trouble > 0.01


## "action" : ce qu'on peut faire sur la porte ou la fenêtre visée (déjà rédigé par le joueur).
func show_prompt(item_id: int, action := "") -> void:
	if action != "":
		_prompt.text = action
	elif item_id >= 0 and Net.world_items.has(item_id):
		_prompt.text = "[E] Prendre : %s" % Items.nom(Net.world_items[item_id]["type"])
	else:
		_prompt.text = ""


func _label(text: String, preset: Control.LayoutPreset) -> Label:
	var l := Label.new()
	l.text = text
	_outline(l)
	add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	return l


func _outline(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)


## En bas à gauche : les messages, puis la barre de vie.
func _build_health_column() -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_feed = Label.new()
	_outline(_feed)
	column.add_child(_feed)

	var bar := Control.new()
	bar.custom_minimum_size = BAR_SIZE
	column.add_child(bar)
	var back := ColorRect.new()
	back.color = Color(0, 0, 0, 0.6)
	back.size = BAR_SIZE
	bar.add_child(back)
	_health_fill = ColorRect.new()
	_health_fill.color = Color(0.72, 0.12, 0.1)
	_health_fill.size = BAR_SIZE
	bar.add_child(_health_fill)
	_health_text = Label.new()
	_health_text.add_theme_font_size_override("font_size", 13)
	_health_text.position = Vector2(8, 1)
	bar.add_child(_health_text)

	_aides.append(bar)
	add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	column.grow_vertical = Control.GROW_DIRECTION_BEGIN
	column.position += Vector2(16, -16)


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
	var sub := Label.new()
	sub.text = "Tes objets sont restés là où tu es tombé, et ton corps va se relever.\nEntrée : revenir en nouveau survivant, par la route, les mains vides."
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
	var lines := ["Survivants"]
	for id in Net.players:
		var info: Dictionary = Net.players[id]
		lines.append("%s (mort)" % info["name"] if info["dead"] else str(info["name"]))
	_players.text = "\n".join(lines)
	var me: Dictionary = Net.players.get(Net.my_id(), {})
	_death.visible = bool(me.get("dead", false))


func _refresh_health() -> void:
	_health_fill.size.x = BAR_SIZE.x * clampf(Net.health / 100.0, 0.0, 1.0)
	_health_text.text = "Santé  %d" % Net.health


func _on_health_changed(previous: int) -> void:
	_refresh_health()
	if Net.health < previous:
		_flash.color.a = 0.45
		create_tween().tween_property(_flash, "color:a", 0.0, 0.6)


func _add_message(text: String) -> void:
	_messages.append(text)
	_feed.text = "\n".join(_messages)
	await get_tree().create_timer(6.0).timeout
	_messages.pop_front()
	_feed.text = "\n".join(_messages)
