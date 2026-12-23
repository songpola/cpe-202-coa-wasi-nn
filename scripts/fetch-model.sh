#!/usr/bin/env bash
# Download the MobileNet v2 OpenVINO fixture into models/ and verify checksums.
# Idempotent: files whose checksum already matches are skipped.
# Exits non-zero if a downloaded file does not match models/SHA256SUMS.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root/models"

base="https://download.01.org/openvinotoolkit/fixtures/mobilenet"

# local name -> remote name
declare -A remote=(
  [model.xml]="mobilenet.xml"
  [model.bin]="mobilenet.bin"
  [tensor.bgr]="tensor-1x224x224x3-f32.bgr"
)

while read -r sum name; do
  if [ -f "$name" ] && [ "$(sha256sum "$name" | cut -d' ' -f1)" = "$sum" ]; then
    echo "ok (already present): $name"
    continue
  fi
  echo "downloading: $name <- $base/${remote[$name]}"
  curl -fsSL -o "$name" "$base/${remote[$name]}"
done < SHA256SUMS

sha256sum -c SHA256SUMS
