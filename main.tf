terraform {
  required_version = ">= 1.5.7"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }
}

provider "azurerm" {
  features {}
  subscription_id                 = var.subscription_id
  resource_provider_registrations = "none"
}

variable "subscription_id" {
  description = "Azure subscription ID for the test deployment."
  type        = string
}

variable "location" {
  description = "Azure region for the resource group."
  type        = string
}

variable "name_prefix" {
  description = "Shared prefix for the resource group and all Container Apps."
  type        = string

  validation {
    condition     = can(regex("^[a-z][a-z0-9]*(-[a-z0-9]+)*$", var.name_prefix)) && length(var.name_prefix) <= 23
    error_message = "Use at most 23 lowercase letters, digits, and single hyphens. Start with a letter and end with a letter or digit."
  }
}

variable "cors_allowed_origins" {
  description = "Browser origins permitted by the Container App ingress."
  type        = list(string)
  default     = []
}

variable "container_app_environment_id" {
  description = "Resource ID of the existing Azure Container Apps environment."
  type        = string
}

variable "frontend_image" {
  description = "Pullable frontend image reference, preferably pinned to a digest."
  type        = string
}

# Re-enable these inputs and the backend configuration when testing both APIs.
/*
variable "catalog_image" {
  description = "Pullable Catalog Service image reference."
  type        = string
}

variable "loan_image" {
  description = "Pullable Loan Service image reference."
  type        = string
}

variable "loan_port" {
  description = "HTTP port exposed by the Loan Service image."
  type        = number
  default     = 8000
}
*/

locals {
  frontend_port = 8080
  health_path   = "/healthz"
  # backends = {
  #   catalog = { image = var.catalog_image, port = 8000, external = true }
  #   loan    = { image = var.loan_image, port = var.loan_port, external = false }
  # }
}

moved {
  from = azurerm_resource_group.frontend
  to   = azurerm_resource_group.campus
}

resource "azurerm_resource_group" "campus" {
  name     = "${var.name_prefix}-rg"
  location = var.location
}

resource "azurerm_container_app" "frontend" {
  name                         = "${var.name_prefix}-frontend"
  resource_group_name          = azurerm_resource_group.campus.name
  container_app_environment_id = var.container_app_environment_id
  revision_mode                = "Single"

  ingress {
    external_enabled           = true
    allow_insecure_connections = false
    target_port                = local.frontend_port

    dynamic "cors" {
      for_each = length(var.cors_allowed_origins) > 0 ? [var.cors_allowed_origins] : []

      content {
        allowed_origins = cors.value
      }
    }

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = 0
    max_replicas = 1

    container {
      name   = "frontend"
      image  = var.frontend_image
      cpu    = 0.25
      memory = "0.5Gi"

      startup_probe {
        transport               = "HTTP"
        port                    = local.frontend_port
        path                    = local.health_path
        interval_seconds        = 2
        failure_count_threshold = 30
      }

      readiness_probe {
        transport               = "HTTP"
        port                    = local.frontend_port
        path                    = local.health_path
        success_count_threshold = 1
      }

      liveness_probe {
        transport = "HTTP"
        port      = local.frontend_port
        path      = local.health_path
      }
    }
  }
}

/*
resource "azurerm_container_app" "backend" {
  for_each = local.backends

  name                         = "${var.name_prefix}-${each.key}"
  resource_group_name          = azurerm_resource_group.campus.name
  container_app_environment_id = var.container_app_environment_id
  revision_mode                = "Single"

  ingress {
    external_enabled           = each.value.external
    allow_insecure_connections = false
    target_port                = each.value.port

    traffic_weight {
      latest_revision = true
      percentage      = 100
    }
  }

  template {
    min_replicas = 0
    max_replicas = 1

    container {
      name   = each.key
      image  = each.value.image
      cpu    = 0.25
      memory = "0.5Gi"

      readiness_probe {
        transport               = "TCP"
        port                    = each.value.port
        success_count_threshold = 1
      }
    }
  }
}
*/

output "frontend_url" {
  description = "Public HTTPS URL of the frontend."
  value       = "https://${azurerm_container_app.frontend.ingress[0].fqdn}"
}

output "resource_group_name" {
  description = "Name of the shared Azure resource group."
  value       = azurerm_resource_group.campus.name
}

output "frontend_app_name" {
  description = "Name of the frontend Container App."
  value       = azurerm_container_app.frontend.name
}

output "container_app_names" {
  description = "Azure Container App names by service."
  value       = { frontend = azurerm_container_app.frontend.name }
}
