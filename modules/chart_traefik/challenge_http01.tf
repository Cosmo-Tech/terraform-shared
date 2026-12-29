locals {
  use_http01 = var.cloud_provider != "kob"

  http01_values = local.use_http01 ? yamlencode({
    certificatesResolvers = {
      letsencrypt = {
        acme = {
          email   = var.certificate_email
          storage = "/data/acme.json"
          httpChallenge = {
            entryPoint = "web"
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
              }
            ]
          }
        }
      }
    }
  }) : ""
}
