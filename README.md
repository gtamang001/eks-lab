# AWS EKS — Infrastructure & Application Delivery Lab

![AWS](https://img.shields.io/badge/AWS-EKS-FF9900?logo=amazonwebservices&logoColor=white) ![Terraform](https://img.shields.io/badge/IaC-Terraform-844FBA?logo=terraform&logoColor=white) ![Kubernetes](https://img.shields.io/badge/Orchestration-Kubernetes-326CE5?logo=kubernetes&logoColor=white) ![Python](https://img.shields.io/badge/Application-Python-3776AB?logo=python&logoColor=white) ![Helm](https://img.shields.io/badge/Packages-Helm-0F1689?logo=helm&logoColor=white)

An end-to-end, hands-on implementation of Amazon Elastic Kubernetes Service (EKS) using modular Terraform, Kubernetes manifests, Helm and a containerized Python REST API.

This project explores how Kubernetes integrates with AWS networking, identity, load balancing, container registries, object storage, persistent block storage and autoscaling. It is designed as a reproducible learning environment for cloud engineers, DevOps engineers and platform engineers transitioning from self-managed Kubernetes to AWS-managed Kubernetes.

> **Scope:** This is a cost-conscious reference lab, not a production-ready platform. It was developed as part of AWS Solutions Architect Associate (SAA-C03) preparation and practical EKS engineering study.

## Architecture

```mermaid
flowchart TD
    Client[External client] --> ALB[Application Load Balancer]
    CP[AWS-managed EKS control plane]
    subgraph VPC[Lab VPC - 10.20.0.0/16]
        ALB
        ENI[Control plane network interfaces]
        subgraph Workers[Managed node group - public subnets in two AZs]
            Pods[Employee API pods]
            SVC[ClusterIP Service]
            LBC[AWS Load Balancer Controller]
            Agent[Pod Identity Agent]
            CSI[EBS CSI driver]
            MS[Metrics Server]
            Storage[Storage test pod]
            CNI[VPC CNI and kube-proxy]
        end
    end
    CP --- ENI
    ENI --- Workers
    ALB -->|IP targets - port 8080| Pods
    SVC --> Pods
    LBC -. reconciles .-> ALB
    Pods -->|SDK credential discovery| Agent
    Agent --> Auth[EKS Auth / temporary IAM credentials]
    Pods -->|Authorized GetObject| S3[Amazon S3]
    ECR[Amazon ECR] -->|Image pull by worker| Workers
    CSI -. provisions and attaches .-> EBS[Amazon EBS gp3]
    Storage -->|Mounted filesystem| EBS
    MS --> HPA[Horizontal Pod Autoscaler]
    HPA -. adjusts replicas .-> Pods
```

The diagram is conceptual: the EKS control plane resides in AWS-managed infrastructure, the ALB uses two public subnets, and the node group spans those subnets without guaranteeing a worker in each AZ. The ALB forwards traffic directly to registered pod IPs; the ClusterIP Service supports internal traffic and supplies endpoint information to the controller. EBS volumes remain AZ-specific.

## Implemented capabilities

| Area | Implementation |
| --- | --- |
| Infrastructure as Code | Native Terraform resources organized into five reusable modules: network, IAM, EKS, ECR and S3 |
| Networking | Dedicated VPC, two public subnets, internet gateway, routing, VPC CNI, ENIs and pod packet tracing |
| EKS compute | Managed control plane, managed EC2 node group, Amazon Linux 2023 and nodeadm bootstrap |
| Cluster access | IAM Identity Center, EKS API access entries and restricted public API endpoint with private access enabled |
| Container delivery | Python Flask/Gunicorn application, non-root Docker image, immutable ECR image tags and scan-on-push |
| Kubernetes workloads | Deployment, ClusterIP Service, ConfigMap, ServiceAccount, resource requests/limits and health probes |
| External traffic | Helm-installed AWS Load Balancer Controller, ALB Ingress, IP targets and health checks |
| Workload identity | EKS Pod Identity with distinct IAM roles for the application, ALB controller and EBS CSI controller |
| Object storage | Private, encrypted S3 bucket; application retrieves a specific JSON object using Boto3 and temporary credentials |
| Persistent storage | EBS CSI managed add-on, encrypted gp3 StorageClass, dynamic PVC provisioning, persistence and volume expansion |
| Application scaling | Metrics Server, CPU-based HPA, internal load generation and scale-up/scale-down observation |
| Compute scaling | Managed node group scaling and unschedulable-pod exercise documented in the runbook |

### EKS managed add-ons

- Amazon VPC CNI (`vpc-cni`)
- CoreDNS (`coredns`)
- kube-proxy (`kube-proxy`)
- EKS Pod Identity Agent (`eks-pod-identity-agent`)
- Amazon EBS CSI driver (`aws-ebs-csi-driver`)

The AWS Load Balancer Controller and Metrics Server are installed separately using Helm.

## Repository structure

Source code: **[github.com/gtamang001/eks-lab](https://github.com/gtamang001/eks-lab)**

Jump to: [`terraform/`](https://github.com/gtamang001/eks-lab/tree/main/terraform) · [`application/`](https://github.com/gtamang001/eks-lab/tree/main/application) · [`kubernetes/`](https://github.com/gtamang001/eks-lab/tree/main/kubernetes) · [`helm/`](https://github.com/gtamang001/eks-lab/tree/main/helm) · [Runbook](https://github.com/gtamang001/eks-lab/blob/main/EKS-LAB-RUNBOOK.md)

```text
.
├── README.md
├── EKS-LAB-RUNBOOK.md          # Detailed commands, validation and cleanup
├── terraform/
│   ├── main.tf                # Root module composition
│   ├── providers.tf
│   ├── versions.tf
│   ├── variables.tf
│   ├── outputs.tf
│   ├── pod-identity.tf
│   ├── terraform.tfvars.example  # Copy to terraform.tfvars
│   └── modules/
│       ├── network/           # VPC, subnets, routes, internet gateway
│       ├── iam/               # Cluster, worker and workload IAM roles
│       ├── eks/               # Cluster, managed node group and add-ons
│       ├── ecr/               # Container image repository
│       └── s3/                # Private bucket and sample employee data
├── application/
│   ├── app.py
│   ├── Dockerfile
│   ├── requirements.txt
│   └── .dockerignore
├── kubernetes/
│   ├── deployment.yaml
│   ├── service.yaml
│   ├── configmap.yaml
│   ├── serviceaccount.yaml
│   ├── ingress.yaml
│   ├── hpa.yaml
│   ├── storage/               # StorageClass, PVC and test pod
│   └── scaling/               # Scheduling capacity test
└── helm/
    ├── aws-load-balancer-controller/
    └── metrics-server/
```

## Sample application

The Employee API is a small Flask application served by Gunicorn on port `8080`. Version 1 provides a basic REST API; version 2 adds S3 integration without embedding AWS credentials.

| Endpoint | Description |
| --- | --- |
| `GET /` | Application greeting, hostname and version |
| `GET /healthz` | Liveness and ALB health check |
| `GET /readyz` | Readiness check |
| `GET /employees` | Sample employee records |
| `GET /employees/101` | Retrieve an employee by ID |
| `GET /info` | Pod name, IP, node, namespace and application environment |
| `GET /s3` | Retrieve employee records from the authorized S3 object |

All employee records are synthetic test data. The `/info` endpoint exposes infrastructure metadata for learning purposes and should not be publicly exposed in a production application.

## Getting started

### Prerequisites

- AWS account with permissions to provision the resources in this lab
- AWS CLI v2 and an authenticated AWS profile (IAM Identity Center recommended)
- Terraform 1.5 or later; AWS provider 6.x as configured in the repository
- Compatible kubectl, Helm 3, Docker with Linux AMD64 build support, and jq
- Bash or zsh shell

### Configuration

The original lab used `us-east-2`, Kubernetes minor version `1.36`, and a small On-Demand `t3.medium` managed node group. Verify current EKS version and add-on compatibility before deploying. Configure the root module's inputs for your account, region and public API access CIDRs. For a different region, also update the subnet Availability Zones and Helm configuration.

```bash
# Use your own configured AWS profile.
export AWS_PROFILE=your-profile
export AWS_REGION=us-east-2
export AWS_DEFAULT_REGION="$AWS_REGION"

aws sso login
aws sts get-caller-identity
aws eks describe-cluster-versions --output table
curl -4 https://checkip.amazonaws.com

cd terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
```

Before applying, copy `terraform.tfvars.example` to `terraform.tfvars` and fill in your inputs, then replace the `<ACCOUNT_ID>`, `<REGION>`, `<VPC_ID>` and `<YOUR_PUBLIC_IP>` placeholders in the Kubernetes manifests and Helm values with values from `terraform output`. Review the root module configuration and verify the IAM policy JSON for the AWS Load Balancer Controller matches the selected controller version. Restrict the API endpoint to your trusted public IP CIDR. Do not commit sensitive local configuration.

**Follow the [EKS Lab Runbook](EKS-LAB-RUNBOOK.md) for the full deployment sequence.** It covers Terraform apply, kubeconfig, image builds and ECR push, Helm installation, account-specific manifest values, Kubernetes deployment, validation and teardown. The final Terraform configuration may provision resources together rather than in the original incremental order.

### Deployment workflow

1. Provision the VPC, IAM roles, EKS cluster, managed node group, add-ons, ECR and S3 with Terraform.
2. Configure kubectl access and verify cluster health.
3. Build and push the application image to ECR; update image references and S3 configuration in the manifests.
4. Deploy the application and install the AWS Load Balancer Controller using the actual VPC ID and appropriate IAM association.
5. Apply the Ingress, verify healthy ALB targets and test the REST API.
6. Validate workload identity, persistent storage and application autoscaling.
7. Remove dynamically provisioned resources before destroying Terraform infrastructure.

## Key engineering lessons

| Scenario | Lesson |
| --- | --- |
| EKS version rejected | EKS expects a supported Kubernetes minor version, not a full patch version. |
| Console cannot display Kubernetes resources | AWS console access and Kubernetes authorization are separate; use the authorized IAM principal and EKS access entry. |
| ALB fails to discover subnets | Verify controller arguments, actual VPC ID and subnet discovery tags before debugging the application. |
| Terraform shows unrelated add-on changes | Broad module-level dependencies can defer data source reads and produce noisy plans; prefer precise resource dependencies. |
| S3 request returns AccessDenied | Inspect the workload identity and exact IAM action/resource scope; the application intentionally lacks bucket-list permissions. |
| PVC remains Pending before a pod exists | `WaitForFirstConsumer` coordinates volume provisioning with pod scheduling and AZ topology. |
| Pod cannot schedule despite low CPU usage | Scheduling depends on allocatable resources and requests, not just measured utilization. |

## Security and production considerations

The lab uses separate cluster, worker and workload IAM roles, temporary workload credentials, a private S3 bucket, encrypted EBS storage, a non-root application container and restricted API/ALB access. It does not claim production hardening or high availability.

| Lab choice | Production consideration |
| --- | --- |
| Public worker subnets, no NAT gateway | Private workers with appropriate egress or VPC endpoints |
| HTTP ALB with restricted source CIDR | HTTPS with ACM, appropriate authentication and WAF where required |
| One small worker, optionally two | Multi-AZ capacity, topology spread, disruption budgets and resilient controllers |
| Local Terraform state | Encrypted remote state with locking and controlled access |
| Latest compatible managed add-ons | Explicitly pinned, tested versions and controlled upgrades |
| VPC CNI permissions on worker role | Dedicated workload identity for CNI where supported; restrict IMDS access |
| Basic Metrics Server | Centralized logs, metrics, tracing and alerting |
| kubectl and Helm deployments | Automated CI/CD and GitOps with policy enforcement |
| Manual node capacity exercise | Cluster Autoscaler, Karpenter or EKS Auto Mode as appropriate |

IRSA, EFS, VPA, Cluster Autoscaler and Karpenter were covered conceptually rather than installed. EKS Auto Mode and Fargate are outside the implemented scope. The managed node scaling exercise is documented but its execution was not confirmed.

## Cost management and cleanup

This lab intentionally avoids NAT gateways and uses small compute and storage allocations. AWS charges may still apply for the EKS control plane, EC2, public IPv4 addresses, EBS, ALB capacity, ECR, S3 and data transfer. Check current regional pricing and destroy resources promptly after testing.

**Do not start with `terraform destroy`.** Delete the Kubernetes Ingress and verify ALB/target group deletion while the load balancer controller is running. Delete the storage pod and PVC and verify EBS volume deletion while the CSI driver is running. Remove application workloads and Helm releases, then review and execute the Terraform destruction plan.

```bash
# Only after completing the controller-managed resource cleanup in the runbook.
cd terraform
terraform plan -destroy
terraform destroy
terraform state list
```

Verify that no lab-owned EC2 instances, EBS volumes, load balancers, target groups, EKS clusters, ECR repositories, S3 buckets or other resources remain. An empty Terraform state alone does not prove that controller-managed AWS resources are gone.

## References

- [Amazon EKS documentation](https://docs.aws.amazon.com/eks/latest/userguide/what-is-eks.html)
- [EKS Pod Identity](https://docs.aws.amazon.com/eks/latest/userguide/pod-identities.html)
- [AWS Load Balancer Controller](https://kubernetes-sigs.github.io/aws-load-balancer-controller/)
- [Amazon EBS CSI driver](https://docs.aws.amazon.com/eks/latest/userguide/ebs-csi.html)
- [Kubernetes Horizontal Pod Autoscaling](https://kubernetes.io/docs/tasks/run-application/horizontal-pod-autoscale/)
- [Terraform AWS provider](https://registry.terraform.io/providers/hashicorp/aws/latest/docs)

---

Built as a practical cloud engineering lab to connect Kubernetes fundamentals with AWS-native infrastructure, security and operational workflows.
