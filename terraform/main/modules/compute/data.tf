data "aws_ami" "gitlab" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = ["git_lab_ami*"]
  }
}

# Then reference: data.aws_ami.gitlab.id

data "aws_ami" "jenkins_controller_ami" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = ["jenkins_controller_ami*"]
  }
}

# Then reference: data.aws_ami.jenkins_controller_ami.id