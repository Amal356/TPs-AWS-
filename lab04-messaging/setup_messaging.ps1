# Lab 04 : Messaging (aligned with Le Cafe scenario)
$ErrorActionPreference = "Stop"
$PSNativeCommandUseErrorActionPreference = $false

function Save-JsonAscii {
    param(
        [string]$Path,
        [string]$Content
    )
    Set-Content -Path $Path -Value $Content -Encoding ascii
}

Write-Host "--- Main and DLQ queues ---"
$KITCHEN_QUEUE_URL = awslocal sqs create-queue --queue-name lecafe-kitchen-orders --query 'QueueUrl' --output text
$DLQ_URL = awslocal sqs create-queue --queue-name lecafe-kitchen-orders-dlq --query 'QueueUrl' --output text
$DLQ_ARN = awslocal sqs get-queue-attributes --queue-url $DLQ_URL --attribute-names QueueArn --query 'Attributes.QueueArn' --output text
$redriveJson = "{`"deadLetterTargetArn`":`"$DLQ_ARN`",`"maxReceiveCount`":`"3`"}"
$redriveAttrObj = @{ RedrivePolicy = $redriveJson } | ConvertTo-Json -Compress
Save-JsonAscii -Path "redrive-attributes.json" -Content $redriveAttrObj
$redriveFile = (Resolve-Path "redrive-attributes.json").Path
awslocal sqs set-queue-attributes --queue-url $KITCHEN_QUEUE_URL --attributes "file://$redriveFile"

Write-Host "--- FIFO queue ---"
awslocal sqs create-queue --queue-name lecafe-payments.fifo --attributes FifoQueue=true,ContentBasedDeduplication=true

Write-Host "--- SNS topic and fan-out ---"
$TOPIC_ARN = awslocal sns create-topic --name lecafe-orders-topic --query 'TopicArn' --output text
$INV_URL = awslocal sqs create-queue --queue-name lecafe-inventory-updates --query 'QueueUrl' --output text
$LOY_URL = awslocal sqs create-queue --queue-name lecafe-loyalty-points --query 'QueueUrl' --output text
$MGR_URL = awslocal sqs create-queue --queue-name lecafe-manager-alerts --query 'QueueUrl' --output text

$INV_ARN = awslocal sqs get-queue-attributes --queue-url $INV_URL --attribute-names QueueArn --query 'Attributes.QueueArn' --output text
$LOY_ARN = awslocal sqs get-queue-attributes --queue-url $LOY_URL --attribute-names QueueArn --query 'Attributes.QueueArn' --output text
$MGR_ARN = awslocal sqs get-queue-attributes --queue-url $MGR_URL --attribute-names QueueArn --query 'Attributes.QueueArn' --output text

foreach ($tuple in @(@($INV_URL, $INV_ARN), @($LOY_URL, $LOY_ARN), @($MGR_URL, $MGR_ARN))) {
    $qUrl = $tuple[0]
    $qArn = $tuple[1]
    $policyObject = @{
        Version = "2012-10-17"
        Statement = @(
            @{
                Sid = "Allow-SNS-SendMessage"
                Effect = "Allow"
                Principal = @{ Service = "sns.amazonaws.com" }
                Action = "sqs:SendMessage"
                Resource = $qArn
                Condition = @{ ArnEquals = @{ "aws:SourceArn" = $TOPIC_ARN } }
            }
        )
    }
    $policyJson = $policyObject | ConvertTo-Json -Depth 10 -Compress
    $queueAttrPayload = (@{ Policy = $policyJson } | ConvertTo-Json -Compress)
    $attrFile = "queue-attr-$($qArn.Split(':')[-1]).json"
    Save-JsonAscii -Path $attrFile -Content $queueAttrPayload
    $attrFilePath = (Resolve-Path $attrFile).Path
    awslocal sqs set-queue-attributes --queue-url $qUrl --attributes "file://$attrFilePath"
}

awslocal sns subscribe --topic-arn $TOPIC_ARN --protocol sqs --notification-endpoint $INV_ARN
awslocal sns subscribe --topic-arn $TOPIC_ARN --protocol sqs --notification-endpoint $LOY_ARN
awslocal sns subscribe --topic-arn $TOPIC_ARN --protocol sqs --notification-endpoint $MGR_ARN
$MGR_SUB_ARN = awslocal sns list-subscriptions-by-topic --topic-arn $TOPIC_ARN --query "Subscriptions[?Endpoint=='$MGR_ARN'].SubscriptionArn | [0]" --output text
$filterPolicy = '{\"Priority\":[\"high\"]}'
awslocal sns set-subscription-attributes --subscription-arn $MGR_SUB_ARN --attribute-name FilterPolicy --attribute-value $filterPolicy

Write-Host "--- Publish and verify ---"
$msg1 = '{"orderId":"A001","item":"latte"}'
$msg2 = '{"orderId":"A002","item":"espresso"}'
$attrsNormal = '{"Priority":{"DataType":"String","StringValue":"normal"}}'
$attrsHigh = '{"Priority":{"DataType":"String","StringValue":"high"}}'
Save-JsonAscii -Path "msg-attrs-normal.json" -Content $attrsNormal
Save-JsonAscii -Path "msg-attrs-high.json" -Content $attrsHigh
$attrsNormalFile = (Resolve-Path "msg-attrs-normal.json").Path
$attrsHighFile = (Resolve-Path "msg-attrs-high.json").Path
awslocal sns publish --topic-arn $TOPIC_ARN --message $msg1 --message-attributes "file://$attrsNormalFile"
awslocal sns publish --topic-arn $TOPIC_ARN --message $msg2 --message-attributes "file://$attrsHighFile"
awslocal sqs receive-message --queue-url $INV_URL
awslocal sqs receive-message --queue-url $LOY_URL
awslocal sqs receive-message --queue-url $MGR_URL

Remove-Item redrive-attributes.json, queue-attr-*.json, msg-attrs-normal.json, msg-attrs-high.json -ErrorAction SilentlyContinue
Write-Host "Lab 04 Messaging complete."
