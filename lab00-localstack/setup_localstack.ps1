# Lab 00 : LocalStack intro
$ErrorActionPreference = "Continue"
$PSNativeCommandUseErrorActionPreference = $false
$env:PYTHONUTF8 = "1"
$env:LOCALSTACK_ACKNOWLEDGE_ACCOUNT_REQUIREMENT = "1"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host "--- LocalStack availability check ---"
# New LocalStack CLI versions may require account auth on start.
# For lab execution, we validate an already-running LocalStack endpoint.
awslocal sts get-caller-identity | Out-Null

Write-Host "--- Basic AWS API checks ---"
awslocal sts get-caller-identity
awslocal s3 mb s3://lecafe-menus 2>$null
"Espresso:2.50" | Out-File -FilePath menu.txt -Encoding utf8
awslocal s3 cp menu.txt s3://lecafe-menus/menu-paris.txt
awslocal iam create-user --user-name lecafe-app 2>$null
awslocal sqs create-queue --queue-name lecafe-orders 2>$null

Write-Host "Lab 00 complete."
