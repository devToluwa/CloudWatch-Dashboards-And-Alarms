terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
      version = "~>5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}


# -----------------
# Security Group
# -----------------
resource "aws_security_group" "tolwua_security_groups" {
  name = "${var.project_name}-sg"
  description = "Allow SSH access"

  ingress {
    from_port = 22
    to_port = 22
    protocol = "tcp"
    cidr_blocks = [ "0.0.0.0/0" ]
  }

  egress {
    from_port = 0
    to_port = 0
    protocol = "-1"
    cidr_blocks = [ "0.0.0.0/0" ]
  }
}


# -----------------
# IAM Role for EC2
# -----------------
resource "aws_iam_role" "toluwa_ec2_cloudwatch_role" {
  name = "${var.project_name}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement =[{
      Action = "sts:AssumeRole"
      Effect = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "awas_iam_role_policy_attachment" "cloudwatch_agent_policy" {
  role = aws_iam_role.ec2_cloudwatch_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerpolicy"
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.ec2_cloudwatch_role.name
}


# -----------------
# EC2 Instance
# -----------------
resource "aws_instance" "main" {
  ami = var.ami_id
  instance_type = var.instace_type
  key_name = var.key_name
  iam_instance_profile = aws_iam_instance_profile.ec2_profile.name
  vpc_security_group_ids = [aws_security_group.main.id]
  user_data = file("userdata.sh")

  tags = {
    Name = "${var.project_name}-ec2"
  }
}


# -----------------
# SNS Topic + Email
# -----------------
resource "aws_sns_topic" "alerts" {
  name = "${var.project_name}-alerts"
}


resource "aws_sns_topic_subscription" "email" {
  topic_arn = aws_sns_topic.alerts.arn
  protocol = "email"
  endpoint = var.alert_email
}


# -----------------
# CloudWatch Log Group
# -----------------
resource "aws_cloudwatch_log_group" "main" {
  name = "${var.project_name}-log-group"
  retention_in_days = 30
}


# -----------------
# Metric Filter (ERROR counter)
# -----------------
resource "aws_cloudwatch_log_metric_filter" "error_filter" {
  name = "${var.project_name}-error-filter"
  log_group_name = aws_cloudwatch_log_group.main.name
  pattern = "ERROR"

  metric_transformation {
    name = "ErrorCount"
    namespace = "${var.project_name}/Logs"
    value = 1
  }
}

# -----------------
# CloudWatch Dashboard
# -----------------
resource "aws_cloudwatch_dashboard" "main" {
  dashboard_name = "${var.project_name}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric"
        properties = {
          title = "CPU Utilization"
          metrics = [["AWS/EC2", "CPUUtilization", "InstanceID", aws_instance.main.id]]
          peroid = 300
          stat = "Average"
        }
      },
      {
        type = "metric"
        properties = {
          title = "Network In/Out"
          metrics = [
            ["AWS/EC2", "NetworkIn", "InstanceId", aws_instance.main.id],
            ["AWS/EC2", "NetworkOut", "InstanceId", aws_instance.main.id]
          ]
          peroid = 300
          stat = "Average"
        }
      },
      {
        type = "metric"
        properties = {
          title = "Disl Read/Write Ops"
          metrics = [
            ["AWS/EC2", "DiskReadOps", "InstanceId", aws_instance.main.id],
            ["AWS/EC2", "DiskWriteOps", "InstanceId", aws_instance.main.id],
          ]
          peroid = 300
          stat = "Average"
        }
      }
    ]
  })
}


# -----------------
# CPU Alarm
# -----------------
resource "aws_cloudwatch_metric_alarm" "cpu_alarm" {
  alarm_name = "${var.project_name}-cpu-alarm"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods = 2
  metric_name = "CPUUtilization"
  namespace = "AWS/EC2"
  period = 300
  statistic = "Average"
  threshold = 80
  alarm_description = "Fires when CPu exceeds 80% for 10 minutes"
  alarm_actions = [aws_sns.topic.alerts.arn]

  dimensions = {
    InstanceId = aws_instance.main.id
  }
}

# -----------------
# ERROR Log Alarm
# -----------------
resource "aws_cloudwatch_metric_alarm" "error_alarm" {
  alarm_name = "${var.project_name}-error-alarm"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods = 1
  metric_name = "ErrorCount"
  namespace = "${var.project_name}/Logs"
  period = 300
  statistic = "Sum"
  threshold = 5
  alarm_description = "Fires when more than 5 Error lines appear in logs within 5 minutes"
  alarm_actions = [aws_sns_topic.alerts.arn]
}