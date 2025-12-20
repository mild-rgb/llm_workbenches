variable "aws_region" {
  type    = string
  default = "eu-north-1"
}

variable "name_prefix" {
  type    = string
  default = "workbench"
}

# Packer sets ami_name = "packer-t3-workbench"
# If you later change it to include build timestamps, keep the wildcard.
variable "ami_name_filter" {
  type        = string
  description = "AMI name filter. Use exact or wildcard."
  default     = "packer-t3-workbench*"
}

variable "ami_owners" {
  type        = list(string)
  description = "Use [\"self\"] if the AMI is in your account; otherwise include the sharing account ID."
  default     = ["self"]
}

variable "instance_type" {
  type    = string
  default = "t3.xlarge"
}

variable "ssh_key_name" {
  type        = string
  description = "Existing EC2 key pair name for SSH (recommended)."
  default     = null
}

variable "allowed_ssh_cidr" {
  type        = string
  description = "CIDR allowed to SSH (use your public IP/32)."
  default     = "0.0.0.0/0"
}

variable "git_pat_secret_name" {
  type        = string
  description = "Secrets Manager secret name holding the Git PAT (raw token or JSON)."
}

variable "repo_https_url" {
  type        = string
  description = "HTTPS clone URL, e.g. https://github.com/ORG/REPO.git"
}
