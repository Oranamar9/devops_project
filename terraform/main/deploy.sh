#!/bin/bash
set -e

echo " Starting deployment by targeting infrastructure first..."

echo " Phase 1: Creating Networking and Compute resources..."
terraform apply -target=module.networking -target=module.compute -target=module.vault -target=module.alb -target=module.eks -auto-approve

echo " Phase 2: Updating local kubeconfig..."
REGION="eu-north-1" 
CLUSTER_NAME=$(terraform output -raw cluster_name 2>/dev/null || echo "my-cluster")
aws eks update-kubeconfig --region $REGION --name eks-cluster

echo " Phase 3: Installing ArgoCD via Helm..."
terraform apply -target=module.management.helm_release.argocd -auto-approve

echo " Waiting for CRDs to register..."
sleep 20

echo " Phase 5: Finalizing all resources..."
terraform apply -auto-approve

echo " Environment is up and running!"
