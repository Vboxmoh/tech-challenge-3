variable "aws_region" {
  description = "AWS region where all resources will be deployed"
  type        = string
  default     = "eu-west-3"
}

variable "project_name" {
  description = "Prefix used for all resource names"
  type        = string
  default     = "tc3"
}

variable "ami_id" {
  description = "Ubuntu 22.04 LTS AMI for eu-west-3"
  type        = string
  default     = "ami-0160e8d70ebc43ee1" # Ubuntu 22.04 LTS eu-west-3 (Paris)
}

variable "instance_type" {
  description = "EC2 instance type (t3.micro = free tier)"
  type        = string
  default     = "t3.micro"
}

variable "key_pair_name" {
  description = "Name of the existing AWS key pair for SSH access"
  type        = string
  default     = "project-key"
}

variable "your_ip" {
  description = "Allowed CIDR for SSH access"
  type        = string
  default     = "0.0.0.0/0"
}

variable "s3_bucket_name" {
  description = "Unique name for the S3 bucket"
  type        = string
  default     = "tc3-assets-bucket"
}