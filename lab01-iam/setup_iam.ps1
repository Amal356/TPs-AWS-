# Lab 01 : IAM (aligned with Le Cafe scenario)
$ErrorActionPreference = "Continue"
$PSNativeCommandUseErrorActionPreference = $false

function Save-JsonAscii {
    param(
        [string]$Path,
        [string]$Content
    )
    Set-Content -Path $Path -Value $Content -Encoding ascii
}

Write-Host "--- Users ---"
awslocal iam create-user --user-name alice 2>$null
awslocal iam create-user --user-name bob 2>$null
awslocal iam create-user --user-name charlie 2>$null

Write-Host "--- Groups ---"
awslocal iam create-group --group-name cafe-developers 2>$null
awslocal iam create-group --group-name cafe-operations 2>$null
awslocal iam add-user-to-group --user-name alice --group-name cafe-developers 2>$null
awslocal iam add-user-to-group --user-name bob --group-name cafe-developers 2>$null
awslocal iam add-user-to-group --user-name charlie --group-name cafe-operations 2>$null

Write-Host "--- Managed policies ---"
$devPolicy = @'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowS3BucketListing",
      "Effect": "Allow",
      "Action": ["s3:ListBucket"],
      "Resource": "arn:aws:s3:::lecafe-assets"
    },
    {
      "Sid": "AllowS3ObjectOperations",
      "Effect": "Allow",
      "Action": ["s3:GetObject","s3:PutObject","s3:DeleteObject"],
      "Resource": "arn:aws:s3:::lecafe-assets/*"
    }
  ]
}
'@
Save-JsonAscii -Path "developer-s3-policy.json" -Content $devPolicy

$opsPolicy = @'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowEC2ReadOnly",
      "Effect": "Allow",
      "Action": ["ec2:DescribeInstances","ec2:DescribeInstanceStatus","ec2:DescribeRegions","ec2:DescribeSecurityGroups","ec2:DescribeVpcs"],
      "Resource": "*"
    },
    {
      "Sid": "AllowCloudWatchReadOnly",
      "Effect": "Allow",
      "Action": ["logs:DescribeLogGroups","logs:DescribeLogStreams","logs:GetLogEvents","logs:FilterLogEvents"],
      "Resource": "*"
    }
  ]
}
'@
Save-JsonAscii -Path "operations-policy.json" -Content $opsPolicy

$devPolicyFile = (Resolve-Path "developer-s3-policy.json").Path
$opsPolicyFile = (Resolve-Path "operations-policy.json").Path
awslocal iam create-policy --policy-name LeCafe-Developer-S3 --policy-document "file://$devPolicyFile" 2>$null
awslocal iam create-policy --policy-name LeCafe-Operations-ReadOnly --policy-document "file://$opsPolicyFile" 2>$null
awslocal iam attach-group-policy --group-name cafe-developers --policy-arn arn:aws:iam::000000000000:policy/LeCafe-Developer-S3 2>$null
awslocal iam attach-group-policy --group-name cafe-operations --policy-arn arn:aws:iam::000000000000:policy/LeCafe-Operations-ReadOnly 2>$null

Write-Host "--- App role ---"
$trustPolicy = @'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowEC2ToAssumeRole",
      "Effect": "Allow",
      "Principal": { "Service": "ec2.amazonaws.com" },
      "Action": "sts:AssumeRole"
    }
  ]
}
'@
Save-JsonAscii -Path "trust-policy.json" -Content $trustPolicy

$appPolicy = @'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowS3AssetRead",
      "Effect": "Allow",
      "Action": ["s3:GetObject","s3:ListBucket"],
      "Resource": ["arn:aws:s3:::lecafe-assets","arn:aws:s3:::lecafe-assets/*"]
    },
    {
      "Sid": "AllowSQSOrderWrite",
      "Effect": "Allow",
      "Action": ["sqs:SendMessage","sqs:GetQueueUrl","sqs:GetQueueAttributes"],
      "Resource": "arn:aws:sqs:us-east-1:000000000000:lecafe-orders"
    }
  ]
}
'@
Save-JsonAscii -Path "app-role-policy.json" -Content $appPolicy

$trustPolicyFile = (Resolve-Path "trust-policy.json").Path
$appPolicyFile = (Resolve-Path "app-role-policy.json").Path
awslocal iam create-role --role-name lecafe-app-role --assume-role-policy-document "file://$trustPolicyFile" 2>$null
awslocal iam put-role-policy --role-name lecafe-app-role --policy-name LeCafe-App-Permissions --policy-document "file://$appPolicyFile"

Write-Host "--- Supporting resources ---"
awslocal s3 mb s3://lecafe-assets 2>$null
awslocal sqs create-queue --queue-name lecafe-orders 2>$null

Write-Host "--- Verification ---"
awslocal iam list-users
awslocal iam list-groups
awslocal iam list-roles

Remove-Item developer-s3-policy.json, operations-policy.json, trust-policy.json, app-role-policy.json -ErrorAction SilentlyContinue
Write-Host "Lab 01 IAM complete."
