# A tiny root module the terraform-check.yml template is tested against: no provider, no cost.
terraform {
  required_version = ">= 1.10"
}

variable "minutes" {
  description = "Study minutes."
  type        = number
  default     = 90

  validation {
    condition     = var.minutes > 0
    error_message = "Minutes must be positive."
  }
}

output "label" {
  value = var.minutes >= 60 ? "${floor(var.minutes / 60)} h ${var.minutes % 60} min" : "${var.minutes} min"
}
