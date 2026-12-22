#!/bin/bash
set -euo pipefail
# Device indices depend on the probe order. Exercise all registered H.264 decoders.
mapfile -t h264 < <(gst-inspect-1.0 v4l2codecs | awk -F: '/^  v4l2sl(video[0-9]+)?h264dec:/ {gsub(/ /,"",$1); print $1}')
test "${#h264[@]}" -ge 1
for decoder in "${h264[@]}" v4l2slh265dec v4l2slav1dec; do
    case "$decoder" in
        *h264*) file=h264; parse=(h264parse); ref=h264 ;;
        *h265*) file=hevc; parse=(h265parse); ref=hevc ;;
        *av1*) file=ivf; parse=(ivfparse ! av1parse); ref=av1 ;;
    esac
    echo "$decoder"
    gst-inspect-1.0 "$decoder" |grep -E 'Long-name|/dev/video|/dev/media'
    dst=./$decoder.nv12
    # Force repacking to avoid comparing the driver's padded capture buffers.
    gst-launch-1.0 -q filesrc location="test.$file" ! "${parse[@]}" ! "$decoder" ! videoconvert ! video/x-raw,format=I420 ! videoconvert ! video/x-raw,format=NV12 ! filesink location="$dst"
    test "$(stat -c %s "$dst")" = 11059200
    sha256sum "$dst"
    echo "$(cat "$ref.ref")  $dst" |sha256sum -c -
done
gst-launch-1.0 -q videotestsrc num-buffers=1 pattern=red ! video/x-raw,format=NV12,width=320,height=192 ! filesink location=./zc-ref.raw
mapfile -t rga < <(gst-inspect-1.0 video4linux2 | awk -F: '/^  v4l2(video[0-9]+)?convert:/ {gsub(/ /,"",$1); print $1}')
test "${#rga[@]}" -ge 2
for converter in "${rga[@]}"; do
    gst-launch-1.0 -q videotestsrc num-buffers=1 pattern=red ! video/x-raw,format=NV12,width=640,height=384 ! "$converter" ! video/x-raw,format=NV12,width=320,height=192 ! filesink location=./"$converter".raw
    test "$(stat -c %s ./"$converter".raw)" = 92160
    cmp ./zc-ref.raw ./"$converter".raw
    echo "$converter scale PASS"
done
gst-launch-1.0 -q videotestsrc num-buffers=1 ! video/x-raw,format=NV12,width=640,height=384 ! v4l2jpegenc ! jpegdec ! video/x-raw,width=640,height=384 ! filesink location=./zc-jpeg.raw
test "$(stat -c %s ./zc-jpeg.raw)" = 368640
echo 'JPEG round trip PASS'
