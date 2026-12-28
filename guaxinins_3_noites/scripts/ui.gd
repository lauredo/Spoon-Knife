class_name Ui

## Cores, fonte e peças da interface.

const INK := Color("241c33")
const PAPER := Color("fff6e4")
const SUN := Color("ffc53d")
const LEAF := Color("6fd07a")
static var _font: SystemFont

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

static func label(text: String, size := 18, col := PAPER, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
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
		draw_circle(Vector2.ZERO, 31, Ui.INK)
		draw_circle(Vector2.ZERO, 27.5, c)
		draw_circle(Vector2(0, -4), 22, c.lightened(0.22))
		var i := Ui.INK
		var w := Color.WHITE
		match id:
			"paladinoarma":
				draw_line(Vector2(-12, 14), Vector2(13, -15), i, 9, true)
				draw_line(Vector2(-6, 7), Vector2(12, -14), Color("eef4ff"), 5, true)
				draw_line(Vector2(-13, 1), Vector2(0, 14), Color("ffcf4d"), 5, true)
			"paladino0":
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
				draw_circle(Vector2(3, 2), 13, Color("e2441d"))
				draw_circle(Vector2(5, 4), 8, Color("ffb02e"))
				draw_colored_polygon(PackedVector2Array([Vector2(-18, -12), Vector2(2, -10), Vector2(-8, 4)]), Color("e2441d"))
			"black0":
				for n in 3:
					var v := Vector2.from_angle(PI * n / 3.0 + PI / 6.0)
					draw_line(v * -17, v * 17, Color("d6f4ff"), 4.5, true)
				draw_circle(Vector2.ZERO, 5, Color("6fd0ff"))
			"black1":
				draw_arc(Vector2.ZERO, 17, 0, TAU, 28, Color("5b2fb0"), 3.5, true)
				var pts := PackedVector2Array()
				for n in 6:
					pts.append(Vector2.from_angle(-PI / 2.0 + TAU * (n * 2 % 5) / 5.0) * 15)
				draw_polyline(pts, Color("5b2fb0"), 3, true)
			"black2":
				for n in 9:
					var v := Vector2.from_angle(TAU * n / 9.0)
					draw_colored_polygon(PackedVector2Array([v * 21, v.rotated(0.45) * 9, v.rotated(-0.45) * 9]), Color("e2341d"))
				draw_circle(Vector2.ZERO, 10, Color("ffcf4d"))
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
