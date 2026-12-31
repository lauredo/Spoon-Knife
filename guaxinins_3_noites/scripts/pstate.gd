class_name PState
extends RefCounted

## Tudo o que a partida sabe de um guaxinim. O dono manda na posição; o anfitrião manda na vida.

var id := 1
var name := ""
var color := 0
var meta: Dictionary = {}
var pos := Vector2.ZERO
var net_pos := Vector2.ZERO
var was := Vector2.INF          # posição no passo anterior
var eye := Vector2.ZERO         # onde aparece na tela, entre um passo e outro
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
var gate := -1                  # por onde entra hoje
var second_day := 0             # dia em que o Segundo Fôlego foi gasto
var cls := "paladino"
var skin: Array = []            # visual (ver Data.SKIN)
var gauge := 0.0
var shield := 0.0
var shield_t := 0.0
var buff := {"hino": 0.0, "marcha": 0.0, "guarda": 0.0, "regen": 0.0, "consagra": 0.0, "danca": 0.0, "pocao": 0.0}   # segundos restantes
var song_by := {}               # canção -> quem está cantando para você (só o anfitrião sabe)
var scd := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]   # recarga das skills (3 por postura)
var mode := 0                   # Paladino: 0 defesa, 1 ataque
var mode_cd := 0.0
var combo := 0                  # próximo golpe da sequência
var combo_t := 0.0
var hit_t := 0.0                # o dano sai quando a lâmina passa, não no clique
var hit_n := 0
var hit_dir := Vector2.ZERO
var cast := 0.0                 # 0..1 da conjuração (Black Mage)
var cast_kind := 0              # 0 ataque, 2 Meteoro
var cast_wait := 0.0            # skill pedida andando: espera um instante você parar
var atk := false                # botão de ataque apertado
var atk_t := 0.0                # um clique rápido vale mesmo entre duas atualizações
var aim := Vector2.ZERO
var cast_at := Vector2.ZERO
var in_ley := false
var ley_t := 0.0                # segundos em que ainda dá para trazer as Ley Lines até você (0: já usou)
var ley_at := Vector2.ZERO
var aura_acc := 0.0
var guard := 0.0
var pots := Data.POTS           # poções que ainda tem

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

## Arma de arsenal: 0 é a de fábrica.
func weapon() -> Dictionary:
	return {} if lv("w") == 0 else Data.WEAPONS[cls][lv("w") - 1]

func el() -> String:
	return "" if lv("w") == 0 else Data.WEAPONS[cls][lv("w") - 1]["el"]

## Quantos aprimoramentos ("seu") ou troféus ("trofeu") diferentes já tem.
func filled(slot: String) -> int:
	var n := 0
	for id: String in ups:
		n += int(Data.slot_of(id) == slot)
	return n

func full(slot: String) -> bool:
	return filled(slot) >= (Data.MAX_TROPHIES if slot == "trofeu" else Data.MAX_TRAITS)

## Ainda sobe de nível e, se for novidade, ainda tem lugar.
func fits(id: String) -> bool:
	if lv(id) >= int(Data.UPS[id]["max"]):
		return false
	var slot := Data.slot_of(id)
	return slot == "" or lv(id) > 0 or not full(slot)

func max_pots() -> int:
	return Data.POTS + lv("cantil")

## Quanto da vida máxima cada poção devolve.
func pot_heal() -> float:
	return minf(Data.POT_HEAL + 0.04 * it("canudo"), Data.POT_HEAL_MAX)

func can_drink() -> bool:
	return not downed and pots > 0 and not on("pocao") and hp < max_hp - 1.0

func it(item: String) -> int:
	return int(items.get(item, 0))

func info() -> Dictionary:
	return Data.CLASSES[cls]

## As três skills da postura atual.
func skills() -> Array:
	return info()["skills2" if mode == 1 else "skills"]

func slot(k: int) -> int:
	return k + 3 * mode

## A Cruz Magna se paga com vida: sem o bastante para as três ondas, ela não sai.
func short_of_life(k: int) -> bool:
	return cls == "paladino" and slot(k) == 5 and hp <= max_hp * cross_life() * 3.0

func cross_life() -> float:
	return Data.CROSS_LIFE_RED if el() == "sangue" else Data.CROSS_LIFE

## As Ley Lines estão no chão e ainda não foram reposicionadas.
func can_move_ley(k: int) -> bool:
	return cls == "black" and k == 2 and ley_t > 0.0 and not downed

## O Passo Mortal: quem o usa se move na própria tela, sem esperar o anfitrião.
func is_rush(k: int) -> bool:
	return cls == "assassina" and k == 0

func can(k: int) -> bool:
	if can_move_ley(k):
		return true
	return not downed and not short_of_life(k) and float(scd[slot(k)]) <= 0.0 and gauge >= float(skills()[k]["cost"])

func on(b: String) -> bool:
	return float(buff[b]) > 0.0

func cd_k() -> float:
	return pow(0.75, lv("ponteiro"))

func dmg_k() -> float:
	return might * (Data.HYMN_DMG if on("hino") else 1.0) * (1.0 + Data.RAGE * (1.0 - clampf(hp / max_hp, 0.0, 1.0)) if el() == "sangue" else 1.0)

func haste_k() -> float:
	return haste * (Data.HYMN_HASTE if on("hino") else 1.0) * (1.3 if on("danca") else 1.0)

func move_k() -> float:
	return speed * (1.3 if on("marcha") else 1.0) * (1.15 if on("danca") else 1.0) * (1.07 if mode == 1 else 1.0) * (Data.POT_WALK if on("pocao") else 1.0)

func recompute(team_might: int, embers: Array) -> void:
	might = (1.0 + 0.18 * lv("forca") + 0.05 * int(meta.get("dano", 0)) + 0.09 * it("garfo") + 0.40 * it("coroa") + 0.35 * lv("furia")) \
		* (1.0 + 0.07 * team_might + 0.06 * int(embers[0]))
	haste = 1.0 + 0.10 * lv("pressa") + 0.07 * it("relogio") + 0.05 * int(embers[1])
	guard = float(info()["guard"]) + 0.10 * lv("couro")
	speed = 7.4 * float(info()["speed"]) * (1.0 + 0.08 * lv("patas") + 0.03 * int(meta.get("passo", 0)) + 0.06 * it("meia"))
	regen = 0.6 * lv("soneca") + 0.3 * it("bandaid")
	pickup = 2.6 * (1.0 + 0.4 * lv("ima"))
	crit = 0.05 + 0.09 * lv("sorte") + 0.05 * it("chiclete")
	area = 1.0 + 0.14 * lv("area")
	burn = 5.0 * lv("pimenta")
	dash_cd = 1.4 * (1.0 - 0.09 * lv("patas")) * pow(0.82, it("patins")) * cd_k()
	max_hp = float(info()["hp"]) + 25.0 * lv("casca") + 60.0 * lv("couro") + 10.0 * int(meta.get("vida", 0)) + 12.0 * it("pao") + 10.0 * int(embers[2])
