-- Measure row density and sampling cadence in one small box.
-- Hour 1685966400 is 2023-06-05 12:00 UTC, box is one degree over Frankfurt.
SELECT
    COUNT(*) AS n_rows,
    COUNT(DISTINCT icao24) AS n_aircraft,
    COUNT(DISTINCT time) AS n_distinct_time,
    MIN(time) AS t_min,
    MAX(time) AS t_max
FROM state_vectors_data4
WHERE hour = 1685966400
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
  AND onground = false
  AND time - lastcontact <= 15
