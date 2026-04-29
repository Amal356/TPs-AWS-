# Lab 02 : S3 (aligned with Le Cafe scenario)
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false

function Save-JsonAscii {
    param(
        [string]$Path,
        [string]$Content
    )
    Set-Content -Path $Path -Value $Content -Encoding ascii
}

$ASSETS_BUCKET = "lecafe-assets"
$WEBSITE_BUCKET = "lecafe-website"
$LOGS_BUCKET = "lecafe-logs"

Write-Host "--- Create buckets ---"
awslocal s3 mb s3://$ASSETS_BUCKET 2>$null
awslocal s3 mb s3://$WEBSITE_BUCKET 2>$null
awslocal s3 mb s3://$LOGS_BUCKET 2>$null

Write-Host "--- Enable versioning on assets bucket ---"
awslocal s3api put-bucket-versioning --bucket $ASSETS_BUCKET --versioning-configuration Status=Enabled

$assetsPolicy = @'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "AllowLeCafeAppRole",
      "Effect": "Allow",
      "Principal": {"AWS": "arn:aws:iam::000000000000:role/lecafe-app-role"},
      "Action": "s3:*",
      "Resource": ["arn:aws:s3:::lecafe-assets", "arn:aws:s3:::lecafe-assets/*"]
    }
  ]
}
'@
Save-JsonAscii -Path "assets-bucket-policy.json" -Content $assetsPolicy
$assetsPolicyFile = (Resolve-Path "assets-bucket-policy.json").Path
awslocal s3api put-bucket-policy --bucket $ASSETS_BUCKET --policy "file://$assetsPolicyFile" 2>$null

Write-Host "--- Setup static website bucket ---"
"<html><body><h1>Le Cafe</h1><a href='/menu.html'>Menu</a></body></html>" | Out-File -FilePath index.html -Encoding utf8
"<html><body><h1>Menu</h1><p>Espresso - 2.50</p></body></html>" | Out-File -FilePath menu.html -Encoding utf8
"<html><body><h1>404</h1></body></html>" | Out-File -FilePath error.html -Encoding utf8
awslocal s3 cp index.html s3://$WEBSITE_BUCKET/index.html
awslocal s3 cp menu.html s3://$WEBSITE_BUCKET/menu.html
awslocal s3 cp error.html s3://$WEBSITE_BUCKET/error.html

$websitePolicy = @'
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
'@
Save-JsonAscii -Path "website-bucket-policy.json" -Content $websitePolicy
$websitePolicyFile = (Resolve-Path "website-bucket-policy.json").Path
awslocal s3api put-bucket-policy --bucket $WEBSITE_BUCKET --policy "file://$websitePolicyFile"
$websiteConfig = @'
{
  "IndexDocument": {"Suffix": "index.html"},
  "ErrorDocument": {"Key": "error.html"}
}
'@
Save-JsonAscii -Path "website-config.json" -Content $websiteConfig
$websiteConfigFile = (Resolve-Path "website-config.json").Path
awslocal s3api put-bucket-website --bucket $WEBSITE_BUCKET --website-configuration "file://$websiteConfigFile"

Write-Host "--- Lifecycle on logs bucket ---"
$lifecycle = @'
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
'@
Save-JsonAscii -Path "lifecycle.json" -Content $lifecycle
$lifecycleFile = (Resolve-Path "lifecycle.json").Path
awslocal s3api put-bucket-lifecycle-configuration --bucket $LOGS_BUCKET --lifecycle-configuration "file://$lifecycleFile"

awslocal s3 ls
awslocal s3api get-bucket-versioning --bucket $ASSETS_BUCKET
Remove-Item assets-bucket-policy.json, website-bucket-policy.json, website-config.json, lifecycle.json, index.html, menu.html, error.html -ErrorAction SilentlyContinue
Write-Host "Lab 02 S3 complete."
