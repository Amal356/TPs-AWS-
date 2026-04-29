#!/bin/bash

# Lab 04 : Messaging (aligned with Le Cafe scenario)
set -e

echo "--- Main and DLQ queues ---"
KITCHEN_QUEUE_URL=$(awslocal sqs create-queue --queue-name lecafe-kitchen-orders --query 'QueueUrl' --output text)
KITCHEN_QUEUE_ARN=$(awslocal sqs get-queue-attributes --queue-url "$KITCHEN_QUEUE_URL" --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)
DLQ_URL=$(awslocal sqs create-queue --queue-name lecafe-kitchen-orders-dlq --query 'QueueUrl' --output text)
DLQ_ARN=$(awslocal sqs get-queue-attributes --queue-url "$DLQ_URL" --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)
awslocal sqs set-queue-attributes --queue-url "$KITCHEN_QUEUE_URL" --attributes "{\"RedrivePolicy\":\"{\\\"deadLetterTargetArn\\\":\\\"$DLQ_ARN\\\",\\\"maxReceiveCount\\\":\\\"3\\\"}\"}"

echo "--- FIFO queue ---"
awslocal sqs create-queue --queue-name lecafe-payments.fifo --attributes FifoQueue=true,ContentBasedDeduplication=true >/dev/null

echo "--- SNS topic and fan-out queues ---"
TOPIC_ARN=$(awslocal sns create-topic --name lecafe-orders-topic --query 'TopicArn' --output text)
INV_URL=$(awslocal sqs create-queue --queue-name lecafe-inventory-updates --query 'QueueUrl' --output text)
LOY_URL=$(awslocal sqs create-queue --queue-name lecafe-loyalty-points --query 'QueueUrl' --output text)
MGR_URL=$(awslocal sqs create-queue --queue-name lecafe-manager-alerts --query 'QueueUrl' --output text)
INV_ARN=$(awslocal sqs get-queue-attributes --queue-url "$INV_URL" --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)
LOY_ARN=$(awslocal sqs get-queue-attributes --queue-url "$LOY_URL" --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)
MGR_ARN=$(awslocal sqs get-queue-attributes --queue-url "$MGR_URL" --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)

for QUEUE_URL in "$INV_URL" "$LOY_URL" "$MGR_URL"; do
  QUEUE_ARN=$(awslocal sqs get-queue-attributes --queue-url "$QUEUE_URL" --attribute-names QueueArn --query 'Attributes.QueueArn' --output text)
  cat <<EOF > queue-policy.json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Sid": "Allow-SNS-SendMessage",
      "Effect": "Allow",
      "Principal": {"Service": "sns.amazonaws.com"},
      "Action": "sqs:SendMessage",
      "Resource": "$QUEUE_ARN",
      "Condition": {"ArnEquals": {"aws:SourceArn": "$TOPIC_ARN"}}
    }
  ]
}
EOF
  POLICY_JSON=$(tr -d '\n' < queue-policy.json)
  awslocal sqs set-queue-attributes --queue-url "$QUEUE_URL" --attributes "Policy=$POLICY_JSON"
done

INV_SUB_ARN=$(awslocal sns subscribe --topic-arn "$TOPIC_ARN" --protocol sqs --notification-endpoint "$INV_ARN" --query 'SubscriptionArn' --output text)
LOY_SUB_ARN=$(awslocal sns subscribe --topic-arn "$TOPIC_ARN" --protocol sqs --notification-endpoint "$LOY_ARN" --query 'SubscriptionArn' --output text)
MGR_SUB_ARN=$(awslocal sns subscribe --topic-arn "$TOPIC_ARN" --protocol sqs --notification-endpoint "$MGR_ARN" --query 'SubscriptionArn' --output text)

awslocal sns set-subscription-attributes --subscription-arn "$MGR_SUB_ARN" --attribute-name FilterPolicy --attribute-value '{"Priority":["high"]}'

echo "--- Publish test messages ---"
awslocal sns publish --topic-arn "$TOPIC_ARN" --message '{"orderId":"A001","item":"latte"}' --message-attributes '{"Priority":{"DataType":"String","StringValue":"normal"}}'
awslocal sns publish --topic-arn "$TOPIC_ARN" --message '{"orderId":"A002","item":"espresso"}' --message-attributes '{"Priority":{"DataType":"String","StringValue":"high"}}'

echo "--- Verify receive ---"
awslocal sqs receive-message --queue-url "$INV_URL"
awslocal sqs receive-message --queue-url "$LOY_URL"
awslocal sqs receive-message --queue-url "$MGR_URL"

rm -f queue-policy.json
echo "Lab 04 Messaging complete."
