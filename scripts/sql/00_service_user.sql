-- Key-pair service user for running Terraform, loads and dbt from outside Snowsight.
-- Paste the public key body (no BEGIN/END lines) from: openssl rsa -in rsa_key.p8 -pubout
-- The private key never leaves the machine that runs the tools and is never committed.
USE ROLE ACCOUNTADMIN;

CREATE ROLE IF NOT EXISTS HV_DEPLOYER COMMENT = 'Creates and grants the project objects (Terraform, bootstrap)';
GRANT ROLE SYSADMIN TO ROLE HV_DEPLOYER;
GRANT ROLE SECURITYADMIN TO ROLE HV_DEPLOYER;
GRANT APPLY MASKING POLICY ON ACCOUNT TO ROLE HV_DEPLOYER;
GRANT APPLY TAG ON ACCOUNT TO ROLE HV_DEPLOYER;

CREATE USER IF NOT EXISTS HV_SVC
    TYPE = SERVICE
    DEFAULT_ROLE = HV_DEPLOYER
    RSA_PUBLIC_KEY = '<PUBLIC_KEY_BODY>'
    COMMENT = 'Health vault automation (key-pair only, no password)';
GRANT ROLE HV_DEPLOYER TO USER HV_SVC;
