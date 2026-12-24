class_name BackpackMenu
extends CanvasLayer

## Full inventory view. The hotbar (HUD) only shows 6 equippable slots, but the player can
## hold any number of item types in `inventory.items`. This panel lists ALL of them so nothing
## stays invisible/unreachable; clicking a slot brings that item onto the hotbar and selects it.
##
## Slots are laid out with absolute positions (no Container) to mirror the HUD hotbar exactly —
## TextureRect icons inside a Button/GridContainer rendered at full texture size, overflowing.

var player: Player
var is_open: bool = false

var panel: InventorySlot   # also the drop-zone for dragging items from the hotbar into the backpack
var slots_holder: Control
var empty_label: Label

# Playtest 2026-11 ("inventário muito pequeno"): 5 small columns that shrank to the content read
# as a tiny pouch. Now a wide fixed grid with visible empty cells (MIN_ROWS), bigger slots.
const COLS := 8
const SLOT := 68
const GAP := 8
const MIN_ROWS := 4
const HOLDER_Y := 52    # below the title/separator
const PANEL_W := 24 + COLS * (SLOT + GAP) - GAP
const MIN_H := HOLDER_Y + MIN_ROWS * (SLOT + GAP) + 6

func _ready() -> void:
	_build_ui()
	hide_menu()

func _build_ui() -> void:
	panel = InventorySlot.new()
	panel.zone = "backpack"  # dropping anywhere on the panel moves a hotbar item to the backpack
	panel.size = Vector2(PANEL_W, MIN_H)
	panel.position = Vector2(640 - PANEL_W * 0.5, 360 - MIN_H * 0.5)

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.06, 0.95)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.45, 0.35, 0.2)
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var title := Label.new()
	title.text = "Mochila"
	title.position = Vector2(12, 10)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE  # don't block drops onto the panel
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55))
	panel.add_child(title)

	var hint := Label.new()
	hint.text = "clique: usar/equipar  |  direito: soltar 1  |  arraste p/ a barra: equipar  |  arraste p/ fora: jogar tudo"
	hint.position = Vector2(108, 17)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color(0.6, 0.6, 0.55))
	panel.add_child(hint)

	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.size = Vector2(28, 28)
	close_btn.position = Vector2(PANEL_W - 36, 8)
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.pressed.connect(hide_menu)
	panel.add_child(close_btn)

	var sep := ColorRect.new()
	sep.color = Color(0.35, 0.28, 0.18)
	sep.size = Vector2(PANEL_W - 12, 2)
	sep.position = Vector2(6, 40)
	panel.add_child(sep)

	slots_holder = Control.new()
	slots_holder.position = Vector2(12, HOLDER_Y)
	slots_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(slots_holder)

	empty_label = Label.new()
	empty_label.text = "Vazia — o que não cabe na barra rápida fica guardado aqui"
	empty_label.size = Vector2(PANEL_W, 20)
	empty_label.position = Vector2(0, MIN_H * 0.5 - 10)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.add_theme_color_override("font_color", Color(0.5, 0.5, 0.5))
	empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(empty_label)

func setup(p: Player) -> void:
	player = p
	if player and player.inventory:
		panel.inv = player.inventory
		player.inventory.inventory_changed.connect(_on_inventory_changed)

func _on_inventory_changed() -> void:
	if is_open:
		_refresh()

func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("toggle_inventory"):
		if is_open:
			hide_menu()
		else:
			show_menu()

func show_menu() -> void:
	is_open = true
	panel.visible = true
	_refresh()

func hide_menu() -> void:
	is_open = false
	panel.visible = false

func _refresh() -> void:
	for child in slots_holder.get_children():
		child.queue_free()
	if not player:
		return

	# The backpack is a SEPARATE space from the hotbar: only show item types NOT on the hotbar.
	var ids: Array = []
	for id in player.inventory.items.keys():
		if not (id in player.inventory.hotbar):
			ids.append(id)
	ids.sort()
	empty_label.visible = ids.is_empty()

	# A real grid: at least MIN_ROWS rows, empty cells drawn as dim frames (decor only — drops
	# land on the panel itself, which is the backpack drop zone).
	var rows: int = maxi(MIN_ROWS, int(ceil(float(ids.size()) / float(COLS))))
	for i in rows * COLS:
		var pos := Vector2((i % COLS) * (SLOT + GAP), (i / COLS) * (SLOT + GAP))
		if i < ids.size():
			var slot := _make_slot(ids[i])
			slot.position = pos
			slots_holder.add_child(slot)
		else:
			slots_holder.add_child(_make_empty_cell(pos))

	panel.size.y = HOLDER_Y + rows * (SLOT + GAP) + 6
	panel.position = Vector2(640 - PANEL_W * 0.5, 360 - panel.size.y * 0.5)
	empty_label.position.y = HOLDER_Y + 2 * (SLOT + GAP) - 14

func _make_empty_cell(pos: Vector2) -> Control:
	var cell := Panel.new()
	cell.position = pos
	cell.size = Vector2(SLOT, SLOT)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.1, 0.09, 0.08, 0.7)
	st.set_border_width_all(1)
	st.border_color = Color(0.22, 0.2, 0.17)
	st.set_corner_radius_all(4)
	cell.add_theme_stylebox_override("panel", st)
	return cell

func _make_slot(item_id: String) -> Control:
	var item_data = ItemDatabase.get_item(item_id)
	var slot := InventorySlot.new()
	slot.zone = "backpack"
	slot.item_id = item_id
	slot.inv = player.inventory
	slot.size = Vector2(SLOT, SLOT)
	slot.clip_contents = true  # never let an oversized icon spill past the slot frame
	var item_type: int = item_data.type if item_data else -1
	var action := "Esquerdo: equipar"
	if item_type == ItemDatabase.ItemType.FOOD:
		action = "Esquerdo: comer"
	elif item_type == ItemDatabase.ItemType.MEDICINE:
		action = "Esquerdo: usar"
	elif item_type == ItemDatabase.ItemType.ARMOR:
		action = "Esquerdo: vestir"
	slot.tooltip_text = ItemDatabase.tooltip(item_id) + "\n" + action + " · Direito: soltar 1"

	var slot_style := StyleBoxFlat.new()
	slot_style.bg_color = Color(0.12, 0.12, 0.12, 0.9)
	slot_style.border_width_left = 2
	slot_style.border_width_right = 2
	slot_style.border_width_top = 2
	slot_style.border_width_bottom = 2
	var equipped := player.inventory.get_equipped_item() == item_id
	slot_style.border_color = Color(1.0, 0.85, 0.2) if equipped else Color(0.35, 0.35, 0.35)
	slot_style.corner_radius_top_left = 4
	slot_style.corner_radius_top_right = 4
	slot_style.corner_radius_bottom_left = 4
	slot_style.corner_radius_bottom_right = 4
	slot.add_theme_stylebox_override("panel", slot_style)

	# Item icon (fallback to a colour swatch when no sprite exists). Size it via anchors so the
	# icon's own (4x-rasterised) texture size can't override the slot dimensions.
	var icon := Assets.item_icon(item_id)
	if icon:
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = icon
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(tr)
		tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tr.offset_left = 6
		tr.offset_top = 4
		tr.offset_right = -6
		tr.offset_bottom = -12  # leave room for the count label
	else:
		var swatch := ColorRect.new()
		swatch.color = item_data.color if item_data else Color(0.5, 0.5, 0.5)
		swatch.size = Vector2(40, 40)
		swatch.position = Vector2((SLOT - 40) * 0.5, 8)
		swatch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot.add_child(swatch)

	# Stack count.
	var count := player.inventory.get_count(item_id)
	var cnt := Label.new()
	cnt.text = str(count)
	cnt.position = Vector2(SLOT - 24, SLOT - 20)
	cnt.add_theme_font_size_override("font_size", 11)
	cnt.add_theme_color_override("font_color", Color.WHITE)
	cnt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(cnt)

	slot.gui_input.connect(_on_slot_gui_input.bind(item_id))
	return slot

func _on_slot_gui_input(event: InputEvent, item_id: String) -> void:
	# Act on RELEASE, not press: acting on press would equip + rebuild the grid the instant you
	# press to start a drag, killing the drag. On release, a plain click still equips/eats, while
	# press-and-move lets the drag-and-drop start (InventorySlot._get_drag_data).
	if not (event is InputEventMouseButton) or event.pressed or not player:
		return
	if event.button_index == MOUSE_BUTTON_LEFT:
		# Food/medicine is consumed, armor is WORN (same as the hotbar — it used to land in a
		# hotbar slot instead, inconsistent), everything else is equipped onto the hotbar.
		var item_data = ItemDatabase.get_item(item_id)
		if item_data and (item_data.type == ItemDatabase.ItemType.FOOD or item_data.type == ItemDatabase.ItemType.MEDICINE):
			player.eat_item(item_id)
		elif item_data and item_data.type == ItemDatabase.ItemType.ARMOR:
			player.inventory.equip_armor(item_id)
		else:
			player.inventory.equip_item(item_id)
		_refresh()
	elif event.button_index == MOUSE_BUTTON_RIGHT:
		# Drop one on the ground.
		if player.inventory.remove_item(item_id, 1):
			GameManager.spawn_drop(player.global_position, item_id, 1)
		_refresh()
