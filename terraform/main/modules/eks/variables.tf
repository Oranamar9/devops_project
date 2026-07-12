variable "env" {
  type        = string
  description = "The environment name passed from the root module"
}

variable "eks_name" {
  type        = string
  description = "The name of the EKS cluster"
}

variable "eks_version" {
  type        = string
  description = "The version of the EKS cluster"
}

variable "subnet_ids" {
  type        = list(string)
  description = "List of all subnet IDs from networking module"
}

variable "alb_sg_id" {
  type        = string
  description = "The security group ID for the ALB from the networking module"
}

variable "vpc_id" {
  type        = string
  description = "The VPC ID from the networking module"
}

variable "alb_production_tg_arn" {
  type        = string
  description = "The ARN of the Production target group for the ALB from the ALB module"
}

variable "argocd_target_group_arn" {
  type        = string
  description = "The ARN of the ArgoCD target group for the ALB from the ALB module"
}

variable "grafana_target_group_arn" {
  type        = string
  description = "The ARN of the Grafana target group for the ALB from the ALB module"
}