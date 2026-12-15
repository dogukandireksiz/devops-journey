variable "my_ip" {
  type        = string
  description = "My public IP address in CIDR format (x.x.x.x/32). Only this IP can connect with SSH."
}

variable "server_count" {
  type    = number
  default = 1
  validation {
    condition     = var.server_count <= 3 && var.server_count >= 1
    error_message = "Server count must be in between 3 and 1"
  }
}

variable "ssh_public_key_path" {
  type        = string
  default     = "~/.ssh/devops-journey.pub"
  description = "Path to the SSH public key uploaded to AWS as the key pair"
}
