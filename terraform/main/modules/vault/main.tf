resource "aws_instance" "vault" {
  instance_type          = "t3.medium"
  ami                    = data.aws_ami.vault.id
  iam_instance_profile   = var.ec2_profile_name
  subnet_id              = var.subnet_ids[0]
  vpc_security_group_ids = [aws_security_group.vault_sg.id]
  private_ip             = "10.0.7.24"

  tags = {
    Name = "${var.env}-vault"
  }
}

output "vault_instance" {
  value       = aws_instance.vault
  description = "The Vault EC2 instance"
}