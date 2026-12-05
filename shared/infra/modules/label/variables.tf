variable "project" {
  description = "Project tag applied to every resource."
  type        = string
  default     = "ops-agent-era"
}

variable "post" {
  description = "Post number, for example 01."
  type        = string
}

variable "owner" {
  description = "Owner tag (your name or handle). Do not use an email if you publish screenshots."
  type        = string
}

variable "environment" {
  description = "Deployment environment tag."
  type        = string
  default     = "sandbox"
}

variable "extra" {
  description = "Additional tags merged on top of the standard set."
  type        = map(string)
  default     = {}
}
