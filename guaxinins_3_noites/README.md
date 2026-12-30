# Guaxinins: 3 Noites

Roguelike cooperativo online para 1 a 4 guaxinins, em 3D visto de cima (Godot 4.7). Substitui o jogo de
sobrevivência de `../godot_game`, que fica guardado e intacto.

## A partida
1. **Entrada:** todo dia o jogo para, mostra o mapa e cada um escolhe por onde entrar (1 a 8; em grupo há 30 s).
2. **Dia (180 s):** o lugar do **chefe de hoje** já está marcado. Aos 50 s a **névoa** começa a fechar em volta dele e para em
   62 m; aos 130 s fecha até 30 m. Fora do círculo ela tira vida, e nem escudo segura. No caminho: acampamentos (carta),
   mini chefes (troféu e item raro), arsenais (arma), baús, loja.
3. **Noite:** o chefe chega no centro do círculo aos 15 s, ou antes se alguém bater o **gongo** (E), com item a mais. A luta tem prazo: aos
   90 s a névoa volta a fechar e perto dos 175 s engole tudo. Chefe caído: item, moedas, troféu e arma para todos.
4. **Terceira noite:** o chefe do mapa. Derrubou, venceu e **liberou o mapa seguinte**. Todos caídos, acabou.
5. **Entre partidas:** tampinhas compram melhorias permanentes na toca.

## Mapas
Abrem em ordem: vencer um libera o próximo (`Meta.stage`). O anfitrião escolhe entre os que já abriu, ou sorteia. Cada mapa é 15%
mais duro que o anterior e paga mais tampinhas. São quadrados, com 216 m de lado. Cada partida tem uma semente nova; mapa e semente aparecem no menu de pausa.

| Mapa | O que muda | Inimigos | Chefe final (noite 3) |
|---|---|---|---|
| Parque da Cidade | bosque, trilhas, fonte | rato, pombo, cão | Alfa |
| Praia de Muriqui | mar de verdade, calçadão, quiosques | siri, gaivota, cão | Siri-Rei |
| Ferro-Velho | corredores de contêiner e carro empilhado | rato, pombo, mais cães | Montanha de Sucata |
| Largo de São Francisco | praça, igreja, IFCS e ruas do Centro do Rio | faca, pistoleiro, taco | Dono do Largo |

Os chefes das **noites 1 e 2 são sorteados** a cada partida, sem repetir, em qualquer mapa (`EARLY` e `nights` em `data.gd`): Rei dos Ratos,
Pombo-Imperador, Alfa, Siri-Rei, Navalha e Dois Canos. O final do mapa fica fora do sorteio, e a partida seguinte nunca abre com o mesmo chefe.

O Largo é uma homenagem, fora de escala: a praça é fixa, as ruas em volta mudam. Prédio, carro e contêiner seguram corpo
e tiro. O pistoleiro mostra a linha vermelha antes de atirar. Os sujeitos usam máscara de pano colorida: sem rosto de ninguém.

## Chefes
Cada um tem quatro golpes só dele e um **truque**: uma regra da luta que, quando a turma entende, abre a brecha (o chefe
fica tonto e leva 50% a mais). A linha embaixo da barra de vida explica o truque e avisa quando bater. O truque abre a luta e volta a 66% e 33% da vida; nenhuma
turma pula uma fase, e fora da brecha dano alto demais bate no RESISTIU (`taken` e `room`). Tabela MOVES em `boss.gd`.

| Chefe | Truque |
|---|---|
| Rei dos Ratos | as tocas protegem o rei: destruir todas deixa ele sozinho |
| Pombo-Imperador | voa, dá rasante soltando ovos e pousa sem fôlego |
| Alfa | marca uma presa e dispara: fazer ele bater numa árvore ou parede. Derrubar a matilha do uivo também abre |
| Siri-Rei | o casco segura golpe de frente: bater por trás ou depois do giro. A maré vem com uma passagem |
| Navalha | divide-se em sombras: só a de verdade não solta fumaça; acertar uma falsa devolve faca |
| Dois Canos | tambor de 12 balas, contadas na tela: recarregando, está aberto |
| Dono do Largo | põe uma cobrança em alguém: levar a explosão até ele. Cerco de fogo fecha a arena |
| Montanha de Sucata | o ímã puxa a turma e a sucata: escapar faz a máquina superaquecer |

## Celular (Android)
Alavanca à esquerda; ataque, skills e esquiva à direita. Tocar mira sozinho em quem estiver mais perto; arrastar mira na mão, e
voltar ao centro cancela. Toque no minimapa para abrir o mapa. Controle bluetooth usa os mesmos botões do PC (testado só com controle simulado).
Três níveis de imagem (Ajustes ou pausa); se ficar abaixo de 27 quadros por segundo, desce um sozinho. Sem Steam no celular não há
código de sala: só sozinho ou na mesma rede, pelo endereço. O GitHub gera o APK e o abre num Android virtual (`.github/teste_android.sh`).
A assinatura do APK fica no rascunho de release `chave-android`: apagar esse rascunho impede as atualizações por cima.

## Mini chefes
Cinco tocas por mapa (cabeça laranja com chifres), três tipos por mapa, trocados a cada dia. Dois golpes próprios cada, em `champ.gd`.
Dão um **troféu** (cartas que só eles e os chefes dão: Fúria, Eco, Carrasco...) e um item raro para todos.

| Mapa | Mini chefes |
|---|---|
| Parque | Ratazana-Mãe, Pombo-Bomba, Caramelo Raivoso |
| Praia | Gaivota Ladra, Guaiamum Blindado, Caramelo Raivoso |
| Ferro-Velho | Geladeira Assombrada, Caramelo Raivoso, Ratazana-Mãe |
| Largo | O Açougueiro, Olho de Vidro, Leão de Chácara |

## Equilíbrio (medido com o robô, sozinho)
Primeiro chefe sem carta: ninguém vence. Com 7 cartas, o normal de um dia: Paladino e Bardo em 100 a 120 s, White Mage em cerca de 170 s.
O robô de Black Mage ainda perde. Ao mexer em dano, medir de novo. Números em `BOSS_HP`, `BOSS_DMG`, `FOG` e `FOG_BOSS` (data.gd).

## Limite de aprimoramentos
Cabem **5 aprimoramentos** e **3 troféus** diferentes por partida (`MAX_TRAITS` e `MAX_TROPHIES`). Com os 5 lugares cheios, as cartas só
melhoram o que você já tem, a classe (arma, Q, R, F) ou oferecem outra arma. Classe, armas e Pizza Dividida não ocupam lugar.
Sanguessuga, Lâmina Sedenta e Dentadura dividem um teto de cura: 4% da vida máxima por segundo (`LEECH`). Meta: ninguém vence o chefe
da terceira noite parado, só apertando skill, nem com todas as cartas de cura.

## Armas
Cada classe tem três, em `data.gd` (WEAPONS): mudam o ataque **e** as skills. Ex.: Arco Flamejante põe fogo nas flechas e
deixa chão em chamas no Acorde. Vêm dos quatro **arsenais** do mapa (losango roxo no minimapa, com guarda) e de cada
chefe. Uma por vez: a nova troca a atual, mas o nível da arma da classe continua valendo. Efeitos em `combat.gd` (touch, ignite, chill, bolt, pool).

## Classes
| Classe | Papel | Gauge | Skills (Q, R, F) |
|---|---|---|---|
| Paladino, defesa | Tanque | Fé: enche ao tomar dano | Égide, Provocar, Consagração |
| Paladino, ataque | Dano, bom para jogar solo | Fé: enche ao acertar a espada | Martelo de Luz, Toque de Luz (cura), Cruz Magna |
| Bardo | Dano e apoio | Ritmo: enche ao acertar flechas | Acorde Cortante, Hino de Guerra, Marcha Ligeira |
| White Mage | Cura | Lírios: enche ao acertar magia | Cura (reergue com 60), Medica, Sagrado |
| Black Mage | Dano em área | Astral: enche ao completar conjurações | Fireball, Meteoro, Ley Lines |

O ataque básico sai no clique (pode segurar), na direção do mouse. Skill de área: a tecla mira e o clique lança (a mesma
tecla de novo também lança; botão direito cancela). Skills em si ou na turma saem direto na tecla. No controle: gatilho direito ataca,
analógico direito mira. O Black Mage conjura parado: andar interrompe, e pancada corta o Meteoro, menos nas Ley Lines.
O Paladino troca de postura com **C** (cima no direcional do controle). Sozinho, começa no ataque; em grupo, na defesa. A Fé é a
mesma nas duas, cada postura tem suas recargas, e uma carta de Q, R ou F melhora a skill das duas. No ataque ele bate em sequência
de três (o terceiro gira), anda 7% mais rápido, perde a aura e metade da resistência. O Martelo perde 20% do dano por inimigo,
até o mínimo de 20%. A Cruz Magna solta três ondas em volta dele, cada vez maiores, e cada uma cobra 10% da vida máxima,
com qualquer arma; com 30% de vida ou menos ela não sai (`CROSS_R` e `CROSS_LIFE`). O dano da espada sai quando a lâmina passa, não no clique (`SWING_HIT` em `combat.gd`, poses em `raccoon.gd`).
Textos, custos e recargas em `data.gd` (CLASSES); efeitos em `combat.gd`.

## Regras de projeto
- **Mapa aberto, não horda.** 4 a 8 mobs por acampamento; fora deles, bandos pequenos (1 a 5) andam pelo mapa e avançam em quem chega perto. À noite a rua enche, com teto.
  (Referências: Megabonk para armas automáticas e rodadas; Lort para mapa aberto, acampamentos e loot.)
- **Todo golpe avisa.** O inimigo agacha e pisca antes do bote. Encostar não machuca.
- **Acampamento dorme.** Acorda junto; se você fugir, desiste e volta para a fogueira.
- **Upgrade é prêmio de acampamento** (1 de 3 cartas para cada um) + uma brasa que melhora a turma toda.
- **Moeda pega vale para todos.** Ninguém disputa loot com o amigo.
- **Baú encarece** a cada dia e a cada baú aberto pela turma.
- Tema: só guaxinins, em mapas variados.

## Controles
WASD andar · Espaço esquivar · Q, R, F skills (ou botões do mouse) · C postura do Paladino · E usar · 1/2/3 escolher carta · Esc menu. 

Controle: analógico esquerdo anda, RT ataca, LB, RB e Y skills, A ou B esquiva, X usa, cima troca a postura, View abre o mapa, Start pausa.
O analógico direito mira; solto, a mira vai sozinha em quem estiver mais perto. Nas telas, direcional ou analógico escolhe, A aperta e B volta.
Digitar nome ou código da sala ainda pede teclado (ou o da tela, no celular).

## Online
**Com a Steam aberta:** quem cria a sala recebe um código de 5 letras; os outros digitam e entram. A Steam
encontra a sala e faz a ponte, sem mexer em roteador (`rooms.gd`). Enquanto o jogo não tem número próprio na
Steam, usa o 480 (aparece como "Spacewar"). **Sem Steam:** pelo endereço, na mesma rede.

`Net.VERSION` precisa subir sempre que regras ou rede mudarem: quem tem outra versão não entra.

## Executável
Cada envio para a `main` que mexa nesta pasta gera e publica o Windows sozinho
(`.github/workflows/guaxinins.yml`), sempre no mesmo link:
https://github.com/lauredo/Spoon-Knife/releases/download/guaxinins/Guaxinins.zip

Para testar no próprio PC não precisa dele: o `Jogar.bat` abre sempre o código atual.

Plugin da Steam: GodotSteam GDExtension 4.24 (MIT), só a parte de Windows, em `addons/`.

## Código
| Arquivo | Papel |
|---|---|
| `data.gd` | Todos os números e textos: inimigos, upgrades, itens, preços |
| `net.gd` | Sala, entrada, versões, quem já carregou |
| `game.gd` | Partida: o anfitrião simula tudo; cada um manda só no próprio movimento |
| `combat.gd` | Ataques, gauges e skills das classes |
| `music.gd`, `sfx.gd` | Trilha (calma e de briga) e efeitos com variações |
| `boss.gd` | Chefes: golpes, fases, avisos de perigo |
| `world.gd` | Base dos mapas e o Parque: semente, paredes, desvio de prédio, luz, dia e noite |
| `map_largo.gd`, `map_praia.gd`, `map_ferro.gd` | O que cada mapa tem de próprio |
| `boss.gd`, `champ.gd` | Golpes e truques dos chefes; mini chefes |
| `chart.gd`, `fog.gd` | Minimapa, mapa inteiro e o desenho da névoa |
| `pad.gd` | Controle: navegação nas telas, destaque do item e nomes dos botões. Texto que cita tecla passa por `Ui.speak` e troca sozinho |
| `touch.gd` | Controles de toque; `Ui.touch` liga as telas de celular. No PC, `--toque` mostra os botões |
| `foes.gd`, `props.gd` | Inimigos (partes com junta, animadas em `anim.gdshaderinc`) e peças dos mapas |
| `models.gd`, `mb.gd`, `raccoon.gd` | Modelos feitos por código |
| `hud.gd`, `ui.gd`, `main.gd` | Interface, minimapa, menus, toca |

Novo mapa: um `map_x.gd` que estende World, e uma entrada em `Data.MAPS`.
Novo item ou upgrade: acrescentar em `data.gd` e aplicar o efeito em `pstate.gd` (ou em `_damage`/`_kill`/`_hurt`).

## Áudio
Músicas de Kevin MacLeod (CC BY 4.0, crédito obrigatório) e efeitos montados com gravações CC0. Autores e títulos em `CREDITOS.txt` e na tela Créditos do menu.
Para trocar um efeito, edite a receita dele em `tools/som/efeitos.js`. O caminho completo:
1. `tools/som/decodifica.gd` transforma ogg/mp3/wav baixados em amostras cruas (uma linha `origem|destino` por arquivo).
2. `node tools/som/efeitos.js pasta_pcm pasta_wav` monta os efeitos; `loop.js` acha o ponto de repetição de uma música e `musica.js` corta.
3. `godot --headless --path . -s res://tools/import_audio.gd -- pasta_wav` grava em `audio/`.

## Testes
Depois do `--`: `--solo`, `--host=N`, `--sala=N` (pela Steam), `--join=IP ou código`, `--sem-steam`, `--bot` (joga sozinho), `--cls=black`, `--map=largo`, `--gongo` (o robô chama o chefe), `--speed=X`, `--save=nome` (não toca no save real).
