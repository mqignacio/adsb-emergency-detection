-- Diagnose why the normal-flight query returns no rows.
-- Hour partition 1558339200 is 2019-05-20 08:00 UTC.
-- Each column isolates one filter so the empty step becomes visible.
SELECT
    COUNT(*) AS n_partition,
    COUNT_IF(NOT onground) AS n_airborne,
    COUNT_IF(lat BETWEEN 45 AND 55 AND lon BETWEEN 0 AND 15) AS n_in_box,
    COUNT_IF(lat BETWEEN 45 AND 55 AND lon BETWEEN 0 AND 15
             AND NOT onground) AS n_box_airborne,
    COUNT_IF(lat BETWEEN 45 AND 55 AND lon BETWEEN 0 AND 15
             AND NOT onground
             AND time - lastcontact <= 15) AS n_box_airborne_fresh,
    COUNT(DISTINCT icao24) AS n_aircraft_partition,
    MIN(time) AS t_min,
    MAX(time) AS t_max,
    MIN(hour) AS hour_min,
    MAX(hour) AS hour_max
FROM state_vectors_data4
WHERE hour = 1558339200