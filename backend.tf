# Terraform State Backend 설정
# S3 버킷에 state 파일 저장 및 DynamoDB로 Lock 관리

/*terraform {
  backend "s3" {
    bucket         = "hellokt-terraform-state-407002402096"
    key            = "applunch/terraform.tfstate"
    region         = "ap-northeast-2"
   # dynamodb_table = "terraform-lock"
    encrypt        = true
  }
}*/
