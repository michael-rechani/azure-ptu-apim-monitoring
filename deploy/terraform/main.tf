# Optional: turns on the APIM logging that the PTU workbook reads.
# The workbook itself (deploy/azuredeploy.json) does not need this configuration.
# Mirrors deploy/enable-apim-logging.bicep.

locals {
  apim_api_version = "2024-06-01-preview"

  # 100% sampling and token usage logging. Prompt and completion text stay off.
  diagnostic_body = {
    properties = {
      loggerId = "/loggers/azuremonitor"
      sampling = {
        samplingType = "fixed"
        percentage   = 100
      }
      largeLanguageModel = {
        logs = "enabled"
      }
    }
  }
}

resource "azapi_resource" "diagnostic_setting" {
  count = var.create_diagnostic_setting ? 1 : 0

  type      = "Microsoft.Insights/diagnosticSettings@2021-05-01-preview"
  name      = var.diagnostic_setting_name
  parent_id = var.apim_resource_id

  body = {
    properties = {
      workspaceId                 = var.workspace_resource_id
      logAnalyticsDestinationType = "Dedicated"
      logs = [
        {
          category = "GatewayLogs"
          enabled  = true
        },
        {
          category = "GatewayLlmLogs"
          enabled  = true
        },
      ]
    }
  }
}

# All APIs
resource "azapi_resource" "all_apis_diagnostic" {
  count = length(var.api_names) == 0 ? 1 : 0

  type      = "Microsoft.ApiManagement/service/diagnostics@${local.apim_api_version}"
  name      = "azuremonitor"
  parent_id = var.apim_resource_id

  body = local.diagnostic_body
}

# Specific APIs
resource "azapi_resource" "api_diagnostic" {
  for_each = toset(var.api_names)

  type      = "Microsoft.ApiManagement/service/apis/diagnostics@${local.apim_api_version}"
  name      = "azuremonitor"
  parent_id = "${var.apim_resource_id}/apis/${each.value}"

  body = local.diagnostic_body
}
