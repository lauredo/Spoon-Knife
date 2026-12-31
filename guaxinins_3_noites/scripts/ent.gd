class_name Ent
extends RefCounted

## Um bicho ou projétil. No anfitrião é simulado; nos outros, só segue as fotos que chegam.

var id := 0
var kind := 0
var pos := Vector2.ZERO
var h := 0.0
var vel := Vector2.ZERO
var knock := Vector2.ZERO
var yaw := 0.0
var hp := 1.0
var max_hp := 1.0
var flash := 0.0
var phase := 0.0
var burn_t := 0.0
var burn_dps := 0.0
var burn_tick := 0.0
var burn_by := 0
var r := 0.45
var camp := -1           # acampamento de origem (-1 = solto no mapa)
var herd := -1           # bando solto a que pertence
var roam := false        # passeia em volta de casa em vez de ficar parado
var home := Vector2.ZERO
var hunt := false        # caçador não desiste
var elite := false
var bit := false
var stun := 0.0
var taunt := 0.0
var slow := 0.0          # segundos andando devagar
var chill := 0           # gelo acumulado: no quarto, congela
var target: PState = null
var think := 0.0
var dead := false
# projétil
var owner_id := 0
var dmg := 0.0
var left := 0
var life := 0.0
var from := Vector2.ZERO
var to := Vector2.ZERO
var hit: Dictionary = {}
var acc := Vector2.ZERO   # faca que volta
var volley := {}          # flechas do mesmo disparo dividem este: só a primeira que acerta rende Ritmo
var el := ""              # elemento da arma que atirou
# chefe
var mode := 0
var gone := false         # debaixo da terra ou na fumaça: não aparece
var away := false         # fora de alcance: nada acerta
var look := 0.0           # para onde o Siri-Rei encara (o casco fica na frente)
var timer := 0.0
var count := 0
var way := Vector2.INF    # próximo passo quando há parede no caminho
# desenho
var was := Vector2.INF    # onde estava no passo anterior do anfitrião (ver Game._shown)
var was_h := 0.0
var step := 0.0           # fase da passada (0..TAU)
var move := 0.0           # 0 parado, 1 correndo
var pose := 0.0           # -1 agachado, +1 esticado no bote
var arm := 0.0
var lean := 0.0
# cópia nos clientes
var tpos := Vector2.ZERO
var th := 0.0
var tvel := Vector2.ZERO
var seen := 0
