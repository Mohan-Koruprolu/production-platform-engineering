terraform {
  required_version = ">= 1.5"
  required_providers {
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.36"
    }
  }
}
variable "kubeconfig" {
  type = string
}
variable "context" {
  type = string
}
provider "kubernetes" {
  config_path    = var.kubeconfig
  config_context = var.context
}
resource "kubernetes_namespace_v1" "lab" {
  metadata {
    name = "platform-demo"
  }
}
resource "kubernetes_manifest" "deployment" {
  manifest = {
    apiVersion = "apps/v1"
    kind = "Deployment"
    metadata = { name = "health-demo", namespace = kubernetes_namespace_v1.lab.metadata[0].name }
    spec = {
      replicas = 2
      selector = { matchLabels = { app = "health-demo" } }
      template = {
        metadata = { labels = { app = "health-demo" } }
        spec = {
          containers = [{
            name = "app"
            image = "health-demo:local"
            imagePullPolicy = "Never"
            ports = [{ containerPort = 8080 }]
            readinessProbe = { httpGet = { path = "/readyz", port = 8080 } }
            livenessProbe = { httpGet = { path = "/healthz", port = 8080 } }
            resources = { requests = { cpu = "50m", memory = "32Mi" }, limits = { cpu = "200m", memory = "128Mi" } }
            securityContext = { runAsNonRoot = true, allowPrivilegeEscalation = false, capabilities = { drop = ["ALL"] } }
          }]
        }
      }
    }
  }
}
resource "kubernetes_service_v1" "app" {
  metadata {
    name = "health-demo"
    namespace = kubernetes_namespace_v1.lab.metadata[0].name
  }
  spec {
    selector = { app = "health-demo" }
    port {
      port = 8080
      target_port = 8080
    }
  }
}
