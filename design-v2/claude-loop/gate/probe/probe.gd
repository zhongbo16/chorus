extends SceneTree
## Prints where this Godot would keep user:// files, then quits. Writes nothing.

func _init():
	print("USERDIR=" + OS.get_user_data_dir())
	quit(0)
