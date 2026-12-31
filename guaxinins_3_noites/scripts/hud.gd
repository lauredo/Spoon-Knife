class_name Hud
extends CanvasLayer

var game: Game
var _root: Control
var _phase: Label
var _time: ProgressBar
var _time_fill: StyleBoxFlat
var _coins: Label
var _slots: Array = []   # Q, R, F e, no Paladino, a postura
var _gauge: ProgressBar
var _gauge_l: Label
var _castbar: ProgressBar
var _buffs: Label
var _camps: Label
var _items: HFlowContainer
var _prompt: Label
var _loot: Control
var _map: Control
var _coin_seen := 0
var _kills: Label
var _team: VBoxContainer
var _rows: Dictionary = {}
var _ups: HBoxContainer
var _pot: PotSlot
var _banner: Label
var _banner_sub: Label
var _toasts: VBoxContainer
var _boss: Control
var _boss_l: Label
var _boss_n: Label
var _offer_t: Label
var _room: Label
var _boss_bar: ProgressBar
var _boss_ticks: Array = []
var _champ := -1          # mini chefe mostrado na barra
var _hurt: ColorRect
var _offer: Control
var _cards: HBoxContainer
var _wait: Label
var _ids: Array = []
var _end: Control
var _menu: Control
var _hint: Label
var _hurt_k := 0.0
var _fog_l: Label
var _fog_k := 0.0
var _gate_p: Control      # tela de escolher a entrada
var _gate_map: Chart
var _gate_who: Label
var _big: Control         # mapa inteiro (M)
var _point: Pointer
var touch: Touch = null   # só no celular
var _slow := 0.0
var _eased := false

func _ready() -> void:
	layer = 5
	_root = Control.new()
	_root.theme = Ui.theme()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_hurt = ColorRect.new()
	_hurt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = "shader_type canvas_item; uniform float k = 0.0; uniform float fog = 0.0; void fragment(){ vec2 p = UV * 2.0 - 1.0; float v = smoothstep(0.55, 1.35, length(p)); COLOR = vec4(mix(vec3(0.85, 0.08, 0.10), vec3(0.36, 0.12, 0.62), fog), v * max(k, fog * 0.85)); }"
	var sm := ShaderMaterial.new()
	sm.shader = sh
	_hurt.material = sm
	_root.add_child(_hurt)

	var top := VBoxContainer.new()
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_theme_constant_override("separation", 2)
	_place(top, Control.PRESET_CENTER_TOP, Vector2(-150, 20), Vector2(300, 60))
	_phase = Ui.label("", 26, Ui.PAPER, 9)
	_phase.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_phase)
	_time = _bar(Ui.SUN, 7)
	_time.custom_minimum_size = Vector2(300, 14)
	_time_fill = _time.get_theme_stylebox("fill")
	top.add_child(_time)
	_fog_l = Ui.label("", 18, Color("d9b8ff"), 8)
	_fog_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(_fog_l)
	_point = Pointer.new()
	_point.game = game
	_point.set_anchors_preset(Control.PRESET_FULL_RECT)
	_point.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_point)
	var ret := Reticle.new()
	ret.game = game
	ret.set_anchors_preset(Control.PRESET_FULL_RECT)
	ret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(ret)
	# Direita: minimapa, moedas e acampamentos
	_map = Chart.new()
	_map.game = game
	_place(_map, Control.PRESET_TOP_RIGHT, Vector2(-196, 18), Vector2(178, 178))
	_coins = Ui.label("", 26, Ui.SUN, 9)
	_place(_coins, Control.PRESET_TOP_RIGHT, Vector2(-320, 200), Vector2(302, 34))
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_camps = Ui.label("", 16, Ui.PAPER, 7)
	_place(_camps, Control.PRESET_TOP_RIGHT, Vector2(-320, 234), Vector2(302, 24))
	_camps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_camps.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_items = HFlowContainer.new()
	_items.alignment = FlowContainer.ALIGNMENT_BEGIN
	_place(_items, Control.PRESET_BOTTOM_LEFT, Vector2(18, -78), Vector2(400, 0))
	_items.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_prompt = Ui.label("", 22, Ui.PAPER, 10)
	_place(_prompt, Control.PRESET_CENTER, Vector2(-350, 118), Vector2(700, 60))
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_team = VBoxContainer.new()
	_team.add_theme_constant_override("separation", 8)
	_place(_team, Control.PRESET_TOP_LEFT, Vector2(18, 24), Vector2(260, 200))
	_ups = HBoxContainer.new()
	_ups.add_theme_constant_override("separation", 6)
	_place(_ups, Control.PRESET_BOTTOM_LEFT, Vector2(18, -66), Vector2(700, 50))
	_hint = Ui.label("WASD andar   ·   Clique atacar (pode segurar)   ·   Q R F skills   ·   Espaço esquivar   ·   E usar   ·   V poção   ·   Tab travar alvo   ·   M mapa%s" % ("   ·   C trocar postura" if game.states[game.me].cls == "paladino" else ""), 15, Color(1, 1, 1, 0.8), 6)
	_place(_hint, Control.PRESET_CENTER_BOTTOM, Vector2(-600, -166), Vector2(1200, 24))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_skill_bar()
	_boss = VBoxContainer.new()
	_place(_boss, Control.PRESET_CENTER_TOP, Vector2(-280, 106), Vector2(560, 50))
	_boss_l = Ui.label("", 20, Color("ffb3a6"), 8)
	_boss_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(_boss_l)
	_boss_bar = _bar(Color("ff4d3d"), 9)
	_boss_bar.custom_minimum_size = Vector2(560, 20)
	_boss.add_child(_boss_bar)
	for f: float in [0.33, 0.66]:   # nas marcas ele muda de fase
		var tick := ColorRect.new()
		tick.color = Color(0.08, 0.06, 0.14, 0.9)
		tick.position = Vector2(560 * f - 2, 0)
		tick.size = Vector2(4, 20)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_boss_bar.add_child(tick)
	_boss_n = Ui.label("", 17, Ui.PAPER, 8)   # o truque do chefe, ou a brecha aberta
	_boss_n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(_boss_n)
	_boss.visible = false
	_boss_ticks = _boss_bar.get_children()

	_banner = Ui.label("", 60, Ui.PAPER, 18)
	_place(_banner, Control.PRESET_CENTER, Vector2(-500, -250), Vector2(1000, 80))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub = Ui.label("", 25, Ui.PAPER, 10)
	_place(_banner_sub, Control.PRESET_CENTER, Vector2(-500, -172), Vector2(1000, 40))
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.modulate.a = 0.0
	_banner_sub.modulate.a = 0.0
	_toasts = VBoxContainer.new()
	_toasts.alignment = BoxContainer.ALIGNMENT_END
	_place(_toasts, Control.PRESET_CENTER_BOTTOM, Vector2(-350, -335), Vector2(700, 150))

	if Ui.touch:
		_touch_layout()
	_build_offer()
	refresh_ups()

## No celular os cantos de baixo são dos polegares: cartas e itens vão para o meio.
func _touch_layout() -> void:
	touch = Touch.new()
	touch.game = game
	touch.hud = self
	for sl: Control in _slots:
		sl.get_parent().remove_child(sl)
		touch.add_child(sl)
	_root.remove_child(_pot)
	touch.add_child(_pot)
	_root.add_child(touch)
	_put(_hint, Control.PRESET_CENTER_BOTTOM, Vector2(-330, -178), Vector2(660, 24))
	_put(_ups, Control.PRESET_CENTER_BOTTOM, Vector2(-250, -56), Vector2(500, 50))
	_ups.alignment = BoxContainer.ALIGNMENT_CENTER
	_ups.scale = Vector2.ONE * 0.8
	_ups.pivot_offset = Vector2(250, 50)
	_put(_gauge, Control.PRESET_CENTER_BOTTOM, Vector2(-130, -84), Vector2(260, 20))
	_put(_gauge_l, Control.PRESET_CENTER_BOTTOM, Vector2(-130, -86), Vector2(260, 22))
	_put(_buffs, Control.PRESET_CENTER_BOTTOM, Vector2(-300, -114), Vector2(600, 24))
	_put(_toasts, Control.PRESET_CENTER_BOTTOM, Vector2(-330, -330), Vector2(660, 150))
	_items.visible = false   # ficam no menu de pausa

func _put(c: Control, preset: Control.LayoutPreset, off: Vector2, sz: Vector2) -> void:
	_root.remove_child(c)
	_place(c, preset, off, sz)

func _place(c: Control, preset: Control.LayoutPreset, off: Vector2, sz: Vector2) -> void:
	_root.add_child(c)
	c.set_anchors_preset(preset)
	if preset in [Control.PRESET_TOP_LEFT, Control.PRESET_BOTTOM_LEFT]:
		off.x += Ui.inset()
	elif preset == Control.PRESET_TOP_RIGHT:
		off.x -= Ui.inset()
	c.offset_left = off.x
	c.offset_top = off.y
	c.offset_right = off.x + sz.x
	c.offset_bottom = off.y + sz.y
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _bar(col: Color, radius: int) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.step = 0.0
	b.add_theme_stylebox_override("background", Ui.box(Color(0.08, 0.06, 0.14, 0.75), radius, 0, Color.WHITE, 0))
	b.add_theme_stylebox_override("fill", Ui.box(col, radius, 0, Color.WHITE, 0))
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

# ── Cartas de upgrade ───────────────────────────────────────────────────────

func _build_offer() -> void:
	_offer = Control.new()
	_offer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offer.visible = false
	_root.add_child(_offer)
	var dim := ColorRect.new()
	dim.color = Color(0.07, 0.05, 0.13, 0.62)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_offer.add_child(dim)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 22)
	_offer.add_child(v)
	var t := Ui.label("ACAMPAMENTO LIMPO!", 46, Ui.SUN, 14)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_offer_t = t
	_room = Ui.label("", 20, Ui.PAPER, 8)   # quantos lugares ainda tem
	_room.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_room)
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 22)
	v.add_child(_cards)
	_wait = Ui.label("", 20, Ui.PAPER, 8)
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_wait)

func offering() -> bool:
	return _offer.visible and not _ids.is_empty()

func show_boss(kind: int) -> void:
	_boss_l.text = Data.ENEMIES[kind]["name"]
	_boss_bar.value = 1.0

func boss_note(t: String, open: bool) -> void:
	_boss_n.text = t
	_boss_n.add_theme_color_override("font_color", Color("9dff8a") if open else Ui.PAPER)
	_boss_n.add_theme_font_size_override("font_size", 23 if open else 17)

func show_offer(ids: Array, ups: Dictionary, why: String) -> void:
	_ids = ids
	_offer_t.text = why
	var me: PState = game.states[game.me]
	var room := "Aprimoramentos: %d de %d   ·   Troféus: %d de %d" % [me.filled("seu"), Data.MAX_TRAITS, me.filled("trofeu"), Data.MAX_TROPHIES]
	_room.text = room if not me.full("seu") else room + "\nLugares cheios: agora você melhora o que já tem ou troca de arma."
	for c in _cards.get_children():
		c.queue_free()
	Ui.speak(_wait, "Clique ou aperte 1, 2, 3")
	for i in ids.size():
		_cards.add_child(_card(i, ids[i], int(ups.get(ids[i], 0))))
	_offer.visible = true
	_offer.modulate.a = 0.0
	create_tween().tween_property(_offer, "modulate:a", 1.0, 0.12)

func hide_offer() -> void:
	_ids = []
	_offer.visible = false
	if _gate_p != null:
		_gate_p.queue_free()
		_gate_p = null

# ── Por onde entrar, e o mapa inteiro ───────────────────────────────────────

const LEGEND := [["Chefe de hoje", "ff4d3d"], ["Mini chefe: item raro e troféu", "ff9a3d"], ["Arsenal: arma nova", "d9a8ff"], ["Acampamento: 1 carta (maior = mais forte)", "ff7a5c"], ["Desafio", "b06bff"], ["Loja", "ff7a6b"], ["Baú", "ffd257"]]

func _legend(v: Container) -> void:
	for q: Array in LEGEND:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 9)
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(14, 14)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.add_theme_stylebox_override("panel", Ui.box(Color(q[1]), 7, 2, Ui.INK, 0))
		h.add_child(dot)
		h.add_child(Ui.label(q[0], 15, Color(1, 1, 1, 0.9)))
		v.add_child(h)

func show_gates() -> void:
	if _big != null:
		toggle_map()
	if _gate_p != null:
		_gate_p.queue_free()
	_gate_p = Control.new()
	_gate_p.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(_gate_p)
	var dim := ColorRect.new()
	dim.color = Color(0.09, 0.06, 0.16, 0.93)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gate_p.add_child(dim)
	var h := HBoxContainer.new()
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 34)
	_gate_p.add_child(h)
	_gate_map = Chart.new()
	_gate_map.game = game
	_gate_map.full = true
	_gate_map.custom_minimum_size = Vector2(640, 640)
	_gate_map.size = Vector2(640, 640)
	_gate_map.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_gate_map)
	var list := game.gates()
	for k in list.size():
		var z := 60.0 if Ui.touch else 40.0
		var b := Ui.button(str(k + 1), Ui.SUN, _go.bind(k), z)
		b.add_theme_font_size_override("font_size", 26 if Ui.touch else 20)
		b.custom_minimum_size = Vector2(z, z)
		b.size = Vector2(z, z)
		b.position = Vector2(320, 320) + (list[k]["p"] as Vector2) * 320.0 / (Data.MAP_H + 3.0) - Vector2(z, z) * 0.5
		_gate_map.add_child(b)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(430, 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 9)
	h.add_child(v)
	v.add_child(Ui.label("DIA %d DE %d" % [game.day, Data.DAYS], 40, Ui.SUN, 10))
	v.add_child(Ui.label("Por onde você entra?", 25, Ui.PAPER, 6))
	for row: Array in [["Chefe de hoje: %s" % Data.nice(game.tonight()), 20, Color("ff9d8f")],
			["A névoa fecha em volta dele durante o dia. Fora do círculo, ela tira a sua vida.", 16, Color(1, 1, 1, 0.88)],
			["Escolha um lado, fique forte no caminho e chegue lá antes da noite.", 16, Color(1, 1, 1, 0.88)],
			["São %d noites neste mesmo mapa: a cada uma, o chefe aparece em outro canto." % Data.DAYS, 16, Color(1, 1, 1, 0.88)]]:
		var l := Ui.label(row[0], row[1], row[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	v.add_child(HSeparator.new())
	_legend(v)
	v.add_child(HSeparator.new())
	_gate_who = Ui.label("Clique num número ou aperte 1 a 8", 18, Ui.PAPER, 6)
	v.add_child(_gate_who)

func _go(k: int) -> void:
	if _gate_p == null:
		return
	Sfx.play("click", -4.0)
	game.enter(k)

func gate_seen() -> void:
	if _gate_p == null:
		return
	var out := PackedStringArray()
	for s: PState in game.states.values():
		out.append("%s: %s" % [s.name, World.SIDE_NAMES[s.gate] if s.gate >= 0 else "escolhendo..."])
	Ui.speak(_gate_who, "\n".join(out))

func toggle_map() -> void:
	if _big != null:
		_big.queue_free()
		_big = null
		return
	if _offer.visible or _gate_p != null or _end != null:
		return
	_big = PanelContainer.new()
	_big.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.07, 0.18, 0.90), 18, 3, Ui.SUN, 14))
	_big.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_place(_big, Control.PRESET_CENTER, Vector2(-455, -300), Vector2(910, 600))
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_big.add_child(h)
	var c := Chart.new()
	c.game = game
	c.full = true
	c.custom_minimum_size = Vector2(572, 572)
	h.add_child(c)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 10)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(v)
	v.add_child(Ui.label(Data.MAPS[game.map]["nome"], 21, Ui.SUN))
	_legend(v)
	v.add_child(Ui.label("Tracejado: próximo círculo\nRoxo: névoa\n\nM fecha. O jogo não para!", 15, Color(1, 1, 1, 0.8)))

## Seta que aponta o lugar do chefe, com a distância.
## Marca de quem está travado.
class Reticle extends Control:
	var game: Game
	var _e: Ent
	var _pop := 0.0
	func _process(d: float) -> void:
		_pop = maxf(0.0, _pop - d * 5.0)
		if game.lock != _e:
			_e = game.lock
			_pop = 1.0
		queue_redraw()
	func _draw() -> void:
		if _e == null or game.over:
			return
		var p := game._shown(_e)
		var size3 := float(Data.ENEMIES[_e.kind].get("size", 1.0)) * (1.4 if _e.elite else 1.0)
		var c := game.cam.unproject_position(Vector3(p.x, _e.h + 0.55 * size3, p.y))
		var r := clampf(game.cam.unproject_position(Vector3(p.x + _e.r + 0.35, _e.h + 0.55 * size3, p.y)).x - c.x, 26.0, 110.0) * (1.0 + 0.7 * _pop)
		for q: Array in [[Ui.INK, 9.0], [Color("ff5a4a").lerp(Color.WHITE, _pop), 4.5]]:
			for k in 4:
				var a := PI / 4.0 + k * PI / 2.0
				draw_arc(c, r, a - 0.38, a + 0.38, 10, q[0], q[1], true)
		draw_circle(c, 5.5, Ui.INK)
		draw_circle(c, 3.2, Color.WHITE)

class Pointer extends Control:
	var game: Game
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if game == null or not game.running or game.gating or game.over or not game.states.has(game.me) or game.dawn_t > 0.0:
			return
		var to := game.zone_c
		if game.boss_frac >= 0.0:
			var b := game._boss_ent()
			if b != null:
				to = b.pos
		var v: Vector2 = to - game.states[game.me].pos
		if v.length() < 15.0:
			return
		var dir := Vector2(v.x, v.y * 0.84).normalized()
		var fogged := game.in_fog(game.states[game.me].pos)
		var p := size * 0.5 + dir * Vector2(size.x * 0.27, size.y * 0.22)
		var col := Color("ff5a4a") if not fogged else Color("e0a8ff").lerp(Color.WHITE, 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.012))
		var side := dir.orthogonal()
		for k: Array in [[3.0, Ui.INK], [0.0, col]]:
			var g: float = k[0]
			draw_circle(p, 13.0 + g, k[1])
			draw_colored_polygon(PackedVector2Array([p + dir * (30.0 + g * 1.6), p + dir * 9.0 + side * (12.0 + g), p + dir * 9.0 - side * (12.0 + g)]), k[1])
		for s: float in [-1.0, 1.0]:
			draw_circle(p + Vector2(s * 4.6, 0), 2.8, Ui.INK)
		var t := "%d m" % roundi(v.length())
		var f := Ui.font()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var o := p + Vector2(-w * 0.5, 36.0 if dir.y < 0.5 else -24.0)
		draw_string_outline(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 7, Ui.INK)
		draw_string(f, o, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)

func choose(i: int) -> void:
	if i < 0 or _ids.is_empty():
		return
	i = mini(i, _ids.size() - 1)
	Sfx.play("click", -4.0)
	for k in _cards.get_child_count():
		_cards.get_child(k).modulate = Color.WHITE if k == i else Color(1, 1, 1, 0.25)
		_cards.get_child(k).disabled = true
	_ids = []
	Ui.speak(_wait, "Esperando a turma escolher..." if game.states.size() > 1 else "")
	game.pick(i)

func _card(i: int, id: String, lv: int) -> Button:
	var cls: String = game.states[game.me].cls
	var u := Data.up_info(id, cls)
	var col: Color = Data.KIND_COL[u["kind"]]
	var b := Button.new()
	b.custom_minimum_size = Vector2(290, 385)
	for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
		var s := Ui.box(Color("fff3dc") if st != "hover" else Color.WHITE, 22, 5, col if st != "hover" else col.lightened(0.25), 18)
		s.border_width_bottom = 11
		s.shadow_color = Color(0, 0, 0, 0.35)
		s.shadow_size = 10 if st == "hover" else 5
		if st == "focus":
			s = Ui.box(Color(0, 0, 0, 0), 22, 5, Color.WHITE, 18)
		b.add_theme_stylebox_override(st, s)
	b.pressed.connect(choose.bind(i))
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 20)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 9)
	b.add_child(v)
	var slot := Data.slot_of(id)
	var tag := "  ·  " + id.to_upper() if id in ["q", "r", "f"] else ("  ·  NOVO" if slot != "" and lv == 0 else "")
	var kind := Ui.label("%s%s" % [Data.KIND_NAME[u["kind"]], tag], 14, col.darkened(0.38))
	kind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(kind)
	var ic := Ui.Icon.new(icon_id(id, cls), 92)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	v.add_child(ic)
	var nm := Ui.label(u["nome"], 22, Ui.INK)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(nm)
	var ds := Ui.label(u["desc"], 16, Color("5b4f6b"))
	ds.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ds.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ds.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(ds)
	var foot := "   ·   nível %d" % (lv + 1) if int(u["max"]) < 99 else ""
	if id[0] == "w" and id.length() == 2:
		foot = "   ·   troca a atual" if game.states[game.me].lv("w") > 0 else "   ·   muda seus golpes"
	var ft := Ui.label("%d%s" % [i + 1, foot], 15, col.darkened(0.38))
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ft)
	return b

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("map"):
		toggle_map()
	if e.is_action_pressed("ui_cancel") and _end == null:
		if _big != null:
			toggle_map()
		elif game.aiming >= 0:
			game.aiming = -1
		else:
			_toggle_menu()
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and offering():
		var n := k.keycode - KEY_1
		if n >= 0 and n < _ids.size():
			choose(n)
	elif k != null and k.pressed and not k.echo and _gate_p != null and k.keycode >= KEY_1 and k.keycode <= KEY_8:
		_go(k.keycode - KEY_1)

# ── Painéis ─────────────────────────────────────────────────────────────────

const UP := 40   # nove lugares cabem antes do botão de postura

func _up_icon(s: PState, id: String) -> void:
	var ic := Ui.Icon.new(icon_id("w%d" % s.lv("w") if id == "arma" and s.lv("w") > 0 else id, s.cls), UP)
	var l := Ui.label(str(s.lv(id)), 16, Color.WHITE, 7)
	l.position = Vector2(26, 19)
	ic.add_child(l)
	_ups.add_child(ic)

func refresh_ups() -> void:
	if _ups == null or not game.states.has(game.me):
		return
	for c in _ups.get_children():
		c.queue_free()
	var s: PState = game.states[game.me]
	_up_icon(s, "arma")
	for q: Array in [["seu", Data.MAX_TRAITS], ["trofeu", Data.MAX_TROPHIES]]:   # Q, R e F aparecem na barra de skills
		for id: String in s.ups:
			if Data.slot_of(id) == q[0]:
				_up_icon(s, id)
		for k in int(q[1]) - s.filled(q[0]):   # lugares vazios
			var e := Panel.new()
			e.custom_minimum_size = Vector2(UP, UP)
			e.mouse_filter = Control.MOUSE_FILTER_IGNORE
			e.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.08, 0.16, 0.35), 12, 2, Color(Data.KIND_COL[q[0]], 0.45)))
			_ups.add_child(e)
	for c in _items.get_children():
		c.queue_free()
	if s.lv("w") > 0:
		var w := s.weapon()
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.08, 0.16, 0.85), 8, 3, w["cor"], 6))
		p.add_child(Ui.label(w["nome"], 16, (w["cor"] as Color).lightened(0.35)))
		_items.add_child(p)
	for id: String in s.items:
		var it: Dictionary = Data.ITEMS[id]
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", Ui.box(Color(0.10, 0.08, 0.16, 0.72), 8, 2, Data.RAR_COL[it["r"]], 5))
		p.add_child(Ui.label("%s%s" % [it["nome"], "  ×%d" % s.items[id] if s.items[id] > 1 else ""], 13, Data.RAR_COL[it["r"]].lightened(0.35)))
		_items.add_child(p)

func _team_row(s: PState) -> Dictionary:
	var col: Color = Raccoon.COLORS[s.color]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	var nm := Ui.label(s.name, 17 if s.id != game.me else 20, col.lightened(0.35), 7)
	v.add_child(nm)
	var b := _bar(col, 7)
	b.custom_minimum_size = Vector2(230 if s.id == game.me else 170, 20 if s.id == game.me else 13)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	v.add_child(b)
	var hp := Ui.label("", 14, Color.WHITE, 6)
	hp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp.visible = s.id == game.me
	b.add_child(hp)
	_team.add_child(v)
	if s.id == game.me:
		_team.move_child(v, 0)
	return {"v": v, "b": b, "hp": hp, "nm": nm}

func _process(d: float) -> void:
	if game == null or not game.states.has(game.me):
		return
	for id: int in _rows.keys():
		if not game.states.has(id):
			_rows[id]["v"].queue_free()
			_rows.erase(id)
	for s: PState in game.states.values():
		if not _rows.has(s.id):
			_rows[s.id] = _team_row(s)
		var r: Dictionary = _rows[s.id]
		r["b"].value = s.revive if s.downed else s.hp / maxf(1.0, s.max_hp)
		r["b"].modulate = Color(0.6, 1.0, 0.7) if s.downed else Color.WHITE
		r["hp"].text = "%d / %d" % [ceili(s.hp), int(s.max_hp)]
		r["nm"].text = "%s  ·  %s%s" % [s.name, s.info()["nome"], "  (caído!)" if s.downed else (_buff_text(s) if s.id != game.me else "")]
	_phase.text = "%s %d / %d" % ["Noite" if game.night else "Dia", game.day, Data.DAYS]
	if game.raid > 0:
		_phase.text = "Quarta noite"
	_time.value = clampf(game.clock / (Data.BOSS_AT if game.night else Data.DAY_LEN), 0.0, 1.0)
	_time_fill.bg_color = Color("ff6a5c") if game.night else Ui.SUN
	_time.visible = not game.night or game.boss_kind == 0   # à noite, a barra conta até o chefe
	if game.night and game.boss_kind == 0:
		_phase.text = "Noite %d  ·  chefe em %d s" % [game.day, maxi(0, ceili(Data.BOSS_AT - game.clock))]
	var mine: PState = game.states[game.me]
	_coins.text = "%d moedas" % mine.coins
	if mine.coins > _coin_seen:
		_coins.scale = Vector2.ONE * 1.12
	_coin_seen = mine.coins
	_coins.pivot_offset = Vector2(_coins.size.x, 17)
	_coins.scale = _coins.scale.lerp(Vector2.ONE, 1.0 - exp(-9.0 * d))
	var note := game.fog_note()
	_fog_l.text = note[0]
	_fog_l.modulate = Color("ff8fd8") if note[1] else Color.WHITE
	var left := 0
	var minis := 0
	for q in game.places:
		left += int(q["t"] == "camp" and q["on"])
		minis += int(q["t"] == "lair" and q["on"])
	_camps.text = "%d mini chefe%s  ·  %d %s" % [minis, "" if minis == 1 else "s", left, Data.MAPS[game.map]["camps"]]
	var smoky: bool = game.running and not game.gating and not mine.downed and game.dawn_t <= 0.0 and game.in_fog(mine.pos)
	if smoky and _fog_k == 0.0:
		toast("Você está na névoa! Corra para o círculo.", Color("e6c2ff"))
		Sfx.play("deny", -4.0, 0.7)
	_fog_k = move_toward(_fog_k, 1.0 if smoky else 0.0, d * 3.0)
	(_hurt.material as ShaderMaterial).set_shader_parameter("fog", _fog_k)
	_prompt.text = Ui.say(_prompt_text(mine))
	if touch != null and game.running and not game.paused:
		_ease(d)
	if game.aiming >= 0:
		_prompt.text = ("%s: solte para lançar  ·  volte ao centro para cancelar" if Ui.touch else "%s: clique para lançar  ·  botão direito cancela") % mine.skills()[game.aiming]["nome"]
	_skill_update(mine, d)
	var frac := game.boss_frac
	if frac < 0.0:
		frac = _near_champ(mine)
	_boss.visible = frac >= 0.0
	for t: Control in _boss_ticks:
		t.visible = game.boss_frac >= 0.0
	_boss_bar.value = lerpf(_boss_bar.value, maxf(frac, 0.0), 1.0 - exp(-10.0 * d))
	_hurt_k = maxf(0.0, _hurt_k - d * 2.2)
	var low: float = game.states[game.me].hp / maxf(1.0, game.states[game.me].max_hp)
	(_hurt.material as ShaderMaterial).set_shader_parameter("k", maxf(_hurt_k * 0.8, clampf(0.35 - low, 0.0, 0.35) * 1.3))
	if _hint.visible and game.running and game.day == 1 and game.clock > 14.0:
		_hint.visible = false

## Celular sofrendo por uns segundos: baixa a imagem um degrau, uma vez por partida.
func _ease(d: float) -> void:
	_slow = _slow + d if Engine.get_frames_per_second() < (27.0 if Meta.fps == 60 else 20.0) else maxf(0.0, _slow - d * 2.0)
	if _slow > 7.0 and not _eased and Meta.look > 0:
		_eased = true
		Meta.look -= 1
		Meta.save()
		game.world.set_look(Meta.look)
		toast("Imagem no %s para o jogo ficar mais liso. Dá para mudar na pausa." % Ui.LOOKS[Meta.look], Ui.SUN)

func hurt() -> void:
	_hurt_k = 1.0

## Sem chefe em cena, a barra mostra o mini chefe acordado mais perto.
func _near_champ(mine: PState) -> float:
	var best := 24.0
	var who: Ent = null
	for id: int in game.champ_frac:
		var e: Ent = game.by_id.get(id)
		if e != null and e.pos.distance_to(mine.pos) < best:
			best = e.pos.distance_to(mine.pos)
			who = e
	if who == null:
		_champ = -1
		return -1.0
	if _champ != who.id:
		_champ = who.id
		show_boss(who.kind)
		boss_note(Data.CHAMP_TIP[who.kind], false)
	return game.champ_frac[who.id]

func banner(t: String, sub: String, col: Color, hold := 2.0) -> void:
	_banner.text = t
	_banner_sub.text = sub
	_banner.add_theme_color_override("font_color", col)
	for l: Label in [_banner, _banner_sub]:
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.25)
		tw.tween_interval(hold)
		tw.tween_property(l, "modulate:a", 0.0, 0.6)

func toast(t: String, col: Color) -> void:
	var l := Ui.label(t, 21, col, 9)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toasts.add_child(l)
	if _toasts.get_child_count() > 4:
		_toasts.get_child(0).queue_free()
	var tw := l.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.5)
	tw.tween_callback(l.queue_free)

func _panel(title: String, col: Color) -> VBoxContainer:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(holder)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.box(Color(0.13, 0.10, 0.20, 0.94), 26, 4, col, 30))
	holder.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var t := Ui.label(title, 42, col, 8)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	return v

func _pair(a: Control, b: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(a)
	h.add_child(b)
	return h

func _toggle_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
		return
	var v := _panel("Pausa" if not Net.online else "O jogo continua...", Ui.SUN)
	_menu = v.get_parent().get_parent()
	var where := Ui.label("%s  ·  semente %d" % [Data.MAPS[game.map]["nome"], game.seed_n], 17, Color(1, 1, 1, 0.75))
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(where)
	v.add_child(Ui.button("Voltar ao jogo", Ui.LEAF, _toggle_menu))
	v.add_child(Ui.volume("vol_music"))
	v.add_child(Ui.volume("vol_sfx"))
	v.add_child(_pair(Ui.toggle("auto_atk", 290), Ui.toggle("lock", 290)))
	if touch != null:
		v.add_child(_pair(Ui.graphics(290, func() -> void: game.world.set_look(Meta.look)), Ui.frames(290)))
		var s: PState = game.states[game.me]
		var got := PackedStringArray()
		for id: String in s.items:
			got.append("%s%s" % [Data.ITEMS[id]["nome"], " ×%d" % s.items[id] if s.items[id] > 1 else ""])
		if not got.is_empty():
			var l := Ui.label("Itens: " + ", ".join(got), 15, Color(1, 1, 1, 0.85))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size.x = 520
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			v.add_child(l)
	v.add_child(Ui.button("Sair da partida", Color("ff8f80"), func() -> void: Net.closed.emit("")))

func show_end(win: bool, d: int, n: bool, caps: int, opened := "", raid := 0) -> void:
	if _big != null:
		toggle_map()
	if _menu != null:
		_toggle_menu()
	var v := _panel(Data.MAPS[game.map]["win"] if win else "A TURMA CAIU", Ui.SUN if win else Color("ff8f80"))
	_end = v.get_parent().get_parent()
	var sub := "%s não volta tão cedo. Três noites, três chefes no chão." % Data.nice(game.boss_kind) if win and game.boss_kind > 0 else "Vocês chegaram até %s %d." % ["a noite" if n else "o dia", d]
	if raid == 2:
		sub = "A Coisa do Bueiro voltou para o esgoto. Quatro noites, quatro chefes no chão!"
	elif raid == 1:
		sub = "Três noites vencidas. A Coisa do Bueiro fica para a próxima."
	var l := Ui.label(sub, 21)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var ps: Array = game.states.values()
	ps.sort_custom(func(a: PState, b: PState) -> bool: return a.kills > b.kills)
	for s: PState in ps:
		var h := HBoxContainer.new()
		var a := Ui.label(s.name, 20, Raccoon.COLORS[s.color].lightened(0.3))
		a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(a)
		h.add_child(Ui.label("%d abatidos" % s.kills, 20))
		v.add_child(h)
	var c := Ui.label("+%d tampinhas para gastar na toca" % caps, 22, Ui.SUN)
	c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(c)
	if opened != "":
		var o := Ui.label("MAPA LIBERADO: %s!" % (Data.MAPS[opened]["nome"] as String).to_upper(), 26, Color("9dff8a"), 6)
		o.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(o)
	if game.is_host:
		v.add_child(Ui.button("Continuar" if opened == "" else "Ir para o próximo mapa", Ui.LEAF, Net.to_lobby, 380))
	else:
		var w := Ui.label("Esperando o anfitrião voltar para a sala...", 17, Color(1, 1, 1, 0.7))
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(w)
	_end.modulate.a = 0.0
	create_tween().tween_property(_end, "modulate:a", 1.0, 0.5).set_delay(1.2 if win else 0.6)

# ── Loot e lugares ──────────────────────────────────────────────────────────

func _prompt_text(s: PState) -> String:
	if s.downed:
		return "Você caiu. Alguém precisa ficar do seu lado!" if game.states.size() > 1 else ""
	var q := game.usable(s.pos)
	if q.is_empty() or game.paused:
		return ""
	var c := game.price(q)
	var lack := "   (faltam %d)" % (c - s.coins) if s.coins < c else ""
	match q["t"]:
		"chest": return "[E] Abrir baú  ·  %d moedas%s" % [c, lack]
		"stall":
			var it: Dictionary = Data.ITEMS[q["item"]]
			return "[E] %s  ·  %d moedas%s\n%s" % [it["nome"], c, lack, it["desc"]]
		"gong": return "[E] Bater o gongo\nChama o chefe agora e fecha a névoa. Tesouro em dobro!" if not game.night else "[E] Bater o gongo\nChama o chefe agora."
		"totem": return "[E] Aceitar desafio  %s\nDuas levas de inimigos, tesouro para a turma" % "☠".repeat(int(q["size"]) + 1)
	return ""

## Cartão do item que você acabou de ganhar.
func loot(id: String) -> void:
	if _loot != null and is_instance_valid(_loot):
		_loot.queue_free()
	var it: Dictionary = Data.ITEMS[id]
	var col: Color = Data.RAR_COL[it["r"]]
	var h := CenterContainer.new()
	_place(h, Control.PRESET_TOP_RIGHT, Vector2(-318, 272), Vector2(300, 110))
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Ui.box(Color(0.12, 0.09, 0.19, 0.92), 16, 4, col, 14))
	h.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	p.add_child(v)
	for row: Array in [[Data.RAR_NAME[it["r"]], 13, col], [it["nome"], 25, Color.WHITE], [it["desc"], 17, Color(1, 1, 1, 0.85)]]:
		var l := Ui.label(row[0], row[1], row[2])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(l)
	_loot = h
	h.pivot_offset = Vector2(150, 55)
	h.scale = Vector2.ONE * 0.6
	var tw := h.create_tween()
	tw.tween_property(h, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_interval(2.4)
	tw.tween_property(h, "modulate:a", 0.0, 0.4)
	tw.tween_callback(h.queue_free)

# ── Skills ──────────────────────────────────────────────────────────────────

func icon_id(id: String, cls: String) -> String:
	if id == "arma":
		return cls + "arma"
	if id.length() == 2 and id[0] == "w":
		return cls + id
	var k := ["q", "r", "f"].find(id)
	return cls + str(k) if k >= 0 else id

func _skill_bar() -> void:
	var s: PState = game.states[game.me]
	var info: Dictionary = s.info()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 12)
	_place(row, Control.PRESET_CENTER_BOTTOM, Vector2(-160, -84), Vector2(320, 72))
	for k in 3:
		var sl := SkillSlot.new()
		sl.setup(s, k)
		row.add_child(sl)
		_slots.append(sl)
	if info.has("skills2"):
		var st := StanceSlot.new()
		st.s = s
		_place(st, Control.PRESET_CENTER_BOTTOM, Vector2(-196, -84), Vector2(62, 72))
		_slots.append(st)
	_pot = PotSlot.new()
	_pot.s = s
	_place(_pot, Control.PRESET_CENTER_BOTTOM, Vector2(134, -84), Vector2(62, 72))
	_gauge = _bar(info["gauge_cor"], 8)
	_place(_gauge, Control.PRESET_CENTER_BOTTOM, Vector2(-130, -110), Vector2(260, 17))
	_gauge.max_value = 100.0
	_gauge_l = Ui.label("", 13, Color.WHITE, 6)
	_place(_gauge_l, Control.PRESET_CENTER_BOTTOM, Vector2(-130, -111), Vector2(260, 18))
	_gauge_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_castbar = _bar(Color("ff9a45"), 5)
	_place(_castbar, Control.PRESET_CENTER, Vector2(-55, 72), Vector2(110, 10))
	_castbar.visible = false
	_buffs = Ui.label("", 15, Color("ffe6a8"), 7)
	_place(_buffs, Control.PRESET_CENTER_BOTTOM, Vector2(-350, -134), Vector2(700, 22))
	_buffs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _buff_text(s: PState) -> String:
	var names := {"hino": "Hino", "marcha": "Marcha", "guarda": "Guarda", "regen": "Regeneração", "consagra": "Consagração", "danca": "Dança Sombria"}
	var out := PackedStringArray()
	if s.shield > 0.5:
		out.append("Escudo %d" % ceili(s.shield))
	for b: String in names:
		if s.on(b):
			out.append("%s %d" % [names[b], ceili(s.buff[b])] if s.id == game.me else names[b])
	if s.in_ley:
		out.append("Ley Lines")
	return ("" if out.is_empty() or s.id == game.me else "  ·  ") + "   ".join(out)

func _skill_update(s: PState, d: float) -> void:
	_gauge.value = lerpf(_gauge.value, s.gauge, 1.0 - exp(-14.0 * d))
	_gauge_l.text = "%s %d" % [s.info()["gauge"], int(s.gauge)]
	var c := s.cast
	_castbar.visible = c > 0.01 and s.cls == "black"
	_castbar.value = c if c < _castbar.value else lerpf(_castbar.value, c, 1.0 - exp(-25.0 * d))
	(_castbar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color("b48cff") if s.in_ley else Color("ff9a45")
	_buffs.text = _buff_text(s)
	for sl in _slots:
		sl.queue_redraw()
	_pot.queue_redraw()

func deny(k: int) -> void:
	_slots[k].shake = 1.0
	Sfx.play("deny", -10.0, 1.0, 150)

func deny_pot() -> void:
	_pot.shake = 1.0
	Sfx.play("deny", -10.0, 1.0, 150)

func pot_back(n: int) -> void:
	_pot.lit = 1.0
	toast("+%d %s" % [n, "poção" if n == 1 else "poções"], Color("9dff8a"))

## A skill voltou antes da hora: o botão pula e brilha.
func pop(k: int) -> void:
	(_slots[k] as SkillSlot).lit = 1.0

class SkillSlot extends Control:
	var s: PState
	var k := 0
	var shake := 0.0
	var lit := 0.0
	var icon: Ui.Icon
	func setup(st: PState, i: int) -> void:
		s = st
		k = i
		custom_minimum_size = Vector2(68, 68)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon = Ui.Icon.new(s.cls + str(k), 68)
		icon.show_behind_parent = true
		add_child(icon)
	func _process(d: float) -> void:
		shake = maxf(0.0, shake - d * 4.0)
		icon.position.x = sin(shake * 30.0) * 5.0 * shake
		if lit > 0.0:
			lit = maxf(0.0, lit - d * 1.8)
			icon.pivot_offset = Vector2(34, 34)
			icon.scale = Vector2.ONE * (1.0 + 0.30 * lit * lit)
	func _draw() -> void:
		var sk: Dictionary = s.skills()[k]
		var c := size * 0.5
		var cd: float = s.scd[s.slot(k)]
		var ready := s.can(k)
		var id := s.cls + str(s.slot(k))
		if icon.id != id:   # trocou de postura
			icon.id = id
			icon.queue_redraw()
		icon.modulate = Color.WHITE if ready else Color(0.5, 0.48, 0.58)
		var move := s.can_move_ley(k)   # Ley Lines no chão: o botão vira "trazer"
		if move:
			_text(c + Vector2(0, 5), "MOVER", 17, Color("e6d6ff"))
			_text(c + Vector2(0, 24), "%d" % ceili(s.ley_t), 17, Color.WHITE)
		elif cd > 0.0 and float(sk["cd"]) > 1.5:
			var f := minf(cd / float(sk["cd"]), 1.0)
			var pts := PackedVector2Array([c])
			for n in 25:
				pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * f * n / 24.0) * 31.0)
			if f > 0.01:
				draw_colored_polygon(pts, Color(0.05, 0.03, 0.10, 0.62))
			_text(c + Vector2(0, 9), "%d" % ceili(cd), 26, Color.WHITE)
		if lit > 0.0:
			draw_arc(c, 34 + 16 * (1.0 - lit), 0, TAU, 40, Color(1.0, 0.84, 0.35, lit), 6.0, true)
		if ready:
			draw_arc(c, 33, 0, TAU, 40, Color("b48cff") if move else Color(1, 1, 1, 0.9), 4.0 if move else 2.5, true)
		if Pad.on:
			_text(Vector2(12, 16), Pad.key(["LB", "RB", "Y"][k]), 17, Ui.SUN)
		elif not Ui.touch:
			_text(Vector2(10, 16), Data.SKILL_KEYS[k], 17, Ui.SUN)
		if sk["cost"] > 0:
			_text(Vector2(size.x - 10, size.y - 1), str(sk["cost"]), 15, s.info()["gauge_cor"])
	func _text(p: Vector2, t: String, sz: int, col: Color) -> void:
		var f := Ui.font()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_string_outline(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Ui.INK)
		draw_string(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

## Poções que restam, e a tecla de beber.
class PotSlot extends Control:
	var s: PState
	var shake := 0.0
	var lit := 0.0
	var icon: Ui.Icon
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon = Ui.Icon.new("pocao", 58)
		icon.pivot_offset = Vector2(29, 29)
		icon.show_behind_parent = true
		add_child(icon)
	func _process(d: float) -> void:
		shake = maxf(0.0, shake - d * 4.0)
		lit = maxf(0.0, lit - d * 1.8)
		icon.position = Vector2(2.0 + sin(shake * 30.0) * 5.0 * shake, 6.0)
		icon.scale = Vector2.ONE * (1.0 + 0.30 * lit * lit)
	func _draw() -> void:
		var c := Vector2(31, 35)
		icon.modulate = Color.WHITE if s.pots > 0 and not s.downed else Color(0.5, 0.48, 0.58)
		if s.on("pocao"):
			draw_arc(c, 31, -PI / 2.0, -PI / 2.0 + TAU * float(s.buff["pocao"]) / Data.POT_T, 40, Color("9dff8a"), 6.0, true)
		if lit > 0.0:
			draw_arc(c, 31 + 16 * (1.0 - lit), 0, TAU, 40, Color(0.62, 1.0, 0.54, lit), 6.0, true)
		if Pad.on:
			_text(Vector2(10, 16), Pad.key("LT"), 17, Ui.SUN)
		elif not Ui.touch:
			_text(Vector2(9, 15), "V", 17, Ui.SUN)
		_text(Vector2(50, 66), str(s.pots), 25, Color.WHITE if s.pots > 0 else Color("ff8f80"))
	func _text(p: Vector2, t: String, sz: int, col: Color) -> void:
		var f := Ui.font()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_string_outline(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Ui.INK)
		draw_string(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

## Paladino: em que postura está, e a tecla que troca.
class StanceSlot extends Control:
	var s: PState
	var icon: Ui.Icon
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon = Ui.Icon.new("", 54)
		icon.position = Vector2(4, 2)
		icon.show_behind_parent = true
		add_child(icon)
	func _draw() -> void:
		var id := "postura%d" % s.mode
		if icon.id != id:
			icon.id = id
			icon.queue_redraw()
		icon.modulate = Color.WHITE if not s.downed else Color(0.5, 0.48, 0.58)
		if Pad.on:   # direcional para cima
			draw_colored_polygon(PackedVector2Array([Vector2(9, 0), Vector2(18, 14), Vector2(0, 14)]), Ui.INK)
			draw_colored_polygon(PackedVector2Array([Vector2(9, 3.5), Vector2(15, 12), Vector2(3, 12)]), Ui.SUN)
		elif not Ui.touch:
			_text(Vector2(9, 15), "C", 17, Ui.SUN)
		_text(Vector2(31, 70), "ATAQUE" if s.mode == 1 else "DEFESA", 14, Color("ffc24d") if s.mode == 1 else Color("a8d0ff"))
	func _text(p: Vector2, t: String, sz: int, col: Color) -> void:
		var f := Ui.font()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_string_outline(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Ui.INK)
		draw_string(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)

## Com um painel aberto, clicar é usar o painel, não atacar.
func busy() -> bool:
	return _menu != null or _end != null or _offer.visible or _gate_p != null

## A tela em que o controle navega agora.
func pad_screen() -> Control:
	if _menu != null:
		return _menu
	if _end != null:
		return _end
	if offering():
		return _offer
	return _gate_p

## B no controle: fecha o que dá para fechar. Devolve se fechou algo.
func pad_back() -> bool:
	if _menu != null:
		_toggle_menu()
	elif _big != null:
		toggle_map()
	else:
		return busy()
	return true

func pad_start() -> void:
	if _big != null:
		toggle_map()
	if _end == null:
		_toggle_menu()
