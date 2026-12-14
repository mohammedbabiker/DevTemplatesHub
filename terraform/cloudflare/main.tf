terraform {
  required_providers {
    cloudflare = {
      source  = "cloudflare/cloudflare"
      version = "~> 5"
    }
  }
}

provider "cloudflare" {
  api_token = var.CLOUDFLARE_API_TOKEN
}

resource "cloudflare_dns_record" "www" {
  for_each = toset(var.cf_record_name)

  depends_on = [digitalocean_reserved_ip.web]
  zone_id    = var.cf_zone_id
  name       = each.key
  ttl        = each.key == "suffix" ? 300 : var.cf_ttl
  type       = var.cf_type
  comment    = "Managed by Terraform for ${each.key}"
  content    = digitalocean_reserved_ip.web.ip_address
  proxied    = each.key == "suffix" ? false : var.cf_proxied
  settings = {
    ipv4_only = false
    ipv6_only = false
  }
}
