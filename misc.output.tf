# ---------------------------------------------------------------------------------------------------------------------
# OUTPUTS - Important values to access after deployment
# ---------------------------------------------------------------------------------------------------------------------

# Networking Outputs
output "vpc_id" {
  description = "ID of the VPC"
  value       = aws_vpc.main.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets"
  value       = aws_subnet.public_subnets[*].id
}

output "private_subnet_ids" {
  description = "IDs of the private subnets"
  value       = aws_subnet.private_subnets[*].id
}

# Load Balancer Outputs
output "alb_dns_name" {
  description = "DNS name of the Application Load Balancer"
  value       = aws_lb.ecs_alb.dns_name
}

output "alb_arn" {
  description = "ARN of the Application Load Balancer"
  value       = aws_lb.ecs_alb.arn
}

output "alb_zone_id" {
  description = "Zone ID of the Application Load Balancer (for Route53)"
  value       = aws_lb.ecs_alb.zone_id
}

# Grafana Access
output "grafana_url" {
  description = "URL to access Grafana (after DNS is configured)"
  value       = "https://${var.domain}"
}

output "grafana_domain" {
  description = "Domain name for Grafana"
  value       = var.domain
}

# Database Outputs
output "rds_endpoint" {
  description = "RDS instance endpoint"
  value       = aws_db_instance.grafana-db.endpoint
  sensitive   = false
}

output "rds_address" {
  description = "RDS instance address (hostname only)"
  value       = aws_db_instance.grafana-db.address
}

output "rds_port" {
  description = "RDS instance port"
  value       = aws_db_instance.grafana-db.port
}

output "rds_database_name" {
  description = "RDS database name"
  value       = aws_db_instance.grafana-db.db_name
}

output "rds_username" {
  description = "RDS master username"
  value       = aws_db_instance.grafana-db.username
  sensitive   = true
}

# ECS Outputs
output "ecs_cluster_name" {
  description = "Name of the ECS cluster"
  value       = aws_ecs_cluster.grafana_cluster.name
}

output "ecs_cluster_arn" {
  description = "ARN of the ECS cluster"
  value       = aws_ecs_cluster.grafana_cluster.arn
}

output "ecs_service_name" {
  description = "Name of the ECS service"
  value       = aws_ecs_service.grafana.name
}

output "ecs_task_definition_arn" {
  description = "ARN of the ECS task definition"
  value       = aws_ecs_task_definition.grafana.arn
}

# Security Group Outputs
output "alb_security_group_id" {
  description = "ID of the ALB security group"
  value       = aws_security_group.alb_sg.id
}

output "ecs_security_group_id" {
  description = "ID of the ECS service security group"
  value       = aws_security_group.ecs_service_security_group.id
}

output "rds_security_group_id" {
  description = "ID of the RDS security group"
  value       = aws_security_group.grafana-db-sg.id
}

output "efs_security_group_id" {
  description = "ID of the EFS security group"
  value       = aws_security_group.efs_sg.id
}

# IAM Outputs
output "ecs_task_role_arn" {
  description = "ARN of the ECS task role"
  value       = aws_iam_role.ecs_task_role.arn
}

output "ecs_task_execution_role_arn" {
  description = "ARN of the ECS task execution role"
  value       = aws_iam_role.ecs_task_execution_role.arn
}

# KMS Outputs
output "kms_key_id" {
  description = "ID of the KMS key"
  value       = aws_kms_key.this.id
}

output "kms_key_arn" {
  description = "ARN of the KMS key"
  value       = aws_kms_key.this.arn
}

# ACM Certificate Outputs
output "acm_certificate_arn" {
  description = "ARN of the ACM certificate"
  value       = aws_acm_certificate.ssl_certificate.arn
}

output "acm_certificate_status" {
  description = "Status of the ACM certificate validation"
  value       = aws_acm_certificate.ssl_certificate.status
}

output "acm_certificate_validation_options" {
  description = "DNS validation records for ACM certificate (add these to your DNS)"
  value       = aws_acm_certificate.ssl_certificate.domain_validation_options
  sensitive   = false
}

# WAF Outputs
output "waf_web_acl_id" {
  description = "ID of the WAF Web ACL"
  value       = aws_wafv2_web_acl.waf_acl.id
}

output "waf_web_acl_arn" {
  description = "ARN of the WAF Web ACL"
  value       = aws_wafv2_web_acl.waf_acl.arn
}

# CloudWatch Outputs
output "cloudwatch_log_group" {
  description = "CloudWatch log group for ECS tasks"
  value       = "/ecs/Grafana"
}

# SSM Parameter Store
output "db_password_ssm_parameter" {
  description = "SSM Parameter name storing the database password"
  value       = aws_ssm_parameter.secureVariable.name
  sensitive   = true
}

# Helpful Next Steps
output "next_steps" {
  description = "Next steps after deployment"
  value = <<-EOT

  DEPLOYMENT SUCCESSFUL! Next steps:

  1. DNS Configuration:
     - Add the following DNS record in your domain registrar:
       Type: CNAME (or A with Alias if using Route53)
       Name: ${var.domain}
       Value: ${aws_lb.ecs_alb.dns_name}

  2. ACM Certificate Validation:
     - Add the DNS validation records shown in 'acm_certificate_validation_options' output
     - Wait for certificate to validate (can take up to 30 minutes)

  3. Access Grafana:
     - URL: https://${var.domain}
     - Default credentials: admin / admin (change on first login)

  4. Database Connection:
     - Endpoint: ${aws_db_instance.grafana-db.endpoint}
     - The database password is stored in SSM Parameter Store

  5. Monitor Logs:
     - CloudWatch Log Group: /ecs/Grafana

  6. Security:
     - Update WAF IP whitelist in prod.tfvars if needed
     - Change default Grafana admin password immediately

  EOT
}
