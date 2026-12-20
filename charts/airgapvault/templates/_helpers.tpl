{{- define "airgapvault.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" -}}
{{- end -}}

{{- define "airgapvault.fullname" -}}
{{- if .Values.fullnameOverride -}}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" -}}
{{- else -}}
{{- .Release.Name | trunc 63 | trimSuffix "-" -}}
{{- end -}}
{{- end -}}

{{- define "airgapvault.labels" -}}
app.kubernetes.io/name: {{ include "airgapvault.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end -}}

{{- define "airgapvault.serviceAccountName" -}}
{{- if .Values.serviceAccount.create -}}
{{- default (printf "%s-runner" (include "airgapvault.fullname" .)) .Values.serviceAccount.name -}}
{{- else -}}
{{- default "default" .Values.serviceAccount.name -}}
{{- end -}}
{{- end -}}

{{- define "airgapvault.pgHost" -}}
{{- if .Values.postgresSource.enabled -}}
{{- printf "%s-postgres-source" (include "airgapvault.fullname" .) -}}
{{- else -}}
{{- .Values.externalPostgres.host -}}
{{- end -}}
{{- end -}}

{{- define "airgapvault.pgPort" -}}
{{- if .Values.postgresSource.enabled -}}
{{- .Values.postgresSource.port | toString -}}
{{- else -}}
{{- .Values.externalPostgres.port | toString -}}
{{- end -}}
{{- end -}}

{{- define "airgapvault.pgDatabase" -}}
{{- if .Values.postgresSource.enabled -}}
{{- .Values.postgresSource.database -}}
{{- else -}}
{{- .Values.externalPostgres.database -}}
{{- end -}}
{{- end -}}

{{- define "airgapvault.pgUser" -}}
{{- if .Values.postgresSource.enabled -}}
{{- .Values.postgresSource.username -}}
{{- else -}}
{{- .Values.externalPostgres.username -}}
{{- end -}}
{{- end -}}
