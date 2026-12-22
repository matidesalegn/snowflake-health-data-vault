-- Deploy the dbt project into Snowflake and run it there (dbt Projects on Snowflake).
-- The project files arrive as one archive (dbt_project.tar.gz) in @OPS.DBT_SRC/upload/
-- (scripts/package_dbt_project.py builds it, with dbt_packages vendored). A Python procedure
-- unpacks it on the stage, then CREATE DBT PROJECT takes the files from there.
USE ROLE HV_TRANSFORMER;
USE WAREHOUSE HV_TRANSFORM_WH;
USE SCHEMA HEALTH_VAULT.OPS;

CREATE OR REPLACE PROCEDURE OPS.UNPACK_TO_STAGE(ARCHIVE VARCHAR, TARGET VARCHAR)
RETURNS VARCHAR
LANGUAGE PYTHON
RUNTIME_VERSION = '3.11'
PACKAGES = ('snowflake-snowpark-python')
HANDLER = 'run'
AS
$$
import io, posixpath, tarfile

def run(session, archive, target):
    """Extract a .tar.gz from a stage into a stage folder, file by file.

    ARCHIVE may be a file or a folder holding exactly one archive (the upload dialog in
    Snowsight can store the file under a generated name)."""
    if archive.endswith("/"):
        rows = session.sql(f"LIST {archive}").collect()
        files = [r["name"] for r in rows if r["name"].endswith(".gz")]
        if len(files) != 1:
            raise ValueError(f"expected one .gz archive in {archive}, found {len(files)}")
        stage_root = archive.split("/")[0]
        archive = stage_root + "/" + files[0].split("/", 1)[1]
    stream = session.file.get_stream(archive, decompress=False)
    written = 0
    with tarfile.open(fileobj=io.BytesIO(stream.read()), mode="r:gz") as tar:
        for member in tar.getmembers():
            if not member.isfile():
                continue
            name = posixpath.normpath(member.name)
            if name.startswith("..") or name.startswith("/"):
                raise ValueError(f"unsafe path in archive: {member.name}")
            data = tar.extractfile(member).read()
            session.file.put_stream(io.BytesIO(data), f"{target.rstrip('/')}/{name}",
                                    auto_compress=False, overwrite=True)
            written += 1
    return f"{written} files -> {target}"
$$;

-- Remove the previous unpacked copy, then unpack and (re)create the project from it.
REMOVE @OPS.DBT_SRC/project/;
CALL OPS.UNPACK_TO_STAGE('@OPS.DBT_SRC/upload/', '@OPS.DBT_SRC/project');

CREATE OR REPLACE DBT PROJECT OPS.HEALTH_VAULT_DBT
    FROM '@OPS.DBT_SRC/project'
    DEFAULT_TARGET = 'prod'
    COMMENT = 'Health data vault: FHIR staging, automate_dv raw vault, business vault, marts';
