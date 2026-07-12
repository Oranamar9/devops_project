variable "local_zone1" {
  type        = string
  description = "The availability zone for the first private subnet"
}

variable "local_zone2" {
  type        = string
  description = "The availability zone for the second private subnet"
}

variable "eks_name" {
  type        = string
  description = "The name of the EKS cluster for tagging purposes"
}