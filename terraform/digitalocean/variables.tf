variable "do_token" {
  description = "The token for creater & destroy droplets"
  type        = string
  sensitive   = true
  validation {
    condition     = length(var.do_token) >= 40
    error_message = "DigitalOcean API token must be at least 40 characters long."
  }
}
variable "image" {
  description = "Droplet OS image"
  type        = string
  validation {
    condition     = length(var.do_image) > 6
    error_message = "You have a typo in the image"
  }
}
variable "name" {
  description = "Base name for droplets"
  type        = string
  default     = "web"
}
variable "region" {
  description = "region for droplet"
  type        = string
  validation {
    condition     = length(var.do_region) == 4
    error_message = "You type a wrong region"
  }
}
variable "size" {
  description = "Droplet size"
  type        = string
  default     = "s-1vcpu-2gb"
}
variable "tags" {
  description = "value"
  type        = string
  default     = "value"
}
variable "do_monitoring" {
  description = "Droplet monnitoring"
  type        = bool
}
variable "do_ssh_private_key_path" {
  description = "Path to your SSH private key"
  type        = string
  default     = "~/.ssh/path"
}
variable "do_allow_ssh_only_from" {
  description = "only allow ssh from this ip range"
  type        = list(string)
  default     = ["0.0.0.0/0", "::/0"]
}
variable "ssh_keys" {
  description = "ssh keys listed"
  type        = list(string)
  sensitive   = true
}
