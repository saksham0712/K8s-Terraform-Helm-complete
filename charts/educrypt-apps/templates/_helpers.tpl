{{- define "educrypt-apps.labels" -}}
app.kubernetes.io/managed-by: Helm
app.kubernetes.io/part-of: educrypt
{{- end -}}

{{- define "educrypt-apps.selectorLabels" -}}
app: {{ .appLabel | quote }}
{{- end -}}
