#!/bin/bash
set -euo pipefail

REGION="eu-north-1"
CLUSTER_NAME="eks-cluster"

echo " Phase 1: Refreshing local kubeconfig..."
aws eks update-kubeconfig --region "$REGION" --name "$CLUSTER_NAME" || \
  echo "  WARN: could not update kubeconfig (cluster may already be gone); continuing."

echo " Phase 2: Cleaning up ArgoCD Applications so finalizers don't stall the teardown..."
# ArgoCD-generated Applications carry a resources-finalizer that can block the
# helm uninstall / namespace deletion. Strip finalizers, then delete the sets.
if kubectl get ns argocd >/dev/null 2>&1; then
  kubectl patch applications -n argocd --all --type merge \
    -p '{"metadata":{"finalizers":[]}}' 2>/dev/null || true
  kubectl delete applicationset --all -n argocd --ignore-not-found=true 2>/dev/null || true
  kubectl delete applications   --all -n argocd --ignore-not-found=true 2>/dev/null || true
else
  echo "  argocd namespace not found; skipping app cleanup."
fi

echo " Phase 3: Destroying management (Helm/Kubernetes) resources while the cluster is still alive..."
terraform destroy -target=module.management -auto-approve

echo " Phase 4: Destroying the remaining infrastructure..."
terraform destroy -auto-approve

echo " Environment destroyed."
