variable "apim_resource_id" {
  type        = string
  description = "Resource ID of the existing API Management instance."

  validation {
    condition     = can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.ApiManagement/service/[^/]+$", var.apim_resource_id))
    error_message = "apim_resource_id must look like /subscriptions/<id>/resourceGroups/<rg>/providers/Microsoft.ApiManagement/service/<name>."
  }
}

variable "workspace_resource_id" {
  type        = string
  description = "Resource ID of the Log Analytics workspace that receives the logs. It can be in another resource group or subscription."

  validation {
    condition     = can(regex("(?i)^/subscriptions/[^/]+/resourceGroups/[^/]+/providers/Microsoft\\.OperationalInsights/workspaces/[^/]+$", var.workspace_resource_id))
    error_message = "workspace_resource_id must look like /subscriptions/<id>/resourceGroups/<rg>/providers/Microsoft.OperationalInsights/workspaces/<name>."
  }
}

variable "diagnostic_setting_name" {
  type        = string
  default     = "ptu-workbook-apim-logs"
  description = "Name of the diagnostic setting to create on the APIM instance."
}

variable "create_diagnostic_setting" {
  type        = bool
  default     = true
  description = "Create the diagnostic setting. Set to false if a setting already sends GatewayLogs and GatewayLlmLogs to this workspace; Azure rejects a second setting for the same category and workspace."
}

variable "api_names" {
  type        = list(string)
  default     = []
  description = "Names of the APIs that send traffic to the models. Leave empty to apply to all APIs. Each listed API gets its Azure Monitor diagnostic replaced with this configuration."
}
