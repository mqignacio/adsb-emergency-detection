-- Find out which eras this account can actually read.
-- Each branch filters on its own hour partition and uses a small box over
-- Frankfurt, so the scan stays tiny while the answer stays unambiguous.
SELECT 'y2016_docs_example' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1480759200
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2019_01_01' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1546344000
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2019_05_20_08' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1558339200
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2026_11_27_12' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1795780800
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9
UNION ALL
SELECT 'y2026_11_28_12' AS era, COUNT(*) AS n
FROM state_vectors_data4
WHERE hour = 1795867200
  AND lat BETWEEN 49 AND 50 AND lon BETWEEN 8 AND 9