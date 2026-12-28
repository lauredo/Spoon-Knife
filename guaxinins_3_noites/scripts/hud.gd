class_name Hud
extends CanvasLayer

var game: Game
var _root: Control
var _phase: Label
var _time: ProgressBar
var _time_fill: StyleBoxFlat
var _coins: Label
var _slots: Array[SkillSlot] = []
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
var _banner: Label
var _banner_sub: Label
var _toasts: VBoxContainer
var _boss: Control
var _boss_bar: ProgressBar
var _hurt: ColorRect
var _offer: Control
var _cards: HBoxContainer
var _wait: Label
var _ids: Array = []
var _end: Control
var _menu: Control
var _hint: Label
var _hurt_k := 0.0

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
	sh.code = "shader_type canvas_item; uniform float k = 0.0; void fragment(){ vec2 p = UV * 2.0 - 1.0; float v = smoothstep(0.55, 1.35, length(p)); COLOR = vec4(0.85, 0.08, 0.10, v * k); }"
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
	# Direita: minimapa, moedas e acampamentos
	_map = MiniMap.new()
	_map.game = game
	_place(_map, Control.PRESET_TOP_RIGHT, Vector2(-196, 18), Vector2(178, 178))
	_coins = Ui.label("", 26, Ui.SUN, 9)
	_place(_coins, Control.PRESET_TOP_RIGHT, Vector2(-320, 200), Vector2(302, 34))
	_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_camps = Ui.label("", 16, Ui.PAPER, 7)
	_place(_camps, Control.PRESET_TOP_RIGHT, Vector2(-320, 234), Vector2(302, 24))
	_camps.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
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
	_hint = Ui.label("WASD andar   ·   Espaço esquivar   ·   Q R F skills   ·   E usar   ·   o ataque sai sozinho", 15, Color(1, 1, 1, 0.8), 6)
	_place(_hint, Control.PRESET_CENTER_BOTTOM, Vector2(-380, -166), Vector2(760, 24))
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	_skill_bar()
	_boss = VBoxContainer.new()
	_place(_boss, Control.PRESET_CENTER_TOP, Vector2(-280, 92), Vector2(560, 50))
	var bl := Ui.label(Data.ENEMIES[Data.BOSS]["name"], 20, Color("ffb3a6"), 8)
	bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss.add_child(bl)
	_boss_bar = _bar(Color("ff4d3d"), 9)
	_boss_bar.custom_minimum_size = Vector2(560, 20)
	_boss.add_child(_boss_bar)
	_boss.visible = false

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

	_build_offer()
	refresh_ups()

func _place(c: Control, preset: Control.LayoutPreset, off: Vector2, sz: Vector2) -> void:
	_root.add_child(c)
	c.set_anchors_preset(preset)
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
	_cards = HBoxContainer.new()
	_cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_cards.add_theme_constant_override("separation", 22)
	v.add_child(_cards)
	_wait = Ui.label("", 20, Ui.PAPER, 8)
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_wait)

func offering() -> bool:
	return _offer.visible and not _ids.is_empty()

func show_offer(ids: Array, ups: Dictionary) -> void:
	_ids = ids
	for c in _cards.get_children():
		c.queue_free()
	_wait.text = "Clique ou aperte 1, 2, 3"
	for i in ids.size():
		_cards.add_child(_card(i, ids[i], int(ups.get(ids[i], 0))))
	_offer.visible = true
	_offer.modulate.a = 0.0
	create_tween().tween_property(_offer, "modulate:a", 1.0, 0.12)

func hide_offer() -> void:
	_ids = []
	_offer.visible = false

func choose(i: int) -> void:
	if i < 0 or _ids.is_empty():
		return
	i = mini(i, _ids.size() - 1)
	Sfx.play("click", -4.0)
	for k in _cards.get_child_count():
		_cards.get_child(k).modulate = Color.WHITE if k == i else Color(1, 1, 1, 0.25)
		_cards.get_child(k).disabled = true
	_ids = []
	_wait.text = "Esperando a turma escolher..." if game.states.size() > 1 else ""
	game.pick(i)

func _card(i: int, id: String, lv: int) -> Button:
	var cls: String = game.states[game.me].cls
	var u := Data.up_info(id, cls)
	var col: Color = Data.KIND_COL[u["kind"]]
	var b := Button.new()
	b.custom_minimum_size = Vector2(270, 330)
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
	var kind := Ui.label("%s%s" % [Data.KIND_NAME[u["kind"]], "" if not id in ["q", "r", "f"] else "  ·  " + id.to_upper()], 14, col.darkened(0.38))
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
	var ft := Ui.label("%d" % (i + 1) + ("   ·   nível %d" % (lv + 1) if int(u["max"]) < 99 else ""), 15, col.darkened(0.38))
	ft.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(ft)
	return b

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and _end == null:
		_toggle_menu()
	var k := e as InputEventKey
	if k != null and k.pressed and not k.echo and offering():
		var n := k.keycode - KEY_1
		if n >= 0 and n < _ids.size():
			choose(n)

# ── Painéis ─────────────────────────────────────────────────────────────────

func refresh_ups() -> void:
	if _ups == null or not game.states.has(game.me):
		return
	for c in _ups.get_children():
		c.queue_free()
	var s: PState = game.states[game.me]
	for id: String in s.ups:
		if id in ["q", "r", "f"]:
			continue   # aparecem na barra de skills
		var ic := Ui.Icon.new(icon_id(id, s.cls), 46)
		var l := Ui.label(str(s.lv(id)), 16, Color.WHITE, 7)
		l.position = Vector2(31, 24)
		ic.add_child(l)
		_ups.add_child(ic)
	for c in _items.get_children():
		c.queue_free()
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
	var ln := Data.NIGHT_LEN if game.night else Data.DAY_LEN
	_phase.text = "%s %d / %d" % ["Noite" if game.night else "Dia", game.day, Data.DAYS]
	_time.value = clampf(game.clock / ln, 0.0, 1.0)
	_time_fill.bg_color = Color("8fa0ff") if game.night else Ui.SUN
	if game.night and game.day == Data.DAYS:
		_time_fill.bg_color = Color("ff6a5c")
	var mine: PState = game.states[game.me]
	_coins.text = "%d moedas" % mine.coins
	if mine.coins > _coin_seen:
		_coins.scale = Vector2.ONE * 1.12
	_coin_seen = mine.coins
	_coins.pivot_offset = Vector2(_coins.size.x, 17)
	_coins.scale = _coins.scale.lerp(Vector2.ONE, 1.0 - exp(-9.0 * d))
	var left := 0
	for q in game.world.pois:
		left += int(q["t"] == "camp" and q["on"])
	_camps.text = "%d acampamentos de pé" % left
	_prompt.text = _prompt_text(mine)
	_skill_update(mine, d)
	_boss.visible = game.boss_frac >= 0.0
	_boss_bar.value = lerpf(_boss_bar.value, maxf(game.boss_frac, 0.0), 1.0 - exp(-10.0 * d))
	_hurt_k = maxf(0.0, _hurt_k - d * 2.2)
	var low: float = game.states[game.me].hp / maxf(1.0, game.states[game.me].max_hp)
	(_hurt.material as ShaderMaterial).set_shader_parameter("k", maxf(_hurt_k * 0.8, clampf(0.35 - low, 0.0, 0.35) * 1.3))
	if _hint.visible and game.running and game.day == 1 and game.clock > 14.0:
		_hint.visible = false

func hurt() -> void:
	_hurt_k = 1.0

func banner(t: String, sub: String, col: Color) -> void:
	_banner.text = t
	_banner_sub.text = sub
	_banner.add_theme_color_override("font_color", col)
	for l: Label in [_banner, _banner_sub]:
		var tw := create_tween()
		tw.tween_property(l, "modulate:a", 1.0, 0.25)
		tw.tween_interval(2.0)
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

func _toggle_menu() -> void:
	if _menu != null:
		_menu.queue_free()
		_menu = null
		return
	var v := _panel("Pausa" if not Net.online else "O jogo continua...", Ui.SUN)
	_menu = v.get_parent().get_parent()
	v.add_child(Ui.button("Voltar ao jogo", Ui.LEAF, _toggle_menu))
	v.add_child(Ui.volume("vol_music"))
	v.add_child(Ui.volume("vol_sfx"))
	v.add_child(Ui.button("Sair da partida", Color("ff8f80"), func() -> void: Net.closed.emit("")))

func show_end(win: bool, d: int, n: bool, caps: int) -> void:
	if _menu != null:
		_toggle_menu()
	var v := _panel("O PARQUE É DE VOCÊS!" if win else "A TURMA CAIU", Ui.SUN if win else Color("ff8f80"))
	_end = v.get_parent().get_parent()
	var sub := "O Alfa fugiu com o rabo entre as pernas." if win else "Vocês chegaram até %s %d." % ["a noite" if n else "o dia", d]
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
	if game.is_host:
		v.add_child(Ui.button("Continuar", Ui.LEAF, Net.to_lobby, 380))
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

class MiniMap extends Control:
	const RANGE := 52.0
	var game: Game
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if game == null or not game.states.has(game.me):
			return
		var c := size * 0.5
		var r := size.x * 0.5
		var eye: Vector2 = game.states[game.me].pos
		var k := r / RANGE
		draw_circle(c, r + 4, Ui.INK)
		draw_circle(c, r, Color("4f8f4c").lerp(Color("26345c"), game.world.night_k))
		draw_arc(c - eye * k if eye.length() * k < 4000.0 else c, 5.5 * k, 0, TAU, 20, Color("e9dcd0"), 3.0)
		# borda do mapa: só os trechos que caem dentro do círculo
		var last := Vector2.INF
		for n in 97:
			var p := (Vector2.from_angle(TAU * n / 96.0) * Data.ARENA_R - eye) * k
			if p.length() < r and last != Vector2.INF:
				draw_line(c + last, c + p, Color("f3e9d6"), 2.0, true)
			last = p if p.length() < r else Vector2.INF
		for q in game.world.pois:
			if not q["on"]:
				continue
			var v: Vector2 = (q["p"] - eye) * k
			var far := v.length() > r - 9.0
			match q["t"]:
				"camp":   # os de longe ficam na borda, apontando o caminho
					if far and v.length() > r * 2.6:
						continue
					var p := c + v.limit_length(r - 7.0)
					var col: Color = Data.EMBERS[q["ember"]]["col"]
					var sz := (4.0 if far else 6.0) + int(q["size"]) * 0.8
					draw_circle(p, sz + 2.0, Ui.INK)
					draw_circle(p, sz, col.lightened(0.15))
				"totem":
					if not far:
						draw_rect(Rect2(c + v - Vector2(5, 5), Vector2(10, 10)), Ui.INK)
						draw_rect(Rect2(c + v - Vector2(3.5, 3.5), Vector2(7, 7)), Color("c98bff"))
				"shop":
					if not far:
						draw_rect(Rect2(c + v - Vector2(6, 5), Vector2(12, 10)), Ui.INK)
						draw_rect(Rect2(c + v - Vector2(4.5, 3.5), Vector2(9, 7)), Color("ff7a6b"))
				"chest":
					if not far:
						draw_circle(c + v, 3.2, Color("ffd257"))
		if game.boss_frac >= 0.0:
			for e in game.foes:
				if e.kind == Data.BOSS:
					var p := c + ((e.pos - eye) * k).limit_length(r - 9.0)
					draw_circle(p, 9.0, Ui.INK)
					draw_circle(p, 7.0, Color("ff3b30"))
		for s: PState in game.states.values():
			var p := c + ((s.pos - eye) * k).limit_length(r - 6.0)
			draw_circle(p, 6.0, Color.WHITE)
			draw_circle(p, 4.4, Raccoon.COLORS[s.color] if not s.downed else Color("ff3b30"))

# ── Skills ──────────────────────────────────────────────────────────────────

func icon_id(id: String, cls: String) -> String:
	if id == "arma":
		return cls + "arma"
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
	var names := {"hino": "Hino", "marcha": "Marcha", "guarda": "Guarda", "regen": "Regeneração", "consagra": "Consagração"}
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
	for k in 3:
		_slots[k].queue_redraw()

func deny(k: int) -> void:
	_slots[k].shake = 1.0
	Sfx.play("deny", -10.0, 1.0, 150)

class SkillSlot extends Control:
	var s: PState
	var k := 0
	var shake := 0.0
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
	func _draw() -> void:
		var sk: Dictionary = s.info()["skills"][k]
		var c := size * 0.5
		var cd: float = s.scd[k]
		var ready := cd <= 0.0 and s.gauge >= float(sk["cost"]) and not s.downed
		icon.modulate = Color.WHITE if ready else Color(0.5, 0.48, 0.58)
		if cd > 0.0 and float(sk["cd"]) > 1.5:
			var f := cd / float(sk["cd"])
			var pts := PackedVector2Array([c])
			for n in 25:
				pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * f * n / 24.0) * 31.0)
			if f > 0.01:
				draw_colored_polygon(pts, Color(0.05, 0.03, 0.10, 0.62))
			_text(c + Vector2(0, 9), "%d" % ceili(cd), 26, Color.WHITE)
		if ready:
			draw_arc(c, 33, 0, TAU, 40, Color(1, 1, 1, 0.9), 2.5, true)
		_text(Vector2(10, 16), Data.SKILL_KEYS[k], 17, Ui.SUN)
		if sk["cost"] > 0:
			_text(Vector2(size.x - 10, size.y - 1), str(sk["cost"]), 15, s.info()["gauge_cor"])
	func _text(p: Vector2, t: String, sz: int, col: Color) -> void:
		var f := Ui.font()
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		draw_string_outline(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 7, Ui.INK)
		draw_string(f, p - Vector2(w * 0.5, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
