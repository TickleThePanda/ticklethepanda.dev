resource "aws_acm_certificate" "ticklethepanda_certs" {
  provider = aws.us-east-1

  domain_name               = "*.ticklethepanda.dev"
  subject_alternative_names = ["*.ticklethepanda.co.uk"]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

data "cloudflare_zone" "ticklethepanda_dev" {
  filter = {
    name = "ticklethepanda.dev"
  }
}

data "cloudflare_zone" "ticklethepanda_co_uk" {
  filter = {
    name = "ticklethepanda.co.uk"
  }
}

locals {
  cert_validation_zone_ids = {
    "ticklethepanda.dev"   = data.cloudflare_zone.ticklethepanda_dev.zone_id
    "ticklethepanda.co.uk" = data.cloudflare_zone.ticklethepanda_co_uk.zone_id
  }

  cert_validation_records = {
    for dvo in aws_acm_certificate.ticklethepanda_certs.domain_validation_options : dvo.domain_name => {
      name    = trimsuffix(dvo.resource_record_name, ".")
      type    = dvo.resource_record_type
      content = trimsuffix(dvo.resource_record_value, ".")
      zone    = trimprefix(dvo.domain_name, "*.")
    }
  }
}

resource "cloudflare_dns_record" "cert_validation" {
  for_each = local.cert_validation_records

  zone_id = local.cert_validation_zone_ids[each.value.zone]
  name    = each.value.name
  type    = each.value.type
  content = each.value.content
  ttl     = 60
  proxied = false
}

resource "aws_acm_certificate_validation" "ticklethepanda_certs" {
  provider = aws.us-east-1

  certificate_arn         = aws_acm_certificate.ticklethepanda_certs.arn
  validation_record_fqdns = [for record in cloudflare_dns_record.cert_validation : record.name]
}
