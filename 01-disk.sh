#!/bin/bash
#01-disk
set -Eeuo pipefail
trap 'printf "Error at %s:%s while running %s\n" "${BASH_SOURCE[0]}" "$LINENO" "$BASH_COMMAND" >&2' ERR


if ! selected_disk=$(
    lsblk -dnpo NAME,TYPE,RO,SIZE,TRAN,MODEL |
        awk '$2 == "disk" && $3 == 0' |
        FZF_DEFAULT_OPTS= FZF_DEFAULT_OPTS_FILE= fzf \
            --height=60% --layout=reverse --with-nth=1,4.. \
            --prompt='Select the installation disk > ' \
            --preview 'lsblk -o NAME,SIZE,FSTYPE,MOUNTPOINTS -- {1}'
); then
    printf '%s\n' 'Disk selection canceled, or no eligible disks were found.' >&2
    exit 1
fi

read -r TARGET_DISK _ <<< "$selected_disk"

if [[ ! -b "$TARGET_DISK" ]]; then
    printf 'Disk %s could not be found.\n' "$TARGET_DISK" >&2
    exit 1
fi

disk_tree=$(lsblk -nro TYPE,MOUNTPOINTS -- "$TARGET_DISK")
if awk 'NF > 1 || $1 !~ /^(disk|part)$/ { busy = 1 } END { exit !busy }' <<< "$disk_tree"; then
    printf 'Disk %s is still in use.\n' "$TARGET_DISK" >&2
    exit 1
fi

minimum_disk_gib=28
disk_bytes=$(blockdev --getsize64 "$TARGET_DISK")
if (( disk_bytes < minimum_disk_gib * 1024 ** 3 )); then
    printf 'Disk %s must have at least %s GiB for the EFI, swap, and root partitions.\n' \
        "$TARGET_DISK" "$minimum_disk_gib" >&2
    exit 1
fi

lsblk -dnpo NAME,SIZE,MODEL -- "$TARGET_DISK"
if ! read -r -p "Erase all data on $TARGET_DISK? [y/N] " CONFIRM ||
    [[ "${CONFIRM,,}" != y && "${CONFIRM,,}" != yes ]]; then
    printf '%s\n' 'Installation canceled.' >&2
    exit 1
fi

partition_prefix=$TARGET_DISK
if [[ "$TARGET_DISK" == *[0-9] ]]; then
    partition_prefix+=p
fi
EFI_PART="${partition_prefix}1"
SWAP_PART="${partition_prefix}2"
ROOT_PART="${partition_prefix}3"

echo "---START PROCESSING THE DISK---"
echo ""
echo "---BUILDING PARTITIONS---"
parted -s "$TARGET_DISK" mklabel gpt
parted -s "$TARGET_DISK" mkpart "EFI" fat32 1MiB 1025MiB
parted -s "$TARGET_DISK" set 1 esp on
parted -s "$TARGET_DISK" -- mkpart "Swap" linux-swap 1025MiB 17GiB
parted -s "$TARGET_DISK" -- mkpart "Root" ext4 17GiB 100%
udevadm settle



