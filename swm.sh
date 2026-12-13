#!/usr/bin/env bash

# ==========================================
# KONFIGURASI OPASITAS (0.01 - 1.0)
# ==========================================
TEXT_OPACITY="0.07"     # Semakin kecil semakin samar (0.07 = 7%)
SHADOW_OPACITY="0.05"   # Bayangan tipis agar tetap terbaca di latar putih/terang
# ==========================================

if ! command -v magick &> /dev/null || ! command -v sha256sum &> /dev/null; then
    echo "Error: Pastikan 'magick' (ImageMagick) dan 'sha256sum' sudah terpasang."
    exit 1
fi

if [ -z "$1" ]; then
    echo "Penggunaan:"
    echo "  secure_wm ktp.jpg \"VERIFIKASI BANK XYZ\""
    exit 1
fi

INPUT="$1"
PURPOSE="${2:-DOKUMEN PRIBADI}"
DATE_STAMP=$(date +"%Y-%m-%d %H:%M")

# Buat ID Pelacak Unik (12 karakter awal dari SHA-256)
TRACKING_HASH=$(echo -n "${PURPOSE}-${DATE_STAMP}-${RANDOM}" | sha256sum | cut -c1-12 | tr '[:lower:]' '[:upper:]')

# Teks watermark bersih tanpa "UNTUK:"
FULL_WM_TEXT="${PURPOSE} • ${DATE_STAMP} • ID:${TRACKING_HASH}      "

SAFE_POSTFIX=$(echo "$PURPOSE" | sed 's/[^a-zA-Z0-9 _-]//g' | xargs | tr ' ' '_')
[ -z "$SAFE_POSTFIX" ] && SAFE_POSTFIX="secured"

process_doc() {
    local file="$1"
    local dir=$(dirname "$file")
    local filename=$(basename "$file")
    local name="${filename%.*}"

    if [[ "$name" == *"_${SAFE_POSTFIX}" ]]; then
        return
    fi

    local out_file="${dir}/${name}_${SAFE_POSTFIX}.jpg"

    # Ambil dimensi asli setelah auto-orient
    local dims=$(magick "$file" -auto-orient -format "%w %h" info: 2>/dev/null)
    local width=$(echo "$dims" | awk '{print $1}')
    local height=$(echo "$dims" | awk '{print $2}')

    if [ -z "$width" ]; then
        echo "Melewati (bukan gambar valid): $file"
        return
    fi

    # Ukuran font ramping (1.3% dari lebar gambar)
    local font_size=$(( width * 13 / 1000 ))
    [ "$font_size" -lt 11 ] && font_size=11

    # Hitung estimasi lebar teks untuk menentukan panjang baris
    local char_count=${#FULL_WM_TEXT}
    local text_pixel_width=$(( char_count * font_size * 55 / 100 ))
    [ "$text_pixel_width" -lt 100 ] && text_pixel_width=100

    # Buat 1 baris penuh yang melebihi diagonal gambar (1.5x lebar gambar)
    local repeat_x=$(( (width * 15 / 10) / text_pixel_width + 2 ))
    local row_text=""
    for ((i=0; i<repeat_x; i++)); do
        row_text="${row_text}${FULL_WM_TEXT}"
    done

    # Hitung jumlah baris vertikal yang dibutuhkan
    local line_step=$(( font_size * 5 ))
    local repeat_y=$(( (height + width) / line_step + 2 ))

    # Bangun argumen draw dalam satu kali eksekusi
    local draw_cmds=()
    local start_y=$(( -width / 2 ))

    for ((i=0; i<repeat_y; i++)); do
        local y_pos=$(( start_y + i * line_step ))
        local x_offset=$(( (i % 2) * (text_pixel_width / 2) - (width / 4) ))

        # Bayangan ultra-tipis
        draw_cmds+=(-fill "rgba(0,0,0,$SHADOW_OPACITY)" -annotate "-30x-30+$((x_offset + 1))+$((y_pos + 1))" "$row_text")
        # Teks utama ultra-subtle
        draw_cmds+=(-fill "rgba(255,255,255,$TEXT_OPACITY)" -annotate "-30x-30+${x_offset}+${y_pos}" "$row_text")
    done

    # Eksekusi semua dalam satu perintah magick
    magick "$file" \
        -auto-orient \
        -gravity northwest \
        -pointsize "$font_size" \
        "${draw_cmds[@]}" \
        -strip \
        -set comment "Protected Document | Purpose: ${PURPOSE} | Date: ${DATE_STAMP} | SHA256-ID: ${TRACKING_HASH}" \
        -quality 92 \
        "$out_file"

    echo "------------------------------------------------"
    echo "File Aman  : $out_file"
    echo "Tujuan     : $PURPOSE"
    echo "Tracking ID: $TRACKING_HASH"
    echo "------------------------------------------------"
}

if [ -f "$INPUT" ]; then
    process_doc "$INPUT"
elif [ -d "$INPUT" ]; then
    shopt -s nullglob nocaseglob
    for img in "$INPUT"/*.{jpg,jpeg,png,heic,webp}; do
        process_doc "$img"
    done
else
    echo "Error: File atau folder '$INPUT' tidak ditemukan."
    exit 1
fi
