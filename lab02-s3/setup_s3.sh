#!/bin/bash

# Lab 02 : S3 (aligned with Le Cafe scenario)
set -e

ASSETS_BUCKET="lecafe-assets"
WEBSITE_BUCKET="lecafe-website"
LOGS_BUCKET="lecafe-logs"

echo "--- Create buckets ---"
awslocal s3 mb s3://$ASSETS_BUCKET 2>/dev/null || true
awslocal s3 mb s3://$WEBSITE_BUCKET 2>/dev/null || true
awslocal s3 mb s3://$LOGS_BUCKET 2>/dev/null || true

echo "--- Enable versioning on assets bucket ---"
awslocal s3api put-bucket-versioning --bucket $ASSETS_BUCKET --versioning-configuration Status=Enabled

echo "--- Restrictive policy on assets bucket (app role only) ---"
cat <<EOF > assets-bucket-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowLeCafeAppRole",
      "Effect": "Allow",
      "Principal": {"AWS": "arn:aws:iam::000000000000:role/lecafe-app-role"},
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::lecafe-assets", "arn:aws:s3:::lecafe-assets/*"]
    },
    {
      "Sid": "ExplicitDenyOthers",
      "Effect": "Deny",
      "Principal": "*",
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::lecafe-assets", "arn:aws:s3:::lecafe-assets/*"],
      "Condition": {
        "StringNotEquals": {"aws:PrincipalArn": "arn:aws:iam::000000000000:role/lecafe-app-role"}
      }
    }
  ]
}
EOF
awslocal s3api put-bucket-policy --bucket $ASSETS_BUCKET --policy file://assets-bucket-policy.json || true

echo "--- Static website bucket ---"
cat <<EOF > index.html
<html><body><h1>Le Cafe</h1><a href="/menu.html">Menu</a></body></html>
EOF
cat <<EOF > menu.html
<html><body><h1>Menu</h1><p>Espresso - 2.50</p></body></html>
EOF
cat <<EOF > error.html
<html><body><h1>404</h1></body></html>
EOF

awslocal s3 cp index.html s3://$WEBSITE_BUCKET/index.html
awslocal s3 cp menu.html s3://$WEBSITE_BUCKET/menu.html
awslocal s3 cp error.html s3://$WEBSITE_BUCKET/error.html

cat <<EOF > website-bucket-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "PublicReadGetObject",
      "Effect": "Allow",
      "Principal": "*",
      "Action": "s3:GetObject",
      "Resource": "arn:aws:s3:::lecafe-website/*"
    }
  ]
}
EOF
awslocal s3api put-bucket-policy --bucket $WEBSITE_BUCKET --policy file://website-bucket-policy.json
awslocal s3api put-bucket-website --bucket $WEBSITE_BUCKET --website-configuration '{"IndexDocument":{"Suffix":"index.html"},"ErrorDocument":{"Key":"error.html"}}'

echo "--- Lifecycle for logs bucket ---"
cat <<EOF > lifecycle.json
{
  "Rules": [
    {
      "ID": "ExpireLogs",
      "Status": "Enabled",
      "Filter": {"Prefix": "app-logs/"},
      "Expiration": {"Days": 30},
      "NoncurrentVersionExpiration": {"NoncurrentDays": 7}
    }
  ]
}
EOF
awslocal s3api put-bucket-lifecycle-configuration --bucket $LOGS_BUCKET --lifecycle-configuration file://lifecycle.json

echo "--- Verification ---"
awslocal s3 ls
awslocal s3api get-bucket-versioning --bucket $ASSETS_BUCKET

rm -f assets-bucket-policy.json website-bucket-policy.json lifecycle.json index.html menu.html error.html
echo "Lab 02 S3 complete."
