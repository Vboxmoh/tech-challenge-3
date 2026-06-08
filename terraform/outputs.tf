output "app_public_ip" {
  description = "Public IP of the App EC2 instance (Nginx)"
  value       = aws_instance.app.public_ip
}

output "monitor_public_ip" {
  description = "Public IP of the Monitor EC2 instance (Prometheus + Grafana)"
  value       = aws_instance.monitor.public_ip
}

output "app_url" {
  description = "URL of the Hello World web page"
  value       = "http://${aws_instance.app.public_ip}"
}

output "grafana_url" {
  description = "URL of the Grafana dashboard"
  value       = "http://${aws_instance.monitor.public_ip}:3000"
}

output "prometheus_url" {
  description = "URL of the Prometheus UI"
  value       = "http://${aws_instance.monitor.public_ip}:9090"
}

output "s3_bucket_name" {
  description = "Name of the S3 bucket created"
  value       = aws_s3_bucket.assets.bucket
}