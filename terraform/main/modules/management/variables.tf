variable "principal_arn" {
  type        = string
  description = "ARN of the EC2 role to be used in the vault module"
}

variable "cluster_name" {
  type        = string
  description = "The name of the EKS cluster to be used in the kubernetes provider configuration"
}

variable "cluster_endpoint" {
  type        = string
  description = "EKS API server endpoint, published to SSM for the Jenkins controller"
}

variable "cluster_ca" {
  type        = string
  description = "Base64-encoded EKS cluster CA certificate, published to SSM for the Jenkins controller"
}

#variable "jenkins_admin_role_arn" {
#  type        = string
#  description = "ARN of the Jenkins admin role to be used in the RBAC configuration"
#}

variable "jenkins_pipeline_role_arn" {
  type        = any
  description = "ARN of the Jenkins pipeline role to be used in the RBAC configuration"
}

variable "argocd_target_group_arn" {
  type        = string
  description = "ARN of the ArgoCD target group for the ALB"
}

