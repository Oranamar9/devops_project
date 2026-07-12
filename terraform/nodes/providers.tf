provider "aws" {
  region = "eu-north-1"
}

provider "kubernetes" {
  host                   = data.aws_eks_cluster.cluster_name.endpoint
  cluster_ca_certificate = base64decode(data.aws_eks_cluster.cluster_name.certificate_authority[0].data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", data.aws_eks_cluster.cluster_name.name, "--region", "eu-north-1"]
  }
}

terraform {
  required_version = ">= 1.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.53"
    }
  }

  backend "s3" {
    bucket         = "oranium-terraform-state"
    region         = "eu-north-1"
    use_lockfile   = true
    encrypt        = true
    key            = "app-nodes/default.tfstate"
  }
}