-- Raw landing table: one row per FHIR resource. Created by the loader role, so the
-- transformer reads it through the future-grant in RAW (grants.tf).
USE ROLE HV_LOADER;
USE WAREHOUSE HV_LOAD_WH;
CREATE TABLE IF NOT EXISTS HEALTH_VAULT.RAW.FHIR_RESOURCES (
    RESOURCE_TYPE    VARCHAR       NOT NULL,
    RESOURCE_ID      VARCHAR       NOT NULL,
    RESOURCE         VARIANT       NOT NULL,
    BATCH_ID         VARCHAR       NOT NULL,
    SOURCE_FILE      VARCHAR       NOT NULL,
    FILE_ROW_NUMBER  NUMBER        NOT NULL,
    LOADED_AT        TIMESTAMP_LTZ NOT NULL DEFAULT CURRENT_TIMESTAMP()
)
CLUSTER BY (RESOURCE_TYPE)
COMMENT = 'Synthea FHIR R4 resources as loaded (synthetic, no real patients)';
