# Terraform Grafana on AWS ECS

Production-ready Terraform configuration for deploying Grafana on AWS ECS Fargate with PostgreSQL RDS backend, high availability, auto-scaling, and comprehensive security features.

## Overview

This Terraform project deploys a fully functional Grafana instance on AWS with the following features:

- **Container Orchestration**: ECS Fargate cluster with auto-scaling (2-4 tasks)
- **Database**: RDS PostgreSQL 15.5 with encryption at rest and automated backups
- **Load Balancing**: Application Load Balancer with HTTPS/SSL support
- **Security**: WAF with IP allowlisting and AWS managed rule sets, KMS encryption
- **Networking**: VPC with public/private subnets across 3 availability zones
- **Monitoring**: CloudWatch alarms for ECS, ALB, RDS, and WAF metrics
- **High Availability**: Multi-AZ deployment with health checks and circuit breakers

**Tested with**: Grafana 10.4

---

## Architecture

```
Internet
    |
    v
  [WAF]
    |
    v
  [ALB] (HTTPS + SSL Certificate)
    |
    +----> [ECS Fargate Tasks] (2-4 instances, auto-scaled)
    |           |
    |           v
    |      [RDS PostgreSQL] (encrypted, multi-AZ ready)
    |
    v
[CloudWatch Logs & Alarms]
```

---

## Prerequisites

Before you begin, ensure you have:

1. **AWS Account** with appropriate permissions
2. **Terraform** >= 1.0 installed
3. **AWS CLI** configured with credentials
4. **Domain name** for Grafana (or use ALB DNS)
5. **S3 bucket** for Terraform state (optional but recommended)
6. **DynamoDB table** for state locking (optional but recommended)

### Required AWS Permissions

Your IAM user/role needs permissions to create:
- VPC, Subnets, Internet Gateways, Route Tables
- ECS Clusters, Services, Task Definitions
- RDS Instances, Security Groups, Subnet Groups
- Application Load Balancers, Target Groups, Listeners
- ACM Certificates
- WAF Web ACLs
- CloudWatch Log Groups, Alarms
- KMS Keys
- SSM Parameters
- IAM Roles and Policies

---

## Quick Start

### 1. Clone and Configure

```bash
git clone <your-repo-url>
cd tf-grafana-ecs
```

### 2. Configure Variables

Edit `prod.tfvars` to customize your deployment:

```hcl
# Required: Update these values
domain = "grafana.yourdomain.com"  # Your actual domain
aws_region = "us-east-2"           # Your preferred AWS region

# IP Allowlist (IMPORTANT: Replace 0.0.0.0/0 with your actual IPs for production)
whiteListIP = [
  "203.0.113.0/24",  # Your office IP range
  "198.51.100.5/32", # Your home IP
]

# KMS Key Alias
kmsAlias = "sre/grafana"

# Grafana Plugins
grafanaPlugins = [
  "grafana-bigquery-datasource",
  "grafana-athena-datasource",
  "grafana-x-ray-datasource",
  "marcusolsson-json-datasource",
  # Add more plugins as needed
]

# Optional: Customize other settings
env = "prod"
team = "SRE"
```

### 3. Configure Backend (Optional but Recommended)

Edit `misc.backend.tf` and update:

```hcl
bucket         = "your-terraform-state-bucket"
region         = "us-east-2"
dynamodb_table = "your-terraform-locks-table"
```

**Create S3 bucket and DynamoDB table first:**

```bash
# Create S3 bucket
aws s3 mb s3://your-terraform-state-bucket --region us-east-2

# Enable versioning
aws s3api put-bucket-versioning \
  --bucket your-terraform-state-bucket \
  --versioning-configuration Status=Enabled

# Create DynamoDB table for locking
aws dynamodb create-table \
  --table-name your-terraform-locks-table \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST \
  --region us-east-2
```

### 4. Initialize Terraform

```bash
terraform init
```

### 5. Review the Plan

```bash
terraform plan -out="tfplan" -var-file=prod.tfvars
```

### 6. Deploy

```bash
terraform apply "tfplan" -var-file=prod.tfvars
```

Deployment takes approximately 10-15 minutes.

---

## Post-Deployment Steps

### 1. Configure DNS

After deployment, you'll see the ALB DNS name in the outputs:

```bash
terraform output alb_dns_name
```

Add a DNS record in your domain registrar:

**Option A: CNAME Record** (for subdomains)
```
Type: CNAME
Name: grafana
Value: <alb_dns_name from output>
```

**Option B: Route53 Alias** (if using Route53)
```hcl
# Add this to your Route53 configuration
resource "aws_route53_record" "grafana" {
  zone_id = "<your-zone-id>"
  name    = "grafana.yourdomain.com"
  type    = "A"

  alias {
    name                   = aws_lb.ecs_alb.dns_name
    zone_id                = aws_lb.ecs_alb.zone_id
    evaluate_target_health = true
  }
}
```

### 2. Validate SSL Certificate

View certificate validation records:

```bash
terraform output acm_certificate_validation_options
```

Add the CNAME records to your DNS for certificate validation. Validation typically takes 5-30 minutes.

### 3. Access Grafana

Once DNS propagates and certificate validates:

```
URL: https://grafana.yourdomain.com
Username: admin
Password: admin
```

**IMPORTANT**: Change the default password immediately!

### 4. Retrieve Database Password

The database password is stored in AWS Systems Manager Parameter Store:

```bash
aws ssm get-parameter \
  --name $(terraform output -raw db_password_ssm_parameter) \
  --with-decryption \
  --query 'Parameter.Value' \
  --output text
```

---

## Configuration Reference

### Variables

| Variable | Type | Default | Description |
|----------|------|---------|-------------|
| `domain` | string | (required) | Domain name for Grafana |
| `aws_region` | string | `us-east-2` | AWS region for deployment |
| `env` | string | `prod` | Environment (dev, staging, prod) |
| `team` | string | `sre` | Team name |
| `whiteListIP` | list(string) | `["0.0.0.0/0"]` | IP addresses allowed through WAF |
| `kmsAlias` | string | (required) | KMS key alias |
| `grafanaPlugins` | list(string) | See prod.tfvars | List of Grafana plugins to install |

### Outputs

Key outputs available after deployment:

- `grafana_url` - Full URL to access Grafana
- `alb_dns_name` - ALB DNS name for DNS configuration
- `rds_endpoint` - Database endpoint
- `acm_certificate_validation_options` - DNS records for certificate validation
- `next_steps` - Helpful post-deployment instructions

View all outputs:
```bash
terraform output
```

---

## Monitoring and Alarms

CloudWatch alarms are automatically created for:

### ECS Alarms
- High CPU utilization (>80%)
- High memory utilization (>85%)
- Low running task count (<1)

### ALB Alarms
- Unhealthy targets
- High response time (>3s)
- 5xx errors (>10 in 5 minutes)

### RDS Alarms
- High CPU (>80%)
- Low storage space (<1GB)
- High connection count (>80)
- High read latency (>100ms)

### WAF Alarms
- High number of blocked requests (>100 in 5 minutes)

View alarms in AWS Console: CloudWatch > Alarms

---

## Auto-Scaling

The ECS service automatically scales between 2-4 tasks based on:

- **CPU Utilization**: Scales out when >70%, scales in when <70%
- **Memory Utilization**: Scales out when >80%, scales in when <80%

**Cooldown periods**:
- Scale out: 60 seconds
- Scale in: 300 seconds (5 minutes)

---

## Security Features

### Encryption
- **RDS**: Encryption at rest using KMS
- **CloudWatch Logs**: Encrypted with KMS
- **Terraform State**: S3 encryption enabled
- **EFS** (optional): Transit encryption enabled

### Network Security
- WAF with IP allowlisting
- AWS Managed Rule Sets (Common vulnerabilities, Known bad inputs)
- Security groups with least-privilege access
- Private subnets for database

### Secrets Management
- Database password stored in SSM Parameter Store
- KMS key rotation enabled
- No hardcoded credentials

---

## Cost Estimation

Approximate monthly costs (us-east-2, as of 2024):

| Resource | Configuration | Estimated Cost |
|----------|--------------|----------------|
| ECS Fargate (2 tasks) | 1 vCPU, 2GB RAM | ~$35/month |
| RDS PostgreSQL | db.t3.micro | ~$15/month |
| ALB | Standard ALB | ~$20/month |
| NAT Gateway | (if using private subnets) | ~$32/month |
| WAF | Basic rules | ~$6/month |
| Data Transfer | Variable | ~$10/month |
| **Total** | | **~$118/month** |

*Costs may vary based on usage, region, and AWS pricing changes.*

### Cost Optimization Tips
- Use smaller RDS instance for non-production
- Reduce ECS task count to 1 for development
- Use AWS Cost Explorer to monitor spending
- Enable CloudWatch Logs retention policies

---

## Troubleshooting

### Issue: Tasks failing health checks

**Solution**: Check task logs in CloudWatch:
```bash
aws logs tail /ecs/Grafana --follow
```

### Issue: Cannot access Grafana

**Checklist**:
1. Verify DNS propagation: `dig grafana.yourdomain.com`
2. Check ACM certificate status: `terraform output acm_certificate_status`
3. Verify WAF allows your IP: Check `whiteListIP` in prod.tfvars
4. Check ALB target health in AWS Console

### Issue: Database connection errors

**Solution**:
1. Verify security groups allow ECS -> RDS traffic
2. Check database endpoint: `terraform output rds_endpoint`
3. Verify password in SSM Parameter Store

### Issue: High costs

**Solution**:
1. Review actual usage vs. provisioned resources
2. Consider reducing ECS task count
3. Downsize RDS instance for non-production
4. Check CloudWatch metrics for unused capacity

---

## File Structure

```
tf-grafana-ecs/
├── main.tf                   # Provider and Terraform configuration
├── aws.networking.tf         # VPC, subnets, ALB, ACM certificate
├── aws.security.tf           # KMS, IAM roles, security groups
├── aws.observability.tf      # ECS cluster, tasks, services, auto-scaling
├── aws.database.tf           # RDS PostgreSQL instance
├── aws.waf.tf               # WAF rules and logging
├── aws.alarms.tf            # CloudWatch alarms
├── misc.variable.tf         # Variable definitions
├── misc.backend.tf          # S3 backend configuration
├── misc.output.tf           # Output definitions
├── prod.tfvars              # Production variable values
├── README.md                # This file
└── LICENSE                  # MIT License
```

---

## Advanced Configuration

### Enabling EFS for Persistent Storage

Currently, EFS is configured but disabled. To enable:

1. Uncomment the `volume` block in `aws.observability.tf` (lines 156-166)
2. Uncomment the `mountPoints` in container definition (lines 83-89)
3. Apply changes:
   ```bash
   terraform apply -var-file=prod.tfvars
   ```

### Multi-Environment Deployment

Create separate tfvars files:

```bash
# Development
terraform apply -var-file=dev.tfvars

# Staging
terraform apply -var-file=staging.tfvars

# Production
terraform apply -var-file=prod.tfvars
```

### Custom Grafana Configuration

Add environment variables to the task definition in `aws.observability.tf`:

```hcl
{
  name  = "GF_CUSTOM_SETTING"
  value = "custom_value"
}
```

---

## Maintenance

### Updating Grafana Version

Edit `aws.observability.tf` line 67:

```hcl
image = "grafana/grafana-enterprise:11.0.0"  # Update version
```

Then apply:
```bash
terraform apply -var-file=prod.tfvars
```

### Backup and Recovery

**RDS Automated Backups**:
- Retention: 7 days (configurable in `aws.database.tf`)
- Backup window: 03:00-04:00 UTC
- Maintenance window: Monday 04:00-05:00 UTC

**Manual Snapshot**:
```bash
aws rds create-db-snapshot \
  --db-instance-identifier grafana-db \
  --db-snapshot-identifier grafana-db-snapshot-$(date +%Y%m%d)
```

### Upgrading Terraform

```bash
# Check current version
terraform version

# Upgrade providers
terraform init -upgrade

# Review and apply
terraform plan -var-file=prod.tfvars
```

---

## Cleanup

To destroy all resources:

```bash
terraform destroy -var-file=prod.tfvars
```

**Warning**: This will permanently delete:
- All ECS tasks and services
- RDS database (unless snapshot is taken)
- ALB and target groups
- CloudWatch logs and alarms
- All other AWS resources

---

## Security Best Practices

1. **Never commit secrets** to version control
2. **Enable MFA** on AWS root and IAM accounts
3. **Use least-privilege IAM policies**
4. **Restrict WAF allowlist** to known IPs only
5. **Enable CloudTrail** for audit logging
6. **Regular security updates** of Grafana
7. **Monitor CloudWatch alarms** regularly
8. **Enable RDS deletion protection** for production

---

## Contributing

Contributions are welcome! Please:

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Test thoroughly
5. Submit a pull request

---

## License

This project is licensed under the MIT License. See [LICENSE](LICENSE) file for details.

---

## Support

For issues and questions:

1. Check the [Troubleshooting](#troubleshooting) section
2. Review [Grafana documentation](https://grafana.com/docs/)
3. Check [Terraform AWS provider docs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
4. Open an issue in this repository

---

## Changelog

### Version 2.0 (Latest)
- Added comprehensive CloudWatch alarms
- Implemented auto-scaling for ECS service
- Enhanced security with WAF managed rules
- Added RDS encryption and automated backups
- Improved documentation
- Added health checks and deployment circuit breakers
- Removed hardcoded values, added proper variables
- Added comprehensive outputs

### Version 1.0 (Initial)
- Basic Grafana deployment on ECS
- RDS PostgreSQL backend
- ALB with HTTPS support
- WAF with IP allowlisting

---

## Acknowledgments

- Built with [Terraform](https://www.terraform.io/)
- Powered by [Grafana](https://grafana.com/)
- Deployed on [AWS](https://aws.amazon.com/)
