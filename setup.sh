#!/usr/bin/env bash
set -euo pipefail

# CalculatorPlus environment check & build helper

SCHEME="${THEOS_PACKAGE_SCHEME:-roothide}"
ACTION="check"

usage() {
  cat <<EOF
Usage: ./setup.sh [OPTIONS]

Options:
  --check             Verify Theos, toolchain, and SDK environment (default)
  --build             Run environment check and build package (make clean package FINALPACKAGE=1)
  --scheme <scheme>   Package scheme: roothide (default) or rootless
  -h, --help          Show this help message

Examples:
  ./setup.sh --check
  ./setup.sh --build --scheme roothide
  ./setup.sh --build --scheme rootless
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --check)
      ACTION="check"
      shift
      ;;
    --build)
      ACTION="build"
      shift
      ;;
    --scheme)
      SCHEME="${2:-}"
      if [[ "$SCHEME" != "roothide" && "$SCHEME" != "rootless" ]]; then
        echo "Error: --scheme must be 'roothide' or 'rootless' (got '$SCHEME')" >&2
        exit 1
      fi
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown option: $1" >&2
      usage
      exit 1
      ;;
  esac
done

echo "==> Checking CalculatorPlus build environment (scheme: $SCHEME)..."

# 1. Check THEOS
THEOS_DIR="${THEOS:-$HOME/theos}"
if [[ ! -d "$THEOS_DIR" ]]; then
  echo "Error: THEOS directory not found at '$THEOS_DIR'." >&2
  echo "Install Theos (https://theos.dev/docs/installation) or export THEOS=/path/to/theos." >&2
  exit 1
fi
export THEOS="$THEOS_DIR"
echo "  [OK] THEOS=$THEOS"

# 2. Check required tools
for cmd in make ldid clang; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: Required tool '$cmd' not found in PATH." >&2
    exit 1
  fi
  echo "  [OK] $cmd: $(command -v "$cmd")"
done

# 3. Check iOS 16.5 SDK (configured in Makefile)
SDK_PATH="$THEOS/sdks/iPhoneOS16.5.sdk"
if [[ ! -d "$SDK_PATH" ]]; then
  echo "  [WARN] $SDK_PATH not found. Available SDKs:"
  ls -1 "$THEOS/sdks" 2>/dev/null || echo "    (none)"
  echo "  You may need to install iPhoneOS16.5.sdk or adjust TARGET in Makefile."
else
  echo "  [OK] SDK: $SDK_PATH"
fi

# 4. Check roothide lib if building roothide
if [[ "$SCHEME" == "roothide" ]]; then
  if [[ ! -f "$THEOS/lib/libroothide.tbd" && ! -f "$THEOS/lib/iphone/roothide/libroothide.tbd" && ! -d "$THEOS/vendor/lib" ]]; then
    echo "  [WARN] libroothide not detected in standard \$THEOS/lib paths; ensure your Theos supports roothide."
  else
    echo "  [OK] roothide scheme selected"
  fi
fi

if [[ "$ACTION" == "build" ]]; then
  echo "==> Building CalculatorPlus ($SCHEME)..."
  make clean package FINALPACKAGE=1 THEOS_PACKAGE_SCHEME="$SCHEME"
  echo "==> Done. Check packages/ for output .deb."
else
  echo "==> Environment check complete. Run './setup.sh --build --scheme $SCHEME' to package."
fi
