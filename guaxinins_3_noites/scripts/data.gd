class_name Data

## Números e textos do jogo num lugar só.

const DAYS := 3
const DAY_LEN := 240.0
const NIGHT_LEN := 90.0
const MAP_H := 150.0           # metade do lado do mapa quadrado: as três noites acontecem nele, sem recomeçar
const POS_K := 200.0           # posição na rede: cabe até 163 m do centro
const MAX_ENEMIES := 120      # por tipo, para desenhar
const MAX_FOES := 280         # no mapa inteiro
const BOSS_AT := 15.0         # segundos de noite até o chefe chegar sozinho
## A névoa de cada dia: [começa a fechar, termina, raio]. O centro é o lugar do chefe.
const FOG := [[80.0, 130.0, 72.0], [175.0, 230.0, 30.0]]
## Na luta ela também fecha: quem não tem força para derrubar o chefe a tempo é engolido.
const FOG_BOSS := [[90.0, 130.0, 14.0], [150.0, 175.0, 0.0]]
## A quarta noite é mais longa: a luta tem três fases e cada uma pede uma coisa da turma.
const FOG_RAID := [[170.0, 215.0, 16.0], [250.0, 280.0, 0.0]]

enum { RAT, PIGEON, DOG, GULL, CRAB, KNIFE, GUN, BAT, HOLE, SHADE }   # toca do Rei dos Ratos e sombra da Navalha
enum { B_RAT = 10, B_BIRD, B_DOG, B_KNIFE, B_GUN, B_BOSS, B_CRAB, B_JUNK, B_SEWER }   # B_SEWER: a quarta noite, em qualquer mapa
const TENT := 20   # tentáculo da Coisa do Bueiro: nem chefe nem mini chefe
enum { M_RAT = 30, M_BIRD, M_DOG, M_GULL, M_CRAB, M_KNIFE, M_GUN, M_BAT, M_SCRAP }   # mini chefes
const ARROW := 100
const ORB := 101
const FIRE := 102
const BULLET := 103   # de inimigo: tiro
const HAMMER := 105   # Martelo de Luz
const BLADE := 106    # faca que vai e volta
const TIRE := 107     # pneu que quica
const FEATHER := 108
const BUBBLE := 109   # persegue devagar
const SCRAP := 110    # sucata: parada não machuca, puxada pelo ímã sim
const WAVE := 111     # onda de fogo da Espada Solar
const FOE_SHOTS := [BULLET, BLADE, TIRE, FEATHER, BUBBLE, SCRAP]
const ELS := ["", "fogo", "gelo", "raio", "sangue", "lua", "rosa"]   # na rede vai o número

## "REI DOS RATOS" -> "Rei dos Ratos"
static func nice(kind: int) -> String:
	var out := PackedStringArray()
	for w: String in (ENEMIES[kind]["name"] as String).to_lower().split(" "):
		var bits := PackedStringArray()
		for b in w.split("-"):
			bits.append(b if b in ["dos", "do", "de", "da"] else b.substr(0, 1).to_upper() + b.substr(1))
		out.append("-".join(bits))
	return " ".join(out)

static func is_boss(kind: int) -> bool:
	return kind >= B_RAT and kind <= B_SEWER

static func is_champ(kind: int) -> bool:
	return kind >= M_RAT and kind < ARROW

const ENEMIES := {
	RAT: {"name": "Rato", "hp": 30.0, "speed": 4.6, "dmg": 12.0, "r": 0.45, "coins": 2, "mass": 1.0, "fly": false, "reach": 1.9, "wind": 0.42, "lunge": 9.0, "col": Color("b9adbf")},
	PIGEON: {"name": "Pombo", "hp": 24.0, "speed": 5.4, "dmg": 11.0, "r": 0.45, "coins": 2, "mass": 0.8, "fly": true, "reach": 4.6, "wind": 0.60, "lunge": 15.0, "col": Color("9fb4cf")},
	DOG: {"name": "Cão bravo", "hp": 105.0, "speed": 4.9, "dmg": 24.0, "r": 0.75, "coins": 6, "mass": 3.0, "fly": false, "reach": 3.4, "wind": 0.58, "lunge": 13.0, "col": Color("d9ab78")},
	GULL: {"name": "Gaivota", "hp": 22.0, "speed": 6.0, "dmg": 11.0, "r": 0.45, "coins": 2, "mass": 0.8, "fly": true, "reach": 5.2, "wind": 0.55, "lunge": 16.0, "col": Color("f2f2ee")},
	CRAB: {"name": "Siri", "hp": 44.0, "speed": 4.0, "dmg": 13.0, "r": 0.50, "coins": 2, "mass": 1.6, "fly": false, "reach": 2.0, "wind": 0.45, "lunge": 10.0, "col": Color("e8603c")},
	KNIFE: {"name": "Faca", "hp": 36.0, "speed": 5.3, "dmg": 13.0, "r": 0.45, "coins": 2, "mass": 1.2, "fly": false, "reach": 2.2, "wind": 0.40, "lunge": 10.5, "col": Color("6a7190")},
	GUN: {"name": "Pistoleiro", "hp": 32.0, "speed": 4.2, "dmg": 11.0, "r": 0.45, "coins": 3, "mass": 1.2, "fly": false, "reach": 10.5, "wind": 0.75, "lunge": 0.0, "ranged": true, "col": Color("a8765c")},
	BAT: {"name": "Taco", "hp": 120.0, "speed": 4.2, "dmg": 25.0, "r": 0.60, "coins": 6, "mass": 3.0, "fly": false, "reach": 3.0, "wind": 0.72, "lunge": 10.0, "col": Color("7c9a84")},
	HOLE: {"name": "Toca", "hp": 120.0, "speed": 0.0, "dmg": 0.0, "r": 0.95, "coins": 1, "mass": 9999.0, "fly": false, "reach": 0.0, "wind": 1.0, "lunge": 0.0, "col": Color("8a6a4c")},
	SHADE: {"name": "Sombra", "hp": 1.0, "speed": 0.0, "dmg": 0.0, "r": 0.9, "size": 1.45, "coins": 0, "mass": 60.0, "fly": false, "reach": 0.0, "wind": 1.0, "lunge": 0.0, "col": Color("8d6bd8")},
	B_RAT: {"name": "REI DOS RATOS", "speed": 4.2, "r": 1.6, "size": 3.4, "mass": 60.0, "fly": false, "col": Color("a3283c")},
	B_BIRD: {"name": "POMBO-IMPERADOR", "speed": 5.0, "r": 1.4, "size": 2.9, "mass": 60.0, "fly": true, "col": Color("7a80b8")},
	B_DOG: {"name": "ALFA, O TERROR", "speed": 4.4, "r": 1.7, "size": 2.4, "mass": 60.0, "fly": false, "col": Color("ff7a4a")},
	B_KNIFE: {"name": "NAVALHA", "speed": 5.4, "r": 1.0, "size": 1.45, "mass": 60.0, "fly": false, "col": Color("d2486c")},
	B_GUN: {"name": "DOIS CANOS", "speed": 4.4, "r": 1.0, "size": 1.45, "mass": 60.0, "fly": false, "col": Color("f2e8d2")},
	B_BOSS: {"name": "O DONO DO LARGO", "speed": 4.4, "r": 1.25, "size": 1.8, "mass": 60.0, "fly": false, "col": Color("ffcf4d")},
	B_CRAB: {"name": "SIRI-REI", "speed": 4.2, "r": 1.7, "size": 3.0, "mass": 60.0, "fly": false, "col": Color("e8603c")},
	B_JUNK: {"name": "MONTANHA DE SUCATA", "speed": 3.8, "r": 1.8, "size": 1.15, "mass": 60.0, "fly": false, "col": Color("d98a4a")},
	B_SEWER: {"name": "A COISA DO BUEIRO", "speed": 3.6, "r": 2.0, "size": 1.25, "mass": 60.0, "fly": false, "col": Color("6f8f5a")},
	TENT: {"name": "Tentáculo", "hp": 1.0, "speed": 0.0, "dmg": 0.0, "r": 0.85, "size": 1.0, "coins": 3, "mass": 9999.0, "fly": false, "reach": 0.0, "wind": 1.0, "lunge": 0.0, "col": Color("7a9a5c")},
	M_RAT: {"name": "RATAZANA-MÃE", "speed": 4.6, "r": 1.05, "size": 2.1, "coins": 40, "mass": 30.0, "fly": false, "col": Color("d9a8c0")},
	M_BIRD: {"name": "POMBO-BOMBA", "speed": 5.2, "r": 0.95, "size": 2.0, "coins": 40, "mass": 30.0, "fly": true, "col": Color("8fa05c")},
	M_DOG: {"name": "CARAMELO RAIVOSO", "speed": 5.4, "r": 1.1, "size": 1.6, "coins": 40, "mass": 30.0, "fly": false, "col": Color("f0a04a")},
	M_GULL: {"name": "GAIVOTA LADRA", "speed": 5.8, "r": 0.95, "size": 2.0, "coins": 40, "mass": 30.0, "fly": true, "col": Color("f2f2ee")},
	M_CRAB: {"name": "GUAIAMUM BLINDADO", "speed": 4.2, "r": 1.15, "size": 2.1, "coins": 40, "mass": 30.0, "fly": false, "col": Color("4f8fd0")},
	M_KNIFE: {"name": "O AÇOUGUEIRO", "speed": 5.2, "r": 0.85, "size": 1.35, "coins": 40, "mass": 30.0, "fly": false, "col": Color("f2ece0")},
	M_GUN: {"name": "OLHO DE VIDRO", "speed": 4.8, "r": 0.8, "size": 1.3, "coins": 40, "mass": 30.0, "fly": false, "col": Color("5fb58a")},
	M_BAT: {"name": "LEÃO DE CHÁCARA", "speed": 4.6, "r": 1.0, "size": 1.5, "coins": 40, "mass": 30.0, "fly": false, "col": Color("8d86a8")},
	M_SCRAP: {"name": "GELADEIRA ASSOMBRADA", "speed": 4.0, "r": 1.0, "size": 1.3, "coins": 40, "mass": 30.0, "fly": false, "col": Color("bfe6ff")},
}
const CHAMP_TIP := {
	M_RAT: "Cuidado com os filhotes, e saiam de baixo!",
	M_BIRD: "Os ovos caem em fileira: andem para o lado.",
	M_DOG: "Corre em zigue-zague. Depois ele para e respira.",
	M_GULL: "Rouba moedas. Derrubem e ela devolve em dobro!",
	M_CRAB: "Fechou o casco? Afastem-se, vai estourar.",
	M_KNIFE: "Os cortes caem onde você está. Não pare!",
	M_GUN: "Saiam da linha vermelha. De perto, ele recua.",
	M_BAT: "O chão racha em linha reta. Batam pelo lado.",
	M_SCRAP: "Os raios giram: fiquem entre um e outro.",
}
const CHAMP_HP := 1100.0
const CHAMP_DMG := 19.0
## O segredo de cada chefe: aparece na chegada e fica embaixo da barra de vida.
const BOSS_TIP := {
	B_RAT: "As tocas protegem o rei. Destruam todas!",
	B_BIRD: "Depois do rasante ele pousa cansado. É a hora!",
	B_DOG: "Façam ele bater em árvore ou parede. Matem a matilha!",
	B_CRAB: "O casco segura golpe de frente. Batam por trás!",
	B_KNIFE: "Só uma é de verdade: a que não solta fumaça.",
	B_GUN: "Contem as balas. Tambor vazio, hora de atacar!",
	B_BOSS: "Está marcado? Leve a cobrança até ele!",
	B_JUNK: "Fujam do ímã. Depois dele, a máquina superaquece!",
	B_SEWER: "Derrubem os tentáculos! Depois: poças, marcas e onda.",
}
## O chefe pesa pela noite em que aparece, não por quem é.
const BOSS_HP := [4600.0, 16000.0, 58000.0]   # sem cartas a névoa vence; com ~7 por dia, 1 a 2 min
const BOSS_DMG := [28.0, 36.0, 45.0]
## Nas noites 1 e 2 qualquer um pode vir, e uns abrem mais brecha que outros: a vida compensa, para a luta durar parecido.
const BOSS_K := {B_RAT: 0.75, B_BIRD: 1.3, B_DOG: 2.0, B_CRAB: 1.0, B_KNIFE: 1.7, B_GUN: 2.3}
## A Coisa do Bueiro: mais vida que o chefe da terceira noite, porque a luta tem brechas maiores.
const RAID_HP := 90000.0
const RAID_DMG := 42.0
## O que cada fase pede, para a linha embaixo da vida.
const RAID_TIP := ["Derrubem os tentáculos!", "Fiquem de olho: marca, onda e bote", "Última fase: enchente, poças e onda"]

## mobs: pequeno, veloz (voa ou atira) e pesado. final: o chefe da terceira noite; os das duas primeiras são sorteados (nights).
const MAPS := {
	"parque": {"nome": "Parque da Cidade", "desc": "Bosque, praça e ratos. O começo de tudo.", "nivel": 0, "champs": [M_RAT, M_BIRD, M_DOG], "mobs": [RAT, PIGEON, DOG], "heavy": 1.0, "final": B_DOG,
		"camps": "acampamentos", "heal": "A fonte", "win": "O PARQUE É DE VOCÊS!"},
	"praia": {"nome": "Praia de Muriqui", "desc": "Mar de um lado, calçadão do outro. Siris e gaivotas.", "nivel": 1, "champs": [M_CRAB, M_GULL, M_DOG], "mobs": [CRAB, GULL, DOG], "heavy": 0.7, "final": B_CRAB,
		"camps": "acampamentos", "heal": "O chuveirão", "win": "A PRAIA É DE VOCÊS!"},
	"ferro": {"nome": "Ferro-Velho", "desc": "Labirinto de contêineres. Cuidado com a esquina.", "nivel": 2, "champs": [M_SCRAP, M_DOG, M_RAT], "mobs": [RAT, PIGEON, DOG], "heavy": 1.7, "final": B_JUNK,
		"camps": "acampamentos", "heal": "A geladeira do guindaste", "win": "O FERRO-VELHO É DE VOCÊS!"},
	"largo": {"nome": "Largo de São Francisco", "desc": "Centro do Rio, de noite. Aqui eles têm faca e arma.", "nivel": 3, "champs": [M_KNIFE, M_GUN, M_BAT], "mobs": [KNIFE, GUN, BAT], "heavy": 0.8, "final": B_BOSS,
		"camps": "pontos", "heal": "A estátua", "win": "O LARGO É DE VOCÊS!"},
}
## Quem pode aparecer nas noites 1 e 2, em qualquer mapa. A Montanha de Sucata e o Dono do Largo ficam só para o final do mapa deles.
const EARLY := [B_RAT, B_BIRD, B_DOG, B_CRAB, B_KNIFE, B_GUN]
const MAP_IDS := ["parque", "praia", "ferro", "largo"]   # na ordem em que se liberam

## Quantos aprimoramentos e troféus diferentes cabem numa partida. Cheio, só sobe o que já tem (ou troca de arma).
const MAX_TRAITS := 5
const MAX_TROPHIES := 3
## Poções, no lugar de roubo de vida: a cura não cresce com o dano e acaba. Enchem ao amanhecer, e cada lugar limpo devolve uma.
## Nada no jogo cura por acertar ou matar. Se um dia voltar, volta como poção.
const POTS := 2
const POT_HEAL := 0.40          # da vida máxima
const POT_HEAL_MAX := 0.60      # com quantos Canudos for
const POT_T := 1.2              # segundos bebendo: cura aos poucos e anda mais devagar
const POT_WALK := 0.70
## Lâmina Carmesim: quanto a mais ela bate com a vida no fim.
const RAGE := 0.40
## Hino de Guerra. Fica fácil de manter ligado, e vale para a turma toda: por isso é pequeno.
const HYMN_DMG := 1.20
const HYMN_HASTE := 1.10
## Cruz Magna: parte da vida máxima que cada uma das três ondas cobra. Sem vida para pagar as três, ela não sai.
const CROSS_LIFE := 0.10
const CROSS_LIFE_RED := 0.07     # com a Lâmina Carmesim

## kind: arma | seu | turma | trofeu (só mini chefe dá)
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
	"furia": {"nome": "Fúria", "icon": "!!", "kind": "trofeu", "max": 3, "desc": "+35% de dano."},
	"couro": {"nome": "Couro Grosso", "icon": "O", "kind": "trofeu", "max": 2, "desc": "+60 de vida máxima e 10% menos dano recebido."},
	"eco": {"nome": "Golpe Dobrado", "icon": "x2", "kind": "trofeu", "max": 2, "desc": "Cada golpe tem 25% de chance de bater de novo, com 70% da força."},
	"carrasco": {"nome": "Caçador de Chefes", "icon": "X", "kind": "trofeu", "max": 2, "desc": "+40% de dano em chefes e mini chefes."},
	"cantil": {"nome": "Cantil Fundo", "icon": "P", "kind": "trofeu", "max": 2, "desc": "Leva mais 1 poção, e ela já vem cheia."},
	"mestre": {"nome": "Mestre do Ofício", "icon": "*", "kind": "trofeu", "max": 2, "desc": "Q, R e F sobem um nível de uma vez."},
	"ponteiro": {"nome": "Ponteiro Adiantado", "icon": "@", "kind": "trofeu", "max": 2, "desc": "Skills e esquiva recarregam 25% antes."},
	"folego": {"nome": "Segundo Fôlego", "icon": "1", "kind": "trofeu", "max": 1, "desc": "Uma vez por dia, ao cair, você levanta na hora."},
}
const KIND_COL := {"trofeu": Color("ffc53d"), "lenda": Color("c98bff"), "arma": Color("ff9a4d"), "seu": Color("66c7ff"), "turma": Color("7be07f")}
const KIND_NAME := {"trofeu": "TROFÉU", "lenda": "ARMA NOVA", "arma": "DA SUA CLASSE", "seu": "HABILIDADE", "turma": "PARA A TURMA"}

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
	"canudo": {"nome": "Canudo Dobrável", "r": 1, "desc": "poções curam mais 4% da vida"},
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

## As cinco classes. corpo e corte: o visual de fábrica (ver SKIN). Skill: cost gasta o gauge, cd é a recarga em segundos.
const CLASSES := {
	"paladino": {
		"nome": "Paladino", "papel": "Tanque ou dano", "cor": Color("6fa8ff"), "hp": 150.0, "speed": 0.94, "guard": 0.18,
		"resumo": "Troca de postura com C: defende a turma ou parte para cima sozinho.",
		"gauge": "Fé", "gauge_como": "enche ao tomar dano", "gauge_como2": "enche ao acertar a espada", "gauge_cor": Color("ffd75e"),
		"arma": "Espada Sagrada", "arma_desc": "Clique para cortar em arco na direção do mouse. A aura queima quem chega perto.",
		"arma_desc2": "Clique para uma sequência de três golpes: o terceiro gira e acerta em volta. Bate mais e anda mais rápido, mas defende menos.",
		"arma_up": "Espada mais forte nas duas posturas. Aura mais forte e maior.",
		"skills": [
			{"nome": "Égide", "cost": 35, "cd": 1.0, "desc": "Escudo que absorve dano em você e na turma por perto.", "up": "Absorve +20."},
			{"nome": "Provocar", "cost": 0, "cd": 9.0, "desc": "Todos vêm para cima de você, e você toma 40% menos dano por 5 s.", "up": "Dura +1,5 s."},
			{"nome": "Consagração", "cost": 60, "cd": 1.0, "desc": "A aura fica enorme e causa o triplo do dano por 7 s.", "up": "Dura +2 s."},
		],
		"skills2": [
			{"nome": "Martelo de Luz", "cost": 25, "cd": 1.5, "desc": "Lança na direção do mouse e atravessa todos. Perde 20% do dano a cada inimigo, até o mínimo de 20%.", "up": "+22 de dano."},
			{"nome": "Toque de Luz", "cost": 30, "cd": 7.0, "desc": "Cura você, ou o amigo que estiver debaixo do mouse.", "up": "Cura +10."},
			{"nome": "Cruz Magna", "cost": 60, "cd": 6.0, "desc": "Três ondas de luz em volta de você, cada uma maior. Quem está perto leva as três. Cada onda custa 10% da sua vida máxima. Com 30% ou menos, não dá para usar.", "up": "+18 de dano por onda."},
		]},
	"bardo": {
		"nome": "Bardo", "papel": "Dano e apoio", "cor": Color("6fd884"), "hp": 100.0, "speed": 1.06, "guard": 0.0,
		"resumo": "Flecha de longe e canção para a turma. Não para de se mexer.",
		"gauge": "Ritmo", "gauge_como": "enche a cada disparo que acerta", "gauge_cor": Color("ff9ed2"),
		"arma": "Arco-Lira", "arma_desc": "Clique para atirar flechas rápidas no mouse, até andando.", "arma_up": "Mais dano. Flecha extra nos níveis 3 e 5, com 60% do dano. Atravessa no 4.",
		"skills": [
			{"nome": "Acorde Cortante", "cost": 0, "cd": 6.0, "aim": "leque", "r": 12.0, "desc": "Mire e clique: leque de flechas que atravessam.", "up": "+3 flechas."},
			{"nome": "Hino de Guerra", "cost": 40, "cd": 1.0, "desc": "Turma por perto: +20% de dano e ataques 10% mais rápidos por 9 s. Uma canção por vez: cala a Marcha.", "up": "Dura +3 s."},
			{"nome": "Marcha Ligeira", "cost": 40, "cd": 1.0, "desc": "Turma por perto: +30% de velocidade e 20% menos dano por 9 s. Uma canção por vez: cala o Hino.", "up": "Dura +3 s."},
		]},
	"white": {
		"nome": "White Mage", "papel": "Cura", "cor": Color("fff2f0"), "hp": 95.0, "speed": 1.0, "guard": 0.0,
		"resumo": "Mantém a turma de pé. Acerte luz nos inimigos para poder curar.",
		"gauge": "Lírios", "gauge_como": "enche ao acertar magia", "gauge_cor": Color("ff8fa8"),
		"arma": "Cajado de Luz", "arma_desc": "Clique para lançar orbes que perseguem quem estiver perto do mouse.", "arma_up": "Mais dano. Segundo orbe no nível 4.",
		"skills": [
			{"nome": "Cura", "cost": 25, "cd": 0.6, "desc": "Cura na hora quem estiver pior. Com 60, reergue um caído de longe.", "up": "Cura +18."},
			{"nome": "Medica", "cost": 50, "cd": 1.0, "desc": "Cura todos em volta e continua curando por 6 s.", "up": "Cura +12 e regenera mais."},
			{"nome": "Sagrado", "cost": 0, "cd": 9.0, "aim": "area", "r": 2.8, "desc": "Mire e clique: pilar de luz com dano alto que atordoa.", "up": "+25 de dano."},
		]},
	"black": {
		"nome": "Black Mage", "papel": "Dano em área", "cor": Color("9a7bff"), "hp": 95.0, "speed": 0.98, "guard": 0.0,
		"resumo": "Conjura parado e explode tudo. Andar interrompe a magia, menos nas Ley Lines.",
		"gauge": "Astral", "gauge_como": "enche ao completar conjurações", "gauge_cor": Color("ff7a3d"),
		"arma": "Cajado Ígneo", "arma_desc": "Clique parado para conjurar disparos de fogo no mouse.", "arma_up": "Mais dano, e o disparo estoura maior.",
		"skills": [
			{"nome": "Fireball", "cost": 0, "cd": 5.0, "aim": "area", "r": 3.2, "desc": "Mire e clique: sai na hora, explode, arremessa e atordoa. Dá para lançar andando.", "up": "+28 de dano e explosão maior."},
			{"nome": "Meteoro", "cost": 100, "cd": 1.0, "aim": "area", "r": 4.6, "desc": "Mire e clique: depois de conjurar, um meteoro cai e apaga o que estiver lá.", "up": "+80 de dano."},
			{"nome": "Ley Lines", "cost": 0, "cd": 20.0, "desc": "Círculo no chão: dentro dele nada interrompe sua conjuração, e ela sai 35% mais rápida. Use de novo para trazer o círculo até você, uma vez.", "up": "Dura +3 s."},
		]},
	"assassina": {
		"nome": "Assassina", "papel": "Dano corpo a corpo", "cor": Color("ff5f86"), "hp": 120.0, "speed": 1.10, "guard": 0.10, "corpo": 1, "corte": 2,
		"resumo": "Rápida e frágil. Emende uma morte na outra e não fique parada.",
		"gauge": "Sombra", "gauge_como": "enche ao acertar as adagas", "gauge_cor": Color("c98bff"),
		"arma": "Adagas Gêmeas", "arma_desc": "Clique para cortes rápidos, uma mão de cada vez. O quarto usa as duas e bate dobrado.", "arma_up": "Mais dano nas adagas, no Passo e na Rajada.",
		"skills": [
			{"nome": "Passo Mortal", "cost": 0, "cd": 5.0, "desc": "Avança na direção do mouse, corta todos no caminho e nada acerta você. Se matar alguém, pode usar de novo na hora.", "up": "+20 de dano."},
			{"nome": "Rajada de Cortes", "cost": 0, "cd": 8.0, "aim": "area", "r": 3.2, "desc": "Mire e clique: seis cortes seguidos em todos da área. O último bate dobrado.", "up": "+7 de dano por corte."},
			{"nome": "Dança Sombria", "cost": 100, "cd": 1.0, "desc": "Por 6 s, ataca 30% mais rápido e corre 15% mais. O Passo mata na hora quem ficar com menos de 30% da vida, menos chefes.", "up": "Dura +1,5 s."},
		]},
}
## Armas de arsenal e de chefe: trocam o ataque e parte das skills. el diz ao combat.gd o que fazer.
const WEAPONS := {
	"paladino": [
		{"nome": "Espada Solar", "el": "fogo", "cor": Color("ff8a2e"), "desc": "Os golpes incendeiam, e um a cada sequência solta uma onda de fogo.\nSkills: aura, Martelo e Cruz também queimam."},
		{"nome": "Lâmina do Trovão", "el": "raio", "cor": Color("6fd6ff"), "desc": "Mais lenta, bate 35% mais forte, e o choque salta para 2 inimigos.\nSkills: Martelo e Cruz soltam raios."},
		{"nome": "Lâmina Carmesim", "el": "sangue", "cor": Color("ff4d6a"), "desc": "Quanto menos vida você tem, mais forte tudo bate: até 40% a mais.\nSkills: a Cruz Magna custa 7% da vida por onda, e não 10%."},
	],
	"bardo": [
		{"nome": "Arco Flamejante", "el": "fogo", "cor": Color("ff8a2e"), "desc": "Flechas em chamas: incendeiam e estouram no alvo.\nSkills: o Acorde Cortante deixa o chão pegando fogo."},
		{"nome": "Arco de Gelo", "el": "gelo", "cor": Color("7fd4ff"), "desc": "Flechas deixam lento, e a quarta congela. Congelado leva 25% a mais.\nSkills: o Acorde Cortante congela na hora."},
		{"nome": "Arco do Trovão", "el": "raio", "cor": Color("ffe25a"), "desc": "Atira 15% mais rápido, e o raio salta para 2 inimigos.\nSkills: cada flecha do Acorde Cortante também salta."},
	],
	"white": [
		{"nome": "Cajado do Sol", "el": "fogo", "cor": Color("ffb03d"), "desc": "Os orbes explodem e incendeiam em volta.\nSkills: o Sagrado fica 40% maior e queima o chão."},
		{"nome": "Cajado da Lua", "el": "lua", "cor": Color("a9b8ff"), "desc": "O orbe salta por 4 inimigos, um depois do outro.\nSkills: a Cura também alcança um segundo amigo."},
		{"nome": "Cajado das Rosas", "el": "rosa", "cor": Color("ff8fc0"), "desc": "Os acertos enchem os Lírios em dobro.\nSkills: o Sagrado deixa um jardim que cura a turma, e a Medica fere quem está em volta."},
	],
	"black": [
		{"nome": "Cajado do Vulcão", "el": "fogo", "cor": Color("ff6a2e"), "desc": "O fogo se parte em 3 brasas ao estourar.\nSkills: a Fireball deixa lava, e o Meteoro traz mais dois."},
		{"nome": "Cajado Glacial", "el": "gelo", "cor": Color("7fd4ff"), "desc": "Vira gelo: deixa lento e logo congela. Congelado leva 25% a mais.\nSkills: a Fireball congela, e o Meteoro deixa o chão gelado."},
		{"nome": "Cajado da Tempestade", "el": "raio", "cor": Color("b9a0ff"), "desc": "O estouro solta raios em 3 inimigos.\nSkills: a Fireball também, e o Meteoro chama 4 relâmpagos."},
	],
	"assassina": [
		{"nome": "Presas de Gelo", "el": "gelo", "cor": Color("7fd4ff"), "desc": "Os cortes deixam lento, e o golpe duplo congela aos poucos. Congelado leva 25% a mais.\nSkills: o último corte da Rajada congela na hora."},
		{"nome": "Garras do Trovão", "el": "raio", "cor": Color("ffe25a"), "desc": "Cada corte solta um raio em até 2 inimigos por perto.\nSkills: o Passo e a Rajada também soltam raios."},
		{"nome": "Adagas da Lua", "el": "lua", "cor": Color("a9b8ff"), "desc": "Ataca 15% mais rápido.\nSkills: o caminho do Passo corta uma segunda vez, e a Rajada ganha 3 cortes."},
	],
}
const CLASS_IDS := ["paladino", "bardo", "white", "black", "assassina"]

## Visual do guaxinim, só enfeite: um número por linha, na ordem daqui. 0 é o de fábrica.
const SKIN := [
	{"nome": "Corpo", "op": [["Da classe"], ["Feminino"], ["Masculino"]]},
	{"nome": "Pelo", "op": [["Cinza", Color("9a96a6")], ["Rosa", Color("f796c0")], ["Branco", Color("efecf2")], ["Caramelo", Color("c78a58")], ["Ruivo", Color("d86a3e")], ["Carvão", Color("56525f")], ["Azul", Color("7ba4de")], ["Lilás", Color("b498e2")], ["Menta", Color("7fcdaa")]]},
	{"nome": "Corte", "op": [["Da classe"], ["Sem cabelo"], ["Comprido"], ["Curto"], ["Maria-chiquinha"]]},
	{"nome": "Cor do cabelo", "op": [["Branco", Color("f6f3fa")], ["Rosa", Color("ff7fb4")], ["Preto", Color("35303f")], ["Castanho", Color("7a4b32")], ["Loiro", Color("f3cf6b")], ["Ruivo", Color("dd5a32")], ["Azul", Color("4f8fe6")], ["Roxo", Color("8b5fd6")], ["Menta", Color("5cc79a")]]},
	{"nome": "Roupa", "op": [["Da classe", Color("cfc8dc")], ["Rosa", Color("ff8fbd")], ["Vermelho", Color("d8414b")], ["Laranja", Color("f28a3c")], ["Amarelo", Color("f2c84a")], ["Verde", Color("4fae68")], ["Azul", Color("4c86d9")], ["Roxo", Color("8259c8")], ["Preto", Color("3a3546")]]},
]

## Um visual que veio do save ou da rede: sempre cinco números que existem.
static func skin(v: Variant) -> Array:
	var out: Array = []
	for k in SKIN.size():
		var x: Variant = v[k] if v is Array and k < v.size() else 0
		out.append(clampi(int(x), 0, SKIN[k]["op"].size() - 1) if x is int or x is float else 0)
	return out
const SKILL_KEYS := ["Q", "R", "F"]

## Em que limite a carta entra: "seu" (aprimoramentos), "trofeu" ou "" (classe, armas e a pizza não ocupam lugar).
static func slot_of(id: String) -> String:
	if not UPS.has(id) or id == "pizza" or UPS[id]["kind"] == "arma":
		return ""
	return "trofeu" if UPS[id]["kind"] == "trofeu" else "seu"

## Os chefes das três noites. Sai da semente, então a sala inteira chega ao mesmo sorteio.
static func nights(map: String, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("chefes %d" % seed_value)
	var last: int = MAPS[map]["final"]
	var pool: Array = EARLY.filter(func(k: int) -> bool: return k != last)
	var out: Array = []
	while out.size() < DAYS - 1:
		out.append(pool.pop_at(rng.randi() % pool.size()))
	out.append(last)
	return out

## Texto de uma carta: as de classe dependem de quem está olhando.
static func up_info(id: String, cls: String, lv := 0) -> Dictionary:
	if id.length() == 2 and id[0] == "w":
		var w: Dictionary = WEAPONS[cls][int(id[1]) - 1].duplicate()
		w["kind"] = "lenda"
		w["max"] = 99
		return w
	var u: Dictionary = UPS[id].duplicate()
	var c: Dictionary = CLASSES[cls]
	if id == "arma":
		u["nome"] = c["arma"]
		u["desc"] = c["arma_up"]
	elif id in ["q", "r", "f"]:
		var k := ["q", "r", "f"].find(id)
		var s: Dictionary = c["skills"][k]
		u["nome"] = s["nome"]
		u["desc"] = s["up"]
		if c.has("skills2"):   # a mesma carta melhora a skill das duas posturas
			var o: Dictionary = c["skills2"][k]
			u["nome"] = "%s e %s" % [s["nome"], o["nome"]]
			u["desc"] = "%s: %s\n%s: %s" % [s["nome"], s["up"], o["nome"], o["up"]]
	u["lv"] = lv
	return u

## Mostrados no menu. A licença das músicas (CC BY 4.0) exige autor, título, licença e aviso de edição.
const CREDITS := [
	["Músicas", "Kevin MacLeod (incompetech.com)\nSneaky Snitch, Marty Gots a Plan, Professor Umlaut, Bass Walker, Grim Idol,\nObliteration, Pippin the Hunchback, Heroic Reception, Der Kleber Sting\nLicença Creative Commons Atribuição 4.0: creativecommons.org/licenses/by/4.0\nCortadas em laço e com o volume ajustado para o jogo."],
	["Efeitos sonoros", "Montados com gravações em domínio público (CC0) do OpenGameArt.org:\nrubberduck, artisticdude, StarNinjas, Kenney (kenney.nl), LEGIT Audio,\nBen Jaszczak e Brian Nelson (Still North Media), Julien Matthey"],
]
