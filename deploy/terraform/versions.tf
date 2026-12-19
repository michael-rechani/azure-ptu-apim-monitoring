terraform {
  required_version = ">= 1.5.0"

  required_providers {
    # azapi is used for every resource because the azurerm APIM diagnostic
    # resources do not expose the LLM logging settings.
    azapi = {
      source  = "Azure/azapi"
      version = "~> 2.0"
    }
  }
}

provider "azapi" {}
