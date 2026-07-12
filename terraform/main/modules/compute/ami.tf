resource "null_resource" "backup_all" {
  triggers = {
    gitlab_id  = aws_instance.git_lab.id
    jenkins_id = aws_instance.jenkins_controller.id
    vault_id   = var.vault_instance.id
  }

  provisioner "local-exec" {
    when    = destroy
    command = <<EOF
      set -euo pipefail
      export AWS_DEFAULT_REGION=eu-north-1
      export PATH="$PATH:/usr/local/bin:/usr/bin:/bin"

      DATE=$(date +%Y-%m-%d-%H-%M)
      IDS="${self.triggers.gitlab_id} ${self.triggers.jenkins_id} ${self.triggers.vault_id}"

      echo "--- Step 1: Stopping instances for consistent backup ---"
      aws ec2 stop-instances --region eu-north-1 --instance-ids $IDS

      echo "--- Step 2: Waiting for instances to be fully STOPPED (this takes a minute) ---"
      aws ec2 wait instance-stopped --region eu-north-1 --instance-ids $IDS

      echo "--- Step 3: Creating AMIs ---"
      aws ec2 create-image --region eu-north-1 --instance-id ${self.triggers.gitlab_id} --name "git_lab_ami_$DATE" --no-reboot
      aws ec2 create-image --region eu-north-1 --instance-id ${self.triggers.jenkins_id} --name "jenkins_controller_ami_$DATE" --no-reboot
      aws ec2 create-image --region eu-north-1 --instance-id ${self.triggers.vault_id} --name "vault_ami_$DATE" --no-reboot

      echo "--- Step 4: Final safety wait before Terraform terminates instances ---"
      sleep 15
      echo "Backups triggered successfully!"
    EOF
  }

  depends_on = [
    aws_instance.git_lab,
    aws_instance.jenkins_controller,
    var.vault_instance,
  ]
}

