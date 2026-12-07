-- Locate the oldest era this account can read.
-- One small box over Frankfurt per branch, so the scan stays small.
SELECT 'y2022_06_01' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1654084800
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2023_06_01' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1685620800
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2024_06_01' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1717243200
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2025_06_01' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1748779200
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2026_06_01' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1780315200
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
