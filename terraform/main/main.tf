module "networking" {
  source      = "./modules/networking"
  local_zone1 = local.zone1
  local_zone2 = local.zone2
  eks_name    = local.eks_name
}

module "eks" {
  source                   = "./modules/eks"
  env                      = var.env
  eks_name                 = local.eks_name
  eks_version              = local.eks_version
  subnet_ids               = module.networking.subnet_ids
  alb_sg_id                = module.alb.alb_sg_id
  vpc_id                   = module.networking.vpc_id
  alb_production_tg_arn    = module.alb.alb_production_tg_arn
  argocd_target_group_arn  = module.alb.alb_argocd_tg_arn
  grafana_target_group_arn = module.alb.alb_grafana_tg_arn
}

module "alb" {
  source     = "./modules/alb"
  vpc_id     = module.networking.vpc_id
  subnet_ids = module.networking.subnet_ids
}

module "compute" {
  source             = "./modules/compute"
  alb_sg_id          = module.alb.alb_sg_id
  alb_gitlab_tg_arn  = module.alb.alb_gitlab_tg_arn
  alb_jenkins_tg_arn = module.alb.alb_jenkins_tg_arn
  subnet_ids         = module.networking.subnet_ids
  vpc_id             = module.networking.vpc_id
  vault_instance     = module.vault.vault_instance
}

module "vault" {
  source           = "./modules/vault"
  vpc_id           = module.networking.vpc_id
  env              = var.env
  subnet_ids       = module.networking.subnet_ids
  ec2_profile_name = module.compute.ec2_profile_name
  jenkins_role_arn = module.compute.jenkins_role_arn
}

module "management" {
  source                    = "./modules/management"
  principal_arn             = module.compute.principal_arn
  cluster_name              = local.eks_name
  cluster_endpoint          = module.eks.cluster_endpoint
  cluster_ca                = module.eks.cluster_certificate_authority_data
  jenkins_pipeline_role_arn = module.eks.jenkins_pipeline_role_arn
  argocd_target_group_arn   = module.alb.alb_argocd_tg_arn
  depends_on                = [module.eks, module.compute]
}
