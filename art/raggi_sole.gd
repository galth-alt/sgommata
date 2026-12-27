extends MeshInstance3D
## Spegne i raggi dal sole quando il sole e' alle spalle: a schermo non costano nulla.

func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	visible = cam != null and (-cam.global_basis.z).dot(get_meta("sole")) > 0.36
