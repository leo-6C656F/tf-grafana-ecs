# ---------------------------------------------------------------------------------------------------------------------
# CLOUDWATCH ALARMS FOR MONITORING
# ---------------------------------------------------------------------------------------------------------------------

# ---------------------------------------------------------------------------------------------------------------------
# ECS SERVICE ALARMS
# ---------------------------------------------------------------------------------------------------------------------

# Alarm for high CPU utilization on ECS service
resource "aws_cloudwatch_metric_alarm" "ecs_cpu_high" {
  alarm_name          = "grafana-ecs-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/ECS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "This metric monitors ECS CPU utilization"
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = aws_ecs_cluster.grafana_cluster.name
    ServiceName = aws_ecs_service.grafana.name
  }
}

# Alarm for high memory utilization on ECS service
resource "aws_cloudwatch_metric_alarm" "ecs_memory_high" {
  alarm_name          = "grafana-ecs-memory-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "MemoryUtilization"
  namespace           = "AWS/ECS"
  period              = 300
  statistic           = "Average"
  threshold           = 85
  alarm_description   = "This metric monitors ECS memory utilization"
  treat_missing_data  = "notBreaching"

  dimensions = {
    ClusterName = aws_ecs_cluster.grafana_cluster.name
    ServiceName = aws_ecs_service.grafana.name
  }
}

# Alarm for ECS service running task count
resource "aws_cloudwatch_metric_alarm" "ecs_running_tasks_low" {
  alarm_name          = "grafana-ecs-running-tasks-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "RunningTaskCount"
  namespace           = "ECS/ContainerInsights"
  period              = 60
  statistic           = "Average"
  threshold           = 1
  alarm_description   = "Alert when running task count is below minimum"
  treat_missing_data  = "breaching"

  dimensions = {
    ClusterName = aws_ecs_cluster.grafana_cluster.name
    ServiceName = aws_ecs_service.grafana.name
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# ALB ALARMS
# ---------------------------------------------------------------------------------------------------------------------

# Alarm for unhealthy target count
resource "aws_cloudwatch_metric_alarm" "alb_unhealthy_targets" {
  alarm_name          = "grafana-alb-unhealthy-targets"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "UnHealthyHostCount"
  namespace           = "AWS/ApplicationELB"
  period              = 60
  statistic           = "Average"
  threshold           = 0
  alarm_description   = "Alert when there are unhealthy targets"
  treat_missing_data  = "notBreaching"

  dimensions = {
    TargetGroup  = aws_lb_target_group.target_group.arn_suffix
    LoadBalancer = aws_lb.ecs_alb.arn_suffix
  }
}

# Alarm for high ALB response time
resource "aws_cloudwatch_metric_alarm" "alb_response_time_high" {
  alarm_name          = "grafana-alb-response-time-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "TargetResponseTime"
  namespace           = "AWS/ApplicationELB"
  period              = 300
  statistic           = "Average"
  threshold           = 3
  alarm_description   = "Alert when ALB response time is high (>3 seconds)"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.ecs_alb.arn_suffix
  }
}

# Alarm for ALB 5xx errors
resource "aws_cloudwatch_metric_alarm" "alb_5xx_errors" {
  alarm_name          = "grafana-alb-5xx-errors"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "HTTPCode_Target_5XX_Count"
  namespace           = "AWS/ApplicationELB"
  period              = 300
  statistic           = "Sum"
  threshold           = 10
  alarm_description   = "Alert when there are too many 5xx errors"
  treat_missing_data  = "notBreaching"

  dimensions = {
    LoadBalancer = aws_lb.ecs_alb.arn_suffix
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# RDS ALARMS
# ---------------------------------------------------------------------------------------------------------------------

# Alarm for high RDS CPU utilization
resource "aws_cloudwatch_metric_alarm" "rds_cpu_high" {
  alarm_name          = "grafana-rds-cpu-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Alert when RDS CPU is high"
  treat_missing_data  = "notBreaching"

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.grafana-db.id
  }
}

# Alarm for low RDS free storage space
resource "aws_cloudwatch_metric_alarm" "rds_storage_low" {
  alarm_name          = "grafana-rds-storage-low"
  comparison_operator = "LessThanThreshold"
  evaluation_periods  = 1
  metric_name         = "FreeStorageSpace"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 1073741824  # 1 GB in bytes
  alarm_description   = "Alert when RDS free storage is low (<1GB)"
  treat_missing_data  = "notBreaching"

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.grafana-db.id
  }
}

# Alarm for high RDS database connections
resource "aws_cloudwatch_metric_alarm" "rds_connections_high" {
  alarm_name          = "grafana-rds-connections-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "DatabaseConnections"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Alert when RDS connection count is high"
  treat_missing_data  = "notBreaching"

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.grafana-db.id
  }
}

# Alarm for RDS read latency
resource "aws_cloudwatch_metric_alarm" "rds_read_latency_high" {
  alarm_name          = "grafana-rds-read-latency-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "ReadLatency"
  namespace           = "AWS/RDS"
  period              = 300
  statistic           = "Average"
  threshold           = 0.1  # 100ms
  alarm_description   = "Alert when RDS read latency is high"
  treat_missing_data  = "notBreaching"

  dimensions = {
    DBInstanceIdentifier = aws_db_instance.grafana-db.id
  }
}

# ---------------------------------------------------------------------------------------------------------------------
# WAF ALARMS
# ---------------------------------------------------------------------------------------------------------------------

# Alarm for high number of blocked requests
resource "aws_cloudwatch_metric_alarm" "waf_blocked_requests_high" {
  alarm_name          = "grafana-waf-blocked-requests-high"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "BlockedRequests"
  namespace           = "AWS/WAFV2"
  period              = 300
  statistic           = "Sum"
  threshold           = 100
  alarm_description   = "Alert when WAF blocks many requests (possible attack)"
  treat_missing_data  = "notBreaching"

  dimensions = {
    WebACL = aws_wafv2_web_acl.WafWebAcl.name
    Region = var.aws_region
    Rule   = "ALL"
  }
}
