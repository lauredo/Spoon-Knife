class_name Models

## Todos os bichos e objetos, feitos por código. Tudo olha para +Z.

const WHITE := Color("f6f1e6")
const DARK := Color("2b2530")

static func _eyes(b: MB, p: Vector3, gap: float, r: float, col := WHITE, glow := false) -> void:
	for s: float in [-1.0, 1.0]:
		var c := col
		if glow:
			c.a = 0.0
		b.ball(p + Vector3(gap * s, 0, 0), Vector3(r, r * 1.15, r * 0.6), c)
		if not glow:
			b.ball(p + Vector3(gap * s * 0.92, 0, r * 0.45), Vector3(r * 0.55, r * 0.7, r * 0.35), DARK)

static func puff() -> ArrayMesh:
	return MB.new().ball(Vector3.ZERO, Vector3.ONE, Color.WHITE).build()

static func chest() -> ArrayMesh:
	var w := Color("b5713c")
	var g := Color("ffcf4d")
	var b := MB.new()
	b.box(Vector3(0, 0.34, 0), Vector3(1.10, 0.62, 0.76), w)
	b.cyl(Vector3(0, 0.66, 0), 0.38, 0.38, 1.10, w.lightened(0.1), Vector3(0, 0, 90), 14)
	for x: float in [-0.42, 0.42]:
		b.cyl(Vector3(x, 0.66, 0), 0.41, 0.41, 0.14, g, Vector3(0, 0, 90), 14)
		b.box(Vector3(x, 0.34, 0), Vector3(0.14, 0.66, 0.81), g)
	g.a = 0.4
	b.box(Vector3(0, 0.58, 0.40), Vector3(0.24, 0.28, 0.10), g)
	return b.build()

# ── Cenário ─────────────────────────────────────────────────────────────────

static func tree(v: int) -> ArrayMesh:
	var leaf: Color = [Color("4fa34d"), Color("6cb548"), Color("e79a3c"), Color("e27fa1")][v]
	var t := Color("8a5a3b")
	var b := MB.new()
	b.cyl(Vector3(0, 0.75, 0), 0.17, 0.30, 1.5, t, Vector3.ZERO, 9)
	b.ball(Vector3(0, 2.10, 0), Vector3(1.15, 0.95, 1.15), leaf)
	b.ball(Vector3(0.62, 1.80, 0.35), Vector3(0.72, 0.62, 0.72), leaf.darkened(0.12))
	b.ball(Vector3(-0.66, 1.88, -0.12), Vector3(0.74, 0.64, 0.74), leaf.darkened(0.08))
	b.ball(Vector3(-0.10, 2.78, 0.05), Vector3(0.72, 0.60, 0.72), leaf.lightened(0.12))
	return b.build()

static func pine() -> ArrayMesh:
	var b := MB.new()
	b.cyl(Vector3(0, 0.40, 0), 0.14, 0.22, 0.8, Color("7a4f36"), Vector3.ZERO, 8)
	for k in 3:
		b.cyl(Vector3(0, 1.15 + k * 0.72, 0), 0.0, 1.05 - k * 0.24, 1.15, Color("2f8262").lightened(k * 0.09), Vector3.ZERO, 10)
	return b.build()

static func bush(v: int) -> ArrayMesh:
	var g := Color("58a24c") if v == 0 else Color("3f8f55")
	var b := MB.new()
	b.ball(Vector3(0, 0.36, 0), Vector3(0.62, 0.46, 0.55), g)
	b.ball(Vector3(0.44, 0.27, 0.12), Vector3(0.40, 0.34, 0.40), g.darkened(0.1))
	b.ball(Vector3(-0.42, 0.29, 0.06), Vector3(0.42, 0.36, 0.42), g.lightened(0.07))
	if v == 0:
		for p: Vector3 in [Vector3(0.2, 0.72, 0.28), Vector3(-0.28, 0.62, 0.38), Vector3(0.52, 0.52, 0.36), Vector3(-0.05, 0.50, 0.55)]:
			b.ball(p, Vector3(0.09, 0.09, 0.09), Color("f5617a"))
	return b.build()

static func rock_mesh() -> ArrayMesh:
	var b := MB.new()
	b.rock(Vector3(0, 0.30, 0), Vector3(0.62, 0.46, 0.55), Color("9aa0ae"), Vector3(0, 20, 6))
	b.rock(Vector3(0.52, 0.16, 0.22), Vector3(0.32, 0.26, 0.30), Color("848b9b"), Vector3(10, 60, 0))
	return b.build()

static func flower(col: Color) -> ArrayMesh:
	var b := MB.new()
	b.cyl(Vector3(0, 0.13, 0), 0.02, 0.02, 0.26, Color("3f8f45"), Vector3.ZERO, 5)
	for k in 5:
		var a := TAU * k / 5.0
		b.ball(Vector3(sin(a) * 0.085, 0.28, cos(a) * 0.085), Vector3(0.07, 0.035, 0.07), col)
	b.ball(Vector3(0, 0.30, 0), Vector3(0.05, 0.04, 0.05), Color("ffd84d"))
	return b.build()

static func tuft() -> ArrayMesh:
	var b := MB.new()
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		b.cyl(Vector3(sin(a) * 0.07, 0.15, cos(a) * 0.07), 0.0, 0.045, 0.34, Color("7cc04f").darkened(k * 0.04), Vector3(cos(a) * 20, 0, -sin(a) * 20), 4)
	return b.build()

static func lamp() -> ArrayMesh:
	var m := Color("3c4660")
	var b := MB.new()
	b.cyl(Vector3(0, 0.12, 0), 0.16, 0.24, 0.24, m, Vector3.ZERO, 10)
	b.cyl(Vector3(0, 1.45, 0), 0.055, 0.075, 2.7, m, Vector3.ZERO, 8)
	b.ball(Vector3(0, 2.95, 0), Vector3(0.27, 0.30, 0.27), Color(1.0, 0.86, 0.52, 0.0))
	b.cyl(Vector3(0, 3.25, 0), 0.05, 0.30, 0.18, m, Vector3.ZERO, 10)
	return b.build()

static func bin() -> ArrayMesh:
	var c := Color("5aa37c")
	var b := MB.new()
	b.cyl(Vector3(0, 0.42, 0), 0.36, 0.29, 0.84, c, Vector3.ZERO, 14)
	b.ring(Vector3(0, 0.60, 0), 0.31, 0.40, c.darkened(0.25))
	b.cyl(Vector3(0.06, 0.90, 0), 0.30, 0.41, 0.12, Color("b9c4d0"), Vector3(0, 0, -9), 14)
	b.ball(Vector3(-0.42, 0.18, 0.25), Vector3(0.24, 0.20, 0.24), Color("46424f"))
	return b.build()

static func bench() -> ArrayMesh:
	var w := Color("c98a50")
	var m := Color("4b5168")
	var b := MB.new()
	for z: float in [-0.16, 0.04, 0.24]:
		b.box(Vector3(0, 0.46, z), Vector3(1.7, 0.07, 0.16), w)
	for y: float in [0.72, 0.92]:
		b.box(Vector3(0, y, -0.30), Vector3(1.7, 0.14, 0.06), w, Vector3(-10, 0, 0))
	for x: float in [-0.7, 0.7]:
		b.box(Vector3(x, 0.22, 0.02), Vector3(0.09, 0.44, 0.52), m)
		b.box(Vector3(x, 0.72, -0.35), Vector3(0.08, 0.60, 0.06), m, Vector3(-10, 0, 0))
	return b.build()

static func fountain() -> ArrayMesh:
	var s := Color("c9c5d2")
	var b := MB.new()
	b.cyl(Vector3(0, 0.25, 0), 2.1, 2.25, 0.5, s, Vector3.ZERO, 28)
	b.cyl(Vector3(0, 0.51, 0), 1.85, 1.85, 0.04, Color(0.42, 0.80, 0.95, 0.75), Vector3.ZERO, 28)
	b.ring(Vector3(0, 0.52, 0), 1.86, 2.26, s.lightened(0.1))
	b.cyl(Vector3(0, 0.95, 0), 0.20, 0.32, 0.95, s, Vector3.ZERO, 12)
	b.cyl(Vector3(0, 1.45, 0), 0.92, 0.28, 0.28, s.lightened(0.06), Vector3.ZERO, 20)
	b.cyl(Vector3(0, 1.60, 0), 0.80, 0.80, 0.04, Color(0.50, 0.86, 0.98, 0.7), Vector3.ZERO, 20)
	# Estátua: o guaxinim fundador, claro.
	b.ball(Vector3(0, 1.98, 0), Vector3(0.24, 0.32, 0.22), s)
	b.ball(Vector3(0, 2.42, 0.02), Vector3(0.27, 0.23, 0.24), s)
	for x: float in [-0.17, 0.17]:
		b.cyl(Vector3(x, 2.64, 0), 0.0, 0.09, 0.18, s, Vector3.ZERO, 8)
	return b.build()

static func fence() -> ArrayMesh:
	var w := Color("f3e9d6")
	var b := MB.new()
	for k in 3:
		var x := -0.62 + k * 0.62
		b.box(Vector3(x, 0.46, 0), Vector3(0.20, 0.92, 0.10), w)
		b.cyl(Vector3(x, 1.00, 0), 0.0, 0.13, 0.16, w, Vector3(0, 45, 0), 4)
	b.box(Vector3(0, 0.32, -0.02), Vector3(1.95, 0.10, 0.07), w.darkened(0.08))
	b.box(Vector3(0, 0.68, -0.02), Vector3(1.95, 0.10, 0.07), w.darkened(0.08))
	return b.build()

static func house(v: int) -> ArrayMesh:
	var wall: Color = [Color("f2c879"), Color("8fc6c9"), Color("ef9a8d"), Color("c5b1e0")][v]
	var roof: Color = [Color("c4553f"), Color("48658f"), Color("7d4a63"), Color("4e7f6a")][v]
	var win := Color(1.0, 0.84, 0.48, 0.0)
	var h := 3.0 + (v % 2) * 1.5
	var b := MB.new()
	b.box(Vector3(0, h * 0.5, 0), Vector3(5.4, h, 4.6), wall)
	b.box(Vector3(0, 0.2, 0), Vector3(5.6, 0.4, 4.8), wall.darkened(0.3))
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0, h + 0.75, 1.32 * s), Vector3(6.2, 0.28, 3.25), roof, Vector3(33 * s, 0, 0))
	b.box(Vector3(0, h + 0.55, 0), Vector3(5.2, 1.35, 2.0), wall.darkened(0.06))
	b.box(Vector3(1.6, h + 1.7, -0.7), Vector3(0.6, 1.3, 0.6), Color("9d6455"))
	b.box(Vector3(0, 0.95, 2.34), Vector3(1.0, 1.9, 0.12), roof.darkened(0.2))
	for y in range(0, 1 + v % 2):
		for x: float in [-1.75, 1.75]:
			b.box(Vector3(x, 1.65 + y * 1.6, 2.33), Vector3(1.12, 1.02, 0.10), WHITE)
			b.box(Vector3(x, 1.65 + y * 1.6, 2.37), Vector3(0.88, 0.78, 0.10), win)
	return b.build()

# ── Pontos de interesse ─────────────────────────────────────────────────────

static func campfire() -> ArrayMesh:
	var b := MB.new()
	for k in 9:
		var a := TAU * k / 9.0
		b.rock(Vector3(sin(a) * 0.72, 0.10, cos(a) * 0.72), Vector3(0.20, 0.16, 0.18), Color("8d8794"), Vector3(0, k * 50, 0))
	for k in 5:
		var a := TAU * k / 5.0
		b.cyl(Vector3(sin(a) * 0.22, 0.30, cos(a) * 0.22), 0.07, 0.10, 0.85, Color("7a4b30"), Vector3(cos(a) * -38, 0, sin(a) * 38), 7)
	return b.build()

static func flame(col: Color) -> ArrayMesh:
	var o := col
	o.a = 0.0
	var c := col.lerp(Color("fff2a8"), 0.7)
	c.a = 0.0
	var b := MB.new()
	b.cyl(Vector3(0, 0.62, 0), 0.0, 0.38, 1.15, o, Vector3.ZERO, 9)
	b.cyl(Vector3(0.18, 0.46, 0.10), 0.0, 0.22, 0.75, o, Vector3(10, 0, -12), 8)
	b.cyl(Vector3(-0.17, 0.44, -0.06), 0.0, 0.22, 0.70, o, Vector3(-8, 0, 14), 8)
	b.cyl(Vector3(0, 0.48, 0.16), 0.0, 0.20, 0.66, c, Vector3.ZERO, 8)
	return b.build()

static func tent(col: Color) -> ArrayMesh:
	var b := MB.new()
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(0.56 * s, 0.78, 0), Vector3(0.09, 1.95, 2.3), col if s > 0 else col.darkened(0.12), Vector3(0, 0, 36 * s))
		b.cyl(Vector3(0, 0.80, 1.12 * s), 0.05, 0.05, 1.65, Color("7a4b30"), Vector3.ZERO, 6)
	b.box(Vector3(0, 0.55, -0.95), Vector3(1.2, 1.0, 0.08), col.darkened(0.45))
	b.box(Vector3(0, 0.03, 0), Vector3(1.7, 0.06, 2.1), Color("5b4a44"))
	b.box(Vector3(0.62, 0.92, 0.35), Vector3(0.10, 0.42, 0.42), Color("f3e2c0"), Vector3(0, 0, 36))
	return b.build()

static func log_seat() -> ArrayMesh:
	var w := Color("9b6a43")
	return MB.new().cyl(Vector3(0, 0.24, 0), 0.24, 0.26, 1.7, w, Vector3(0, 0, 90), 11) \
		.cyl(Vector3(0.86, 0.24, 0), 0.18, 0.18, 0.03, Color("e2bd86"), Vector3(0, 0, 90), 11) \
		.cyl(Vector3(-0.86, 0.24, 0), 0.18, 0.18, 0.03, Color("e2bd86"), Vector3(0, 0, 90), 11).build()

static func totem(skulls: int) -> ArrayMesh:
	var s := Color("8f86a3")
	var b := MB.new()
	b.cyl(Vector3(0, 0.14, 0), 0.85, 1.0, 0.28, s.darkened(0.25), Vector3.ZERO, 8)
	for k in skulls:
		var y := 0.72 + k * 0.78
		b.box(Vector3(0, y, 0), Vector3(0.86 - k * 0.08, 0.70, 0.74 - k * 0.06), s.lightened(k * 0.07), Vector3(0, k * 7 - 5, 0))
		for x: float in [-0.19, 0.19]:
			b.ball(Vector3(x, y + 0.08, 0.38 - k * 0.03), Vector3(0.10, 0.12, 0.06), Color(0.75, 0.40, 1.0, 0.0))
			b.cyl(Vector3(x * 2.0, y + 0.40, 0), 0.0, 0.11, 0.26, s, Vector3(0, 0, -x * 60), 6)
		b.box(Vector3(0, y - 0.20, 0.36 - k * 0.03), Vector3(0.44, 0.10, 0.08), DARK)
	return b.build()

static func crow() -> ArrayMesh:
	var f := Color("3b3552")
	var b := MB.new()
	b.ball(Vector3(0, 0.75, 0), Vector3(0.42, 0.52, 0.38), f)
	b.ball(Vector3(0, 1.38, 0.06), Vector3(0.34, 0.32, 0.32), f.lightened(0.06))
	b.cyl(Vector3(0, 1.32, 0.48), 0.0, 0.11, 0.40, Color("ffab3d"), Vector3(96, 0, 0), 8)
	_eyes(b, Vector3(0, 1.45, 0.30), 0.16, 0.09)
	b.cyl(Vector3(0, 1.74, 0), 0.27, 0.27, 0.34, Color("c4453f"), Vector3.ZERO, 14)
	b.cyl(Vector3(0, 1.60, 0), 0.50, 0.50, 0.06, Color("a33630"), Vector3.ZERO, 16)
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(0.42 * s, 0.72, 0.02), Vector3(0.12, 0.38, 0.26), f.darkened(0.15), Vector3(0, 0, 12 * s))
		b.cyl(Vector3(0.15 * s, 0.14, 0), 0.04, 0.04, 0.28, Color("ffab3d"), Vector3.ZERO, 6)
	return b.build()

static func stall() -> ArrayMesh:
	var w := Color("b5794a")
	var b := MB.new()
	b.box(Vector3(0, 0.45, 0), Vector3(5.2, 0.9, 0.9), w)
	b.box(Vector3(0, 0.93, 0), Vector3(5.5, 0.12, 1.15), w.lightened(0.15))
	for x: float in [-2.6, 2.6]:
		b.cyl(Vector3(x, 1.5, -0.5), 0.07, 0.07, 3.0, w.darkened(0.2), Vector3.ZERO, 8)
	for k in 8:
		b.box(Vector3(-2.45 + k * 0.70, 2.85, 0.05), Vector3(0.70, 0.10, 1.7), Color("d8514a") if k % 2 == 0 else Color("fff1da"), Vector3(18, 0, 0))
	return b.build()

static func coin() -> ArrayMesh:
	var g := Color("ffc93d")
	g.a = 0.6
	return MB.new().cyl(Vector3.ZERO, 0.20, 0.20, 0.07, g, Vector3(90, 0, 0), 14) \
		.cyl(Vector3.ZERO, 0.12, 0.12, 0.09, g.darkened(0.2), Vector3(90, 0, 0), 14).build()

static func snack() -> ArrayMesh:
	return MB.new().box(Vector3(0, 0, 0), Vector3(0.46, 0.10, 0.36), Color("ffce62"), Vector3(0, 20, 0)) \
		.cyl(Vector3(-0.08, 0.06, 0.04), 0.07, 0.07, 0.05, Color("d8432f")) \
		.cyl(Vector3(0.10, 0.06, -0.05), 0.07, 0.07, 0.05, Color("d8432f")) \
		.box(Vector3(0, 0.02, -0.20), Vector3(0.50, 0.14, 0.09), Color("b9672f"), Vector3(0, 20, 0)).build()

# ── Classes: projéteis, armas e chapéus ─────────────────────────────────────

static func arrow() -> ArrayMesh:
	return MB.new().cyl(Vector3.ZERO, 0.035, 0.035, 0.95, Color("e9cfa0"), Vector3(90, 0, 0), 6) \
		.cyl(Vector3(0, 0, 0.55), 0.0, 0.10, 0.24, Color(1.0, 0.62, 0.86, 0.3), Vector3(90, 0, 0), 6) \
		.box(Vector3(0, 0, -0.42), Vector3(0.20, 0.02, 0.22), Color("ff9ed2")) \
		.box(Vector3(0, 0, -0.42), Vector3(0.02, 0.20, 0.22), Color("ff9ed2")).build()

static func orb(col: Color) -> ArrayMesh:
	var c := col
	c.a = 0.45
	return MB.new().ball(Vector3.ZERO, Vector3(0.27, 0.27, 0.27), c) \
		.cyl(Vector3(0, 0, -0.34), 0.0, 0.20, 0.55, Color(col.darkened(0.1), 0.5), Vector3(-90, 0, 0), 9).build()

## Pedra em brasa. +Z é para onde ela cai; o fogo fica atrás.
static func meteor() -> ArrayMesh:
	var b := MB.new().rock(Vector3.ZERO, Vector3(1.0, 0.95, 1.05), Color("4a332e"), Vector3(20, 35, 0)) \
		.rock(Vector3(0.42, 0.34, 0.2), Vector3(0.55, 0.5, 0.5), Color("5d4038"), Vector3(0, 60, 25)) \
		.rock(Vector3(-0.48, -0.2, 0.25), Vector3(0.5, 0.55, 0.5), Color("3b2926"), Vector3(40, 0, 10))
	for p: Vector3 in [Vector3(0.15, 0.62, 0.62), Vector3(-0.55, 0.42, 0.5), Vector3(0.62, -0.25, 0.55), Vector3(-0.1, -0.3, 0.95), Vector3(-0.2, 0.9, 0.0), Vector3(0.75, 0.55, -0.2)]:
		b.ball(p, Vector3(0.2, 0.2, 0.2), Color(1.0, 0.62, 0.18, 0.3))
	b.cyl(Vector3(0, 0, -1.7), 0.0, 1.0, 3.0, Color(1.0, 0.36, 0.10, 0.35), Vector3(-90, 0, 0), 12)
	return b.cyl(Vector3(0, 0.1, -1.4), 0.0, 0.7, 3.6, Color(1.0, 0.78, 0.25, 0.25), Vector3(-90, 0, 0), 10).build()

## Martelo de Luz, deitado no eixo do voo e com o centro no meio: gira bonito.
static func hammer() -> ArrayMesh:
	var gold := Color(1.0, 0.80, 0.30, 0.45)
	var white := Color(1.0, 0.95, 0.72, 0.25)
	return MB.new().cyl(Vector3(0, -0.30, 0), 0.07, 0.07, 1.15, gold, Vector3.ZERO, 8) \
		.box(Vector3(0, 0.42, 0), Vector3(0.50, 0.50, 1.05), white) \
		.box(Vector3(0, 0.42, 0.44), Vector3(0.60, 0.60, 0.16), gold) \
		.box(Vector3(0, 0.42, -0.44), Vector3(0.60, 0.60, 0.16), gold) \
		.ball(Vector3(0, -0.90, 0), Vector3(0.12, 0.12, 0.12), gold).build()

## Na mão direita. A mão é a origem; +Y sobe pelo cabo.
static func weapon(cls: String) -> ArrayMesh:
	var b := MB.new()
	var gold := Color("ffcf4d")
	match cls:
		"paladino":
			b.cyl(Vector3(0, 0, 0), 0.045, 0.045, 0.30, Color("5a3d6b"), Vector3.ZERO, 8)
			b.box(Vector3(0, 0.18, 0), Vector3(0.44, 0.09, 0.12), gold)
			b.box(Vector3(0, 0.62, 0), Vector3(0.17, 0.82, 0.06), Color("e8f0ff"))
			b.cyl(Vector3(0, 1.12, 0), 0.0, 0.085, 0.20, Color("e8f0ff"), Vector3(0, 45, 0), 4)
			b.box(Vector3(0, 0.55, 0), Vector3(0.05, 0.66, 0.075), Color(0.55, 0.78, 1.0, 0.5))
			b.ball(Vector3(0, -0.18, 0), Vector3(0.07, 0.07, 0.07), gold)
		"bardo":
			for s: float in [-1.0, 1.0]:
				b.ball(Vector3(0, 0.26 * s, 0.16), Vector3(0.055, 0.24, 0.07), Color("b9743c"), Vector3(32 * s, 0, 0))
				b.ball(Vector3(0, 0.58 * s, 0.05), Vector3(0.05, 0.20, 0.055), gold, Vector3(-28 * s, 0, 0))
			for k in 3:
				b.cyl(Vector3(-0.02 + k * 0.02, 0, -0.02 + k * 0.05), 0.010, 0.010, 1.20 - k * 0.24, Color(1, 0.92, 1, 0.5), Vector3.ZERO, 4)
		"white":
			b.cyl(Vector3(0, 0.15, 0), 0.04, 0.05, 1.45, Color("f7efe2"), Vector3.ZERO, 8)
			b.ring(Vector3(0, 1.08, 0), 0.17, 0.25, gold, Vector3(90, 0, 0))
			b.ball(Vector3(0, 1.08, 0), Vector3(0.12, 0.12, 0.12), Color(1.0, 0.72, 0.78, 0.2))
			for s: float in [-1.0, 1.0]:
				b.ball(Vector3(0.27 * s, 1.16, 0), Vector3(0.19, 0.07, 0.04), Color.WHITE, Vector3(0, 0, 35 * s))
		"black":
			b.cyl(Vector3(0, 0.15, 0), 0.045, 0.055, 1.45, Color("6b4630"), Vector3(0, 0, 3), 7)
			b.ball(Vector3(-0.10, 0.98, 0), Vector3(0.05, 0.20, 0.05), Color("6b4630"), Vector3(0, 0, 32))
			b.ball(Vector3(0.10, 1.00, 0), Vector3(0.05, 0.18, 0.05), Color("6b4630"), Vector3(0, 0, -32))
			b.rock(Vector3(0, 1.16, 0), Vector3(0.13, 0.19, 0.13), Color(1.0, 0.42, 0.18, 0.15))
		"assassina":   # uma em cada mão
			b.cyl(Vector3(0, 0, 0), 0.045, 0.045, 0.26, Color("5a2036"), Vector3.ZERO, 8)
			b.ball(Vector3(0, -0.16, 0), Vector3(0.065, 0.065, 0.065), gold)
			b.box(Vector3(0, 0.15, 0), Vector3(0.30, 0.07, 0.11), gold)
			b.box(Vector3(0, 0.42, 0), Vector3(0.15, 0.50, 0.05), Color("eef0ff"))
			b.cyl(Vector3(0, 0.77, 0), 0.0, 0.075, 0.22, Color("eef0ff"), Vector3(0, 45, 0), 4)
			b.box(Vector3(0, 0.42, 0), Vector3(0.045, 0.44, 0.066), Color(1.0, 0.42, 0.60, 0.4))
	return b.build()

## Cabelo por corte (ver Data.SKIN): 2 comprido, 3 curto, 4 maria-chiquinha. Preso na cabeça; y = 0 é o pescoço.
static func hair(cut: int, col: Color) -> ArrayMesh:
	var b := MB.new()
	col.a = 0.6   # um pouco de luz própria: o branco continua branco na sombra
	var dk := col.darkened(0.14)
	b.ball(Vector3(0, 0.39, -0.06), Vector3(0.468, 0.275, 0.375), col)
	for q: Array in [[-0.31, 0.44, -16.0, 0.30], [-0.17, 0.50, -10.0, 0.27], [-0.01, 0.53, 6.0, 0.24], [0.15, 0.51, 16.0, 0.27], [0.30, 0.45, 20.0, 0.31]]:   # franja em pontas, jogada para o lado
		b.cyl(Vector3(q[0], q[1], 0.335 - float(q[0]) * float(q[0]) * 1.25), 0.125, 0.0, q[3], col if absf(q[0]) < 0.2 else col.lightened(0.04), Vector3(-24, float(q[0]) * 70.0, q[2]), 9)
	match cut:
		2:
			for s: float in [-1.0, 1.0]:   # mechas que descem na frente dos ombros
				b.cyl(Vector3(0.425 * s, 0.07, 0.13), 0.115, 0.0, 0.78, col, Vector3(-4, 0, 3 * s), 9)
				b.cyl(Vector3(0.40 * s, 0.05, -0.06), 0.15, 0.05, 0.72, dk, Vector3(6, 0, 2 * s), 9)
			b.ball(Vector3(0, 0.02, -0.29), Vector3(0.42, 0.56, 0.19), col)
			for q: Array in [[-0.29, -0.40, 0.44], [-0.14, -0.50, 0.52], [0.02, -0.55, 0.56], [0.17, -0.49, 0.50], [0.30, -0.39, 0.42]]:   # pontas nas costas
				b.cyl(Vector3(q[0], q[1], -0.37), 0.15, 0.0, q[2], col if absf(q[0]) > 0.1 else dk, Vector3(8, 0, float(q[0]) * 30.0), 9)
		3:
			for q: Array in [[-0.24, 0.26, 26.0], [0.0, 0.30, 4.0], [0.22, 0.27, -22.0]]:   # topete
				b.cyl(Vector3(q[0], 0.68, -0.10), 0.0, 0.14, q[1], col, Vector3(-30, 0, q[2]), 9)
			for q: Array in [[-0.30, 20.0], [0.0, 0.0], [0.30, -20.0]]:   # nuca
				b.cyl(Vector3(q[0], 0.16, -0.31), 0.19, 0.0, 0.42, dk if q[0] == 0.0 else col, Vector3(-16, 0, -float(q[1]) * 0.4), 9)
		4:
			b.ball(Vector3(0, 0.24, -0.22), Vector3(0.40, 0.26, 0.21), dk)
			for s: float in [-1.0, 1.0]:
				b.ball(Vector3(0.49 * s, 0.42, -0.16), Vector3(0.09, 0.09, 0.09), Color("ff5f86"))
				b.ball(Vector3(0.60 * s, 0.28, -0.18), Vector3(0.14, 0.18, 0.14), col, Vector3(0, 0, 30 * s))
				b.cyl(Vector3(0.68 * s, -0.08, -0.18), 0.155, 0.0, 0.74, col, Vector3(0, 0, 8 * s), 10)
	return b.build()

static func shield() -> ArrayMesh:
	var blue := Color("4f86e0")
	return MB.new().cyl(Vector3(0, 0, 0), 0.40, 0.40, 0.09, Color("dfe8f5"), Vector3(90, 0, 0), 6) \
		.cyl(Vector3(0, 0, 0.03), 0.33, 0.33, 0.09, blue, Vector3(90, 0, 0), 6) \
		.box(Vector3(0, 0, 0.08), Vector3(0.10, 0.46, 0.04), Color("ffcf4d")) \
		.box(Vector3(0, 0.05, 0.08), Vector3(0.38, 0.10, 0.04), Color("ffcf4d")).build()

## Frasco de poção; y = 0 é o fundo.
static func flask() -> ArrayMesh:
	var g := Color("5fe07a")
	return MB.new().ball(Vector3(0, 0.13, 0), Vector3(0.13, 0.13, 0.13), Color(g, 0.35)) \
		.cyl(Vector3(0, 0.28, 0), 0.045, 0.06, 0.14, Color("dff7ff"), Vector3.ZERO, 10) \
		.cyl(Vector3(0, 0.37, 0), 0.055, 0.045, 0.07, Color("b9743c"), Vector3.ZERO, 8).build()

static func gold_pin() -> Color:
	return Color("ffcf4d")

## Preso na cabeça; y = 0 é o pescoço.
static func hat(cls: String) -> ArrayMesh:
	var b := MB.new()
	match cls:
		"paladino":
			b.ring(Vector3(0, 0.46, 0.0), 0.34, 0.45, Color("dfe8f5"), Vector3(-8, 0, 0))
			b.cyl(Vector3(0, 0.62, 0.36), 0.0, 0.11, 0.30, Color("ffcf4d"), Vector3(-14, 0, 0), 5)
			b.ball(Vector3(0, 0.51, 0.40), Vector3(0.075, 0.075, 0.05), Color(0.5, 0.8, 1.0, 0.3))
			for s: float in [-1.0, 1.0]:
				b.ball(Vector3(0.50 * s, 0.56, -0.05), Vector3(0.05, 0.22, 0.13), Color.WHITE, Vector3(-18, 0, -28 * s))
				b.ball(Vector3(0.55 * s, 0.48, -0.12), Vector3(0.05, 0.16, 0.10), Color("cfe0ff"), Vector3(-30, 0, -34 * s))
		"bardo":
			var g := Color("3fa65a")
			b.ball(Vector3(0.05, 0.60, -0.03), Vector3(0.40, 0.17, 0.37), g, Vector3(0, 0, -12))
			b.ball(Vector3(0.24, 0.66, -0.08), Vector3(0.24, 0.13, 0.26), g.darkened(0.12), Vector3(0, 0, -22))
			b.ring(Vector3(0, 0.52, 0), 0.32, 0.41, Color("ffcf4d"), Vector3(0, 0, -8))
			b.ball(Vector3(-0.28, 0.88, -0.10), Vector3(0.07, 0.34, 0.12), Color("ff8fc4"), Vector3(-24, 0, 22))
			b.ball(Vector3(-0.34, 1.06, -0.20), Vector3(0.05, 0.18, 0.08), Color("fff0f8"), Vector3(-38, 0, 26))
		"white":
			var w := Color("fffaf3")
			var red := Color("e8425a")
			b.ball(Vector3(0, 0.33, -0.12), Vector3(0.51, 0.46, 0.38), w)
			for s: float in [-1.0, 1.0]:
				b.cyl(Vector3(0.30 * s, 0.76, -0.08), 0.02, 0.19, 0.30, w, Vector3(0, 0, -20 * s), 10)
				for k in 3:
					b.cyl(Vector3((0.47 - k * 0.05) * s, 0.08 + k * 0.20, 0.13 - k * 0.02), 0.0, 0.08, 0.13, red, Vector3(0, 0, 90 * s - 20 * s), 3)
			for k in 3:
				b.cyl(Vector3(-0.17 + k * 0.17, 0.70, 0.14), 0.0, 0.075, 0.13, red, Vector3(60, 0, 0), 3)
		"black":
			var h := Color("e8b64c")
			b.cyl(Vector3(0, 0.50, 0), 0.62, 0.70, 0.07, h, Vector3(-4, 0, 0), 18)
			b.cyl(Vector3(0, 0.76, -0.02), 0.22, 0.38, 0.48, h, Vector3(-6, 0, 0), 14)
			b.cyl(Vector3(0.05, 1.10, -0.10), 0.09, 0.22, 0.32, h.darkened(0.06), Vector3(-18, 0, -14), 12)
			b.cyl(Vector3(0.15, 1.31, -0.17), 0.0, 0.10, 0.26, h.darkened(0.12), Vector3(-26, 0, -38), 10)
			b.cyl(Vector3(0, 0.60, -0.01), 0.36, 0.39, 0.13, Color("3b3170"), Vector3(-5, 0, 0), 16)
			b.box(Vector3(0, 0.60, 0.38), Vector3(0.17, 0.14, 0.05), Color("ff7a3d"))
		"assassina":   # só uma flor, sem esconder o cabelo
			var red := Color("e5365f")
			for k in 5:
				var a := TAU * k / 5.0
				b.ball(Vector3(0.36 + cos(a) * 0.085, 0.66 + sin(a) * 0.085, 0.17), Vector3(0.065, 0.065, 0.04), red, Vector3(0, 28, 0))
			b.ball(Vector3(0.375, 0.66, 0.20), Vector3(0.045, 0.045, 0.035), gold_pin())
	return b.build()

## Onda de fogo da Espada Solar: meia-lua deitada, abrindo para +Z.
static func wave() -> ArrayMesh:
	var b := MB.new()
	for k in 9:
		var a := (k - 4) * 0.27
		var w := 1.0 - absf(k - 4) * 0.17
		b.ball(Vector3(sin(a) * 1.35, 0, cos(a) * 1.35 - 1.0), Vector3(0.30, 0.16 + 0.22 * w, 0.30 * w + 0.06), Color(1.0, 0.45 + 0.35 * w, 0.14, 0.2))
	return b.build()

## Pedestal com as armas cruzadas: vencendo a guarda, a turma escolhe.
static func arsenal() -> ArrayMesh:
	var b := MB.new()
	var stone := Color("8b86a3")
	var gold := Color("ffcf4d")
	b.cyl(Vector3(0, 0.16, 0), 1.25, 1.40, 0.32, stone.darkened(0.15), Vector3.ZERO, 8)
	b.cyl(Vector3(0, 0.62, 0), 0.62, 0.80, 0.66, stone, Vector3.ZERO, 8)
	b.cyl(Vector3(0, 1.00, 0), 0.92, 0.80, 0.16, stone.lightened(0.12), Vector3.ZERO, 8)
	b.ring(Vector3(0, 1.09, 0), 0.60, 0.74, gold)
	for s: float in [-1.0, 1.0]:   # espadas cruzadas
		b.box(Vector3(0.22 * s, 2.02, 0), Vector3(0.20, 1.50, 0.07), Color(0.86, 0.92, 1.0, 0.7), Vector3(0, 0, 28 * s))
		b.box(Vector3(-0.17 * s, 1.30, 0), Vector3(0.56, 0.11, 0.15), gold, Vector3(0, 0, 28 * s))
		b.ball(Vector3(1.05 * s, 0.52, 0.55), Vector3(0.13, 0.20, 0.13), Color(0.80, 0.52, 1.0, 0.0))
	return b.rock(Vector3(0, 1.88, 0.12), Vector3(0.24, 0.30, 0.16), Color(0.82, 0.55, 1.0, 0.0)).build()

## Enfeite do elemento por cima da arma da classe. Mesma origem de weapon(): a mão.
static func charm(cls: String, el: String, col: Color) -> ArrayMesh:
	var b := MB.new()
	var hot := Color(col, 0.1)
	var spots: Array = {"paladino": [Vector3(0, 0.35, 0), Vector3(0, 0.62, 0), Vector3(0, 0.90, 0)],
		"bardo": [Vector3(0, 0.60, 0.05), Vector3(0, 0.0, 0.22), Vector3(0, -0.60, 0.05)],
		"white": [Vector3(0, 1.08, 0), Vector3(0, 0.62, 0), Vector3(0, 1.38, 0)],
		"black": [Vector3(0, 1.16, 0), Vector3(0, 0.66, 0), Vector3(0, 1.40, 0)],
		"assassina": [Vector3(0, 0.22, 0), Vector3(0, 0.44, 0), Vector3(0, 0.66, 0)]}[cls]
	for k in 3:
		var p: Vector3 = spots[k]
		match el:
			"fogo":
				for s: float in [-1.0, 1.0]:
					b.cyl(p + Vector3(0.11 * s, 0.10, 0), 0.0, 0.10, 0.34, hot, Vector3(0, 0, -24 * s), 6)
				b.cyl(p + Vector3(0, 0.12, 0), 0.0, 0.08, 0.42, Color(1.0, 0.86, 0.35, 0.0), Vector3.ZERO, 6)
			"gelo":
				for s: float in [-1.0, 1.0]:
					b.cyl(p + Vector3(0.13 * s, 0.05, 0), 0.0, 0.075, 0.42, Color(0.72, 0.93, 1.0, 0.35), Vector3(0, 0, -48 * s), 4)
				b.rock(p, Vector3(0.12, 0.15, 0.12), hot)
			"raio":
				for s: float in [-1.0, 1.0]:
					b.box(p + Vector3(0.12 * s, 0.09, 0), Vector3(0.05, 0.24, 0.05), hot, Vector3(0, 0, -32 * s))
					b.box(p + Vector3(0.17 * s, -0.08, 0), Vector3(0.05, 0.22, 0.05), hot, Vector3(0, 0, 32 * s))
			"sangue":
				b.ball(p, Vector3(0.09, 0.09, 0.09), hot)
				for s: float in [-1.0, 1.0]:
					b.cyl(p + Vector3(0.14 * s, 0, 0), 0.0, 0.06, 0.20, Color("7a1230"), Vector3(0, 0, -90 * s), 4)
			"lua":
				if k == 0:
					for n in 7:
						var a := 0.9 + n * 0.62
						b.ball(p + Vector3(cos(a) * 0.36, sin(a) * 0.36, 0), Vector3.ONE * (0.12 - absf(n - 3) * 0.022), hot)
				else:
					b.ball(p, Vector3(0.07, 0.07, 0.07), hot)
			"rosa":
				for n in 4:
					var a := TAU * n / 4.0 + k
					b.ball(p + Vector3(cos(a) * 0.13, sin(a) * 0.05, sin(a) * 0.13), Vector3(0.10, 0.08, 0.10), Color(col.lightened(0.12 * (n % 2)), 0.55))
				b.ball(p + Vector3(0, 0.04, 0), Vector3(0.07, 0.07, 0.07), Color("e8425a"))
	return b.build()
