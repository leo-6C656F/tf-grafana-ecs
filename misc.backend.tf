terraform {
  backend "s3" {
    # IMPORTANT: Replace these values before using!
    # 1. Create an S3 bucket for state storage
    # 2. Create a DynamoDB table with primary key "LockID" (String)
    # 3. Update the values below

    bucket         = "s3-bucket"  # Replace with your bucket name
    key            = "grafana/terraform.tfstate"
    region         = "us-east-2"  # Should match your deployment region
    dynamodb_table = "terraform-locks"  # Replace with your DynamoDB table name

    # Security: Enable encryption for state file
    encrypt        = true
    # Optional: Specify KMS key for encryption (recommended)
    # kms_key_id     = "arn:aws:kms:us-east-2:ACCOUNT_ID:key/KEY_ID"

    shared_credentials_file = "$HOME/.aws/credentials"
  }
}