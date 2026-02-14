# EC2 인스턴스, 보안 그룹
# Master, Worker, Monitoring 서버 설정

# ==========================================
# 보안 그룹 - Monitoring Server (Bastion + Prometheus)
# ==========================================
resource "aws_security_group" "monitoring_sg" {
  name        = "${var.project_name}-monitoring-sg"
  description = "Security group for monitoring server (Bastion + Prometheus + Grafana)"
  vpc_id      = aws_vpc.main.id

  # SSH 접속 (Bastion 역할)
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "SSH access for Bastion"
  }

  # Prometheus
  ingress {
    from_port   = 9090
    to_port     = 9090
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Prometheus Web UI"
  }

  # Grafana
  ingress {
    from_port   = 3000
    to_port     = 3000
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Grafana Web UI"
  }

  # 모든 아웃바운드 허용
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name        = "${var.project_name}-Monitoring-SG"
    Environment = var.environment
    Role        = "Monitoring-Bastion"
  }
}

# ==========================================
# 보안 그룹 - Web Server (Master + Workers)
# ==========================================
resource "aws_security_group" "web_sg" {
  name        = "${var.project_name}-web-sg"
  description = "Security group for K3s Master and Worker nodes"
  vpc_id      = aws_vpc.main.id

  # HTTP
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
    description = "HTTP access"
  }

  # Bastion에서만 SSH 허용
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.monitoring_sg.id]
    description     = "SSH from Bastion only"
  }

  # 모든 아웃바운드 허용
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
    description = "Allow all outbound traffic"
  }

  tags = {
    Name        = "${var.project_name}-Web-SG"
    Environment = var.environment
    Role        = "K3s-Cluster"
  }
}

# ==========================================
# 보안 그룹 규칙 - K3s 통신용
# ==========================================

# Node Exporter (Prometheus → Worker)
resource "aws_security_group_rule" "monitoring_to_node_exporter" {
  type                     = "ingress"
  from_port                = 9100
  to_port                  = 9100
  protocol                 = "tcp"
  security_group_id        = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.monitoring_sg.id
  description              = "Prometheus to Node Exporter"
}

# cAdvisor (Prometheus → Worker)
resource "aws_security_group_rule" "monitoring_to_cadvisor" {
  type                     = "ingress"
  from_port                = 8080
  to_port                  = 8080
  protocol                 = "tcp"
  security_group_id        = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.monitoring_sg.id
  description              = "Prometheus to cAdvisor"
}

# Kubelet API (Master → Worker)
resource "aws_security_group_rule" "master_to_kubelet" {
  type                     = "ingress"
  from_port                = 10250
  to_port                  = 10250
  protocol                 = "tcp"
  security_group_id        = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.monitoring_sg.id
  description              = "Master to Worker Kubelet API"
}

# K8s API Server (Monitoring → Master)
resource "aws_security_group_rule" "monitoring_to_k8s_api" {
  type                     = "ingress"
  from_port                = 6443
  to_port                  = 6443
  protocol                 = "tcp"
  security_group_id        = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.monitoring_sg.id
  description              = "Monitoring to K8s API Server"
}

# 동일 SG 내 모든 통신 허용 (K3s 클러스터 내부)
resource "aws_security_group_rule" "allow_internal_all" {
  type                     = "ingress"
  from_port                = 0
  to_port                  = 0
  protocol                 = "-1"
  security_group_id        = aws_security_group.web_sg.id
  source_security_group_id = aws_security_group.web_sg.id
  description              = "Allow all internal traffic between K3s nodes"
}

# ==========================================
# EC2 인스턴스 - Master Node
# ==========================================
resource "aws_instance" "Master_server" {
  ami                    = var.ubuntu_ami
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  subnet_id              = aws_subnet.private_1.id
  key_name               = var.key_name

  tags = {
    Name        = "${var.project_name}-Master-Node"
    Environment = var.environment
    Role        = "K3s-Master"
    Scheduler   = "Managed by Lambda"
  }
}

# ==========================================
# EC2 인스턴스 - Worker Nodes
# ==========================================
resource "aws_instance" "Worker_server" {
  count = var.worker_count

  ami                    = var.ubuntu_ami
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.web_sg.id]
  subnet_id              = element([aws_subnet.private_2.id, aws_subnet.private_3.id], count.index)
  key_name               = var.key_name

  tags = {
    Name        = "${var.project_name}-Worker-Node-${count.index + 1}"
    Environment = var.environment
    Role        = "K3s-Worker"
    Scheduler   = "Managed by Lambda"
  }
}

# ==========================================
# EC2 인스턴스 - Monitoring Server (Bastion + Prometheus)
# ==========================================
resource "aws_instance" "monitoring_server" {
  ami                    = var.ubuntu_ami
  instance_type          = var.instance_type
  vpc_security_group_ids = [aws_security_group.monitoring_sg.id]
  subnet_id              = aws_subnet.public_1.id
  iam_instance_profile   = aws_iam_instance_profile.monitoring_profile.name
  key_name               = var.key_name

  tags = {
    Name        = "${var.project_name}-Monitoring-Server"
    Environment = var.environment
    Role        = "Bastion-Prometheus-Grafana"
    Scheduler   = "Managed by Lambda"
  }
}

resource "aws_s3_bucket" "tfstate" {
  bucket = "my-project-terraform-state-unique-name" # 세상에 하나뿐인 이름
}
