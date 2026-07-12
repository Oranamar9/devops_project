# IRSA for default/jenkins-admin so Terraform in Jenkins agent pods can use AWS APIs
# (no EC2 IMDS inside containers — credentials come from the projected service account token).

data "tls_certificate" "eks_oidc" {
  url = aws_eks_cluster.eks.identity[0].oidc[0].issuer
}

resource "aws_iam_openid_connect_provider" "eks" {
  client_id_list  = ["sts.amazonaws.com"]
  thumbprint_list = [data.tls_certificate.eks_oidc.certificates[0].sha1_fingerprint]
  url             = aws_eks_cluster.eks.identity[0].oidc[0].issuer

  tags = {
    Name = "${var.env}-${var.eks_name}-eks-oidc"
  }
}

locals {
  oidc_host = replace(aws_iam_openid_connect_provider.eks.url, "https://", "")
}

resource "aws_iam_role" "jenkins_pipeline_role" {
  name = "${var.env}-${var.eks_name}-jenkins-pipeline"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = "sts:AssumeRoleWithWebIdentity"
        Principal = {
          Federated = aws_iam_openid_connect_provider.eks.arn
        }
        Condition = {
          StringEquals = {
            "${local.oidc_host}:aud" = "sts.amazonaws.com"
            "${local.oidc_host}:sub" = "system:serviceaccount:default:jenkins-admin"
          }
        }
      }
    ]
  })

  tags = {
    Name = "${var.env}-${var.eks_name}-jenkins-pipeline"
  }
}

# Broad access for full-stack terraform/main applies from CI. Tighten to least-privilege when possible.
resource "aws_iam_role_policy_attachment" "jenkins_pipeline_admin" {
  role       = aws_iam_role.jenkins_pipeline_role.name
  policy_arn = "arn:aws:iam::aws:policy/AdministratorAccess"
}

