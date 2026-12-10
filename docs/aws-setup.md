# AWS Setup: Group 6

Source: AWS Capstone Student Guide (Creating Services and Roles).

## 1. Sign in

1. Go to https://npowerawscloud.signin.aws.amazon.com/console
2. Username: `Group_6`
3. Use the password set by the admin. Set a new password on first sign-in. Do not post it in Discord; share it privately.
4. Confirm the region is **US East (N. Virginia) us-east-1**, top right.

Your account has two groups:
- **PowerUsers:** launch and manage most AWS services
- **IAMRoleManagers:** create and delete IAM roles and users, within the rules below

## 2. The two IAM rules

AWS refuses to create a role or user unless both are followed:

1. The name starts with `capstone-`
2. The permissions boundary `CapstoneBoundary` is attached

You also cannot use a role whose name does not start with `capstone-` when launching a service.

## 3. Naming

| What | Pattern | Example |
|---|---|---|
| IAM role | `capstone-g6-<service>-<purpose>` | `capstone-g6-ec2-webserver` |
| IAM user (only if instructor asks) | `capstone-g6-<firstname>` | `capstone-g6-maria` |
| EC2 instance (Name tag) | `g6-<purpose>` | `g6-web-01` |
| S3 bucket | `capstone-g6-<purpose>-<random>` | `capstone-g6-permits-7342` |
| Lambda function | `g6-<purpose>` | `g6-image-resize` |
| VPC / security group | `g6-<purpose>` | `g6-vpc`, `g6-web-sg` |
| Key pair | `g6-key` | `g6-key` |

Add tags to everything: `Project = Capstone` and `Owner = Group_6`.

## 4. Create a role (before launching any service)

1. IAM, Roles, Create role
2. Trusted entity: AWS service. Pick the use case (EC2 or Lambda).
3. Add permissions (for example `AmazonS3ReadOnlyAccess`). Choose Next.
4. Expand **Set permissions boundary**, choose **Use a permissions boundary**, select `CapstoneBoundary`. Choose Next.
5. Name it following the pattern and add the tags.
6. Create role.

Do not use the "Create a new role" shortcut inside EC2 or Lambda wizards. Those roles skip the prefix and the boundary, and they will fail.

## 5. Launch with your role

- **EC2:** Launch instance, name `g6-<purpose>`, choose t2.micro or t3.micro, key pair `g6-key`, then under Advanced details choose your `capstone-g6-` role as the IAM instance profile.
- **Lambda:** Create function, name `g6-<purpose>`, choose Use an existing role, pick your `capstone-g6-` role.

## 6. Common errors

| Error mentions | Likely cause | Fix |
|---|---|---|
| not authorized to perform iam:CreateRole | Missing boundary or prefix | Name starts with `capstone-` and boundary is `CapstoneBoundary` |
| not authorized to perform iam:PassRole | Role name lacks `capstone-` | Pick or create a `capstone-` role |
| BucketAlreadyExists | S3 names are global | Add random digits |
| not authorized inside a service wizard | Used the "create new role" shortcut | Create the role in IAM first |

## 7. Clean up when finished

Stop or terminate EC2 instances, delete unused S3 buckets, Lambda functions and NAT gateways, then delete your `capstone-g6-` roles.
