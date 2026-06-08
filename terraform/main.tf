# ─────────────────────────────────────────────
# DATA SOURCE — récupère le VPC par défaut
# ─────────────────────────────────────────────
data "aws_vpc" "default" {
  default = true
}

# ─────────────────────────────────────────────
# SECURITY GROUP — EC2 App (Nginx + Node Exporter)
# ─────────────────────────────────────────────
resource "aws_security_group" "app" {
  name        = "${var.project_name}-app-sg"
  description = "Allow HTTP (80), Node Exporter (9100) and SSH (22)"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description     = "Node Exporter from monitor EC2"
    from_port       = 9100
    to_port         = 9100
    protocol        = "tcp"
    security_groups = [aws_security_group.monitor.id]
  }

  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.your_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${var.project_name}-app-sg"
    Project = var.project_name
  }
}

# ─────────────────────────────────────────────
# SECURITY GROUP — EC2 Monitor (Prometheus + Grafana)
# ─────────────────────────────────────────────
resource "aws_security_group" "monitor" {
  name        = "${var.project_name}-monitor-sg"
  description = "Allow Grafana (3000), Prometheus (9090) and SSH (22)"
  vpc_id      = data.aws_vpc.default.id

  ingress {
    description = "Grafana from internet"
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "Prometheus from internet"
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.your_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "${var.project_name}-monitor-sg"
    Project = var.project_name
  }
}

# ─────────────────────────────────────────────
# IAM ROLE — attaché à l'EC2 app
# ─────────────────────────────────────────────
resource "aws_iam_role" "ec2_app_role" {
  name = "${var.project_name}-ec2-app-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { Service = "ec2.amazonaws.com" }
        Action    = "sts:AssumeRole"
      }
    ]
  })

  tags = {
    Name    = "${var.project_name}-ec2-app-role"
    Project = var.project_name
  }
}

resource "aws_iam_role_policy" "ec2_app_s3_read" {
  name = "${var.project_name}-s3-read-policy"
  role = aws_iam_role.ec2_app_role.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:ListBucket"]
        Resource = [
          aws_s3_bucket.assets.arn,
          "${aws_s3_bucket.assets.arn}/*"
        ]
      }
    ]
  })
}

resource "aws_iam_instance_profile" "ec2_app_profile" {
  name = "${var.project_name}-ec2-app-profile"
  role = aws_iam_role.ec2_app_role.name
}

# ─────────────────────────────────────────────
# EC2 — App (Nginx + Node Exporter)
# ─────────────────────────────────────────────
resource "aws_instance" "app" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  key_name                    = var.key_pair_name
  vpc_security_group_ids      = [aws_security_group.app.id]
  iam_instance_profile        = aws_iam_instance_profile.ec2_app_profile.name
  associate_public_ip_address = true

  tags = {
    Name    = "${var.project_name}-app"
    Role    = "webserver"
    Project = var.project_name
  }
}

# ─────────────────────────────────────────────
# EC2 — Monitor (Prometheus + Grafana)
# ─────────────────────────────────────────────
resource "aws_instance" "monitor" {
  ami                         = var.ami_id
  instance_type               = var.instance_type
  key_name                    = var.key_pair_name
  vpc_security_group_ids      = [aws_security_group.monitor.id]
  associate_public_ip_address = true

  tags = {
    Name    = "${var.project_name}-monitor"
    Role    = "monitoring"
    Project = var.project_name
  }
}

# ─────────────────────────────────────────────
# S3 BUCKET
# ─────────────────────────────────────────────
resource "aws_s3_bucket" "assets" {
  bucket        = "${var.s3_bucket_name}-${random_id.suffix.hex}"
  force_destroy = true

  tags = {
    Name    = "${var.project_name}-assets"
    Project = var.project_name
  }
}

resource "random_id" "suffix" {
  byte_length = 4
}

resource "aws_s3_bucket_public_access_block" "assets" {
  bucket                  = aws_s3_bucket.assets.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}