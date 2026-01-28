provider "aws" {
  region = "eu-west-1"
}

# -------------------------------------------------
# Get your public IP dynamically (for SSH access)
# -------------------------------------------------
data "http" "myip" {
  url = "https://checkip.amazonaws.com"
}

# -------------------------------------------------
# Upload existing SSH public key to AWS
# -------------------------------------------------
resource "aws_key_pair" "codetrack_key" {
  key_name   = "codetrack-key"
  public_key = file("~/.ssh/codetrack-key.pub")
}

# -------------------------------------------------
# Security Group
# -------------------------------------------------
resource "aws_security_group" "codetrack_sg" {
  name        = "codetrack-sg"
  description = "Allow SSH from my IP and HTTP from anywhere"

  # SSH (22) — only from your public IP
  ingress {
    description = "SSH from my IP"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["${chomp(data.http.myip.response_body)}/32"]
  }

  # HTTP (80) — public access
  ingress {
    description = "HTTP from anywhere"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Outbound — allow all
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# -------------------------------------------------
# EC2 Instance
# -------------------------------------------------
resource "aws_instance" "codetrack_ec2" {
  ami           = "ami-03446a3af42c5e74e" # Ubuntu 22.04 (eu-west-1)
  instance_type = "t3.micro"
  key_name      = aws_key_pair.codetrack_key.key_name

  vpc_security_group_ids = [aws_security_group.codetrack_sg.id]

  # Install & enable Nginx automatically
  user_data = <<-EOF
              #!/bin/bash
              apt update -y
              apt install -y nginx
              systemctl start nginx
              systemctl enable nginx
              EOF

  tags = {
    Name = "CodeTrack-EC2"
  }
}

# -------------------------------------------------
# Outputs
# -------------------------------------------------
output "public_ip" {
  description = "Public IP of the EC2 instance"
  value       = aws_instance.codetrack_ec2.public_ip
}

