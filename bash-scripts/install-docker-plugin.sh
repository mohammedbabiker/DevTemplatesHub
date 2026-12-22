#!/usr/bin/env sh
set -eu

# Defaults (override via env vars or flags)
COMPOSE_VERSION="${COMPOSE_VERSION:-latest}"   # e.g. v5.6.1 or latest
BUILDX_VERSION="${BUILDX_VERSION:-latest}"     # e.g. v0.39.1 or latest
SCOPE="${SCOPE:-user}"                         # system | user

usage() {
  cat <<'EOF'
Usage: install-docker-plugins.sh [--user|--system] [--compose-version TAG] [--buildx-version TAG]

Options:
  --system            Install to /usr/local/lib/docker/cli-plugins (default, uses sudo if needed)
  --user              Install to ${DOCKER_CONFIG:-$HOME/.docker}/cli-plugins
  --compose-version   Pin Docker Compose release tag (e.g. v5.6.1) or 'latest'
  --buildx-version    Pin Docker Buildx release tag (e.g. v0.39.1) or 'latest'
EOF
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --user) SCOPE="user"; shift ;;
    --system) SCOPE="system"; shift ;;
    --compose-version) COMPOSE_VERSION="$2"; shift 2 ;;
    --buildx-version) BUILDX_VERSION="$2"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage; exit 1 ;;
  esac
done

need_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "Error: required command '$1' not found." >&2
    exit 1
  fi
}

need_cmd curl
need_cmd uname
need_cmd mktemp

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
ARCH="$(uname -m)"

case "$ARCH" in
  x86_64|amd64)
    COMPOSE_ARCH="x86_64"
    BUILDX_ARCH="amd64"
    ;;
  aarch64|arm64)
    COMPOSE_ARCH="aarch64"
    BUILDX_ARCH="arm64"
    ;;
  *)
    echo "Error: unsupported architecture '$ARCH'." >&2
    exit 1
    ;;
esac

case "$OS" in
  linux|darwin) ;;
  *)
    echo "Error: unsupported OS '$OS'." >&2
    exit 1
    ;;
esac

if [ "$SCOPE" = "user" ]; then
  PLUGIN_DIR="${DOCKER_CONFIG:-$HOME/.docker}/cli-plugins"
  SUDO=""
else
  PLUGIN_DIR="/usr/local/lib/docker/cli-plugins"
  if [ "$(id -u)" -ne 0 ] && command -v sudo >/dev/null 2>&1; then
    SUDO="sudo"
  else
    SUDO=""
  fi
fi

resolve_tag() {
  repo="$1"
  requested="$2"
  if [ "$requested" != "latest" ]; then
    printf '%s\n' "$requested"
    return 0
  fi

  # Resolve latest release tag from GitHub redirect without external JSON parsers
  effective_url="$(curl -fsSL -o /dev/null -w '%{url_effective}' "https://github.com/${repo}/releases/latest")"
  tag="${effective_url##*/}"
  if [ -z "$tag" ] || [ "$tag" = "latest" ]; then
    echo "Error: could not resolve latest release tag for ${repo}." >&2
    exit 1
  fi
  printf '%s\n' "$tag"
}

verify_sha256_if_available() {
  file_path="$1"
  checksum_url="$2"
  tmp_sum="$(mktemp)"

  if curl -fsSL "$checksum_url" -o "$tmp_sum" 2>/dev/null; then
    expected="$(awk '{print $1}' "$tmp_sum" | tr -d '[:space:]')"
    if [ -n "$expected" ]; then
      if command -v sha256sum >/dev/null 2>&1; then
        actual="$(sha256sum "$file_path" | awk '{print $1}')"
      elif command -v shasum >/dev/null 2>&1; then
        actual="$(shasum -a 256 "$file_path" | awk '{print $1}')"
      else
        actual=""
      fi
      if [ -n "$actual" ] && [ "$actual" != "$expected" ]; then
        echo "Error: SHA-256 mismatch for $file_path" >&2
        rm -f "$tmp_sum"
        exit 1
      fi
    fi
  fi
  rm -f "$tmp_sum"
}

TMP_DIR="$(mktemp -d)"
cleanup() { rm -rf "$TMP_DIR"; }
trap cleanup EXIT INT TERM

$SUDO mkdir -p "$PLUGIN_DIR"

# 1. Install Docker Compose plugin
COMPOSE_TAG="$(resolve_tag "docker/compose" "$COMPOSE_VERSION")"
COMPOSE_ASSET="docker-compose-${OS}-${COMPOSE_ARCH}"
COMPOSE_URL="https://github.com/docker/compose/releases/download/${COMPOSE_TAG}/${COMPOSE_ASSET}"
echo "Installing docker-compose (${COMPOSE_TAG}) -> ${PLUGIN_DIR}/docker-compose"
curl -fsSL "$COMPOSE_URL" -o "${TMP_DIR}/docker-compose"
verify_sha256_if_available "${TMP_DIR}/docker-compose" "${COMPOSE_URL}.sha256"
chmod +x "${TMP_DIR}/docker-compose"
$SUDO install -m 0755 "${TMP_DIR}/docker-compose" "${PLUGIN_DIR}/docker-compose"

# 2. Install Docker Buildx plugin
BUILDX_TAG="$(resolve_tag "docker/buildx" "$BUILDX_VERSION")"
BUILDX_ASSET="buildx-${BUILDX_TAG}.${OS}-${BUILDX_ARCH}"
BUILDX_URL="https://github.com/docker/buildx/releases/download/${BUILDX_TAG}/${BUILDX_ASSET}"
echo "Installing docker-buildx (${BUILDX_TAG}) -> ${PLUGIN_DIR}/docker-buildx"
curl -fsSL "$BUILDX_URL" -o "${TMP_DIR}/docker-buildx"
chmod +x "${TMP_DIR}/docker-buildx"
$SUDO install -m 0755 "${TMP_DIR}/docker-buildx" "${PLUGIN_DIR}/docker-buildx"

echo "Done. Verifying plugins:"
docker compose version
docker buildx version
