data "aws_route53_zone" "selected" {
  name         = "oraniumweathers.com."
  private_zone = false
}