data "aws_secretsmanager_secret" "gitlab_token_meta" {
  name = "terraform_gitlab_access"
}


data "aws_secretsmanager_secret_version" "gitlab_token_value" {
  secret_id = data.aws_secretsmanager_secret.gitlab_token_meta.id
}