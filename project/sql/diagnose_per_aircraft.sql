-- Rows per aircraft and the observed time step, for the same small box.
SELECT
    icao24,
    COUNT(*) AS n_rows,
    COUNT(DISTINCT time) AS n_times,
    MIN(time) AS t_first,
    MAX(time) AS t_last,
    MAX(time) - MIN(time) AS span
FROM state_vectors_data4
WHERE hour = 1685966400
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
  AND onground = false
  AND time - lastcontact <= 15
GROUP BY icao24
ORDER BY n_rows DESC
LIMIT 5
