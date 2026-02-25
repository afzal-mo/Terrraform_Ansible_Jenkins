provider "aws" {
  region = var.aws_region
}

############################
# DATA SOURCE
############################

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"]

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

############################
# VPC
############################

resource "aws_vpc" "main_vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name        = "JenAnsible_VPC"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main_vpc.id

  tags = {
    Name        = "JenAnsible_IGW"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

############################
# SUBNETS
############################

resource "aws_subnet" "public_subnet" {
  vpc_id                  = aws_vpc.main_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = true

  tags = {
    Name        = "Jen_Public_Subnet"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_subnet" "private_subnet" {
  vpc_id            = aws_vpc.main_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "${var.aws_region}a"

  tags = {
    Name        = "Ans_Private_Subnet"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

############################
# NAT + ROUTING
############################

resource "aws_eip" "nat_eip" {
  domain = "vpc"

  tags = {
    Name        = "Nat_EIP"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat_eip.id
  subnet_id     = aws_subnet.public_subnet.id
  depends_on    = [aws_internet_gateway.igw]

  tags = {
    Name        = "JenAnsible_NAT"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}


resource "aws_route_table" "public_rt" {
  vpc_id = aws_vpc.main_vpc.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }

  tags = {
    Name        = "Jen_Public_RT"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_route_table_association" "public_assoc" {
  subnet_id      = aws_subnet.public_subnet.id
  route_table_id = aws_route_table.public_rt.id
}

resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.main_vpc.id

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }

  tags = {
    Name        = "Ans_Private_RT"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_route_table_association" "private_assoc" {
  subnet_id      = aws_subnet.private_subnet.id
  route_table_id = aws_route_table.private_rt.id
}

############################
# SECURITY GROUPS
############################

resource "aws_security_group" "jenkins_sg" {
  vpc_id = aws_vpc.main_vpc.id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  # Allow Jenkins Web Interface
  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = [var.my_ip]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "Jenkins_SG"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_security_group" "ansible_sg" {
  vpc_id = aws_vpc.main_vpc.id

  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.jenkins_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}


resource "aws_security_group" "jenserver_sg_prvt" {
  name        = "jenserver_sg_prvt"
  description = "Security group for Jenkins Server Private Subnet allowing SSH access from Public Subnet"
  vpc_id      = aws_vpc.main_vpc.id

  tags = {
    Name        = "Ansible_SG"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_security_group" "managed_sg" {
  vpc_id = aws_vpc.main_vpc.id

  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.ansible_sg.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "Managed_Node_SG"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

############################
# SSH KEY GENERATION
############################

resource "tls_private_key" "ansible_key" {
  algorithm = "RSA"
  rsa_bits  = 4096
}

resource "local_sensitive_file" "private_key" {
  content         = tls_private_key.ansible_key.private_key_pem
  filename        = "${path.module}/ansible_id_rsa"
  file_permission = "0400"
}

resource "aws_key_pair" "generated_key" {
  key_name   = "devops-key"
  public_key = tls_private_key.ansible_key.public_key_openssh
}

############################
# EC2 INSTANCES
############################

resource "aws_instance" "jenkins" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = "t2.micro"
  subnet_id                   = aws_subnet.public_subnet.id
  vpc_security_group_ids      = [aws_security_group.jenkins_sg.id]
  key_name                    = aws_key_pair.generated_key.key_name
  associate_public_ip_address = true
  user_data                   = file("${path.module}/Jenkins.sh")

  tags = {
    Name        = "Jenkins_Server"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_instance" "ansible_controller" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.private_subnet.id
  vpc_security_group_ids = [aws_security_group.ansible_sg.id]
  key_name               = aws_key_pair.generated_key.key_name

  user_data = templatefile("${path.module}/ansible_ssh.tftpl", {
    public_key = tls_private_key.ansible_key.public_key_openssh
  })

  tags = {
    Name        = "Ansible_Controller"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}

resource "aws_instance" "managed_node" {
  ami                    = data.aws_ami.ubuntu.id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.private_subnet.id
  vpc_security_group_ids = [aws_security_group.managed_sg.id]
  key_name               = aws_key_pair.generated_key.key_name

  user_data = templatefile("${path.module}/ansible_ssh.tftpl", {
    public_key = tls_private_key.ansible_key.public_key_openssh
  })

  tags = {
    Name        = "Managed_Node"
    Project     = "DevOps_Project"
    Environment = "Training"
    Managed_by  = "Terraform"
  }
}