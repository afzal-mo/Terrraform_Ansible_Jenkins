# Data source to find the latest Ubuntu 22.04 LTS AMI
/*
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd/ubuntu-jammy-22.04-amd64-server-*"]
  }
}
*/

resource "aws_vpc" "jenserver_vpc" {
  cidr_block = "10.0.0.0/16"

  tags = {
    Name       = "Jenkins_Server_VPC"
    managed_by = "Terraform"
  }
}

resource "aws_internet_gateway" "jenserver_igw" {
  vpc_id = aws_vpc.jenserver_vpc.id

  tags = {
    Name       = "Jenkins_Server_VPC_IGW"
    managed_by = "Terraform"
  }
}

resource "aws_subnet" "jenserver_subnet_pblc" {
  vpc_id                  = aws_vpc.jenserver_vpc.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "ap-south-1a"
  map_public_ip_on_launch = true

  tags = {
    Name       = "Jenkins_Server_Public_Subnet"
    managed_by = "Terraform"
  }
}

resource "aws_subnet" "jenserver_subnet_prvt" {
  vpc_id            = aws_vpc.jenserver_vpc.id
  cidr_block        = "10.0.2.0/24"
  availability_zone = "ap-south-1a"

  tags = {
    Name       = "Jenkins_Server_Private_Subnet"
    managed_by = "Terraform"
  }
}

resource "aws_eip" "jenserver_eip" {
  domain = "vpc"

  tags = {
    Name       = "Jenkins_Server_EIP"
    managed_by = "Terraform"
  }
}

resource "aws_nat_gateway" "jenserver_nat_gw" {
  allocation_id = aws_eip.jenserver_eip.id
  subnet_id     = aws_subnet.jenserver_subnet_pblc.id
  depends_on    = [aws_internet_gateway.jenserver_igw]

  tags = {
    Name = "Jenkins_Server_NAT_Gateway"
  }
}


resource "aws_route_table" "jenserver_rt_pblc" {
  vpc_id = aws_vpc.jenserver_vpc.id

  tags = {
    Name       = "Jenkins_Server_Public_Route_Table"
    managed_by = "Terraform"
  }

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.jenserver_igw.id
  }
}

resource "aws_route_table_association" "jenserver_rta_pblc" {
  subnet_id      = aws_subnet.jenserver_subnet_pblc.id
  route_table_id = aws_route_table.jenserver_rt_pblc.id
}

resource "aws_route_table" "jenserver_rt_prvt" {
  vpc_id = aws_vpc.jenserver_vpc.id

  tags = {
    Name       = "Jenkins_Server_Private_Route_Table"
    managed_by = "Terraform"
  }

  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.jenserver_nat_gw.id
  }
}

resource "aws_route_table_association" "jenserver_rta_prvt" {
  subnet_id      = aws_subnet.jenserver_subnet_prvt.id
  route_table_id = aws_route_table.jenserver_rt_prvt.id
}

resource "aws_security_group" "jenserver_sg_pblc" {
  name        = "jenserver_sg_pblc"
  description = "Security group for Jenkins Server Public Subnet allowing SSH access from anywhere"
  vpc_id      = aws_vpc.jenserver_vpc.id
  tags = {
    Name       = "Jenkins_Server_Public_SG"
    managed_by = "Terraform"
  }

  # Allow SSH
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  # Allow Jenkins Web Interface
  ingress {
    from_port   = 8080
    to_port     = 8080
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  # Allow all outbound traffic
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
  vpc_id      = aws_vpc.jenserver_vpc.id

  tags = {
    Name       = "Jenkins_Server_Private_SG"
    managed_by = "Terraform"
  }

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [aws_subnet.jenserver_subnet_pblc.cidr_block]
  }
}

resource "aws_instance" "jenserver" {
  ami           = "ami-019715e0d74f695be"
  instance_type = "t2.micro"
  key_name      = "jenserver"
  subnet_id     = aws_subnet.jenserver_subnet_pblc.id

  vpc_security_group_ids      = [aws_security_group.jenserver_sg_pblc.id]
  associate_public_ip_address = true

  user_data_base64 = filebase64("Jenkins.sh")

  tags = {
    Name        = "Jenkins_Server_1"
    Environment = "Prod"
    Owner       = "Jenkinsshare"
    Project     = "Jenkins_Jenserver"
    Managed_by  = "Terraform"
  }
}

resource "aws_instance" "remote" {
  ami           = "ami-019715e0d74f695be"
  instance_type = "t2.micro"
  key_name      = "jenserver"
  subnet_id     = aws_subnet.jenserver_subnet_prvt.id

  vpc_security_group_ids = [aws_security_group.jenserver_sg_prvt.id]

  tags = {
    Name        = "Remote_Server_2"
    Environment = "Prod"
    Owner       = "Jenkinsshare"
    Project     = "Jenkins_Jenserver"
    Managed_by  = "Terraform"
  }

}
