# CloudWatch Dashboards and Alarms for AWS

**AWS infrastructure monitoring with CloudWatch dashboards, metric alarms, and SNS email notifications — provisioned with Terraform.**

## What This Does

1. Provisions an EC2 instance with the CloudWatch Agent installed via userdata script
2. Creates a CloudWatch Dashboard with CPU, Network, and Disk metrics
3. Sets a CPU alarm that fires when utilization exceeds 80% for 10 minutes
4. Creates an SNS topic and email subscription for alarm notifications
5. Creates a CloudWatch Log Group with 30-day retention
6. Adds a Metric Filter that counts ERROR lines in logs
7. Sets an alarm that fires when ERROR count exceeds 5 in 5 minutes

## The Problem

Without monitoring:
- You have no visibility into what your server is doing
- CPU spikes, network anomalies, and application errors go unnoticed
- You find out something is wrong when users complain, not before
- Logs pile up with no way to detect patterns or failures automatically

With this setup:
- One dashboard shows all critical EC2 metrics in one place
- Alarms notify you by email the moment thresholds are crossed
- Application errors in logs are automatically counted and trigger alerts
- All monitoring infrastructure is version-controlled and reproducible via Terraform

## What Gets Created

- **EC2 Instance** - Amazon Linux 2 t2.micro with CloudWatch Agent installed on boot
- **IAM Role** - grants the EC2 permission to push metrics and logs to CloudWatch
- **Security Group** - allows SSH access to the instance
- **CloudWatch Dashboard** - displays CPU utilization, Network In/Out, and Disk Read/Write ops
- **CloudWatch Log Group** - stores EC2 system logs with 30-day retention
- **Metric Filter** - scans logs for ERROR lines and converts them to a trackable metric
- **CPU Alarm** - triggers when average CPU exceeds 80% for two consecutive 5-minute periods
- **ERROR Log Alarm** - triggers when more than 5 ERROR lines appear within 5 minutes
- **SNS Topic** - receives alarm notifications and routes them to email

### Infrastructure Verification

#### CloudWatch Dashboard
<img src="screenshots/cloudwatch-dashboard.png" width="600" alt="CloudWatch Dashboard"/>

<h3>Live EC2 metrics showing CPU utilization, network traffic, and disk operations.</h3>

#### CPU Alarm
<img src="screenshots/cloudwatch-monitoring- cpu-alarm.png" width="600" alt="CPU Alarm"/>

<h3>CPU alarm configured at 80% threshold with SNS email notification action.</h3>

#### ERROR Log Alarm
<img src="screenshots/cloudwatch-monitoring-error-alarm.png" width="600" alt="ERROR Log Alarm"/>

<h3>Custom metric alarm watching ERROR count from the log group metric filter.</h3>

#### CloudWatch Log Group
<img src="screenshots/cloudwatch-log-group.png" width="600" alt="CloudWatch Log Group"/>

<h3>Log group with 30-day retention and one active metric filter tracking ERROR lines.</h3>

#### Terraform Apply Output
<img src="screenshots/terraform-outputs.png" width="600" alt="Terraform Outputs"/>

<h3>Terraform apply completing 12 resources including dashboard URL, EC2 instance ID, and SNS topic ARN.</h3>

## How to Use

1. Clone this repo
2. Create an EC2 key pair in the AWS console and download the `.pem` file
3. Look up the Amazon Linux 2 AMI ID for your region in the AWS console
4. Fill in `terraform.tfvars` with your region, AMI ID, key pair name, and alert email
5. Run `terraform init`
6. Run `terraform plan` to preview resources
7. Run `terraform apply` to provision everything
8. Check your email and confirm the SNS subscription — alarms will not send until confirmed

## Tools Used

- Terraform
- AWS EC2
- AWS CloudWatch
- AWS SNS
- AWS IAM

## Files

- `main.tf` - all AWS resources
- `variables.tf` - configurable values
- `terraform.tfvars` - your actual variable values (not committed to git)
- `outputs.tf` - displays resource IDs, public IP, dashboard URL, and SNS ARN
- `userdata.sh` - installs and configures the CloudWatch Agent on EC2 boot