# 🚀 빠른 시작 가이드

## 1단계: 배포 (5분)

```bash
cd terraform
terraform init
terraform apply
```

## 2단계: NAT Gateway 제어

### ⚙️ 작업 시작할 때
```bash
./scripts/enable-nat.sh
```

### 💰 작업 끝났을 때
```bash
./scripts/disable-nat.sh
```

## 3단계: 서버 접속

### Bastion 접속
```bash
# 출력된 IP 확인
terraform output monitoring_public_ip

# SSH 접속
ssh -i Hello_kt.pem ubuntu@<PUBLIC_IP>
```

### Private 노드 접속
```bash
# Bastion을 거쳐서 Master에 접속
terraform output ssh_master_via_bastion
```

## 비용 절감 팁 💡

| 사용 패턴 | 하루 비용 | 3주 비용 |
|-----------|----------|----------|
| 24시간 켜둠 | $1.42 | $30 |
| 4시간만 사용 | $0.24 | $5 |
| 필요할 때만 | 실사용 | $3-7 |

**추천**: 작업할 때만 NAT를 켜고, 끝나면 바로 끄세요!

## 문제 해결

### Private 서브넷에서 인터넷 안 됨
```bash
# NAT 상태 확인
terraform output nat_gateway_status

# NAT 활성화
./scripts/enable-nat.sh
```

### IP 주소가 바뀌었나요?
```bash
# EIP는 항상 유지됩니다
terraform output nat_eip_address
```

## 주요 명령어

```bash
# 전체 배포
./scripts/deploy-all.sh

# NAT 제어
./scripts/enable-nat.sh
./scripts/disable-nat.sh

# 상태 확인
terraform output
terraform show

# 리소스 정리
terraform destroy
```

## 자동 스케줄

- **10:00 KST**: EC2 자동 시작
- **14:00 KST**: EC2 자동 중지

Lambda가 자동으로 처리합니다!

## 모니터링 접속

```bash
# Prometheus
http://<PUBLIC_IP>:9090

# Grafana
http://<PUBLIC_IP>:3000
```

## ⚠️ 중요!

1. **작업 후 NAT 끄기**: 비용 절감
2. **EIP는 유지됨**: IP 주소 안 바뀜
3. **Lambda 자동 실행**: 평일 10-14시
