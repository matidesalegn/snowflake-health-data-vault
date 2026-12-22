#!/usr/bin/env bash
# Put the dbt packages from dbt/packages.yml into dbt/dbt_packages without hub.getdbt.com.
# Needed for dbt Projects on Snowflake (no outbound access without an external access
# integration) and for any network that blocks the hub. Same pinned versions as packages.yml.
set -euo pipefail
cd "$(dirname "$0")/../dbt"
rm -rf dbt_packages && mkdir dbt_packages
git clone -q --depth 1 --branch v0.12.0 https://github.com/Datavault-UK/automate-dv.git dbt_packages/automate_dv
git clone -q --depth 1 --branch 1.4.2 https://github.com/dbt-labs/dbt-utils.git dbt_packages/dbt_utils
rm -rf dbt_packages/*/.git dbt_packages/*/integration_tests dbt_packages/*/docs
echo "vendored: $(ls dbt_packages)"
