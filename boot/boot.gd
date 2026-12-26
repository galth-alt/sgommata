extends Node
## Primo codice eseguito. Applica l'ultimo aggiornamento scaricato, poi apre la schermata iniziale.
## Questo file vive nell'APK: un aggiornamento non puo' correggerlo prima del riavvio successivo. Tenerlo minimo.
## REGOLA per tutta la cartella boot/: non nominare mai classi del gioco (Catalog, MenuStyle, Race...).
## Se una classe viene caricata qui, resta in memoria la versione vecchia e l'aggiornamento non la sostituisce.

const Updater := preload("res://boot/updater.gd")

func _ready() -> void:
	Updater.apply_installed()
	get_tree().change_scene_to_file.call_deferred("res://boot/title.tscn")
