#!/usr/bin/env bash
# Generate the two synthetic FHIR batches with Synthea (Java 17+).
#   b001: about 1,000 patients, 10 years of history
#   b002: about 200 new patients (different population seed)
# Output: data/synthea/b001/fhir/*.ndjson and data/synthea/b002/fhir/*.ndjson (FHIR R4 bulk NDJSON, US Core).
set -euo pipefail
cd "$(dirname "$0")/.."

SYNTHEA_JAR=${SYNTHEA_JAR:-data/synthea-with-dependencies.jar}
SYNTHEA_URL=https://github.com/synthetichealth/synthea/releases/download/master-branch-latest/synthea-with-dependencies.jar
REFERENCE_DATE=${REFERENCE_DATE:-20261201}   # fixed "today" so reruns give the same people

mkdir -p data/synthea
[ -f "$SYNTHEA_JAR" ] || curl -fsSL -o "$SYNTHEA_JAR" "$SYNTHEA_URL"

run() {  # batch population population_seed
  local batch=$1 pop=$2 seed=$3
  cat > "data/synthea/$batch.properties" <<PROPS
exporter.baseDirectory = ./data/synthea/$batch/
exporter.years_of_history = 10
exporter.fhir.export = true
exporter.fhir.bulk_data = true
exporter.fhir.use_us_core_ig = true
exporter.hospital.fhir.export = false
exporter.practitioner.fhir.export = false
exporter.csv.export = false
exporter.ccda.export = false
exporter.text.export = false
generate.only_alive_patients = false
PROPS
  java -jar "$SYNTHEA_JAR" -c "data/synthea/$batch.properties" \
    -s "$seed" -cs 20261222 -p "$pop" -r "$REFERENCE_DATE" Massachusetts
}

run b001 1000 20261222
run b002 200 20261229
