variable "aws_region" {
  description = "Region AWS for VPN deployment"
  type        = string
  default     = "eu-central-1"
}

variable "ubuntu_version" {
  description = "Ubuntu LTS version"
  type        = string
  default     = "26.04"
}

variable "instance_type" {
  description = "Type of EC2 instance"
  type        = string
  default     = "t3.micro"
}
variable "custom_ami_id" {
  description = "Workaround to use EC2 despite unknown limitations"
  type        = string
  default     = ""
}

variable "allowed_ssh_cidr" {
  description = "IP address or a pool, whithin which SSH access is allowed"
  type        = string
  default     = "0.0.0.0/0"
}