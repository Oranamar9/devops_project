resource "kubernetes_service_account_v1" "jenkins_admin" {
  metadata {
    name      = "jenkins-admin"
    namespace = "default"
    annotations = {
      "eks.amazonaws.com/role-arn" = var.jenkins_pipeline_role_arn
    }
  }
}

resource "kubernetes_secret_v1" "jenkins_admin_token" {
  metadata {
    name      = "jenkins-admin-token"
    namespace = "default"
    annotations = {
      "kubernetes.io/service-account.name" = kubernetes_service_account_v1.jenkins_admin.metadata[0].name
    }
  }

  type                           = "kubernetes.io/service-account-token"
  wait_for_service_account_token = true
}

resource "kubernetes_role_v1" "jenkins_pod_manager" {
  metadata {
    name      = "jenkins-pod-manager"
    namespace = "default"
  }

  rule {
    api_groups = [""]
    resources  = ["pods", "pods/exec", "pods/log", "events", "namespaces"]
    verbs      = ["get", "list", "watch", "create", "delete", "patch"]
  }
}

resource "kubernetes_role_binding_v1" "jenkins_binding" {
  metadata {
    name      = "jenkins-role-binding"
    namespace = "default"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role_v1.jenkins_pod_manager.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = kubernetes_service_account_v1.jenkins_admin.metadata[0].name
    namespace = "default"
  }
}

resource "aws_eks_access_entry" "jenkins_controller" {
  cluster_name  = var.cluster_name
  principal_arn = var.principal_arn
  type          = "STANDARD"
}

resource "aws_eks_access_entry" "jenkins_pipeline" {
  cluster_name  = var.cluster_name
  principal_arn = var.jenkins_pipeline_role_arn
  type          = "STANDARD"
}

resource "kubernetes_cluster_role_binding_v1" "jenkins_admin_binding" {
  metadata {
    name = "jenkins-admin-global-binding"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }

  subject {
    kind      = "ServiceAccount"
    name      = "jenkins-admin"
    namespace = "default"
  }
}

resource "aws_eks_access_policy_association" "jenkins_pipeline_admin" {
  cluster_name  = var.cluster_name
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"
  principal_arn = var.jenkins_pipeline_role_arn

  access_scope {
    type = "cluster"
  }
  depends_on = [aws_eks_access_entry.jenkins_pipeline]
}