extends SceneTree
## Ritratti di piloti e kart per i riquadri del menu: art/menu/ritratti/. Vuole uno schermo (non --headless). Si rilancia quando cambiano i modelli o i colori.

const SIDE := 200
const OUT := "res://art/menu/ritratti/"

func _init() -> void:
	run()

func run() -> void:
	await process_frame
	Settings.v.quality = 2
	Catalog.ensure()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var show := MenuShowroom.new()
	show.still = true
	root.add_child(show)
	show.size = Vector2(SIDE * 2, SIDE * 2)
	for what in [1, 2]:
		var list: Array = Catalog.characters if what == 1 else Catalog.karts
		for i in list.size():
			show.portrait(what, i)
			for q in 3:
				await process_frame
			var img := show.vp.get_texture().get_image()
			img.resize(SIDE, SIDE, Image.INTERPOLATE_LANCZOS)
			img.save_png(OUT + ("p_" if what == 1 else "k_") + str(list[i].id) + ".png")
	print("ritratti: ", Catalog.characters.size() + Catalog.karts.size())
	quit()
