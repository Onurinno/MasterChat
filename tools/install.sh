#!/usr/bin/env bash
# Geliştirme kopyasını oyunun AddOns klasörüne kopyalar. Kod değiştikten sonra çalıştırıp oyunda
# /reload yazmak yeterli.
# Intent: Repo klasörünü doğrudan AddOns'a bağlamak (junction) yerine kopyalıyoruz; repo taşınırsa
# ya da silinirse oyunda bozuk bir bağlantı kalmasın. Sadece oyunun okuduğu dosyalar gidiyor.
# Farklı bir kurulum yolu için: WOW_ADDONS="D:/Games/World of Warcraft/_retail_/Interface/AddOns" tools/install.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ADDONS="${WOW_ADDONS:-/c/Program Files (x86)/World of Warcraft/_retail_/Interface/AddOns}"
TARGET="$ADDONS/ClearChat"

if [ ! -d "$ADDONS" ]; then
	echo "AddOns folder not found: $ADDONS" >&2
	exit 1
fi

mkdir -p "$TARGET/Media"
cp "$ROOT"/*.lua "$ROOT"/LICENSE "$TARGET/"
cp "$ROOT"/Media/*.tga "$TARGET/Media/"

# Intent: TOC'taki @project-version@ yer tutucusunu yayın akışı (packager) doldurur. Elle
# kurulumda oyunda olduğu gibi görünmesin diye burada git'ten okunan sürümle değiştiriyoruz.
VERSION="$(git -C "$ROOT" describe --tags --always --dirty 2>/dev/null || echo dev)"
sed "s/@project-version@/$VERSION/" "$ROOT/ClearChat.toc" > "$TARGET/ClearChat.toc"
echo "Installed to $TARGET"
