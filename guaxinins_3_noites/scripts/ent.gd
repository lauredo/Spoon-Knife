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
var camp := -1           # acampamento de origem (-1 = patrulha)
var home := Vector2.ZERO
var hunt := false        # caçador não desiste
var elite := false
var bit := false
var stun := 0.0
var taunt := 0.0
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
# chefe
var mode := 0
var timer := 0.0
var count := 0
# cópia nos clientes
var tpos := Vector2.ZERO
var th := 0.0
var tvel := Vector2.ZERO
var seen := 0
