resource "helm_release" "argocd" {
  name             = "argocd"
  repository       = "https://argoproj.github.io/argo-helm"
  chart            = "argo-cd"
  namespace        = "argocd"
  create_namespace = true

  values = [
    yamlencode({
      server = {
        extraArgs = [
          "--insecure",
          "--rootpath", "/argocd",
          "--basehref", "/argocd/"
        ]

        service = {
          type = "NodePort"
          nodePorts = {
            HTTP = 30080
          }
        }

        ingress = {
          enabled = false
        }
      }

      global = {
        nodeSelector = {
          agent_pool = "generic"
        }
      }
    })
  ]
}

resource "kubernetes_secret" "argocd_repo_token" {
  metadata {
    name      = "charts-repo-token"
    namespace = "argocd"
    labels = {
      "argocd.argoproj.io/secret-type" = "repository"
    }
  }

  data = {
    type     = "git"
    url      = "https://oraniumweathers.com/gitlab/Amar/weather_cherts.git"
    username = "Amar"
    password = jsondecode(data.aws_secretsmanager_secret_version.gitlab_token_value.secret_string)["token"]
  }

  # ArgoCD's Helm release creates the "argocd" namespace (create_namespace = true),
  # so the secret must wait for it to exist.
  depends_on = [helm_release.argocd]
}

resource "kubectl_manifest" "weather_app_set" {
  yaml_body = yamlencode({
    apiVersion = "argoproj.io/v1alpha1"
    kind       = "ApplicationSet"
    metadata = {
      name      = "weather-app-set"
      namespace = "argocd"
    }
    spec = {
      generators = [
        {
          git = {
            repoURL  = "https://oraniumweathers.com/gitlab/Amar/weather_cherts.git"
            revision = "main"
            directories = [
              {
                path = "envs/*"
              }
            ]
          }
        }
      ]
      template = {
        metadata = {
          name = "weather-app-{{path.basename}}"
        }
        spec = {
          project = "default"
          source = {
            repoURL        = "https://oraniumweathers.com/gitlab/Amar/weather_cherts.git"
            targetRevision = "main"
            path           = "weather"
            helm = {
              valueFiles = ["/{{path}}/values.yaml"]
            }
          }
          destination = {
            server    = "https://kubernetes.default.svc"
            namespace = "{{path.basename}}"
          }
          syncPolicy = {
            automated = {
              prune    = true
              selfHeal = true
            }
            syncOptions = ["CreateNamespace=true"]
          }
        }
      }
    }
  })

  depends_on = [
    helm_release.argocd,
    kubernetes_secret.argocd_repo_token
  ]
}

