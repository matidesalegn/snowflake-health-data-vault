-- One build = seeds, staging views, raw vault (incremental), business vault (incl. the
-- Snowpark model), snapshot, marts, dynamic table, and every test, in dependency order.
-- Run after each batch load.
USE ROLE HV_TRANSFORMER;
USE WAREHOUSE HV_TRANSFORM_WH;
EXECUTE DBT PROJECT HEALTH_VAULT.OPS.HEALTH_VAULT_DBT ARGS = 'build --target prod';
