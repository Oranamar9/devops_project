variable "vpc_id" {
  type        = string
  description = "The VPC ID for the compute instances, passed from the network module"
}

variable "env" {
  type        = string
  description = "The environment name passed from the root module"
  default     = "main"
}

variable "subnet_ids" {
  type        = list(string)
  description = "List of subnet IDs for the compute instances, passed from the network module"
}

variable "ec2_profile_name" {
  type        = string
  description = "The name of the EC2 instance profile to be used for the Vault instance, passed from the compute module"
}

variable "jenkins_role_arn" {
  type        = string
  description = "The ARN of the EC2 role to be used for Jenkins authentication in Vault, passed from the compute module"
}