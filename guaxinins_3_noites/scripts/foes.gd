class_name Foes

## Os inimigos. Cada pata, asa, braço e cauda é uma parte com junta própria (MB.part); quem mexe é
## o shader, então cem bichos correndo custam o mesmo que cem bichos parados. Tudo olha para +Z.

const WHITE := Color("f6f1e6")
const DARK := Color("2b2530")

static func make(kind: int) -> ArrayMesh:
	if Data.is_champ(kind):
		return champ(kind)
	match kind:
		Data.RAT: return rat(false)
		Data.PIGEON: return bird(false, false)
		Data.GULL: return bird(true, false)
		Data.DOG: return dog(false)
		Data.CRAB: return crab(false)
		Data.KNIFE: return thug(0)
		Data.GUN: return thug(1)
		Data.BAT: return thug(2)
		Data.B_RAT: return rat(true)
		Data.B_BIRD: return bird(false, true)
		Data.B_DOG: return dog(true)
		Data.B_CRAB: return crab(true)
		Data.B_KNIFE: return thug(3)
		Data.B_GUN: return thug(4)
		Data.SHADE: return thug(3)
		Data.HOLE: return hole()
		Data.B_JUNK: return junk()
		Data.B_SEWER: return sewer()
		Data.TENT: return tentacle()
	return thug(5)

static func _eyes(b: MB, p: Vector3, gap: float, r: float, col := WHITE, glow := false) -> void:
	for s: float in [-1.0, 1.0]:
		var c := col
		if glow:
			c.a = 0.0
		b.ball(p + Vector3(gap * s, 0, 0), Vector3(r, r * 1.15, r * 0.6), c)
		if not glow:
			b.ball(p + Vector3(gap * s * 0.92, 0, r * 0.45), Vector3(r * 0.55, r * 0.7, r * 0.35), DARK)

static func _crown(b: MB, p: Vector3, r: float) -> void:
	var g := Color("ffcf4d")
	b.cyl(p, r, r * 0.92, r * 0.5, g, Vector3.ZERO, 14)
	for k in 6:
		var a := TAU * k / 6.0
		b.cyl(p + Vector3(sin(a) * r * 0.86, r * 0.5, cos(a) * r * 0.86), 0.0, r * 0.24, r * 0.62, g, Vector3.ZERO, 5)
	b.ball(p + Vector3(0, 0, r * 0.95), Vector3(r * 0.16, r * 0.16, r * 0.1), Color("e2341d"))

static func rat(king: bool) -> ArrayMesh:
	var f := Color("6d5f78") if king else Color("8d7f92")
	var pink := Color("f0a3ad")
	var b := MB.new()
	b.ball(Vector3(0, 0.37, -0.14), Vector3(0.31, 0.28, 0.44), f)
	b.ball(Vector3(0, 0.36, 0.16), Vector3(0.25, 0.23, 0.30), f.lightened(0.04))
	b.ball(Vector3(0, 0.25, -0.02), Vector3(0.22, 0.14, 0.40), f.lightened(0.22))
	# Trote: as patas andam em diagonal
	for s: float in [-1.0, 1.0]:
		for z: float in [0.24, -0.34]:
			b.part(1, 0.85, 0.0 if (s > 0) == (z > 0) else PI, Vector2(0.28, z))
			b.cyl(Vector3(0.19 * s, 0.17, z), 0.085, 0.055, 0.26, f.darkened(0.08), Vector3.ZERO, 8)
			b.ball(Vector3(0.19 * s, 0.045, z + 0.06), Vector3(0.075, 0.045, 0.12), pink)
	b.part(4, 0.0, 0.0, Vector2(0.38, 0.30))
	b.ball(Vector3(0, 0.44, 0.44), Vector3(0.21, 0.19, 0.27), f.lightened(0.08))
	b.ball(Vector3(0, 0.39, 0.64), Vector3(0.12, 0.10, 0.14), f.lightened(0.18))
	b.ball(Vector3(0, 0.40, 0.77), Vector3(0.055, 0.05, 0.045), Color("f08a9b"))
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(0.17 * s, 0.64, 0.34), Vector3(0.14, 0.15, 0.04), f, Vector3(0, 0, -14 * s))
		b.ball(Vector3(0.17 * s, 0.64, 0.375), Vector3(0.095, 0.105, 0.03), pink, Vector3(0, 0, -14 * s))
		for k in 2:
			b.cyl(Vector3(0.17 * s, 0.39 - k * 0.04, 0.66), 0.006, 0.006, 0.24, WHITE, Vector3(0, 0, 78 * s + k * 14), 3)
	_eyes(b, Vector3(0, 0.51, 0.60), 0.105, 0.05, Color("ff4b3e"), true)
	if king:
		_crown(b, Vector3(0, 0.70, 0.40), 0.17)
		b.part(0)
		b.ball(Vector3(0, 0.50, -0.20), Vector3(0.37, 0.20, 0.46), Color("a3283c"))
		b.ring(Vector3(0, 0.44, 0.20), 0.22, 0.32, WHITE, Vector3(72, 0, 0))
	b.part(2, 0.0, 0.0, Vector2(0.3, -0.48))
	for k in 9:
		b.ball(Vector3(0, 0.30 - k * 0.022 + k * k * 0.003, -0.54 - k * 0.105), Vector3(0.05 - k * 0.0035, 0.05 - k * 0.0035, 0.075), Color("e58f9c"))
	return b.build()

static func bird(gull: bool, boss: bool) -> ArrayMesh:
	var f := Color("f2f2ee") if gull else (Color("5a5f86") if boss else Color("7f93ad"))
	var head := Color("ffffff") if gull else (Color("474a72") if boss else Color("5b6d8c"))
	var tip := Color("3c4253")
	var b := MB.new()
	b.ball(Vector3(0, 0.44, 0), Vector3(0.27, 0.28, 0.42), f, Vector3(-14, 0, 0))
	b.ball(Vector3(0, 0.55, 0.24), Vector3(0.20, 0.22, 0.18), f if gull else Color("56a08c"))
	b.box(Vector3(0, 0.40, -0.52), Vector3(0.26, 0.04, 0.36), tip, Vector3(-12, 0, 0))
	for s: float in [-1.0, 1.0]:
		b.part(1, 0.5, 0.0 if s > 0 else PI, Vector2(0.24, 0.02))
		b.cyl(Vector3(0.10 * s, 0.13, 0.02), 0.025, 0.025, 0.24, Color("ef7f5a"), Vector3.ZERO, 6)
		b.ball(Vector3(0.10 * s, 0.02, 0.07), Vector3(0.06, 0.02, 0.10), Color("ef7f5a"))
		# Asa em três penas: a ponta atrasa e a batida fica macia
		b.part(3, 0.0, 0.0, Vector2(0.20 * s, 0.56))
		b.ball(Vector3(0.40 * s, 0.56, 0.0), Vector3(0.24, 0.045, 0.22), f.darkened(0.08))
		b.ball(Vector3(0.66 * s, 0.56, -0.05), Vector3(0.22, 0.038, 0.17), f.darkened(0.16))
		b.ball(Vector3(0.90 * s, 0.56, -0.12), Vector3(0.17, 0.03, 0.12), tip)
	b.part(4, 0.0 if boss else 0.9, 0.0, Vector2(0.58, 0.20))
	b.ball(Vector3(0, 0.80, 0.32), Vector3(0.18, 0.18, 0.19), head)
	b.cyl(Vector3(0, 0.77, 0.56), 0.0, 0.065, 0.22, Color("ffb13d"), Vector3(94, 0, 0), 8)
	_eyes(b, Vector3(0, 0.84, 0.43), 0.115, 0.062, Color("ff5a3c") if boss else Color("ffcf3f"), boss)
	if boss:
		_crown(b, Vector3(0, 1.00, 0.30), 0.15)
	return b.build()

static func dog(boss: bool) -> ArrayMesh:
	var f := Color("4a3a4e") if boss else Color("b98352")
	var f2 := Color("6d5268") if boss else Color("e8c79a")
	var b := MB.new()
	b.ball(Vector3(0, 0.82, 0.24), Vector3(0.34, 0.37, 0.42), f)
	b.ball(Vector3(0, 0.80, -0.22), Vector3(0.28, 0.29, 0.46), f)
	b.ball(Vector3(0, 0.72, 0.36), Vector3(0.27, 0.30, 0.28), f2)
	# Galope: as da frente quase juntas, as de trás do outro lado do ciclo
	for s: float in [-1.0, 1.0]:
		for front: bool in [true, false]:
			var z := 0.42 if front else -0.48
			b.part(1, 0.80, (0.0 if front else PI) + (0.55 if s > 0 else 0.0), Vector2(0.66, z))
			b.ball(Vector3(0.20 * s, 0.60, z), Vector3(0.13, 0.20, 0.16), f)
			b.cyl(Vector3(0.20 * s, 0.32, z), 0.095, 0.07, 0.56, f, Vector3.ZERO, 9)
			b.ball(Vector3(0.20 * s, 0.055, z + 0.06), Vector3(0.10, 0.06, 0.15), f2)
	b.part(4, 0.0, 0.4, Vector2(0.92, 0.42))
	b.ball(Vector3(0, 1.00, 0.50), Vector3(0.22, 0.26, 0.24), f)
	b.ball(Vector3(0, 1.16, 0.66), Vector3(0.29, 0.27, 0.28), f)
	b.ball(Vector3(0, 1.07, 0.92), Vector3(0.16, 0.14, 0.24), f2)
	b.ball(Vector3(0, 1.13, 1.13), Vector3(0.075, 0.06, 0.05), DARK)
	for s: float in [-1.0, 1.0]:
		if boss:
			b.cyl(Vector3(0.19 * s, 1.46, 0.58), 0.0, 0.12, 0.36, f, Vector3(-8, 0, -12 * s), 8)
			b.cyl(Vector3(0.08 * s, 0.93, 1.06), 0.04, 0.0, 0.15, WHITE, Vector3.ZERO, 6)
		else:
			b.ball(Vector3(0.28 * s, 1.17, 0.58), Vector3(0.08, 0.22, 0.13), f.darkened(0.3), Vector3(14, 0, 20 * s))
	_eyes(b, Vector3(0, 1.24, 0.88), 0.12, 0.062, Color("ff3d2e") if boss else Color("ffb02e"), true)
	b.part(0)
	b.ring(Vector3(0, 0.96, 0.44), 0.22, 0.31, Color("d8432f"), Vector3(58, 0, 0))
	if boss:
		for k in 5:
			b.cyl(Vector3(0, 1.20 - k * 0.035, 0.24 - k * 0.19), 0.0, 0.10, 0.34, f2, Vector3(-28, 0, 0), 6)
	b.part(2, 0.0, 0.0, Vector2(0.9, -0.62))
	for k in 5:
		b.ball(Vector3(0, 0.96 + k * 0.045, -0.66 - k * 0.12), Vector3(0.085 - k * 0.009, 0.085 - k * 0.009, 0.11), f if k < 4 else f2)
	return b.build()

static func crab(king: bool) -> ArrayMesh:
	var f := Color("b02f3f") if king else Color("e8603c")
	var b := MB.new()
	b.ball(Vector3(0, 0.36, 0), Vector3(0.50, 0.24, 0.36), f)
	b.ball(Vector3(0, 0.27, 0.03), Vector3(0.44, 0.15, 0.33), Color("f7d7a8"))
	for s: float in [-1.0, 1.0]:
		for k in 3:
			var z := -0.22 + k * 0.20
			b.part(7, 0.30, k * 2.1 + (0.0 if s > 0 else PI), Vector2(0.34, 0))
			b.cyl(Vector3(0.56 * s, 0.30, z), 0.05, 0.05, 0.34, f.darkened(0.1), Vector3(0, 0, 66 * s), 7)
			b.cyl(Vector3(0.76 * s, 0.17, z), 0.05, 0.02, 0.36, f.darkened(0.2), Vector3(0, 0, 14 * s), 7)
		b.part(5, 0.15, 0.0 if s > 0 else PI, Vector2(0.36, 0.22))
		b.cyl(Vector3(0.42 * s, 0.30, 0.34), 0.07, 0.07, 0.32, f, Vector3(70, 30 * s, 0), 8)
		b.ball(Vector3(0.46 * s, 0.30, 0.58), Vector3(0.17, 0.13, 0.21), f.lightened(0.08))
		b.cyl(Vector3(0.52 * s, 0.34, 0.82), 0.0, 0.075, 0.26, f.lightened(0.16), Vector3(90, -16 * s, 0), 7)
		b.cyl(Vector3(0.39 * s, 0.30, 0.80), 0.0, 0.06, 0.22, f.lightened(0.16), Vector3(90, 14 * s, 0), 7)
		b.part(0)
		b.cyl(Vector3(0.15 * s, 0.62, 0.22), 0.035, 0.035, 0.26, f, Vector3.ZERO, 6)
	_eyes(b, Vector3(0, 0.78, 0.24), 0.15, 0.085)
	if king:
		_crown(b, Vector3(0, 0.66, -0.06), 0.19)
	return b.build()

## Os sujeitos do Largo: rosto coberto e roupa larga, de propósito sem rosto de ninguém.
## 0 faca, 1 arma, 2 taco, 3 chefe das navalhas, 4 chefe das pistolas, 5 o Dono do Largo
static func thug(v: int) -> ArrayMesh:
	var top: Color = [Color("3a3f52"), Color("7a4a3a"), Color("4d6a55"), Color("5c1f36"), Color("d8cdb8"), Color("2b2438")][v]
	var pants: Color = [Color("55607a"), Color("3d4257"), Color("6b5a4a"), Color("241f30"), Color("8c7f6a"), Color("191521")][v]
	var trim: Color = [Color("e2463a"), Color("f0b43c"), Color("f2f2f2"), Color("ffcf4d"), Color("a3283c"), Color("ffcf4d")][v]
	var mask: Color = [Color("5f6b94"), Color("7d7596"), Color("6f9078"), Color("8f3a5c"), Color("b3a58c"), Color("6a5a86")][v]   # touca ninja
	var glove := Color("8b8798")
	var wide := 1.0 if v < 2 else 1.22
	var b := MB.new()
	b.cyl(Vector3(0, 1.36, 0), 0.34 * wide, 0.29 * wide, 0.80, top, Vector3.ZERO, 14)
	b.ball(Vector3(0, 1.72, 0), Vector3(0.36 * wide, 0.18, 0.27), top)
	b.ball(Vector3(0, 0.98, 0), Vector3(0.30 * wide, 0.16, 0.25), pants)
	b.box(Vector3(0, 1.10, 0.0), Vector3(0.58 * wide, 0.07, 0.50), DARK)
	for s: float in [-1.0, 1.0]:
		b.part(1, 0.66, 0.0 if s > 0 else PI, Vector2(0.98, 0))
		b.cyl(Vector3(0.16 * s * wide, 0.54, 0), 0.155, 0.115, 0.88, pants, Vector3.ZERO, 10)
		b.ball(Vector3(0.16 * s * wide, 0.09, 0.07), Vector3(0.13, 0.09, 0.22), WHITE if v < 3 else DARK)
	for s: float in [-1.0, 1.0]:
		var armed := s > 0 or v == 3 or v == 4
		b.part(5 if armed else 6, 0.55, PI if s > 0 else 0.0, Vector2(1.70, 0))
		var x := 0.44 * s * wide
		b.cyl(Vector3(x, 1.42, 0), 0.125, 0.10, 0.62, top.darkened(0.08), Vector3(0, 0, 5 * s), 9)
		b.ball(Vector3(x * 1.05, 1.07, 0.01), Vector3(0.10, 0.10, 0.10), glove)
		if not armed:
			continue
		match v:   # a arma aponta para baixo com o braço solto, e para a frente com ele erguido
			0, 3:
				b.cyl(Vector3(x * 1.05, 1.00, 0.02), 0.04, 0.04, 0.16, Color("6b4630"), Vector3.ZERO, 6)
				b.box(Vector3(x * 1.05, 0.72, 0.02), Vector3(0.03, 0.44 if v == 0 else 0.60, 0.10), Color("eef4ff"))
			1, 4:
				b.box(Vector3(x * 1.05, 0.86, 0.09), Vector3(0.08, 0.38, 0.11), Color("3b4152") if v == 1 else Color("ffcf4d"))
				b.box(Vector3(x * 1.05, 1.02, -0.02), Vector3(0.07, 0.10, 0.20), Color("6b4630"))
			2:
				b.cyl(Vector3(x * 1.05, 0.64, 0.02), 0.05, 0.10, 0.86, Color("c08a55"), Vector3.ZERO, 9)
			5:
				b.cyl(Vector3(x * 1.05, 0.62, 0.05), 0.055, 0.055, 0.98, Color("3b4152"), Vector3.ZERO, 8)
				b.cyl(Vector3(x * 1.05, 0.62, 0.15), 0.055, 0.055, 0.98, Color("3b4152"), Vector3.ZERO, 8)
				b.box(Vector3(x * 1.05, 1.04, 0.05), Vector3(0.11, 0.34, 0.16), Color("7a4b30"))
	b.part(4, 0.0, 0.0, Vector2(1.80, 0))
	b.ball(Vector3(0, 2.12, 0.02), Vector3(0.31, 0.33, 0.30), mask)
	b.ball(Vector3(0, 2.19, 0.13), Vector3(0.25, 0.105, 0.205), mask.darkened(0.55))   # fenda dos olhos
	_eyes(b, Vector3(0, 2.195, 0.315), 0.10, 0.05, Color("ffe27a") if v < 3 else Color("ff5a3c"), true)
	b.ring(Vector3(0, 1.84, 0.02), 0.16, 0.31, trim, Vector3(6, 0, 0))   # lenço no pescoço
	match v:
		0:
			b.ball(Vector3(0, 2.19, -0.08), Vector3(0.36, 0.37, 0.30), top)
			b.ball(Vector3(0, 1.88, -0.16), Vector3(0.28, 0.15, 0.20), top.darkened(0.15))
		1:
			b.ball(Vector3(0, 2.32, -0.02), Vector3(0.32, 0.19, 0.31), trim)
			b.box(Vector3(0, 2.30, 0.34), Vector3(0.36, 0.05, 0.28), trim.darkened(0.2), Vector3(8, 0, 0))
		2:
			b.ball(Vector3(0, 2.24, -0.03), Vector3(0.37, 0.35, 0.36), Color("d8432f"))
			b.box(Vector3(0, 2.38, 0.06), Vector3(0.10, 0.36, 0.70), WHITE)
		3:
			b.ball(Vector3(0, 2.36, -0.02), Vector3(0.33, 0.18, 0.32), trim)
			b.ball(Vector3(-0.20, 2.30, -0.32), Vector3(0.08, 0.08, 0.22), trim)
		4:
			b.cyl(Vector3(0, 2.36, 0), 0.54, 0.54, 0.05, Color("f2e8d2"), Vector3(-4, 0, 0), 20)
			b.cyl(Vector3(0, 2.50, 0), 0.26, 0.31, 0.28, Color("f2e8d2"), Vector3(-4, 0, 0), 16)
			b.cyl(Vector3(0, 2.42, 0), 0.32, 0.32, 0.08, trim, Vector3(-4, 0, 0), 16)
		5:
			b.cyl(Vector3(0, 2.40, 0), 0.34, 0.33, 0.12, DARK, Vector3.ZERO, 16)
			b.cyl(Vector3(0, 2.62, 0), 0.30, 0.31, 0.42, DARK, Vector3.ZERO, 16)
			b.cyl(Vector3(0, 2.41, 0), 0.52, 0.52, 0.05, DARK, Vector3.ZERO, 20)
			b.cyl(Vector3(0, 2.48, 0), 0.325, 0.325, 0.08, trim, Vector3.ZERO, 16)
	b.part(0)
	if v >= 3:
		b.ring(Vector3(0, 1.70, 0.06), 0.20, 0.26, Color("ffcf4d"), Vector3(24, 0, 0))
		b.ball(Vector3(0, 1.52, 0.33 * wide), Vector3(0.09, 0.09, 0.04), Color("ffcf4d"))
	if v == 5:   # casacão
		b.cyl(Vector3(0, 0.98, -0.03), 0.42, 0.56, 0.96, top, Vector3.ZERO, 16)
		b.ring(Vector3(0, 1.74, 0), 0.28, 0.48, Color("b9a58c"))
		b.box(Vector3(0, 1.10, 0.46), Vector3(0.07, 1.1, 0.06), trim, Vector3(-7, 0, 0))
	return b.build()

## Toca: monte de terra com um buraco e olhos lá dentro.
static func hole() -> ArrayMesh:
	var b := MB.new()
	for k in 9:
		var a := TAU * k / 9.0
		b.rock(Vector3(sin(a) * 0.86, 0.16, cos(a) * 0.86), Vector3(0.40, 0.34 + 0.10 * (k % 3), 0.38), Color("7d5c40").lightened(0.07 * (k % 2)), Vector3(k * 31, k * 47, 0))
	b.cyl(Vector3(0, 0.12, 0), 0.80, 0.85, 0.20, Color("1d1620"), Vector3.ZERO, 16)
	_eyes(b, Vector3(-0.14, 0.30, 0.18), 0.12, 0.06, Color("ff4b3e"), true)
	_eyes(b, Vector3(0.26, 0.28, -0.22), 0.10, 0.05, Color("ff4b3e"), true)
	b.cyl(Vector3(0.75, 0.72, -0.40), 0.035, 0.035, 1.15, Color("6b4630"), Vector3(0, 0, -8), 6)
	b.box(Vector3(1.0, 1.10, -0.40), Vector3(0.50, 0.32, 0.04), Color("a3283c"), Vector3(0, 0, -8))
	return b.build()

## Chefe do Ferro-Velho: carro prensado no peito, pernas de pneu, garra num braço e ímã no outro.
static func junk() -> ArrayMesh:
	var rust := Color("a8623c")
	var steel := Color("8a92a3")
	var y := Color("f0b43c")
	var tire := Color("35313d")
	var b := MB.new()
	b.box(Vector3(0, 1.95, 0), Vector3(1.90, 1.05, 1.15), rust, Vector3(0, 0, 4))
	b.box(Vector3(0.05, 2.65, -0.05), Vector3(1.55, 0.55, 1.0), Color("5f7f8f"), Vector3(0, 0, -5))
	b.box(Vector3(0, 1.95, 0.58), Vector3(1.20, 0.50, 0.10), Color("3b3f4d"))
	for k in 5:
		b.box(Vector3(-0.44 + k * 0.22, 1.95, 0.65), Vector3(0.06, 0.44, 0.06), steel)
	for s: float in [-1.0, 1.0]:
		b.ball(Vector3(0.76 * s, 2.02, 0.60), Vector3(0.17, 0.17, 0.09), Color(1.0, 0.85, 0.45, 0.0))
		b.ring(Vector3(1.08 * s, 2.72, 0), 0.22, 0.52, tire, Vector3(0, 0, 90))
	b.cyl(Vector3(-0.45, 3.25, -0.45), 0.10, 0.12, 0.95, steel, Vector3(-10, 0, 6), 8)
	b.cyl(Vector3(-0.20, 3.15, -0.50), 0.09, 0.11, 0.75, steel, Vector3(-10, 0, -4), 8)
	b.cyl(Vector3(0, 1.32, 0), 0.50, 0.62, 0.40, steel.darkened(0.25), Vector3.ZERO, 12)
	for s: float in [-1.0, 1.0]:
		b.part(1, 0.50, 0.0 if s > 0 else PI, Vector2(1.25, 0))
		for k in 3:
			b.ring(Vector3(0.52 * s, 1.00 - k * 0.30, 0), 0.10, 0.36 + 0.03 * k, tire.lightened(0.04 * (k % 2)))
		b.box(Vector3(0.52 * s, 0.13, 0.12), Vector3(0.66, 0.26, 0.92), steel)
	# Braço do ímã: é o que ele ergue para puxar
	b.part(5, 0.30, PI, Vector2(2.62, 0))
	b.box(Vector3(1.36, 2.05, 0), Vector3(0.26, 1.20, 0.26), y)
	b.cyl(Vector3(1.36, 1.38, 0), 0.16, 0.16, 0.30, steel, Vector3.ZERO, 8)
	b.cyl(Vector3(1.36, 1.12, 0), 0.46, 0.52, 0.30, Color("c4453f"), Vector3.ZERO, 16)
	b.cyl(Vector3(1.36, 0.94, 0), 0.44, 0.44, 0.10, Color(1.0, 0.62, 0.40, 0.2), Vector3.ZERO, 16)
	b.part(6, 0.40, 0.0, Vector2(2.62, 0))
	b.box(Vector3(-1.36, 2.05, 0), Vector3(0.28, 1.15, 0.28), y)
	for k in 3:
		var a := TAU * k / 3.0
		b.cyl(Vector3(-1.36 + sin(a) * 0.20, 1.20, cos(a) * 0.20), 0.09, 0.02, 0.68, steel, Vector3(rad_to_deg(-cos(a) * 0.35), 0, rad_to_deg(sin(a) * 0.35)), 6)
	b.part(4, 0.0, 0.0, Vector2(2.95, 0))
	b.box(Vector3(0, 3.22, 0.18), Vector3(0.86, 0.56, 0.70), Color("6d7488"))
	b.box(Vector3(0, 3.26, 0.54), Vector3(0.70, 0.20, 0.06), DARK)
	_eyes(b, Vector3(0, 3.26, 0.58), 0.19, 0.085, Color("ff4b3e"), true)
	for k in 5:
		b.box(Vector3(-0.28 + k * 0.14, 3.02, 0.54), Vector3(0.08, 0.13, 0.06), WHITE)
	_crown(b, Vector3(0, 3.52, 0.16), 0.32)
	return b.build()

## A Coisa do Bueiro: um monte de lodo saindo da galeria, de tampa de bueiro na cabeça e olhos acesos.
static func sewer() -> ArrayMesh:
	var slime := Color("5f7d4a")
	var dark := Color("3e5534")
	var iron := Color("4b4f58")
	var b := MB.new()
	b.ring(Vector3(0, 0.10, 0), 1.55, 2.05, iron.darkened(0.2))   # a boca do bueiro no chão
	b.cyl(Vector3(0, 0.06, 0), 1.6, 1.6, 0.08, Color("16141a"), Vector3.ZERO, 20)
	b.ball(Vector3(0, 1.05, 0), Vector3(1.65, 1.25, 1.45), slime)
	b.ball(Vector3(0, 2.05, 0.05), Vector3(1.25, 1.00, 1.10), slime.lightened(0.05))
	b.ball(Vector3(0, 1.20, 0.55), Vector3(1.10, 0.85, 0.85), Color("8aa86a"))   # barriga
	for k in 9:   # verrugas e bolhas
		var a := TAU * k / 9.0 + 0.4
		b.ball(Vector3(sin(a) * 1.45, 0.9 + 0.55 * (k % 3), cos(a) * 1.25), Vector3.ONE * (0.16 + 0.05 * (k % 2)), dark.lightened(0.1 * (k % 3)))
	for k in 5:   # lodo escorrendo
		var a := TAU * k / 5.0 + 1.1
		b.ball(Vector3(sin(a) * 1.55, 0.25, cos(a) * 1.35), Vector3(0.45, 0.22, 0.45), slime.darkened(0.15))
	# a tampa do bueiro, torta, como chapéu
	b.cyl(Vector3(0.10, 3.02, -0.05), 0.92, 0.95, 0.14, iron, Vector3(-8, 0, 10), 20)
	for k in 4:
		b.box(Vector3(0.10, 3.11, -0.05 - 0.54 + k * 0.36), Vector3(1.40 - absf(k - 1.5) * 0.45, 0.05, 0.07), iron.lightened(0.18), Vector3(-8, 0, 10))
	_eyes(b, Vector3(0, 2.32, 0.98), 0.42, 0.17, Color("ffe25a"), true)
	b.ball(Vector3(0, 2.62, 0.90), Vector3(0.22, 0.24, 0.12), Color(1.0, 0.85, 0.3, 0.0))   # o terceiro olho
	b.box(Vector3(0, 1.62, 1.12), Vector3(1.05, 0.30, 0.12), Color("1d1620"))   # bocarra
	for k in 6:
		b.box(Vector3(-0.42 + k * 0.17, 1.74, 1.18), Vector3(0.09, 0.14, 0.06), WHITE)
	# braços de tentáculo: balançam como braços
	for s: float in [-1.0, 1.0]:
		b.part(6 if s > 0 else 5, 0.6, 0.0 if s > 0 else PI, Vector2(2.0, 0))
		for k in 5:
			var y := 1.85 - k * 0.34
			b.ball(Vector3((1.55 + k * 0.26) * s, y, 0.15 + k * 0.08), Vector3.ONE * (0.34 - k * 0.05), slime.lightened(0.04 * k))
		b.ball(Vector3(2.85 * s, 0.32, 0.55), Vector3(0.14, 0.14, 0.14), Color("c9e0a0"))
	b.part(2, 0.0, 0.0, Vector2(0.8, -1.0))   # rabo de lodo atrás
	b.ball(Vector3(0, 0.55, -1.55), Vector3(0.55, 0.40, 0.80), slime.darkened(0.08))
	b.ball(Vector3(0, 0.40, -2.25), Vector3(0.32, 0.25, 0.55), slime.darkened(0.12))
	b.part(0)
	return b.build()

## Tentáculo que sai de um bueiro. Quem balança é o vento do shader (Foes.mat).
static func tentacle() -> ArrayMesh:
	var slime := Color("6f9a52")
	var b := MB.new()
	b.ring(Vector3(0, 0.08, 0), 0.62, 0.86, Color("3d4048"))
	b.cyl(Vector3(0, 0.05, 0), 0.68, 0.68, 0.06, Color("16141a"), Vector3.ZERO, 16)
	var n := 8
	for k in n:
		var f := float(k) / n
		var r := lerpf(0.46, 0.10, f)
		var x := sin(f * 2.4) * 0.35
		b.cyl(Vector3(x, 0.20 + k * 0.33, 0), r * 0.92, r, 0.36, slime.lightened(0.05 * (k % 2)), Vector3(0, 0, -cos(f * 2.4) * 18.0), 10)
		if k < n - 1:   # ventosas na frente
			b.ball(Vector3(x, 0.22 + k * 0.33, r * 0.85), Vector3(r * 0.38, r * 0.30, r * 0.20), Color("e3c3b0"))
	b.ball(Vector3(sin(2.4) * 0.35, 0.20 + n * 0.33, 0), Vector3(0.12, 0.16, 0.12), slime.lightened(0.1))
	return b.build()

## Mini chefes: o corpo de um bicho comum, recolorido e com um traje que se reconhece de longe.
const BODY := {Data.M_RAT: Data.RAT, Data.M_BIRD: Data.PIGEON, Data.M_DOG: Data.DOG, Data.M_GULL: Data.GULL, Data.M_CRAB: Data.CRAB,
	Data.M_KNIFE: Data.KNIFE, Data.M_GUN: Data.GUN, Data.M_BAT: Data.BAT, Data.M_SCRAP: Data.B_JUNK}

static func body(kind: int) -> int:
	return BODY.get(kind, kind)

static func champ(kind: int) -> ArrayMesh:
	if kind == Data.M_SCRAP:
		return fridge()
	var gold := Color("ffcf4d")
	var tint: Array = {Data.M_RAT: [Color("c98aa8"), 0.45], Data.M_BIRD: [Color("7f8f4a"), 0.55], Data.M_DOG: [Color("e8913a"), 0.55], Data.M_GULL: [Color("ffffff"), 0.0],
		Data.M_CRAB: [Color("3f7fd0"), 0.80], Data.M_KNIFE: [Color("e8e0d4"), 0.40], Data.M_GUN: [Color("2f6b54"), 0.60], Data.M_BAT: [Color("2b2733"), 0.70]}[kind]
	var b := MB.from(make(BODY[kind]), tint[0], tint[1])
	match kind:
		Data.M_RAT:   # barrigão, avental e laço
			b.ball(Vector3(0, 0.40, -0.10), Vector3(0.42, 0.34, 0.46), Color("a8708c"))
			b.ball(Vector3(0, 0.30, 0.02), Vector3(0.36, 0.24, 0.42), Color("f7dbe6"))
			b.part(4, 0.0, 0.0, Vector2(0.38, 0.30))
			for s: float in [-1.0, 1.0]:
				b.ball(Vector3(0.13 * s, 0.74, 0.40), Vector3(0.12, 0.09, 0.05), Color("ff4d7a"), Vector3(0, 0, 24 * s))
			b.ball(Vector3(0, 0.73, 0.42), Vector3(0.05, 0.05, 0.05), gold)
		Data.M_BIRD:   # óculos de aviador e uma bomba embaixo
			b.ball(Vector3(0, 0.20, 0.02), Vector3(0.22, 0.20, 0.26), DARK)
			b.cyl(Vector3(0, 0.24, 0.30), 0.03, 0.03, 0.14, Color("d8a05c"), Vector3(70, 0, 0), 6)
			b.ball(Vector3(0, 0.27, 0.38), Vector3(0.05, 0.05, 0.05), Color(1.0, 0.7, 0.2, 0.0))
			b.part(4, 0.9, 0.0, Vector2(0.58, 0.20))
			b.ball(Vector3(0, 0.90, 0.28), Vector3(0.205, 0.13, 0.20), Color("6b4630"))
			for s: float in [-1.0, 1.0]:
				b.cyl(Vector3(0.10 * s, 0.86, 0.47), 0.085, 0.085, 0.06, gold, Vector3(90, 0, 0), 12)
				b.cyl(Vector3(0.10 * s, 0.86, 0.49), 0.062, 0.062, 0.06, Color(0.55, 0.9, 1.0, 0.3), Vector3(90, 0, 0), 12)
		Data.M_DOG:   # coleira de espinhos e olhos em brasa
			for k in 9:
				var a := TAU * k / 9.0
				b.cyl(Vector3(sin(a) * 0.36, 0.96 + cos(a) * 0.20, 0.44 + cos(a) * 0.20), 0.0, 0.06, 0.24, Color("e8edf5"), Vector3(cos(a) * 62.0 + 30.0, 0, -sin(a) * 82.0), 6)
			b.part(4, 0.0, 0.4, Vector2(0.92, 0.42))
			_eyes(b, Vector3(0, 1.25, 0.90), 0.12, 0.085, Color("ff3d2e"), true)
			b.box(Vector3(-0.13, 1.33, 0.89), Vector3(0.03, 0.26, 0.03), Color("f7c9a8"), Vector3(-20, 0, 12))
		Data.M_GULL:   # máscara de ladrão e um saco de moedas nas costas
			b.ball(Vector3(0, 0.80, -0.20), Vector3(0.26, 0.25, 0.27), Color("b98a4a"))
			b.cyl(Vector3(0, 1.05, -0.20), 0.13, 0.06, 0.12, Color("8a6434"), Vector3.ZERO, 10)
			b.ball(Vector3(0.02, 0.86, -0.44), Vector3(0.10, 0.10, 0.04), gold)
			b.part(4, 0.9, 0.0, Vector2(0.58, 0.20))
			b.box(Vector3(0, 0.845, 0.40), Vector3(0.37, 0.11, 0.17), DARK)
			_eyes(b, Vector3(0, 0.85, 0.49), 0.10, 0.045, Color("ffe27a"), true)
		Data.M_CRAB:   # placas e cracas no casco
			for k in 7:
				var a := TAU * k / 7.0
				b.cyl(Vector3(sin(a) * 0.30, 0.60, cos(a) * 0.20 - 0.04), 0.0, 0.085, 0.30, Color("dfe9f5"), Vector3(cos(a) * 34.0, 0, -sin(a) * 34.0), 6)
			b.cyl(Vector3(0, 0.62, -0.04), 0.0, 0.12, 0.38, Color("dfe9f5"), Vector3.ZERO, 6)
			b.ring(Vector3(0, 0.40, 0), 0.40, 0.54, Color("8a92a3"))
		Data.M_KNIFE:   # avental e chapéu de cozinha, e um cutelo de verdade
			b.box(Vector3(0, 1.22, 0.31), Vector3(0.52, 0.92, 0.05), WHITE)
			b.ball(Vector3(0.09, 1.20, 0.335), Vector3(0.13, 0.17, 0.02), Color("d8432f"))
			b.ball(Vector3(-0.13, 0.98, 0.335), Vector3(0.07, 0.10, 0.02), Color("d8432f"))
			b.part(5, 0.55, PI, Vector2(1.70, 0))
			b.box(Vector3(0.46, 0.62, 0.06), Vector3(0.05, 0.52, 0.34), Color("eef4ff"))
			b.part(4, 0.0, 0.0, Vector2(1.80, 0))
			b.cyl(Vector3(0, 2.56, -0.02), 0.27, 0.25, 0.34, WHITE, Vector3.ZERO, 14)
			b.ball(Vector3(0, 2.78, -0.02), Vector3(0.38, 0.20, 0.36), WHITE)
		Data.M_GUN:   # cano comprido e o olho que brilha
			b.part(5, 0.55, PI, Vector2(1.70, 0))
			b.cyl(Vector3(0.46, 0.36, 0.10), 0.045, 0.045, 1.10, Color("3b4152"), Vector3.ZERO, 8)
			b.cyl(Vector3(0.46, 0.78, 0.22), 0.05, 0.05, 0.30, gold, Vector3.ZERO, 8)
			b.part(4, 0.0, 0.0, Vector2(1.80, 0))
			b.cyl(Vector3(0.10, 2.20, 0.34), 0.13, 0.13, 0.07, gold, Vector3(90, 0, 0), 14)
			b.cyl(Vector3(0.10, 2.20, 0.365), 0.095, 0.095, 0.07, Color(0.45, 1.0, 0.7, 0.0), Vector3(90, 0, 0), 14)
		Data.M_BAT:   # terno, gravata vermelha e óculos escuros
			b.box(Vector3(0, 1.44, 0.34), Vector3(0.24, 0.62, 0.05), WHITE)
			b.box(Vector3(0, 1.40, 0.37), Vector3(0.10, 0.56, 0.04), Color("d8432f"))
			b.part(4, 0.0, 0.0, Vector2(1.80, 0))
			b.box(Vector3(0, 2.21, 0.335), Vector3(0.50, 0.15, 0.08), DARK)
			b.ring(Vector3(0, 1.80, 0.02), 0.22, 0.33, gold)
	return b.build()

## Geladeira velha com pernas, porta entreaberta e o frio brilhando por dentro.
static func fridge() -> ArrayMesh:
	var w := Color("dfe8ea")
	var rust := Color("a8623c")
	var ice := Color(0.55, 0.92, 1.0, 0.0)
	var b := MB.new()
	b.box(Vector3(0, 1.45, 0), Vector3(1.10, 1.90, 0.85), w)
	b.box(Vector3(0, 1.45, 0.41), Vector3(0.92, 1.72, 0.08), Color("35405c"))
	b.box(Vector3(0.10, 1.42, 0.47), Vector3(0.70, 1.40, 0.04), ice)
	b.box(Vector3(-0.60, 1.45, 0.72), Vector3(0.12, 1.86, 0.80), w.darkened(0.06), Vector3(0, 24, 0))
	b.box(Vector3(-0.78, 1.50, 0.95), Vector3(0.05, 0.60, 0.08), Color("8a92a3"), Vector3(0, 24, 0))
	b.box(Vector3(0.30, 0.62, 0.02), Vector3(0.52, 0.26, 0.88), rust)
	b.box(Vector3(-0.30, 2.34, 0.0), Vector3(0.50, 0.16, 0.88), rust)
	for k in 5:
		b.cyl(Vector3(-0.40 + k * 0.2, 2.28, 0.44), 0.05, 0.0, 0.28 + 0.12 * (k % 2), Color("bfeaff"), Vector3.ZERO, 6)
	for s: float in [-1.0, 1.0]:
		b.part(1, 0.55, 0.0 if s > 0 else PI, Vector2(0.62, 0))
		b.cyl(Vector3(0.32 * s, 0.34, 0), 0.11, 0.09, 0.56, Color("6d7488"), Vector3.ZERO, 8)
		b.box(Vector3(0.32 * s, 0.07, 0.10), Vector3(0.30, 0.14, 0.48), Color("4a5068"))
		b.part(5 if s > 0 else 6, 0.5, PI if s > 0 else 0.0, Vector2(1.95, 0))
		b.cyl(Vector3(0.72 * s, 1.55, 0), 0.09, 0.09, 0.80, Color("6d7488"), Vector3(0, 0, 8 * s), 8)
		b.ball(Vector3(0.79 * s, 1.10, 0.02), Vector3(0.20, 0.20, 0.20), Color("9fdcff"))
	b.part(0)
	_eyes(b, Vector3(0.05, 2.02, 0.52), 0.19, 0.105, Color("ff4b3e"), true)
	b.box(Vector3(0.05, 1.70, 0.50), Vector3(0.44, 0.09, 0.05), DARK)
	return b.build()

## Quanto chão um ciclo de passo cobre: casa a pata com a velocidade, sem patinar.
const STRIDE := {Data.RAT: 0.95, Data.DOG: 2.1, Data.CRAB: 0.9, Data.KNIFE: 2.6, Data.GUN: 2.5, Data.BAT: 2.6,
	Data.B_RAT: 0.95, Data.B_DOG: 2.1, Data.B_CRAB: 0.9, Data.B_KNIFE: 2.6, Data.B_GUN: 2.5, Data.B_BOSS: 2.6,
	Data.HOLE: 1.0, Data.SHADE: 2.6, Data.B_JUNK: 3.2, Data.B_SEWER: 3.0, Data.TENT: 1.0}

static func mat(kind: int) -> ShaderMaterial:
	kind = body(kind)
	var m := MB.toon(0.03, 0.0, 0.8)
	var dogs := kind == Data.DOG or kind == Data.B_DOG
	var rats := kind == Data.RAT or kind == Data.B_RAT
	for x: ShaderMaterial in [m, m.next_pass]:
		x.set_shader_parameter("gallop", 0.13 if dogs else (0.05 if rats else 0.0))
		x.set_shader_parameter("bob", 0.07 if dogs else (0.0 if rats else 0.05))
		if kind == Data.TENT:
			x.set_shader_parameter("wind", 1.6)   # o tentáculo nunca para
	return m
