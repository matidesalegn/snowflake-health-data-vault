{# Small helpers for reading FHIR R4 JSON held in a VARIANT column. #}

{# 'Patient/abc' -> 'abc' #}
{% macro fhir_ref_id(expr) -%}
    split_part({{ expr }}:reference::string, '/', -1)
{%- endmacro %}

{# first coding of a CodeableConcept: code / display / system #}
{% macro fhir_code(expr) -%}{{ expr }}:coding[0]:code::string{%- endmacro %}
{% macro fhir_display(expr) -%}coalesce({{ expr }}:coding[0]:display::string, {{ expr }}:text::string){%- endmacro %}
{% macro fhir_system(expr) -%}{{ expr }}:coding[0]:system::string{%- endmacro %}

{# element of an array whose `url` matches (extensions) #}
{% macro fhir_extension(expr, url) -%}
    filter({{ expr }}, e -> e:url::string = '{{ url }}')[0]
{%- endmacro %}

{# identifier value by its type code (MR, SS, DL, PPN) #}
{% macro fhir_identifier(expr, type_code) -%}
    filter({{ expr }}, i -> i:type:coding[0]:code::string = '{{ type_code }}')[0]:value::string
{%- endmacro %}

{# FHIR instant/dateTime text -> TIMESTAMP_TZ #}
{% macro fhir_ts(expr) -%}try_to_timestamp_tz({{ expr }}::string){%- endmacro %}
