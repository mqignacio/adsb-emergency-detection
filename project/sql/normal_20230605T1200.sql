-- Normal flights, Europe 45-52 N and 0-10 E,
-- hour partition 1685966400, seconds 1800-3599 inside it.
-- Airborne rows only, no stale vectors, decimated to every 10th
-- second. No server-side grouping: sample counts are filtered in MATLAB.
SELECT s.time, s.icao24, s.callsign, s.lat, s.lon, s.velocity,
       s.heading, s.vertrate, s.squawk, s.baroaltitude, s.geoaltitude,
       s.lastcontact
FROM state_vectors_data4 s
WHERE s.hour = 1685966400
  AND s.time BETWEEN 1685968200 AND 1685969999
  AND s.time % 10 = 0
  AND s.lat BETWEEN 45 AND 52
  AND s.lon BETWEEN 0 AND 10
  AND s.onground = false
  AND s.time - s.lastcontact <= 15
