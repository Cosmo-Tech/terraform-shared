terraform {
  backend "http" {
    update_method          = "PUT"
    lock_method            = "POST"
    unlock_method          = "DELETE"
    skip_cert_verification = true

    address        = "$TEMPLATE_state_url"
    lock_address   = "$TEMPLATE_state_url/lock"
    unlock_address = "$TEMPLATE_state_url/lock"
  }
}

variable "state_host" { type = string }


data "kubernetes_resource" "k3s_server" {
  api_version = "v1"
  kind        = "Node"
  metadata {
    name = "k3s-server"
  }
}

locals {
  cloud_identity = {}
  lb_annotations = {}

  lb_ip = [
    for addr in data.kubernetes_resource.k3s_server.object.status.addresses :
    addr.address if addr.type == "ExternalIP"
  ][0]
}


module "storage_kob" {
  source = "git::https://github.com/cosmo-tech/platform-onpremise.git//terraform/storage?ref=dns"


  for_each = var.cloud_provider == "kob" ? local.persistences : {}

  # namespace          = each.value.namespace
  # resource           = "${var.cluster_name}-${each.key}"
  # size               = each.value.size
  # storage_class_name = local.storage_class_name
  # region             = var.cluster_region
  # cloud_provider     = var.cloud_provider

  namespace          = each.value.namespace
  main_name          = each.value.main_name
  pvc_name           = each.value.pvc_name
  size               = each.value.size
  resource_group     = ""
  storage_class_name = local.storage_class_name
  region             = var.cluster_region
  cloud_provider     = var.cloud_provider
  create_pvc         = each.value.create_pvc
  persistence_type   = "local-path-provisionner"

  depends_on = [
    module.kube_namespaces,
  ]
}
