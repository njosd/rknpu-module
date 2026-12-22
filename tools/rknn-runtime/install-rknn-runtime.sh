#!/usr/bin/env bash
set -Eeuo pipefail
umask 077

readonly VERSION="2.5.0"
readonly TAG_COMMIT="2c723177a94fac65cbc036d722907ddbc91980cf"
readonly BASE_URL="https://raw.githubusercontent.com/airockchip/rknn-toolkit2/v${VERSION}"
readonly LICENSE_URL="${BASE_URL}/LICENSE"
readonly RUNTIME_URL="${BASE_URL}/rknpu2/runtime/Linux/librknn_api/aarch64/librknnrt.so"
readonly HEADER_URL="${BASE_URL}/rknpu2/runtime/Linux/librknn_api/include/rknn_api.h"
readonly RUNTIME_GIT_BLOB_SHA1="1893dd0025a39b4c466f1bdfe99d5ab88e33a5ce"
readonly RUNTIME_SIZE="8189368"
readonly HEADER_GIT_BLOB_SHA1="0cc4fce2ed7e688d9497859288ccc277469d58a5"
readonly HEADER_SIZE="36524"
readonly LICENSE_GIT_BLOB_SHA1="fea68d235d6f24667bcb09fe78c0166ae8dd1ba4"
readonly LICENSE_SIZE="7639"
readonly ACCEPT_PHRASE="ACCEPT RKNN SDK LICENSE v2.5.0"

ROOT="${RKNN_RUNTIME_ROOT:-/}"
PREFIX="${RKNN_RUNTIME_PREFIX:-/usr}"
STATE_DIR="${ROOT%/}/var/lib/rknn-runtime"
TMP_DIR=""

die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf '[rknn-runtime] %s\n' "$*"; }

cleanup() {
  [[ -z "$TMP_DIR" || ! -d "$TMP_DIR" ]] || rm -rf -- "$TMP_DIR"
}
trap cleanup EXIT

require_command() {
  command -v "$1" >/dev/null 2>&1 || die "Required command is missing: $1"
}

target_path() {
  local absolute="$1"
  printf '%s/%s' "${ROOT%/}" "${absolute#/}"
}

multiarch_triplet() {
  if command -v dpkg-architecture >/dev/null 2>&1; then
    dpkg-architecture -qDEB_HOST_MULTIARCH
  else
    printf '%s\n' "aarch64-linux-gnu"
  fi
}

fetch_file() {
  local url="$1" output="$2"
  curl --fail --location --proto '=https' --tlsv1.2 --silent --show-error "$url" --output "$output"
  [[ -s "$output" ]] || die "Downloaded file is empty: $url"
}

verify_git_blob() {
  local file="$1" expected_sha1="$2" expected_size="$3" label="$4"
  local actual_size actual_sha1
  actual_size="$(stat -c '%s' "$file")"
  [[ "$actual_size" == "$expected_size" ]] || die "$label size mismatch: expected $expected_size, got $actual_size"
  actual_sha1="$(git hash-object "$file")"
  [[ "$actual_sha1" == "$expected_sha1" ]] || die "$label Git blob identity mismatch: expected $expected_sha1, got $actual_sha1"
}

show_license_and_accept() {
  local license_file="$1" answer
  printf '\n========== RKNN SDK LICENSE v%s ==========\n' "$VERSION"
  cat "$license_file"
  printf '\n========== END RKNN SDK LICENSE ==========\n\n'
  [[ -t 0 ]] || die "License acceptance requires an interactive terminal. Run this command directly on the target device."
  printf 'To continue, type exactly: %s\n> ' "$ACCEPT_PHRASE"
  IFS= read -r answer
  [[ "$answer" == "$ACCEPT_PHRASE" ]] || die "License was not accepted; no Runtime binary was downloaded."
}

license_only() {
  require_command curl
  require_command git
  require_command stat
  TMP_DIR="$(mktemp -d)"
  fetch_file "$LICENSE_URL" "$TMP_DIR/LICENSE"
  verify_git_blob "$TMP_DIR/LICENSE" "$LICENSE_GIT_BLOB_SHA1" "$LICENSE_SIZE" "RKNN SDK LICENSE"
  cat "$TMP_DIR/LICENSE"
}

install_runtime() {
  [[ "$(uname -m)" == "aarch64" ]] || die "This installer only supports a 64-bit AArch64 target."
  [[ "$(id -u)" -eq 0 ]] || die "Run install with root privileges (for example: sudo $0 install)."
  for cmd in curl git sha256sum stat readelf nm install ldconfig dpkg-architecture; do
    require_command "$cmd"
  done

  local triplet libdir includedir docdir runtime_dst header_dst license_dst
  triplet="$(multiarch_triplet)"
  libdir="$(target_path "$PREFIX/lib/$triplet")"
  includedir="$(target_path "$PREFIX/include/rknn")"
  docdir="$(target_path "$PREFIX/share/doc/rknn-runtime-$VERSION")"
  runtime_dst="$libdir/librknnrt.so"
  header_dst="$includedir/rknn_api.h"
  license_dst="$docdir/LICENSE"

  [[ ! -e "$STATE_DIR/manifest" ]] || die "A managed Runtime installation already exists; run status/uninstall before reinstalling."
  [[ ! -e "$runtime_dst" && ! -e "$header_dst" && ! -e "$license_dst" ]] || die "A target Runtime/header/license file already exists; refusing to overwrite files not owned by this installer."

  TMP_DIR="$(mktemp -d)"
  fetch_file "$LICENSE_URL" "$TMP_DIR/LICENSE"
  verify_git_blob "$TMP_DIR/LICENSE" "$LICENSE_GIT_BLOB_SHA1" "$LICENSE_SIZE" "RKNN SDK LICENSE"
  show_license_and_accept "$TMP_DIR/LICENSE"

  log "License accepted interactively; downloading the pinned ARM64 Runtime and header."
  fetch_file "$RUNTIME_URL" "$TMP_DIR/librknnrt.so"
  fetch_file "$HEADER_URL" "$TMP_DIR/rknn_api.h"

  verify_git_blob "$TMP_DIR/librknnrt.so" "$RUNTIME_GIT_BLOB_SHA1" "$RUNTIME_SIZE" "librknnrt.so"
  verify_git_blob "$TMP_DIR/rknn_api.h" "$HEADER_GIT_BLOB_SHA1" "$HEADER_SIZE" "rknn_api.h"

  readelf -h "$TMP_DIR/librknnrt.so" | grep -Eq 'Class:[[:space:]]+ELF64' || die "Runtime is not ELF64."
  readelf -h "$TMP_DIR/librknnrt.so" | grep -Eq 'Machine:[[:space:]]+AArch64' || die "Runtime is not an AArch64 ELF."
  nm -D --defined-only "$TMP_DIR/librknnrt.so" | grep -E '[[:space:]]rknn_init' >/dev/null || die "Runtime does not export rknn_init."

  mkdir -p "$libdir" "$includedir" "$docdir" "$STATE_DIR"
  install -m 0755 "$TMP_DIR/librknnrt.so" "$runtime_dst"
  install -m 0644 "$TMP_DIR/rknn_api.h" "$header_dst"
  install -m 0644 "$TMP_DIR/LICENSE" "$license_dst"

  local runtime_sha256 header_sha256 license_sha256 accepted_at
  runtime_sha256="$(sha256sum "$runtime_dst" | awk '{print $1}')"
  header_sha256="$(sha256sum "$header_dst" | awk '{print $1}')"
  license_sha256="$(sha256sum "$license_dst" | awk '{print $1}')"
  accepted_at="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

  cat > "$STATE_DIR/manifest" <<EOF
version=$VERSION
source_repository=airockchip/rknn-toolkit2
source_tag=v$VERSION
source_commit=$TAG_COMMIT
license_git_blob_sha1=$LICENSE_GIT_BLOB_SHA1
license_size=$LICENSE_SIZE
runtime_git_blob_sha1=$RUNTIME_GIT_BLOB_SHA1
runtime_size=$RUNTIME_SIZE
runtime_sha256=$runtime_sha256
runtime_path=$runtime_dst
header_git_blob_sha1=$HEADER_GIT_BLOB_SHA1
header_size=$HEADER_SIZE
header_sha256=$header_sha256
header_path=$header_dst
license_sha256=$license_sha256
license_path=$license_dst
license_accepted_at=$accepted_at
EOF
  chmod 0600 "$STATE_DIR/manifest"
  ldconfig

  log "Installed RKNN Runtime $VERSION for AArch64."
  log "Runtime SHA256: $runtime_sha256"
  log "Header SHA256:  $header_sha256"
  log "Local state:    $STATE_DIR/manifest"
  log "This binary was installed locally only; it was not added to a Debian package or public Artifact."
}

read_manifest_value() {
  local key="$1"
  sed -n "s/^$key=//p" "$STATE_DIR/manifest" | head -n1
}

status_runtime() {
  [[ -s "$STATE_DIR/manifest" ]] || die "No user-installed Runtime manifest found."
  local runtime_path header_path expected_runtime expected_header
  runtime_path="$(read_manifest_value runtime_path)"
  header_path="$(read_manifest_value header_path)"
  expected_runtime="$(read_manifest_value runtime_sha256)"
  expected_header="$(read_manifest_value header_sha256)"
  [[ -s "$runtime_path" ]] || die "Runtime library is missing: $runtime_path"
  [[ -s "$header_path" ]] || die "Runtime header is missing: $header_path"
  [[ "$(sha256sum "$runtime_path" | awk '{print $1}')" == "$expected_runtime" ]] || die "Runtime SHA256 differs from the installation manifest."
  [[ "$(sha256sum "$header_path" | awk '{print $1}')" == "$expected_header" ]] || die "Header SHA256 differs from the installation manifest."
  cat "$STATE_DIR/manifest"
}

uninstall_runtime() {
  [[ "$(id -u)" -eq 0 ]] || die "Run uninstall with root privileges."
  [[ -s "$STATE_DIR/manifest" ]] || die "No user-installed Runtime manifest found."
  local runtime_path header_path license_path expected_runtime expected_header expected_license
  runtime_path="$(read_manifest_value runtime_path)"
  header_path="$(read_manifest_value header_path)"
  license_path="$(read_manifest_value license_path)"
  expected_runtime="$(read_manifest_value runtime_sha256)"
  expected_header="$(read_manifest_value header_sha256)"
  expected_license="$(read_manifest_value license_sha256)"

  if [[ -e "$runtime_path" ]]; then
    [[ "$(sha256sum "$runtime_path" | awk '{print $1}')" == "$expected_runtime" ]] || die "Refusing to remove Runtime: file changed since installation."
    rm -f -- "$runtime_path"
  fi
  if [[ -e "$header_path" ]]; then
    [[ "$(sha256sum "$header_path" | awk '{print $1}')" == "$expected_header" ]] || die "Refusing to remove header: file changed since installation."
    rm -f -- "$header_path"
  fi
  if [[ -e "$license_path" ]]; then
    [[ "$(sha256sum "$license_path" | awk '{print $1}')" == "$expected_license" ]] || die "Refusing to remove license: file changed since installation."
    rm -f -- "$license_path"
  fi
  rm -f -- "$STATE_DIR/manifest"
  rmdir "$STATE_DIR" 2>/dev/null || true
  ldconfig
  log "Removed the exact Runtime/header files recorded by this install manifest."
}

usage() {
  cat <<EOF
Usage: $0 <license|install|status|uninstall>

  license    Fetch and display the official license only.
  install    Display the license, require interactive acceptance, then install
             the pinned RK3566/RK3568 AArch64 Runtime and C API header.
  status     Verify the local installation against its recorded SHA256 values.
  uninstall  Remove only files that still match this install manifest.

The Runtime is not included in the NPU Debian package or public build artifacts.
EOF
}

case "${1:-}" in
  license) license_only ;;
  install) install_runtime ;;
  status) status_runtime ;;
  uninstall) uninstall_runtime ;;
  *) usage; exit 2 ;;
esac
 >/dev/null || die "Runtime does not export rknn_init."

  mkdir -p "$libdir" "$includedir" "$docdir" "$STATE_DIR"
  install -m 0755 "$TMP_DIR/librknnrt.so" "$runtime_dst"
  install -m 0644 "$TMP_DIR/rknn_api.h" "$header_dst"
  install -m 0644 "$TMP_DIR/LICENSE" "$license_dst"

  local runtime_sha256 header_sha256 license_sha256 accepted_at
  runtime_sha256="$(sha256sum "$runtime_dst" | awk '{print $1}')"
  header_sha256="$(sha256sum "$header_dst" | awk '{print $1}')"
  license_sha256="$(sha256sum "$license_dst" | awk '{print $1}')"
  accepted_at="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"

  cat > "$STATE_DIR/manifest" <<EOF
version=$VERSION
source_repository=airockchip/rknn-toolkit2
source_tag=v$VERSION
source_commit=$TAG_COMMIT
license_git_blob_sha1=$LICENSE_GIT_BLOB_SHA1
license_size=$LICENSE_SIZE
runtime_git_blob_sha1=$RUNTIME_GIT_BLOB_SHA1
runtime_size=$RUNTIME_SIZE
runtime_sha256=$runtime_sha256
runtime_path=$runtime_dst
header_git_blob_sha1=$HEADER_GIT_BLOB_SHA1
header_size=$HEADER_SIZE
header_sha256=$header_sha256
header_path=$header_dst
license_sha256=$license_sha256
license_path=$license_dst
license_accepted_at=$accepted_at
EOF
  chmod 0600 "$STATE_DIR/manifest"
  ldconfig

  log "Installed RKNN Runtime $VERSION for AArch64."
  log "Runtime SHA256: $runtime_sha256"
  log "Header SHA256:  $header_sha256"
  log "Local state:    $STATE_DIR/manifest"
  log "This binary was installed locally only; it was not added to a Debian package or public Artifact."
}

read_manifest_value() {
  local key="$1"
  sed -n "s/^$key=//p" "$STATE_DIR/manifest" | head -n1
}

status_runtime() {
  [[ -s "$STATE_DIR/manifest" ]] || die "No user-installed Runtime manifest found."
  local runtime_path header_path expected_runtime expected_header
  runtime_path="$(read_manifest_value runtime_path)"
  header_path="$(read_manifest_value header_path)"
  expected_runtime="$(read_manifest_value runtime_sha256)"
  expected_header="$(read_manifest_value header_sha256)"
  [[ -s "$runtime_path" ]] || die "Runtime library is missing: $runtime_path"
  [[ -s "$header_path" ]] || die "Runtime header is missing: $header_path"
  [[ "$(sha256sum "$runtime_path" | awk '{print $1}')" == "$expected_runtime" ]] || die "Runtime SHA256 differs from the installation manifest."
  [[ "$(sha256sum "$header_path" | awk '{print $1}')" == "$expected_header" ]] || die "Header SHA256 differs from the installation manifest."
  cat "$STATE_DIR/manifest"
}

uninstall_runtime() {
  [[ "$(id -u)" -eq 0 ]] || die "Run uninstall with root privileges."
  [[ -s "$STATE_DIR/manifest" ]] || die "No user-installed Runtime manifest found."
  local runtime_path header_path license_path expected_runtime expected_header expected_license
  runtime_path="$(read_manifest_value runtime_path)"
  header_path="$(read_manifest_value header_path)"
  license_path="$(read_manifest_value license_path)"
  expected_runtime="$(read_manifest_value runtime_sha256)"
  expected_header="$(read_manifest_value header_sha256)"
  expected_license="$(read_manifest_value license_sha256)"

  if [[ -e "$runtime_path" ]]; then
    [[ "$(sha256sum "$runtime_path" | awk '{print $1}')" == "$expected_runtime" ]] || die "Refusing to remove Runtime: file changed since installation."
    rm -f -- "$runtime_path"
  fi
  if [[ -e "$header_path" ]]; then
    [[ "$(sha256sum "$header_path" | awk '{print $1}')" == "$expected_header" ]] || die "Refusing to remove header: file changed since installation."
    rm -f -- "$header_path"
  fi
  if [[ -e "$license_path" ]]; then
    [[ "$(sha256sum "$license_path" | awk '{print $1}')" == "$expected_license" ]] || die "Refusing to remove license: file changed since installation."
    rm -f -- "$license_path"
  fi
  rm -f -- "$STATE_DIR/manifest"
  rmdir "$STATE_DIR" 2>/dev/null || true
  ldconfig
  log "Removed the exact Runtime/header files recorded by this install manifest."
}

usage() {
  cat <<EOF
Usage: $0 <license|install|status|uninstall>

  license    Fetch and display the official license only.
  install    Display the license, require interactive acceptance, then install
             the pinned RK3566/RK3568 AArch64 Runtime and C API header.
  status     Verify the local installation against its recorded SHA256 values.
  uninstall  Remove only files that still match this install manifest.

The Runtime is not included in the NPU Debian package or public build artifacts.
EOF
}

case "${1:-}" in
  license) license_only ;;
  install) install_runtime ;;
  status) status_runtime ;;
  uninstall) uninstall_runtime ;;
  *) usage; exit 2 ;;
esac
