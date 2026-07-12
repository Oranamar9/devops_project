resource "aws_iam_role" "nodes" {
  name = "${var.env}-${data.aws_eks_cluster.cluster_name.name}-eks-nodes"

  assume_role_policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "sts:AssumeRole",
      "Principal": {
        "Service": "ec2.amazonaws.com"
      }
    }
  ]
}
POLICY
}

# This policy now includes AssumeRoleForPodIdentity for the Pod Identity Agent
resource "aws_iam_role_policy_attachment" "amazon_eks_worker_node_policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSWorkerNodePolicy"
  role       = aws_iam_role.nodes.name
}

resource "aws_iam_role_policy_attachment" "amazon_eks_cni_policy" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKS_CNI_Policy"
  role       = aws_iam_role.nodes.name
}

resource "aws_iam_role_policy_attachment" "amazon_ec2_container_registry_read_only" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly"
  role       = aws_iam_role.nodes.name
}

resource "aws_launch_template" "eks_nodes_pipeline" {
  name_prefix            = "${var.env}-${data.aws_eks_cluster.cluster_name.name}-nodes-"
  instance_type          = "t3.medium"
  vpc_security_group_ids = [data.aws_eks_cluster.cluster_name.vpc_config[0].cluster_security_group_id]
  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.env}-${data.aws_eks_cluster.cluster_name.name}-node"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_eks_node_group" "main" {
  cluster_name = data.aws_eks_cluster.cluster_name.name
  # version         = local.eks_version
  node_group_name = "${var.env}-${data.aws_eks_cluster.cluster_name.name}-pipeline-nodes"
  node_role_arn   = aws_iam_role.nodes.arn

  subnet_ids = data.aws_eks_cluster.cluster_name.vpc_config[0].subnet_ids

  capacity_type = "ON_DEMAND"

  launch_template {
    name    = aws_launch_template.eks_nodes_pipeline.name
    version = aws_launch_template.eks_nodes_pipeline.latest_version
  }

  scaling_config {
    desired_size = 2
    max_size     = 3
    min_size     = 1
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    env = var.env
  }

  tags = {
    Name = "${var.env}-${data.aws_eks_cluster.cluster_name.name}-pipeline-nodes"
  }

  depends_on = [
    aws_iam_role_policy_attachment.amazon_eks_worker_node_policy,
    aws_iam_role_policy_attachment.amazon_eks_cni_policy,
    aws_iam_role_policy_attachment.amazon_ec2_container_registry_read_only,
  ]

  # Allow external changes without Terraform plan difference
  lifecycle {
    ignore_changes = [scaling_config[0].desired_size]
  }
}

