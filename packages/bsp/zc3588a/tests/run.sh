#!/bin/bash
# Run in a private directory on the target. No root privileges are required.
set -euo pipefail
src=$(cd "$(dirname "$0")" && pwd)
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
cd "$work"
export XDG_RUNTIME_DIR="$work"
case "${1:-}" in
	gpu)
		gcc -O2 -Wall -Wextra -Werror "$src/graphics.c" -lEGL -lGLESv2 -o graphics
		./graphics
		;;
	npu)
		curl -fsSL --retry 3 https://deb.debian.org/debian/pool/main/m/mesa/mesa_26.1.6.orig.tar.xz -o mesa.tar.xz
		echo '5296b88a0f1e012e2cb9ada150a2bbadf728ca81e5a4fb2ab43c83a4d2158606  mesa.tar.xz' | sha256sum -c -
		tar xOf mesa.tar.xz mesa-26.1.6/src/gallium/targets/teflon/tests/conv2d.tflite >conv2d.tflite
		TEFLON_DEBUG=verbose OPENBLAS_NUM_THREADS=1 python3 -u "$src/inference.py"
		;;
	video)
		for codec in h264 hevc; do
		    encoder=libx264
		    opts=(-x264-params threads=2)
		    if [[ $codec == hevc ]]; then encoder=libx265; opts=(-x265-params pools=2:frame-threads=1:log-level=error); fi
		    ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=640x384:rate=30 -frames:v 30 -pix_fmt yuv420p -c:v "$encoder" "${opts[@]}" -g 15 -bf 0 -f "$codec" test.$codec
		    ffmpeg -loglevel error -y -i test.$codec -pix_fmt nv12 -f rawvideo - |sha256sum |cut -d' ' -f1 >$codec.ref
		done
		ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=640x384:rate=30 -frames:v 30 -pix_fmt yuv420p -c:v libaom-av1 -cpu-used 8 -threads 3 -g 15 -lag-in-frames 0 -f ivf test.ivf
		ffmpeg -loglevel error -y -i test.ivf -pix_fmt nv12 -f rawvideo - |sha256sum |cut -d' ' -f1 >av1.ref
		bash "$src/video.sh"
		;;
	*)
		echo "Usage: $0 gpu|npu|video" >&2
		exit 2
		;;
esac
