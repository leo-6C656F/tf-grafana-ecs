variable "name" {
    description = "Name of the project"
    type        = string
    default     = "tf-grafana"
}

variable "env" {
    description = "Environment name (dev, staging, prod)"
    type        = string
    default     = "prod"

    validation {
        condition     = contains(["dev", "staging", "prod"], var.env)
        error_message = "Environment must be one of: dev, staging, prod"
    }
}

variable "terraform_prefix" {
    description = "Prefix for Terraform-generated resources"
    type        = string
    default     = "tfg"
}

variable "team" {
    description = "Team responsible for the infrastructure"
    type        = string
    default     = "sre"
}

variable "product" {
    description = "Product name"
    type        = string
    default     = "terraform"
}

variable "description" {
    description = "Description for resources"
    type        = string
    default     = "Created via Terraform"
}

variable "grafanaPlugins" {
    description = "List of Grafana plugins to install"
    type        = list(string)
    default     = ["Grafana Variable"]
}

variable "dataSourceCloudWatch" {
    description = "CloudWatch data source configuration"
    type        = string
    default     = ""
}

variable "dataSourceAthena" {
    description = "Athena data source configuration"
    type        = string
    default     = ""
}

variable "dataSourceXray" {
    description = "X-Ray data source configuration"
    type        = string
    default     = ""
}

variable "dataSourceBigQuery" {
    description = "BigQuery data source configuration"
    type        = string
    default     = ""
}

variable "kmsAlias" {
    description = "KMS key alias (e.g., sre/grafana)"
    type        = string
}

variable "whiteListIP" {
    description = "List of IP addresses/CIDR blocks to allow through WAF"
    type        = list(string)

    validation {
        condition = alltrue([
            for ip in var.whiteListIP : can(cidrhost(ip, 0))
        ])
        error_message = "All whiteListIP entries must be valid CIDR blocks (e.g., 1.2.3.4/32 or 0.0.0.0/0)"
    }
}

variable "domain" {
    description = "Domain name for Grafana (e.g., grafana.company.com)"
    type        = string

    validation {
        condition     = can(regex("^[a-z0-9.-]+\\.[a-z]{2,}$", var.domain))
        error_message = "Domain must be a valid domain name (e.g., grafana.example.com)"
    }
}

variable "aws_region" {
    description = "AWS region for deployment"
    type        = string
    default     = "us-east-2"
}