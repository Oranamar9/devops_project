resource "aws_iam_role" "nodes" {
  name = "${var.env}-${var.eks_name}-eks-nodes"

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

resource "aws_launch_template" "eks_nodes" {
  name_prefix            = "${var.env}-${var.eks_name}-nodes-"
  instance_type          = "t3.medium"
  vpc_security_group_ids = [aws_eks_cluster.eks.vpc_config[0].cluster_security_group_id]
  tag_specifications {
    resource_type = "instance"
    tags = {
      Name = "${var.env}-${var.eks_name}-node"
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_eks_node_group" "main" {
  cluster_name = aws_eks_cluster.eks.name
  # version         = local.eks_version
  node_group_name = "${var.env}-${var.eks_name}-main-nodes"
  node_role_arn   = aws_iam_role.nodes.arn

  subnet_ids = [
    var.subnet_ids[0],
    var.subnet_ids[1],
  ]

  capacity_type = "ON_DEMAND"

  launch_template {
    name    = aws_launch_template.eks_nodes.name
    version = aws_launch_template.eks_nodes.latest_version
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
    env = "prod"
  }

  tags = {
    Name = "${var.env}-${var.eks_name}-main-nodes"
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

resource "aws_security_group_rule" "nodes_allow_alb" {
  type                     = "ingress"
  from_port                = 30005
  to_port                  = 30005
  protocol                 = "tcp"
  security_group_id        = aws_eks_cluster.eks.vpc_config[0].cluster_security_group_id
  source_security_group_id = var.alb_sg_id
}

resource "aws_security_group_rule" "nodes_allow_alb_argocd" {
  type                     = "ingress"
  from_port                = 30080
  to_port                  = 30080
  protocol                 = "tcp"
  security_group_id        = aws_eks_cluster.eks.vpc_config[0].cluster_security_group_id
  source_security_group_id = var.alb_sg_id
}

resource "aws_security_group_rule" "generic_nodes_allow_grafana" {
  type                     = "ingress"
  from_port                = 32000
  to_port                  = 32000
  protocol                 = "tcp"
  security_group_id        = aws_eks_cluster.eks.vpc_config[0].cluster_security_group_id
  source_security_group_id = var.alb_sg_id
}

resource "aws_autoscaling_attachment" "eks_asg_attachment" {
  autoscaling_group_name = aws_eks_node_group.main.resources[0].autoscaling_groups[0].name
  lb_target_group_arn    = var.alb_production_tg_arn
}

resource "aws_eks_node_group" "generic" {
  cluster_name = aws_eks_cluster.eks.name
  # version         = local.eks_version
  node_group_name = "${var.env}-${var.eks_name}-generic-nodes"
  node_role_arn   = aws_iam_role.nodes.arn


  subnet_ids = [
    var.subnet_ids[0],
    var.subnet_ids[1],
  ]

  capacity_type = "ON_DEMAND"

  launch_template {
    name    = aws_launch_template.eks_nodes.name
    version = aws_launch_template.eks_nodes.latest_version
  }

  scaling_config {
    desired_size = 1
    max_size     = 3
    min_size     = 1
  }

  update_config {
    max_unavailable = 1
  }

  labels = {
    agent_pool = "generic"
  }

  tags = {
    Name = "${var.env}-${var.eks_name}-generic-nodes"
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

resource "aws_autoscaling_attachment" "eks_nodes_attachment" {
  autoscaling_group_name = aws_eks_node_group.generic.resources[0].autoscaling_groups[0].name
  lb_target_group_arn    = var.argocd_target_group_arn
}

resource "aws_autoscaling_attachment" "grafana_attachment" {
  autoscaling_group_name = aws_eks_node_group.generic.resources[0].autoscaling_groups[0].name
  lb_target_group_arn    = var.grafana_target_group_arn
}