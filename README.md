<div align="center">

# Terraform AWS VPC Module

**A reusable, multi-AZ AWS network built with Terraform, tested and destroyed with zero leftovers.**

![Terraform](https://img.shields.io/badge/Terraform-1.9.8-7B42BC?logo=terraform&logoColor=white)
![AWS Provider](https://img.shields.io/badge/AWS_Provider-5.100.0-FF9900?logo=amazonaws&logoColor=white)
![Region](https://img.shields.io/badge/Region-us--east--1-0B1B3A)
![Status](https://img.shields.io/badge/Status-Tested-2F7D4F)

| 14 | +4 | 2 | 0 |
|:---:|:---:|:---:|:---:|
| resources, NAT off | resources, NAT on | Availability Zones | billable leftovers |

</div>

## 1. Hero Overview

This module creates a production-style VPC layout: public and private subnets across two Availability Zones, an Internet Gateway, dedicated route tables, and an **optional** NAT Gateway. NAT is off by default so the module costs nothing until you need it.

**Who it is for:** teams that need a clean, repeatable network foundation for EC2, EKS, RDS or any private workload on AWS.

## 2. Architecture Diagram

```
                      Internet
                         |
                 Internet Gateway
                         |
 +------------------- VPC 10.0.0.0/16 -------------------+
 |                                                        |
 |  us-east-1a                     us-east-1b             |
 |  +--------------------+         +--------------------+ |
 |  | Public  10.0.1.0/24|         | Public  10.0.2.0/24| |
 |  |  [NAT, optional]   |         |                    | |
 |  +--------------------+         +--------------------+ |
 |  +--------------------+         +--------------------+ |
 |  | Private 10.0.11.0/24|        | Private 10.0.12.0/24||
 |  +--------------------+         +--------------------+ |
 +--------------------------------------------------------+
```

| Route table | Default route |
|---|---|
| Public | `0.0.0.0/0` to Internet Gateway |
| Private (NAT off) | `local` only, no internet route |
| Private (NAT on) | `0.0.0.0/0` to NAT Gateway |

## 3. Terminal Screenshots

Real output captured from AWS CloudShell. Full files are in [`docs/`](docs/). Image screenshots can be added to `docs/screenshots/`.

**Plan and apply (NAT off)**
```
Plan: 14 to add, 0 to change, 0 to destroy.
Apply complete! Resources: 14 added, 0 changed, 0 destroyed.
vpc_id = "vpc-04690b5e695db986b"
```

**AWS CLI verification**
```
VPC      10.0.0.0/16   available
Subnets  demo-public-1   10.0.1.0/24   us-east-1a   MapPublicIp True
         demo-public-2   10.0.2.0/24   us-east-1b   MapPublicIp True
         demo-private-1  10.0.11.0/24  us-east-1a   MapPublicIp False
         demo-private-2  10.0.12.0/24  us-east-1b   MapPublicIp False
```

**NAT test (NAT on)**
```
Plan: 4 to add, 0 to change, 0 to destroy.
NAT Gateway nat-027d7fd170a7c3119   available
demo-private-rt-1   0.0.0.0/0   nat-027d7fd170a7c3119
demo-private-rt-2   0.0.0.0/0   nat-027d7fd170a7c3119
```

**Cleanup after destroy**
```
NAT Gateway nat-027d7fd170a7c3119   deleted
Elastic IPs                         none
VPC vpc-04690b5e695db986b           InvalidVpcID.NotFound
```

## 4. Technical Workflow

1. Install Terraform 1.9.8 in AWS CloudShell.
2. Move the provider cache and data directory to `/tmp` to avoid the 1 GB home limit.
3. Write the module: variables, resources, outputs, version constraints.
4. Run `terraform init`, `validate` and `plan`, then apply the saved plan.
5. Verify the result independently with the AWS CLI.
6. Enable NAT, apply, and verify the private routes.
7. Run `terraform destroy` and confirm no NAT Gateway or Elastic IP remains.

```bash
export TF_PLUGIN_CACHE_DIR=/tmp/tf-plugin-cache
export TF_DATA_DIR=/tmp/tf-data-basic
cd examples/basic
terraform init && terraform validate
terraform plan -out=tfplan
terraform apply tfplan
```

## 5. Testing & Evidence

Tested in `us-east-1` with Terraform 1.9.8 and AWS provider 5.100.0.

| Test | Result |
|---|---|
| `terraform validate` | Configuration valid |
| Plan and apply, NAT off | 14 resources created |
| AWS CLI: VPC and subnets | 10.0.0.0/16, 4 subnets in 2 AZs, public IP mapping correct |
| AWS CLI: routes | Public table uses IGW, private tables are local only |
| Plan and apply, NAT on | 4 additional resources (1 EIP, 1 NAT, 2 private routes) |
| AWS CLI: NAT routes | Both private tables route `0.0.0.0/0` to NAT |
| Destroy and cleanup | NAT deleted, no Elastic IPs, VPC not found |
| Live traffic from a private instance | **Not tested.** Routes verified only |

Evidence files: `plan-output.txt`, `apply-output.txt`, `verification-output.txt`, `plan-nat-output.txt`, `apply-nat-output.txt`, `verification-nat-output.txt`, `destroy-output.txt`, `cleanup-verification.txt`.

## 6. Automation Scripts Breakdown

| File | Purpose |
|---|---|
| `modules/vpc/main.tf` | VPC, IGW, subnets, route tables, optional EIP and NAT using `count` |
| `modules/vpc/variables.tf` | Inputs. `enable_nat_gateway` defaults to `false` |
| `modules/vpc/outputs.tf` | VPC ID, CIDR, subnet IDs, NAT IDs |
| `modules/vpc/versions.tf` | Terraform >= 1.5.0, AWS provider ~> 5.0 |
| `examples/basic/main.tf` | Working example and test harness |

**Inputs**

| Name | Type | Default | Description |
|---|---|---|---|
| `name` | string | n/a | Name prefix for resources |
| `vpc_cidr` | string | `10.0.0.0/16` | VPC CIDR block |
| `azs` | list(string) | n/a | Availability Zones |
| `public_subnet_cidrs` | list(string) | n/a | Public subnet CIDRs |
| `private_subnet_cidrs` | list(string) | n/a | Private subnet CIDRs |
| `enable_nat_gateway` | bool | `false` | Create NAT Gateway(s) |
| `single_nat_gateway` | bool | `true` | One shared NAT or one per AZ |
| `tags` | map(string) | `{}` | Tags for all resources |

**Outputs:** `vpc_id`, `vpc_cidr`, `public_subnet_ids`, `private_subnet_ids`, `nat_gateway_ids`

**Usage**
```hcl
module "vpc" {
  source               = "./modules/vpc"
  name                 = "demo"
  vpc_cidr             = "10.0.0.0/16"
  azs                  = ["us-east-1a", "us-east-1b"]
  public_subnet_cidrs  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnet_cidrs = ["10.0.11.0/24", "10.0.12.0/24"]
  enable_nat_gateway   = false
  tags                 = { Project = "demo" }
}
```

## 7. Project Outcomes & Metrics

| Metric | Value |
|---|---|
| Resources, NAT off | 14 |
| Extra resources, NAT on | 4 |
| Availability Zones | 2 |
| Cost with NAT off | $0 |
| NAT Gateway rate | about $0.045 per hour plus data |
| NAT test duration | a few minutes |
| Leftover billable resources | 0 |

**Limitations**
- No network ACLs, VPC endpoints or flow logs yet
- Private-subnet internet access verified by routes, not by live traffic
- Tested in one region with two AZs

**Roadmap:** VPC Flow Logs, S3 gateway endpoint, live connectivity test, `terraform test` automation.

**Cost reminder:** always run `terraform destroy`, then check `aws ec2 describe-nat-gateways` and `aws ec2 describe-addresses`.

## 8. GitHub & Live Links

| Link | URL |
|---|---|
| Repository | https://github.com/sherazgondal5212/terraform-aws-vpc-module |
| GitHub profile | https://github.com/sherazgondal5212 |
| Agency website | https://gondaldigitalagency.com |

## 9. Gondal Digital Agency Branding

<div align="center">

### Gondal Digital Agency
**Premium International Cloud & Digital Engineering Agency**

A reliable technology partner for international startups and businesses.

AWS Cloud Architecture · DevOps · Terraform · Kubernetes · CI/CD · Cloud Security

Built by **Muhammad Sheraz Gondal**, Founder & CEO

[gondaldigitalagency.com](https://gondaldigitalagency.com)

</div>
