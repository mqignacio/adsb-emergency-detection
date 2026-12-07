#!/usr/bin/env bash
# trino_query.sh - Run one SQL statement against the OpenSky Trino endpoint.
#
# Usage: scripts/trino_query.sh <sql-file> <out-csv>
#
# Authentication is a bearer token obtained by scripts/trino_login.sh, which
# performs Trino's own browser login. Basic auth and API-client tokens are
# both refused by this endpoint.
#
# Every statement must filter on the partition column. Trino rejects an
# unpartitioned query, and the OpenSky guide states that repeated violations
# suspend the account.
set -euo pipefail

if [ "$#" -ne 2 ]; then
    echo "usage: $0 <sql-file> <out-csv>" >&2
    exit 2
fi

root=$(cd "$(dirname "$0")/.." && pwd)
sql_file=$1
out=$2
base="https://trino.opensky-network.org/v1/statement"
tokenfile=${TRINO_TOKEN_FILE:-$root/project/private/trino_token.txt}
cred=${OPENSKY_CREDENTIALS:-$root/project/private/opensky_credentials.json}

if [ ! -f "$tokenfile" ]; then
    echo "no token file at $tokenfile" >&2
    echo "Run scripts/trino_login.sh first." >&2
    exit 2
fi
token=$(cat "$tokenfile")
user=$(jq -r '.user // "ai321"' "$cred" | tr '[:upper:]' '[:lower:]')

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
umask 077
hdr=$tmp/headers
{
    printf 'Authorization: Bearer %s\n' "$token"
    printf 'X-Trino-User: %s\n' "$user"
    printf 'X-Trino-Catalog: minio\n'
    printf 'X-Trino-Schema: osky\n'
    printf 'X-Trino-Source: ai321-fetch\n'
    printf 'Content-Type: text/plain\n'
} > "$hdr"

status=$(curl -sS -o "$tmp/page.json" -w '%{http_code}' -m 300 \
    -X POST "$base" -H "@$hdr" --data-binary "@$sql_file")
page=$(cat "$tmp/page.json")

if [ "${page:0:1}" != "{" ]; then
    echo "non-json reply: http=$status" >&2
    printf '%s\n' "${page:0:500}" >&2
    if [ "$status" = "401" ]; then
        echo "the token is missing or expired; rerun scripts/trino_login.sh" >&2
    fi
    exit 1
fi

mkdir -p "$(dirname "$out")"
: > "$out"
first=1
rows=0
while :; do
    err=$(printf '%s' "$page" | jq -r '.error.message? // empty')
    if [ -n "$err" ]; then
        echo "query error: $err" >&2
        rm -f "$out"
        exit 1
    fi
    # A queued or still-running query returns a page with a nextUri and no
    # columns, so the header is written only once columns actually arrive.
    if [ "$first" -eq 1 ]; then
        header=$(printf '%s' "$page" | jq -r \
            'if .columns then (.columns | map(.name) | @csv) else empty end')
        if [ -n "$header" ]; then
            printf '%s\n' "$header" >> "$out"
            first=0
        fi
    fi
    printf '%s' "$page" | jq -r '.data[]? | @csv' >> "$out"
    got=$(printf '%s' "$page" | jq -r '.data? // [] | length')
    rows=$((rows + got))
    next=$(printf '%s' "$page" | jq -r '.nextUri // empty')
    if [ -z "$next" ]; then
        break
    fi
    status=$(curl -sS -o "$tmp/page.json" -w '%{http_code}' -m 300 \
        -H "@$hdr" "$next")
    page=$(cat "$tmp/page.json")
    if [ "${page:0:1}" != "{" ]; then
        echo "non-json page: http=$status" >&2
        printf '%s\n' "${page:0:500}" >&2
        rm -f "$out"
        exit 1
    fi
    sleep 1
done

if [ "$first" -eq 1 ]; then
    echo "the query returned no columns" >&2
    rm -f "$out"
    exit 1
fi

echo "rows=$rows out=$out"