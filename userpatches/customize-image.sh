#!/bin/bash

# arguments: $RELEASE $LINUXFAMILY $BOARD $BUILD_DESKTOP
#
# This is the image customization script

# NOTE: It is copied to /tmp directory inside the image
# and executed there inside chroot environment
# so don't reference any files that are not already installed

# NOTE: If you want to transfer files between chroot and host
# userpatches/overlay directory on host is bind-mounted to /tmp/overlay in chroot
# The sd card's root path is accessible via $SDCARD variable.

RELEASE=$1
LINUXFAMILY=$2
BOARD=$3
BUILD_DESKTOP=$4

Main() {
	case $RELEASE in
		stretch)
			# your code here
			# InstallOpenMediaVault # uncomment to get an OMV 4 image
			;;
		buster)
			# your code here
			;;
		bullseye)
			# your code here
			;;
		bionic)
			# your code here
			;;
		focal)
			# your code here
			;;
                jammy)
			PostProcess                        
	                ;;
		noble)
  			PostProcess
   			;;
	esac
} # Main

PostProcess()
{
	if [[ "${BUILD_DESKTOP}" == "yes" ]];then
	    mv "${SDCARD}"/etc/apt/sources.list.d/armbian.list.disabled  "${SDCARD}"/etc/apt/sources.list.d/armbian.list
	    apt-get update
	    apt-get install -y chromium
	    apt-get install -y fcitx5 fcitx5-chinese-addons fcitx5-frontend-gtk4 fcitx5-frontend-gtk3 fcitx5-frontend-gtk2  fcitx5-frontend-qt5 fcitx5-config-qt fcitx5-modules
	    cp --parents /usr/share/applications/org.fcitx.Fcitx5.desktop /etc/xdg/autostart/
	    if [[ "${DESKTOP_ENVIRONMENT}" == "gnome" ]];then
		apt-get install -y gnome-tweaks  gnome-shell-extension-prefs  chrome-gnome-shell gnome-shell-extension-manager
	    fi
	    mv "${SDCARD}"/etc/apt/sources.list.d/armbian.list  "${SDCARD}"/etc/apt/sources.list.d/armbian.list.disabled
	fi
	apt-get install -y vim
	systemctl mask hibernate.target
	systemctl mask suspend.target

	# 配置包保护策略（使用 apt pin）
	echo "配置 TPM312 包保护策略..."

	# 检查关键包的版本号是否包含 tpm312 后缀
	echo "  检查包版本号..."
	HAS_TPM312_SUFFIX=false

	for pkg in linux-dtb-* linux-image-* linux-u-boot-*; do
		pkg_version=$(dpkg -l "$pkg" 2>/dev/null | grep '^ii' | awk '{print $3}' | head -1)
		if [[ -n "$pkg_version" ]]; then
			echo "    $pkg: $pkg_version"
			if [[ "$pkg_version" == *"tpm312"* ]]; then
				HAS_TPM312_SUFFIX=true
			fi
		fi
	done

	if [[ "$HAS_TPM312_SUFFIX" == "true" ]]; then
		echo "  ✓ 检测到 tpm312 后缀，配置 apt pin..."

		# 创建 apt pin 配置
		cat <<'EOF' > "${SDCARD}/etc/apt/preferences.d/tpm312-no-update"
# 防止 TPM312 关键包被上游版本覆盖
# 这些包包含自定义的 DTS、外置驱动模块和配置

Package: linux-dtb-*
Pin: version *tpm312*
Pin-Priority: 1001

Package: linux-modules-*
Pin: version *tpm312*
Pin-Priority: 1001

Package: linux-image-*
Pin: version *tpm312*
Pin-Priority: 1001

Package: linux-u-boot-*
Pin: version *tpm312*
Pin-Priority: 1001

Package: armbian-base-files
Pin: version *tpm312*
Pin-Priority: 1001
EOF

		echo "  ✓ apt pin 配置完成"
	else
		echo "  ⚠️  警告: 未检测到 tpm312 后缀"
		echo "  apt pin 可能无法工作，建议使用 apt-mark hold"

		# 使用 apt-mark hold 作为后备方案
		chroot "${SDCARD}" /bin/bash <<'CHROOT_EOF'
for pkg in $(dpkg -l 2>/dev/null | grep -E 'linux-(dtb|image|modules|u-boot)-' | awk '{print $2}'); do
    apt-mark hold "$pkg" 2>/dev/null || true
done
apt-mark hold armbian-base-files 2>/dev/null || true
CHROOT_EOF

		echo "  ✓ 已使用 apt-mark hold 锁定包"
	fi
}

InstallAdvancedDesktop()
{
	apt-get install -yy transmission libreoffice libreoffice-style-tango meld remmina thunderbird kazam avahi-daemon
	[[ -f /usr/share/doc/avahi-daemon/examples/sftp-ssh.service ]] && cp /usr/share/doc/avahi-daemon/examples/sftp-ssh.service /etc/avahi/services/
	[[ -f /usr/share/doc/avahi-daemon/examples/ssh.service ]] && cp /usr/share/doc/avahi-daemon/examples/ssh.service /etc/avahi/services/
	apt clean
} # InstallAdvancedDesktop

Main "$@"
