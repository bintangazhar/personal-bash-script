#!/usr/bin/env bash

# Konfigurasi default
WATERMARK_TEXT="${2:-© Bintang}"
OPACITY="0.45"        # 0.1 (sangat samar) - 1.0 (solid)
QUALITY="92"          # Kualitas kompresi JPG output

# Cek apakah ImageMagick terpasang
if ! command -v magick &> /dev/null; then
    echo "Error: ImageMagick (magick) tidak ditemukan."
    exit 1
fi

# Cek argumen input
if [ -z "$1" ]; then
    echo "Penggunaan:"
    echo "  Satu file  : ./watermark.sh foto.jpg \"© Teks Anda\""
    echo "  Satu folder: ./watermark.sh /path/ke/folder \"© Teks Anda\""
    exit 1
fi

INPUT="$1"

# Buat postfix nama file yang aman (hapus simbol aneh & ubah spasi jadi underscore)
SAFE_POSTFIX=$(echo "$WATERMARK_TEXT" | sed 's/[^a-zA-Z0-9 _-]//g' | xargs | tr ' ' '_')
# Fallback jika teks watermark hanya berisi simbol
[ -z "$SAFE_POSTFIX" ] && SAFE_POSTFIX="watermarked"

process_image() {
    local file="$1"
    local dir=$(dirname "$file")
    local filename=$(basename "$file")
    local name="${filename%.*}"

    # Lewati file jika sudah memiliki postfix watermark agar tidak diproses ulang saat batch folder
    if [[ "$name" == *"_${SAFE_POSTFIX}" ]]; then
        return
    fi

    local out_file="${dir}/${name}_${SAFE_POSTFIX}.jpg"

    # Ambil lebar gambar untuk menghitung ukuran font proporsional (2% dari lebar)
    local width=$(magick identify -format "%w" "$file" 2>/dev/null)
    if [ -z "$width" ]; then
        echo "Melewati (bukan gambar valid): $file"
        return
    fi

    local font_size=$(( width * 2 / 100 ))
    [ "$font_size" -lt 16 ] && font_size=16

    local margin=$(( width * 2 / 100 ))
    [ "$margin" -lt 20 ] && margin=20

    # Tambahkan teks dengan efek bayangan tipis agar terbaca di background terang/gelap
    magick "$file" \
        -auto-orient \
        -gravity southeast \
        -pointsize "$font_size" \
        -fill "rgba(0,0,0,0.35)" \
        -annotate +$((margin - 2))+$((margin - 2)) "$WATERMARK_TEXT" \
        -fill "rgba(255,255,255,$OPACITY)" \
        -annotate +${margin}+${margin} "$WATERMARK_TEXT" \
        -quality "$QUALITY" \
        "$out_file"

    echo "Selesai: $out_file"
}

# Cek apakah input berupa file atau direktori
if [ -f "$INPUT" ]; then
    process_image "$INPUT"
elif [ -d "$INPUT" ]; then
    shopt -s nullglob nocaseglob
    for img in "$INPUT"/*.{jpg,jpeg,png,heic,webp}; do
        process_image "$img"
    done
else
    echo "Error: File atau folder '$INPUT' tidak ditemukan."
    exit 1
fi
