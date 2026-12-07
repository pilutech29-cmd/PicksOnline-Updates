#!/usr/bin/env bash
# Simití TV · actualiza los scripts de la emisora (marcos en video de 25 fps: arranque rápido y sin pausas).
# Uso: curl -fsSL .../actualizar-emisora.sh | bash
main(){
R=https://raw.githubusercontent.com/pilutech29-cmd/PicksOnline-Updates/main/servidor/emisora
D=/opt/simititv/emisora
echo "== Simití TV · actualizando la emisora =="
for f in emitir-emisora.sh sincronizar-emisora.sh; do curl -fsSL "$R/$f?t=$(date +%s)" -o "$D/$f.nuevo" && mv "$D/$f.nuevo" "$D/$f" && chmod +x "$D/$f"; done
echo "Preparando los marcos y reiniciando (1-2 minutos)..."
"$D/sincronizar-emisora.sh"
systemctl is-active --quiet simititv-emisora || systemctl start simititv-emisora
sleep 3
echo; echo "LISTO."; ls -la "$D/marcos.mp4" 2>/dev/null; systemctl status simititv-emisora --no-pager -n 0 | head -4
}
main "$@" < /dev/null
