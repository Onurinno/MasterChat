#!/usr/bin/env bash
# Geliştirme kopyasını oyunun AddOns klasörüne kopyalar. Kod değiştikten sonra çalıştırıp oyunda
# /reload yazmak yeterli.
# Intent: Repo klasörünü doğrudan AddOns'a bağlamak (junction) yerine kopyalıyoruz; repo taşınırsa
# ya da silinirse oyunda bozuk bir bağlantı kalmasın. Sadece oyunun okuduğu dosyalar gidiyor.
# Intent: Aynı eklenti hem normal oyunda (_retail_) hem WoW Forever'da (_forever_) çalışıyor ve
# her oyunun kendi AddOns klasörü var. Betik bilgisayarda kurulu olan her ikisine de kopyalıyor.
# Tek bir klasöre kurmak için: WOW_ADDONS="D:/Games/World of Warcraft/_retail_/Interface/AddOns" tools/install.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WOW_ROOT="/c/Program Files (x86)/World of Warcraft"
FLAVORS=("_retail_" "_forever_")

# Intent: TOC'taki @project-version@ yer tutucusunu yayın akışı (packager) doldurur. Elle
# kurulumda oyunda olduğu gibi görünmesin diye burada git'ten okunan sürümle değiştiriyoruz.
VERSION="$(git -C "$ROOT" describe --tags --always --dirty 2>/dev/null || echo dev)"

install_to() {
	local addons="$1"
	local target="$addons/MasterChat"
	mkdir -p "$target/Media"
	# Intent: Repodan silinen bir dosya (örneğin eski Copy.lua) oyundaki kopyada kalmasın diye
	# önce MasterChat'in kendi kod ve doku dosyaları temizleniyor. Sadece MasterChat klasörüne dokunuyor.
	rm -f "$target"/*.lua "$target"/*.xml "$target"/Media/*.tga
	# Bindings.xml: oyunun tuş atama menüsündeki "Master ClearChat" satırları; oyun onu klasörden
	# kendisi okuyor, TOC'ta listelenmiyor.
	cp "$ROOT"/*.lua "$ROOT"/Bindings.xml "$ROOT"/LICENSE "$target/"
	cp "$ROOT"/Media/*.tga "$target/Media/"
	sed "s/@project-version@/$VERSION/" "$ROOT/MasterChat.toc" > "$target/MasterChat.toc"
	echo "Installed to $target"
}

if [ -n "${WOW_ADDONS:-}" ]; then
	if [ ! -d "$WOW_ADDONS" ]; then
		echo "AddOns folder not found: $WOW_ADDONS" >&2
		exit 1
	fi
	install_to "$WOW_ADDONS"
	exit 0
fi

installed=0
for flavor in "${FLAVORS[@]}"; do
	addons="$WOW_ROOT/$flavor/Interface/AddOns"
	if [ -d "$addons" ]; then
		install_to "$addons"
		installed=$((installed + 1))
	fi
done

if [ "$installed" -eq 0 ]; then
	echo "No World of Warcraft AddOns folder found under: $WOW_ROOT" >&2
	exit 1
fi
