# 코드 개선 내역 및 문제 해결

## 🔍 발견된 문제점과 해결 방법

### 1. Lambda Python 코드 불일치
**문제**: 
- `ec2_start.py`: `os.environ.get('INSTANCE_IDS', '')` (안전)
- `ec2_stop.py`: `os.environ['INSTANCE_IDS']` (에러 가능)

**해결**:
```python
# 통일된 방식 + 에러 처리
raw_ids = os.environ.get('INSTANCE_IDS', '')
if not raw_ids:
    print("❌ 환경변수 없음")
    return
```

### 2. NAT Gateway와 EIP 동시 삭제
**문제**: 
```terraform
# 기존 코드
resource "aws_eip" "nat_eip" {
  count = var.enable_nat_gateway ? 1 : 0  # ❌ NAT 꺼지면 EIP도 삭제!
}
```

**결과**: IP 주소가 바뀜!

**해결**:
```terraform
# 개선된 코드
resource "aws_eip" "nat_eip" {
  domain = "vpc"  # ✅ 항상 유지! count 제거
}

resource "aws_nat_gateway" "nat_gw" {
  count         = var.enable_nat_gateway ? 1 : 0
  allocation_id = aws_eip.nat_eip.id  # [0] 제거
}
```

**장점**:
- ✅ IP 주소 절대 안 바뀜
- ✅ EIP 비용: $0.005/h (NAT 꺼져도 유지)
- ✅ 3주 추가 비용: 약 $2.5

### 3. Route Table 타이밍 이슈
**문제**:
```terraform
# 기존 코드
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.main.id
  
  dynamic "route" {
    for_each = var.enable_nat_gateway ? [1] : []
    content {
      cidr_block     = "0.0.0.0/0"
      nat_gateway_id = aws_nat_gateway.nat_gw[0].id
    }
  }
}
```

**문제점**: NAT Gateway가 완전히 준비되기 전에 route 추가 시도 가능

**해결**:
```terraform
# Route를 별도 리소스로 분리
resource "aws_route_table" "private_rt" {
  vpc_id = aws_vpc.main.id
}

resource "aws_route" "private_internet" {
  count                  = var.enable_nat_gateway ? 1 : 0
  route_table_id         = aws_route_table.private_rt.id
  destination_cidr_block = "0.0.0.0/0"
  nat_gateway_id         = aws_nat_gateway.nat_gw[0].id
  
  depends_on = [aws_nat_gateway.nat_gw]  # ✅ 명시적 의존성
  
  timeouts {
    create = "5m"  # ✅ 타임아웃 설정
  }
}
```

### 4. 변수 관리 부재
**문제**: 하드코딩된 값들
```terraform
# 기존
cidr_block = "10.0.0.0/16"
instance_type = "t3.micro"
count = 2
```

**해결**: 변수로 중앙 관리
```terraform
# variables.tf
variable "vpc_cidr" {
  default = "10.0.0.0/16"
}

variable "worker_count" {
  default = 2
}

# 사용
cidr_block = var.vpc_cidr
count      = var.worker_count
```

### 5. 태그 누락
**문제**: 리소스 식별 어려움

**해결**:
```terraform
tags = {
  Name        = "${var.project_name}-Resource-Name"
  Environment = var.environment
  ManagedBy   = "Terraform"
  Role        = "K3s-Master"
}
```

### 6. 출력값 부족
**문제**: 배포 후 정보 확인 어려움

**해결**: 상세한 outputs.tf 작성
```terraform
output "quick_guide" {
  value = <<-EOT
  접속 방법, NAT 상태, 비용 정보 등 포함
  EOT
}
```

## 📊 비용 비교

### 기존 방식 (EIP도 삭제)
| 상태 | 비용 | 문제점 |
|------|------|--------|
| NAT 활성 | $0.059/h | - |
| NAT 비활성 | $0 | IP 주소 바뀜 ❌ |

### 개선된 방식 (EIP 유지)
| 상태 | 비용 | 장점 |
|------|------|------|
| NAT 활성 | $0.059/h | IP 유지 ✅ |
| NAT 비활성 | $0.005/h | IP 유지 ✅ |

**3주 비용 차이**: $2.52 (IP 주소 유지 비용)

## 🎯 NAT Gateway 제어 시나리오

### 시나리오 1: 24시간 사용
```bash
terraform apply -var="enable_nat_gateway=true"
# 3주 비용: ~$45
```

### 시나리오 2: 근무시간만 (4h/일)
```bash
# 매일
09:50 - enable-nat.sh
10:00 - EC2 시작 (Lambda)
14:00 - EC2 중지 (Lambda)
14:10 - disable-nat.sh

# 3주 비용: ~$7.5
```

### 시나리오 3: 필요할 때만
```bash
# 작업 시작
./scripts/enable-nat.sh

# 작업 중...

# 작업 종료
./scripts/disable-nat.sh

# 3주 비용: 실사용 시간만 (~$5-10)
```

## ✨ 주요 개선 사항

### 1. 파일 구조 개선
```
Before: 모든 코드가 한 파일에
After: 역할별로 분리 (network.tf, compute.tf, iam.tf 등)
```

### 2. 에러 처리 강화
```python
# Lambda 함수에 try-except, 상세한 로깅 추가
# 환경변수 검증 로직 추가
```

### 3. 문서화
```
- README.md: 사용 방법 상세 안내
- 주석: 모든 리소스에 설명 추가
- outputs.tf: 배포 후 필요한 정보 자동 출력
```

### 4. 자동화 스크립트
```bash
- deploy-all.sh: 전체 배포
- enable-nat.sh: NAT 활성화
- disable-nat.sh: NAT 비활성화
```

### 5. 보안 강화
```
- .gitignore에 민감 정보 제외
- IAM 역할 최소 권한 원칙
- Security Group 규칙 명확화
```

## 🔐 보안 체크리스트

- [x] SSH 키(.pem) gitignore 처리
- [x] terraform.tfvars gitignore 처리
- [x] Security Group 최소 권한
- [x] IAM Role 최소 권한
- [x] Private 서브넷 격리
- [x] Bastion을 통한 접근만 허용

## 📝 사용 전 체크리스트

### 배포 전
- [ ] AWS 자격증명 설정 (`aws configure`)
- [ ] S3 버킷 존재 확인 (backend.tf)
- [ ] DynamoDB 테이블 존재 확인
- [ ] Hello_kt.pem 파일 준비
- [ ] terraform.tfvars 파일 설정

### 배포 후
- [ ] NAT Gateway 상태 확인
- [ ] EC2 인스턴스 상태 확인
- [ ] Bastion 접속 테스트
- [ ] Ansible 인벤토리 확인
- [ ] Lambda 함수 테스트

### 비용 관리
- [ ] 작업 종료 후 NAT 비활성화
- [ ] CloudWatch로 비용 모니터링
- [ ] 불필요한 리소스 정리

## 🚨 주의사항

### NAT Gateway 비활성화 시
```
❌ Private 서브넷에서 다음 작업 불가:
- apt update/install
- docker pull
- git clone (외부 저장소)
- pip install
- npm install

✅ 여전히 가능한 작업:
- SSH 접속 (Bastion 경유)
- Private 서브넷 내부 통신
- kubectl 명령 (이미 설치된 경우)
```

### EIP 유지의 장점
```
✅ IP 주소 변경 없음
✅ 화이트리스트 재설정 불필요
✅ DNS 레코드 변경 불필요
✅ 빠른 재활성화 가능

💰 추가 비용: 시간당 $0.005 (매우 적음)
```

## 🎓 학습 포인트

1. **Terraform Count**: 조건부 리소스 생성
2. **Dynamic Blocks**: 동적 블록 생성
3. **Depends_on**: 명시적 의존성 관리
4. **Timeouts**: 리소스 생성/삭제 타임아웃
5. **Outputs**: 배포 정보 관리
6. **Lambda + EventBridge**: 서버리스 자동화
7. **Bastion Pattern**: 안전한 Private 접근

## 📚 추가 학습 자료

- [Terraform AWS Provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)
- [AWS NAT Gateway](https://docs.aws.amazon.com/vpc/latest/userguide/vpc-nat-gateway.html)
- [Lambda with Terraform](https://learn.hashicorp.com/tutorials/terraform/lambda-api-gateway)
- [K3s Documentation](https://k3s.io/)

