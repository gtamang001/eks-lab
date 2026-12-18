# AWS EKS hands-on lab — command runbook

A companion to the `eks-lab` repository, covering Terraform provisioning, Kubernetes networking, application delivery, AWS identity, storage, scaling and cleanup. Run sections individually, not as one script. Commands assume macOS/zsh, AWS CLI v2, Terraform, kubectl, Helm, Docker and jq. Manifest and Terraform source files are maintained separately in the repository.

**Scope:** reconstructed from our lab conversation, not a literal shell history. Managed node scaling was provided as an exercise but its execution was not confirmed. Cleanup must be verified in AWS. Use only a dedicated lab account/context. Public subnets, HTTP, local state and small nodes are cost-saving lab choices, not production defaults.

## 1. Environment and repository setup

```bash
# Authenticate with IAM Identity Center and select Ohio.
export AWS_PROFILE=your-profile
export AWS_REGION=us-east-2
export AWS_DEFAULT_REGION=us-east-2
aws sso login
aws sts get-caller-identity
terraform version
kubectl version --client
helm version
docker version

# Initial repository setup (skip if already created).
cd ~/workspace
mkdir -p eks-lab
cd eks-lab
git init
mkdir -p terraform/modules/{network,iam,eks,ecr,s3}
mkdir -p application kubernetes helm
touch README.md .gitignore
cd terraform
touch main.tf providers.tf versions.tf variables.tf outputs.tf terraform.tfvars
terraform init
```

Keep `.terraform.lock.hcl` in Git; exclude `.terraform/`, `*.tfstate*`, saved plans, credentials, `.env`, and sensitive tfvars. Do not overwrite existing source files. Use the repository's module definitions for the following stages.

## 2. Terraform network and IAM

Network: VPC `10.20.0.0/16`, two public subnets `10.20.1.0/24` and `10.20.2.0/24`, IGW, default route, subnet associations, ELB discovery tags. IAM: EKS cluster role and EC2 worker role with EKS worker, ECR pull and VPC CNI policies.

```bash
cd ~/workspace/eks-lab/terraform
# Run after each module is added during incremental construction.
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
terraform output
terraform state list

# Verify network and IAM.
VPC_ID=$(terraform output -raw vpc_id)
aws ec2 describe-vpcs --vpc-ids "$VPC_ID"
aws ec2 describe-subnets --filters "Name=vpc-id,Values=$VPC_ID"
aws ec2 describe-route-tables --filters "Name=vpc-id,Values=$VPC_ID"
aws iam list-attached-role-policies --role-name eks-lab-cluster-role
aws iam list-attached-role-policies --role-name eks-lab-node-role
```

Original incremental plans: network 8 additions, IAM 6 additions. If replaying the final repository, Terraform provisions the combined graph instead; do not expect these counts.

## 3. EKS control plane and managed workers

Use a supported Kubernetes **minor** version (our lab used `1.36`, not `1.36.1`). Check current support before replay. Restrict the public API endpoint to your current public IP /32; private endpoint access is enabled. Node group: AL2023 x86_64, t3.medium, 20 GiB root disk, On-Demand, min/desired/max 1/1/2.

```bash
# Discover supported versions and current public IP for terraform.tfvars.
aws eks describe-cluster-versions --output table
curl -4 https://checkip.amazonaws.com
# Edit existing tfvars and module configuration before applying.
terraform fmt -recursive
terraform validate
terraform plan
terraform apply

# Inspect control plane and authenticate kubectl.
aws eks describe-cluster --name eks-lab
aws eks update-kubeconfig --name eks-lab --region us-east-2 --profile "$AWS_PROFILE" --alias eks-lab
kubectl config current-context
kubectl cluster-info
kubectl auth can-i '*' '*' --all-namespaces
kubectl config view --minify
aws eks list-access-entries --cluster-name eks-lab --output table
kubectl get nodes -o wide
kubectl get pods -A -o wide

# After adding managed node group, repeat Terraform plan/apply.
aws eks describe-nodegroup --cluster-name eks-lab --nodegroup-name eks-lab-workers
kubectl get nodes --show-labels
kubectl get daemonsets,deployments -n kube-system
ASG_NAME=$(terraform output -json autoscaling_group_names | jq -r '.[0]')
aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG_NAME"
INSTANCE_ID=$(aws autoscaling describe-auto-scaling-groups --auto-scaling-group-names "$ASG_NAME" --query 'AutoScalingGroups[0].Instances[0].InstanceId' --output text)
aws ec2 describe-instances --instance-ids "$INSTANCE_ID"
# Inspect AL2023 bootstrap user data (macOS base64 syntax).
aws ec2 describe-instance-attribute --instance-id "$INSTANCE_ID" --attribute userData --query 'UserData.Value' --output text | base64 -D
```

Console access: sign into the same IAM Identity Center permission set used by CLI. Root console identity is not automatically the Kubernetes administrator. EKS API access entries and IAM permissions are distinct.

## 4. VPC CNI and packet tracing

```bash
kubectl get daemonset aws-node -n kube-system -o wide
kubectl logs -n kube-system daemonset/aws-node -c aws-node --tail=100
kubectl describe daemonset aws-node -n kube-system
kubectl get nodes -o custom-columns='NAME:.metadata.name,MAX-PODS:.status.capacity.pods,ALLOCATABLE:.status.allocatable.pods'
aws ec2 describe-network-interfaces --filters "Name=vpc-id,Values=$VPC_ID"
aws eks list-addons --cluster-name eks-lab

# Create temporary network troubleshooting pods.
kubectl create namespace netlab
kubectl run net-a -n netlab --image=nicolaka/netshoot --restart=Never --command -- sleep 3600
kubectl run net-b -n netlab --image=nicolaka/netshoot --restart=Never --command -- sleep 3600
kubectl wait --for=condition=Ready pod/net-a pod/net-b -n netlab --timeout=180s
kubectl get pods -n netlab -o wide
POD_B_IP=$(kubectl get pod net-b -n netlab -o jsonpath='{.status.podIP}')
kubectl exec -n netlab net-a -- ping -c 4 "$POD_B_IP"
kubectl exec -n netlab net-a -- dig kubernetes.default.svc.cluster.local
kubectl exec -n netlab net-a -- ip route
kubectl exec -n netlab net-a -- curl -s https://checkip.amazonaws.com
# Terminal 1: capture ICMP; stop with Ctrl-C.
kubectl exec -it -n netlab net-b -- tcpdump -ni any icmp
# Terminal 2: generate packets.
kubectl exec -n netlab net-a -- ping -c 4 "$POD_B_IP"
# Remove temporary pods.
kubectl delete namespace netlab
```

VPC CNI assigns VPC-routable pod IPs using ENIs; traditional t3.medium pod capacity is 17 without prefix delegation, subject to actual node configuration. Compare with Cilium overlay/native routing and eBPF from self-managed clusters.

## 5. Managed add-ons and ECR

Terraform `modules/eks/addons.tf` manages vpc-cni, coredns, kube-proxy, eks-pod-identity-agent and aws-ebs-csi-driver. In the original sequence the latter two were added later. Install the EBS IAM association before the EBS driver during a fresh replay, or encode that dependency explicitly in Terraform.

```bash
cd ~/workspace/eks-lab/terraform
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
aws eks list-addons --cluster-name eks-lab
for addon in vpc-cni coredns kube-proxy; do
  aws eks describe-addon --cluster-name eks-lab --addon-name "$addon" --query 'addon.{Name:addonName,Version:addonVersion,Status:status}'
done
kubectl get pods -n kube-system
terraform output -raw ecr_repository_url
```

ECR uses immutable tags, scan on push, AES256 encryption and lab-only force deletion.

## 6. Build and deploy Employee API v1

```bash
cd ~/workspace/eks-lab/application
# Build and test Flask/Gunicorn container locally.
docker build --platform linux/amd64 -t employee-api:v1 .
docker run -d --name employee-api-local -p 8080:8080 employee-api:v1
curl -s http://localhost:8080/employees | jq
docker rm -f employee-api-local

# Push to ECR.
cd ~/workspace/eks-lab/terraform
ECR_URL=$(terraform output -raw ecr_repository_url)
ECR_REGISTRY=${ECR_URL%%/*}
aws ecr get-login-password --region us-east-2 --profile "$AWS_PROFILE" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
docker tag employee-api:v1 "$ECR_URL:v1"
docker push "$ECR_URL:v1"
aws ecr describe-images --repository-name eks-lab/employee-api

# Set deployment image to actual ECR URL:v1; use v1 ConfigMap for this stage.
cd ~/workspace/eks-lab/kubernetes
kubectl create namespace employee
kubectl apply -f configmap.yaml -f deployment.yaml -f service.yaml
kubectl rollout status deployment/employee-api -n employee
kubectl get pods,svc -n employee -o wide
kubectl get endpointslices -n employee
# Terminal 1: local access, stop with Ctrl-C.
kubectl port-forward -n employee svc/employee-api 8080:80
# Terminal 2: test endpoints.
curl -s http://localhost:8080/healthz
curl -s http://localhost:8080/employees | jq
curl -s http://localhost:8080/employees/101 | jq
curl -s http://localhost:8080/info | jq

# Internal DNS and service load balancing.
kubectl run client -n employee --image=nicolaka/netshoot --restart=Never --command -- sleep 3600
kubectl wait --for=condition=Ready pod/client -n employee --timeout=180s
for i in {1..10}; do kubectl exec -n employee client -- curl -s http://employee-api/info | jq -r .pod_name; done
# Test Deployment self-healing.
POD_NAME=$(kubectl get pods -n employee -l app=employee-api -o jsonpath='{.items[0].metadata.name}')
kubectl delete pod "$POD_NAME" -n employee
kubectl rollout status deployment/employee-api -n employee
```

Final repository contains v2 application/manifests; use the original v1 revision if available or skip directly to v2 after provisioning its S3 and identity dependencies. Do not overwrite an existing immutable ECR tag.

## 7. AWS Load Balancer Controller and ALB

```bash
# Verify Pod Identity Agent managed add-on after Terraform apply.
aws eks describe-addon --cluster-name eks-lab --addon-name eks-pod-identity-agent
kubectl get daemonset eks-pod-identity-agent -n kube-system
helm repo add eks https://aws.github.io/eks-charts
helm repo update
CHART_VERSION=$(helm show chart eks/aws-load-balancer-controller | awk '$1 == "version:" {print $2}')
LBC_VERSION=$(helm show chart eks/aws-load-balancer-controller --version "$CHART_VERSION" | awk '$1 == "appVersion:" {gsub(/"/,"",$2); print $2}')
# Download matching controller IAM policy if not already saved.
cd ~/workspace/eks-lab/terraform/modules/iam
mkdir -p policies
curl -fL "https://raw.githubusercontent.com/kubernetes-sigs/aws-load-balancer-controller/${LBC_VERSION}/docs/install/iam_policy.json" -o policies/aws-load-balancer-controller.json
jq empty policies/aws-load-balancer-controller.json
# Apply controller IAM role, policy and Pod Identity association.
cd ~/workspace/eks-lab/terraform
terraform plan
terraform apply
aws eks list-pod-identity-associations --cluster-name eks-lab --output table
VPC_ID=$(terraform output -raw vpc_id)
echo "$VPC_ID"
cd ~/workspace/eks-lab/helm/aws-load-balancer-controller
# Edit values.yaml: clusterName eks-lab, region us-east-2, actual vpcId, replicaCount 1.
helm upgrade --install aws-load-balancer-controller eks/aws-load-balancer-controller --namespace kube-system --version "$CHART_VERSION" --values values.yaml --wait --timeout 5m
kubectl get deployment aws-load-balancer-controller -n kube-system
kubectl get ingressclass

# Edit ingress.yaml: actual allowed public IP/32, internet-facing, IP targets, HTTP 80.
cd ~/workspace/eks-lab/kubernetes
kubectl apply -f ingress.yaml
kubectl describe ingress employee-api -n employee
kubectl get ingress -n employee -w
# Stop watch once address appears.
kubectl get targetgroupbindings -n employee -o yaml
ALB_DNS=$(kubectl get ingress employee-api -n employee -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl -s "http://$ALB_DNS/employees" | jq
curl -s "http://$ALB_DNS/info" | jq
aws elbv2 describe-load-balancers --names eks-lab-alb
ALB_ARN=$(aws elbv2 describe-load-balancers --names eks-lab-alb --query 'LoadBalancers[0].LoadBalancerArn' --output text)
aws elbv2 describe-target-groups --load-balancer-arn "$ALB_ARN"
TG_ARN=$(aws elbv2 describe-target-groups --load-balancer-arn "$ALB_ARN" --query 'TargetGroups[0].TargetGroupArn' --output text)
aws elbv2 describe-target-health --target-group-arn "$TG_ARN"
# Observe target registration/deregistration before HPA installation.
kubectl scale deployment employee-api -n employee --replicas=3
kubectl rollout status deployment/employee-api -n employee
aws elbv2 describe-target-health --target-group-arn "$TG_ARN"
kubectl scale deployment employee-api -n employee --replicas=2
```

ALB IP targets route directly to pod IP:8080, not through ClusterIP or NodePort. The controller discovers endpoints from the Kubernetes Service.

### Troubleshooting: ALB not created

```bash
kubectl describe ingress employee-api -n employee
kubectl logs -n kube-system deployment/aws-load-balancer-controller --tail=100
kubectl get deployment aws-load-balancer-controller -n kube-system -o jsonpath='{.spec.template.spec.containers[0].args}'
# Original failure: --aws-vpc-id=YOUR_VPC_ID; subnet discovery evaluated zero subnets.
# Replace placeholder in values.yaml with actual VPC ID, then upgrade same chart.
CHART_VERSION=$(helm list -n kube-system -o json | jq -r '.[] | select(.name == "aws-load-balancer-controller") | .chart' | sed 's/^aws-load-balancer-controller-//')
cd ~/workspace/eks-lab/helm/aws-load-balancer-controller
helm upgrade aws-load-balancer-controller eks/aws-load-balancer-controller -n kube-system --version "$CHART_VERSION" --values values.yaml --wait --timeout 5m
kubectl get ingress -n employee
```

## 8. S3 and application Pod Identity

Terraform provisions a private SSE-S3 bucket, `employees.json`, application IAM role and policy permitting only `s3:GetObject` on that object, and association `employee/employee-api`. No static AWS keys.

```bash
cd ~/workspace/eks-lab/terraform
terraform fmt -recursive
terraform validate
terraform plan
terraform apply
BUCKET_NAME=$(terraform output -raw s3_bucket_name)
aws s3 ls "s3://$BUCKET_NAME/"
aws s3 cp "s3://$BUCKET_NAME/employees.json" - | jq
aws s3api get-public-access-block --bucket "$BUCKET_NAME"
aws s3api get-bucket-encryption --bucket "$BUCKET_NAME"
aws eks list-pod-identity-associations --cluster-name eks-lab --output table

cd ~/workspace/eks-lab/kubernetes
kubectl apply -f serviceaccount.yaml
# Ensure deployment spec.template.spec.serviceAccountName is employee-api.
kubectl apply -f deployment.yaml
kubectl rollout status deployment/employee-api -n employee
POD_NAME=$(kubectl get pods -n employee -l app=employee-api -o jsonpath='{.items[0].metadata.name}')
# Show credential endpoint configuration, not actual credentials.
kubectl exec -n employee "$POD_NAME" -- env | grep -E '^AWS_(REGION|DEFAULT_REGION|CONTAINER_CREDENTIALS_FULL_URI|CONTAINER_AUTHORIZATION_TOKEN_FILE)='
kubectl exec -n employee "$POD_NAME" -- ls -l /var/run/secrets/pods.eks.amazonaws.com/serviceaccount/
```

### Troubleshooting: unrelated add-on updates in Terraform

Expected IAM change: 4 additions (policy, role, attachment, association). Original plan also showed 4 add-on updates because root `module "eks"` had broad `depends_on = [module.network, module.iam]`. Remove that module-level dependency; retain precise input references and IAM output dependencies on policy attachments. Re-run `terraform plan`. Latest-compatible add-on selection can still cause real upgrades; pin versions in production.

## 9. Build v2 and verify authorization

Add Boto3 to requirements and `/s3` endpoint to app.py (already present in final source). ConfigMap uses `APP_VERSION: v2`, `S3_BUCKET_NAME` and `S3_OBJECT_KEY: employees.json`.

```bash
cd ~/workspace/eks-lab/application
docker build --platform linux/amd64 -t employee-api:v2 .
cd ~/workspace/eks-lab/terraform
ECR_URL=$(terraform output -raw ecr_repository_url)
ECR_REGISTRY=${ECR_URL%%/*}
BUCKET_NAME=$(terraform output -raw s3_bucket_name)
echo "$ECR_URL"
echo "$BUCKET_NAME"
aws ecr get-login-password --region us-east-2 --profile "$AWS_PROFILE" | docker login --username AWS --password-stdin "$ECR_REGISTRY"
docker tag employee-api:v2 "$ECR_URL:v2"
docker push "$ECR_URL:v2"
aws ecr describe-images --repository-name eks-lab/employee-api --query 'imageDetails[].imageTags' --output table
cd ~/workspace/eks-lab/kubernetes
# Edit ConfigMap with actual bucket name and Deployment with actual ECR URL:v2.
kubectl apply -f configmap.yaml
kubectl apply -f deployment.yaml
kubectl rollout status deployment/employee-api -n employee
kubectl rollout history deployment/employee-api -n employee
POD_NAME=$(kubectl get pods -n employee -l app=employee-api -o jsonpath='{.items[0].metadata.name}')
# Expected: assumed-role/eks-lab-employee-api-role, not worker role.
kubectl exec -n employee "$POD_NAME" -- python -c 'import boto3; print(boto3.client("sts").get_caller_identity()["Arn"])'
ALB_DNS=$(kubectl get ingress employee-api -n employee -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
curl -s "http://$ALB_DNS/employees" | jq
curl -s "http://$ALB_DNS/s3" | jq
# Negative authorization tests: both should return AccessDenied.
kubectl exec -n employee "$POD_NAME" -- python -c 'import boto3,os; print(boto3.client("s3").list_objects_v2(Bucket=os.environ["S3_BUCKET_NAME"]))'
kubectl exec -n employee "$POD_NAME" -- python -c 'import boto3,os; print(boto3.client("s3").get_object(Bucket=os.environ["S3_BUCKET_NAME"],Key="unauthorized.json"))'
```

Expected original records 101–103, S3 records 201–203. Pod Identity Agent retrieves temporary credentials through EKS Auth; SDK signs direct S3 requests. IRSA uses OIDC and STS AssumeRoleWithWebIdentity instead. Restrict IMDS access and IAM trust in production.

## 10. EBS CSI and persistent storage

Terraform: role with `AmazonEBSCSIDriverPolicy`, Pod Identity association `kube-system/ebs-csi-controller-sa`, then managed add-on `aws-ebs-csi-driver`. Original incremental plans: 3 additions for IAM/association, then 1 for add-on.

```bash
cd ~/workspace/eks-lab/terraform
terraform plan
terraform apply
aws eks list-pod-identity-associations --cluster-name eks-lab --output table
aws eks describe-addon --cluster-name eks-lab --addon-name aws-ebs-csi-driver
kubectl get deployment ebs-csi-controller -n kube-system
kubectl get daemonset ebs-csi-node -n kube-system
kubectl get csidrivers,csinodes

cd ~/workspace/eks-lab/kubernetes/storage
# StorageClass: gp3, encrypted, ext4, Delete, WaitForFirstConsumer, expansion enabled.
kubectl apply -f storageclass.yaml
# For original exercise, start PVC at 1Gi (final manifest may be 2Gi).
kubectl apply -f pvc.yaml
kubectl get pvc -n employee
kubectl describe pvc employee-data -n employee
# Pending is expected until a consumer is scheduled.
kubectl apply -f pod.yaml
kubectl wait --for=condition=Ready pod/storage-test -n employee --timeout=180s
kubectl get pvc -n employee
kubectl get pv
PV_NAME=$(kubectl get pvc employee-data -n employee -o jsonpath='{.spec.volumeName}')
VOLUME_ID=$(kubectl get pv "$PV_NAME" -o jsonpath='{.spec.csi.volumeHandle}')
aws ec2 describe-volumes --volume-ids "$VOLUME_ID"
kubectl get volumeattachments
kubectl describe pv "$PV_NAME"
# Prove data persists after pod deletion.
kubectl exec -n employee storage-test -- sh -c 'echo "Hello from EKS persistent storage" > /data/test.txt'
kubectl exec -n employee storage-test -- cat /data/test.txt
kubectl exec -n employee storage-test -- df -h /data
kubectl delete pod storage-test -n employee
kubectl get pvc -n employee
kubectl apply -f pod.yaml
kubectl wait --for=condition=Ready pod/storage-test -n employee --timeout=180s
kubectl exec -n employee storage-test -- cat /data/test.txt
# Edit pvc.yaml from 1Gi to 2Gi, then expand.
kubectl apply -f pvc.yaml
kubectl get pvc -n employee -w
# Stop watch after expansion.
aws ec2 describe-volumes --volume-ids "$VOLUME_ID" --query 'Volumes[].Size'
kubectl exec -n employee storage-test -- df -h /data
```

EBS is zonal block storage; WaitForFirstConsumer coordinates AZ placement. RWO means one node, not necessarily one pod. EFS Regional supports shared multi-AZ file access; covered in theory only.

## 11. Metrics Server and HPA

```bash
kubectl get deployment metrics-server -n kube-system
kubectl top nodes
helm repo add metrics-server https://kubernetes-sigs.github.io/metrics-server/
helm repo update
cd ~/workspace/eks-lab/helm/metrics-server
helm upgrade --install metrics-server metrics-server/metrics-server -n kube-system --values values.yaml --wait --timeout 5m
kubectl get apiservice v1beta1.metrics.k8s.io
kubectl top nodes
kubectl top pods -A
kubectl top pods -n employee --containers
kubectl get --raw /apis/metrics.k8s.io/v1beta1/nodes | jq
kubectl get --raw /apis/metrics.k8s.io/v1beta1/namespaces/employee/pods | jq
# HPA: 2–4 replicas, 50% CPU request utilization, 60s downscale stabilization.
cd ~/workspace/eks-lab/kubernetes
kubectl apply -f hpa.yaml
kubectl get hpa -n employee
kubectl describe hpa employee-api -n employee
# Generate internal load; avoid S3 endpoint and external ALB traffic.
kubectl run load-generator -n employee --image=busybox:1.37 --restart=Never --command -- /bin/sh -c '
  for i in 1 2 3 4 5 6 7 8; do
    (while true; do wget -q -O /dev/null http://employee-api/employees; done) &
  done
  wait'
# Observe in separate terminals; Ctrl-C to stop each watch.
kubectl get hpa -n employee -w
kubectl get pods -n employee -o wide -w
kubectl top pods -n employee
kubectl describe hpa employee-api -n employee
# Stop load promptly and observe scale-down.
kubectl delete pod load-generator -n employee
kubectl get hpa -n employee -w
```

HPA uses CPU requests, not limits. Metrics Server is not historical monitoring. Avoid GitOps repeatedly resetting replica counts when HPA owns them.

## 12. Optional managed node scaling exercise

This exercise was supplied but execution was not confirmed. Skip if wrapping up. `scaling/capacity-test.yaml` requests 1000m CPU per pod, two replicas, sleeping BusyBox containers.

```bash
kubectl get nodes -o wide
kubectl top nodes
kubectl describe nodes | sed -n '/Allocated resources:/,/Events:/p'
cd ~/workspace/eks-lab/kubernetes/scaling
kubectl apply -f capacity-test.yaml
kubectl get pods -n employee -l app=capacity-test -o wide
kubectl describe pod -n employee -l app=capacity-test
# Expect insufficient CPU scheduling event on one small worker.
cd ~/workspace/eks-lab/terraform
# Edit root module eks desired_size from 1 to 2.
terraform plan
terraform apply
kubectl get nodes -w
kubectl get nodes -L topology.kubernetes.io/zone
kubectl get pods -n employee -l app=capacity-test -o wide
kubectl get daemonsets -n kube-system
aws eks describe-nodegroup --cluster-name eks-lab --nodegroup-name eks-lab-workers --query 'nodegroup.{Status:status,Scaling:scalingConfig}'
kubectl delete deployment capacity-test -n employee
# Restore desired_size=1 in source for future low-cost replay; apply only if keeping cluster.
```

Cluster Autoscaler adjusts existing node groups; Karpenter selects EC2 capacity using NodePool/EC2NodeClass/NodeClaim; VPA adjusts resource requests. These were theory, not installed.

## 13. Destructive cleanup — run only when finished

**Do not run Terraform destroy before controller-created ALB and EBS resources are gone.** Confirm AWS identity and Kubernetes context first. If a resource is already absent, skip its capture/wait commands. Stop on unexpected errors; never delete unrelated resources.

```bash
export AWS_PROFILE=your-profile
export AWS_REGION=us-east-2
export AWS_DEFAULT_REGION=us-east-2
aws sts get-caller-identity
kubectl config current-context
cd ~/workspace/eks-lab/terraform
terraform state list
# Capture IDs before deletion.
VPC_ID=$(terraform output -raw vpc_id)
ALB_ARN=$(aws elbv2 describe-load-balancers --names eks-lab-alb --query 'LoadBalancers[0].LoadBalancerArn' --output text)
TG_ARNS=$(aws elbv2 describe-target-groups --load-balancer-arn "$ALB_ARN" --query 'TargetGroups[].TargetGroupArn' --output text)
PV_NAME=$(kubectl get pvc employee-data -n employee -o jsonpath='{.spec.volumeName}')
VOLUME_ID=$(kubectl get pv "$PV_NAME" -o jsonpath='{.spec.csi.volumeHandle}')
# Remove ALB while controller is alive.
kubectl delete ingress employee-api -n employee
aws elbv2 wait load-balancers-deleted --load-balancer-arns "$ALB_ARN"
kubectl get targetgroupbindings -A
aws elbv2 describe-target-groups --query 'TargetGroups[].TargetGroupArn' --output table
# Confirm captured target groups are gone before proceeding.
echo "$TG_ARNS"
# Remove EBS while CSI controller is alive.
kubectl delete pod storage-test -n employee --ignore-not-found
kubectl delete pvc employee-data -n employee
aws ec2 wait volume-deleted --volume-ids "$VOLUME_ID"
kubectl get pv,volumeattachments
kubectl delete storageclass ebs-gp3 --ignore-not-found
# Remove remaining workloads and Helm releases.
kubectl delete namespace employee
kubectl delete namespace netlab --ignore-not-found
helm list -A
helm uninstall aws-load-balancer-controller -n kube-system --wait
helm uninstall metrics-server -n kube-system --wait
# Review destruction of all Terraform-managed lab resources.
terraform plan -destroy
terraform destroy
terraform state list
```

If ALB/PVC deletion stalls, inspect controller logs and finalizers; do not blindly remove finalizers. If Terraform destroy fails, resolve dependency issues and rerun. ECR and S3 force deletion permanently removes lab images/data.

## 14. Verify no orphaned resources

```bash
aws eks list-clusters --output table
aws ec2 describe-instances --filters 'Name=instance-state-name,Values=pending,running,stopping,stopped' --query 'Reservations[].Instances[].{ID:InstanceId,Type:InstanceType,State:State.Name,VPC:VpcId}' --output table
aws ec2 describe-volumes --query 'Volumes[].{ID:VolumeId,Size:Size,State:State}' --output table
aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName' --output table
aws elbv2 describe-target-groups --query 'TargetGroups[].TargetGroupName' --output table
aws autoscaling describe-auto-scaling-groups --query 'AutoScalingGroups[].AutoScalingGroupName' --output table
aws ec2 describe-addresses --output table
aws ec2 describe-nat-gateways --filter 'Name=state,Values=available,pending' --output table
aws ecr describe-repositories --query 'repositories[].repositoryName' --output table
aws s3 ls
aws ec2 describe-vpcs --filters 'Name=tag:Project,Values=eks-lab' --output table
aws ec2 describe-network-interfaces --filters "Name=vpc-id,Values=$VPC_ID" --output table
aws iam list-roles --query "Roles[?starts_with(RoleName, 'eks-lab')].RoleName"
aws iam list-policies --scope Local --query "Policies[?starts_with(PolicyName, 'eks-lab')].PolicyName"
aws logs describe-log-groups --log-group-name-prefix /aws/eks/eks-lab
# Check Billing/Cost Explorer after usage data refreshes; these checks are regional except global services.
kubectl config delete-context eks-lab
kubectl config get-clusters
kubectl config get-users
```

## 15. Preserve and publish source

```bash
cd ~/workspace/eks-lab
# Copy this runbook from your download location if needed.
# cp ~/Downloads/EKS-LAB-RUNBOOK.md .
git status --short
git status --ignored
# Review manifests for account-specific ECR URL, bucket name, VPC ID and public IP.
# Replace with documented placeholders or templating before public publication.
# Keep a private tfvars file and publish a sanitized terraform.tfvars.example.
git add .
git diff --cached --stat
git diff --cached
# Commit only after reviewing staged contents for secrets and state.
git commit -m 'Complete AWS EKS hands-on lab and command runbook'
git remote -v
# If no remote exists, create a GitHub repository first, then set its actual URL.
# git remote add origin <YOUR_REPOSITORY_URL>
# git branch -M main
# git push -u origin main
```

## Key lessons and replay notes

- Terraform module references create implicit dependencies; broad module-level dependencies defer unrelated data reads. Pin add-on and Helm versions for repeatable production deployments.
- EKS control plane is AWS-managed; node bootstrap uses nodeadm on AL2023. IAM authentication and Kubernetes authorization are separate.
- ALB Controller and EBS CSI create resources outside Terraform state. Preserve controllers until their resources are deleted.
- Pod Identity provides short-lived credentials scoped to service accounts; S3 positive and negative tests demonstrated least privilege.
- EBS is zonal; HPA scales pods, node autoscalers scale compute, and scheduler decisions depend on requests.
- A final-state Terraform replay is not identical to incremental construction: ensure EBS association exists before driver installation, refresh VPC ID and public IP in Helm/Ingress, update ECR and bucket references, and deploy v2 only after its dependencies exist. Reset PVC to 1Gi if repeating expansion and desired node count to 1 for cost control.
- Production improvements: private workers, HTTPS/ACM, multi-AZ capacity, pinned versions, remote encrypted state with locking, restricted IMDS, tighter trust policies, observability and GitOps.
