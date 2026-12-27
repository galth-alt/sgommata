class_name RoomCode
## Il codice stanza e l'indirizzo locale dell'host scritto corto: 4 caratteri sulle reti 192.168.x.x, 7 altrove.

const ABC := "23456789ABCDEFGHJKLMNPQRSTUVWXYZ" # senza 0 O 1 I

static func encode(ip: String) -> String:
	var p := ip.split(".")
	if p.size() != 4:
		return ""
	var v := 0
	for x in p:
		v = v << 8 | int(x)
	var n := 7
	if ip.begins_with("192.168."):
		v &= 0xFFFF
		n = 4
	var s := ""
	for i in n:
		s = ABC[v & 31] + s
		v >>= 5
	return s

## I codici di 5 caratteri sono delle stanze online e li inventa il server.
static func is_far(code: String) -> bool:
	code = code.strip_edges().to_upper()
	return code.length() == 5 and Array(code.split("")).all(func(c: String) -> bool: return c in ABC)

static func decode(code: String) -> String:
	code = code.strip_edges().to_upper()
	if code.length() != 4 and code.length() != 7:
		return ""
	var v := 0
	for c in code:
		var i := ABC.find(c)
		if i < 0:
			return ""
		v = v << 5 | i
	if code.length() == 4:
		if v > 0xFFFF:
			return ""
		v |= 0xC0A80000
	if v > 0xFFFFFFFF:
		return ""
	return "%d.%d.%d.%d" % [v >> 24 & 255, v >> 16 & 255, v >> 8 & 255, v & 255]

## Indirizzi privati di questo telefono: prima Wi-Fi e hotspot, mai la rete mobile o le VPN.
static func local_ips() -> PackedStringArray:
	var good := PackedStringArray()
	var other := PackedStringArray()
	for f: Dictionary in IP.get_local_interfaces():
		var n := str(f.name).to_lower()
		if n.begins_with("rmnet") or n.begins_with("ccmni") or n.begins_with("tun") or n.begins_with("lo") or n.begins_with("docker") or n.begins_with("br-") or n.begins_with("tailscale"):
			continue
		for a: String in f.addresses:
			var p := a.split(".")
			if p.size() == 4 and (p[0] == "10" or (p[0] == "192" and p[1] == "168") or (p[0] == "172" and int(p[1]) >= 16 and int(p[1]) < 32)):
				if n.begins_with("wlan") or n.begins_with("swlan") or n.begins_with("ap") or n.begins_with("en"):
					good.append(a)
				else:
					other.append(a)
	good.append_array(other)
	return good
