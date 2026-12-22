"""Helpers for the Snowflake health data vault: synthetic change batches and upload packaging."""

__version__ = "0.1.0"

# FHIR resource types this project loads. Synthea writes about 25 types; these are the ones the
# vault models. Everything else (claims, documents, provenance) stays out of the upload.
RESOURCE_TYPES = (
    "Patient",
    "Organization",
    "Practitioner",
    "Encounter",
    "Condition",
    "Observation",
    "MedicationRequest",
    "Procedure",
    "Immunization",
)
