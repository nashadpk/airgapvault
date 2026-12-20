output "folder_uid" {
  value       = grafana_folder.airgapvault.uid
  description = "UID of the AirGapVault Grafana folder."
}

output "dashboard_uid" {
  value       = grafana_dashboard.dr_sla.uid
  description = "UID of the AirGapVault DR SLA dashboard."
}

output "dashboard_url" {
  value       = grafana_dashboard.dr_sla.url
  description = "Full URL of the AirGapVault DR SLA dashboard."
}

output "alert_rule_group_name" {
  value       = grafana_rule_group.dr_alerts.name
  description = "Name of the Terraform-managed Grafana alert rule group."
}

output "prometheus_datasource_uid" {
  value       = data.grafana_data_source.prometheus.uid
  description = "Resolved Grafana Cloud Prometheus datasource UID."
}
