#!/usr/bin/env bash
# Simití TV · instala los himnos a las 6 a. m. y 6 p. m. Uso: curl -fsSL .../instalar-himno.sh | bash
set -e
main(){
R=https://raw.githubusercontent.com/pilutech29-cmd/PicksOnline-Updates/main/servidor/himno
echo "== Simití TV · himnos 6 a. m. y 6 p. m. =="
mkdir -p /opt/simititv/himno
curl -fsSL "$R/himnos-simititv.mp4" -o /opt/simititv/himno/himnos-simititv.mp4
curl -fsSL "$R/emitir-himno.sh" -o /opt/simititv/himno/emitir-himno.sh; chmod +x /opt/simititv/himno/emitir-himno.sh
curl -fsSL "$R/simititv-himno.service" -o /etc/systemd/system/simititv-himno.service
curl -fsSL "$R/simititv-himno.timer" -o /etc/systemd/system/simititv-himno.timer
systemctl daemon-reload
systemctl enable --now simititv-himno.timer >/dev/null
echo
echo "LISTO. Próximas emisiones de los himnos:"
systemctl list-timers simititv-himno.timer --no-pager | head -3
echo "(La emisora no se reinició.)"
}
main "$@" < /dev/null
