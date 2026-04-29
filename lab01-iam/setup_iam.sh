#!/bin/bash

# Lab 01 : IAM (aligned with Le Cafe scenario)
set -e

echo "--- Users ---"
awslocal iam create-user --user-name alice 2>/dev/null || true
awslocal iam create-user --user-name bob 2>/dev/null || true
awslocal iam create-user --user-name charlie 2>/dev/null || true

echo "--- Groups ---"
awslocal iam create-group --group-name cafe-developers 2>/dev/null || true
awslocal iam create-group --group-name cafe-operations 2>/dev/null || true
awslocal iam add-user-to-group --user-name alice --group-name cafe-developers 2>/dev/null || true
awslocal iam add-user-to-group --user-name bob --group-name cafe-developers 2>/dev/null || true
awslocal iam add-user-to-group --user-name charlie --group-name cafe-operations 2>/dev/null || true

echo "--- Managed policies ---"
cat <<EOF > developer-s3-policy.json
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
      "Action": ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"],
      "Resource": "arn:aws:s3:::lecafe-assets/*"
    }
  ]
}
EOF

cat <<EOF > operations-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowEC2ReadOnly",
      "Effect": "Allow",
      "Action": [
        "ec2:DescribeInstances",
        "ec2:DescribeInstanceStatus",
        "ec2:DescribeRegions",
        "ec2:DescribeSecurityGroups",
        "ec2:DescribeVpcs"
      ],
      "Resource": "*"
    },
    {
      "Sid": "AllowCloudWatchReadOnly",
      "Effect": "Allow",
      "Action": [
        "logs:DescribeLogGroups",
        "logs:DescribeLogStreams",
        "logs:GetLogEvents",
        "logs:FilterLogEvents"
      ],
      "Resource": "*"
    }
  ]
}
EOF

awslocal iam create-policy --policy-name LeCafe-Developer-S3 --policy-document file://developer-s3-policy.json 2>/dev/null || true
awslocal iam create-policy --policy-name LeCafe-Operations-ReadOnly --policy-document file://operations-policy.json 2>/dev/null || true
awslocal iam attach-group-policy --group-name cafe-developers --policy-arn arn:aws:iam::000000000000:policy/LeCafe-Developer-S3 2>/dev/null || true
awslocal iam attach-group-policy --group-name cafe-operations --policy-arn arn:aws:iam::000000000000:policy/LeCafe-Operations-ReadOnly 2>/dev/null || true

echo "--- App role ---"
cat <<EOF > trust-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowEC2ToAssumeRole",
      "Effect": "Allow",
      "Principal": {"Service": "ec2.amazonaws.com"},
      "Action": "sts:AssumeRole"
    }
  ]
}
EOF

cat <<EOF > app-role-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowS3AssetRead",
      "Effect": "Allow",
      "Action": ["s3:GetObject", "s3:ListBucket"],
      "Resource": ["arn:aws:s3:::lecafe-assets", "arn:aws:s3:::lecafe-assets/*"]
    },
    {
      "Sid": "AllowSQSOrderWrite",
      "Effect": "Allow",
      "Action": ["sqs:SendMessage", "sqs:GetQueueUrl", "sqs:GetQueueAttributes"],
      "Resource": "arn:aws:sqs:us-east-1:000000000000:lecafe-orders"
    }
  ]
}
EOF

awslocal iam create-role --role-name lecafe-app-role --assume-role-policy-document file://trust-policy.json 2>/dev/null || true
awslocal iam put-role-policy --role-name lecafe-app-role --policy-name LeCafe-App-Permissions --policy-document file://app-role-policy.json

echo "--- Supporting resources ---"
awslocal s3 mb s3://lecafe-assets 2>/dev/null || true
awslocal sqs create-queue --queue-name lecafe-orders 2>/dev/null || true

echo "--- Verification ---"
awslocal iam list-users
awslocal iam list-groups
awslocal iam list-roles

rm -f developer-s3-policy.json operations-policy.json trust-policy.json app-role-policy.json
echo "Lab 01 IAM complete."
