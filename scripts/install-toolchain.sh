#!/usr/bin/env bash
# Download, SHA-256-verify, and unpack the Blood Hex toolchain
# (macOS arm64, Linux x86_64, Linux arm64, Windows x86_64):
#   - pinned Blood 0.0.29 compiler + bundled std-store from public anomalyco/blood (v0.0.29)
#   - pinned upstream pkg/{abi,ui,verify,color,gpu,motion,proto,snappy} from public anomalyco/blood
#     (e81cbcb1b714fe58b5f7105029795fb684385674), verified against pinned SHA-256 tree digests
#     (no GH_TOKEN required)
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BLOOD_VER="0.0.29"
REV="e81cbcb1b"
BLOOD_REPO="anomalyco/blood"
BLOOD_GIT_URL="${BLOOD_GIT_URL:-https://github.com/${BLOOD_REPO}.git}"
BLOOD_TAG="v${BLOOD_VER}"

# Pinned public anomalyco/blood commit + deterministic SHA-256 tree digests.
BLOOD_PKG_COMMIT="e81cbcb1b714fe58b5f7105029795fb684385674"
PKG_TREE_SHA256="60468ebf5f8766feef7713c7cc7123008f2d2da206dda6dbaae8704b4c1bb261"

WGPU_REPO="gfx-rs/wgpu-native"
WGPU_VER="v29.0.1.1"
DEST="$ROOT/.toolchain/live-${REV}"
STAMP="$DEST/.sha256"

FORCE=0
LOCAL_TARBALL=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --force) FORCE=1; shift ;;
    --tarball)
      [[ -n "${2:-}" ]] || { printf '%s\n' '--tarball requires a file' >&2; exit 2; }
      LOCAL_TARBALL="$2"; shift 2 ;;
    --print-wgpu-version)
      printf '%s\n' "$WGPU_VER"
      exit 0 ;;
    *) printf 'usage: scripts/install-toolchain.sh [--force] [--tarball FILE] [--print-wgpu-version]\n' >&2; exit 2 ;;
  esac
done

HOST_OS="$(uname -s)"
HOST_ARCH="$(uname -m)"
ARCHIVE_EXT="tar.gz"
COMPILER_DIR="$DEST/bin"
COMPILER_BIN_REL="blood"
COMPILER_SYSROOT_REL="std-store/sysroot.k2"
case "${HOST_OS}/${HOST_ARCH}" in
  Darwin/arm64)
    PLATFORM="macos-arm64"
    EXPECTED_SHA256="f9d08c66232ecf20ac9b57653e9556fd1f21e956e72cae2ba7cf829e303e7e86"
    WGPU_ZIP_NAME=""
    WGPU_SHA256=""
    ;;
  Linux/x86_64)
    PLATFORM="linux-x86_64"
    EXPECTED_SHA256="9b79537d6096747979ea1d63d92a14aacd4a041ab8e1b4c6e8e74329ab421083"
    WGPU_ZIP_NAME="wgpu-linux-x86_64-release.zip"
    WGPU_SHA256="95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a"
    ;;
  Linux/aarch64|Linux/arm64)
    PLATFORM="linux-arm64"
    EXPECTED_SHA256="7d89c373b932ae318c022644e7101fa9a2cd792ff293e76012c19abcc5b51025"
    WGPU_ZIP_NAME="wgpu-linux-aarch64-release.zip"
    WGPU_SHA256="015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a"
    ;;
  MINGW*/x86_64|MSYS*/x86_64|CYGWIN*/x86_64)
    PLATFORM="windows-x86_64"
    ARCHIVE_EXT="zip"
    # The Windows zip stores bin/blood.exe and share/blood/std-store/sysroot.k2
    # (plus root metadata) rather than a flat archive root; keep it intact under $DEST/blood.
    COMPILER_DIR="$DEST/blood"
    COMPILER_BIN_REL="bin/blood.exe"
    COMPILER_SYSROOT_REL="share/blood/std-store/sysroot.k2"
    EXPECTED_SHA256="d171ec135ccffc0ef69a218c25bcb349578775ad614adc26799cbc832d1388bb"
    WGPU_ZIP_NAME=""
    WGPU_SHA256=""
    ;;
  *)
    printf 'install-toolchain.sh: unsupported platform %s/%s (supported: Darwin/arm64, Linux/x86_64, Linux/aarch64, Windows/x86_64).\n' "$HOST_OS" "$HOST_ARCH" >&2
    exit 1
    ;;
esac
TAR_NAME="blood-${BLOOD_VER}-${PLATFORM}.${ARCHIVE_EXT}"
BLOOD_URL="https://github.com/${BLOOD_REPO}/releases/download/${BLOOD_TAG}/${TAR_NAME}"

resolve_tmp_base() {
  local base="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
  if [[ "$PLATFORM" == "windows-x86_64" ]] && command -v cygpath >/dev/null 2>&1; then
    base="$(cygpath -u "$base")"
  fi
  printf '%s\n' "$base"
}

extract_zip() {
  local archive="$1"
  local dest="$2"
  local win_tar=""
  # Git Bash ships GNU tar (no .zip support) and omits unzip; prefer built-in Windows bsdtar.
  if command -v cygpath >/dev/null 2>&1; then
    win_tar="$(cygpath -u "${WINDIR:-${SYSTEMROOT:-${SystemRoot:-C:/Windows}}}")/System32/tar.exe"
  fi
  if [[ -n "$win_tar" && -x "$win_tar" ]]; then
    "$win_tar" -xf "$(cygpath -w "$archive")" -C "$(cygpath -w "$dest")"
  elif command -v bsdtar >/dev/null 2>&1; then
    bsdtar -xf "$archive" -C "$dest"
  elif command -v unzip >/dev/null 2>&1; then
    unzip -q "$archive" -d "$dest"
  else
    printf 'install-toolchain.sh: Windows System32/tar.exe, bsdtar, or unzip is required to extract %s.\n' "$archive" >&2
    exit 1
  fi
}

verify_sha256() {
  local expected="$1"
  local file="$2"
  if [[ "$HOST_OS" == "Darwin" ]] && command -v shasum >/dev/null 2>&1; then
    printf '%s  %s\n' "$expected" "$file" | shasum -a 256 -c - >/dev/null
  elif command -v sha256sum >/dev/null 2>&1; then
    printf '%s  %s\n' "$expected" "$file" | sha256sum -c - >/dev/null
  elif command -v shasum >/dev/null 2>&1; then
    printf '%s  %s\n' "$expected" "$file" | shasum -a 256 -c - >/dev/null
  else
    printf 'install-toolchain.sh: sha256sum or shasum is required to verify %s.\n' "$file" >&2
    exit 1
  fi
}

# Deterministic SHA-256 over the sorted `<sha256>  <relpath>` manifest of regular files.
# Rejects symlinks so an archive cannot smuggle links outside the verified tree.
compute_tree_sha256() {
  local base="$1"
  shift
  (
    cd "$base"
    if [[ -n "$(LC_ALL=C find "$@" -type l -print -quit)" ]]; then
      printf 'install-toolchain.sh: unexpected symlink in %s (%s).\n' "$base" "$*" >&2
      exit 1
    fi
    local hasher=()
    if [[ "$HOST_OS" == "Darwin" ]] && command -v shasum >/dev/null 2>&1; then
      hasher=(shasum -a 256)
    elif command -v sha256sum >/dev/null 2>&1; then
      hasher=(sha256sum -b)
    elif command -v shasum >/dev/null 2>&1; then
      hasher=(shasum -a 256)
    else
      printf 'install-toolchain.sh: sha256sum or shasum is required to verify %s.\n' "$base" >&2
      exit 1
    fi
    LC_ALL=C find "$@" -type f | LC_ALL=C sort | tr '\n' '\0' \
      | xargs -0 "${hasher[@]}" \
      | tr -d '\r' \
      | sed 's/^\([0-9a-f]\{64\}\) [ *]/\1  /' \
      | "${hasher[@]}" \
      | awk '{print $1}'
  )
}

rm_tree_writable() {
  local target="$1"
  if [[ -e "$target" && ! -L "$target" && -d "$target" ]]; then
    find -P "$target" -type d -exec chmod u+w {} + 2>/dev/null || true
  fi
  rm -rf "$target"
}

install_pkg_bundle() {
  local pkg_dest="$DEST/pkg"
  local pkg_stamp="$pkg_dest/.sha256"
  local modules=(abi ui verify color gpu motion proto snappy)
  local p ready=1
  for p in "${modules[@]}"; do
    if [[ ! -f "$pkg_dest/$p/package.blood" ]]; then ready=0; fi
  done
  if [[ "$FORCE" -eq 0 && "$ready" -eq 1 && -f "$pkg_stamp" && "$(cat "$pkg_stamp")" == "$PKG_TREE_SHA256" ]]; then
    return 0
  fi
  command -v git >/dev/null 2>&1 || {
    printf 'install-toolchain.sh: git is required to fetch pinned pkg/* from %s.\n' "$BLOOD_GIT_URL" >&2
    exit 1
  }
  (
    tmp_base="$(resolve_tmp_base)"
    mkdir -p "$tmp_base"
    tmp_dl="$(mktemp -d "$tmp_base/blood-pkg.XXXXXX")"
    trap 'rm_tree_writable "$tmp_dl"' EXIT
    repo_dir="$tmp_dl/blood.git"
    unpack="$tmp_dl/unpack"
    mkdir -p "$repo_dir" "$unpack" "$pkg_dest"

    printf 'Fetching pinned pkg/* from %s (%s)...\n' "$BLOOD_GIT_URL" "${BLOOD_PKG_COMMIT:0:10}" >&2
    git -C "$repo_dir" init -q --bare
    git -C "$repo_dir" config core.autocrlf false
    git -C "$repo_dir" remote add origin "$BLOOD_GIT_URL"
    GIT_TERMINAL_PROMPT=0 git -C "$repo_dir" -c credential.helper= \
      fetch -q --depth 1 --filter=blob:none --no-tags origin "$BLOOD_PKG_COMMIT"

    GIT_TERMINAL_PROMPT=0 git -C "$repo_dir" -c credential.helper= \
      archive "$BLOOD_PKG_COMMIT" "${modules[@]/#/pkg/}" \
      | tar -x -C "$unpack"
    for p in "${modules[@]}"; do
      if [[ ! -f "$unpack/pkg/$p/package.blood" ]]; then
        printf 'install-toolchain.sh: fetched archive is missing pkg/%s/package.blood.\n' "$p" >&2
        exit 1
      fi
    done
    actual_pkg_sha="$(compute_tree_sha256 "$unpack/pkg" "${modules[@]}")"
    if [[ "$actual_pkg_sha" != "$PKG_TREE_SHA256" ]]; then
      printf 'install-toolchain.sh: pkg/* tree SHA-256 mismatch (expected %s, got %s).\n' "$PKG_TREE_SHA256" "$actual_pkg_sha" >&2
      exit 1
    fi
    rm -f "$pkg_stamp"
    for p in "${modules[@]}"; do
      rm_tree_writable "$pkg_dest/$p"
      mv "$unpack/pkg/$p" "$pkg_dest/$p"
    done
    printf '%s\n' "$PKG_TREE_SHA256" > "$pkg_stamp.tmp"
    mv -f "$pkg_stamp.tmp" "$pkg_stamp"
    printf 'Installed Blood pkg snapshot (%s) into %s\n' "$REV" "$pkg_dest" >&2
  )
}

install_wgpu_native() {
  if [[ "$HOST_OS" != "Linux" || -z "$WGPU_ZIP_NAME" ]]; then
    return 0
  fi
  if [[ "${BLOOD_HEX_SKIP_WGPU:-0}" == "1" ]]; then
    return 0
  fi
  local wgpu_dest="$ROOT/.toolchain/wgpu-native-${WGPU_VER}"
  local wgpu_stamp="$wgpu_dest/.sha256"
  if [[ "$FORCE" -eq 0 && ! -L "$wgpu_dest" \
        && -f "$wgpu_dest/include/webgpu/webgpu.h" \
        && -f "$wgpu_dest/include/webgpu/wgpu.h" \
        && ( -f "$wgpu_dest/lib/libwgpu_native.so" || -f "$wgpu_dest/lib/libwgpu_native.a" ) \
        && -f "$wgpu_stamp" && ! -L "$wgpu_stamp" && "$(cat "$wgpu_stamp")" == "$WGPU_SHA256" ]]; then
    return 0
  fi
  local wgpu_url="https://github.com/${WGPU_REPO}/releases/download/${WGPU_VER}/${WGPU_ZIP_NAME}"
  (
    tmp_base="${RUNNER_TEMP:-${TMPDIR:-/tmp}}"
    mkdir -p "$tmp_base" "$ROOT/.toolchain"
    tmp_dl="$(mktemp -d "$tmp_base/blood-wgpu.XXXXXX")"
    trap 'rm -rf "$tmp_dl" "$wgpu_dest.new"' EXIT
    zip_path="$tmp_dl/$WGPU_ZIP_NAME"
    if command -v curl >/dev/null 2>&1; then
      printf 'Downloading %s from %s (%s)...\n' "$WGPU_ZIP_NAME" "$WGPU_REPO" "$WGPU_VER" >&2
      curl -fsSL --retry 3 --retry-delay 2 "$wgpu_url" -o "$zip_path"
    elif command -v gh >/dev/null 2>&1; then
      printf 'Downloading %s from %s (%s)...\n' "$WGPU_ZIP_NAME" "$WGPU_REPO" "$WGPU_VER" >&2
      gh release download "$WGPU_VER" -R "$WGPU_REPO" -p "$WGPU_ZIP_NAME" -D "$tmp_dl"
    else
      printf 'install-toolchain.sh: curl or GitHub CLI (`gh`) is required to fetch %s.\n' "$WGPU_ZIP_NAME" >&2
      exit 1
    fi
    verify_sha256 "$WGPU_SHA256" "$zip_path"
    mkdir -p "$tmp_dl/unpack"
    if command -v unzip >/dev/null 2>&1; then
      unzip -q "$zip_path" -d "$tmp_dl/unpack"
    elif command -v bsdtar >/dev/null 2>&1; then
      bsdtar -xf "$zip_path" -C "$tmp_dl/unpack"
    else
      printf 'install-toolchain.sh: unzip or bsdtar is required to unpack %s.\n' "$WGPU_ZIP_NAME" >&2
      exit 1
    fi
    if [[ ! -f "$tmp_dl/unpack/include/webgpu/webgpu.h" \
          || ! -f "$tmp_dl/unpack/include/webgpu/wgpu.h" \
          || ( ! -f "$tmp_dl/unpack/lib/libwgpu_native.so" && ! -f "$tmp_dl/unpack/lib/libwgpu_native.a" ) ]]; then
      printf 'install-toolchain.sh: %s is missing expected include/webgpu or lib/libwgpu_native files.\n' "$WGPU_ZIP_NAME" >&2
      exit 1
    fi
    rm -f "$tmp_dl/unpack/.sha256"
    printf '%s\n' "$WGPU_SHA256" > "$tmp_dl/unpack/.sha256"
    rm -rf "$wgpu_dest.new"
    mv "$tmp_dl/unpack" "$wgpu_dest.new"
    rm -rf "$wgpu_dest"
    mv "$wgpu_dest.new" "$wgpu_dest"
  )
  printf 'Installed wgpu-native (%s) into %s\n' "$WGPU_VER" "$wgpu_dest" >&2
}

if [[ "$FORCE" -eq 0 && -x "$COMPILER_DIR/$COMPILER_BIN_REL" \
      && -s "$COMPILER_DIR/$COMPILER_SYSROOT_REL" \
      && -f "$STAMP" && "$(tr -d '\r' < "$STAMP")" == "$EXPECTED_SHA256" ]]; then
  install_pkg_bundle
  install_wgpu_native
  exit 0
fi

TMP_BASE="$(resolve_tmp_base)"
mkdir -p "$TMP_BASE" "$DEST"
TMP_DL="$(mktemp -d "$TMP_BASE/sakitype-tc.XXXXXX")"
trap 'rm_tree_writable "$TMP_DL"; rm_tree_writable "$COMPILER_DIR.new"' EXIT

TAR_PATH="$TMP_DL/$TAR_NAME"
if [[ -n "$LOCAL_TARBALL" ]]; then
  LOCAL_SRC="$LOCAL_TARBALL"
  if [[ "$PLATFORM" == "windows-x86_64" ]] && command -v cygpath >/dev/null 2>&1; then
    LOCAL_SRC="$(cygpath -u "$LOCAL_TARBALL")"
  fi
  cp "$LOCAL_SRC" "$TAR_PATH"
elif command -v curl >/dev/null 2>&1; then
  printf 'Downloading %s from %s (%s)...\n' "$TAR_NAME" "$BLOOD_REPO" "$BLOOD_TAG" >&2
  curl -fsSL --retry 3 --retry-delay 2 "$BLOOD_URL" -o "$TAR_PATH"
else
  command -v gh >/dev/null 2>&1 || {
    printf 'install-toolchain.sh: curl or GitHub CLI (`gh`) is required to fetch %s.\n' "$TAR_NAME" >&2
    exit 1
  }
  printf 'Downloading %s from %s (%s)...\n' "$TAR_NAME" "$BLOOD_REPO" "$BLOOD_TAG" >&2
  gh release download "$BLOOD_TAG" -R "$BLOOD_REPO" -p "$TAR_NAME" -D "$TMP_DL"
fi

verify_sha256 "$EXPECTED_SHA256" "$TAR_PATH"

rm_tree_writable "$COMPILER_DIR.new"
mkdir -p "$COMPILER_DIR.new"
if [[ "$ARCHIVE_EXT" == "zip" ]]; then
  extract_zip "$TAR_PATH" "$COMPILER_DIR.new"
else
  tar -xzf "$TAR_PATH" -C "$COMPILER_DIR.new"
fi
if [[ ! -x "$COMPILER_DIR.new/$COMPILER_BIN_REL" || ! -s "$COMPILER_DIR.new/$COMPILER_SYSROOT_REL" ]]; then
  printf 'install-toolchain.sh: %s is missing %s or %s at archive root.\n' "$TAR_NAME" "$COMPILER_BIN_REL" "$COMPILER_SYSROOT_REL" >&2
  exit 1
fi
if [[ "$PLATFORM" != "windows-x86_64" ]]; then
  # Blood 0.0.29 rejects group/other-writable compiler dirs when opening bundled share/ (e.g. umask 0002).
  chmod go-w "$COMPILER_DIR.new"
  chmod +x "$COMPILER_DIR.new/$COMPILER_BIN_REL"
fi
rm -f "$STAMP"
rm_tree_writable "$COMPILER_DIR"
mv "$COMPILER_DIR.new" "$COMPILER_DIR"
printf '%s\n' "$EXPECTED_SHA256" > "$STAMP.tmp"
mv -f "$STAMP.tmp" "$STAMP"

install_pkg_bundle
install_wgpu_native
printf 'Installed SakiType Blood toolchain (Blood %s, pkg %s) into %s\n' "$BLOOD_VER" "$REV" "$DEST" >&2
