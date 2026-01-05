{{- define "cc.labels" -}}
app.kubernetes.io/managed-by: Helm
app.kubernetes.io/part-of: cc
app.kubernetes.io/instance: {{ .Release.Name | quote }}
{{- end -}}
