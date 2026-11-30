extends Node
const R=preload("res://scripts/units/expansion_rules.gd")
func _ready() -> void:
	if not OS.get_user_data_dir().contains("CodexIronTideValidation"):
		get_tree().quit(2)
		return
	var failures := 0
	var count := 0
	for left in [-1.0,0.0,0.000001,0.125,0.25,4.0]:
		for dt in [-0.1,0.0,0.125,0.25,1.0]:
			for forms in [[],["a"],["a","b"],["b","a"],["a","b","a"]]:
				var staged := {"a":left,"b":0.25,"untouched":9}
				var ref := staged.duplicate()
				for key: String in forms: R.timer(ref,key,dt)
				R.timers(staged,forms,dt)
				count += 1
				failures += int(staged != ref or staged.keys() != ref.keys())
	print("TIMER_BOUNDARIES checks=",count," failed=",failures)
	get_tree().quit(0 if failures==0 else 1)