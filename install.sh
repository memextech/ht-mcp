#!/bin/bash

# Install script for ht-mcp
# Usage: curl -fsSL https://raw.githubusercontent.com/memextech/ht-mcp/main/install.sh | bash
#   Pin a version:  HT_MCP_VERSION=v0.1.3 bash install.sh
#   Custom dir:     INSTALL_DIR="$HOME/.local/bin" bash install.sh

set -euo pipefail

# Configuration
BINARY_NAME="ht-mcp"
GITHUB_REPO="memextech/ht-mcp"
VERSION="${HT_MCP_VERSION:-latest}"
INSTALL_DIR="${INSTALL_DIR:-/usr/local/bin}"
if [ "$VERSION" = "latest" ]; then
    BASE_URL="https://github.com/$GITHUB_REPO/releases/latest/download"
else
    BASE_URL="https://github.com/$GITHUB_REPO/releases/download/$VERSION"
fi

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Logging functions
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Detect platform
detect_platform() {
    local os="$(uname -s)"
    local arch="$(uname -m)"
    
    case "$os" in
        Linux*)
            case "$arch" in
                x86_64) echo "x86_64-unknown-linux-gnu" ;;
                arm64|aarch64) echo "aarch64-unknown-linux-gnu" ;;
                *) log_error "Unsupported architecture: $arch"; exit 1 ;;
            esac
            ;;
        Darwin*)
            case "$arch" in
                x86_64) echo "x86_64-apple-darwin" ;;
                arm64|aarch64) echo "aarch64-apple-darwin" ;;
                *) log_error "Unsupported architecture: $arch"; exit 1 ;;
            esac
            ;;
        CYGWIN*|MINGW*|MSYS*)
            echo "x86_64-pc-windows-msvc.exe"
            ;;
        *)
            log_error "Unsupported OS: $os"
            exit 1
            ;;
    esac
}

# Check if binary exists
check_binary_exists() {
    if command -v "$BINARY_NAME" >/dev/null 2>&1; then
        local current_version
        current_version=$("$BINARY_NAME" --version 2>/dev/null | head -n1 || echo "unknown")
        log_warn "$BINARY_NAME is already installed: $current_version"
        local response=""
        if [ -r /dev/tty ]; then
            printf "Do you want to overwrite it? [y/N] "
            read -r response < /dev/tty || true
        fi
        case "$response" in
            [yY][eE][sS]|[yY]) 
                log_info "Proceeding with installation..."
                ;;
            *)
                log_info "Installation cancelled."
                exit 0
                ;;
        esac
    fi
}

download() {
    if command -v curl >/dev/null 2>&1; then
        curl -fsSL --proto '=https' --tlsv1.2 "$1" -o "$2"
    elif command -v wget >/dev/null 2>&1; then
        wget -q --https-only "$1" -O "$2"
    else
        log_error "Neither curl nor wget found. Please install one of them."
        exit 1
    fi
}

sha256_of() {
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$1" | awk '{print $1}'
    elif command -v shasum >/dev/null 2>&1; then
        shasum -a 256 "$1" | awk '{print $1}'
    else
        log_error "Neither sha256sum nor shasum found; cannot verify download."
        exit 1
    fi
}

# Download, verify and install
install_binary() {
    local platform="$1"
    local asset="$BINARY_NAME-$platform"
    TMP_DIR=$(mktemp -d)
    trap 'rm -rf "$TMP_DIR"' EXIT
    local tmp_file="$TMP_DIR/$asset"

    log_info "Downloading $asset ($VERSION)..."
    download "$BASE_URL/$asset" "$tmp_file"
    download "$BASE_URL/$asset.sha256" "$tmp_file.sha256"

    local expected actual
    expected=$(awk '{print $1}' "$tmp_file.sha256")
    actual=$(sha256_of "$tmp_file")
    if [ -z "$expected" ] || [ "$expected" != "$actual" ]; then
        log_error "Checksum mismatch for $asset (expected '$expected', got '$actual'). Aborting."
        exit 1
    fi
    log_info "Checksum verified."

    chmod +x "$tmp_file"

    if [ -w "$INSTALL_DIR" ]; then
        mv "$tmp_file" "$INSTALL_DIR/$BINARY_NAME"
    else
        log_info "Installing to $INSTALL_DIR (requires sudo)..."
        sudo mv "$tmp_file" "$INSTALL_DIR/$BINARY_NAME"
    fi

    log_info "✅ $BINARY_NAME installed to $INSTALL_DIR/$BINARY_NAME"
    log_info "Run '$BINARY_NAME --help' to get started."
}

# Verify installation
verify_installation() {
    if command -v "$BINARY_NAME" >/dev/null 2>&1; then
        local version
        version=$("$BINARY_NAME" --version 2>/dev/null | head -n1 || echo "unknown")
        log_info "Installed version: $version"
    else
        log_warn "$BINARY_NAME installed, but $INSTALL_DIR is not in your PATH."
    fi
}

# Main installation flow
main() {
    log_info "Installing $BINARY_NAME..."
    
    # Check for existing installation
    check_binary_exists
    
    # Detect platform
    local platform
    platform=$(detect_platform)
    log_info "Detected platform: $platform"
    
    # Install
    install_binary "$platform"
    
    # Verify
    verify_installation
}

# Run main function
main "$@"