#!/usr/bin/env bash

# Cek ImageMagick & sha256sum
if ! command -v magick &> /dev/null || ! command -v sha256sum &> /dev/null; then
    echo "Error: Pastikan 'magick' (ImageMagick) dan 'sha256sum' sudah terpasang."
    exit 1
fi

if [ -z "$1" ]; then
    echo "Penggunaan:"
    echo "  ./secure_wm.sh ktp.jpg \"VERIFIKASI BANK XYZ\""
    exit 1
fi

INPUT="$1"
PURPOSE="${2:-DOKUMEN PRIBADI}"
DATE_STAMP=$(date +"%Y-%m-%d %H:%M")

# Buat ID Pelacak Unik (12 karakter awal dari SHA-256)
TRACKING_HASH=$(echo -n "${PURPOSE}-${DATE_STAMP}-${RANDOM}" | sha256sum | cut -c1-12 | tr '[:lower:]' '[:upper:]')

# Format teks yang akan dicetak berulang di atas dokumen
FULL_WM_TEXT="UNTUK: ${PURPOSE} • ${DATE_STAMP} • ID:${TRACKING_HASH}"

# Buat postfix nama file yang aman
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

    # Ambil dimensi gambar
    local width=$(magick identify -format "%w" "$file" 2>/dev/null)
    local height=$(magick identify -format "%h" "$file" 2>/dev/null)

    if [ -z "$width" ]; then
        echo "Melewati (bukan gambar valid): $file"
        return
    fi

    # Ukuran font proporsional (1.6% dari lebar gambar agar halus dan tidak memblokir teks KTP)
    local font_size=$(( width * 16 / 1000 ))
    [ "$font_size" -lt 12 ] && font_size=12

    # Buat tile pattern transparan berisi teks miring -30 derajat
    # Menggunakan teks ganda (hitam tipis + putih tipis) agar terbaca di area terang maupun gelap
    local tile_tmp=$(mktemp /tmp/wm_tile_XXXXXX.png)

    magick -size $((font_size * 28))x$((font_size * 8)) xc:none \
        -gravity center \
        -pointsize "$font_size" \
        -fill "rgba(0,0,0,0.14)" -annotate -30x-30+1+1 "$FULL_WM_TEXT" \
        -fill "rgba(255,255,255,0.22)" -annotate -30x-30+0+0 "$FULL_WM_TEXT" \
        "$tile_tmp"

    # Gabungkan pattern ke dokumen, hapus EXIF lama (-strip), dan tanamkan Hash ke metadata Comment
    magick "$file" \
        -auto-orient \
        \( -size "${width}x${height}" tile:"$tile_tmp" \) \
        -composite \
        -strip \
        -set comment "Protected Document | Purpose: ${PURPOSE} | Date: ${DATE_STAMP} | SHA256-ID: ${TRACKING_HASH}" \
        -quality 92 \
        "$out_file"

    rm -f "$tile_tmp"

    echo "------------------------------------------------"
    echo "File Aman  : $out_file"
    echo "Tujuan     : $PURPOSE"
    echo "Tracking ID: $TRACKING_HASH (Tersimpan di visual & metadata)"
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

