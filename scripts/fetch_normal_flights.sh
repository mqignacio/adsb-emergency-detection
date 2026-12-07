#!/usr/bin/env bash
# fetch_normal_flights.sh - Pull normal-flight state vectors from OpenSky Trino.
#
# Usage: scripts/fetch_normal_flights.sh [hour-unix ...]
#
# Default hours are four windows in June 2023 over Europe, 45-52 N and
# 0-10 E: Monday 08:00, 12:00 and 16:00, plus Tuesday 12:00. The 2019 era
# is not readable for this account, so the closest readable period is used.
#
# Interface note, confirmed with OpenSky on 2026-11-29: the API client and
# Trino are separate interfaces. An API-client token authenticates the REST
# API only. Trino requires its own browser login, which this script performs
# through scripts/trino_login.sh and caches in a local token file. No Java
# and no command-line client are needed.
#
# The query keeps only aircraft with at least MIN_SAMPLES rows in the hour,
# so a short passing aircraft never becomes a candidate flight. It also
# applies the two filters the OpenSky guide requires: airborne only, and no
# stale vector held after coverage was lost.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
outdir=$root/data/raw/opensky_normal
mkdir -p "$outdir"

tokenfile=${TRINO_TOKEN_FILE:-$root/project/private/trino_token.txt}
TOKEN_MAX_AGE=${TOKEN_MAX_AGE:-2700}

if [ "$#" -gt 0 ]; then
    hours=("$@")
else
    hours=(1685952000 1685966400 1685980800 1686052800)
fi

fresh=0
if [ -f "$tokenfile" ]; then
    age=$(( $(date +%s) - $(stat -f %m "$tokenfile") ))
    if [ "$age" -lt "$TOKEN_MAX_AGE" ]; then
        fresh=1
        echo "reusing token, age ${age}s"
    fi
fi
if [ "$fresh" -eq 0 ]; then
    "$root/scripts/trino_login.sh"
fi

for hour in "${hours[@]}"; do
    stamp=$(date -u -r "$hour" +%Y%m%dT%H%M)
    sql=$root/project/sql/normal_${stamp}.sql
    out=$outdir/normal_${stamp}.csv
    if [ ! -f "$sql" ]; then
        "$root/scripts/write_normal_sql.sh" "$hour" > /dev/null
    fi
    if [ ! -f "$sql" ]; then
        echo "could not write sql file: $sql" >&2
        exit 2
    fi
    echo "hour $hour -> $out"
    "$root/scripts/trino_query.sh" "$sql" "$out"
done