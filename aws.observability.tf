# ---------------------------------------------------------------------------------------------------------------------
# CREATE AN ELASTIC FILE SYSTEM (NFS) TO PROVIDE PERMANENT STORAGE FOR GRAFANA
#
# STATUS: Currently disabled - requires additional ECS task definition configuration
#
# TODO: To enable EFS persistent storage:
# 1. Uncomment the volume configuration in aws_ecs_task_definition below
# 2. Add mountPoints to the container definition
# 3. Test Grafana can write to /var/lib/grafana
#
# Without EFS, Grafana data (dashboards, users, etc.) will be stored in RDS PostgreSQL
# which provides persistence. EFS is only needed for file uploads or provisioning.
# ---------------------------------------------------------------------------------------------------------------------

resource "aws_efs_file_system" "ecs_service_storage" {
  tags = {
    Name = "grafana-efs"
  }
}

resource "aws_efs_mount_target" "ecs_service_storage" {
  count           = length(aws_subnet.private_subnets)

  file_system_id  = aws_efs_file_system.ecs_service_storage.id
  subnet_id       = aws_subnet.private_subnets[count.index].id
  security_groups = [aws_security_group.efs_sg.id]
}


resource "aws_efs_access_point" "ecs_service_access_point" {
	file_system_id = aws_efs_file_system.ecs_service_storage.id
	posix_user {
		gid = 472
		uid = 472
	}
	root_directory {
		creation_info {
		  owner_gid   = 472
		  owner_uid   = 472
		  permissions = 755
		}
		path = "/grafana"
	}

}


# ---------------------------------------------------------------------------------------------------------------------
# CREATE AN ECS CLUSTER
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_ecs_cluster" "grafana_cluster" {
  name = "grafana-cluster"
}


# ---------------------------------------------------------------------------------------------------------------------
# CREATE ECS TASK DEFINITION
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_ecs_task_definition" "grafana" {
	family                   = "Grafana"
	requires_compatibilities = ["FARGATE"]
	network_mode             = "awsvpc"
	cpu                      = 1024
	memory                   = 2048
	runtime_platform {
	operating_system_family = "LINUX"
	cpu_architecture = "ARM64"
	}

	task_role_arn             = aws_iam_role.ecs_task_role.arn
	execution_role_arn        = aws_iam_role.ecs_task_execution_role.arn

  container_definitions = jsonencode([
    {
		name      = "Grafana"
		image     = "grafana/grafana-enterprise:10.4.0"
		cpu       = 1024
		memory    = 2048
		essential = true

		volumesFrom  = []
		# TODO: Uncomment to enable EFS mount
		# mountPoints = [
		#   {
		#     sourceVolume  = "grafana-storage"
		#     containerPath = "/var/lib/grafana"
		#     readOnly      = false
		#   }
		# ]
		portMappings = [
			{
			  containerPort = 3000
			  hostPort		= 3000
			  protocol      = "tcp"
			},
		],
		# ---------------------------------------------------------------------------------------------------------------------
		# SECRET ENVIRONMENT VARIABLES THAT ARE STORED IN SSM, THIS IS WHERE THE DB PWD IS STORED AND ENTERED
		# ---------------------------------------------------------------------------------------------------------------------
		secrets = [
			{
				name = "GF_DATABASE_PASSWORD",
				valueFrom = "${aws_ssm_parameter.secureVariable.arn}"
			}
		],
		# ---------------------------------------------------------------------------------------------------------------------
		# GRAFANA ENVIRONMENT VARIABLES 
		# ---------------------------------------------------------------------------------------------------------------------
		environment = [
			{
				name = "GF_SERVER_DOMAIN"
				value= var.domain
			},
			{
				name = "GF_SERVER_ROOT_URL"
				value= "https://${var.domain}/"
			},
			{
				name = "GF_DATABASE_HOST"
				value= aws_db_instance.grafana-db.endpoint
			},
			{
				name = "GF_DATABASE_TYPE" 
				value= "postgres"
			},
			{
				name = "GF_DATABASE_NAME" 
				value= "postgres"
			},
			{
				name = "GF_DATABASE_USER" 
				value= "grafana"
			},
			{
				name = "GF_DATABASE_SSL_MODE" 
				value= "require"
			},
			# ---------------------------------------------------------------------------------------------------------------------
			# INDICATE WHICH PLUGINS ARE INSTALLED
			# ---------------------------------------------------------------------------------------------------------------------
			{
				name = "GF_INSTALL_PLUGINS" 
				value= "${join(",",var.grafanaPlugins)}"
			},
			{
				name = "GF_SERVER_ENABLE_GZIP" 
				value= "True"
			}		
		]
		"logConfiguration": {
			"logDriver": "awslogs",
			"options": {
				"awslogs-create-group": "true",
				"awslogs-group": "/ecs/Grafana",
				"awslogs-region": "${var.aws_region}",
				"awslogs-stream-prefix": "ecs"
			},
			"secretOptions": []
		}
    },
  ])

  # TODO: Uncomment to enable EFS persistent storage
  # volume {
  #   name = "grafana-storage"
  #   efs_volume_configuration {
  #     file_system_id     = aws_efs_file_system.ecs_service_storage.id
  #     transit_encryption = "ENABLED"
  #     authorization_config {
  #       access_point_id = aws_efs_access_point.ecs_service_access_point.id
  #       iam             = "DISABLED"
  #     }
  #   }
  # }
}


# ---------------------------------------------------------------------------------------------------------------------
# CREATE ECS SERVICE
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_ecs_service" "grafana" {
  name            = "grafana"
  cluster         = aws_ecs_cluster.grafana_cluster.id
  task_definition = aws_ecs_task_definition.grafana.arn
  enable_ecs_managed_tags = true
  desired_count    = 2  # Increased from 1 for high availability
  launch_type      = "FARGATE"
  platform_version = "1.4.0"

  # Enable service discovery and health checks
  health_check_grace_period_seconds = 60

  network_configuration {
    subnets         = concat(aws_subnet.public_subnets.*.id)
    security_groups = [aws_security_group.ecs_service_security_group.id]
    assign_public_ip = true
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.target_group.arn
    container_name   = "Grafana"
    container_port   = 3000
  }

  # Deployment configuration for rolling updates
  deployment_configuration {
    maximum_percent         = 200
    minimum_healthy_percent = 100
    deployment_circuit_breaker {
      enable   = true
      rollback = true
    }
  }

  # Ensure tasks are spread across availability zones
  ordered_placement_strategy {
    type  = "spread"
    field = "attribute:ecs.availability-zone"
  }

  # Prevent service from being destroyed while tasks are running
  lifecycle {
    ignore_changes = [desired_count]  # Allow auto-scaling to manage this
  }
}


# ---------------------------------------------------------------------------------------------------------------------
# AUTO-SCALING FOR ECS SERVICE
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_appautoscaling_target" "ecs_target" {
  max_capacity       = 4
  min_capacity       = 2
  resource_id        = "service/${aws_ecs_cluster.grafana_cluster.name}/${aws_ecs_service.grafana.name}"
  scalable_dimension = "ecs:service:DesiredCount"
  service_namespace  = "ecs"
}

# Auto-scaling policy based on CPU utilization
resource "aws_appautoscaling_policy" "ecs_cpu_policy" {
  name               = "grafana-cpu-autoscaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageCPUUtilization"
    }
    target_value       = 70.0
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}

# Auto-scaling policy based on memory utilization
resource "aws_appautoscaling_policy" "ecs_memory_policy" {
  name               = "grafana-memory-autoscaling"
  policy_type        = "TargetTrackingScaling"
  resource_id        = aws_appautoscaling_target.ecs_target.resource_id
  scalable_dimension = aws_appautoscaling_target.ecs_target.scalable_dimension
  service_namespace  = aws_appautoscaling_target.ecs_target.service_namespace

  target_tracking_scaling_policy_configuration {
    predefined_metric_specification {
      predefined_metric_type = "ECSServiceAverageMemoryUtilization"
    }
    target_value       = 80.0
    scale_in_cooldown  = 300
    scale_out_cooldown = 60
  }
}


# ---------------------------------------------------------------------------------------------------------------------
# SECURITY GROUP FOR THE ECS SERVICE
# ---------------------------------------------------------------------------------------------------------------------
resource "aws_security_group" "ecs_service_security_group" {
	name   = "grafana-ecs-access"
	vpc_id = aws_vpc.main.id
	ingress {
		from_port = 0
		to_port = 0
		protocol = "-1"
		security_groups = [aws_security_group.alb_sg.id]
	  }  
	egress {
		from_port = 0
		to_port = 0
		protocol = "-1"
		cidr_blocks = ["0.0.0.0/0"]
	  }
}

