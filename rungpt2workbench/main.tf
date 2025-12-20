terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

# --- Find the latest AMI built by Packer ---
data "aws_ami" "workbench_latest" {
  most_recent = true
  owners      = var.ami_owners

  filter {
    name   = "name"
    values = [var.ami_name_filter]
  }

  # ensure it is available
  filter {
    name   = "state"
    values = ["available"]
  }
}  
##^defining the name of the api 


# --- Default VPC/Subnet (simple baseline) ---
data "aws_vpc" "default" {
  default = true
}

data "aws_subnets" "default_vpc" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.default.id]
  }
}
##^setting up subnets 

resource "aws_security_group" "ec2" {
  name        = "${var.name_prefix}-sg"
  description = "Security group for ${var.name_prefix}"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "SSH"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  # Outbound: allow HTTPS for git pulls + package installs (and everything else by default).
  egress {
    description = "All outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name = "${var.name_prefix}-sg"
  }
}
##^setting up security groups inside that subnet 

# --- IAM role for EC2 to read the Git PAT secret only ---
data "aws_iam_policy_document" "ec2_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"                    
      identifiers = ["ec2.amazonaws.com"]
    }
  }
}
##data source which creates a role for iam 
##this policy is 
##allowing something to achieve a role 
##this thing is a service 
##specifically, an ec2 instance 

resource "aws_iam_role" "ec2" {
  name               = "${var.name_prefix}-role"
  assume_role_policy = data.aws_iam_policy_document.ec2_assume.json
}
##create this iam role resource called ec2 which will be known by name given in var.name prefix 
##and assume the role policy described in the policy document. the policy document is compiled to json 

data "aws_secretsmanager_secret" "git_pat" {
  name = var.git_pat_secret_name 
}
#just define the secret name 

data "aws_iam_policy_document" "read_git_pat" {
  statement {
    actions   = ["secretsmanager:GetSecretValue"]
    resources = [data.aws_secretsmanager_secret.git_pat.arn]
  }
}
##create another policy document 
##this one states that secret values can be obtained 
##and specifies which one
##another policy document is needed as they describe entirely different policies 

resource "aws_iam_policy" "read_git_pat" {
  name   = "${var.name_prefix}-read-git-pat"
  policy = data.aws_iam_policy_document.read_git_pat.json
}
##create an iam policy called read_git_pat
##with a policy defined in the read_git_pat policy document 

resource "aws_iam_role_policy_attachment" "read_git_pat" {
  role       = aws_iam_role.ec2.name
  policy_arn = aws_iam_policy.read_git_pat.arn
}
##create a resource which attaches the policy 

resource "aws_iam_instance_profile" "ec2" {
  name = "${var.name_prefix}-profile"
  role = aws_iam_role.ec2.name
}

# --- EC2 instance ---
resource "aws_instance" "this" {
  ami                         = data.aws_ami.workbench_latest.id
  instance_type               = var.instance_type
  subnet_id                   = data.aws_subnets.default_vpc.ids[0]
  vpc_security_group_ids      = [aws_security_group.ec2.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2.name
  key_name                    = var.ssh_key_name
  associate_public_ip_address = true

  # Match your Packer root volume (38GB gp3)
  root_block_device {
    volume_size           = 38
    volume_type           = "gp3"
    delete_on_termination = true
  }

  # IMDSv2
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  user_data = <<-EOF
    #!/bin/bash
    set -euo pipefail

    export DEBIAN_FRONTEND=noninteractive
    apt-get update -y
    apt-get install -y git awscli jq ca-certificates

    REGION="${var.aws_region}"
    SECRET_ID="${data.aws_secretsmanager_secret.git_pat.arn}"

    # Fetch SecretString (either raw token OR JSON)
    SECRET_STRING="$(aws secretsmanager get-secret-value \
      --region "$REGION" \
      --secret-id "$SECRET_ID" \
      --query SecretString --output text)"

    # If your secret is JSON like {"token":"..."} use:
    # PAT="$(echo "$SECRET_STRING" | jq -r .token)"
    PAT="$SECRET_STRING"

    # One-time non-persistent credentials: GIT_ASKPASS
    cat >/tmp/askpass.sh <<'SH'
    #!/bin/sh
    echo "$GIT_PAT"
SH
    chmod 700 /tmp/askpass.sh

    export GIT_PAT="$PAT"
    export GIT_ASKPASS=/tmp/askpass.sh
    export GIT_TERMINAL_PROMPT=0

    mkdir -p /opt/myapp
    git clone "${var.repo_https_url}" /opt/myapp

    unset GIT_PAT GIT_ASKPASS GIT_TERMINAL_PROMPT
    shred -u /tmp/askpass.sh

    # Optional: make ubuntu own it
    if id ubuntu >/dev/null 2>&1; then
      chown -R ubuntu:ubuntu /opt/myapp || true
    fi
  EOF

  tags = {
    Name = "${var.name_prefix}-ec2"
  }
}
