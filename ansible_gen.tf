# Ansible 인벤토리 파일 자동 생성
# Terraform이 생성한 EC2 인스턴스 정보를 Ansible에 전달

resource "local_file" "ansible_inventory" {
  content = <<-EOT
# Auto-generated Ansible Inventory by Terraform
# Generated at: ${timestamp()}

[master]
# Master 노드 (Private Subnet)
${aws_instance.Master_server.private_ip} ansible_user=ubuntu ansible_ssh_private_key_file=./Hello_kt.pem

[worker]
# Worker 노드들 (Private Subnet)
%{for idx, worker in aws_instance.Worker_server~}
${worker.private_ip} ansible_user=ubuntu ansible_ssh_private_key_file=./Hello_kt.pem
%{endfor~}

[monitoring]
# 모니터링 서버 (Public Subnet - Bastion 역할)
${aws_instance.monitoring_server.public_ip} ansible_user=ubuntu ansible_ssh_private_key_file=./Hello_kt.pem

[k3s_cluster:children]
master
worker

[k3s_cluster:vars]
ansible_user=ubuntu
ansible_ssh_private_key_file=./Hello_kt.pem
# Bastion(Monitoring) 서버를 경유하여 Private 노드들에 접속
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o ProxyCommand="ssh -W %h:%p -q ubuntu@${aws_instance.monitoring_server.public_ip} -i ./Hello_kt.pem"'

[all:vars]
# Ansible 공통 설정
ansible_python_interpreter=/usr/bin/python3
ansible_ssh_retries=3
ansible_ssh_timeout=30
EOT

  filename = "${path.module}/ansible/inventory/aws.ini"
  
  # EC2 인스턴스들이 생성된 후에 실행
  depends_on = [
    aws_instance.Master_server,
    aws_instance.Worker_server,
    aws_instance.monitoring_server
  ]
}
