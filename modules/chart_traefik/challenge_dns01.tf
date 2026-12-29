locals {
  dns01_provider = var.cloud_provider == "kob" ? try(data.kubernetes_secret.dns01_challenge[0].data["provider"], "manual") : ""
  use_dns01      = var.cloud_provider == "kob" && local.dns01_provider != "" && local.dns01_provider != "manual"

  dns01_values = local.use_dns01 ? yamlencode({
    envFrom = [
      {
        secretRef = {
          name = kubernetes_secret.dns01_challenge[0].metadata[0].name
        }
      }
    ]
    certificatesResolvers = {
      letsencrypt = {
        acme = {
          email   = var.certificate_email
          storage = "/data/acme.json"
          dnsChallenge = {
            provider = local.dns01_provider
            propagation = {
              delayBeforeChecks = "30s"
            }
            resolvers = ["1.1.1.1:53", "8.8.8.8:53"]
          }
        }
      }
    }
    ports = {
      websecure = {
        http = {
          tls = {
            enabled      = true
            certResolver = "letsencrypt"
            domains = [
              {
                main = var.cluster_domain
                sans = ["*.${var.cluster_domain}"]
              }
            ]
          }
        }
      }
    }
  }) : ""
}

data "kubernetes_secret" "dns01_challenge" {
  count = var.cloud_provider == "kob" ? 1 : 0

  metadata {
    name      = "dns01-challenge"
    namespace = "default"
  }
}

resource "kubernetes_secret" "dns01_challenge" {
  count = var.cloud_provider == "kob" ? 1 : 0

  metadata {
    name      = "dns01-challenge"
    namespace = var.namespace
  }

  data = data.kubernetes_secret.dns01_challenge[0].data
  type = "Opaque"
}
