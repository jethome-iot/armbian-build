# Rockchip RK3588 ZC-3588A V1.3, eDP touchscreen, 4 GiB LPDDR4, eMMC
BOARD_NAME="ZC-3588A"
BOARDFAMILY="rockchip-rk3588"
BOARD_MAINTAINER=""
BOOT_SOC="rk3588"
KERNEL_TEST_TARGET="edge"
KERNEL_TARGET="edge"
BOOTCONFIG="generic-rk3588_defconfig"
BOOT_FDT_FILE="rockchip/rk3588-zc-3588a.dtb"
BOOT_SCENARIO="binman"
BOOT_SUPPORT_SPI="no"
IMAGE_PARTITION_TABLE="gpt"
BOOTFS_TYPE="ext4"
BOOTSIZE=256
CONSOLE_AUTOLOGIN="no"
SERIALCON="ttyS2"
SRC_EXTLINUX="yes"
# Probing the device at I2C6 address 0x64 can block access to the RTC.
SRC_CMDLINE="console=tty0 console=ttyS2,1500000n8 earlycon=uart8250,mmio32,0xfeb50000 rootwait module_blacklist=atmel_sha204a"
NETWORKING_STACK="systemd-networkd"
PACKAGE_LIST_BOARD_REMOVE="fake-hwclock"
PACKAGE_LIST_BOARD="openssh-server util-linux-extra"

function post_family_config_branch_edge__zc3588a() {
	declare -g BOOTSOURCE="https://github.com/u-boot/u-boot.git"
	declare -g BOOTBRANCH="tag:v2026.04"
	declare -g BOOTDIR="u-boot-zc3588a"
	declare -g BOOTPATCHDIR="zc3588a-v2026.04"
	declare -g BOOTDELAY=2
	declare -g DDR_BLOB="rk3588_ddr_lp4_2112MHz_lp5_2400MHz_v1.24.bin"
	declare -g BL31_BLOB="rk3588_bl31_v1.56.elf"
	local RKBIN_DIR="${SRC}/cache/sources/rkbin-zc3588a/${ZC3588A_RKBIN}/bin/rk35"
	prepare_boot_configuration
}

ZC3588A_RKBIN="3e288fe814e059dd06833495f845cab04ac20a5c"

function fetch_sources_tools__zc3588a_rkbin() {
	fetch_from_repo "https://github.com/rockchip-linux/rkbin" "rkbin-zc3588a" "commit:${ZC3588A_RKBIN}" "yes"
	(
		cd "${SRC}/cache/sources/rkbin-zc3588a/${ZC3588A_RKBIN}/bin/rk35" || exit 1
		sha256sum -c "${SRC}/packages/bsp/zc3588a/rkbin.sha256"
	)
}

function custom_kernel_config__zc3588a() {
	opts_y+=(CONFIG_WATCHDOG CONFIG_GPIO_WATCHDOG CONFIG_GPIO_WATCHDOG_ARCH_INITCALL
		CONFIG_WATCHDOG_HANDLE_BOOT_ENABLED CONFIG_GPIO_ROCKCHIP CONFIG_PINCTRL_ROCKCHIP
		CONFIG_RTC_CLASS CONFIG_RTC_DRV_HYM8563 CONFIG_RTC_HCTOSYS CONFIG_I2C_RK3X
		CONFIG_MMC CONFIG_MMC_BLOCK CONFIG_MMC_SDHCI CONFIG_MMC_SDHCI_PLTFM
		CONFIG_MMC_SDHCI_OF_DWCMSHC CONFIG_EXT4_FS CONFIG_EFI_PARTITION
		CONFIG_DRM CONFIG_DRM_ROCKCHIP CONFIG_DRM_PANEL_ZC3588A CONFIG_ROCKCHIP_VOP2
		CONFIG_ROCKCHIP_ANALOGIX_DP CONFIG_ROCKCHIP_DW_MIPI_DSI2 CONFIG_DRM_MIPI_DSI
		CONFIG_ROCKCHIP_DW_HDMI_QP CONFIG_PHY_ROCKCHIP_SAMSUNG_HDPTX
		CONFIG_PHY_ROCKCHIP_SAMSUNG_DCPHY CONFIG_BACKLIGHT_PWM CONFIG_PWM_ROCKCHIP
		CONFIG_DRM_FBDEV_EMULATION CONFIG_FRAMEBUFFER_CONSOLE CONFIG_DEBUG_FS
		CONFIG_HID_MULTITOUCH CONFIG_USB_HID CONFIG_R8169 CONFIG_REALTEK_PHY
		CONFIG_ROCKCHIP_IOMMU CONFIG_VSI_IOMMU CONFIG_MEDIA_SUPPORT
		CONFIG_MEDIA_PLATFORM_SUPPORT CONFIG_MEDIA_PLATFORM_DRIVERS
		CONFIG_V4L_MEM2MEM_DRIVERS CONFIG_VIDEO_DEV CONFIG_MEDIA_CONTROLLER
		CONFIG_VIDEO_V4L2_SUBDEV_API)
	opts_m+=(CONFIG_DRM_ACCEL_ROCKET CONFIG_DRM_PANTHOR CONFIG_VIDEO_ROCKCHIP_RGA
		CONFIG_VIDEO_ROCKCHIP_VDEC CONFIG_VIDEO_HANTRO)
	opts_y+=(CONFIG_VIDEO_HANTRO_ROCKCHIP)
	opts_val[CONFIG_WATCHDOG_OPEN_TIMEOUT]=0
}

function post_family_tweaks_bsp__zc3588a() {
	: "${destination:?}"
	local files="${SRC}/packages/bsp/zc3588a" cc=aarch64-linux-gnu-gcc
	if [[ $(uname -m) == aarch64 ]]; then
		cc=gcc
	fi
	install -Dm755 "$files/modeset" "${destination}/usr/lib/zc3588a/modeset"
	"$cc" -O2 -Wall -Wextra "$files/cycle.c" -o "${destination}/usr/lib/zc3588a/cycle"
	install -Dm644 "$files/zc-modeset.service" "${destination}/usr/lib/systemd/system/zc-modeset.service"
}

function post_family_tweaks__zc3588a() {
	chroot_sdcard systemctl --no-reload enable zc-modeset.service
	chroot_sdcard systemctl --no-reload mask fake-hwclock-load.service fake-hwclock-save.service fake-hwclock-save.timer
}

function post_family_tweaks__zc3588a_keyboard() {
	[[ "${BUILD_DESKTOP}" == yes && "${DESKTOP_ENVIRONMENT}" == xfce ]] || return 0
	local greeter="${SDCARD}/etc/lightdm/slick-greeter.conf"
	[[ -f "$greeter" ]] || return 0

	do_with_retries 3 chroot_sdcard_apt_get_install onboard
	# Slick Greeter embeds Onboard in the login screen.
	sed -i -e '/^[[:space:]]*onscreen-keyboard[[:space:]]*=/d' \
		-e '/^\[Greeter\]$/a\
onscreen-keyboard = true' "$greeter"
}

# Trixie ships Python 3.13. Its backports include the Rocket backend in Teflon.
function post_family_tweaks__zc3588a_acceleration() {
	[[ "${RELEASE}" == trixie ]] || return 0
	local wheel="ai_edge_litert-2.3.0-cp313-cp313-manylinux_2_27_aarch64.whl"
	local url="https://files.pythonhosted.org/packages/b2/ad/234674ab4781ff1822c26794488b5640512bc61011a6b3490bfecdc46aa1"
	local sha="2ab71e4f5dfa65b3882634b42755f455f3e7415630d720200bd792733e15e257"
	local file="${SRC}/cache/downloads/${wheel}"
	mkdir -p "${SRC}/cache/downloads"
	if [[ ! -f "$file" ]]; then
		local tmp
		tmp=$(mktemp "${file}.XXXXXX")
		curl -fLsS --retry 3 "$url/$wheel" -o "$tmp" || return 1
		echo "$sha  $tmp" | sha256sum -c - || return 1
		mv "$tmp" "$file"
	fi
	echo "$sha  $file" | sha256sum -c - || return 1

	do_with_retries 3 chroot_sdcard_apt_get_update
	do_with_retries 3 chroot_sdcard_apt_get --no-install-recommends install -t trixie-backports \
		libgl1-mesa-dri libegl-mesa0 libglx-mesa0 libgbm1 mesa-teflon-delegate
	do_with_retries 3 chroot_sdcard_apt_get_install python3-numpy python3-packaging python3-flatbuffers \
		libegl1 libgles2 v4l-utils gstreamer1.0-tools gstreamer1.0-plugins-base \
		gstreamer1.0-plugins-good gstreamer1.0-plugins-bad
	unzip -qo "$file" -d "${SDCARD}/usr/lib/python3/dist-packages/"
	chroot_sdcard python3 -c "'from ai_edge_litert.interpreter import load_delegate'"
}
