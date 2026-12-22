# Snowflake health data vault. `make help` lists targets.
# Everything that touches Snowflake runs as SQL in a Snowsight worksheet (scripts/sql/0*.sql),
# or with Terraform and dbt from a machine that can reach your account.
.PHONY: help install test lint data package parse tf-plan tf-apply clean

help:  ## Show targets
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  %-10s %s\n", $$1, $$2}'

install:  ## Local dev dependencies (Python 3.11+)
	python3 -m pip install -e ".[dev]"

test:  ## Unit tests (no Snowflake needed)
	python3 -m pytest -q

lint:  ## Ruff
	ruff check src tests scripts quality

data:  ## Generate both Synthea batches and package them for the stage (Java 17+)
	bash scripts/generate_synthea.sh
	python3 scripts/prepare_batches.py

package:  ## Build the dbt project archive and the Great Expectations archive for upload
	bash scripts/vendor_dbt_packages.sh
	python3 scripts/package_dbt_project.py --out data/upload/dbt_project.tar.gz
	mkdir -p data/upload_gx
	tar -czf data/upload_gx/gx_suite.tar.gz -C quality gx_suite.py run_in_snowflake.py

parse:  ## Compile the dbt project locally
	cd dbt && dbt parse --profiles-dir .

tf-plan:  ## Terraform plan (needs SNOWFLAKE_* key-pair env vars, see infra/terraform/providers.tf)
	cd infra/terraform && terraform init -input=false && terraform plan

tf-apply:  ## Terraform apply
	cd infra/terraform && terraform apply

clean:  ## Remove generated data and build output
	rm -rf data/synthea data/stage data/upload data/upload_gx dbt/target dbt/logs
