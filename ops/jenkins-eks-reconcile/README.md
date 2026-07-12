# Jenkins ⇄ EKS cloud reconciler

Keeps the Jenkins **"main" Kubernetes cloud** pointed at the current EKS cluster.

## Problem this solves

The Jenkins controller runs as a Docker container on the `jenkins_controller` EC2
instance (`/home/ubuntu/jenkins-controller/docker-compose.yml`, `JENKINS_HOME` =
Docker named volume `jenkins-controller_jenkins_home`). The `main` Kubernetes
cloud was configured **manually via the UI**, so its EKS API `serverUrl` and the
`jenkins-admin` bearer-token credential are persisted in `config.xml` and never
change on their own.

When the EKS cluster is **destroyed and recreated** (e.g. `terraform destroy` +
`apply`), it gets a **new API endpoint hostname** and a **new service-account
token**. AWS removes the DNS record for the old endpoint, so the old hostname
stops resolving. Jenkins keeps using the stale endpoint and every agent pod
launch fails with:

```
java.net.UnknownHostException: <old-hash>.eu-north-1.eks.amazonaws.com: Name or service not known
```

Builds then hang forever on `Still waiting to schedule task`.

Terraform already publishes the current values to SSM (see
`modules/management/ssm.tf`):

- `/jenkins/eks/endpoint`
- `/jenkins/eks/ca`   (unused here — the cloud runs with `skipTlsVerify=true`)
- `/jenkins/eks/token`

> Note: the controller boots entirely from the pre-baked `jenkins_controller_ami*`
> (Docker + the compose stack + the Jenkins home volume are already inside it);
> there is no `user_data` bootstrap. This reconciler — which is itself baked into
> the AMI as an enabled systemd timer — is what keeps the cloud in sync.

## How it works

`jenkins-eks-reconcile.timer` runs `jenkins-eks-reconcile.sh` every 5 minutes:

1. Reads the desired endpoint from SSM (using the EC2 instance role via a
   throwaway `amazon/aws-cli` container — no `aws` CLI needed on the host).
2. Compares it to the `<serverUrl>` currently persisted in Jenkins `config.xml`.
3. **If they match, it does nothing** (steady-state no-op).
4. On drift, it writes the current endpoint + token into the Jenkins volume,
   drops `10-fix-eks-cloud.groovy` into `init.groovy.d/`, and restarts the
   container. On boot the Groovy script updates the cloud `serverUrl` and the
   `eks-token` credential (id `4522f2e3-0c75-41c2-856a-e3b4062b9838`), then
   deletes the temp files and itself.

Secrets are only ever written to files inside the volume (mode `600`), never
passed as process arguments or command output.

## Install / update (run on the jenkins_controller host)

```bash
sudo install -m 755 jenkins-eks-reconcile.sh /usr/local/bin/jenkins-eks-reconcile.sh
sudo install -m 644 jenkins-eks-reconcile.service /etc/systemd/system/
sudo install -m 644 jenkins-eks-reconcile.timer   /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now jenkins-eks-reconcile.timer
```

If you edit `10-fix-eks-cloud.groovy`, re-embed it into the shell script's
`GROOVY_B64` heredoc:

```bash
base64 -w0 10-fix-eks-cloud.groovy   # paste output between the GROOVY_B64 markers
```

## Operate

```bash
# force a check now
sudo systemctl start jenkins-eks-reconcile.service
# see results
journalctl -u jenkins-eks-reconcile.service -n 20 --no-pager
# next scheduled run
systemctl list-timers jenkins-eks-reconcile.timer
```

## Manual one-off fix (if the timer is not installed)

The reconciler simply automates what you can do by hand: fetch the current
endpoint+token from SSM into the volume, drop `10-fix-eks-cloud.groovy` into
`init.groovy.d/`, and `docker restart jenkins-controller`.
