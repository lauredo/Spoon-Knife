class_name PState
extends RefCounted

## Tudo o que a partida sabe de um guaxinim. O dono manda na posição; o anfitrião manda na vida.

var id := 1
var name := ""
var color := 0
var meta: Dictionary = {}
var pos := Vector2.ZERO
var net_pos := Vector2.ZERO
var pos_n := 0
var vel := Vector2.ZERO
var face := Vector2(0, 1)
var hp := 100.0
var max_hp := 100.0
var downed := false
var revive := 0.0
var invuln := 0.0
var kills := 0
var coins := 0
var ups: Dictionary = {"arma": 1}
var items: Dictionary = {}
var cds: Dictionary = {}
var offer: Array = []
var cls := "paladino"
var gauge := 0.0
var shield := 0.0
var shield_t := 0.0
var buff := {"hino": 0.0, "marcha": 0.0, "guarda": 0.0, "regen": 0.0, "consagra": 0.0}   # segundos restantes
var scd := [0.0, 0.0, 0.0]      # recarga das skills
var cast := 0.0                 # 0..1 da conjuração (Black Mage)
var cast_big := false           # conjurando a Explosão
var cast_at := Vector2.ZERO
var in_ley := false
var aura_acc := 0.0
var guard := 0.0

var might := 1.0
var haste := 1.0
var speed := 7.0
var regen := 0.0
var pickup := 2.6
var crit := 0.05
var area := 1.0
var burn := 0.0
var dash_cd := 1.4

func lv(up: String) -> int:
	return int(ups.get(up, 0))

func it(item: String) -> int:
	return int(items.get(item, 0))

func info() -> Dictionary:
	return Data.CLASSES[cls]

func on(b: String) -> bool:
	return float(buff[b]) > 0.0

func dmg_k() -> float:
	return might * (1.25 if on("hino") else 1.0)

func haste_k() -> float:
	return haste * (1.15 if on("hino") else 1.0)

func move_k() -> float:
	return speed * (1.3 if on("marcha") else 1.0)

func recompute(team_might: int, embers: Array) -> void:
	might = (1.0 + 0.18 * lv("forca") + 0.05 * int(meta.get("dano", 0)) + 0.09 * it("garfo") + 0.40 * it("coroa")) \
		* (1.0 + 0.07 * team_might + 0.06 * int(embers[0]))
	haste = 1.0 + 0.10 * lv("pressa") + 0.07 * it("relogio") + 0.05 * int(embers[1])
	guard = info()["guard"]
	speed = 7.4 * float(info()["speed"]) * (1.0 + 0.08 * lv("patas") + 0.03 * int(meta.get("passo", 0)) + 0.06 * it("meia"))
	regen = 0.6 * lv("soneca") + 0.3 * it("bandaid")
	pickup = 2.6 * (1.0 + 0.4 * lv("ima"))
	crit = 0.05 + 0.09 * lv("sorte") + 0.05 * it("chiclete")
	area = 1.0 + 0.14 * lv("area")
	burn = 5.0 * lv("pimenta")
	dash_cd = 1.4 * (1.0 - 0.09 * lv("patas")) * pow(0.82, it("patins"))
	max_hp = float(info()["hp"]) + 25.0 * lv("casca") + 10.0 * int(meta.get("vida", 0)) + 12.0 * it("pao") + 10.0 * int(embers[2])
