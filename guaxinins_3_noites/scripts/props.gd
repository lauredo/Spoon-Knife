class_name Props

## Peças dos mapas novos: o casario do Largo, a orla e o ferro-velho. Fachada sempre em +Z.

const W := Color("f4ecdc")
const WIN := Color(1.0, 0.84, 0.48, 0.0)
const DARK := Color("2b2530")

# ── Largo de São Francisco ──────────────────────────────────────────────────

## Sobrado de 5,5 m de frente; a fachada fica em z = 0 e o prédio vai para trás.
static func sobrado(v: int) -> ArrayMesh:
	var wall: Color = [Color("e9c46a"), Color("7fb5c4"), Color("e08a7a"), Color("efe3cf"), Color("9cc08a"), Color("c99bc0")][v]
	var door: Color = [Color("3f6b5a"), Color("7a3b36"), Color("355a80"), Color("a8522f"), Color("6b4630"), Color("44506e")][v]
	var floors := 2 + v % 2
	var h := 3.1 + floors * 2.5
	var b := MB.new()
	b.box(Vector3(0, h * 0.5, -2.5), Vector3(5.5, h, 5.0), wall)
	b.box(Vector3(0, 0.25, -2.45), Vector3(5.55, 0.5, 5.1), Color("8f8a88"))
	b.box(Vector3(0, 3.05, -2.42), Vector3(5.6, 0.22, 5.2), W)
	b.box(Vector3(0, h + 0.1, -2.40), Vector3(5.7, 0.30, 5.3), W)
	b.box(Vector3(0, h + 0.55, 0.02), Vector3(5.5, 0.70, 0.30), W.darkened(0.06))   # platibanda
	for x: float in [-2.6, 0.0, 2.6]:
		b.ball(Vector3(x, h + 1.05, 0.02), Vector3(0.18, 0.24, 0.18), W)
	if v % 3 == 0:   # telhado de barro atrás da platibanda
		b.box(Vector3(0, h + 0.50, -2.7), Vector3(5.3, 0.16, 4.4), Color("b5573d"), Vector3(7, 0, 0))
	for x: float in [-1.75, 0.0, 1.75]:
		if v % 2 == 0 or x == 0.0:   # porta de enrolar
			b.box(Vector3(x, 1.35, 0.02), Vector3(1.42, 2.5, 0.10), W)
			b.box(Vector3(x, 1.28, 0.06), Vector3(1.20, 2.3, 0.10), door)
			for k in 5:
				b.box(Vector3(x, 0.45 + k * 0.44, 0.115), Vector3(1.20, 0.05, 0.03), door.darkened(0.25))
		else:
			b.box(Vector3(x, 1.55, 0.02), Vector3(1.24, 1.7, 0.10), W)
			b.box(Vector3(x, 1.55, 0.06), Vector3(1.0, 1.45, 0.10), WIN)
	if v % 2 == 0:
		b.box(Vector3(0, 2.86, 0.55), Vector3(5.2, 0.10, 1.2), door.lightened(0.18), Vector3(16, 0, 0))   # toldo
	for f in floors:
		var y := 4.35 + f * 2.5
		b.box(Vector3(0, y - 1.02, 0.28), Vector3(5.0, 0.10, 0.62), W)
		for k in 15:
			b.box(Vector3(-2.38 + k * 0.34, y - 0.70, 0.55), Vector3(0.035, 0.60, 0.035), DARK)
		b.box(Vector3(0, y - 0.40, 0.55), Vector3(5.0, 0.06, 0.06), DARK)
		for x: float in [-1.7, 0.0, 1.7]:
			b.box(Vector3(x, y, 0.02), Vector3(1.10, 1.95, 0.10), W)
			b.box(Vector3(x, y, 0.06), Vector3(0.84, 1.72, 0.08), WIN if (k_hash(v, f, x) > 0.35) else door.darkened(0.2))
			b.box(Vector3(x, y, 0.11), Vector3(0.06, 1.72, 0.04), W)
			b.cyl(Vector3(x, y + 0.98, 0.04), 0.48, 0.48, 0.10, W, Vector3(90, 0, 0), 14)
	return b.build()

static func k_hash(a: int, c: int, x: float) -> float:
	return fposmod(sin(a * 12.9 + c * 78.2 + x * 37.7) * 437.5, 1.0)

## Miolo do quarteirão: laje com caixa d'água, antena e varal.
static func roof(size: Vector3) -> ArrayMesh:
	var b := MB.new()
	b.box(Vector3(0, size.y * 0.5, 0), size, Color("b9b2ab"))
	b.box(Vector3(0, size.y + 0.05, 0), Vector3(size.x - 0.5, 0.12, size.z - 0.5), Color("8d8580"))
	var n := int(size.x / 6.0)
	for k in n:
		var x := -size.x * 0.5 + 3.0 + k * 6.0
		b.cyl(Vector3(x, size.y + 0.75, sin(k * 4.0) * size.z * 0.2), 0.75, 0.62, 1.2, Color("3f86c9"), Vector3.ZERO, 14)
		b.cyl(Vector3(x, size.y + 1.40, sin(k * 4.0) * size.z * 0.2), 0.10, 0.80, 0.16, Color("5fa3de"), Vector3.ZERO, 14)
		b.cyl(Vector3(x + 2.2, size.y + 1.1, 0), 0.03, 0.03, 2.2, DARK, Vector3.ZERO, 5)
		b.box(Vector3(x + 2.2, size.y + 1.9, 0), Vector3(0.9, 0.04, 0.04), DARK)
		b.box(Vector3(x + 2.2, size.y + 1.65, 0), Vector3(0.6, 0.04, 0.04), DARK)
	return b.build()

## Igreja de São Francisco de Paula: duas torres, portal de pedra e frontão.
static func church() -> ArrayMesh:
	var wall := Color("f3ead9")
	var st := Color("a99a8c")
	var b := MB.new()
	b.box(Vector3(0, 5.0, -10.0), Vector3(12.0, 10.0, 20.0), wall)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(3.2 * s, 10.6, -10.0), Vector3(7.2, 0.35, 20.2), Color("b5573d"), Vector3(0, 0, -20 * s))
	b.box(Vector3(0, 0.3, 0.6), Vector3(15.4, 0.6, 2.2), st)
	b.box(Vector3(0, 0.12, 1.4), Vector3(13.0, 0.24, 2.4), st.lightened(0.12))
	for y: float in [5.2, 9.7]:
		b.box(Vector3(0, y, 0.08), Vector3(15.6, 0.40, 0.70), st)
	for x: float in [-3.4, 3.4]:
		b.box(Vector3(x, 5.0, 0.10), Vector3(0.55, 9.6, 0.45), st)
	# frontão curvo com o óculo
	b.box(Vector3(0, 10.6, -0.2), Vector3(6.8, 1.6, 0.9), wall)
	b.cyl(Vector3(0, 11.3, -0.2), 2.5, 2.5, 0.9, wall, Vector3(90, 0, 0), 26)
	b.ring(Vector3(0, 11.4, 0.18), 2.25, 2.60, st, Vector3(90, 0, 0))
	b.cyl(Vector3(0, 11.6, 0.26), 0.75, 0.75, 0.14, WIN, Vector3(90, 0, 0), 20)
	b.box(Vector3(0, 14.6, -0.2), Vector3(0.16, 1.7, 0.16), DARK)
	b.box(Vector3(0, 14.9, -0.2), Vector3(0.9, 0.16, 0.16), DARK)
	for x: float in [-1.0, 0.0, 1.0]:   # três portas
		var big := 1.0 if x == 0.0 else 0.8
		b.box(Vector3(x * 2.05, 1.9 * big, 0.22), Vector3(1.75 * big, 3.4 * big, 0.3), st)
		b.box(Vector3(x * 2.05, 1.75 * big, 0.30), Vector3(1.30 * big, 3.0 * big, 0.3), Color("5c3b2a"))
		b.cyl(Vector3(x * 2.05, 3.5 * big, 0.24), 0.85 * big, 0.85 * big, 0.3, st, Vector3(90, 0, 0), 18)
		b.box(Vector3(x * 2.05, 7.3, 0.16), Vector3(1.35, 2.3, 0.2), st)
		b.box(Vector3(x * 2.05, 7.3, 0.22), Vector3(1.0, 1.9, 0.2), WIN)
	for s: float in [-1.0, 1.0]:
		var x := 5.8 * s
		b.box(Vector3(x, 6.0, -1.6), Vector3(3.6, 12.0, 3.6), wall)
		b.box(Vector3(x, 1.7, 0.24), Vector3(1.2, 2.2, 0.12), WIN)
		b.box(Vector3(x, 7.3, 0.24), Vector3(1.2, 2.2, 0.12), WIN)
		b.box(Vector3(x, 12.0, -1.6), Vector3(4.0, 0.40, 4.0), st)
		b.box(Vector3(x, 13.4, -1.6), Vector3(3.0, 2.6, 3.0), wall)
		b.cyl(Vector3(x, 13.4, -0.06), 0.62, 0.62, 0.12, DARK, Vector3(90, 0, 0), 16)
		b.ball(Vector3(x, 13.2, 0.02), Vector3(0.36, 0.42, 0.2), Color("d8a33c"))   # sino
		b.box(Vector3(x, 14.8, -1.6), Vector3(3.4, 0.30, 3.4), st)
		b.ball(Vector3(x, 15.0, -1.6), Vector3(1.45, 1.5, 1.45), Color("7fa6a0"))
		b.cyl(Vector3(x, 16.9, -1.6), 0.0, 0.32, 1.0, Color("7fa6a0"), Vector3.ZERO, 8)
	return b.build()

## O prédio do IFCS (antiga Escola Politécnica): neoclássico, colunas e frontão.
static func ifcs() -> ArrayMesh:
	var wall := Color("ecd9a8")
	var tr := Color("fbf5e8")
	var b := MB.new()
	b.box(Vector3(0, 4.8, -9.5), Vector3(23.0, 9.6, 19.0), wall)
	b.box(Vector3(0, 0.45, -9.4), Vector3(23.4, 0.9, 19.3), Color("a59a90"))
	b.box(Vector3(0, 3.6, -9.3), Vector3(23.3, 0.35, 19.3), tr)
	b.box(Vector3(0, 9.7, -9.3), Vector3(23.7, 0.55, 19.6), tr)
	b.box(Vector3(0, 10.4, -9.4), Vector3(22.6, 0.9, 18.6), wall.darkened(0.05))
	for k in 10:
		var x := -10.35 + k * 2.3
		if absf(x) < 4.2:
			continue
		b.box(Vector3(x, 2.1, 0.02), Vector3(1.35, 2.0, 0.14), tr)
		b.box(Vector3(x, 2.1, 0.07), Vector3(1.05, 1.7, 0.12), WIN)
		b.box(Vector3(x, 6.5, 0.02), Vector3(1.45, 3.4, 0.14), tr)
		b.box(Vector3(x, 6.4, 0.07), Vector3(1.10, 2.9, 0.12), WIN)
		b.box(Vector3(x, 8.4, 0.12), Vector3(1.7, 0.22, 0.40), tr)
	b.box(Vector3(0, 0.5, 1.1), Vector3(9.4, 1.0, 2.6), Color("cfc6ba"))
	for k in 3:
		b.box(Vector3(0, 0.16 + k * 0.26, 3.1 - k * 0.45), Vector3(8.0, 0.30, 0.8), Color("bdb3a6"))
	for k in 6:
		var x := -3.9 + k * 1.56
		b.cyl(Vector3(x, 5.2, 1.75), 0.30, 0.36, 8.2, tr, Vector3.ZERO, 14)
		b.box(Vector3(x, 1.15, 1.75), Vector3(0.9, 0.3, 0.9), tr)
		b.box(Vector3(x, 9.35, 1.75), Vector3(0.9, 0.3, 0.9), tr)
	for x: float in [-2.35, 0.0, 2.35]:
		b.box(Vector3(x, 2.5, 0.05), Vector3(1.5, 3.0, 0.16), Color("5c3b2a"))
		b.box(Vector3(x, 6.7, 0.05), Vector3(1.3, 2.8, 0.16), WIN)
	b.box(Vector3(0, 9.9, 1.0), Vector3(9.6, 0.9, 2.8), tr)
	for s: float in [-1.0, 1.0]:
		b.box(Vector3(2.45 * s, 11.35, 1.0), Vector3(5.4, 0.35, 2.9), tr, Vector3(0, 0, -22 * s))
	b.box(Vector3(0, 10.9, 0.9), Vector3(6.0, 1.2, 2.2), wall)
	b.box(Vector3(0, 11.6, 0.9), Vector3(2.8, 1.0, 2.2), wall)
	b.cyl(Vector3(0, 11.1, 2.05), 0.62, 0.62, 0.14, Color("d8a33c"), Vector3(90, 0, 0), 20)
	return b.build()

## José Bonifácio no pedestal, com quatro figuras em volta. E um pombo, porque é o Rio.
static func statue() -> ArrayMesh:
	var s := Color("b8aea3")
	var z := Color("5d7f70")
	var b := MB.new()
	b.cyl(Vector3(0, 0.15, 0), 2.35, 2.45, 0.30, s.darkened(0.12), Vector3.ZERO, 8)
	b.cyl(Vector3(0, 0.45, 0), 1.85, 1.95, 0.32, s, Vector3.ZERO, 8)
	b.box(Vector3(0, 1.45, 0), Vector3(1.55, 1.8, 1.55), s.lightened(0.08))
	b.box(Vector3(0, 2.42, 0), Vector3(1.85, 0.22, 1.85), s)
	b.box(Vector3(0, 1.5, 0.80), Vector3(0.95, 0.65, 0.06), z)
	for k in 4:
		var a := TAU * k / 4.0 + PI / 4.0
		var c := Vector3(sin(a), 0, cos(a)) * 1.38
		b.ball(c + Vector3(0, 0.95, 0), Vector3(0.30, 0.42, 0.30), z)
		b.ball(c + Vector3(0, 1.48, 0), Vector3(0.17, 0.19, 0.17), z)
		b.ball(c * 1.18 + Vector3(0, 0.72, 0), Vector3(0.30, 0.16, 0.30), z.darkened(0.08))
	for x: float in [-0.17, 0.17]:
		b.cyl(Vector3(x, 2.98, 0), 0.13, 0.13, 0.95, z, Vector3.ZERO, 8)
	b.cyl(Vector3(0, 3.65, 0), 0.30, 0.44, 1.15, z, Vector3.ZERO, 12)
	b.ball(Vector3(0, 4.20, 0), Vector3(0.38, 0.18, 0.26), z)
	b.cyl(Vector3(0.44, 3.95, 0.24), 0.09, 0.10, 0.75, z, Vector3(-58, 0, 0), 8)
	b.cyl(Vector3(-0.44, 3.78, 0), 0.10, 0.10, 0.80, z, Vector3(0, 0, -10), 8)
	b.ball(Vector3(0, 4.62, 0.02), Vector3(0.23, 0.27, 0.24), z)
	b.ball(Vector3(0, 4.96, -0.02), Vector3(0.13, 0.11, 0.17), Color("8d9bb5"))
	b.ball(Vector3(0, 5.07, 0.12), Vector3(0.075, 0.075, 0.075), Color("5b6d8c"))
	return b.build()

static func orelhao() -> ArrayMesh:
	var b := MB.new()
	b.cyl(Vector3(0, 0.8, 0), 0.06, 0.08, 1.6, Color("6d7488"), Vector3.ZERO, 8)
	b.ball(Vector3(0, 1.95, -0.08), Vector3(0.58, 0.62, 0.50), Color("2f7fd0"))
	b.ball(Vector3(0, 1.92, 0.14), Vector3(0.47, 0.50, 0.36), Color("ff9a3d"))
	b.box(Vector3(0, 1.88, 0.40), Vector3(0.30, 0.44, 0.18), Color("3b4152"))
	b.ball(Vector3(0.0, 1.98, 0.50), Vector3(0.09, 0.09, 0.04), WIN)
	return b.build()

static func newsstand() -> ArrayMesh:
	var g := Color("3f7d63")
	var b := MB.new()
	b.box(Vector3(0, 1.25, 0), Vector3(4.0, 2.5, 2.2), g)
	b.box(Vector3(0, 2.62, 0.15), Vector3(4.5, 0.22, 2.9), g.darkened(0.25))
	b.box(Vector3(0, 1.45, 1.10), Vector3(3.4, 1.7, 0.08), WIN)
	for k in 14:
		var c: Color = [Color("e2463a"), Color("ffd257"), Color("5fa8e0"), Color("f2f2f2"), Color("7cc06a")][k % 5]
		b.box(Vector3(-1.45 + (k % 7) * 0.48, 1.02 + floorf(k / 7.0) * 0.75, 1.18), Vector3(0.36, 0.50, 0.05), c)
	b.box(Vector3(0, 0.55, 1.40), Vector3(3.6, 0.14, 0.7), Color("c08a55"))
	return b.build()

static func car(v: int) -> ArrayMesh:
	var c: Color = [Color("ffc53d"), Color("e9edf2"), Color("c4453f"), Color("4f86c0")][v]   # o primeiro é táxi
	var b := MB.new()
	b.box(Vector3(0, 0.62, 0), Vector3(1.85, 0.62, 4.2), c)
	b.ball(Vector3(0, 0.72, 2.0), Vector3(0.90, 0.34, 0.30), c)
	b.ball(Vector3(0, 0.74, -2.0), Vector3(0.90, 0.34, 0.30), c)
	b.box(Vector3(0, 1.18, -0.20), Vector3(1.60, 0.62, 2.15), Color("39435a"))
	b.box(Vector3(0, 1.50, -0.25), Vector3(1.55, 0.12, 1.85), c)
	if v == 0:
		b.box(Vector3(0, 0.66, 0), Vector3(1.88, 0.14, 4.0), Color("2f5fb0"))
		b.box(Vector3(0, 1.64, -0.2), Vector3(0.6, 0.18, 0.24), Color("fff6d8"))
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.3, 1.3]:
			b.cyl(Vector3(0.88 * s, 0.36, z), 0.36, 0.36, 0.24, DARK, Vector3(0, 0, 90), 14)
			b.cyl(Vector3(0.99 * s, 0.36, z), 0.17, 0.17, 0.05, Color("b9c4d0"), Vector3(0, 0, 90), 10)
		b.ball(Vector3(0.62 * s, 0.70, 2.22), Vector3(0.17, 0.14, 0.07), WIN)
		b.ball(Vector3(0.66 * s, 0.72, -2.24), Vector3(0.14, 0.12, 0.05), Color(1.0, 0.25, 0.2, 0.3))
	return b.build()

## Tambor com fogo e caixotes: onde a turma do Largo se junta.
static func drum() -> ArrayMesh:
	var b := MB.new()
	b.cyl(Vector3(0, 0.55, 0), 0.48, 0.46, 1.1, Color("7a4636"), Vector3.ZERO, 16)
	for y: float in [0.25, 0.62, 1.05]:
		b.ring(Vector3(0, y, 0), 0.44, 0.52, Color("5a3128"))
	for k in 5:
		b.ball(Vector3(sin(k * 1.25) * 0.47, 0.45, cos(k * 1.25) * 0.47), Vector3(0.07, 0.10, 0.07), Color(1.0, 0.55, 0.15, 0.1))
	return b.build()

static func crates() -> ArrayMesh:
	var w := Color("b98352")
	var b := MB.new()
	for q: Array in [[Vector3(0, 0.4, 0), 0.8, 8.0, w], [Vector3(0.95, 0.35, 0.15), 0.7, -14.0, w.darkened(0.12)], [Vector3(0.35, 1.12, 0.05), 0.64, 24.0, w.lightened(0.1)]]:
		b.box(q[0], Vector3.ONE * q[1], q[3], Vector3(0, q[2], 0))
		b.box(q[0], Vector3(q[1] * 1.04, q[1] * 0.16, q[1] * 1.04), w.darkened(0.3), Vector3(0, q[2], 0))
	b.box(Vector3(-0.9, 0.25, 0.3), Vector3(0.9, 0.5, 0.6), Color("d3a872"), Vector3(0, 30, 0))
	return b.build()

static func moto() -> ArrayMesh:
	var c := Color("c4453f")
	var b := MB.new()
	for z: float in [-0.75, 0.75]:
		b.ring(Vector3(0, 0.38, z), 0.24, 0.40, DARK, Vector3(0, 0, 90))
		b.cyl(Vector3(0, 0.38, z), 0.10, 0.10, 0.14, Color("b9c4d0"), Vector3(0, 0, 90), 8)
	b.ball(Vector3(0, 0.82, 0.18), Vector3(0.19, 0.20, 0.38), c)
	b.box(Vector3(0, 0.80, -0.42), Vector3(0.28, 0.12, 0.72), DARK)
	b.box(Vector3(0, 0.48, 0), Vector3(0.24, 0.34, 0.55), Color("6d7488"))
	b.cyl(Vector3(0, 0.80, 0.66), 0.04, 0.04, 0.95, Color("b9c4d0"), Vector3(-24, 0, 0), 6)
	b.cyl(Vector3(0, 1.18, 0.50), 0.03, 0.03, 0.72, DARK, Vector3(0, 0, 90), 6)
	b.ball(Vector3(0, 1.02, 0.68), Vector3(0.13, 0.13, 0.08), WIN)
	b.box(Vector3(0, 1.02, -0.72), Vector3(0.46, 0.42, 0.42), Color("ff9a3d"))
	return b.build()

static func barrier() -> ArrayMesh:
	var b := MB.new()
	b.box(Vector3(0, 0.22, 0), Vector3(1.95, 0.44, 0.56), Color("b9b4ae"))
	b.box(Vector3(0, 0.66, 0), Vector3(1.95, 0.50, 0.28), Color("cbc6bf"))
	for k in 4:
		b.box(Vector3(-0.72 + k * 0.48, 0.70, 0.02), Vector3(0.20, 0.30, 0.27), Color("ff8a3d"), Vector3(0, 0, 20))
	return b.build()

static func oiti() -> ArrayMesh:
	var b := MB.new()
	b.cyl(Vector3(0, 0.12, 0), 0.75, 0.75, 0.24, Color("a59a90"), Vector3.ZERO, 12)
	b.cyl(Vector3(0, 1.35, 0), 0.15, 0.24, 2.4, Color("7d5a44"), Vector3.ZERO, 9)
	var g := Color("3f7f4a")
	b.ball(Vector3(0, 3.1, 0), Vector3(1.45, 1.05, 1.45), g)
	b.ball(Vector3(0.7, 2.75, 0.4), Vector3(0.85, 0.65, 0.85), g.darkened(0.12))
	b.ball(Vector3(-0.7, 2.85, -0.3), Vector3(0.9, 0.7, 0.9), g.darkened(0.06))
	b.ball(Vector3(0.05, 3.8, 0), Vector3(0.95, 0.65, 0.95), g.lightened(0.1))
	return b.build()

# ── Praia de Muriqui ────────────────────────────────────────────────────────

static func palm() -> ArrayMesh:
	var b := MB.new()
	var p := Vector3.ZERO
	for k in 7:
		b.cyl(p + Vector3(0, 0.33, 0), 0.13 - k * 0.006, 0.17 - k * 0.006, 0.70, Color("a47a52").darkened((k % 2) * 0.12), Vector3(0, 0, -k * 2.2), 8)
		p += Vector3(0.03 * k, 0.62, 0)
	for k in 8:
		var a := TAU * k / 8.0
		var dir := Vector3(cos(a), 0, sin(a))
		for j in 3:
			b.ball(p + dir * (0.45 + j * 0.62) + Vector3(0, 0.14 - j * j * 0.17, 0), Vector3(0.46, 0.055, 0.21 - j * 0.045), Color("4fa04a").lightened((k % 2) * 0.12), Vector3(0, -rad_to_deg(a), -8 - j * 20))
	for k in 3:
		b.ball(p + Vector3(sin(k * 2.1) * 0.2, -0.14, cos(k * 2.1) * 0.2), Vector3(0.14, 0.16, 0.14), Color("7d5a34"))
	return b.build()

static func umbrella(v: int) -> ArrayMesh:
	var c: Color = [Color("ff6b5a"), Color("3fa7d6"), Color("ffc53d")][v]
	var b := MB.new()
	b.cyl(Vector3(0, 1.1, 0), 0.04, 0.04, 2.2, W, Vector3.ZERO, 6)
	for k in 10:
		var a := TAU * k / 10.0
		b.ball(Vector3(cos(a) * 0.62, 2.12, sin(a) * 0.62), Vector3(0.66, 0.05, 0.26), c if k % 2 == 0 else W, Vector3(0, -rad_to_deg(a), -20))
	b.ball(Vector3(0, 2.34, 0), Vector3(0.12, 0.10, 0.12), c)
	b.box(Vector3(0.95, 0.10, 0.4), Vector3(0.8, 0.05, 1.7), c.lightened(0.3), Vector3(0, 12, 0))
	b.box(Vector3(-0.8, 0.30, 0.3), Vector3(0.62, 0.30, 0.46), Color("5fa8e0"))   # isopor
	b.box(Vector3(-0.8, 0.48, 0.3), Vector3(0.68, 0.08, 0.52), W)
	return b.build()

static func boat(v: int) -> ArrayMesh:
	var c: Color = [Color("4f86c0"), Color("d8514a")][v]
	var b := MB.new()
	b.ball(Vector3(0, 0.52, 0), Vector3(0.88, 0.52, 2.30), c)
	b.box(Vector3(0, 0.86, 0), Vector3(1.62, 0.18, 3.5), W)
	b.box(Vector3(0, 0.93, 0), Vector3(1.28, 0.10, 3.1), Color("8a5a3b"))
	for z: float in [-0.8, 0.6]:
		b.box(Vector3(0, 1.02, z), Vector3(1.5, 0.09, 0.32), Color("c98a50"))
	b.cyl(Vector3(0, 1.7, 0.1), 0.045, 0.06, 1.7, Color("8a5a3b"), Vector3.ZERO, 7)
	b.box(Vector3(0, 2.3, 0.45), Vector3(0.03, 0.4, 0.7), Color("ffc53d"))
	return b.build()

static func kiosk() -> ArrayMesh:
	var b := MB.new()
	b.box(Vector3(0, 0.55, 0), Vector3(4.6, 1.1, 3.2), Color("3fa7a0"))
	b.box(Vector3(0, 1.14, 0), Vector3(4.9, 0.12, 3.5), Color("c98a50"))
	b.box(Vector3(0, 1.75, -0.3), Vector3(3.8, 1.3, 2.2), Color("fff1da"))
	b.box(Vector3(0, 1.75, 0.83), Vector3(3.0, 0.9, 0.06), WIN)
	for x: float in [-2.2, 2.2]:
		for z: float in [-1.5, 1.5]:
			b.cyl(Vector3(x, 1.9, z), 0.07, 0.07, 1.7, Color("8a5a3b"), Vector3.ZERO, 7)
	for k in 3:   # sapê
		b.cyl(Vector3(0, 2.9 + k * 0.46, 0), 1.9 - k * 0.75, 3.1 - k * 0.8, 0.62, Color("d9b26a").darkened(k * 0.05), Vector3.ZERO, 12)
	for k in 3:
		b.ball(Vector3(-0.9 + k * 0.4, 1.32, 1.45), Vector3(0.17, 0.18, 0.17), Color("5fae52"))
	return b.build()

## Chuveirão da praia, no lugar da fonte.
static func shower() -> ArrayMesh:
	var s := Color("e6ddd0")
	var b := MB.new()
	b.cyl(Vector3(0, 0.18, 0), 2.15, 2.25, 0.36, s, Vector3.ZERO, 26)
	b.cyl(Vector3(0, 0.38, 0), 1.85, 1.85, 0.05, Color(0.42, 0.80, 0.95, 0.75), Vector3.ZERO, 26)
	b.cyl(Vector3(0, 1.8, 0), 0.16, 0.22, 3.0, Color("3fa7d6"), Vector3.ZERO, 12)
	for k in 4:
		var a := TAU * k / 4.0
		var c := Vector3(cos(a), 0, sin(a))
		b.cyl(c * 0.45 + Vector3(0, 3.15, 0), 0.05, 0.05, 0.95, Color("b9c4d0"), Vector3(0, -rad_to_deg(a), 90), 6)
		b.cyl(c * 0.92 + Vector3(0, 3.02, 0), 0.10, 0.22, 0.16, Color("b9c4d0"), Vector3.ZERO, 10)
		b.cyl(c * 0.92 + Vector3(0, 1.68, 0), 0.05, 0.17, 2.5, Color(0.60, 0.88, 1.0, 0.55), Vector3.ZERO, 8)
	b.ball(Vector3(0, 3.6, 0), Vector3(0.40, 0.40, 0.40), Color("ffc53d"))
	return b.build()

# ── Ferro-velho ─────────────────────────────────────────────────────────────

static func container(v: int) -> ArrayMesh:
	var c: Color = [Color("c4553f"), Color("3f7fa8"), Color("d9a13c"), Color("5c8f63")][v]
	var b := MB.new()
	b.box(Vector3(0, 1.35, 0), Vector3(6.2, 2.7, 2.5), c)
	for k in 13:
		for z: float in [-1.27, 1.27]:
			b.box(Vector3(-2.85 + k * 0.475, 1.35, z), Vector3(0.20, 2.4, 0.08), c.darkened(0.14))
	for y: float in [0.08, 2.66]:
		for z: float in [-1.27, 1.27]:
			b.box(Vector3(0, y, z), Vector3(6.3, 0.18, 0.12), c.darkened(0.32))
	b.box(Vector3(1.6, 1.7, 1.33), Vector3(1.8, 0.7, 0.03), W)
	b.box(Vector3(-1.4, 0.6, 1.33), Vector3(1.1, 0.8, 0.03), Color("8a4a30"))
	return b.build()

static func wreck(n: int) -> ArrayMesh:
	var b := MB.new()
	for k in n:
		var c: Color = [Color("8f5a40"), Color("5f7f8f"), Color("a8804a"), Color("7a6f7f")][(k + n) % 4]
		var y := k * 1.18
		var r := Vector3(k * 2.0 - 1.5, (k * 47) % 14 - 7.0, (k % 2) * 3.0 - 1.5)
		b.box(Vector3(0, y + 0.45, 0), Vector3(4.1, 0.58, 1.85), c, r)
		b.box(Vector3(-0.15, y + 0.92, 0), Vector3(2.0, 0.46, 1.6), c.darkened(0.25), r)
		b.box(Vector3(-0.15, y + 0.92, 0), Vector3(1.7, 0.34, 1.66), DARK, r)
		b.ball(Vector3(1.95, y + 0.50, 0.55), Vector3(0.10, 0.15, 0.17), Color("e8e2cf"))
		if k == 0:
			for x: float in [-1.25, 1.25]:
				b.cyl(Vector3(x, 0.24, 0.92), 0.27, 0.27, 0.14, DARK, Vector3(90, 0, 0), 10)
	return b.build()

static func tires() -> ArrayMesh:
	var b := MB.new()
	for k in 4:
		b.ring(Vector3(sin(k * 2.0) * 0.06, 0.16 + k * 0.29, 0), 0.26, 0.58, Color("35313d").lightened(k * 0.03))
	b.ring(Vector3(0.95, 0.16, 0.25), 0.26, 0.58, Color("35313d"))
	b.ring(Vector3(0.62, 0.50, -0.45), 0.24, 0.54, Color("3d3946"), Vector3(62, 20, 0))
	return b.build()

static func sheet() -> ArrayMesh:
	var b := MB.new()
	for k in 7:
		var c := Color("8c8f98") if k % 3 != 1 else Color("a56a4a")
		b.box(Vector3(-0.84 + k * 0.28, 1.15 + (k % 2) * 0.08, 0), Vector3(0.27, 2.3, 0.08 + (k % 2) * 0.06), c)
	b.box(Vector3(0, 0.55, -0.08), Vector3(1.95, 0.12, 0.08), Color("6b4630"))
	b.box(Vector3(0, 1.75, -0.08), Vector3(1.95, 0.12, 0.08), Color("6b4630"))
	return b.build()

## Guindaste do ímã, com uma geladeira cheia na base: o porto seguro do ferro-velho.
static func crane() -> ArrayMesh:
	var y := Color("f0b43c")
	var b := MB.new()
	b.cyl(Vector3(0, 0.25, 0), 2.1, 2.3, 0.5, Color("6d7488"), Vector3.ZERO, 12)
	for x: float in [-0.45, 0.45]:
		for z: float in [-0.45, 0.45]:
			b.box(Vector3(x, 3.6, z), Vector3(0.14, 6.4, 0.14), y)
	for k in 6:
		b.box(Vector3(0, 1.0 + k * 1.0, 0.45), Vector3(1.25, 0.09, 0.09), y.darkened(0.12), Vector3(0, 0, 38 if k % 2 == 0 else -38))
		b.box(Vector3(0, 1.0 + k * 1.0, -0.45), Vector3(1.25, 0.09, 0.09), y.darkened(0.12), Vector3(0, 0, -38 if k % 2 == 0 else 38))
	b.box(Vector3(0, 6.9, 0), Vector3(1.4, 1.0, 1.4), y)
	b.box(Vector3(-2.2, 7.3, 0), Vector3(5.4, 0.35, 0.35), y)
	b.box(Vector3(1.4, 7.1, 0), Vector3(1.2, 0.9, 1.0), Color("6d7488"))
	b.cyl(Vector3(-4.6, 6.3, 0), 0.03, 0.03, 1.9, DARK, Vector3.ZERO, 5)
	b.cyl(Vector3(-4.6, 5.2, 0), 0.75, 0.75, 0.35, Color("c4453f"), Vector3.ZERO, 18)
	b.box(Vector3(0, 1.45, 1.35), Vector3(1.1, 1.9, 0.7), Color("eef2f5"))
	b.box(Vector3(0, 1.45, 1.73), Vector3(0.88, 1.65, 0.06), Color(0.72, 0.92, 1.0, 0.2))
	b.box(Vector3(-0.85, 1.45, 1.95), Vector3(0.12, 1.85, 0.95), Color("d9dfe5"), Vector3(0, -28, 0))
	for k in 6:
		b.ball(Vector3(-0.26 + (k % 3) * 0.26, 1.05 + floorf(k / 3.0) * 0.55, 1.80), Vector3(0.10, 0.12, 0.08), [Color("d8432f"), Color("ffc53d"), Color("6fb544")][k % 3])
	return b.build()

# ── Comum a todos ───────────────────────────────────────────────────────────

## Gongo de tampa de panela: chama o chefe antes da hora.
## Entrada do mapa: um buraco na cerca, com placa de guaxinim.
static func gate() -> ArrayMesh:
	var b := MB.new()
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(1.7 * s, 1.25, 0), 0.13, 0.17, 2.5, Color("7a5236"), Vector3(0, 0, -3 * s), 8)
		b.ball(Vector3(1.66 * s, 2.55, 0), Vector3(0.17, 0.17, 0.17), Color("ffcf4d"))
	b.box(Vector3(0, 2.25, 0), Vector3(3.3, 0.62, 0.12), Color("a8743f"))
	b.box(Vector3(0, 2.25, 0.07), Vector3(3.05, 0.42, 0.06), Color("f2dcae"))
	for s: float in [-1.0, 1.0]:   # as marcas dos olhos
		b.ball(Vector3(0.26 * s, 2.26, 0.11), Vector3(0.20, 0.13, 0.03), Color("3a3142"), Vector3(0, 0, -18 * s))
		b.ball(Vector3(0.24 * s, 2.27, 0.14), Vector3(0.06, 0.06, 0.03), Color("fff6e4"))
	return b.build()

## Toca de mini chefe: ossos, pedras e estandartes em volta de um chão pisado.
static func lair() -> ArrayMesh:
	var b := MB.new()
	for k in 11:
		var a := TAU * k / 11.0 + 0.2
		b.rock(Vector3(sin(a) * 6.0, 0.22, cos(a) * 6.0), Vector3(0.62, 0.42 + 0.16 * (k % 3), 0.55), Color("6b6478").lightened(0.06 * (k % 3)), Vector3(k * 37, k * 53, 0))
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(3.6 * s, 1.7, -4.0), 0.09, 0.12, 3.4, Color("6b4630"), Vector3(0, 0, -4 * s), 7)
		b.box(Vector3(3.55 * s, 2.55, -3.9), Vector3(0.95, 1.35, 0.05), Color("e8622e"), Vector3(0, 0, -4 * s))
		b.ball(Vector3(3.5 * s, 2.72, -3.86), Vector3(0.24, 0.22, 0.03), Color("fff3dc"))
		for q: float in [-1.0, 1.0]:
			b.ball(Vector3(3.5 * s + 0.09 * q, 2.72, -3.83), Vector3(0.055, 0.065, 0.03), Color("2b2530"))
	for k in 5:
		var a := k * 1.3 + 0.5
		var p := Vector3(sin(a) * 4.3, 0.12, cos(a) * 4.0)
		b.cyl(p, 0.055, 0.055, 0.75, Color("f2ead8"), Vector3(90, k * 57, 0), 6)
	return b.build()

static func gong() -> ArrayMesh:
	var w := Color("8a5a3b")
	var g := Color("d9a13c")
	var b := MB.new()
	b.cyl(Vector3(0, 0.12, 0), 1.5, 1.7, 0.24, Color("6d6470"), Vector3.ZERO, 10)
	for s: float in [-1.0, 1.0]:
		b.cyl(Vector3(1.25 * s, 1.55, 0), 0.12, 0.16, 2.9, w, Vector3(0, 0, 3 * s), 8)
		b.ball(Vector3(1.18 * s, 3.1, 0), Vector3(0.20, 0.20, 0.20), Color("e2463a"))
	b.cyl(Vector3(0, 2.85, 0), 0.10, 0.10, 2.9, w, Vector3(0, 0, 90), 8)
	b.cyl(Vector3(0, 1.72, 0), 0.92, 0.92, 0.12, g, Vector3(90, 0, 0), 26)
	b.ring(Vector3(0, 1.72, 0.03), 0.80, 0.98, g.darkened(0.25), Vector3(90, 0, 0))
	b.ball(Vector3(0, 1.72, 0.08), Vector3(0.30, 0.30, 0.12), g.lightened(0.2))
	b.ball(Vector3(-0.32, 1.95, 0.09), Vector3(0.10, 0.12, 0.05), Color(1.0, 0.25, 0.15, 0.0))
	b.ball(Vector3(0.32, 1.95, 0.09), Vector3(0.10, 0.12, 0.05), Color(1.0, 0.25, 0.15, 0.0))
	return b.build()

static func bullet() -> ArrayMesh:
	return MB.new().ball(Vector3.ZERO, Vector3(0.13, 0.13, 0.34), Color(1.0, 0.86, 0.35, 0.0)) \
		.ball(Vector3(0, 0, -0.42), Vector3(0.07, 0.07, 0.42), Color(1.0, 0.45, 0.2, 0.2)).build()

## Facão da Navalha: gira deitado, vai e volta.
static func blade() -> ArrayMesh:
	var s := Color(0.90, 0.95, 1.0, 0.6)
	return MB.new().box(Vector3(0, 0, 0.34), Vector3(0.20, 0.06, 0.80), s) \
		.cyl(Vector3(0, 0, 0.84), 0.0, 0.13, 0.28, s, Vector3(90, 45, 0), 4) \
		.box(Vector3(0, 0, -0.10), Vector3(0.36, 0.09, 0.10), Color("ffcf4d")) \
		.box(Vector3(0, 0, -0.34), Vector3(0.12, 0.10, 0.40), Color("a3283c")).build()

## Em pé, rolando para +Z.
static func tire() -> ArrayMesh:
	var b := MB.new().ring(Vector3.ZERO, 0.40, 0.86, Color("35313d"), Vector3(0, 0, 90))
	b.cyl(Vector3.ZERO, 0.42, 0.42, 0.16, Color("b9bcc8"), Vector3(0, 0, 90), 12)
	for k in 8:
		var a := TAU * k / 8.0
		b.box(Vector3(0, sin(a) * 0.84, cos(a) * 0.84), Vector3(0.40, 0.13, 0.13), Color("4a4553"), Vector3(-rad_to_deg(a), 0, 0))
	return b.build()

static func feather() -> ArrayMesh:
	return MB.new().ball(Vector3(0, 0, 0.05), Vector3(0.13, 0.04, 0.50), Color(0.72, 0.78, 1.0, 0.55)) \
		.ball(Vector3(0, 0, 0.42), Vector3(0.08, 0.05, 0.18), Color(1.0, 0.42, 0.36, 0.2)) \
		.cyl(Vector3(0, 0, -0.50), 0.02, 0.03, 0.34, Color("f4ecdc"), Vector3(90, 0, 0), 5).build()

static func bubble() -> ArrayMesh:
	return MB.new().ball(Vector3.ZERO, Vector3(0.62, 0.62, 0.62), Color(0.45, 0.80, 0.98, 0.65)) \
		.ball(Vector3(-0.20, 0.36, 0.30), Vector3(0.18, 0.13, 0.12), Color(1, 1, 1, 0.2)) \
		.ball(Vector3(0.28, 0.44, 0.02), Vector3(0.08, 0.07, 0.07), Color(1, 1, 1, 0.2)).build()

static func scrap() -> ArrayMesh:
	var b := MB.new()
	b.box(Vector3(0, 0.30, 0), Vector3(1.10, 0.50, 0.70), Color("8f5a40"), Vector3(8, 20, 6))
	b.box(Vector3(0.32, 0.62, 0.10), Vector3(0.62, 0.34, 0.50), Color("7f8a98"), Vector3(-12, 50, 16))
	b.cyl(Vector3(-0.42, 0.52, 0.18), 0.12, 0.12, 0.90, Color("d98a4a"), Vector3(30, 0, 52), 8)
	return b.ring(Vector3(0.10, 0.22, -0.46), 0.18, 0.40, Color("35313d"), Vector3(66, 0, 0)).build()
