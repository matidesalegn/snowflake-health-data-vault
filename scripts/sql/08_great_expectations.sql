-- Great Expectations inside Snowflake. The suites (quality/gx_suite.py) and the Snowpark
-- handler (quality/run_in_snowflake.py) travel as one archive, because the Snowsight upload
-- dialog renames files and Python imports need the real module names:
--   tar -czf data/gx_suite.tar.gz -C quality gx_suite.py run_in_snowflake.py
-- Upload it to @OPS.DBT_SRC/gx_upload/, then run this file. great-expectations comes from
-- Snowflake's Anaconda channel (1.8.0 at the time of writing), so nothing is pip-installed.
USE ROLE HV_TRANSFORMER;
USE WAREHOUSE HV_TRANSFORM_WH;
USE SCHEMA HEALTH_VAULT.OPS;

REMOVE @OPS.DBT_SRC/gx/;
CALL OPS.UNPACK_TO_STAGE('@HEALTH_VAULT.OPS.DBT_SRC/gx_upload/', '@HEALTH_VAULT.OPS.DBT_SRC/gx');

CREATE OR REPLACE PROCEDURE OPS.RUN_GX_SUITES() RETURNS VARCHAR LANGUAGE PYTHON RUNTIME_VERSION = '3.11' PACKAGES = ('snowflake-snowpark-python[pandas]', 'great-expectations==1.8.0') IMPORTS = ('@HEALTH_VAULT.OPS.DBT_SRC/gx/gx_suite.py', '@HEALTH_VAULT.OPS.DBT_SRC/gx/run_in_snowflake.py') HANDLER = 'run_in_snowflake.main' COMMENT = 'Great Expectations suites over the marts; results in OPS.GX_RESULTS';

CALL OPS.RUN_GX_SUITES();
SELECT * FROM OPS.GX_RESULTS ORDER BY run_at DESC, suite;
