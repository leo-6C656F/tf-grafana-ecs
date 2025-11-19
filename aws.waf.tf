# ---------------------------------------------------------------------------------------------------------------------
# IP ALLOWLIST FOR WAF
# WARNING: By default, 0.0.0.0/0 allows all traffic. Update whiteListIP in prod.tfvars
# to restrict access to specific IP addresses for production use.
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_wafv2_ip_set" "ip_allow" {
  name               = "ip-allow"
  scope              = "REGIONAL"
  ip_address_version = "IPV4"
  addresses          = var.whiteListIP
}

# ---------------------------------------------------------------------------------------------------------------------
# CREATE ACL FOR WAF
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_wafv2_web_acl" "WafWebAcl" {
  name  = "grafana-wafv2-web-acl"
  scope = "REGIONAL"

  default_action {
    block {
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "WAF_Common_Protections"
    sampled_requests_enabled   = true
  }

  rule {
    name     = "ip-allowlist"
    priority = 1

    action {
      allow {}
    }

    statement {
      ip_set_reference_statement {
        arn = aws_wafv2_ip_set.ip_allow.arn
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "AllowlistedIP"
      sampled_requests_enabled   = true
    }
  }

  # AWS Managed Rule: Common Rule Set for common threats
  rule {
    name     = "AWS-AWSManagedRulesCommonRuleSet"
    priority = 2

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesCommonRuleSet"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "AWSManagedRulesCommonRuleSetMetric"
      sampled_requests_enabled   = true
    }
  }

  # AWS Managed Rule: Known Bad Inputs
  rule {
    name     = "AWS-AWSManagedRulesKnownBadInputsRuleSet"
    priority = 3

    override_action {
      none {}
    }

    statement {
      managed_rule_group_statement {
        vendor_name = "AWS"
        name        = "AWSManagedRulesKnownBadInputsRuleSet"
      }
    }

    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "AWSManagedRulesKnownBadInputsRuleSetMetric"
      sampled_requests_enabled   = true
    }
  }

depends_on = [
    aws_cloudwatch_log_group.WafWebAclLoggroup
  ]

}


# ---------------------------------------------------------------------------------------------------------------------
# CLOUDWATCH GROUP FOR LOGGING FOR WAF
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_cloudwatch_log_group" "WafWebAclLoggroup" {
  name              = "aws-waf-logs-grafana-wafv2-web-acl"
  retention_in_days = 30  # Increased from 1 day for better audit trail
  kms_key_id        = aws_kms_key.this.arn  # Encrypt logs at rest
}


# ---------------------------------------------------------------------------------------------------------------------
# ENABLE LOGGING
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_wafv2_web_acl_logging_configuration" "WafWebAclLogging" {
  log_destination_configs = [aws_cloudwatch_log_group.WafWebAclLoggroup.arn]
  resource_arn            = aws_wafv2_web_acl.WafWebAcl.arn
  depends_on = [
    aws_wafv2_web_acl.WafWebAcl,
    aws_cloudwatch_log_group.WafWebAclLoggroup
  ]
}


# ---------------------------------------------------------------------------------------------------------------------
# ASSOCIATE WAF TO ALB
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_wafv2_web_acl_association" "WafWebAclAssociation" {
  resource_arn = aws_lb.ecs_alb.arn
  web_acl_arn  = aws_wafv2_web_acl.WafWebAcl.arn
  depends_on = [
    aws_wafv2_web_acl.WafWebAcl,
    aws_cloudwatch_log_group.WafWebAclLoggroup
  ]
}