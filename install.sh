#!/usr/bin/env bash

TARGET_DIR="$HOME/.local/bin"

if [ -z "$1" ]; then
    echo "Penggunaan: ./install.sh nama_skrip.sh"
    echo "Contoh    : ./install.sh secure_wm.sh"
    exit 1
fi

SOURCE_FILE="$1"

if [ ! -f "$SOURCE_FILE" ]; then
    echo "Error: File '$SOURCE_FILE' tidak ditemukan."
    exit 1
fi

# Buat direktori ~/.local/bin jika belum ada
mkdir -p "$TARGET_DIR"

# Ambil nama file tanpa path dan hapus ekstensi .sh
FILENAME=$(basename "$SOURCE_FILE")
CMD_NAME="${FILENAME%.sh}"
DEST_FILE="$TARGET_DIR/$CMD_NAME"

# Salin file dan beri izin eksekusi
cp "$SOURCE_FILE" "$DEST_FILE"
chmod +x "$DEST_FILE"

echo "Berhasil terpasang: $DEST_FILE"
echo "Sekarang Anda bisa langsung mengetik '$CMD_NAME' dari folder mana saja."

# Cek apakah ~/.local/bin sudah terdaftar di PATH
if [[ ":$PATH:" != *":$TARGET_DIR:"* ]]; then
    echo ""
    echo "Catatan: '$TARGET_DIR' belum ada di PATH Anda."
    echo "Jalankan perintah berikut sekali saja di Fish shell agar perintah dikenali:"
    echo "  fish_add_path ~/.local/bin"
fi

