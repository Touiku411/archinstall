#!/bin/bash
#02-base
set -Eeuo pipefail
trap 'printf "Error at %s:%s while running %s\n" "${BASH_SOURCE[0]}" "$LINENO" "$BASH_COMMAND" >&2' ERR
echo ""
echo "---FORMATING PARTITIONS---"

mkfs.fat -F 32 "$EFI_PART"
mkfs.ext4 -F -L "ROOT" "$ROOT_PART"
mkswap -L "SWAP" "$SWAP_PART"
SWAP_UUID=$(blkid -s UUID -o value "$SWAP_PART")
if [[ -z "$SWAP_UUID" ]]; then
    printf 'Could not determine the target swap UUID.\n' >&2
    exit 1
fi

echo ""
echo "---MOUNTING PARTITIONS---"

mount "$ROOT_PART" /mnt
ROOT_MOUNTED=1
mkdir -p /mnt/boot
mount "$EFI_PART" /mnt/boot
swapon "$SWAP_PART"
TARGET_SWAP_ACTIVE=1

echo "---CONFIGURING PACKAGE MIRRORS---"
pacman -Sy --noconfirm reflector
# -a : age, -c : country, -f : fast, --v : verbose show process
reflector -a 12 -c tw -f 10 --sort rate --v --save /etc/pacman.d/mirrorlist

pacstrap -K /mnt \
    base linux linux-firmware mkinitcpio dosfstools \
    vim limine efibootmgr --noconfirm

fstab_mounts=$(genfstab -U /mnt | awk 'NF && $1 !~ /^#/ && $3 != "swap"')
printf '%s\nUUID=%s\tnone\tswap\tdefaults\t0\t0\n' \
    "$fstab_mounts" "$SWAP_UUID" > /mnt/etc/fstab
