locals {
  public_subnets = {
    "ap-south-1a" = "10.0.1.0/24"
    "ap-south-1b" = "10.0.2.0/24"
  }
  private_subnets = {
    "ap-south-1a" = "10.0.11.0/24"
    "ap-south-1b" = "10.0.12.0/24"
  }
}

resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "shortlink-dev" }
}

resource "aws_subnet" "public" {
  for_each                = local.public_subnets # one subnet per map entry
  vpc_id                  = aws_vpc.main.id
  availability_zone       = each.key
  cidr_block              = each.value
  map_public_ip_on_launch = true
  tags                    = { Name = "shortlink-dev-public-${each.key}" }
}

resource "aws_subnet" "private" {
  for_each          = local.private_subnets
  vpc_id            = aws_vpc.main.id
  availability_zone = each.key
  cidr_block        = each.value
  tags              = { Name = "shortlink-dev-private-${each.key}" }
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "shortlink-dev" }
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  tags = { Name = "shortlink-dev-public" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "shortlink-dev-private" }
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

#┌─────────────────────────────────┬─────────────────────────────────────────┬───────────────────────────────────────────────────────────────────────────────────────────────────────────┐
#│              Block              │                 Purpose                 │                                           Settings that matter                                            │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ locals                          │ A lookup list for your own use. Creates │ zone → address range                                                                                      │
#│                                 │  nothing                                │                                                                                                           │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ aws_vpc main                    │ The private network everything sits in  │ cidr_block: its address space. enable_dns_hostnames: machines can get DNS names                           │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ aws_subnet public               │ Two slices of the VPC, one per zone     │ for_each: repeat this block per list entry, with each.key the zone and each.value the range.              │
#│                                 │                                         │ map_public_ip_on_launch: machines launched here get a public IP                                           │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ aws_subnet private              │ Two more slices                         │ The same, without public IPs                                                                              │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ aws_internet_gateway            │ The door to the internet                │ vpc_id: which VPC it's attached to                                                                        │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ aws_route_table public          │ Directions: "anywhere else (0.0.0.0/0), │ the route block                                                                                           │
#│                                 │  use the gateway"                       │                                                                                                           │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ aws_route_table private         │ Directions with no way out              │ no route block                                                                                            │
#├─────────────────────────────────┼─────────────────────────────────────────┼───────────────────────────────────────────────────────────────────────────────────────────────────────────┤
#│ aws_route_table_association     │ Says which subnet follows which table   │ subnet_id, route_table_id                                                                                 │
#│ (both)                          │                                         │                                                                                                           │
#└─────────────────────────────────┴─────────────────────────────────────────┴───────────────────────────────────────────────────────────────────────────────────────────────────────────┘