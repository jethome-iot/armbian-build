# ZC-3588A V1.3

Build the 4 GiB RK3588 eMMC model from the repository root.

```sh
./compile.sh build BOARD=zc3588a BRANCH=edge RELEASE=trixie BUILD_MINIMAL=yes BUILD_DESKTOP=no KERNEL_CONFIGURE=no
```

To reuse a profile, copy it once. Run the desired build from the repository root.

```sh
mkdir -p userpatches
cp -n packages/bsp/zc3588a/profiles/config-zc3588a-*.conf userpatches/
./compile.sh build zc3588a-minimal
./compile.sh build zc3588a-xfce
```

Both profiles follow edge and use the standard Armbian first login.
The desktop profile selects the XFCE mid tier on Trixie.

The GPT image includes U-Boot at sector 64 and an extlinux boot partition.
Use standard Armbian first login. The DEBUG header uses 1500000 baud, 8N1.
Use the second RJ45 counting from USB for DHCP (PCIe Realtek, r8169).
The onboard GMAC returned ENODEV on the reference unit.

The default device tree connects VP1 to eDP1 at 1920x1080.
PWM15 and GPIO2_C1 control the backlight. Touch uses USB HID (ILITEK).
zc-modeset.service cycles the active CRTC before the display manager starts.
This clears the POST_BUF_EMPTY interrupt storm observed after fbcon takeover.
The DSI DTB is experimental. HDMI capture, HDMI audio and wireless remain unverified.

Keep GPIO1_A4 high. Driving it low started a ten-minute reset timer on the reference board.
The built-in GPIO watchdog toggles GPIO1_A2. The HYM8563 RTC shares I2C6 with the ATSHA204A.
The kernel command line blocks atmel_sha204a because its probe caused subsequent RTC reads to time out.

## Acceleration checks on Trixie

The image includes Mesa from Debian backports, LiteRT for Python 3.13 and GStreamer V4L2 codecs.
Other releases omit this userspace setup. Copy the tests directory to the board.
Use an account with access to the render, accelerator, video and media nodes.
Install the extra test tools on the board.

```sh
sudo apt install gcc libc6-dev libegl-dev libgles-dev ffmpeg curl xz-utils
bash tests/run.sh gpu
bash tests/run.sh npu
bash tests/run.sh video
```

The GPU test checks Mali rendering and reads back eight colors.
The NPU test downloads a pinned Mesa source archive for the quantized Conv2D model.
It compares Teflon output with CPU output within one quantization step.
The video test compares hardware H.264, HEVC and AV1 decode against software reference frames.
It also checks RGA scaling and a JPEG round trip.
