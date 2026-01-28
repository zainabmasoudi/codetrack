provider "aws" {
  region = "eu-west-1"
}

resource "tls_private_key" "rsa_key" {
  algorithm = "RSA"
  rsa_bits = 4096
}

variable "key_name" {
  default = "codetrack-key"
}

resource "aws_key_pair" "key_pair" {
  key_name = var.key_name
  public_key = tls_private_key.rsa_key.public_key_openssh
}

resource "local_file" "private_key" {
  content  = tls_private_key.rsa_key.private_key_pem
  filename = "${var.key_name}.pem"
  file_permission = "0400"
}

# Get the public IP of EC2 automatically for the SSH restriction

data "http" "myip" {
  url = "https://checkip.amazonaws.com"
}

# Security group

resource "aws_security_group" "codetrack_sg" {
  name = "codetrack-sg"
  description = "Allow SSH from my IP and HTTP from anywhere"

# SSH 22 port permission
ingress {
  description  =  "SSH from my IP"
  from_port    =  22
  to_port      =  22
  protocol     =  "tcp"
  cidr_blocks  =  ["${chomp(data.http.myip.response_body)}/32"]
}

# HTTP port 80 permission from anywhere
ingress {
  description  =  "HTTP from anywhere"
  from_port    =   80
  to_port      =   80
  protocol     =   "tcp"
  cidr_blocks  =   ["0.0.0.0/0"]
}

# Outbound allow all
egress {
  from_port    =  0
  to_port      =  0
  protocol     =  "-1"
  cidr_blocks  =  ["0.0.0.0/0"]
}

}

# EC2 instance 
resource "aws_instance" "codetrack_ec2" {
  ami            = "ami-03446a3af42c5e74e"
  instance_type  = "t3.micro"
  key_name = aws_key_pair.key_pair.key_name

  vpc_security_group_ids = [aws_security_group.codetrack_sg.id]

# Automation script to install and enable Nginx
  user_data = <<-EOF
              #!/bin/bash
              apt update
              apt install -y nginx
              systemctl start nginx
              systemctl enable nginx
              EOF


  tags = {
    Name = "CodeTrack-EC2"
}

}
 
# Output public IP 

output "public_ip" {
  value = aws_instance.codetrack_ec2.public_ip
}

