-- Credits and timings. WAREHOUSE_METERING_HISTORY is hourly; QUERY_HISTORY gives per-run
-- elapsed time by query tag (dbt sets health_vault_dbt, the loads run untagged on HV_LOAD_WH).
USE ROLE ACCOUNTADMIN;

SELECT warehouse_name,
       start_time,
       ROUND(credits_used_compute, 4)        AS credits_compute,
       ROUND(credits_used_cloud_services, 4) AS credits_cloud_services
FROM TABLE(HEALTH_VAULT.INFORMATION_SCHEMA.WAREHOUSE_METERING_HISTORY(
       DATE_RANGE_START => DATEADD('day', -2, CURRENT_TIMESTAMP())))
WHERE warehouse_name LIKE 'HV\\_%'
ORDER BY start_time, warehouse_name;

SELECT warehouse_name,
       COUNT(*)                                        AS queries,
       ROUND(SUM(total_elapsed_time) / 1000, 1)        AS elapsed_s,
       ROUND(SUM(execution_time) / 1000, 1)            AS execution_s,
       ROUND(SUM(bytes_scanned) / POWER(1024, 3), 2)   AS gb_scanned
FROM TABLE(HEALTH_VAULT.INFORMATION_SCHEMA.QUERY_HISTORY(
       END_TIME_RANGE_START => DATEADD('day', -2, CURRENT_TIMESTAMP()), RESULT_LIMIT => 10000))
WHERE warehouse_name LIKE 'HV\\_%'
GROUP BY ALL ORDER BY 1;

SHOW RESOURCE MONITORS LIKE 'HV_MONITOR';
