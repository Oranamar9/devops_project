variable "env" {
  type        = string
  description = "The environment name passed from the root module"
  default     = "main"
}

variable "alb_sg_id" {
  type        = string
  description = "The security group ID for the ALB, passed from the alb module"
}

variable "alb_gitlab_tg_arn" {
  type        = string
  description = "The target group ARN for the GitLab ALB, passed from the alb module"
}

variable "alb_jenkins_tg_arn" {
  type        = string
  description = "The target group ARN for the Jenkins ALB, passed from the alb module"
}

variable "subnet_ids" {
  type        = list(string)
  description = "List of subnet IDs for the compute instances, passed from the network module"
}

variable "vpc_id" {
  type        = string
  description = "The VPC ID for the compute instances, passed from the network module"
}

variable "vault_instance" {
  type        = any
  description = "The Vault EC2 instance, passed from the vault module"
}