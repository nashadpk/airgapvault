#!/usr/bin/env bash
# =============================================================================
# AirGapVault — Optional Grafana Cloud Prometheus remote_write Template
# =============================================================================
# Copy to a local git-ignored file (e.g., `scripts/grafana-remote-write.local.sh`
# or export directly in your shell) before running `bash scripts/demo-up.sh`
# to ship live RTO and restore-integrity metrics to your own Grafana Cloud stack.
#
# Usage (Git Bash / WSL):
#   source scripts/grafana-remote-write.local.sh
#   bash scripts/demo-up.sh

export GRAFANA_PROM_REMOTE_WRITE_URL="https://prometheus-prod-<region>.grafana.net/api/prom/push"
export GRAFANA_PROM_USERNAME="<your-grafana-prometheus-user-id>"
export GRAFANA_PROM_API_KEY="glc_<your-grafana-cloud-metrics-publisher-token>"
