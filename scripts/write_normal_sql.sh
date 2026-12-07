#!/usr/bin/env bash
# write_normal_sql.sh - Write the normal-flight SQL for each hour partition.
#
# Usage: scripts/write_normal_sql.sh [hour-unix ...]
#
# The SQL is written to project/sql/ so it is versioned and can be run either
# by the fetch script or pasted into the Trino web interface. Default hour is
# 2023-06-05 08:00, 12:00 and 16:00 UTC plus 2023-06-06 12:00 UTC.
# by the Trino client or pasted into the Trino web interface. One file per
# hour, named after the UTC start of the partition.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
outdir=$root/project/sql
mkdir -p "$outdir"

if [ "$#" -gt 0 ]; then
    hours=("$@")
else
    hours=(1685952000 1685966400 1685980800 1686052800)
fi

# The table stores state vectors at 1 Hz, measured on 2023-06-05: 2,373 rows
# over a 2,372 second span for one aircraft. The analysis grid is 10 s, so the
# query decimates to every tenth second. That is an exact decimation onto the
# same grid the pipeline resamples to, not a random sample.
STEP_SECONDS=10
LAT_MIN=${LAT_MIN:-45}
LAT_MAX=${LAT_MAX:-52}
LON_MIN=${LON_MIN:-0}
LON_MAX=${LON_MAX:-10}
WINDOW_FROM=${WINDOW_FROM:-1800}
WINDOW_TO=${WINDOW_TO:-3599}

for hour in "${hours[@]}"; do
    stamp=$(date -u -r "$hour" +%Y%m%dT%H%M)
    out=$outdir/normal_${stamp}.sql
    t_from=$((hour + WINDOW_FROM))
    t_to=$((hour + WINDOW_TO))
    cat > "$out" <<SQL
-- Normal flights, Europe ${LAT_MIN}-${LAT_MAX} N and ${LON_MIN}-${LON_MAX} E,
-- hour partition ${hour}, seconds ${WINDOW_FROM}-${WINDOW_TO} inside it.
-- Airborne rows only, no stale vectors, decimated to every ${STEP_SECONDS}th
-- second. No server-side grouping: sample counts are filtered in MATLAB.
SELECT s.time, s.icao24, s.callsign, s.lat, s.lon, s.velocity,
       s.heading, s.vertrate, s.squawk, s.baroaltitude, s.geoaltitude,
       s.lastcontact
FROM state_vectors_data4 s
WHERE s.hour = ${hour}
  AND s.time BETWEEN ${t_from} AND ${t_to}
  AND s.time % ${STEP_SECONDS} = 0
  AND s.lat BETWEEN ${LAT_MIN} AND ${LAT_MAX}
  AND s.lon BETWEEN ${LON_MIN} AND ${LON_MAX}
  AND s.onground = false
  AND s.time - s.lastcontact <= 15
SQL
    echo "wrote $out"
done