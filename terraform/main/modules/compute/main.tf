resource "aws_iam_role" "ec2" {
  name = "compute-ec2-role"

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

resource "aws_iam_policy" "jenkins_eks_policy" {
  name        = "jenkins-eks-access"
  description = "Permissions for Jenkins to describe EKS"

  policy = <<POLICY
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "eks:DescribeCluster",
        "eks:ListClusters"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "ssm:GetParameter",
        "ssm:GetParameters"
      ],
      "Resource": "arn:aws:ssm:*:*:parameter/jenkins/eks/*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "kms:Decrypt"
      ],
      "Resource": "*"
    }
  ]
}
POLICY
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "compute-ec2-profile"
  role = aws_iam_role.ec2.name
}

resource "aws_iam_role_policy_attachment" "ssm_managed_instance_core" {
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
  role       = aws_iam_role.ec2.name
}

resource "aws_iam_role_policy_attachment" "jenkins_eks_access" {
  policy_arn = aws_iam_policy.jenkins_eks_policy.arn
  role       = aws_iam_role.ec2.name
}

resource "aws_instance" "git_lab" {
  instance_type          = "t3.large"
  ami                    = data.aws_ami.gitlab.id
  subnet_id              = var.subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.compute_sg.id]
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name
  private_ip             = "10.0.30.144"

  tags = {
    Name = "gitlab"
  }
}

resource "aws_lb_target_group_attachment" "gitlab_attachment" {
  target_group_arn = var.alb_gitlab_tg_arn
  target_id        = aws_instance.git_lab.id
  port             = 80
}

resource "aws_instance" "jenkins_controller" {
  instance_type          = "t3.small"
  ami                    = data.aws_ami.jenkins_controller_ami.id
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name
  subnet_id              = var.subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.compute_sg.id]
  private_ip             = "10.0.11.125"

  # Boots entirely from the pre-baked jenkins_controller AMI (Docker + the
  # jenkins-controller compose stack + Jenkins home volume are already inside
  # it). The EKS cloud is kept in sync at runtime by the on-host reconciler in
  # main/ops/jenkins-eks-reconcile, so no user_data bootstrap is needed here.

  # The live instance was created with user_data; ignore it so removing the old
  # bootstrap script doesn't trigger an in-place user_data update (rejected while
  # running) or a needless replacement. New launches come up clean from the AMI.
  lifecycle {
    ignore_changes = [user_data]
  }

  tags = {
    Name = "jenkins_controller"
  }
}

resource "aws_lb_target_group_attachment" "jenkins_attachment" {
  target_group_arn = var.alb_jenkins_tg_arn
  target_id        = aws_instance.jenkins_controller.id
  port             = 8080
}

output "ec2_profile_name" {
  value       = aws_iam_instance_profile.ec2_profile.name
  description = "value of the EC2 instance profile name to be used in the vault module"
}

output "principal_arn" {
  value       = aws_iam_role.ec2.arn
  description = "ARN of the EC2 role to be used in the vault module"
}

output "jenkins_role_arn" {
  value       = aws_iam_role.ec2.arn
  description = "ARN of the EC2 role to be used in the vault module for Jenkins authentication"
}