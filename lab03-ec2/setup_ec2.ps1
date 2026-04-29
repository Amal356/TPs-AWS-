# Lab 03 : EC2 (aligned with Le Cafe scenario)
$ErrorActionPreference = "Continue"
$PSNativeCommandUseErrorActionPreference = $false

$KEY_NAME = "lecafe-keypair"

Write-Host "--- Ensure app role exists ---"
$trustPolicy = @'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Service": "ec2.amazonaws.com" },
      "Action": "sts:AssumeRole"
    }
  ]
}
'@
Set-Content -Path "trust-policy.json" -Value $trustPolicy -Encoding ascii
$trustPolicyFile = (Resolve-Path "trust-policy.json").Path
awslocal iam create-role --role-name lecafe-app-role --assume-role-policy-document "file://$trustPolicyFile" 2>$null

Write-Host "--- Key pair ---"
$keyContent = awslocal ec2 create-key-pair --key-name $KEY_NAME --query 'KeyMaterial' --output text 2>$null
if ($LASTEXITCODE -eq 0 -and $keyContent) {
    $keyContent | Out-File -FilePath "$KEY_NAME.pem" -Encoding utf8
}

Write-Host "--- Security group ---"
$SG_ID = $null
try {
    $SG_ID = awslocal ec2 create-security-group --group-name lecafe-app-sg --description "Le Cafe app SG" --query 'GroupId' --output text
} catch {
}
if (-not $SG_ID -or $SG_ID -eq "None") {
    $SG_ID = awslocal ec2 describe-security-groups --group-names lecafe-app-sg --query 'SecurityGroups[0].GroupId' --output text
}

awslocal ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 80 --cidr 0.0.0.0/0 2>$null
awslocal ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 22 --cidr 0.0.0.0/0 2>$null
awslocal ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 443 --cidr 0.0.0.0/0 2>$null

Write-Host "--- Instance profile ---"
awslocal iam create-instance-profile --instance-profile-name lecafe-app-profile 2>$null
awslocal iam add-role-to-instance-profile --instance-profile-name lecafe-app-profile --role-name lecafe-app-role 2>$null

Write-Host "--- User Data ---"
$userData = @"
#!/bin/bash
mkdir -p /opt/lecafe
cat > /opt/lecafe/config.env << 'ENVEOF'
APP_NAME=lecafe-ordering
S3_BUCKET=lecafe-assets
SQS_QUEUE=lecafe-orders
ENVEOF
"@
$userData | Out-File -FilePath user-data.sh -Encoding utf8

Write-Host "--- Launch instance ---"
$INSTANCE_ID = awslocal ec2 run-instances `
    --image-id ami-df5de72 `
    --count 1 `
    --instance-type t2.micro `
    --key-name $KEY_NAME `
    --security-group-ids $SG_ID `
    --iam-instance-profile Name=lecafe-app-profile `
    --user-data file://user-data.sh `
    --query 'Instances[0].InstanceId' `
    --output text

Write-Host "--- Verification ---"
awslocal ec2 describe-instances --instance-ids $INSTANCE_ID --query 'Reservations[0].Instances[0].State.Name'
awslocal ec2 describe-instances --instance-ids $INSTANCE_ID --query 'Reservations[0].Instances[0].IamInstanceProfile'

Write-Host "Lab 03 EC2 complete. Instance ID: $INSTANCE_ID"
Remove-Item trust-policy.json -ErrorAction SilentlyContinue
