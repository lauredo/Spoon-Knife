class_name Data

## Números e textos do jogo num lugar só.

const DAYS := 3
const DAY_LEN := 150.0
const NIGHT_LEN := 90.0
const ARENA_R := 92.0
const MAX_ENEMIES := 120

enum { RAT, PIGEON, DOG, BOSS }
const ARROW := 100
const ORB := 101
const FIRE := 102

const ENEMIES := [
	{"name": "Rato", "hp": 30.0, "speed": 4.6, "dmg": 12.0, "r": 0.45, "coins": 2, "mass": 1.0, "fly": false, "reach": 1.9, "wind": 0.42, "lunge": 9.0},
	{"name": "Pombo", "hp": 24.0, "speed": 5.4, "dmg": 11.0, "r": 0.45, "coins": 2, "mass": 0.8, "fly": true, "reach": 4.6, "wind": 0.60, "lunge": 15.0},
	{"name": "Cão bravo", "hp": 105.0, "speed": 4.9, "dmg": 24.0, "r": 0.75, "coins": 6, "mass": 3.0, "fly": false, "reach": 3.4, "wind": 0.58, "lunge": 13.0},
	{"name": "ALFA, o Terror do Parque", "hp": 9500.0, "speed": 3.9, "dmg": 28.0, "r": 1.9, "coins": 0, "mass": 60.0, "fly": false},
]

## kind: arma | seu | turma
const UPS := {
	"arma": {"kind": "arma", "max": 6},
	"q": {"kind": "arma", "max": 3},
	"r": {"kind": "arma", "max": 3},
	"f": {"kind": "arma", "max": 3},
	"forca": {"nome": "Garras Afiadas", "icon": "+", "kind": "seu", "max": 6, "desc": "+18% de dano."},
	"pressa": {"nome": "Café Velho", "icon": ">", "kind": "seu", "max": 6, "desc": "Armas atacam 10% mais rápido."},
	"patas": {"nome": "Patas Ligeiras", "icon": "»", "kind": "seu", "max": 5, "desc": "+8% de velocidade e esquiva recarrega antes."},
	"casca": {"nome": "Casca Grossa", "icon": "#", "kind": "seu", "max": 5, "desc": "+25 de vida máxima, já curada."},
	"soneca": {"nome": "Soneca Boa", "icon": "z", "kind": "seu", "max": 5, "desc": "Recupera +0,6 de vida por segundo."},
	"ima": {"nome": "Faro Fino", "icon": "U", "kind": "seu", "max": 4, "desc": "Puxa moedas de 40% mais longe."},
	"sorte": {"nome": "Pata da Sorte", "icon": "%", "kind": "seu", "max": 5, "desc": "+9% de chance de golpe crítico (dano dobrado)."},
	"area": {"nome": "Abraço Largo", "icon": "()", "kind": "seu", "max": 5, "desc": "Golpes em área, auras e explosões 14% maiores."},
	"pimenta": {"nome": "Molho de Pimenta", "icon": "^", "kind": "seu", "max": 4, "desc": "Todo golpe incendeia. Quem morre queimando espalha o fogo."},
	"pizza": {"nome": "Pizza Dividida", "icon": "V", "kind": "turma", "max": 99, "desc": "Cura metade da vida de TODA a turma agora."},
	"uivo": {"nome": "Grito de Guerra", "icon": "!", "kind": "turma", "max": 4, "desc": "+7% de dano para TODA a turma."},
	"abraco": {"nome": "Ninguém Fica pra Trás", "icon": "<3", "kind": "turma", "max": 2, "desc": "A turma reergue os caídos 60% mais rápido."},
}
const KIND_COL := {"arma": Color("ff9a4d"), "seu": Color("66c7ff"), "turma": Color("7be07f")}
const KIND_NAME := {"arma": "DA SUA CLASSE", "seu": "HABILIDADE", "turma": "PARA A TURMA"}

## Melhorias permanentes, compradas na toca com tampinhas.
const META := {
	"vida": {"nome": "Barriga Cheia", "desc": "+10 de vida máxima", "max": 5},
	"dano": {"nome": "Dentes Limpos", "desc": "+5% de dano", "max": 5},
	"passo": {"nome": "Tênis Achado", "desc": "+3% de velocidade", "max": 5},
	"nivel": {"nome": "Mochila Pronta", "desc": "Começa a partida com +1 upgrade sorteado", "max": 2},
}

static func meta_cost(id: String, lvl: int) -> int:
	return (120 if id == "nivel" else 25) * (lvl + 1)

## Itens: acumulam sem limite. r: 0 comum, 1 raro, 2 lendário
const ITEMS := {
	"pao": {"nome": "Pão Amanhecido", "r": 0, "desc": "+12 de vida máxima"},
	"meia": {"nome": "Meia Furada", "r": 0, "desc": "+6% de velocidade"},
	"garfo": {"nome": "Garfo Torto", "r": 0, "desc": "+9% de dano"},
	"relogio": {"nome": "Relógio Parado", "r": 0, "desc": "armas 7% mais rápidas"},
	"chiclete": {"nome": "Chiclete Usado", "r": 0, "desc": "+5% de crítico"},
	"bandaid": {"nome": "Band-Aid Limpo", "r": 0, "desc": "+0,3 de vida por segundo"},
	"cacto": {"nome": "Cacto de Estimação", "r": 1, "desc": "quem te morde leva 25 de dano"},
	"chuva": {"nome": "Guarda-chuva Virado", "r": 1, "desc": "10% de chance de anular um golpe"},
	"dentadura": {"nome": "Dentadura", "r": 1, "desc": "cada abate cura 2 de vida"},
	"pilha": {"nome": "Pilha Vazando", "r": 1, "desc": "10% de chance de choque em 3 inimigos"},
	"patins": {"nome": "Patins sem Par", "r": 1, "desc": "esquiva recarrega 18% antes"},
	"cofrinho": {"nome": "Cofrinho Rachado", "r": 1, "desc": "+15% de moedas para você"},
	"coroa": {"nome": "Coroa de Lata", "r": 2, "desc": "+40% de dano"},
	"refri": {"nome": "Refri Agitado", "r": 2, "desc": "inimigos têm 30% de chance de explodir ao cair"},
	"gato": {"nome": "Sétima Vida", "r": 2, "desc": "ao cair, levanta na hora (gasta o item)"},
	"trevo": {"nome": "Trevo de Plástico", "r": 2, "desc": "35% de chance de baú dar item em dobro"},
}
const RAR_COL := [Color("b8e07a"), Color("6fb4ff"), Color("ffc53d")]
const RAR_NAME := ["COMUM", "RARO", "LENDÁRIO"]
## Bênção do acampamento, para a turma toda
const EMBERS := [
	{"nome": "Brasa Vermelha", "desc": "+6% de dano para a turma", "col": Color("ff5a3c")},
	{"nome": "Brasa Azul", "desc": "armas da turma 5% mais rápidas", "col": Color("4aa8ff")},
	{"nome": "Brasa Verde", "desc": "+10 de vida máxima para a turma", "col": Color("5fe070")},
]

static func roll_item(rng: RandomNumberGenerator, luck := 0.0) -> String:
	var x := rng.randf()
	var r := 2 if x < 0.06 + luck * 0.10 else (1 if x < 0.32 + luck * 0.35 else 0)
	var pool: Array = ITEMS.keys().filter(func(k: String) -> bool: return ITEMS[k]["r"] == r)
	return pool[rng.randi() % pool.size()]

## As quatro classes. Skill: cost gasta o gauge, cd é a recarga em segundos.
const CLASSES := {
	"paladino": {
		"nome": "Paladino", "papel": "Tanque", "cor": Color("6fa8ff"), "hp": 150.0, "speed": 0.94, "guard": 0.18,
		"resumo": "Aguenta a pancada pela turma. Quanto mais apanha, mais forte fica.",
		"gauge": "Fé", "gauge_como": "enche ao tomar dano", "gauge_cor": Color("ffd75e"),
		"arma": "Espada Sagrada", "arma_desc": "Corta em arco, e a aura queima quem chega perto.", "arma_up": "Espada e aura mais fortes, aura maior.",
		"skills": [
			{"nome": "Égide", "cost": 35, "cd": 1.0, "desc": "Escudo que absorve dano em você e na turma por perto.", "up": "Absorve +20."},
			{"nome": "Provocar", "cost": 0, "cd": 9.0, "desc": "Todos vêm para cima de você, e você toma 40% menos dano por 5 s.", "up": "Dura +1,5 s."},
			{"nome": "Consagração", "cost": 60, "cd": 1.0, "desc": "A aura fica enorme e causa o triplo do dano por 7 s.", "up": "Dura +2 s."},
		]},
	"bardo": {
		"nome": "Bardo", "papel": "Dano e apoio", "cor": Color("6fd884"), "hp": 100.0, "speed": 1.06, "guard": 0.0,
		"resumo": "Flecha de longe e canção para a turma. Não para de se mexer.",
		"gauge": "Ritmo", "gauge_como": "enche ao acertar flechas", "gauge_cor": Color("ff9ed2"),
		"arma": "Arco-Lira", "arma_desc": "Flechas rápidas no inimigo mais próximo, até andando.", "arma_up": "Mais dano. Flecha extra nos níveis 3 e 5, atravessa no 4.",
		"skills": [
			{"nome": "Acorde Cortante", "cost": 0, "cd": 6.0, "desc": "Leque de flechas na direção do mouse.", "up": "+3 flechas."},
			{"nome": "Hino de Guerra", "cost": 40, "cd": 1.0, "desc": "Turma por perto: +25% de dano e ataques 15% mais rápidos por 9 s.", "up": "Dura +3 s."},
			{"nome": "Marcha Ligeira", "cost": 40, "cd": 1.0, "desc": "Turma por perto: +30% de velocidade e 20% menos dano por 9 s.", "up": "Dura +3 s."},
		]},
	"white": {
		"nome": "White Mage", "papel": "Cura", "cor": Color("fff2f0"), "hp": 95.0, "speed": 1.0, "guard": 0.0,
		"resumo": "Mantém a turma de pé. Acerte luz nos inimigos para poder curar.",
		"gauge": "Lírios", "gauge_como": "enche ao acertar magia", "gauge_cor": Color("ff8fa8"),
		"arma": "Cajado de Luz", "arma_desc": "Orbes de luz que perseguem o alvo.", "arma_up": "Mais dano. Segundo orbe no nível 4.",
		"skills": [
			{"nome": "Cura", "cost": 25, "cd": 0.6, "desc": "Cura na hora quem estiver pior. Com 60, reergue um caído de longe.", "up": "Cura +18."},
			{"nome": "Medica", "cost": 50, "cd": 1.0, "desc": "Cura todos em volta e continua curando por 6 s.", "up": "Cura +12 e regenera mais."},
			{"nome": "Sagrado", "cost": 0, "cd": 9.0, "desc": "Pilar de luz no mouse: dano alto e atordoa.", "up": "+25 de dano."},
		]},
	"black": {
		"nome": "Black Mage", "papel": "Dano em área", "cor": Color("9a7bff"), "hp": 80.0, "speed": 0.98, "guard": 0.0,
		"resumo": "Conjura parado e explode tudo. Andar ou apanhar interrompe a magia.",
		"gauge": "Astral", "gauge_como": "enche ao completar conjurações", "gauge_cor": Color("ff7a3d"),
		"arma": "Cajado Ígneo", "arma_desc": "Parado, conjura bolas de fogo que explodem e incendeiam.", "arma_up": "Mais dano e explosão maior.",
		"skills": [
			{"nome": "Nevasca", "cost": 0, "cd": 7.0, "desc": "Explosão de gelo em volta: fere e congela.", "up": "+14 de dano e congela +0,4 s."},
			{"nome": "Ley Lines", "cost": 0, "cd": 20.0, "desc": "Círculo no chão: dentro dele nada interrompe sua conjuração, e ela sai 35% mais rápida.", "up": "Dura +3 s."},
			{"nome": "Explosão", "cost": 100, "cd": 1.0, "desc": "Conjuração lenta no mouse que apaga o que estiver lá.", "up": "+80 de dano."},
		]},
}
const CLASS_IDS := ["paladino", "bardo", "white", "black"]
const SKILL_KEYS := ["Q", "R", "F"]

## Texto de uma carta: as de classe dependem de quem está olhando.
static func up_info(id: String, cls: String, lv := 0) -> Dictionary:
	var u: Dictionary = UPS[id].duplicate()
	var c: Dictionary = CLASSES[cls]
	if id == "arma":
		u["nome"] = c["arma"]
		u["desc"] = c["arma_up"]
	elif id in ["q", "r", "f"]:
		var s: Dictionary = c["skills"][["q", "r", "f"].find(id)]
		u["nome"] = s["nome"]
		u["desc"] = s["up"]
	u["lv"] = lv
	return u
