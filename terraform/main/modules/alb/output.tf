output "alb_sg_id" {
  value       = aws_security_group.alb_sg.id
  description = "value of the security group for the ALB"
}

output "alb_jenkins_tg_arn" {
  value       = aws_lb_target_group.jenkins_tg.arn
  description = "ARN of the Jenkins target group for the ALB"
}

output "alb_gitlab_tg_arn" {
  value       = aws_lb_target_group.gitlab_tg.arn
  description = "ARN of the GitLab target group for the ALB"
}

output "alb_production_tg_arn" {
  value       = aws_lb_target_group.production_tg.arn
  description = "ARN of the Production target group for the ALB"
}

output "alb_argocd_tg_arn" {
  value       = aws_lb_target_group.argocd_tg.arn
  description = "ARN of the ArgoCD target group for the ALB"
}

output "alb_grafana_tg_arn" {
  value       = aws_lb_target_group.grafana_tg.arn
  description = "ARN of the Grafana target group for the ALB"
}