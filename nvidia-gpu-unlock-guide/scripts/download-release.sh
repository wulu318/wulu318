#!/usr/bin/env bash
set -euo pipefail

version="v2.2.1"
destination="${1:-./vendor/nv-uefi-unlocker-${version}}"
base_url="https://github.com/physicsdolphin/nv-uefi-unlocker/releases/download/${version}"

mkdir -p "$destination"

fetch_verified() {
    local name="$1"
    local expected="$2"
    local target="$destination/$name"

    if [[ -f "$target" ]] && [[ "$(sha256sum "$target" | awk '{print $1}')" == "$expected" ]]; then
        printf 'OK (cached) %s\n' "$name"
        return 0
    fi

    rm -f "$target" "$target.part"
    printf 'Downloading %s\n' "$name"
    curl --fail --location --retry 3 --output "$target.part" "$base_url/$name"
    local actual
    actual="$(sha256sum "$target.part" | awk '{print $1}')"
    if [[ "$actual" != "$expected" ]]; then
        rm -f "$target.part"
        printf 'SHA-256 mismatch for %s: expected %s, got %s\n' "$name" "$expected" "$actual" >&2
        return 1
    fi
    mv "$target.part" "$target"
    printf 'OK %s\n' "$name"
}

fetch_verified "SHA256SUMS.2.2.1" "3aa96f932867246db34514f9fa5e9701c8d15208d7dfdd4d6b1e7ae53a459205"
cp "$destination/SHA256SUMS.2.2.1" "$destination/SHA256SUMS.txt"

fetch_verified "nv-uefi-unlocker-v2.2.1.zip" "581fb4106a884c38f5a3b5049dab4aef88f32c3c396c35744068806eac19584e"
fetch_verified "ssdiag-x86_64-windows-0.8.24.exe" "38efa4da231ebbd38c39fd0c4a79857f1b1a3b18f0484a58ec39ddb69ccd32de"
fetch_verified "BOOTX64.EFI.2.2.1" "3aa2b2c36b2bcc51af8053718df68d5c696b4e7dcad472bd661d72e83deba976"
fetch_verified "BOOTX64.EFI.readonly.2.2.1" "f3d3c1d188ee1b7364423d88b5eee3331665fe0df9e7c5b24f12059f2b959573"
fetch_verified "falcgen-x86_64-windows-0.3.1.exe" "836fbf492d707e1cbb2e01045f50d6ec814430cd234f431cdc982213dc449634"
fetch_verified "falcgen-x86_64-linux-0.3.1" "4f97a58b66b8b5a4da03f04221269b779b7be1d16e63a1e48828f11e5f4ea74b"
fetch_verified "make-secureboot-cert.ps1" "33d23673607d7d597c6973823908c19a9f0e2f17965c96268677d7aeffe7b526"
fetch_verified "make-secureboot-cert.sh" "de59cdcb7d9769850943e80526cea29e359858ada731ce1944ca28b83c474a33"

release_dir="$destination/release"
rm -rf "$release_dir"
mkdir -p "$release_dir"
unzip -q "$destination/nv-uefi-unlocker-v2.2.1.zip" -d "$release_dir"
printf 'Pinned release %s verified and extracted to %s\n' "$version" "$release_dir"
