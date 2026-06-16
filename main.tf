terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}


# -----------------
# Security Group
# -----------------
resource "aws_security_group" "ec2_sg" {
  name        = "${var.project_name}-sg"
  description = "Allow SSH access"

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}


# -----------------
# IAM Role for EC2
# -----------------
resource "aws_iam_role" "ec2_cw_role" {
  name = "${var.project_name}-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cw_agent_policy" {
  role       = aws_iam_role.ec2_cw_role.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_instance_profile" "ec2_cw_profile" {
  name = "${var.project_name}-ec2-profile"
  role = aws_iam_role.ec2_cw_role.name
}


# -----------------
# EC2 Instance
# -----------------
resource "aws_instance" "ec2" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  key_name               = var.key_name
  iam_instance_profile   = aws_iam_instance_profile.ec2_cw_profile.name
  vpc_security_group_ids = [aws_security_group.ec2_sg.id]
  user_data              = file("userdata.sh")

  tags = {
    Name = "${var.project_name}-ec2"
  }
}


# -----------------
# SNS Topic + Email
# -----------------
resource "aws_sns_topic" "cw_alerts" {
  name = "${var.project_name}-alerts"
}

resource "aws_sns_topic_subscription" "cw_alerts_email" {
  topic_arn = aws_sns_topic.cw_alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}


# -----------------
# CloudWatch Log Group
# -----------------
resource "aws_cloudwatch_log_group" "ec2_log_group" {
  name              = "${var.project_name}-log-group"
  retention_in_days = 30
}


# -----------------
# Metric Filter (ERROR counter)
# -----------------
resource "aws_cloudwatch_log_metric_filter" "ec2_error_filter" {
  name           = "${var.project_name}-error-filter"
  log_group_name = aws_cloudwatch_log_group.ec2_log_group.name
  pattern        = "ERROR"

  metric_transformation {
    name      = "ErrorCount"
    namespace = "${var.project_name}/Logs"
    value     = "1"
  }
}


# -----------------
# CloudWatch Dashboard
# -----------------
resource "aws_cloudwatch_dashboard" "ec2_dashboard" {
  dashboard_name = "${var.project_name}-dashboard"

  dashboard_body = jsonencode({
    widgets = [
      {
        type = "metric"
        properties = {
          title   = "CPU Utilization"
          region  = var.aws_region
          metrics = [["AWS/EC2", "CPUUtilization", "InstanceId", aws_instance.ec2.id]]
          period  = 300
          stat    = "Average"
        }
      },
      {
        type = "metric"
        properties = {
          title   = "Network In/Out"
          region  = var.aws_region
          metrics = [
            ["AWS/EC2", "NetworkIn", "InstanceId", aws_instance.ec2.id],
            ["AWS/EC2", "NetworkOut", "InstanceId", aws_instance.ec2.id]
          ]
          period = 300
          stat   = "Average"
        }
      },
      {
        type = "metric"
        properties = {
          title   = "Disk Read/Write Ops"
          region  = var.aws_region
          metrics = [
            ["AWS/EC2", "DiskReadOps", "InstanceId", aws_instance.ec2.id],
            ["AWS/EC2", "DiskWriteOps", "InstanceId", aws_instance.ec2.id]
          ]
          period = 300
          stat   = "Average"
        }
      }
    ]
  })
}


# -----------------
# CPU Alarm
# -----------------
resource "aws_cloudwatch_metric_alarm" "ec2_cpu_alarm" {
  alarm_name          = "${var.project_name}-cpu-alarm"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 2
  metric_name         = "CPUUtilization"
  namespace           = "AWS/EC2"
  period              = 300
  statistic           = "Average"
  threshold           = 80
  alarm_description   = "Fires when CPU exceeds 80% for 10 minutes"
  alarm_actions       = [aws_sns_topic.cw_alerts.arn]

  dimensions = {
    InstanceId = aws_instance.ec2.id
  }
}


# -----------------
# ERROR Log Alarm
# -----------------
resource "aws_cloudwatch_metric_alarm" "ec2_error_alarm" {
  alarm_name          = "${var.project_name}-error-alarm"
  comparison_operator = "GreaterThanThreshold"
  evaluation_periods  = 1
  metric_name         = "ErrorCount"
  namespace           = "${var.project_name}/Logs"
  period              = 300
  statistic           = "Sum"
  threshold           = 5
  alarm_description   = "Fires when more than 5 ERROR lines appear in logs within 5 minutes"
  alarm_actions       = [aws_sns_topic.cw_alerts.arn]
}