# Harbor · AWS infrastructure as code

A single-server web lab in the Mumbai region by default. A local page explains the network path. After provisioning, the same page displays the subnet and region written during EC2 startup.

```mermaid
flowchart TD
  A[One allowed IPv4 viewer] --> B[Internet gateway]
  B --> C[Public web subnet]
  C --> D[HTTP security group]
  D --> E[EC2 running Nginx]
  T[Terraform] --> V[VPC and route table]
  V --> C
  T --> U[Bootstrap script]
  U --> E
```

## No AWS credentials needed

Open `index.html` for a local diagram, then click through the four stages. Run the following from this directory with Python 3, Bash and Terraform 1.7 or later. The first check works offline. Initialising Terraform downloads the AWS provider. The supplied tests use a mock AWS provider and plan-only runs.

```sh
python3 check.py
terraform init -backend=false
terraform validate
terraform test
```

CI runs the template checks, formatter, validation and mock tests. There is no apply step. Review any new tests before running them since Terraform tests can create resources if changed to use real providers.

## Optional AWS demonstration

**This can incur charges for EC2, public IPv4, storage and data transfer.** Use a disposable sandbox account with appropriate permissions, temporary credentials and a budget. Keep the state and any plan files private. This HTTP demo serves sample information only. Do not enter secrets or sensitive content. It has a single instance and no TLS, load balancing or high availability.

1. Use your normal AWS CLI profile. Confirm the intended account with `aws sts get-caller-identity`. Use an account permitted to manage the shown resources and read the public Amazon Linux SSM AMI parameter.
2. Create `terraform.tfvars` in this folder. Replace the documentation address below with your current public IPv4 followed by `/32`. Never widen the rule to the whole internet.

```hcl
viewer_cidr = "192.0.2.4/32"
region      = "ap-south-1"
```

3. Review and apply only if you want billable infrastructure. The plan should describe a VPC, subnet, internet gateway, route table, association, security group and EC2 instance.

```sh
terraform init
terraform plan -out=demo.tfplan
terraform show demo.tfplan
terraform apply demo.tfplan
terraform output -raw demo_url
```

4. Wait for cloud-init to install Nginx. From the approved network, run `curl -fsS "$(terraform output -raw demo_url)healthz"` in Bash. Expect `ok`. Open the output URL. If your IP changes, update the variable, review a fresh plan and apply the change.
5. When done, run `terraform plan -destroy`, review it, then `terraform destroy` and confirm. Verify `terraform state list` is empty and check the region for leftover demo resources. Retain the state until cleanup succeeds. Remove the saved plan once finished.

The AMI is selected from the public Amazon Linux 2023 parameter. A new AMI or a modified startup script may propose replacing the instance. Review changes before applying. The instance requires metadata tokens, uses an encrypted root volume and exposes no inbound SSH port. Outbound traffic is allowed for setup. The launch script waits on route table association through a Terraform dependency.

## What the checks establish

The Python tests verify template expansion, payload decoding, shell syntax and size. The native Terraform tests check network and instance properties and reject an open ingress address. Mock tests cannot establish actual region capacity, account permissions or package availability.

[Terraform mock provider reference](https://developer.hashicorp.com/terraform/language/tests/mocking) · [AWS public AMI parameters](https://docs.aws.amazon.com/systems-manager/latest/userguide/parameter-store-public-parameters-ami.html)
