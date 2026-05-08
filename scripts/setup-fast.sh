#!/usr/bin/env bash
# One-command bootstrap for microsoft-workspace skill auth flow.
#
# What it does:
#  1) Loads ~/.hermes/.env automatically
#  2) Saves Graph app credentials via auth.sh (env vars or CLI flags)
#  3) Generates auth URL with Entra-friendly native-client redirect
#  4) Optionally exchanges auth code/redirect URL and verifies auth

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HERMES_HOME="${HERMES_HOME:-$HOME/.hermes}"

AUTH_CODE=""
CHECK_ONLY="false"

CLIENT_ID=""
CLIENT_SECRET=""
TENANT_ID=""

usage() {
  cat <<'EOF'
Microsoft Workspace fast setup

Usage:
  setup-fast.sh
  setup-fast.sh --auth-code "https://login.microsoftonline.com/.../nativeclient?code=..."
  setup-fast.sh --client-id ID --client-secret SECRET --tenant-id TENANT
  setup-fast.sh --check

Behavior:
  - Reads ~/.hermes/.env if present
  - Preferred env vars:
      HERMES_MS_GRAPH_CLIENT_ID
      HERMES_MS_GRAPH_CLIENT_SECRET
      HERMES_MS_GRAPH_TENANT_ID
  - Uses Entra-native redirect by default:
      https://login.microsoftonline.com/common/oauth2/nativeclient

Examples:
  # 1) Bootstrap creds + print auth URL
  ./scripts/setup-fast.sh

  # 2) Exchange redirect URL from browser and verify
  ./scripts/setup-fast.sh --auth-code "PASTE_REDIRECT_URL"
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --auth-code)
      AUTH_CODE="${2:-}"
      shift 2
      ;;
    --check)
      CHECK_ONLY="true"
      shift
      ;;
    --client-id)
      CLIENT_ID="${2:-}"
      shift 2
      ;;
    --client-secret)
      CLIENT_SECRET="${2:-}"
      shift 2
      ;;
    --tenant-id)
      TENANT_ID="${2:-}"
      shift 2
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "Unknown arg: $1" >&2
      usage
      exit 1
      ;;
  esac
done

# Load env file first, then allow CLI flags to override
if [[ -f "$HERMES_HOME/.env" ]]; then
  set -a
  # shellcheck disable=SC1090
  source "$HERMES_HOME/.env"
  set +a
fi

if [[ "$CHECK_ONLY" == "true" ]]; then
  python3 "$SCRIPT_DIR/setup.py" --check
  exit $?
fi

# Export CLI-provided values into preferred env vars for auth.sh consumption
if [[ -n "$CLIENT_ID" ]]; then
  export HERMES_MS_GRAPH_CLIENT_ID="$CLIENT_ID"
fi
if [[ -n "$CLIENT_SECRET" ]]; then
  export HERMES_MS_GRAPH_CLIENT_SECRET="$CLIENT_SECRET"
fi
if [[ -n "$TENANT_ID" ]]; then
  export HERMES_MS_GRAPH_TENANT_ID="$TENANT_ID"
fi

# Entra-friendly default redirect (can still be overridden by caller env)
export HERMES_MS_GRAPH_REDIRECT_URI="${HERMES_MS_GRAPH_REDIRECT_URI:-https://login.microsoftonline.com/common/oauth2/nativeclient}"

# Ensure credentials file exists/updated
bash "$SCRIPT_DIR/auth.sh"

echo ""
echo "Using redirect URI: $HERMES_MS_GRAPH_REDIRECT_URI"

auth_url="$(python3 "$SCRIPT_DIR/setup.py" --auth-url)"

echo ""
echo "Open this URL and sign in:"
echo "$auth_url"
echo ""

if [[ -n "$AUTH_CODE" ]]; then
  python3 "$SCRIPT_DIR/setup.py" --auth-code "$AUTH_CODE"
  python3 "$SCRIPT_DIR/setup.py" --check
  exit 0
fi

cat <<'EOF'
Next step:
  1) Complete sign-in in browser
  2) Re-run with redirect URL:
     ./scripts/setup-fast.sh --auth-code "PASTE_REDIRECT_URL"
EOF
