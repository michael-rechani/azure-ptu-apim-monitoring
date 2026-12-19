// Optional: turns on the APIM logging that the PTU workbook reads.
// The workbook itself (deploy/azuredeploy.json) does not need this file.
targetScope = 'resourceGroup'

@description('Name of the existing API Management instance in this resource group.')
param apimName string

@description('Resource ID of the Log Analytics workspace that receives the logs. It can be in another resource group or subscription.')
param workspaceResourceId string

@description('Name of the diagnostic setting to create on the APIM instance.')
param diagnosticSettingName string = 'ptu-workbook-apim-logs'

@description('Create the diagnostic setting. Set to false if a setting already sends GatewayLogs and GatewayLlmLogs to this workspace; Azure rejects a second setting for the same category and workspace.')
param createDiagnosticSetting bool = true

@description('Names of the APIs that send traffic to the models. Leave empty to apply to all APIs. Each listed API gets its Azure Monitor diagnostic replaced with this configuration.')
param apiNames array = []

var azureMonitorLoggerId = '/loggers/azuremonitor'

// 100% sampling and token usage logging. Prompt and completion text stay off.
var diagnosticProperties = {
  loggerId: azureMonitorLoggerId
  sampling: {
    samplingType: 'fixed'
    percentage: 100
  }
  largeLanguageModel: {
    logs: 'enabled'
  }
}

resource apim 'Microsoft.ApiManagement/service@2024-06-01-preview' existing = {
  name: apimName
}

resource diagnosticSetting 'Microsoft.Insights/diagnosticSettings@2021-05-01-preview' = if (createDiagnosticSetting) {
  name: diagnosticSettingName
  scope: apim
  properties: {
    workspaceId: workspaceResourceId
    logAnalyticsDestinationType: 'Dedicated'
    logs: [
      {
        category: 'GatewayLogs'
        enabled: true
      }
      {
        category: 'GatewayLlmLogs'
        enabled: true
      }
    ]
  }
}

resource allApisDiagnostic 'Microsoft.ApiManagement/service/diagnostics@2024-06-01-preview' = if (empty(apiNames)) {
  parent: apim
  name: 'azuremonitor'
  properties: diagnosticProperties
}

resource apis 'Microsoft.ApiManagement/service/apis@2024-06-01-preview' existing = [for apiName in apiNames: {
  parent: apim
  name: apiName
}]

resource apiDiagnostics 'Microsoft.ApiManagement/service/apis/diagnostics@2024-06-01-preview' = [for (apiName, i) in apiNames: {
  parent: apis[i]
  name: 'azuremonitor'
  properties: diagnosticProperties
}]
