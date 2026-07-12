data "aws_ami" "vault" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "name"
    values = ["vault_ami*"]
  }
}