terraform {
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {                                    # where this config keeps its state
    bucket          = "shortlink-tfstate-72532"
    key             = "envs/dev/terraform.tfstate"  # path inside the bucket
    region          = "ap-south-1"
    encrypt         = true
    use_lockfile    = true                          # turn on locking
  }
}

provider "aws"  {
    region = "ap-south-1"
    default_tags {
        tags = { Project = "shortlink" }
    }
}

resource "terraform_data" "lock_demo" {}            # creates nothing in AWS