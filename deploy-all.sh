#!/bin/bash
# 전체 인프라 배포 스크립트
# Terraform으로 AWS 인프라를 완전히 배포합니다

set -e

echo "╔═══════════════════════════════════════════════════════════╗"
echo "║     🚀 K3s Cluster 인프라 배포 시작                      ║"
echo "╚═══════════════════════════════════════════════════════════╝"
echo ""

# 1. Terraform 초기화
echo "📦 Step 1/4: Terraform 초기화 중..."
terraform init
echo "✅ 완료"
echo ""

# 2. Plan 확인
echo "📋 Step 2/4: 배포 계획 확인 중..."
terraform plan
echo ""

read -p "위 계획대로 배포하시겠습니까? (yes/no): " CONFIRM
if [ "$CONFIRM" != "yes" ]; then
    echo "❌ 배포가 취소되었습니다."
    exit 0
fi
echo ""

# 3. Apply 실행
echo "⚙️  Step 3/4: 인프라 생성 중..."
echo "   예상 소요 시간: 5-10분"
terraform apply -auto-approve
echo "✅ 완료"
echo ""

# 4. 결과 출력
echo "📊 Step 4/4: 배포 정보 확인"
echo ""
terraform output quick_guide
echo ""

# Ansible 인벤토리 확인
echo "📝 Ansible 인벤토리가 생성되었습니다:"
echo "   위치: ansible/inventory/aws.ini"
echo ""

# NAT Gateway 상태에 따른 안내
NAT_STATUS=$(terraform output -raw nat_gateway_status 2>/dev/null || echo "Unknown")
if [[ $NAT_STATUS == *"Disabled"* ]]; then
    echo "⚠️  NAT Gateway가 비활성화되어 있습니다."
    echo "   Private 서브넷에서 인터넷이 필요하면:"
    echo "   ./scripts/enable-nat.sh"
    echo ""
fi

echo "╔═══════════════════════════════════════════════════════════╗"
echo "║     ✅ 배포 완료!                                        ║"
echo "╚═══════════════════════════════════════════════════════════╝"
