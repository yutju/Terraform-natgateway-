terraform apply \
  -target=aws_eip.nat_eip \
  -target=aws_nat_gateway.nat_gw \
  -target=aws_route.private_internet_route \
  -auto-approve