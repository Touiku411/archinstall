#!/bin/bash
#03-chroot

set -Eeuo pipefail
trap 'printf "Error at %s:%s while running %s\n" "${BASH_SOURCE[0]}" "$LINENO" "$BASH_COMMAND" >&2' ERR
set -e

USERNAME=$1
HOSTNAME=$2
HAS_NVIDIA=$3
CPU_VENDOR=$4
SWAP_UUID=$5
ROOT_UUID=$6

PKGS_PACMAN=(
    "networkmanager" "sudo" "pipewire" "wireplumber" "pipewire-pulse" 
    "vim" "firefox" "noto-fonts-cjk" "noto-fonts-emoji"
    "git" "base-devel" "fcitx5-im" "fcitx5-chewing" "fcitx5-qt" 
    "fcitx5-gtk" "fcitx5-chinese-addons" "kitty" "os-prober" "pavucontrol" "fish" "fastfetch"
    "zram-generator" "bluez" "bluez-utils" "sof-firmware" "alsa-utils"
)
if [[ "$HAS_NVIDIA" == "YES" ]]; then
    PKGS_PACMAN+=(
        "linux-headers"
        "nvidia-utils"
        "nvidia-open-dkms"
        "nvidia-settings"
    )
fi
if [[ "$CPU_VENDOR" == "INTEL" ]]; then
    PKGS_PACMAN+=("intel-ucode")
elif [[ "$CPU_VENDOR" == "AMD" ]]; then
    PKGS_PACMAN+=("amd-ucode")
fi
pacman -Syu --noconfirm
pacman -S --noconfirm "${PKGS_PACMAN[@]}" 

cat > /etc/systemd/zram-generator.conf <<'EOF'
[zram0]
zram-size = min(ram / 2, 4096)
compression-algorithm = zstd
swap-priority = 100
EOF

ln -sf /usr/share/zoneinfo/Asia/Taipei /etc/localtime
hwclock --systohc

# echo "en_US.UTF-8 UTF-8" >> /etc/locale.gen
tee -a /etc/locale.gen > /dev/null <<EOF
en_US.UTF-8 UTF-8
zh_TW.UTF-8 UTF-8
EOF

locale-gen
echo "LANG=en_US.UTF-8" > /etc/locale.conf
echo "KEYMAP=us" > /etc/vconsole.conf
echo "$HOSTNAME" > /etc/hostname
tee -a /etc/hosts > /dev/null <<EOF
127.0.0.1 localhost
::1 localhost
127.0.1.1 $HOSTNAME.localdomain $HOSTNAME
EOF

while :; do
    if useradd -m -g users -G wheel,audio,video,storage -s /bin/bash -- "$USERNAME"; then
        break
    else
        useradd_status=$?
    fi
    case "$useradd_status" in
        3|9|19) read -r -p "Enter a different username: " USERNAME ;;
        *) exit "$useradd_status" ;;
    esac
done

echo "PLEASE ENTER ROOT PASSWORD: "
passwd
echo "PLEASE ENTER $USERNAME PASSWORD: "
passwd -- "$USERNAME"
echo "%wheel ALL=(ALL:ALL) ALL" >> /etc/sudoers

systemctl enable NetworkManager.service
systemctl enable bluetooth.service

[[ "$(findmnt -n -M /boot -o FSTYPE)" == vfat ]]
cmdline="root=UUID=${ROOT_UUID} rw resume=UUID=${SWAP_UUID} zswap.enabled=0"

if [[ "$HAS_NVIDIA" == YES ]]; then
    sed -i 's/^MODULES=.*/MODULES=(nvidia nvidia_modeset nvidia_uvm nvidia_drm)/' \
        /etc/mkinitcpio.conf
    cmdline+=" nvidia_drm.modeset=1"

    if compgen -G '/sys/class/power_supply/BAT*' >/dev/null; then
        cmdline+=" acpi_backlight=native"
    fi
fi

mkinitcpio -P
test -s /boot/vmlinuz-linux
test -s /boot/initramfs-linux.img

cat > /boot/limine.conf <<EOF
timeout: 5

/Arch Linux
    protocol: linux
    path: boot():/vmlinuz-linux
    module_path: boot():/initramfs-linux.img
    cmdline: ${cmdline}
EOF

mkdir -p /boot/EFI/BOOT
cp /usr/share/limine/BOOTX64.EFI /boot/EFI/BOOT/BOOTX64.EFI
test -s /boot/limine.conf
cmp /usr/share/limine/BOOTX64.EFI /boot/EFI/BOOT/BOOTX64.EFI

