#!/bin/bash
#main
set -Eeuo pipefail
trap 'printf "Error at %s:%s while running %s\n" "${BASH_SOURCE[0]}" "$LINENO" "$BASH_COMMAND" >&2' ERR

#LOG_FILE="arch_install_$(date +%Y%m%d_%H%M%S).log"
#exec > >(tee -a "$LOG_FILE") 2>&1

echo "=== Arch Linux Toukiu Script ==="

if (( EUID != 0 )); then
    echo "Run this installer as root." >&2
    exit 1
fi

efi_dir=/sys/firmware/efi
if [[ "$(uname -m)" != x86_64 || ! -r "$efi_dir/fw_platform_size" ||
      "$(<"$efi_dir/fw_platform_size")" != 64 ]]; then
    printf 'Boot the Arch installation media in 64-bit x86 UEFI mode.\n' >&2
    exit 1
fi

if [[ "$(findmnt -n -M "$efi_dir/efivars" -o FSTYPE)" != efivarfs ]]; then
    printf 'EFI variables must be accessible to check Secure Boot.\n' >&2
    exit 1
fi

secure_boot_var="$efi_dir/efivars/SecureBoot-8be4df61-93ca-11d2-aa0d-00e098032b8c"
if [[ -e "$secure_boot_var" ]]; then
    secure_boot=$(od -An -tu1 -j4 -N1 -- "$secure_boot_var")
    if [[ "${secure_boot//[[:space:]]/}" != 0 ]]; then
        printf 'Disable Secure Boot before installing this Limine EFI executable.\n' >&2
        exit 1
    fi
fi

mount_targets=$(findmnt -rn -o TARGET)
if [[ ! -d /mnt || -L /mnt ]] ||
    grep -Eq '^/mnt(/|$)' <<< "$mount_targets"; then
    printf 'Use an unoccupied /mnt directory for the installation.\n' >&2
    exit 1
fi

read -r -p "Username [touiku]: " USERNAME
USERNAME=${USERNAME:-touiku}
if [[ ! "$USERNAME" =~ ^[a-zA-Z0-9_.][a-zA-Z0-9_.-]*\$?$ ||
      "$USERNAME" =~ ^(root|nobody|\.{1,2}|[0-9]+)$ ]]; then
    printf 'Choose a valid username for the new account.\n' >&2
    exit 1
fi

if getent passwd "$USERNAME" | awk -F: '$3 < 1000 || $3 > 60000 { reserved = 1 } END { exit !reserved }'; then
    printf 'Username %s is already used by a system account.\n' "$USERNAME" >&2
    exit 1
fi

read -r -p "Hostname [archlinux]: " HOSTNAME
HOSTNAME=${HOSTNAME:-archlinux}
HOSTNAME=${HOSTNAME,,}
if [[ ! "$HOSTNAME" =~ ^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$ ]]; then
    printf 'Use up to 63 letters, digits, or hyphens. Start and end with a letter or digit.\n' >&2
    exit 1
fi

live_packages=()
if ! command -v mkfs.fat &> /dev/null; then
    live_packages+=(dosfstools)
fi
if ! command -v pacstrap &> /dev/null; then
    live_packages+=(arch-install-scripts)
fi
if ! command -v fzf &> /dev/null; then
    live_packages+=(fzf)
fi
if ! command -v efibootmgr &> /dev/null; then
    live_packages+=(efibootmgr)
fi

if (( ${#live_packages[@]} > 0 )); then
    printf 'Installing missing packages in the current environment (%s)\n' "${live_packages[*]}"
    pacman -Sy --noconfirm "${live_packages[@]}"
fi

printf 'Checking NVIDIA GPU compatibility.\n'
HAS_NVIDIA=NO
nvidia_gpus=$(lspci -Dnn -d 10de::03xx)
if [[ -n "$nvidia_gpus" ]]; then
    if grep -Eqv ': NVIDIA Corporation (TU|GA|AD|GH|GB)[0-9]{3}[A-Z]*([[:blank:]]|$)' <<< "$nvidia_gpus"; then
        printf 'Using the default kernel driver for legacy or unidentified NVIDIA hardware.\n'
    else
        HAS_NVIDIA=YES
    fi
fi

echo "SCANNING CPU"
if grep -iq "amd" /proc/cpuinfo; then
    export CPU_VENDOR="AMD"
elif grep -iq "intel" /proc/cpuinfo; then
    export CPU_VENDOR="INTEL"
else
    export CPU_VENDOR="UNKNOWN"
fi

ROOT_MOUNTED=0
TARGET_SWAP_ACTIVE=0

cleanup_installation() {
    local status=0

    if (( TARGET_SWAP_ACTIVE )); then
        if swapoff -- "$SWAP_PART"; then
            TARGET_SWAP_ACTIVE=0
        else
            status=1
        fi
    fi

    if (( ROOT_MOUNTED )); then
        if umount -R -- /mnt; then
            ROOT_MOUNTED=0
        else
            status=1
        fi
    fi

    return "$status"
}

finish_installation() {
    local status=$?
    if ! cleanup_installation && (( status == 0 )); then
        status=1
    fi
    exit "$status"
}

trap finish_installation EXIT
trap 'exit 130' INT
trap 'exit 143' TERM

source ./01-disk.sh
source ./02-base.sh

ROOT_UUID=$(blkid -s UUID -o value "$ROOT_PART")
[[ -n "$ROOT_UUID" ]] || {
    echo "Could not determine the target root filesystem UUID." >&2
    exit 1
}

cp ./03-chroot.sh /mnt/03-chroot.sh
chmod +x /mnt/03-chroot.sh

arch-chroot /mnt /03-chroot.sh \
    "$USERNAME" "$HOSTNAME" "$HAS_NVIDIA" "$CPU_VENDOR" "$SWAP_UUID" "$ROOT_UUID"

rm /mnt/03-chroot.sh

cleanup_installation
trap - EXIT INT TERM

if ! efibootmgr --create --disk "$TARGET_DISK" --part 1 \
    --label 'Arch Linux (Limine)' --loader '\EFI\BOOT\BOOTX64.EFI'; then
    printf 'Could not register Limine in UEFI. Select the installation disk from the firmware boot menu.\n' >&2
fi

read -p "Installation complete. Reboot now? [Y/n] " REBOOT_CONFIRM
REBOOT_LOWER="${REBOOT_CONFIRM,,}"
if [[ "$REBOOT_LOWER" == "y" || "$REBOOT_LOWER" == "yes" || -z "$REBOOT_CONFIRM" ]]; then
    echo "reboot now..."
    reboot
fi



