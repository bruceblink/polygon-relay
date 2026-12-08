#!/usr/bin/env bash
# Install the pinned official Linux editor and optional export templates.
set -euo pipefail

version=4.7.2
tag="$version-stable"
editor_name="Godot_v${tag}_linux.x86_64"
editor_archive="${editor_name}.zip"
template_archive="Godot_v${tag}_export_templates.tpz"
editor_sha=cadd3204e728a35d3f13adb7fd0d7902636b79f6b95c40c265eb73b6c35329e4
template_sha=f298490b8d44d934be425a5a65a51bf15f422428b229a06a6e11d9ffea248011
base_url="https://github.com/godotengine/godot-builds/releases/download/$tag"
cache_dir="$HOME/.cache/polygon-relay/godot"
install_dir="${RUNNER_TEMP:?}/polygon-relay-godot"
mkdir -p "$install_dir"

download_verified() {
    local archive="$1" sha="$2" dir="$3"
    mkdir -p "$dir"
    local target="$dir/$archive"
    if [[ -f "$target" ]] && ! printf '%s  %s\n' "$sha" "$target" | sha256sum --check --status; then
        rm -f "$target"
    fi
    if [[ ! -f "$target" ]]; then
        curl --fail --location --retry 3 --retry-all-errors --connect-timeout 15 --max-time 600 \
            "$base_url/$archive" --output "$target.part"
        printf '%s  %s\n' "$sha" "$target.part" | sha256sum --check
        mv "$target.part" "$target"
    fi
    printf '%s  %s\n' "$sha" "$target" | sha256sum --check
}

download_verified "$editor_archive" "$editor_sha" "$cache_dir/editor"
unzip -oq "$cache_dir/editor/$editor_archive" -d "$install_dir"
godot="$install_dir/$editor_name"
chmod +x "$godot"
actual="$("$godot" --version)"
echo "$actual"
case "$actual" in
    "$version.stable"*) ;;
    *) echo "Unexpected Godot version: $actual" >&2; exit 1 ;;
esac
printf 'GODOT=%s\n' "$godot" >> "${GITHUB_ENV:?}"

if [[ "${1:-}" == "--templates" ]]; then
    download_verified "$template_archive" "$template_sha" "$cache_dir/templates"
    template_tmp="$(mktemp -d "$install_dir/templates.XXXXXX")"
    unzip -q "$cache_dir/templates/$template_archive" -d "$template_tmp"
    template_dir="${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version.stable"
    test -f "$template_tmp/templates/version.txt"
    test "$(tr -d '\r\n' < "$template_tmp/templates/version.txt")" = "$version.stable"
    mkdir -p "$template_dir"
    cp -a "$template_tmp/templates/." "$template_dir/"
    rm -rf "$template_tmp"
fi
