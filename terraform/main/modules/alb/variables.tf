variable "vpc_id" {
  type        = string
  description = "The VPC ID for the ALB, passed from the networking module"
}

variable "subnet_ids" {
  type        = list(string)
  description = "The subnet IDs for the ALB, passed from the networking module"
}