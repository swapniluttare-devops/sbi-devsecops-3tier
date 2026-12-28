resource "aws_ecr_repository" "frontend" {
  name                 = "sbi-frontend"
  image_tag_mutability = "IMMUTABLE" # DevSecOps: prevents tag overwriting
  image_scanning_configuration {
    scan_on_push = true
  }
}

resource "aws_ecr_repository" "backend" {
  name                 = "sbi-backend"
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration {
    scan_on_push = true
  }
}
