# K3s Cluster on AWS with Terraform

Terraform으로 AWS에 K3s 클러스터를 배포하고, Lambda로 EC2 자동 스케줄링을 관리하는 프로젝트입니다.

## 📁 프로젝트 구조

```
terraform/
├── lambda/                      # Lambda 함수 코드      (람다 디렉토리도 안만듦)
│   ├── ec2_start.py            # EC2 시작 스크립트
│   ├── ec2_stop.py             # EC2 중지 스크립트
│   ├── ec2_start.zip           # (자동 생성)
│   └── ec2_stop.zip            # (자동 생성)
│
├── ansible/
│   └── inventory/
│       └── aws.ini             # Ansible 인벤토리 (자동 생성)
│
├── scripts/                    # 헬퍼 스크립트   테스트할때 불편해서 스크립트는 디렉토리따로 안만듬 (아직반영안됨) 
│   ├── deploy-all.sh          # 전체 배포
│   ├── enable-nat.sh          # NAT Gateway 활성화
│   └── disable-nat.sh         # NAT Gateway 비활성화
│
├── backend.tf                  # S3 Backend
├── provider.tf                 # AWS Provider
├── variables.tf                # 변수 정의
├── terraform.tfvars           # 변수 값 설정
├── outputs.tf                 # 출력값
│
├── network.tf                 # VPC, Subnet, IGW, NAT
├── compute.tf                 # EC2, Security Groups
├── iam.tf                     # IAM Roles
├── ansible_gen.tf            # Ansible 인벤토리 생성
└── automation.tf             # Lambda Scheduler
```

## 🏗️ 인프라 구성

### 네트워크
- **VPC**: 10.0.0.0/16
- **Public Subnet**: 10.0.1.0/24 (Monitoring 서버)
- **Private Subnets**: 
  - 10.0.2.0/24 (Master 노드)
  - 10.0.3.0/24 (Worker 노드 1)
  - 10.0.4.0/24 (Worker 노드 2)

### 서버 구성
- **Master 노드**: K3s Master (Private)
- **Worker 노드**: K3s Worker × 2 (Private)
- **Monitoring 서버**: Bastion + Prometheus + Grafana (Public)

### 자동화
- **Lambda Scheduler**: 
  - 매일 10:00 KST: EC2 시작
  - 매일 14:00 KST: EC2 중지

## 🚀 빠른 시작

### 1. 초기 배포

```bash
# 1-1. Terraform 초기화
terraform init

# 1-2. 계획 확인
terraform plan

# 1-3. 배포 실행
terraform apply

# 또는 한 번에 실행
./scripts/deploy-all.sh
```

### 2. NAT Gateway 관리 (중요!)

NAT Gateway는 **시간당 $0.059 + 데이터 비용**이 발생합니다.

#### NAT 활성화 (인프라 사용 시)
```bash
./scripts/enable-nat.sh

# 또는
terraform apply -var="enable_nat_gateway=true"
```

#### NAT 비활성화 (비용 절감)
```bash
./scripts/disable-nat.sh

# 또는
terraform apply -var="enable_nat_gateway=false"
```

**💡 Tip**: NAT를 비활성화해도 **EIP는 유지**되므로 IP 주소가 변경되지 않습니다!

### 3. 서버 접속

#### Bastion(Monitoring) 서버 접속
```bash
ssh -i Hello_kt.pem ubuntu@<MONITORING_PUBLIC_IP>
```

#### Master 노드 접속 (Bastion 경유)
```bash
ssh -i Hello_kt.pem \
  -o ProxyCommand="ssh -W %h:%p -q ubuntu@<MONITORING_PUBLIC_IP> -i Hello_kt.pem" \
  ubuntu@<MASTER_PRIVATE_IP>
```

### 4. Ansible 실행

```bash
# 인벤토리 확인
cat ansible/inventory/aws.ini

# Playbook 실행
ansible-playbook -i ansible/inventory/aws.ini playbooks/your-playbook.yml
```

## 💰 비용 관리

### NAT Gateway 비용

| 상태 | 시간당 | 일일 (24h) | 주간 (7일) | 월간 (30일) |
|------|--------|-----------|-----------|------------|
| 활성화 | $0.059 | $1.42 | $9.91 | $42.48 |
| 비활성화 | $0.005 | $0.12 | $0.84 | $3.60 |
| **절감액** | **$0.054** | **$1.30** | **$9.07** | **$38.88** |

### 비용 절감 전략

#### 전략 1: 근무 시간만 사용 (추천)
```bash
# 매일 아침 (09:55 KST)
./scripts/enable-nat.sh

# Lambda가 10:00에 EC2 시작

# Lambda가 14:00에 EC2 중지

# 매일 저녁 (14:10 KST)
./scripts/disable-nat.sh
```
**예상 비용**: 하루 4시간 × 21일 = **약 $5/3주**

#### 전략 2: 필요할 때만 수동 제어
```bash
# 작업 시작
./scripts/enable-nat.sh

# ... 작업 진행 ...

# 작업 종료
./scripts/disable-nat.sh
```
**예상 비용**: 실제 사용 시간만 과금

## 📊 모니터링

배포 후 다음 URL로 접속 가능합니다:

- **Prometheus**: http://<MONITORING_IP>:9090
- **Grafana**: http://<MONITORING_IP>:3000

## ⏰ Lambda Scheduler

### 스케줄 확인
```bash
terraform output scheduler_info
```

### 스케줄 변경
`terraform.tfvars` 파일 수정:
```hcl
ec2_start_time = "cron(0 1 * * ? *)"  # UTC 01:00 = KST 10:00
ec2_stop_time  = "cron(0 5 * * ? *)"  # UTC 05:00 = KST 14:00
```

적용:
```bash
terraform apply
```

## 🔧 문제 해결

### Q1: Private 서브넷에서 인터넷이 안 됩니다
**A**: NAT Gateway가 비활성화되어 있을 수 있습니다.
```bash
terraform output nat_gateway_status
./scripts/enable-nat.sh
```

### Q2: NAT를 껐다 켰는데 IP가 바뀌었나요?
**A**: 아니요. EIP는 항상 유지되므로 IP는 변경되지 않습니다.
```bash
terraform output nat_eip_address
```

### Q3: Lambda가 작동하지 않습니다
**A**: CloudWatch Logs에서 확인:
```bash
aws logs tail /aws/lambda/<FUNCTION_NAME> --follow
```

### Q4: Ansible이 Private 노드에 연결 안 됩니다
**A**: Bastion 서버에 먼저 SSH 접속이 되는지 확인:
```bash
ssh -i Hello_kt.pem ubuntu@<MONITORING_IP>
```

## 🗑️ 리소스 정리

### 전체 삭제
```bash
terraform destroy
```

### NAT Gateway만 삭제 (다른 리소스 유지)
```bash
./scripts/disable-nat.sh
```

## ⚠️ 주의사항

1. **NAT Gateway 비용**: 사용하지 않을 때는 반드시 비활성화하세요
2. **EIP 유지**: EIP는 항상 유지되며 시간당 $0.005의 작은 비용 발생
3. **Lambda 환경변수**: EC2 인스턴스를 추가/제거하면 Lambda 함수가 자동으로 업데이트됨
4. **State 파일**: S3에 저장되므로 여러 사람이 협업 가능

## 📝 변경 이력

### v1.0.0
- 초기 배포
- NAT Gateway 선택적 제어 기능
- Lambda Scheduler
- Ansible 인벤토리 자동 생성

## 📄 라이선스

MIT License

## 🤝 기여

Issue와 Pull Request를 환영합니다!

## 📧 문의

프로젝트 관련 문의사항이 있으시면 Issue를 생성해주세요.
