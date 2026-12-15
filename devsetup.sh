#!/usr/bin/env bash

set -euo pipefail

# -----------------------------------------------------------------------------
# Colors
# -----------------------------------------------------------------------------
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[0;33m'
NC='\033[0m' # reset

# -----------------------------------------------------------------------------
# 1. Flag parsing — MUST happen before anything uses DRY_RUN / MODE
# -----------------------------------------------------------------------------
DRY_RUN=false
MODE="full"

while [[ $# -gt 0 ]]; do
    case $1 in
        --dry-run) DRY_RUN=true; shift ;;
        --minimal) MODE="minimal"; shift ;;
        --full) MODE="full"; shift ;;
        *) echo "Unknown flag: $1"; exit 1 ;;
    esac
done

# -----------------------------------------------------------------------------
# 2. OS / package manager detection
# -----------------------------------------------------------------------------
if command -v apt-get &>/dev/null; then
  PKG_MANAGER="apt-get"
elif command -v dnf &>/dev/null; then
  PKG_MANAGER="dnf"
elif command -v brew &>/dev/null; then
  PKG_MANAGER="brew"
else
  echo "No supported package manager found. Exiting."
  exit 1
fi

# -----------------------------------------------------------------------------
# 3. Tool list — branches by package manager AND by MODE
#    "docker" and "rustup" get handled as special cases below since
#    brew doesn't install them as normal formulae.
# -----------------------------------------------------------------------------
case "$PKG_MANAGER" in
    apt-get)
        if [[ "$MODE" == "minimal" ]]; then
            TOOLS=(git curl python3)
        else
            TOOLS=(git curl python3 python3-pip build-essential nodejs npm)
        fi
        ;;
    dnf)
        if [[ "$MODE" == "minimal" ]]; then
            TOOLS=(git curl python3)
        else
            TOOLS=(git curl python3 python3-pip nodejs npm)
        fi
        ;;
    brew)
        if [[ "$MODE" == "minimal" ]]; then
            TOOLS=(git curl python3)
        else
            TOOLS=(git curl python3 node)  # pip ships with python3; build tools via xcode-select
        fi
        ;;
esac

# -----------------------------------------------------------------------------
# 4. install_if_missing — real pass/fail logging + dry-run awareness
# -----------------------------------------------------------------------------
install_if_missing() {
  local tool="$1"

  if command -v "$tool" &>/dev/null; then
    echo -e "${GREEN}[SKIP]${NC} $tool already installed"
    return
  fi

  if [[ "$DRY_RUN" == true ]]; then
    echo -e "${YELLOW}[DRY-RUN]${NC} would install $tool"
    return
  fi

  echo "Installing $tool..."
  local success=false
  case "$PKG_MANAGER" in
    apt-get)
      sudo apt-get update -qq
      if sudo apt-get install -y "$tool"; then success=true; fi
      ;;
    dnf)
      if sudo dnf install -y "$tool"; then success=true; fi
      ;;
    brew)
      if brew install "$tool"; then success=true; fi
      ;;
  esac

  if [[ "$success" == true ]]; then
    echo -e "${GREEN}[OK]${NC} $tool installed"
  else
    echo -e "${RED}[FAIL]${NC} $tool install failed"
  fi
}

# -----------------------------------------------------------------------------
# 5. Special-case installs that don't behave like normal packages
# -----------------------------------------------------------------------------
install_docker() {
  if command -v docker &>/dev/null; then
    echo -e "${GREEN}[SKIP]${NC} docker already installed"
    return
  fi
  if [[ "$DRY_RUN" == true ]]; then
    echo -e "${YELLOW}[DRY-RUN]${NC} would install docker"
    return
  fi
  case "$PKG_MANAGER" in
    apt-get) sudo apt-get install -y docker.io && echo -e "${GREEN}[OK]${NC} docker installed" || echo -e "${RED}[FAIL]${NC} docker install failed" ;;
    dnf)     sudo dnf install -y docker && echo -e "${GREEN}[OK]${NC} docker installed" || echo -e "${RED}[FAIL]${NC} docker install failed" ;;
    brew)    brew install --cask docker && echo -e "${GREEN}[OK]${NC} docker (Docker Desktop) installed" || echo -e "${RED}[FAIL]${NC} docker install failed" ;;
  esac
}

install_rustup() {
  if command -v rustup &>/dev/null; then
    echo -e "${GREEN}[SKIP]${NC} rustup already installed"
    return
  fi
  if [[ "$DRY_RUN" == true ]]; then
    echo -e "${YELLOW}[DRY-RUN]${NC} would install rustup"
    return
  fi
  if curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y; then
    echo -e "${GREEN}[OK]${NC} rustup installed"
  else
    echo -e "${RED}[FAIL]${NC} rustup install failed"
  fi
}

# -----------------------------------------------------------------------------
# 6. Run everything
# -----------------------------------------------------------------------------
for tool in "${TOOLS[@]}"; do
  install_if_missing "$tool"
done

if [[ "$MODE" == "full" ]]; then
  install_docker
  install_rustup
  if [[ "$DRY_RUN" == true ]]; then
    if [[ "$PKG_MANAGER" == brew ]]; then
      echo "[DRY-RUN] would install and start MongoDB Community"
    fi
    echo "[DRY-RUN] would create .venv and install FastAPI dependencies"
    exit 0
  fi
  if [[ "$PKG_MANAGER" == brew ]]; then
    brew tap mongodb/brew
    brew install mongodb-community
    brew services start mongodb-community
  fi
  python3 -m venv .venv
  .venv/bin/python -m pip install fastapi "uvicorn[standard]" pymongo pydantic
fi

echo -e "${GREEN}Setup complete.${NC}"
