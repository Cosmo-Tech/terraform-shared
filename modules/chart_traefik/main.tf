locals {
  chart_values_file = templatefile("${path.module}/templates/values.yaml", local.chart_values)
  chart_values = {
    NAMESPACE                  = var.namespace
    IMAGE_REGISTRY             = var.image_registry
    IMAGE_REGISTRY_AUTH_SECRET = var.image_registry_auth_secret
    IMAGE_REPOSITORY_PREFIX    = var.image_repository_prefix
    TRAEFIK_IMAGE_TAG          = var.traefik_image_tag
    GENERIC_SHELL_IMAGE_NAME   = var.generic_shell_image_name
    GENERIC_SHELL_IMAGE_TAG    = var.generic_shell_image_tag
    PLATFORM_LB_IP             = var.platform_lb_ip
  }

  chart_values_dynamic = yamlencode({
    service = {
      annotations = var.lb_annotations
    }
  })

  helm_values = compact([
    local.chart_values_file,
    local.chart_values_dynamic,
    local.dns01_values,
    local.http01_values,
  ])
}

resource "helm_release" "traefik" {
  namespace  = var.namespace
  name       = var.chart_release
  repository = var.chart_repository
  chart      = var.chart_name
  version    = var.chart_tag

  values = local.helm_values

  force_update  = true
  recreate_pods = true

  lifecycle {
    replace_triggered_by = [
      terraform_data.helm_release_trigger,
    ]
  }

  depends_on = [
    kubernetes_secret.dns01_challenge,
    kubernetes_secret.traefik_acme,
    kubernetes_role_binding.traefik_acme_sync,
  ]
}

resource "terraform_data" "helm_release_trigger" {
  input = {
    version      = var.chart_tag
    values       = local.chart_values_file
    values_sha1  = sha1(join("\n", local.helm_values))
    helm_release = data.kubernetes_resources.helm_release_secret
  }
}

data "kubernetes_resources" "helm_release_secret" {
  api_version    = "v1"
  kind           = "Secret"
  label_selector = "owner=helm,name=${var.chart_release}"
}


resource "kubernetes_secret" "traefik_acme" {
  metadata {
    name      = "traefik-acme"
    namespace = var.namespace
  }

  data = {}
  type = "Opaque"

  lifecycle {
    ignore_changes = [data]
  }
}

resource "kubernetes_role" "traefik_acme_sync" {
  metadata {
    name      = "traefik-acme-sync"
    namespace = var.namespace
  }

  rule {
    api_groups     = [""]
    resources      = ["secrets"]
    resource_names = [kubernetes_secret.traefik_acme.metadata[0].name]
    verbs          = ["get", "patch"]
  }
}

resource "kubernetes_role_binding" "traefik_acme_sync" {
  metadata {
    name      = "traefik-acme-sync"
    namespace = var.namespace
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "Role"
    name      = kubernetes_role.traefik_acme_sync.metadata[0].name
  }

  subject {
    kind      = "ServiceAccount"
    name      = var.chart_release
    namespace = var.namespace
  }
}
