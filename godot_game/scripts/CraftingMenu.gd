class_name CraftingMenu
extends CanvasLayer

## Crafting (T). Two panes: a compact recipe list grouped by category (left) and the selected
## recipe's details (right) — big icon, what it's FOR, every ingredient with have/need, the station
## it needs, and a big "Criar" button that says why it's locked. Double-click a recipe (or Enter)
## crafts it. Rows are built once and updated in place, so crafting never resets your scroll or
## selection, and the list follows the inventory / nearby stations live while open.
## (UX rework 2026-10-17: the old 320px single column overflowed sideways — long ingredient lines
## pushed every "Criar" button behind a horizontal scrollbar.)

var player: Player
var is_open: bool = false

const PANEL_W := 760
const PANEL_H := 500
const LIST_W := 300
const STATION_RADIUS := 150.0

const COL_TEXT := Color(0.95, 0.92, 0.85)
const COL_DIM := Color(0.55, 0.55, 0.52)
const COL_GOLD := Color(0.95, 0.85, 0.55)
const COL_HEADER := Color(0.75, 0.65, 0.4)
const COL_OK := Color(0.55, 0.85, 0.45)
const COL_BAD := Color(0.95, 0.45, 0.38)

# Recipe categories are internal ids; this is what the player reads.
const CATEGORY_NAMES := {
	"tools": "Ferramentas",
	"light": "Iluminação",
	"refine": "Refino",
	"healing": "Cura",
	"weapons": "Armas",
	"structures": "Estruturas",
	"food": "Comida",
	"armor": "Armaduras",
	"survival": "Sobrevivência",
}

## What an item is FOR when its numbers don't say it (food/weapon/armor stats come from the tooltip).
const ITEM_HINTS := {
	"axe": "Corta árvores (madeira). Também serve de arma.",
	"pickaxe": "Quebra pedras: pedra e sílex saem muito mais rápido.",
	"shovel": "Golpeie a terra para abrir um canteiro e plantar sementes.",
	"hammer": "Desmonta o que VOCÊ construiu (3 golpes) e devolve todo o material. Baú solta o que tinha dentro.",
	"raft": "Com ela no inventário, o mar vira estrada — mais rápido que andar. Leva às ilhas.",
	"torch": "Luz na mão: no escuro a sanidade cai bem menos. Queima durante a noite.",
	"rope": "Material de armas, armaduras, baú e balsa.",
	"charcoal": "Combustível da fogueira: vale 3× a madeira.",
	"campfire": "Luz, calor e cozinha. Perto dela a sanidade quase não cai à noite.",
	"chest": "Guarda itens na sua base.",
	"bed": "Dormir recupera ENERGIA — o tempo corre 4×. A toca já tem uma cama de graça.",
	"workbench": "Fique perto dela para criar armaduras e a balsa.",
	"wall": "Bloqueia a passagem: monte a defesa da base.",
	"bandage": "Cura e estanca sangramento.",
	"salve": "Cura mais, estanca sangramento e trata enjoo.",
	"shiv": "Arma rápida de sucata.",
	"spear": "Arma de alcance médio.",
	"taco": "A arma corpo a corpo mais forte.",
}

var panel: Panel
var close_btn: Button
var filter_check: CheckBox
var scroll: ScrollContainer
var recipe_list: VBoxContainer
var empty_label: Label

# Detail pane
var detail_icon_holder: CenterContainer
var detail_name: Label
var detail_sub: Label
var detail_fx: Label
var detail_hint: Label
var ingredients_box: VBoxContainer
var station_label: Label
var craft_btn: Button
var reason_label: Label
var feedback_label: Label
var _feedback_tween: Tween = null

var _rows: Array = []           # [{recipe, button, name, status, header}]
var _headers: Dictionary = {}   # category -> Label
var _group := ButtonGroup.new()
var _selected = null            # CraftingSystem.Recipe
var _near: Array = []
var _near_poll := 0.0
var _only_craftable := false

func _ready() -> void:
	_build_ui()
	hide_menu()

# ── Building ────────────────────────────────────────────────────────────────

func _build_ui() -> void:
	panel = Panel.new()
	panel.size = Vector2(PANEL_W, PANEL_H)
	panel.position = Vector2(640 - PANEL_W * 0.5, 360 - PANEL_H * 0.5)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.07, 0.06, 0.96)
	style.set_border_width_all(2)
	style.border_color = Color(0.45, 0.35, 0.2)
	style.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var title := _label("Criação", 20, COL_GOLD)
	title.position = Vector2(16, 9)
	panel.add_child(title)
	var how := _label("Clique para ver · clique duplo ou Enter para criar", 11, Color(0.6, 0.58, 0.52))
	how.position = Vector2(120, 17)
	panel.add_child(how)

	close_btn = Button.new()
	close_btn.text = "X"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.size = Vector2(30, 28)
	close_btn.position = Vector2(PANEL_W - 40, 8)
	close_btn.pressed.connect(hide_menu)
	panel.add_child(close_btn)

	var sep := ColorRect.new()
	sep.color = Color(0.35, 0.28, 0.18)
	sep.size = Vector2(PANEL_W - 12, 2)
	sep.position = Vector2(6, 44)
	panel.add_child(sep)

	# Left: filter + recipe list (vertical scroll ONLY — the horizontal one was the old bug).
	filter_check = CheckBox.new()
	filter_check.text = "Só o que posso criar"
	filter_check.focus_mode = Control.FOCUS_NONE
	filter_check.add_theme_font_size_override("font_size", 12)
	filter_check.position = Vector2(12, 50)
	filter_check.toggled.connect(_on_filter_toggled)
	panel.add_child(filter_check)

	scroll = ScrollContainer.new()
	scroll.position = Vector2(12, 82)
	scroll.size = Vector2(LIST_W, PANEL_H - 94)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	panel.add_child(scroll)

	recipe_list = VBoxContainer.new()
	recipe_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_list.add_theme_constant_override("separation", 2)
	scroll.add_child(recipe_list)

	empty_label = _label("Nada para criar com o que você tem agora.", 12, COL_DIM)
	empty_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	empty_label.custom_minimum_size = Vector2(LIST_W - 20, 0)
	empty_label.visible = false
	recipe_list.add_child(empty_label)

	var divider := ColorRect.new()
	divider.color = Color(0.25, 0.2, 0.13)
	divider.size = Vector2(2, PANEL_H - 64)
	divider.position = Vector2(LIST_W + 22, 52)
	panel.add_child(divider)

	_build_detail_pane(Vector2(LIST_W + 38, 52), Vector2(PANEL_W - LIST_W - 54, PANEL_H - 64))

func _build_detail_pane(pos: Vector2, area: Vector2) -> void:
	var col := VBoxContainer.new()
	col.position = pos
	col.size = area
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	col.add_child(top)
	detail_icon_holder = CenterContainer.new()
	detail_icon_holder.custom_minimum_size = Vector2(72, 72)
	top.add_child(detail_icon_holder)
	var head := VBoxContainer.new()
	head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_theme_constant_override("separation", 2)
	top.add_child(head)
	detail_name = _label("", 20, COL_TEXT)
	head.add_child(detail_name)
	detail_sub = _label("", 12, COL_HEADER)
	head.add_child(detail_sub)
	detail_fx = _label("", 12, COL_OK)
	detail_fx.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_child(detail_fx)

	detail_hint = _label("", 13, Color(0.86, 0.8, 0.66))
	detail_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(detail_hint)

	col.add_child(_label("Ingredientes", 13, COL_HEADER))
	ingredients_box = VBoxContainer.new()
	ingredients_box.add_theme_constant_override("separation", 4)
	col.add_child(ingredients_box)

	station_label = _label("", 13, COL_OK)
	station_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(station_label)

	var push := Control.new()
	push.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(push)

	# Craft feedback lives IN the panel (HUD notifications sit underneath it, half-hidden).
	feedback_label = _label("", 14, COL_OK)
	feedback_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	feedback_label.custom_minimum_size = Vector2(0, 20)
	col.add_child(feedback_label)

	craft_btn = Button.new()
	craft_btn.text = "Criar"
	craft_btn.focus_mode = Control.FOCUS_NONE  # Space is dodge: a focused button would craft on it
	craft_btn.custom_minimum_size = Vector2(0, 46)
	craft_btn.add_theme_font_size_override("font_size", 17)
	craft_btn.pressed.connect(_on_craft_btn)
	col.add_child(craft_btn)

	reason_label = _label("", 12, COL_BAD)
	reason_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reason_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	reason_label.custom_minimum_size = Vector2(0, 34)  # 2 lines reserved: the button never jumps
	col.add_child(reason_label)

## Rows are built once (recipes are static); state is refreshed in place.
func _build_rows() -> void:
	# Group by category (in order of first appearance) — the recipe array itself interleaves them.
	var by_result := {}
	var by_cat := {}
	for recipe in CraftingSystem.get_all_recipes():
		by_result[recipe.result_item] = int(by_result.get(recipe.result_item, 0)) + 1
		if not by_cat.has(recipe.category):
			by_cat[recipe.category] = []
		by_cat[recipe.category].append(recipe)
	for cat in by_cat:
		var h := _label(CATEGORY_NAMES.get(cat, str(cat).capitalize()), 12, COL_HEADER)
		if not _rows.is_empty():
			h.custom_minimum_size = Vector2(0, 26)
			h.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		recipe_list.add_child(h)
		_headers[cat] = h
		for recipe in by_cat[cat]:
			_rows.append(_make_row(recipe, int(by_result[recipe.result_item]) > 1))

func _make_row(recipe, shared_result: bool) -> Dictionary:
	var btn := Button.new()
	btn.toggle_mode = true
	btn.button_group = _group
	btn.focus_mode = Control.FOCUS_NONE
	btn.custom_minimum_size = Vector2(LIST_W - 16, 34)
	btn.tooltip_text = ItemDatabase.tooltip(recipe.result_item)
	for st in ["normal", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, _row_style(Color(0, 0, 0, 0), false))
	btn.add_theme_stylebox_override("hover", _row_style(Color(1, 1, 1, 0.06), false))
	btn.add_theme_stylebox_override("pressed", _row_style(Color(0.45, 0.35, 0.2, 0.45), true))
	btn.add_theme_stylebox_override("hover_pressed", _row_style(Color(0.5, 0.4, 0.24, 0.5), true))
	btn.pressed.connect(_select.bind(recipe))
	btn.gui_input.connect(_on_row_input.bind(recipe))
	recipe_list.add_child(btn)

	var hb := HBoxContainer.new()
	hb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hb.offset_left = 8
	hb.offset_right = -8
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(hb)
	hb.add_child(_make_icon(recipe.result_item, 26.0))
	var nm := _label(_recipe_name(recipe, shared_result), 13, COL_TEXT)
	nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nm.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nm.clip_text = true
	hb.add_child(nm)
	var status := _label("", 13, COL_OK)
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hb.add_child(status)
	return {"recipe": recipe, "button": btn, "name": nm, "status": status}

func _row_style(bg: Color, selected: bool) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(4)
	if selected:
		s.border_width_left = 3
		s.border_color = COL_GOLD
	return s

# ── Open / close / live updates ────────────────────────────────────────────

func setup(p: Player) -> void:
	player = p
	player.inventory.inventory_changed.connect(_on_inventory_changed)

func _process(delta: float) -> void:
	if Input.is_action_just_pressed("open_crafting"):
		if is_open:
			hide_menu()
		else:
			show_menu()
	if not is_open or player == null:
		return
	# Walking up to (or away from) a campfire/workbench flips recipes live.
	_near_poll -= delta
	if _near_poll <= 0.0:
		_near_poll = 0.4
		var near := _nearby()
		if near != _near:
			_refresh()

func _input(event: InputEvent) -> void:
	if not is_open or _selected == null:
		return
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER):
		_craft(_selected)
		get_viewport().set_input_as_handled()

func show_menu() -> void:
	if _rows.is_empty():
		_build_rows()
	is_open = true
	panel.visible = true
	_refresh()
	if _selected == null or not _row_for(_selected)["button"].visible:
		_select(_first_visible(true))

func hide_menu() -> void:
	is_open = false
	panel.visible = false

func _on_inventory_changed() -> void:
	if is_open:
		_refresh()

func _on_filter_toggled(on: bool) -> void:
	_only_craftable = on
	_refresh()
	if _selected == null or not _row_for(_selected)["button"].visible:
		_select(_first_visible(false))

# ── State ──────────────────────────────────────────────────────────────────

func _nearby() -> Array:
	var near := GameManager.get_nearby_structures(player.global_position, STATION_RADIUS)
	near.sort()
	return near

func _refresh() -> void:
	if player == null:
		return
	_near = _nearby()
	var visible_per_cat := {}
	var any_visible := false
	for row in _rows:
		var recipe = row["recipe"]
		var can := CraftingSystem.can_craft(recipe, player.inventory.items, _near)
		(row["name"] as Label).add_theme_color_override("font_color", COL_TEXT if can else COL_DIM)
		(row["status"] as Label).text = "✓" if can else ""
		var show_row := can or not _only_craftable
		(row["button"] as Button).visible = show_row
		if show_row:
			visible_per_cat[recipe.category] = true
			any_visible = true
	for cat in _headers:
		(_headers[cat] as Label).visible = visible_per_cat.has(cat)
	empty_label.visible = not any_visible
	_update_detail()

func _select(recipe) -> void:
	_selected = recipe
	# set_pressed_no_signal bypasses the ButtonGroup's exclusivity — unpress the others by hand.
	for row in _rows:
		(row["button"] as Button).set_pressed_no_signal(row["recipe"] == recipe)
	_update_detail()

func _on_craft_btn() -> void:
	if _selected != null:
		_craft(_selected)

## Double-click a row = craft it (the first click of the pair already selected it).
func _on_row_input(event: InputEvent, recipe) -> void:
	var mb := event as InputEventMouseButton
	if mb != null and mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and mb.double_click:
		_select(recipe)
		_craft(recipe)

func _update_detail() -> void:
	for c in detail_icon_holder.get_children():
		c.queue_free()
	for c in ingredients_box.get_children():
		c.queue_free()
	if _selected == null or player == null:
		detail_name.text = "Nenhuma receita"
		detail_sub.text = ""
		detail_fx.text = ""
		detail_hint.text = ""
		station_label.text = ""
		craft_btn.disabled = true
		reason_label.text = ""
		return
	var r = _selected
	var id: String = r.result_item
	detail_icon_holder.add_child(_make_icon(id, 64.0))
	detail_name.text = _item_name(id) + ("  ×%d" % r.result_amount if r.result_amount > 1 else "")
	var owned := player.inventory.get_count(id)
	detail_sub.text = CATEGORY_NAMES.get(r.category, r.category) + ("  ·  você tem %d" % owned if owned > 0 else "")
	var tip := ItemDatabase.tooltip(id).split("\n")
	detail_fx.text = tip[1] if tip.size() > 1 else ""
	detail_fx.visible = detail_fx.text != ""
	detail_hint.text = ITEM_HINTS.get(id, "")
	detail_hint.visible = detail_hint.text != ""

	for ing in r.ingredients:
		var need: int = r.ingredients[ing]
		var have := player.inventory.get_count(ing)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		hb.add_child(_make_icon(ing, 24.0))
		var nm := _label(_item_name(ing), 13, COL_TEXT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hb.add_child(nm)
		hb.add_child(_label("%d / %d" % [have, need], 13, COL_OK if have >= need else COL_BAD))
		ingredients_box.add_child(hb)

	if r.requires_structure == "":
		station_label.visible = false
	else:
		station_label.visible = true
		var st := _item_name(r.requires_structure)
		if r.requires_structure in _near:
			station_label.text = "✓ Perto de: %s" % st
			station_label.add_theme_color_override("font_color", COL_OK)
		else:
			station_label.text = "Precisa estar perto de: %s" % st
			station_label.add_theme_color_override("font_color", COL_BAD)

	var can := CraftingSystem.can_craft(r, player.inventory.items, _near)
	craft_btn.disabled = not can
	craft_btn.text = "Criar %s" % _item_name(id)
	reason_label.text = "" if can else _why_not(r)

func _why_not(r) -> String:
	if CraftingSystem.result_would_overflow(r, player.inventory.items):
		var data = ItemDatabase.get_item(r.result_item)
		return "Você já carrega o máximo desse item (%d)" % data.max_stack
	var parts := PackedStringArray()
	var miss := PackedStringArray()
	for ing in r.ingredients:
		var lack: int = int(r.ingredients[ing]) - player.inventory.get_count(ing)
		if lack > 0:
			miss.append("%s ×%d" % [_item_name(ing), lack])
	if not miss.is_empty():
		parts.append("Faltam: " + ", ".join(miss))
	if r.requires_structure != "" and not r.requires_structure in _near:
		parts.append("Chegue perto de: " + _item_name(r.requires_structure))
	return "\n".join(parts)

func _craft(recipe) -> void:
	if player == null:
		return
	_near = _nearby()
	if not CraftingSystem.can_craft(recipe, player.inventory.items, _near):
		Audio.play_sfx("click")
		return
	var new_inventory := CraftingSystem.apply_craft(recipe, player.inventory.items)
	player.inventory.apply_crafting_result(new_inventory)  # emits inventory_changed → _refresh
	Audio.play_sfx("craft")
	var label := _item_name(recipe.result_item) + (" ×%d" % recipe.result_amount if recipe.result_amount > 1 else "")
	_show_feedback("✓ Criado: %s  (agora você tem %d)" % [label, player.inventory.get_count(recipe.result_item)])
	_pulse_icon()
	# Structures are NOT auto-placed — they go to the inventory as an item. Select one on the
	# hotbar to enter placement mode (a grid ghost) and left-click to set it down. See Player.

func _show_feedback(text: String) -> void:
	feedback_label.text = text
	feedback_label.modulate.a = 1.0
	if _feedback_tween:
		_feedback_tween.kill()
	_feedback_tween = create_tween()
	_feedback_tween.tween_interval(1.2)
	_feedback_tween.tween_property(feedback_label, "modulate:a", 0.0, 0.6)

## A quick pop on the big icon so each craft registers, even repeated ones.
func _pulse_icon() -> void:
	detail_icon_holder.pivot_offset = detail_icon_holder.size * 0.5
	detail_icon_holder.scale = Vector2(1.25, 1.25)
	var tw := create_tween()
	tw.tween_property(detail_icon_holder, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ── Helpers ────────────────────────────────────────────────────────────────

func _row_for(recipe) -> Dictionary:
	for row in _rows:
		if row["recipe"] == recipe:
			return row
	return {}

func _first_visible(prefer_craftable: bool):
	if prefer_craftable:
		for row in _rows:
			if (row["button"] as Button).visible and (row["status"] as Label).text != "":
				return row["recipe"]
	for row in _rows:
		if (row["button"] as Button).visible:
			return row["recipe"]
	return null

func _item_name(id: String) -> String:
	var d = ItemDatabase.get_item(id)
	return d.display_name if d else id

## Two recipes for the same item (bandage from grass OR cloth): name the alternative by its first
## ingredient so the rows aren't twins.
func _recipe_name(recipe, shared_result: bool) -> String:
	var n := _item_name(recipe.result_item)
	if shared_result and recipe.id != recipe.result_item and not recipe.ingredients.is_empty():
		n += " · de " + _item_name(str(recipe.ingredients.keys()[0])).to_lower()
	return n

func _label(text: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## Item icon, or a rounded swatch with the item's initial when there's no sprite (raft, bed…).
func _make_icon(id: String, px: float) -> Control:
	var tex := Assets.item_icon(id)
	if tex:
		var tr := TextureRect.new()
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE  # the 256px icon must not size the row
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture = tex
		tr.custom_minimum_size = Vector2(px, px)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	var data = ItemDatabase.get_item(id)
	var sw := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = data.color if data else Color(0.5, 0.5, 0.5)
	st.set_corner_radius_all(int(px * 0.18))
	st.set_border_width_all(1)
	st.border_color = st.bg_color.darkened(0.4)
	sw.add_theme_stylebox_override("panel", st)
	sw.custom_minimum_size = Vector2(px, px)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var letter := _label(_item_name(id).substr(0, 1), int(px * 0.5), Color(1, 1, 1, 0.9))
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	letter.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.5))
	sw.add_child(letter)
	return sw
