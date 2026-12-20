variable "folder_title" {
  type        = string
  default     = "AirGapVault"
  description = "Display title of the Grafana folder containing dashboards and alert rules."
}

variable "folder_uid" {
  type        = string
  default     = "airgapvault-dr"
  description = "Stable UID for the Grafana folder."
}

variable "prometheus_datasource_name" {
  type        = string
  default     = "grafanacloud-prom"
  description = "Name of the existing Prometheus data source in Grafana Cloud (e.g. grafanacloud-<stack>-prom)."
}

variable "alert_email" {
  type        = string
  description = "Destination email address for DR restore failure and corrupted backup alerts."
}

variable "rto_sla_seconds" {
  type        = number
  default     = 60
  description = "Recovery Time Objective (RTO) SLA threshold in seconds for warning alerts."
}
