extends CanvasLayer
## Affichage en jeu : viseur, invite de ramassage, santé, messages, écran de mort et inventaire.

const Items := preload("res://scripts/items.gd")
const InventoryUI := preload("res://scripts/inventory_ui.gd")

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


func _ready() -> void:
	# Voile rouge quand on prend un coup.
	_flash = ColorRect.new()
	_flash.color = Color(0.7, 0.0, 0.0, 0.0)
	add_child(_flash)
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cross := _label("+", Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_prompt = _label("", Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y += 40

	_players = _label("", Control.PRESET_TOP_RIGHT)
	_players.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_players.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_players.position += Vector2(-16, 12)

	var hint := _label("Tab : inventaire    Clic gauche : frapper    E : prendre    F2 : lumière    F3 : qualité    F4 : lampe", Control.PRESET_BOTTOM_RIGHT)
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


func show_prompt(item_id: int) -> void:
	if item_id >= 0 and Net.world_items.has(item_id):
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
	sub.text = "Tes objets sont restés là où tu es tombé.\nAppuie sur Entrée pour réapparaître."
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
