#!/bin/zsh
set -euo pipefail
cd "${0:A:h:h}"
movie=$(mktemp build/walkthrough.XXXXXX)
trap 'rm -f "$movie"' EXIT
./scripts/test.sh --film | ffmpeg -loglevel error -y -framerate 24 -f image2pipe -vcodec mjpeg -i pipe:0 \
  -vcodec libx264 -crf 16 -pix_fmt yuv420p -movflags +faststart -f mp4 "$movie"
chmod 644 "$movie"
mv "$movie" portfolio/media/controls.mp4
