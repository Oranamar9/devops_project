# Professional CI/CD Project

[This project](https://oraniumweathers.com/gitlab) implements a professional GitOps CI/CD platform for a Flask-based Weather Application, designed to automate the full journey from a developer's push all the way to a production Kubernetes environment.

By using Jenkins as the CI/CD controller, Terraform for infrastructure, and AWS EKS for scalable container orchestration, every code change is automatically scanned, built, tested, signed, and deployed. Delivery is handled by ArgoCD following GitOps principles, giving a robust, self-healing, high-availability architecture that follows industry best practices.

## Table Of Contents

- [Demonstration](#demonstration)
- [Features](#features)
- [Tech Stack](#tech-stack)
- [CI/CD Flow](#cicd-flow)
- [Architecture and Infrastructure](#architecture-and-infrastructure)
- [Networking](#networking)
- [Testing and Security](#testing-and-security)
- [Future Tasks](#future-tasks)
- [Links](#links)
- [Diagram](#diagram)
- [Author](#author)


## Demonstration

| No. | Preview (GIF) | Description |
| :---: | :--- | :--- |
| **1** | ![Demo 1](./media/git_push.gif) | Pushing changes to my private GitLab |
| **2** | ![Demo 2](./media/jenkins.gif) | Live view of a successful CI/CD progress |
| **3** | ![Demo 3](./media/web.gif) | After successful build and tests, changes are deployed to the Production environment |
| **4** | ![Demo 4](./media/slack.gif) | Real-time pipeline status to the Slack platform |


## Features

Main project Features:

1. Infrastructure as Code (Terraform)
2. Kubernetes (EKS) deployment via Helm
3. GitOps continuous delivery with ArgoCD
4. Dynamic per-branch environments with automated teardown
5. Self-Hosted Source Control
6. Custom AWS VPC
7. HTTPS Communication
8. Supply-chain security (Trivy scan + Cosign signing & verification)
9. Monitoring with Prometheus & Grafana
10. Slack integration
11. Docker Hub versioning


## Tech Stack


<h3 align="left">Languages and Tools:</h3>

<p align="left"> <a href="https://aws.amazon.com" target="_blank" rel="noreferrer"> <img src="https://raw.githubusercontent.com/devicons/devicon/master/icons/amazonwebservices/amazonwebservices-original-wordmark.svg" alt="aws" width="40" height="40"/> </a> <a href="https://www.terraform.io/" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/terraformio/terraformio-icon.svg" alt="terraform" width="40" height="40"/> </a> <a href="https://kubernetes.io" target="_blank" rel="noreferrer"> <img src="https://raw.githubusercontent.com/devicons/devicon/master/icons/kubernetes/kubernetes-plain.svg" alt="kubernetes" width="40" height="40"/> </a> <a href="https://helm.sh" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/helmsh/helmsh-icon.svg" alt="helm" width="40" height="40"/> </a> <a href="https://argoproj.github.io/cd/" target="_blank" rel="noreferrer"> <img src="https://argo-cd.readthedocs.io/en/stable/assets/logo.png" alt="argocd" width="40" height="40"/> </a> <a href="https://www.docker.com/" target="_blank" rel="noreferrer"> <img src="https://raw.githubusercontent.com/devicons/devicon/master/icons/docker/docker-original-wordmark.svg" alt="docker" width="40" height="40"/> </a> <a href="https://git-scm.com/" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/git-scm/git-scm-icon.svg" alt="git" width="40" height="40"/> </a> <a href="https://www.jenkins.io" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/jenkins/jenkins-icon.svg" alt="jenkins" width="40" height="40"/> </a> <a href="https://prometheus.io" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/prometheus/prometheus-icon.svg" alt="prometheus" width="40" height="40"/> </a> <a href="https://grafana.com" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/grafana/grafana-icon.svg" alt="grafana" width="40" height="40"/> </a> <a href="https://www.gnu.org/software/bash/" target="_blank" rel="noreferrer"> <img src="https://www.vectorlogo.zone/logos/gnu_bash/gnu_bash-icon.svg" alt="bash" width="40" height="40"/> </a> <a href="https://www.linux.org/" target="_blank" rel="noreferrer"> <img src="https://raw.githubusercontent.com/devicons/devicon/master/icons/linux/linux-original.svg" alt="linux" width="40" height="40"/> </a> <a href="https://www.python.org" target="_blank" rel="noreferrer"> <img src="https://raw.githubusercontent.com/devicons/devicon/master/icons/python/python-original.svg" alt="python" width="40" height="40"/> </a> </p>

## CI/CD Flow

1. Source code pushed by the developer (main branch = prod, any other branch = dev-<branch>).
2. Terraform provisions the environment's infrastructure.
3. Dependency scan using Trivy (any CRITICAL vulnerability raises an error).
4. Static code analysis using Pylint.
5. Docker image build.
6. Smoke test on the exact image that will be deployed.
7. Pushing image to Docker Hub using tokens and Build ID, then signing it with Cosign.
8. GitOps update: the new image tag is committed to the charts repo, and ArgoCD syncs it to the cluster.
9. Slack notification sent to the developer (Success/Failure).

## Architecture and Infrastructure

* Compute (EC2):
    * GitLab CE (EC2, containerized)
    * Jenkins controller (EC2, containerized)

* Orchestration (EKS):
    * Weather App (deployed via Helm)
    * Jenkins agents (dynamic Kubernetes pods, spun up per build)
    * ArgoCD (GitOps delivery)
    * Prometheus & Grafana (monitoring)

* Running the application on EKS keeps the environment exactly the same from dev to production. This makes the system easy to move, update, and fix without worrying about the individual server's settings.

## Networking
* 2 public subnets (requirement for AWS ALB implementation):
    * A single HTTPS listener (port 443) routes traffic to its targets by path:
        * [Weather App production](https://oraniumweathers.com/) : `/`
        * [Jenkins controller (UI)](https://oraniumweathers.com/jenkins) : `/jenkins`
        * [GitLab private repo](https://oraniumweathers.com/gitlab) : `/gitlab`
        * [ArgoCD (UI)](https://oraniumweathers.com/argocd) : `/argocd`
        * [Grafana (UI)](https://oraniumweathers.com/grafana) : `/grafana`

* private subnets:
    * GitLab CE (EC2, containerized)
    * Jenkins controller (EC2, containerized)
    * EKS worker nodes (Weather App, Jenkins agents, ArgoCD, monitoring)

    * *Traffic between instances works by private IP address
        * e.g., a Jenkins agent pod connecting to the EKS API using a private IP address


## Testing and Security
* The pipeline enforces several quality and security gates:

1. Dependency scan - using Trivy, any CRITICAL vulnerability will raise an error.
2. Static tests - using Pylint, any value under 5.0 will raise an error.
3. Dynamic tests - a smoke test checks if the app is reachable.
    * the tests are executed on the same image that will be deployed to production.
4. Image signing - the image is signed with Cosign, and an ArgoCD PreSync hook verifies the signature before every deployment.


## Future Tasks

- [ ] Ingress Controller
- [ ] Implement Blue/Green deployment

## Links

* [Weather App](https://oraniumweathers.com/)
* [Jenkins Controller UI](https://oraniumweathers.com/jenkins)
* [GitLab Project Repository](https://oraniumweathers.com/gitlab/Amar/my_project)
* [ArgoCD UI](https://oraniumweathers.com/argocd)
* [Grafana](https://oraniumweathers.com/grafana)
* [Docker Hub (private)](https://hub.docker.com/repository/docker/oraniuml3/do28_oran_amar/general)
* [Slack channel Invite](https://join.slack.com/t/weatherappteamhq/shared_invite/zt-3q7insaqr-5UNJDb5Flyl3_ynQtynuKA)

## Diagram
Project Diagram:

![diagram](./media/Diagram1.1.png)

## Author
Oran Amar,

DEVOPS Student at Infinity Labs R&D.