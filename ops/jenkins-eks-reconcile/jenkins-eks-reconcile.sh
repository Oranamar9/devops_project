#!/usr/bin/env bash
# Reconciles the Jenkins "main" Kubernetes cloud with the current EKS cluster.
# The EKS API endpoint + jenkins-admin token are published to SSM by Terraform
# (modules/management). When the cluster is recreated the endpoint changes and
# the running Jenkins controller keeps pointing at the dead endpoint. This
# script detects that drift and, only when it happens, refreshes the endpoint +
# token and restarts the controller so it reconnects. Steady state is a no-op.
set -euo pipefail

REGION=eu-north-1
VOL=jenkins-controller_jenkins_home
VOLPATH=/var/lib/docker/volumes/${VOL}/_data
CONTAINER=jenkins-controller
AWSCLI_IMAGE=amazon/aws-cli
LOCK=/run/jenkins-eks-reconcile.lock

log() { echo "[$(date -Is)] $*"; }

exec 9>"$LOCK" || exit 0
flock -n 9 || { log "another reconcile is running; skipping"; exit 0; }

# Desired endpoint from SSM (uses the instance role via IMDS inside the container).
DESIRED=$(docker run --rm -e AWS_DEFAULT_REGION="$REGION" --entrypoint sh "$AWSCLI_IMAGE" \
  -c "aws ssm get-parameter --name /jenkins/eks/endpoint --with-decryption --query Parameter.Value --output text" \
  2>/dev/null | tr -d '\r\n' || true)

if [ -z "$DESIRED" ]; then
  log "ERROR: could not read /jenkins/eks/endpoint from SSM; leaving Jenkins untouched"
  exit 0
fi

CURRENT=$(grep -o '<serverUrl>[^<]*</serverUrl>' "$VOLPATH/config.xml" 2>/dev/null \
  | sed -E 's#</?serverUrl>##g' | head -1 || true)

if [ "$DESIRED" = "$CURRENT" ]; then
  log "in sync: $CURRENT"
  exit 0
fi

log "drift detected: config='$CURRENT' desired='$DESIRED' -> reconfiguring"

# Pull endpoint + token into the volume (kept out of process args / logs).
docker run --rm -e AWS_DEFAULT_REGION="$REGION" -v "${VOL}:/jh" --entrypoint sh "$AWSCLI_IMAGE" -c \
  'aws ssm get-parameter --name /jenkins/eks/endpoint --with-decryption --query Parameter.Value --output text > /jh/.eks-endpoint && aws ssm get-parameter --name /jenkins/eks/token --with-decryption --query Parameter.Value --output text > /jh/.eks-token'

mkdir -p "$VOLPATH/init.groovy.d"
base64 -d > "$VOLPATH/init.groovy.d/10-fix-eks-cloud.groovy" <<'GROOVY_B64'
aW1wb3J0IGplbmtpbnMubW9kZWwuSmVua2lucwppbXBvcnQgb3JnLmNzYW5jaGV6LmplbmtpbnMucGx1Z2lucy5rdWJlcm5ldGVzLkt1YmVybmV0ZXNDbG91ZAppbXBvcnQgY29tLmNsb3VkYmVlcy5wbHVnaW5zLmNyZWRlbnRpYWxzLlN5c3RlbUNyZWRlbnRpYWxzUHJvdmlkZXIKaW1wb3J0IGNvbS5jbG91ZGJlZXMucGx1Z2lucy5jcmVkZW50aWFscy5DcmVkZW50aWFsc1Njb3BlCmltcG9ydCBjb20uY2xvdWRiZWVzLnBsdWdpbnMuY3JlZGVudGlhbHMuZG9tYWlucy5Eb21haW4KaW1wb3J0IG9yZy5qZW5raW5zY2kucGx1Z2lucy5wbGFpbmNyZWRlbnRpYWxzLmltcGwuU3RyaW5nQ3JlZGVudGlhbHNJbXBsCmltcG9ydCBodWRzb24udXRpbC5TZWNyZXQKCmRlZiBqID0gSmVua2lucy5nZXQoKQpkZWYgZXBGaWxlID0gbmV3IEZpbGUoJy92YXIvamVua2luc19ob21lLy5la3MtZW5kcG9pbnQnKQpkZWYgdGtGaWxlID0gbmV3IEZpbGUoJy92YXIvamVua2luc19ob21lLy5la3MtdG9rZW4nKQpkZWYgc2VsZiA9IG5ldyBGaWxlKCcvdmFyL2plbmtpbnNfaG9tZS9pbml0Lmdyb292eS5kLzEwLWZpeC1la3MtY2xvdWQuZ3Jvb3Z5JykKdHJ5IHsKICBpZiAoIWVwRmlsZS5leGlzdHMoKSB8fCAhdGtGaWxlLmV4aXN0cygpKSB7IHByaW50bG4gJ0ZJWC1FS1M6IHRlbXAgZmlsZXMgbWlzc2luZzsgc2tpcHBpbmcnOyByZXR1cm4gfQogIGRlZiBlbmRwb2ludCA9IGVwRmlsZS50ZXh0LnRyaW0oKQogIGRlZiB0b2tlbiA9IHRrRmlsZS50ZXh0LnRyaW0oKQoKICBkZWYgY2xvdWQgPSBqLmNsb3Vkcy5nZXRCeU5hbWUoJ21haW4nKQogIGlmIChjbG91ZCBpbnN0YW5jZW9mIEt1YmVybmV0ZXNDbG91ZCkgewogICAgY2xvdWQuc2V0U2VydmVyVXJsKGVuZHBvaW50KQogICAgcHJpbnRsbiAnRklYLUVLUzogc2VydmVyVXJsIC0+ICcgKyBlbmRwb2ludAogIH0gZWxzZSB7CiAgICBwcmludGxuICdGSVgtRUtTOiBjbG91ZCBtYWluIG5vdCBmb3VuZCBvciB3cm9uZyB0eXBlJwogIH0KCiAgZGVmIGNyZWRJZCA9ICc0NTIyZjJlMy0wYzc1LTQxYzItODU2YS1lM2I0MDYyYjk4MzgnCiAgZGVmIHN0b3JlID0gU3lzdGVtQ3JlZGVudGlhbHNQcm92aWRlci5nZXRJbnN0YW5jZSgpLmdldFN0b3JlKCkKICBkZWYgZXhpc3RpbmcgPSBzdG9yZS5nZXRDcmVkZW50aWFscyhEb21haW4uZ2xvYmFsKCkpLmZpbmQgeyBpdC5pZCA9PSBjcmVkSWQgfQogIGRlZiBzY29wZSA9IGV4aXN0aW5nICE9IG51bGwgPyBleGlzdGluZy5zY29wZSA6IENyZWRlbnRpYWxzU2NvcGUuR0xPQkFMCiAgZGVmIGRlc2MgPSAnRUtTIGplbmtpbnMtYWRtaW4gYmVhcmVyIHRva2VuJwogIGRlZiBuZXdDcmVkID0gbmV3IFN0cmluZ0NyZWRlbnRpYWxzSW1wbChzY29wZSwgY3JlZElkLCBkZXNjLCBTZWNyZXQuZnJvbVN0cmluZyh0b2tlbikpCiAgaWYgKGV4aXN0aW5nICE9IG51bGwpIHsKICAgIHN0b3JlLnVwZGF0ZUNyZWRlbnRpYWxzKERvbWFpbi5nbG9iYWwoKSwgZXhpc3RpbmcsIG5ld0NyZWQpCiAgICBwcmludGxuICdGSVgtRUtTOiB1cGRhdGVkIGNyZWRlbnRpYWwgJyArIGNyZWRJZAogIH0gZWxzZSB7CiAgICBzdG9yZS5hZGRDcmVkZW50aWFscyhEb21haW4uZ2xvYmFsKCksIG5ld0NyZWQpCiAgICBwcmludGxuICdGSVgtRUtTOiBhZGRlZCBjcmVkZW50aWFsICcgKyBjcmVkSWQKICB9CgogIGouc2F2ZSgpCiAgcHJpbnRsbiAnRklYLUVLUzogYXBwbGllZCBzdWNjZXNzZnVsbHkuJwp9IGZpbmFsbHkgewogIHRyeSB7IGVwRmlsZS5kZWxldGUoKSB9IGNhdGNoIChlKSB7fQogIHRyeSB7IHRrRmlsZS5kZWxldGUoKSB9IGNhdGNoIChlKSB7fQogIHRyeSB7IHNlbGYuZGVsZXRlKCkgfSBjYXRjaCAoZSkge30KfQo=
GROOVY_B64

chown -R 1000:1000 "$VOLPATH/init.groovy.d" "$VOLPATH/.eks-endpoint" "$VOLPATH/.eks-token"
chmod 600 "$VOLPATH/.eks-endpoint" "$VOLPATH/.eks-token"

docker restart "$CONTAINER" >/dev/null
log "reconfigured Jenkins cloud 'main' to $DESIRED and restarted $CONTAINER"
