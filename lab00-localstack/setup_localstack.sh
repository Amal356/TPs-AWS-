#!/bin/bash

# Lab 00 : LocalStack intro
set -e

echo "--- Start LocalStack ---"
localstack start -d
localstack status services

echo "--- Health check ---"
curl -s http://localhost:4566/_localstack/health

echo "--- Basic AWS API checks ---"
awslocal sts get-caller-identity
awslocal s3 mb s3://lecafe-menus 2>/dev/null || true
echo "Espresso:2.50" > menu.txt
awslocal s3 cp menu.txt s3://lecafe-menus/menu-paris.txt
awslocal iam create-user --user-name lecafe-app 2>/dev/null || true
awslocal sqs create-queue --queue-name lecafe-orders 2>/dev/null || true

echo "Lab 00 complete."
