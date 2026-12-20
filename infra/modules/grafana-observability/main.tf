data "grafana_data_source" "prometheus" {
  name = var.prometheus_datasource_name
}

resource "grafana_folder" "airgapvault" {
  title = var.folder_title
  uid   = var.folder_uid
}

resource "grafana_dashboard" "dr_sla" {
  folder    = grafana_folder.airgapvault.uid
  overwrite = true

  config_json = templatefile("${path.module}/dashboards/dr-sla-dashboard.json", {
    prometheus_datasource_uid = data.grafana_data_source.prometheus.uid
    rto_sla_seconds           = var.rto_sla_seconds
  })
}

resource "grafana_contact_point" "dr_email" {
  name = "AirGapVault DR Alerts Email"

  email {
    addresses    = [var.alert_email]
    single_email = true
    subject      = "[AirGapVault DR] {{ .Status | toUpper }}: {{ .CommonLabels.alertname }}"
  }
}

resource "grafana_notification_policy" "dr_routing" {
  group_by        = ["alertname", "project"]
  contact_point   = grafana_contact_point.dr_email.name
  group_wait      = "15s"
  group_interval  = "1m"
  repeat_interval = "4h"

  policy {
    matcher {
      label = "project"
      match = "="
      value = "airgapvault"
    }
    contact_point   = grafana_contact_point.dr_email.name
    group_by        = ["alertname", "severity"]
    group_wait      = "10s"
    group_interval  = "1m"
    repeat_interval = "1h"
  }
}

resource "grafana_rule_group" "dr_alerts" {
  name             = "AirGapVault DR Alerts"
  folder_uid       = grafana_folder.airgapvault.uid
  interval_seconds = 60

  # Rule 1: Fires immediately when either restore verification fails (0) or checksum validation fails (0).
  # no_data_state = "OK" prevents false alerts while ephemeral Layer 2 k3s is torn down ($0.00 idle).
  rule {
    name           = "AirGapVault Corrupted Backup or Restore Failure"
    condition      = "C"
    for            = "0s"
    no_data_state  = "OK"
    exec_err_state = "Error"

    annotations = {
      summary     = "AirGapVault DR restore verification or SHA-256 checksum failed"
      description = "The latest restore-verifier run reported a failed verification or corrupted backup checksum (airgapvault_last_verify_success == 0 or airgapvault_checksum_valid == 0). Investigate Azure Blob vault integrity immediately."
    }

    labels = {
      project  = "airgapvault"
      severity = "critical"
    }

    data {
      ref_id = "A"
      relative_time_range {
        from = 600
        to   = 0
      }
      datasource_uid = data.grafana_data_source.prometheus.uid
      model = jsonencode({
        editorMode    = "code"
        expr          = "min(airgapvault_last_verify_success) * min(airgapvault_checksum_valid)"
        intervalMs    = 1000
        maxDataPoints = 43200
        range         = true
        refId         = "A"
      })
    }

    data {
      ref_id = "B"
      relative_time_range {
        from = 600
        to   = 0
      }
      datasource_uid = "__expr__"
      model = jsonencode({
        conditions = [
          {
            evaluator = {
              params = []
              type   = "gt"
            }
            operator = {
              type = "and"
            }
            query = {
              params = ["B"]
            }
            reducer = {
              params = []
              type   = "last"
            }
            type = "query"
          }
        ]
        datasource = {
          type = "__expr__"
          uid  = "__expr__"
        }
        expression = "A"
        reducer    = "last"
        refId      = "B"
        settings = {
          mode = "dropNN"
        }
        type = "reduce"
      })
    }

    data {
      ref_id = "C"
      relative_time_range {
        from = 600
        to   = 0
      }
      datasource_uid = "__expr__"
      model = jsonencode({
        conditions = [
          {
            evaluator = {
              params = [1]
              type   = "lt"
            }
            operator = {
              type = "and"
            }
            query = {
              params = ["C"]
            }
            reducer = {
              params = []
              type   = "last"
            }
            type = "query"
          }
        ]
        datasource = {
          type = "__expr__"
          uid  = "__expr__"
        }
        expression = "B"
        refId      = "C"
        type       = "threshold"
      })
    }
  }

  # Rule 2: Warning when restore RTO exceeds the configured SLA threshold.
  rule {
    name           = "AirGapVault High RTO SLA Breach"
    condition      = "C"
    for            = "0s"
    no_data_state  = "OK"
    exec_err_state = "Error"

    annotations = {
      summary     = "AirGapVault DR restore RTO exceeded ${var.rto_sla_seconds}s SLA"
      description = "The latest verified database restore took longer than the ${var.rto_sla_seconds}s Recovery Time Objective threshold."
    }

    labels = {
      project  = "airgapvault"
      severity = "warning"
    }

    data {
      ref_id = "A"
      relative_time_range {
        from = 600
        to   = 0
      }
      datasource_uid = data.grafana_data_source.prometheus.uid
      model = jsonencode({
        editorMode    = "code"
        expr          = "max(airgapvault_last_rto_seconds)"
        intervalMs    = 1000
        maxDataPoints = 43200
        range         = true
        refId         = "A"
      })
    }

    data {
      ref_id = "B"
      relative_time_range {
        from = 600
        to   = 0
      }
      datasource_uid = "__expr__"
      model = jsonencode({
        conditions = [
          {
            evaluator = {
              params = []
              type   = "gt"
            }
            operator = {
              type = "and"
            }
            query = {
              params = ["B"]
            }
            reducer = {
              params = []
              type   = "last"
            }
            type = "query"
          }
        ]
        datasource = {
          type = "__expr__"
          uid  = "__expr__"
        }
        expression = "A"
        reducer    = "last"
        refId      = "B"
        settings = {
          mode = "dropNN"
        }
        type = "reduce"
      })
    }

    data {
      ref_id = "C"
      relative_time_range {
        from = 600
        to   = 0
      }
      datasource_uid = "__expr__"
      model = jsonencode({
        conditions = [
          {
            evaluator = {
              params = [var.rto_sla_seconds]
              type   = "gt"
            }
            operator = {
              type = "and"
            }
            query = {
              params = ["C"]
            }
            reducer = {
              params = []
              type   = "last"
            }
            type = "query"
          }
        ]
        datasource = {
          type = "__expr__"
          uid  = "__expr__"
        }
        expression = "B"
        refId      = "C"
        type       = "threshold"
      })
    }
  }
}
