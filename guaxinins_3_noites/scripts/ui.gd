class_name Ui

## Cores, fonte e peças da interface.

const INK := Color("241c33")
const PAPER := Color("fff6e4")
const SUN := Color("ffc53d")
const LEAF := Color("6fd07a")
static var _font: SystemFont
static var touch := OS.has_feature("mobile") or "--toque" in OS.get_cmdline_user_args()
const TAP := [["WASD andar   ·   Clique atacar (pode segurar)   ·   Q R F skills   ·   Espaço esquivar   ·   E usar   ·   V poção   ·   Tab travar alvo   ·   M mapa", "Ataque e skills: toque para mirar sozinho, arraste para mirar você"], ["   ·   C trocar postura", ""], ["Mire e clique", "Arraste para mirar e solte"], ["Clique para", "Segure o ataque para"], ["na direção do mouse", "na direção da mira"], ["o amigo que estiver debaixo do mouse", "o amigo mais ferido por perto"],
	["perto do mouse", "perto da mira"], ["no mouse", "na mira"], ["Clique num número ou aperte 1 a 8", "Toque num número"], ["M fecha. O jogo não para!", "Toque para fechar. O jogo não para!"], ["[E] ", ""], ["Clique ou aperte 1, 2, 3", "Toque numa carta"], ["Troca de postura com C", "Troca de postura"], ["[Q] ", ""], ["[R] ", ""], ["[F] ", ""]]

## No celular, os textos falam de dedo e não de mouse.
static func say(t: String) -> String:
	if Pad.on:
		return Pad.say(t)
	if touch:
		for q: Array in TAP:
			t = t.replace(q[0], q[1])
	return t

## Espaço do recorte da câmera, nos dois lados: o aparelho pode virar.
static func inset() -> float:
	if not OS.has_feature("mobile"):
		return 0.0
	var w := DisplayServer.window_get_size()
	var a := DisplayServer.get_display_safe_area()
	return clampf(maxi(a.position.x, w.x - a.end.x) * 720.0 / maxf(w.y, 1.0), 0.0, 90.0)

const LOOKS := ["Leve", "Médio", "Bonito"]
## Botão que troca a qualidade da imagem (só no celular).
static func graphics(width: float, changed: Callable) -> Button:
	var b := button("Gráficos: %s" % LOOKS[Meta.look], Color("6fc3ff"), Callable(), width)
	b.pressed.connect(func() -> void:   # ligado depois: antes de existir, a função guardaria um botão vazio
		Meta.look = (Meta.look + 1) % 3
		Meta.save()
		b.text = "Gráficos: %s" % LOOKS[Meta.look]
		changed.call())
	return b

## 30 quadros dão metade do trabalho ao celular: esquenta e gasta menos. Quem aplica é Main._pace.
static func frames(width: float) -> Button:
	var name := func() -> String: return "Quadros: %s" % ("60  ·  mais liso" if Meta.fps == 60 else "30  ·  esquenta menos")
	var b := button(name.call(), Color("6fc3ff"), Callable(), width)
	b.pressed.connect(func() -> void:
		Meta.fps = 30 if Meta.fps == 60 else 60
		Meta.save()
		b.text = name.call())
	return b

## Liga e desliga uma opção de controle.
const TOGGLES := {"auto_atk": "Ataque automático", "lock": "Trava de alvo"}
static func toggle(which: String, width: float) -> Button:
	var name := func() -> String: return "%s: %s" % [TOGGLES[which], "ligado" if which == "auto_atk" and Meta.get(which) else ("ligada" if Meta.get(which) else ("desligado" if which == "auto_atk" else "desligada"))]
	var b := button(name.call(), Color("6fc3ff"), Callable(), width)
	b.pressed.connect(func() -> void:
		Meta.set(which, not Meta.get(which))
		Meta.save()
		b.text = name.call())
	return b

static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Baloo 2", "Fredoka", "Segoe UI Black", "Arial Rounded MT Bold", "Nunito", "Segoe UI", "sans-serif"])
		_font.font_weight = 800
	return _font

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 18
	t.set_color("font_color", "Label", PAPER)
	t.set_stylebox("normal", "LineEdit", box(Color(0, 0, 0, 0.35), 10, 2, Color(1, 1, 1, 0.25), 10))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0.45), 10, 2, SUN, 10))
	return t

static func box(bg: Color, radius := 14, border := 0, bc := Color.WHITE, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = bc
	s.set_content_margin_all(pad)
	s.anti_aliasing_size = 0.6
	return s

## Texto que fala de tecla: troca sozinho quando a pessoa pega ou larga o controle.
static func speak(l: Label, t: String) -> void:
	l.text = say(t)
	if Pad.talks(t):
		l.set_meta("fala", t)
		l.add_to_group("fala")
	elif l.is_in_group("fala"):
		l.remove_from_group("fala")

static func label(text: String, size := 18, col := PAPER, outline := 0) -> Label:
	var l := Label.new()
	speak(l, text)
	l.add_theme_font_size_override("font_size", size + 3 if touch and size < 19 else size)
	l.add_theme_color_override("font_color", col)
	if outline > 0:
		l.add_theme_constant_override("outline_size", outline)
		l.add_theme_color_override("font_outline_color", INK)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func button(text: String, col: Color, cb: Callable, width := 300.0) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(width, 54)
	b.add_theme_font_size_override("font_size", 21)
	for st: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		var c := col
		match st:
			"hover": c = col.lightened(0.18)
			"pressed": c = col.darkened(0.12)
			"disabled": c = Color(0.35, 0.33, 0.42)
		var s := box(c, 16, 0, Color.WHITE, 10)
		s.border_width_bottom = 2 if st == "pressed" else 6
		s.border_color = c.darkened(0.35)
		if st == "focus":
			s = box(Color(0, 0, 0, 0), 16, 3, Color.WHITE, 10)
		b.add_theme_stylebox_override(st, s)
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, INK)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	b.pressed.connect(func() -> void: Sfx.play("click", -6.0))
	if cb.is_valid():
		b.pressed.connect(cb)
	return b

## Desenhinho de cada upgrade.
class Icon extends Control:
	var id := ""
	func _init(up := "", px := 64.0) -> void:
		id = up
		custom_minimum_size = Vector2(px, px)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var k := size.x / 64.0
		draw_set_transform(size * 0.5, 0.0, Vector2.ONE * k)
		var c: Color = Data.KIND_COL[Data.UPS[id]["kind"]] if Data.UPS.has(id) else Color.WHITE
		for cl: String in Data.CLASS_IDS:
			if id.begins_with(cl):
				c = Data.CLASSES[cl]["cor"]
		var base := id
		var gem := {}
		for cl: String in Data.CLASS_IDS:   # arma de arsenal: o desenho da classe, com a cor e o selo dela
			if id.begins_with(cl + "w"):
				gem = Data.WEAPONS[cl][int(id.right(1)) - 1]
				c = gem["cor"]
				base = cl + "arma"
		if id == "pocao":
			c = Color("7be07f")
		elif id == "postura1":
			c = Color("ffb03d")
		elif id == "postura0":
			c = Color("6fa8ff")
		draw_circle(Vector2.ZERO, 31, Ui.INK)
		draw_circle(Vector2.ZERO, 27.5, c)
		draw_circle(Vector2(0, -4), 22, c.lightened(0.22))
		var i := Ui.INK
		var w := Color.WHITE
		match base:
			"paladinoarma":
				draw_line(Vector2(-12, 14), Vector2(13, -15), i, 9, true)
				draw_line(Vector2(-6, 7), Vector2(12, -14), Color("eef4ff"), 5, true)
				draw_line(Vector2(-13, 1), Vector2(0, 14), Color("ffcf4d"), 5, true)
			"postura1":
				for q: float in [-1.0, 1.0]:
					draw_line(Vector2(-13 * q, 15), Vector2(12 * q, -16), i, 8, true)
					draw_line(Vector2(-9 * q, 10), Vector2(11 * q, -15), Color("eef4ff"), 4, true)
					draw_line(Vector2(-14 * q, 5), Vector2(-4 * q, 14), Color("e2341d"), 4, true)
			"paladino0", "postura0":
				draw_colored_polygon(PackedVector2Array([Vector2(0, -19), Vector2(15, -12), Vector2(12, 8), Vector2(0, 19), Vector2(-12, 8), Vector2(-15, -12)]), i)
				draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(11, -9), Vector2(8, 6), Vector2(0, 14), Vector2(-8, 6), Vector2(-11, -9)]), Color("eef4ff"))
				draw_rect(Rect2(-2, -10, 4, 20), Color("ffcf4d"))
			"paladino1":
				draw_rect(Rect2(-4, -17, 8, 21), Color("e2341d"))
				draw_circle(Vector2(0, 12), 5, Color("e2341d"))
				for s: float in [-1.0, 1.0]:
					draw_arc(Vector2(0, -2), 16, -0.7 + (PI if s < 0 else 0.0), 0.7 + (PI if s < 0 else 0.0), 10, i, 4, true)
			"paladino2":
				draw_arc(Vector2.ZERO, 15, 0, TAU, 28, Color("ffe08a"), 5, true)
				for n in 8:
					draw_line(Vector2.from_angle(TAU * n / 8.0) * 5, Vector2.from_angle(TAU * n / 8.0) * 12, i, 3, true)
			"paladino3":
				draw_line(Vector2(-13, 16), Vector2(5, -4), i, 8, true)
				draw_line(Vector2(-12, 15), Vector2(5, -4), Color("b9743c"), 4, true)
				draw_set_transform(size * 0.5 + Vector2(6, -6) * k, 0.74, Vector2.ONE * k)
				draw_rect(Rect2(-15, -9, 30, 18), i)
				draw_rect(Rect2(-12, -6, 24, 12), Color("ffe27a"))
				draw_rect(Rect2(-3, -6, 6, 12), w)
				draw_set_transform(size * 0.5, 0.0, Vector2.ONE * k)
			"paladino4":
				for q: Array in [[i, 1.0], [Color("ff8fa8"), 0.74]]:
					var z: float = q[1]
					draw_circle(Vector2(-8, -5) * z, 10 * z, q[0])
					draw_circle(Vector2(8, -5) * z, 10 * z, q[0])
					draw_colored_polygon(PackedVector2Array([Vector2(-17, -1) * z, Vector2(17, -1) * z, Vector2(0, 19) * z]), q[0])
				draw_rect(Rect2(-2.5, -9, 5, 17), w)
				draw_rect(Rect2(-8, -4, 16, 5), w)
			"paladino5":
				for q: Array in [[i, 3.0], [Color("ffe27a"), 0.0]]:
					var o: float = q[1]
					draw_rect(Rect2(-4 - o, -18 - o, 8 + o * 2, 36 + o * 2), q[0])
					draw_rect(Rect2(-13 - o, -9 - o, 26 + o * 2, 8 + o * 2), q[0])
			"bardoarma":
				draw_arc(Vector2(-6, 0), 16, -1.2, 1.2, 16, i, 5, true)
				draw_line(Vector2(0, -15), Vector2(0, 15), w, 2, true)
				draw_line(Vector2(-14, 0), Vector2(15, 0), Color("c9477f"), 3, true)
			"bardo0":
				for n in 3:
					var a := -0.6 + n * 0.6
					draw_line(Vector2(-12, 0), Vector2(-12, 0) + Vector2.from_angle(a) * 26, i, 4, true)
					draw_circle(Vector2(-12, 0) + Vector2.from_angle(a) * 26, 4.5, Color("c9477f"))
			"bardo1", "bardo2":
				var nc := Color("e2341d") if id == "bardo1" else Color("2277c9")
				draw_circle(Vector2(-7, 10), 6, nc)
				draw_circle(Vector2(9, 6), 6, nc)
				draw_line(Vector2(-2, 10), Vector2(-2, -13), nc, 3.5, true)
				draw_line(Vector2(14, 6), Vector2(14, -17), nc, 3.5, true)
				draw_line(Vector2(-3, -12), Vector2(15, -16), nc, 6, true)
			"whitearma":
				draw_circle(Vector2(3, -3), 12, Color("ffd86b"))
				draw_circle(Vector2(3, -3), 7, w)
				for n in 3:
					draw_circle(Vector2(-7 - n * 5, 8 + n * 4), 4.5 - n, Color("ffd86b"))
			"white0":
				draw_rect(Rect2(-5, -16, 10, 32), Color("3fb55a"))
				draw_rect(Rect2(-16, -5, 32, 10), Color("3fb55a"))
			"white1":
				draw_arc(Vector2.ZERO, 17, 0, TAU, 28, Color("3fb55a"), 4, true)
				draw_rect(Rect2(-3, -10, 6, 20), Color("3fb55a"))
				draw_rect(Rect2(-10, -3, 20, 6), Color("3fb55a"))
			"white2":
				draw_colored_polygon(PackedVector2Array([Vector2(-7, -20), Vector2(7, -20), Vector2(11, 12), Vector2(-11, 12)]), Color("ffd86b"))
				draw_arc(Vector2(0, 10), 15, 0, TAU, 24, i, 3.5, true)
			"blackarma":
				draw_line(Vector2(-14, 14), Vector2(8, -8), Color("ff8a2e"), 5, true)
				draw_circle(Vector2(8, -8), 9, Color("e2341d"))
				draw_circle(Vector2(9, -9), 5, Color("ffe27a"))
			"black0":
				draw_colored_polygon(PackedVector2Array([Vector2(-20, -16), Vector2(2, -15), Vector2(-12, 4)]), Color("ff8a2e"))
				draw_circle(Vector2(4, 3), 16, Color("e2341d"))
				draw_circle(Vector2(6, 5), 11, Color("ff8a2e"))
				draw_circle(Vector2(8, 7), 6, Color("ffe27a"))
			"black2":
				draw_arc(Vector2.ZERO, 17, 0, TAU, 28, Color("5b2fb0"), 3.5, true)
				var pts := PackedVector2Array()
				for n in 6:
					pts.append(Vector2.from_angle(-PI / 2.0 + TAU * (n * 2 % 5) / 5.0) * 15)
				draw_polyline(pts, Color("5b2fb0"), 3, true)
			"black1":
				draw_colored_polygon(PackedVector2Array([Vector2(-21, -21), Vector2(15, -5), Vector2(-5, 15)]), Color("ff8a2e"))
				draw_colored_polygon(PackedVector2Array([Vector2(-13, -13), Vector2(12, -1), Vector2(-1, 12)]), Color("ffe27a"))
				draw_circle(Vector2(7, 7), 12, Color("4a332e"))
				draw_circle(Vector2(4, 5), 2.6, Color("ff8a2e"))
				draw_circle(Vector2(11, 10), 3.2, Color("ff8a2e"))
			"assassinaarma":
				for q: float in [-1.0, 1.0]:
					draw_line(Vector2(-11 * q, 14), Vector2(10 * q, -14), i, 9, true)
					draw_line(Vector2(-3 * q, 4), Vector2(9 * q, -13), Color("eef4ff"), 5, true)
					draw_line(Vector2(-10 * q, 2), Vector2(-1 * q, 9), Color("ffcf4d"), 4, true)
			"assassina0":   # adaga em disparada
				for n in 3:
					draw_line(Vector2(-19 + n * 3, -9 + n * 9), Vector2(-7 + n * 2, -9 + n * 9), i, 3.5, true)
				draw_colored_polygon(PackedVector2Array([Vector2(-5, -10), Vector2(8, -10), Vector2(21, 0), Vector2(8, 10), Vector2(-5, 10), Vector2(2, 0)]), i)
				draw_colored_polygon(PackedVector2Array([Vector2(1, -6), Vector2(7, -6), Vector2(15, 0), Vector2(7, 6), Vector2(1, 6), Vector2(6, 0)]), w)
			"assassina1":   # cortes que cruzam o círculo
				draw_arc(Vector2.ZERO, 19, 0, TAU, 32, i, 3, true)
				for n in 4:
					var a := 0.35 + n * 0.8
					var v := Vector2.from_angle(a) * 18
					var o := v.orthogonal().normalized() * (n * 4.0 - 6.0)
					draw_line(o - v, o + v, i, 6, true)
					draw_line(o - v * 0.85, o + v * 0.85, w, 2.6, true)
			"assassina2":   # lua e duas lâminas
				draw_circle(Vector2(-2, 0), 17, Color("5b2fb0"))
				draw_circle(Vector2(5, -4), 13.5, c.lightened(0.22))
				for q: float in [-1.0, 1.0]:
					draw_line(Vector2(4 - 5 * q, 9), Vector2(4 + 6 * q, -12), i, 4.5, true)
			"pocao", "cantil":
				for q: Array in [[i, 3.5], [Color("e8fbff"), 0.0]]:
					var o: float = q[1]
					draw_circle(Vector2(0, 6), 11.5 + o, q[0])
					draw_rect(Rect2(-4.5 - o, -13 - o, 9 + o * 2, 12 + o * 2), q[0])
				var liquid := PackedVector2Array()
				for n in 15:
					liquid.append(Vector2(0, 6) + Vector2.from_angle(PI * n / 14.0) * 9.5)
				draw_colored_polygon(liquid, Color("2fb552"))
				draw_circle(Vector2(-4, 10), 2.0, w)
				draw_rect(Rect2(-6, -20, 12, 6), i)
				draw_rect(Rect2(-4, -18.5, 8, 4), Color("b9743c"))
			"forca":
				for n in 3:
					var o := Vector2(-9 + n * 9, 0)
					draw_colored_polygon(PackedVector2Array([o + Vector2(6, -16), o + Vector2(1, 14), o + Vector2(-3, 12), o + Vector2(0, -8)]), i)
			"pressa":
				draw_rect(Rect2(-12, -6, 20, 19), i)
				draw_arc(Vector2(9, 3), 6, -PI / 2, PI / 2, 12, i, 4, true)
				for n in 3:
					draw_line(Vector2(-8 + n * 6, -10), Vector2(-6 + n * 6, -17), i, 3, true)
			"patas":
				draw_circle(Vector2(0, 6), 10, i)
				for n in 4:
					draw_circle(Vector2(-12 + n * 8, -7 - (3 if n in [1, 2] else 0)), 4.6, i)
			"casca":
				draw_colored_polygon(PackedVector2Array([Vector2(0, -18), Vector2(15, -11), Vector2(12, 8), Vector2(0, 18), Vector2(-12, 8), Vector2(-15, -11)]), i)
				draw_rect(Rect2(-2.5, -9, 5, 17), w)
				draw_rect(Rect2(-8, -3, 16, 5), w)
			"soneca":
				for n in 3:
					var o := Vector2(-11 + n * 9, 10 - n * 11)
					var z := 5.0 + n * 1.6
					draw_polyline(PackedVector2Array([o + Vector2(-z, -z) * 0.6, o + Vector2(z, -z) * 0.6, o + Vector2(-z, z) * 0.6, o + Vector2(z, z) * 0.6]), i, 3.6, true)
			"ima":
				draw_arc(Vector2(0, -2), 11, 0, PI, 20, i, 8, true)
				for x: float in [-11.0, 11.0]:
					draw_rect(Rect2(x - 4, -14, 8, 12), i)
					draw_rect(Rect2(x - 4, -16, 8, 6), Color("ff5a4d"))
			"sorte":
				for n in 4:
					draw_circle(Vector2.from_angle(TAU * n / 4.0 + PI / 4.0) * 8.5, 7.5, Color("2f7a45"))
				draw_line(Vector2(1, 4), Vector2(6, 18), Color("2f7a45"), 3.5, true)
			"area":
				draw_arc(Vector2.ZERO, 8, 0, TAU, 24, i, 4, true)
				draw_arc(Vector2.ZERO, 17, 0, TAU, 30, i, 4, true)
			"pimenta":
				draw_colored_polygon(PackedVector2Array([Vector2(-1, -19), Vector2(9, -5), Vector2(12, 6), Vector2(5, 16), Vector2(-6, 16), Vector2(-12, 6), Vector2(-7, -3), Vector2(-4, 2)]), Color("e2341d"))
				draw_colored_polygon(PackedVector2Array([Vector2(1, -3), Vector2(6, 7), Vector2(2, 14), Vector2(-4, 13), Vector2(-5, 6)]), Color("ffd23f"))
			"pizza":
				draw_colored_polygon(PackedVector2Array([Vector2(-15, -11), Vector2(15, -11), Vector2(0, 18)]), Color("ffd56b"))
				draw_line(Vector2(-15, -12), Vector2(15, -12), Color("b9672f"), 6, true)
				for p: Vector2 in [Vector2(-5, -3), Vector2(5, -2), Vector2(0, 7)]:
					draw_circle(p, 3.2, Color("d8432f"))
			"uivo":
				draw_colored_polygon(PackedVector2Array([Vector2(-14, -5), Vector2(-5, -5), Vector2(5, -14), Vector2(5, 14), Vector2(-5, 5), Vector2(-14, 5)]), i)
				draw_arc(Vector2(5, 0), 7, -0.9, 0.9, 10, i, 3.2, true)
				draw_arc(Vector2(5, 0), 13, -0.9, 0.9, 12, i, 3.2, true)
			"abraco":
				var r := Color("e8415a")
				draw_circle(Vector2(-6, -5), 7.8, r)
				draw_circle(Vector2(6, -5), 7.8, r)
				draw_colored_polygon(PackedVector2Array([Vector2(-13, -2), Vector2(13, -2), Vector2(0, 15)]), r)
		if not gem.is_empty():
			_seal(Vector2(17, -17), gem["el"])

	## Selo do elemento no canto da arma.
	func _seal(o: Vector2, el: String) -> void:
		draw_circle(o, 13, Ui.INK)
		var c: Color = Game.EL_COL[el]
		match el:
			"fogo":
				draw_colored_polygon(PackedVector2Array([o + Vector2(0, -10), o + Vector2(7, 2), o + Vector2(4, 8), o + Vector2(-4, 8), o + Vector2(-7, 2)]), c)
				draw_circle(o + Vector2(0, 4), 3.0, Color("ffe27a"))
			"gelo":
				for n in 3:
					var v := Vector2.from_angle(PI * n / 3.0 + PI / 6.0) * 9.0
					draw_line(o - v, o + v, c, 2.6, true)
			"raio":
				draw_polyline(PackedVector2Array([o + Vector2(3, -9), o + Vector2(-4, 1), o + Vector2(4, 0), o + Vector2(-3, 9)]), c, 3.4, true)
			"sangue":
				draw_circle(o + Vector2(0, 3), 6, c)
				draw_colored_polygon(PackedVector2Array([o + Vector2(0, -10), o + Vector2(5.4, 0.5), o + Vector2(-5.4, 0.5)]), c)
			"lua":
				draw_circle(o, 8.5, c)
				draw_circle(o + Vector2(4, -2), 7.0, Ui.INK)
			"rosa":
				for n in 5:
					draw_circle(o + Vector2.from_angle(TAU * n / 5.0 - PI / 2.0) * 5.0, 4.0, c)
				draw_circle(o, 3.0, Color("ffe27a"))

static func volume(which: String) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	var l := label("Música" if which == "vol_music" else "Efeitos", 17, PAPER, 6)
	l.custom_minimum_size.x = 78
	h.add_child(l)
	var s := HSlider.new()
	s.max_value = 1.0
	s.step = 0.05
	s.value = Meta.get(which)
	s.custom_minimum_size = Vector2(210, 26)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.focus_mode = Control.FOCUS_NONE
	s.value_changed.connect(func(v: float) -> void:
		Meta.set(which, v)
		Sfx.volume()
		if which == "vol_sfx":
			Sfx.play("pickup", -6.0, 1.0, 120))
	s.drag_ended.connect(func(_c: bool) -> void: Meta.save())
	h.add_child(s)
	return h
