extends SceneTree
## godot --headless --script art/icon/render.gd -- <entrada.svg> <salida.png> <tamaño> [...]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	for i in range(0, a.size(), 3):
		var text := FileAccess.get_file_as_string(a[i])
		var w := float(text.get_slice('width="', 1).get_slice('"', 0))
		var img := Image.new()
		img.load_svg_from_string(text, float(a[i + 2]) / w)
		img.save_png(a[i + 1])
		print(a[i + 1], " ", img.get_size())
	quit()
