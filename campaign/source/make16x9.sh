#!/bin/sh
# sh make16x9.sh v01-launch-film  -> ../assets/videos/v01-launch-film-16x9.mp4 (vertical film inside the 16:9 frame)
id=$1; here=$(cd "$(dirname "$0")" && pwd)
dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$here/../assets/videos/$id.mp4")
ffmpeg -y -v error -loop 1 -i "$here/out/film-frame.png" -i "$here/../assets/videos/$id.mp4" -loop 1 -i "$here/out/mask.png" \
  -filter_complex "[1:v]scale=564:1000,format=rgba[v];[2:v]format=gray[m];[v][m]alphamerge[vm];[0:v][vm]overlay=1170:40:shortest=1,format=yuv420p[o]" \
  -map "[o]" -map 1:a -c:v libx264 -preset veryfast -crf 18 -r 30 -c:a copy -t "$dur" -movflags +faststart "$here/../assets/videos/$id-16x9.mp4"
