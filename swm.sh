#!/usr/bin/env bash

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

# Teks watermark tanpa "UNTUK:" dengan spasi pemisah antar pengulangan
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

    # Ukuran font lebih ramping (1.3% dari lebar gambar) agar tidak mengganggu detail dokumen
    local font_size=$(( width * 13 / 1000 ))
    [ "$font_size" -lt 11 ] && font_size=11

    # Hitung ukuran kanvas diagonal (2x sisi terpanjang)
    local max_dim=$(( width > height ? width : height ))
    local canvas_size=$(( max_dim * 2 ))

    # Bangun pola baris teks berulang secara dinamis
    local row_text=""
    for i in {1..8}; do
        row_text="${row_text}${FULL_WM_TEXT}"
    done

    local block_text=""
    local line_count=$(( canvas_size / (font_size * 5) ))
    [ "$line_count" -lt 8 ] && line_count=8

    for ((i=0; i<line_count; i++)); do
        if (( i % 2 == 0 )); then
            block_text="${block_text}${row_text}\n"
        else
            block_text="${block_text}          ${row_text}\n"
        fi
    done

    local overlay_tmp=$(mktemp /tmp/wm_overlay_XXXXXX.png)

    # Opasitas diturunkan (0.09 bayangan & 0.14 putih) agar sangat subtle namun tetap terbaca saat diperbesar
    magick -size "${canvas_size}x${canvas_size}" xc:none \
        -gravity center \
        -pointsize "$font_size" \
        -interline-spacing $((font_size * 2)) \
        -fill "rgba(0,0,0,0.09)" -annotate +1+1 "$block_text" \
        -fill "rgba(255,255,255,0.14)" -annotate +0+0 "$block_text" \
        -background none -rotate -30 \
        +repage \
        "$overlay_tmp"

    # Tempelkan tepat di tengah dokumen asli, hapus EXIF lama, dan sisipkan Hash ke metadata
    magick "$file" \
        -auto-orient \
        "$overlay_tmp" \
        -gravity center \
        -composite \
        -strip \
        -set comment "Protected Document | Purpose: ${PURPOSE} | Date: ${DATE_STAMP} | SHA256-ID: ${TRACKING_HASH}" \
        -quality 92 \
        "$out_file"

    rm -f "$overlay_tmp"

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
