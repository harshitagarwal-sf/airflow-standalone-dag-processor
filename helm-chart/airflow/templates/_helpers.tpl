{{/*
Expand the name of the chart.
*/}}
{{- define "airflow.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "airflow.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "airflow.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "airflow.labels" -}}
helm.sh/chart: {{ include "airflow.chart" . }}
{{ include "airflow.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "airflow.selectorLabels" -}}
app.kubernetes.io/name: {{ include "airflow.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Airflow image
*/}}
{{- define "airflow.image" -}}
{{- printf "%s:%s" .Values.images.airflow.repository .Values.images.airflow.tag }}
{{- end }}

{{/*
Check if standalone DAG processor is enabled
Following orca-docker pattern: feature flags controlled by single value
*/}}
{{- define "airflow.standaloneDagProcessor.enabled" -}}
{{- if .Values.standaloneDagProcessor -}}
{{- if .Values.standaloneDagProcessor.enabled -}}
{{- .Values.standaloneDagProcessor.enabled -}}
{{- else -}}
false
{{- end -}}
{{- else -}}
false
{{- end -}}
{{- end -}}

{{/*
Get standalone DAG processor configuration value with default
Following orca-docker pattern: default values with fallbacks
*/}}
{{- define "airflow.standaloneDagProcessor.dagStaleNotSeenDuration" -}}
{{- if .Values.standaloneDagProcessor -}}
{{- .Values.standaloneDagProcessor.dagStaleNotSeenDuration | default 300 -}}
{{- else -}}
300
{{- end -}}
{{- end -}}

{{- define "airflow.standaloneDagProcessor.maxCallbacksPerLoop" -}}
{{- if .Values.standaloneDagProcessor -}}
{{- .Values.standaloneDagProcessor.maxCallbacksPerLoop | default 100 -}}
{{- else -}}
100
{{- end -}}
{{- end -}}
