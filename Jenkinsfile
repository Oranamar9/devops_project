pipeline {
    agent none 

    parameters {
        booleanParam(name: 'DESTROY_ENVIRONMENT', defaultValue: false, description: 'Check this to TEARDOWN the branch infrastructure. Leave unchecked for regular build/deploy.')
    }

    environment {
        IMAGE_NAME = 'weather-app'
        DOCKER_REPO = 'oraniuml3/do28_oran_amar'
        STATE_BUCKET = "oranium-terraform-state"
        REGION       = "eu-north-1"
        AWS_DEFAULT_REGION = "eu-north-1"
    }

    stages {
        stage('env setup') {
            steps {
                script {
                    def branch = env.BRANCH_NAME ?: 'manual'
                    env.ENV_NAME = (branch == 'main') ? 'prod' : 'dev-' + branch.replaceAll('[^a-zA-Z0-9-]', '-')
                    echo "running on environment: ${ENV_NAME}"
                }
            }
        }

        stage('Infrastructure Setup') {
            when { expression { params.DESTROY_ENVIRONMENT == false } }
            agent {
                kubernetes {
                    cloud 'main'
                    yaml """
apiVersion: v1
kind: Pod
spec:
  nodeSelector:
    agent_pool: generic 
  serviceAccountName: jenkins-admin
  containers:
  - name: terraform
    image: hashicorp/terraform:latest
    command: ['cat']
    tty: true
"""
                }
            }
            steps {
                container('terraform') {
                    script {
                        try {
                            def isMain = (env.BRANCH_NAME == 'main')
                            def tfDir = isMain ? 'terraform/main' : 'terraform/nodes'
                            def tfKey = isMain ? "dev/eks-cluster/terraform.tfstate" : "environments/${ENV_NAME}/terraform.tfstate"

                            dir(tfDir) {
                                sh """
                                terraform init -backend-config="bucket=${STATE_BUCKET}" \
                                               -backend-config="key=${tfKey}" \
                                               -backend-config="region=${REGION}" \
                                               -backend-config="use_lockfile=true"
                                """
                                sh """
                                    terraform apply -auto-approve \
                                    -var='env=${ENV_NAME}'
                                """
                            }
                        }
                        catch (Exception e) {
                            slackSend channel:"#devops-alert", color: "bad", message: "Terraform apply failed"
                            error(e.getMessage())
                        }
                    }
                }
            }
        }

        stage('Pipeline Logic') {
            when { expression { params.DESTROY_ENVIRONMENT == false } }
            agent {
                kubernetes {
                    cloud 'main'
                    yaml """
apiVersion: v1
kind: Pod
spec:
  serviceAccountName: jenkins-admin
  nodeSelector:
    env: "${ENV_NAME}" 
  containers:
  - name: python
    image: python:3.9-slim
    command: ['cat']
    tty: true
  - name: docker-client
    image: docker:latest
    command: ['cat']
    tty: true
    env:
    - name: DOCKER_HOST
      value: tcp://localhost:2375
  - name: dind-daemon
    image: docker:dind
    securityContext:
      privileged: true  
    env:
    - name: DOCKER_TLS_CERTDIR
      value: "" 
  - name: jnlp                       
    image: jenkins/inbound-agent:latest
  - name: helm
    image: alpine/helm:latest
    command: ['sleep', 'infinity']
  - name: git-tools
    image: alpine/git:latest
    command: ['sleep', 'infinity']
    tty: true
  - name: trivy
    image: aquasec/trivy:latest
    command: ['cat']
    tty: true
"""
                }
            }
            stages {
                stage('dependency scan') {
                    steps {
                        container('trivy') {
                            echo 'Running Trivy vulnerability scan...'
                            sh 'trivy fs . --severity CRITICAL --exit-code 1'
                        }
                    }
                }
                stage('Static Analysis') {
                    steps {
                        container('python') {
                            echo 'Step 1: Running pylint check...'
                            sh 'pip install flask requests boto3 pylint'
                            sh 'pylint --fail-under=5.0 app.py'
                        }
                    }
                }

                stage('Build Image') {
                    steps {
                        container('docker-client') {
                            echo 'Step 2: Building Docker image...'
                            sh "docker build -t ${DOCKER_REPO}:${BUILD_ID} ."
                        }
                    }
                }

                stage('Smoke Test') {
                    steps {
                        script {
                            try {
                                container('docker-client') {
                                    echo 'Step 3: Running smoke tests...'
                                    sh "docker run --rm -d -p 5000:5000 --name weather-test-${ENV_NAME} ${DOCKER_REPO}:${BUILD_ID}"
                                    sleep 10
                                }
                                container('python') {
                                    sh 'python -c "import requests; response = requests.get(\'http://localhost:5000\'); assert response.status_code == 200"'
                                }
                            } finally {
                                container('docker-client') {
                                    sh "docker stop weather-test-${ENV_NAME} || true"
                                }
                            }
                        }
                    }
                }

                stage('Push to DockerHub & sign image') {
                    steps {
                        withCredentials([
                            usernamePassword(credentialsId: 'dockerhub-credentials', usernameVariable: 'DOCKER_USER', passwordVariable: 'DOCKER_PASS'),
                            string(credentialsId: 'cosign-password', variable: 'COSIGN_PASSWORD'),
                            file(credentialsId: 'cosign-private-key', variable: 'COSIGN_KEY_PATH')
                        ]) {
                            container('docker-client') {
                                script{
                                    echo 'step 4: Pushing image to DockerHub...'
                                    sh "echo \${DOCKER_PASS} | docker login -u \${DOCKER_USER} --password-stdin"
                                    sh "docker push ${DOCKER_REPO}:${BUILD_ID}"

                                    if (env.ENV_NAME == 'prod') {
                                        sh "docker tag ${DOCKER_REPO}:${BUILD_ID} ${DOCKER_REPO}:latest"
                                        sh "docker push ${DOCKER_REPO}:latest"
                                    }
                                
                                    echo 'Step 5: Signing the image with Cosign...'
                                    sh "apk add --no-cache cosign"
                                    sh "cosign login -u \$DOCKER_USER -p \$DOCKER_PASS index.docker.io"
                                    sh "cosign sign --yes --key ${COSIGN_KEY_PATH} ${DOCKER_REPO}:${BUILD_ID}"

                                    if (env.ENV_NAME == 'prod') {
                                        sh "cosign sign --yes --key ${COSIGN_KEY_PATH} ${DOCKER_REPO}:latest"
                                    }
                                }
                            }
                        }
                    }
                }


                stage('GitOps Update') {
                    steps {
                        container('git-tools') {
                            script {
                                def enableMetrics = (env.ENV_NAME == 'prod') ? 'true' : 'false'
                                def enableN8n = (env.ENV_NAME != 'prod') ? 'true' : 'false'

                                def chartsRepo = "https://oraniumweathers.com/gitlab/Amar/weather_cherts.git"
                                withCredentials([
                                    usernamePassword(credentialsId: 'gitlab-token', usernameVariable: 'GIT_USER', passwordVariable: 'GIT_TOKEN'),
                                    string(credentialsId:'n8n-encryption-key', variable: 'N8N_KEY')
                                    ]) {
                                    sh 'git clone https://${GIT_USER}:${GIT_TOKEN}@' + chartsRepo.replace("https://", "") + ' charts-update'
                                    
                                    dir('charts-update') {
                                        sh "mkdir -p envs/${ENV_NAME}"
                                        sh "cp weather/values.yaml envs/${ENV_NAME}/values.yaml"
                                        sh "sed -i 's/tag: .*/tag: \"${BUILD_ID}\"/' envs/${ENV_NAME}/values.yaml"
                                        sh "sed -i 's/^env: .*/env: \"${ENV_NAME}\"/' envs/${ENV_NAME}/values.yaml"
                                        sh "sed -i 's/  env: .*/  env: \"${ENV_NAME}\"/' envs/${ENV_NAME}/values.yaml"
                                        sh "sed -i '/metrics:/!b;n;s/enabled: .*/enabled: ${enableMetrics}/' envs/${ENV_NAME}/values.yaml"
                                        sh "sed -i '/n8n:/!b;n;s/enabled: .*/enabled: ${enableN8n}/' envs/${ENV_NAME}/values.yaml"

                                        if (enableN8n == 'true') {
                                            sh "sed -i '/n8n:/!b;n;n;s/encryptionKey: .*/encryptionKey: \"${N8N_KEY}\"/' envs/${ENV_NAME}/values.yaml"
                                        }
                                        
                                        sh """
                                            git config user.email "jenkins@oraniumweather.com"
                                            git config user.name "Jenkins CI gitops"
                                            git add .
                                            git commit -m "Update GitOps: Set ${ENV_NAME} to version ${BUILD_ID}"
                                            git push origin main
                                        """
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        stage('Teardown Environment') {
            when {
                beforeAgent true
                allOf {
                    expression { params.DESTROY_ENVIRONMENT == true }
                    expression { env.BRANCH_NAME != 'main' }
                }
            }
            agent {
                kubernetes {
                    cloud 'main'
                    yaml """
apiVersion: v1
kind: Pod
spec:
  nodeSelector:
    agent_pool: generic
  serviceAccountName: jenkins-admin
  containers:
  - name: terraform
    image: hashicorp/terraform:latest
    command: ['cat']
    tty: true
  - name: k8s-tools
    image: dtzar/helm-kubectl:latest
    command: ['cat']
    tty: true
"""
                }
            }
            steps {
                script {
                    try {
                        echo "Tearing down environment: ${ENV_NAME}"
                        container('k8s-tools') {
                            sh "helm uninstall weather-app-${ENV_NAME} --namespace ${ENV_NAME} || true"
                            sh "kubectl delete namespace ${ENV_NAME} || true"
                        }
                        container('terraform') {
                            dir('terraform/nodes') {
                                sh """
                                terraform init -backend-config="bucket=${STATE_BUCKET}" \
                                               -backend-config="key=environments/${ENV_NAME}/terraform.tfstate" \
                                               -backend-config="region=${REGION}" \
                                               -backend-config="use_lockfile=true"
                                """
                                sh "terraform destroy -auto-approve -var='env=${ENV_NAME}'"
                            }
                        }
                    }
                    catch (Exception e) {
                        slackSend channel:"#devops-alert", color: "bad", message: "Environment teardown failed for ${ENV_NAME}"
                        error(e.getMessage())
                    }
                }
            }
        }
    } 

    post {
        success {
            slackSend channel:"#succeeded-build", color: "good", message: "Job success: Deployed ${BUILD_ID} to ${ENV_NAME}"
        }
        failure {
            slackSend channel:"#devops-alert", color: "bad", message: "Pipeline failed on branch ${env.BRANCH_NAME}"
        }
    }
}