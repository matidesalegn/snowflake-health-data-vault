-- Load one batch from the landing stage:  CALL HEALTH_VAULT.RAW.LOAD_BATCH('b001');
-- COPY INTO remembers which files it has loaded (64 days of load metadata), so calling this
-- again for the same batch loads nothing: the load is idempotent at file level.
-- The pattern is any .gz file in the batch folder: PUT keeps the fhir_<batch>_partNN.ndjson.gz
-- names, while Snowsight's upload dialog may store files under generated names.
USE ROLE HV_LOADER;
USE WAREHOUSE HV_LOAD_WH;

CREATE OR REPLACE PROCEDURE HEALTH_VAULT.RAW.LOAD_BATCH(BATCH_ID VARCHAR)
RETURNS TABLE (FILE_NAME VARCHAR, STATUS VARCHAR, ROWS_PARSED NUMBER, ROWS_LOADED NUMBER)
LANGUAGE SQL
EXECUTE AS CALLER
AS
$$
DECLARE
    res RESULTSET;
    bad_batch EXCEPTION (-20001, 'batch id must look like b001');
BEGIN
    IF (NOT REGEXP_LIKE(:BATCH_ID, '^b[0-9]{3}$')) THEN
        RAISE bad_batch;
    END IF;
    EXECUTE IMMEDIATE 'ALTER STAGE HEALTH_VAULT.RAW.FHIR_LANDING REFRESH';
    EXECUTE IMMEDIATE
        'COPY INTO HEALTH_VAULT.RAW.FHIR_RESOURCES
             (RESOURCE_TYPE, RESOURCE_ID, RESOURCE, BATCH_ID, SOURCE_FILE, FILE_ROW_NUMBER)
         FROM (
             SELECT $1:resourceType::VARCHAR, $1:id::VARCHAR, $1,
                    ''' || :BATCH_ID || ''', METADATA$FILENAME, METADATA$FILE_ROW_NUMBER
             FROM @HEALTH_VAULT.RAW.FHIR_LANDING/batch=' || :BATCH_ID || '/
         )
         FILE_FORMAT = (FORMAT_NAME = HEALTH_VAULT.RAW.FHIR_NDJSON)
         PATTERN = ''.*[.]gz''
         ON_ERROR = ABORT_STATEMENT';
    -- A COPY with nothing new to load returns only a "status" column, so read the
    -- result as an object to cover both shapes.
    res := (SELECT o:"file"::VARCHAR, o:"status"::VARCHAR,
                   o:"rows_parsed"::NUMBER, o:"rows_loaded"::NUMBER
            FROM (SELECT OBJECT_CONSTRUCT(*) AS o FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()))));
    RETURN TABLE(res);
END;
$$;

CALL HEALTH_VAULT.RAW.LOAD_BATCH('b001');

SELECT BATCH_ID, RESOURCE_TYPE, COUNT(*) AS ROWS_LOADED
FROM HEALTH_VAULT.RAW.FHIR_RESOURCES
GROUP BY ALL ORDER BY 1, 2;
