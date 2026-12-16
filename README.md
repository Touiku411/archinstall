# ArchInstaller

My personal Arch Linux installation script.

## System Configuration

| 項目 | 配置 |
| --- | --- |
| Operating System | Arch Linux |
| Architecture | x86_64 |
| Boot Mode | UEFI |
| Bootloader | Limine |
| Kernel | Linux |
| Partition Table | GPT |
| File System | ext4 |
| Timezone | Asia/Taipei |
| Locale | en_US.UTF-8、zh_TW.UTF-8 |
| Default Shell | Bash |
| Network | NetworkManager |
| Audio | PipeWire + WirePlumber |
| Bluetooth | BlueZ |
| Input Method | Fcitx5 + Chewing |

## Disk Layout

| 分割區 | 容量 | 檔案系統 | 掛載點 |
| --- | --- | --- | --- |
| EFI | 1 GiB | FAT32 | /boot |
| Swap | 約 16 GiB | Linux Swap | — |
| Root | 剩餘空間 | ext4 | / |

## Hardware Support

- 自動偵測 Intel / AMD CPU 並安裝對應的 Microcode。
- 自動偵測相容的 NVIDIA GPU 並安裝 NVIDIA Open Kernel Module。
- NVIDIA DRM Mode Setting。
- 筆記型電腦背光參數配置（適用於符合條件的 NVIDIA 裝置）。

## Memory Management

- 16 GiB 磁碟 Swap。
- ZRAM 壓縮交換空間。
- ZRAM 容量為實體記憶體的 50%，最高 4 GiB。
- 使用 Zstandard（zstd）壓縮演算法。
- 優先使用 ZRAM 作為交換空間。
- 停用 Zswap。

## Pre-installed Software

| Category | Software |
| --- | --- |
| Web Browser | Firefox |
| Terminal | Kitty |
| Shell | Bash, Fish |
| Text Editor | Vim |
| System Information | Fastfetch |
| Development | Git, base-devel |
| Audio | PipeWire, WirePlumber, Pavucontrol, ALSA |
| Network | NetworkManager |
| Bluetooth | BlueZ |
| Chinese Input | Fcitx5, Chewing |
| Fonts | Noto Fonts CJK, Noto Fonts Emoji |
| System Utilities | sudo, os-prober, zram-generator |

## Localization

- 台灣時區（Asia/Taipei）。
- 英文系統介面。
- 繁體中文 UTF-8 語系支援。
- 中文字型與 Emoji 顯示支援。
- 新酷音中文輸入法。
- US 鍵盤配置。
- 使用 Reflector 選擇tw高速套件鏡像站。

## Installation

```bash
git clone https://github.com/Touiku411/archinstall.git
cd archinstall
chmod +x main.sh
sudo ./main.sh
```
> Your data will be lost after installation。

## Desktop Environment
- No desktop
