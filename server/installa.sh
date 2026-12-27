#!/bin/bash
# Installa il server delle stanze come servizio sempre acceso. Uso: sudo bash server/installa.sh   (per toglierlo: sudo bash server/installa.sh togli)
# Il servizio gira con un utente senza permessi creato apposta, non puo' leggere le cartelle personali e ascolta solo su questo computer.
set -e
[ "$(id -u)" = 0 ] || { echo "Serve sudo"; exit 1; }
U=/etc/systemd/system/sgommata-stanze.service
if [ "$1" = togli ]; then
	systemctl disable --now sgommata-stanze || true
	rm -f $U /opt/sgommata/stanze.py; rmdir /opt/sgommata 2>/dev/null || true; systemctl daemon-reload; echo "Tolto"; exit
fi
install -D -m 644 "$(dirname "$0")/stanze.py" /opt/sgommata/stanze.py
cat > $U <<'FINE'
[Unit]
Description=Sgommata! server delle stanze online
After=network.target

[Service]
ExecStart=/usr/bin/python3 -I -B /opt/sgommata/stanze.py 41240
Restart=always
RestartSec=3
DynamicUser=yes
ProtectSystem=strict
ProtectHome=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictAddressFamilies=AF_INET
RestrictNamespaces=yes
SystemCallFilter=@system-service
CapabilityBoundingSet=
NoNewPrivileges=yes
# solo questo computer: nemmeno un difetto del programma potrebbe raggiungere il resto della rete di casa
IPAddressDeny=any
IPAddressAllow=localhost
MemoryMax=200M
CPUQuota=60%
TasksMax=32

[Install]
WantedBy=multi-user.target
FINE
systemctl daemon-reload
systemctl enable sgommata-stanze
systemctl restart sgommata-stanze
sleep 1
systemctl --no-pager --lines=3 status sgommata-stanze
