#!/usr/bin/env bash
# Simití TV · pasa los himnos (Colombia y Simití) en la misma señal HLS y luego vuelve la parrilla.
OUT=${HLS_DIR:-/var/www/hls}
exec ffmpeg -nostdin -hide_banner -loglevel warning -re -i /opt/simititv/himno/himnos-simititv.mp4 \
  -c copy -f hls -hls_time 4 -hls_list_size 15 -hls_delete_threshold 15 \
  -hls_flags delete_segments+omit_endlist+independent_segments+append_list+discont_start \
  -hls_segment_filename "$OUT/simiti%05d.ts" "$OUT/simiti.m3u8"
