#!/usr/bin/env bash
# trino_login.sh - Obtain a Trino access token through the browser login.
#
# Trino refuses basic auth and refuses an API-client token. It offers its own
# bearer challenge instead: a login URL plus a polling URL. This script asks
# for the challenge, prints the login URL, then polls until the browser login
# completes, and saves the token to a file with mode 0600.
#
# No password is read or sent. The token file stays outside version control
# because project/private/ is ignored.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
cred=${OPENSKY_CREDENTIALS:-$root/project/private/opensky_credentials.json}
tokenfile=${TRINO_TOKEN_FILE:-$root/project/private/trino_token.txt}
base="https://trino.opensky-network.org/v1/statement"
WAIT_SECONDS=${WAIT_SECONDS:-300}

if [ ! -f "$cred" ]; then
    echo "credential file not found: $cred" >&2
    exit 2
fi
user=$(jq -r '.user // empty' "$cred" | tr '[:upper:]' '[:lower:]')
if [ -z "$user" ]; then
    echo "credential file needs a user field" >&2
    exit 2
fi

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

curl -sS -o /dev/null -D "$tmp/hdr" -m 30 -X POST "$base" \
    -H "X-Trino-User: $user" \
    -H 'Content-Type: text/plain' \
    --data 'SELECT 1'

red=$(sed -n 's/.*x_redirect_server="\([^"]*\)".*/\1/p' "$tmp/hdr" | head -1)
poll=$(sed -n 's/.*x_token_server="\([^"]*\)".*/\1/p' "$tmp/hdr" | head -1)
if [ -z "$red" ] || [ -z "$poll" ]; then
    echo "no bearer challenge returned by the server" >&2
    exit 1
fi

echo "Open this URL in your browser and log in with your OpenSky account:"
echo
echo "  $red"
echo
echo "Waiting up to ${WAIT_SECONDS}s for the login to complete..."

deadline=$((SECONDS + WAIT_SECONDS))
while [ "$SECONDS" -lt "$deadline" ]; do
    body=$(curl -sS -m 30 "$poll" || true)
    jwt=$(printf '%s' "$body" | jq -r '.token // .access_token // empty' 2>/dev/null || true)
    if [ -z "$jwt" ] && [ "${body:0:3}" = "eyJ" ]; then
        jwt=$body
    fi
    if [ -n "$jwt" ]; then
        mkdir -p "$(dirname "$tokenfile")"
        umask 077
        printf '%s' "$jwt" > "$tokenfile"
        echo "token saved to $tokenfile len=${#jwt}"
        exit 0
    fi
    sleep 3
done

echo "timed out waiting for the browser login" >&2
exit 1