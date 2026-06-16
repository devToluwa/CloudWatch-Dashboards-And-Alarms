output "ec2_instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.ec2.id
}

output "ec2_public_ip" {
  description = "EC2 public IP address"
  value       = aws_instance.ec2.public_ip
}

output "cloudwatch_dashboard_url" {
  description = "CloudWatch Dashboard URL"
  value       = "https://console.aws.amazon.com/cloudwatch/home?region=${var.aws_region}#dashboards:name=${aws_cloudwatch_dashboard.ec2_dashboard.dashboard_name}"
}

output "sns_topic_arn" {
  description = "SNS topic ARN"
  value       = aws_sns_topic.cw_alerts.arn
}

output "log_group_name" {
  description = "CloudWatch Log Group name"
  value       = aws_cloudwatch_log_group.ec2_log_group.name
}