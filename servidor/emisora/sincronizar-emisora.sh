#!/usr/bin/env bash
# Simití TV · baja la parrilla, la publicidad y los marcos; prepara los videos (960x540); arma la lista:
# cada N videos entra un anuncio, turnándose. La lista se repite para ~50 h (la señal no se congela al volver a empezar). 'desde'/'hasta' = fechas en que sale cada cosa. Reinicia la emisora si algo cambió.
set -uo pipefail
D=/opt/simititv/emisora
BASE="https://raw.githubusercontent.com/pilutech29-cmd/PicksOnline-Updates/main/servidor"
cd "$D" || exit 1
mkdir -p videos norm marcos
curl -fsSL "$BASE/parrilla.json?t=$(date +%s)" -o parrilla.nueva || exit 0
jq -e '.videos|length>0' parrilla.nueva >/dev/null || exit 0
HOY=$(TZ=America/Bogota date +%F)

preparar() {  # url -> imprime la ruta normalizada (o nada si falla)
  local u="$1" n f g; n="$(basename "${u%%\?*}")"; f="videos/$n"; g="norm/$n"
  [ -s "$f" ] || { echo "Bajando $n" >&2; curl -fsSL --retry 3 -o "$f.part" "$u" && mv "$f.part" "$f"; }
  [ -s "$f" ] && [ ! -s "$g" ] && { echo "Preparando $n" >&2; "$D/normalizar.sh" "$f" "$g.tmp.mp4" && mv "$g.tmp.mp4" "$g"; }
  [ -s "$g" ] && echo "$D/$g"
}
mapfile -t C < <(for u in $(jq -r '.videos[]' parrilla.nueva); do preparar "$u"; done)
mapfile -t A < <(for u in $(jq -r --arg h "$HOY" '(.publicidad // [])[] | select((.hasta // "9999") >= $h and (.desde // "0000") <= $h) | .url' parrilla.nueva); do preparar "$u"; done)
N=$(jq -r '.cadaCuantos // 3' parrilla.nueva)

: > ciclo.txt
if [ ${#A[@]} -eq 0 ]; then
  for c in "${C[@]}"; do echo "file '$c'" >> ciclo.txt; done
else
  k=0; cnt=0
  for r in $(seq 1 ${#A[@]}); do
    for c in "${C[@]}"; do
      echo "file '$c'" >> ciclo.txt; cnt=$((cnt+1))
      if [ $((cnt % N)) -eq 0 ]; then echo "file '${A[$((k % ${#A[@]}))]}'" >> ciclo.txt; k=$((k+1)); fi
    done
  done
fi
# La lista se repite para cubrir ~50 h seguidas (sin -stream_loop, que congela la señal al volver a empezar)
DUR=0
while read -r _ p; do p=${p#\'}; p=${p%\'}
  d=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$p" 2>/dev/null); DUR=$(echo "$DUR + ${d:-10}" | bc)
done < ciclo.txt
REP=$(echo "180000 / ($DUR + 1) + 1" | bc)
: > lista.nueva
for r in $(seq 1 "$REP"); do cat ciclo.txt >> lista.nueva; done

# Cintillo
jq -r --arg h "$HOY" '[(.cintillo // [])[] | select((.hasta // "9999") >= $h and (.desde // "0000") <= $h) | .texto] | join("     ●     ")' parrilla.nueva > cintillo.nuevo
if [ -s cintillo.nuevo ] && [ "$(tr -d '[:space:]' < cintillo.nuevo)" != "" ]; then sed -i 's/$/     ●     /' cintillo.nuevo; cmp -s cintillo.nuevo cintillo.txt || mv cintillo.nuevo cintillo.txt; fi
rm -f cintillo.nuevo

# Marcos (anunciantes), uno cada 20 s; también repetidos para ~50 h
curl -fsSL "$BASE/emisora/marcos/lista.txt?t=$(date +%s)" -o marcos/lista.txt || true
: > marcos.ciclo
while read -r m h d; do [ -n "${m:-}" ] || continue
  [ -n "${h:-}" ] && [[ "$h" < "$HOY" ]] && continue
  [ -n "${d:-}" ] && [[ "$HOY" < "$d" ]] && continue
  curl -fsSL "$BASE/emisora/marcos/$m?t=$(date +%s)" -o "marcos/$m.part" && mv "marcos/$m.part" "marcos/$m"
  [ -s "marcos/$m" ] && { echo "file '$D/marcos/$m'"; echo "duration 20"; } >> marcos.ciclo
done < marcos/lista.txt
: > marcos.nuevo
if [ -s marcos.ciclo ]; then
  NM=$(( $(grep -c '^file' marcos.ciclo) ))
  REPM=$(( 216000 / (NM * 20) + 1 ))   # un poco más largo que el contenido: así manda el contenido
  for r in $(seq 1 "$REPM"); do cat marcos.ciclo >> marcos.nuevo; done
  tail -n 2 marcos.nuevo | head -n 1 >> marcos.nuevo
fi
# Marcos en un video de 25 fps (evita que la emisora se atrase y se pause cada 20 s)
if [ -s marcos.ciclo ]; then
  { cat marcos.ciclo; md5sum marcos/*.png 2>/dev/null; } | md5sum | cut -d' ' -f1 > marcos.sum.nuevo
  if [ ! -s marcos.mp4 ] || ! cmp -s marcos.sum.nuevo marcos.sum; then
    { cat marcos.ciclo; tail -n 2 marcos.ciclo | head -n 1; } > marcos.uno
    ffmpeg -nostdin -loglevel error -y -f concat -safe 0 -i marcos.uno -vf "fps=25,scale=1280:720,format=yuv420p" \
      -c:v libx264 -preset ultrafast -tune stillimage -g 250 marcos.tmp.mp4 \
      && mv marcos.tmp.mp4 marcos.mp4 && mv marcos.sum.nuevo marcos.sum && MARCOS_CAMBIO=1
  fi
  rm -f marcos.sum.nuevo marcos.uno
fi
rm -f marcos.ciclo

CAMBIO=0
[ "${MARCOS_CAMBIO:-0}" = 1 ] && CAMBIO=1
[ -s lista.nueva ] && { cmp -s lista.nueva lista.txt || { mv lista.nueva lista.txt; CAMBIO=1; }; }
[ -s marcos.nuevo ] && { cmp -s marcos.nuevo marcos.txt || { mv marcos.nuevo marcos.txt; CAMBIO=1; }; }
rm -f lista.nueva marcos.nuevo; mv parrilla.nueva parrilla.json
[ "$CAMBIO" = 1 ] && systemctl is-active --quiet simititv-emisora && systemctl restart simititv-emisora
exit 0
