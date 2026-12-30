terraform {
  required_version = ">= 1.7.0, < 2.0.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.90"
    }
  }
}

provider "aws" {
  region = var.region
  default_tags {
    tags = { Project = "harbor-lab", Environment = "demo" }
  }
}

variable "region" {
  type    = string
  default = "ap-south-1"
  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]+$", var.region))
    error_message = "Use a standard commercial region such as ap-south-1."
  }
}

variable "viewer_cidr" {
  description = "Single public IPv4 address for the demo viewer, in /32 notation."
  type        = string
  validation {
    condition     = can(cidrnetmask(var.viewer_cidr)) && endswith(var.viewer_cidr, "/32")
    error_message = "Restrict HTTP to one IPv4 /32 address."
  }
}

data "aws_ssm_parameter" "linux" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

resource "aws_vpc" "network" {
  cidr_block           = "10.42.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = { Name = "harbor" }
}

resource "aws_subnet" "web" {
  vpc_id     = aws_vpc.network.id
  cidr_block = cidrsubnet(aws_vpc.network.cidr_block, 8, 1)
  tags       = { Name = "harbor-web" }
}

resource "aws_internet_gateway" "edge" {
  vpc_id = aws_vpc.network.id
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.network.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.edge.id
  }
}

resource "aws_route_table_association" "web" {
  subnet_id      = aws_subnet.web.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "web" {
  name_prefix = "harbor-"
  description = "Allow HTTP from the lab viewer and outbound package downloads"
  vpc_id      = aws_vpc.network.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = [var.viewer_cidr]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_instance" "web" {
  depends_on                  = [aws_route_table_association.web]
  ami                         = data.aws_ssm_parameter.linux.value
  instance_type               = "t3.micro"
  subnet_id                   = aws_subnet.web.id
  vpc_security_group_ids      = [aws_security_group.web.id]
  associate_public_ip_address = true
  user_data_replace_on_change = true
  user_data = templatefile("${path.module}/bootstrap.sh.tftpl", {
    page   = filebase64("${path.module}/index.html")
    region = var.region
    subnet = aws_subnet.web.cidr_block
  })
  metadata_options {
    http_tokens = "required"
  }
  root_block_device {
    encrypted             = true
    volume_type           = "gp3"
    delete_on_termination = true
  }
  tags = { Name = "harbor-web" }
}

output "demo_url" {
  description = "Wait for cloud-init, then open from the approved IPv4 address."
  value       = "http://${aws_instance.web.public_ip}/"
}
