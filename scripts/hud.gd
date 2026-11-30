extends CanvasLayer
## Affichage en jeu : viseur, invite de ramassage, inventaire, joueurs, messages.

const Items := preload("res://scripts/items.gd")

var _prompt: Label
var _inventory: Label
var _players: Label
var _feed: Label
var _messages: Array[String] = []


func _ready() -> void:
	var cross := _label("+", Control.PRESET_CENTER)
	cross.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_prompt = _label("", Control.PRESET_CENTER)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prompt.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_prompt.position.y += 40

	_inventory = _label("", Control.PRESET_TOP_LEFT)
	_inventory.position = Vector2(16, 12)

	_players = _label("", Control.PRESET_TOP_RIGHT)
	_players.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_players.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_players.position += Vector2(-16, 12)

	_feed = _label("", Control.PRESET_BOTTOM_LEFT)
	_feed.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_feed.position += Vector2(16, -12)

	Net.inventory_changed.connect(_refresh_inventory)
	Net.names_changed.connect(_refresh_players)
	Net.item_taken.connect(_on_item_taken)
	_refresh_inventory()
	_refresh_players()


func _label(text: String, preset: Control.LayoutPreset) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 6)
	add_child(l)
	l.set_anchors_and_offsets_preset(preset)
	return l


func show_prompt(item_id: int) -> void:
	if item_id >= 0 and Net.item_defs.has(item_id):
		_prompt.text = "[E] Prendre : %s" % Items.nom(Net.item_defs[item_id]["type"])
	else:
		_prompt.text = ""


func _refresh_inventory() -> void:
	var lines := ["Inventaire"]
	for type in Net.inventory:
		lines.append("  %s x%d" % [Items.nom(type), int(Net.inventory[type])])
	if lines.size() == 1:
		lines.append("  (vide)")
	_inventory.text = "\n".join(lines)


func _refresh_players() -> void:
	var lines := ["Survivants"]
	for id in Net.names:
		lines.append(str(Net.names[id]))
	_players.text = "\n".join(lines)


func _on_item_taken(item_id: int, by_peer: int) -> void:
	if not Net.item_defs.has(item_id):
		return
	var who := str(Net.names.get(by_peer, "Quelqu'un"))
	_messages.append("%s a pris : %s" % [who, Items.nom(Net.item_defs[item_id]["type"])])
	_feed.text = "\n".join(_messages)
	await get_tree().create_timer(6.0).timeout
	_messages.pop_front()
	_feed.text = "\n".join(_messages)
