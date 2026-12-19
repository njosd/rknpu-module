#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="${RKNN_RUNTIME_ROOT:-/}"
PREFIX="${RKNN_RUNTIME_PREFIX:-/usr}"
STATE_DIR="${ROOT%/}/var/lib/rknn-runtime"
SOURCE_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
MODEL="${1:?Pass a user-authorized RKNN model path}"

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
require_command() { command -v "$1" >/dev/null 2>&1 || die "Required command is missing: $1"; }
target_path() { printf '%s/%s' "${ROOT%/}" "${1#/}"; }
read_manifest_value() { sed -n "s/^$1=//p" "$STATE_DIR/manifest" | head -n1; }

[[ "$(uname -m)" == "aarch64" ]] || die "This C API smoke test must run on a 64-bit AArch64 target."
[[ -r "$MODEL" && -f "$MODEL" ]] || die "User-authorized RKNN model is not a readable regular file: $MODEL"
[[ -s "$STATE_DIR/manifest" ]] || die "No managed RKNN Runtime installation found; run the installer first."

for cmd in cc sha256sum mktemp; do require_command "$cmd"; done

runtime_path="$(read_manifest_value runtime_path)"
header_path="$(read_manifest_value header_path)"
expected_runtime_sha256="$(read_manifest_value runtime_sha256)"
expected_header_sha256="$(read_manifest_value header_sha256)"
[[ -s "$runtime_path" && -s "$header_path" ]] || die "Installed Runtime library or API header is missing."
[[ "$expected_runtime_sha256" =~ ^[0-9a-f]{64}$ && "$expected_header_sha256" =~ ^[0-9a-f]{64}$ ]] || die "Runtime installation manifest has invalid SHA256 values."
[[ "$(sha256sum "$runtime_path" | awk '{print $1}')" == "$expected_runtime_sha256" ]] || die "Installed Runtime SHA256 differs from its manifest."
[[ "$(sha256sum "$header_path" | awk '{print $1}')" == "$expected_header_sha256" ]] || die "Installed Runtime header SHA256 differs from its manifest."

TMP_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_DIR"' EXIT

runtime_libdir="$(dirname -- "$runtime_path")"
header_dir="$(dirname -- "$header_path")"
require_command readelf
readelf -h "$runtime_path" | grep -Eq 'Class:[[:space:]]+ELF64' || die "Runtime is not ELF64."
readelf -h "$runtime_path" | grep -Eq 'Machine:[[:space:]]+AArch64' || die "Runtime is not AArch64."

cc -std=c11 -Wall -Wextra -Werror \
  -I"$header_dir" \
  "$SOURCE_DIR/rknn-runtime-smoke.c" \
  -L"$runtime_libdir" -Wl,-rpath,"$runtime_libdir" -lrknnrt \
  -o "$TMP_DIR/rknn-runtime-smoke"

"$TMP_DIR/rknn-runtime-smoke" "$MODEL"
