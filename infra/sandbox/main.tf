terraform {
    required_providers {
        aws = {
            source = "hashicorp/aws"
            version = "~> 6.0" #any 6.0 not 7
        }
    }
}

provider "aws" {
    region = "ap-south-1"

    default_tags {
        tags = {
            Project = "shortlink"
        }
    }
}

resource "aws_s3_bucket" "sandbox" {
    bucket = "shortlink-sandbox-72532-v2"

    tags = {
        Purpose = "learning"
    }
}