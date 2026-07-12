# Publishes the EKS connection details + a long-lived jenkins-admin token so the
# Jenkins controller can keep its "main" Kubernetes cloud pointed at the current
# cluster. The on-host reconciler (main/ops/jenkins-eks-reconcile) reads these to
# detect endpoint drift after a cluster recreate. Parameter names are fixed
# literals referenced by that script to avoid a Terraform dependency cycle.

resource "aws_ssm_parameter" "eks_endpoint" {
  name  = "/jenkins/eks/endpoint"
  type  = "String"
  value = var.cluster_endpoint
}

resource "aws_ssm_parameter" "eks_ca" {
  name  = "/jenkins/eks/ca"
  type  = "SecureString"
  value = var.cluster_ca
}

resource "aws_ssm_parameter" "eks_token" {
  name  = "/jenkins/eks/token"
  type  = "SecureString"
  value = kubernetes_secret_v1.jenkins_admin_token.data["token"]
}
