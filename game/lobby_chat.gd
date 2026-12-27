class_name LobbyChat
extends PanelContainer
## Chat scritta della stanza. Resta aperta mentre il resto della stanza si aggiorna, cosi' chi scrive non perde il testo.

var net: Net
var lines := RichTextLabel.new()
var input := LineEdit.new()

func setup(n: Net) -> void:
	net = n
	add_theme_stylebox_override("panel", MenuStyle.flat(MenuStyle.PANEL, MenuStyle.LINE, 1, 16, 18))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	add_child(v)
	v.add_child(MenuStyle.label("CHAT", 30, MenuStyle.MINT, true))
	# la casella sta in alto: la tastiera del telefono copre la meta' bassa dello schermo
	var row := HBoxContainer.new()
	v.add_child(row)
	input.placeholder_text = "Scrivi agli amici"
	input.max_length = Net.CHAT_LEN
	input.custom_minimum_size = Vector2(0, 60)
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	input.keep_editing_on_text_submit = true
	input.text_submitted.connect(func(_t: String) -> void: send())
	row.add_child(input)
	var b := MenuStyle.button("INVIA", send, true, 60)
	b.custom_minimum_size.x = 104
	b.focus_mode = FOCUS_NONE # toccarlo non deve chiudere la tastiera
	row.add_child(b)
	lines.bbcode_enabled = false # il testo degli altri si mostra com'e', senza codici
	lines.size_flags_vertical = SIZE_EXPAND_FILL
	lines.custom_minimum_size.y = 200
	lines.add_theme_font_size_override("normal_font_size", 22)
	v.add_child(lines)
	net.chatted.connect(refresh)
	refresh()

func send() -> void:
	if Net.tidy(input.text) != "":
		net.write(input.text)
	input.clear()

## Il messaggio piu' recente e' il primo, vicino alla casella.
func refresh() -> void:
	lines.clear()
	if net.chat.is_empty():
		lines.push_color(MenuStyle.MUTED)
		lines.add_text("Qui compaiono i messaggi della stanza.")
		lines.pop()
	for i in range(net.chat.size() - 1, -1, -1):
		lines.push_color(MenuStyle.ACCENT)
		lines.add_text(str(net.chat[i][0]) + ": ")
		lines.pop()
		lines.add_text(str(net.chat[i][1]) + "\n")
