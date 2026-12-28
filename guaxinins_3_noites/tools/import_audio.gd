extends SceneTree
## Converte os WAV de audio.js em recursos comprimidos (QOA, 1/5 do tamanho). Músicas entram em laço.
const LOOPS := ["dia", "menu", "noite", "alfa", "dia_luta", "noite_luta"]

func _initialize() -> void:
	var dir: String = OS.get_cmdline_user_args()[0]
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".wav"):
			continue
		var n := f.get_basename()
		var s := AudioStreamWAV.load_from_file(dir.path_join(f), {"compress/mode": 2, "edit/trim": false, "edit/normalize": false})
		if n in LOOPS:
			s.loop_mode = AudioStreamWAV.LOOP_FORWARD
			s.loop_begin = 0
			s.loop_end = roundi(s.get_length() * s.mix_rate)
		print(n, " ", snappedf(s.get_length(), 0.1), "s erro=", ResourceSaver.save(s, "res://audio/%s.res" % n))
	quit()
