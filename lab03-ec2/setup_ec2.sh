#!/bin/bash

# Lab 03 : EC2 (aligned with Le Cafe scenario)
set -e

KEY_NAME="lecafe-keypair"

echo "--- Key pair ---"
awslocal ec2 create-key-pair --key-name $KEY_NAME --query 'KeyMaterial' --output text > $KEY_NAME.pem 2>/dev/null || true
chmod 400 $KEY_NAME.pem

echo "--- Security group ---"
SG_ID=$(awslocal ec2 create-security-group --group-name lecafe-app-sg --description "Le Cafe app SG" --query 'GroupId' --output text 2>/dev/null || awslocal ec2 describe-security-groups --group-names lecafe-app-sg --query 'SecurityGroups[0].GroupId' --output text)

awslocal ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 80 --cidr 0.0.0.0/0
awslocal ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 22 --cidr 0.0.0.0/0
awslocal ec2 authorize-security-group-ingress --group-id $SG_ID --protocol tcp --port 443 --cidr 0.0.0.0/0

echo "--- IAM role + instance profile ---"
awslocal iam create-instance-profile --instance-profile-name lecafe-app-profile 2>/dev/null || true
awslocal iam add-role-to-instance-profile --instance-profile-name lecafe-app-profile --role-name lecafe-app-role 2>/dev/null || true

echo "--- User data ---"
cat <<EOF > user-data.sh
#!/bin/bash
mkdir -p /opt/lecafe
cat > /opt/lecafe/config.env << 'ENVEOF'
APP_NAME=lecafe-ordering
S3_BUCKET=lecafe-assets
SQS_QUEUE=lecafe-orders
ENVEOF
EOF

echo "--- Launch instance ---"
INSTANCE_ID=$(awslocal ec2 run-instances \
    --image-id ami-df5de72 \
    --count 1 \
    --instance-type t2.micro \
    --key-name $KEY_NAME \
    --security-group-ids $SG_ID \
    --iam-instance-profile Name=lecafe-app-profile \
    --user-data file://user-data.sh \
    --query 'Instances[0].InstanceId' \
    --output text)

echo "--- Verification ---"
awslocal ec2 describe-instances --instance-ids $INSTANCE_ID --query 'Reservations[0].Instances[0].State.Name'
awslocal ec2 describe-instances --instance-ids $INSTANCE_ID --query 'Reservations[0].Instances[0].IamInstanceProfile'

echo "Lab 03 EC2 complete. Instance ID: $INSTANCE_ID"
