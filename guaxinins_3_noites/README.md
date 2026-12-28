# Guaxinins: 3 Noites

Roguelike cooperativo online para 1 a 4 guaxinins, em 3D visto de cima (Godot 4.7). Substitui o jogo de
sobrevivência de `../godot_game`, que fica guardado e intacto.

## A partida
1. **Dia (150 s):** explorar o parque, limpar acampamentos, vasculhar lixeiras, abrir baús, comprar na loja.
2. **Noite (90 s):** patrulhas farejam a turma. Poucos inimigos, em grupo, com respiro entre um e outro.
3. **Terceira noite:** chega o ALFA. Derrubou, venceu. Todos caídos, acabou.
4. **Entre partidas:** tampinhas compram melhorias permanentes na toca.

## Classes
| Classe | Papel | Gauge | Skills (Q, R, F) |
|---|---|---|---|
| Paladino | Tanque | Fé: enche ao tomar dano | Égide, Provocar, Consagração |
| Bardo | Dano e apoio | Ritmo: enche ao acertar flechas | Acorde Cortante, Hino de Guerra, Marcha Ligeira |
| White Mage | Cura | Lírios: enche ao acertar magia | Cura (reergue com 60), Medica, Sagrado |
| Black Mage | Dano em área | Astral: enche ao completar conjurações | Nevasca, Ley Lines, Explosão |

O ataque básico sai sozinho. O Black Mage conjura parado: andar ou apanhar interrompe, menos dentro das Ley Lines.
Textos, custos e recargas em `data.gd` (CLASSES); efeitos em `combat.gd`.

## Regras de projeto
- **Mapa aberto, não horda.** 4 a 8 mobs por acampamento; fora deles, quase ninguém de dia.
  (Referências: Megabonk para armas automáticas e rodadas; Lort para mapa aberto, acampamentos e loot.)
- **Todo golpe avisa.** O inimigo agacha e pisca antes do bote. Encostar não machuca.
- **Acampamento dorme.** Acorda junto; se você fugir, desiste e volta para a fogueira.
- **Upgrade é prêmio de acampamento** (1 de 3 cartas para cada um) + uma brasa que melhora a turma toda.
- **Moeda pega vale para todos.** Ninguém disputa loot com o amigo.
- **Baú encarece** a cada dia e a cada baú aberto pela turma.
- Tema: só guaxinins, em mapas variados. Este é o primeiro, o Parque da Cidade.

## Controles
WASD andar · Espaço esquivar · Q, R, F skills (ou botões do mouse) · E usar · 1/2/3 escolher carta · Esc menu. Controle: analógico, A esquiva, X usa, LB, RB e Y skills.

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
| `music.gd`, `sfx.gd` | Trilha em camadas e efeitos com variações |
| `world.gd` | Parque gerado por semente (igual em todas as máquinas), luz, dia e noite |
| `models.gd`, `mb.gd`, `raccoon.gd` | Modelos feitos por código |
| `hud.gd`, `ui.gd`, `main.gd` | Interface, minimapa, menus, toca |

Novo item ou upgrade: acrescentar em `data.gd` e aplicar o efeito em `pstate.gd` (ou em `_damage`/`_kill`/`_hurt`).

## Áudio
A partitura e os instrumentos estão em `tools/audio.js` (Node, sem dependências). Para mudar uma melodia, edite as notas e rode:
`node tools/audio.js pasta_wav` e depois `godot --headless --path . -s res://tools/import_audio.gd -- pasta_wav`.

## Testes
Depois do `--`: `--solo`, `--host=N`, `--sala=N` (pela Steam), `--join=IP ou código`, `--sem-steam`, `--bot` (joga sozinho), `--cls=black`, `--speed=X`, `--save=nome` (não toca no save real).
