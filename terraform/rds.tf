variable "db_password" {
  type      = string
  sensitive = true
}

resource "aws_db_subnet_group" "sbi_db_subnet" {
  name       = "sbi-db-subnet-group"
  subnet_ids = module.vpc.private_subnets
}

resource "aws_security_group" "rds_sg" {
  name   = "sbi-rds-sg"
  vpc_id = module.vpc.vpc_id

  # Least Privilege: Only EKS nodes can talk to PostgreSQL
  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [module.eks.node_security_group_id]
  }
}

resource "aws_db_instance" "sbi_postgres" {
  identifier             = "sbi-bank-db"
  engine                 = "postgres"
  engine_version = "16"
  instance_class         = "db.t3.micro"
  allocated_storage      = 20
  storage_encrypted      = true # DevSecOps: Encryption at Rest
  db_name                = "sbi_bank"
  username               = "sbi_admin"
  password               = var.db_password
  db_subnet_group_name   = aws_db_subnet_group.sbi_db_subnet.name
  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  publicly_accessible    = false # DevSecOps: Private only
  skip_final_snapshot    = true
}

output "rds_endpoint" {
  value = aws_db_instance.sbi_postgres.address
}
