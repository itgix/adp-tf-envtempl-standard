##########################
#IRSA for RDS IAM Auth   #
##########################
module "rds_iam_auth" {

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  count   = var.rds_iam_irsa ? 1 : 0
  version = "5.34.0"

  assume_role_condition_test = "StringLike"
  create_role                = true
  role_name                  = "rds-iam-auth-${local.eks_name}"
  role_policy_arns = {
    rds_iam_auth_policy = aws_iam_policy.rds_iam_auth.arn
    policy_sqs          = "arn:aws:iam::aws:policy/AmazonSQSFullAccess"
    policy_sqs          = "arn:aws:iam::aws:policy/AmazonSQSFullAccess"
    policy_kmspw        = "arn:aws:iam::aws:policy/AWSKeyManagementServicePowerUser"
  }
  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["*:*"]
    }
  }
}



resource "aws_iam_policy" "rds_iam_auth" {

  name_prefix = "rds_iam_auth"
  description = "Policy for ServiceAccounts allowing RDS_IAM access for cluster ${local.eks_name}"
  policy      = <<EOT
{
    "Statement": [
        {
            "Action": [
                "rds-db:connect",
                "rds-db:*"
            ],
            "Effect": "Allow",
            "Resource": "arn:aws:rds-db:${var.region}:${var.aws_account_id}:dbuser:*/*",
            "Sid": "AllowRDSiamAccess"
        }
    ],
    "Version": "2012-10-17"
}
EOT
}


##########################
#IRSA for ITGix ADP agent   #
##########################
module "irsa_itgix_adp_agent" {

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "5.34.0"

  assume_role_condition_test = "StringLike"
  create_role                = true
  role_name                  = "irsa-itgix-adp-${local.eks_name}"
  role_policy_arns = {
    itgix_adp_agent_policy = aws_iam_policy.irsa_itgix_adp_agent.arn
  }
  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["*:*"]
    }
  }
}

resource "aws_iam_policy" "irsa_itgix_adp_agent" {

  name_prefix = "irsa_itgix_adp_agent"
  description = "Policy for ServiceAccounts allowing calls to AWS metering API for cluster ${local.eks_name}"
  policy      = <<EOT
{
    "Statement": [
        {
            "Action": [
                "aws-marketplace:RegisterUsage",
                "aws-marketplace:MeterUsage"
            ],
            "Effect": "Allow",
            "Resource": "*"
        }
    ],
    "Version": "2012-10-17"
}
EOT
}

#############################################
#IRSA for fluent-bit access to cloudwatch   #
#############################################
module "irsa_fluentbit_cloudwatch" {

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "5.34.0"

  assume_role_condition_test = "StringLike"
  create_role                = true
  role_name                  = "irsa-fluentbit-cloudwatch-${local.eks_name}"
  role_policy_arns = {
    aws_managed_policy = "arn:aws:iam::aws:policy/service-role/AWSAppSyncPushToCloudWatchLogs"
  }
  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["fluent-bit:fluent-bit"]
    }
  }
}

#############################################
#IRSA for Karpenter                         #
#############################################
moved {
  from = aws_iam_policy.irsa_karpenter
  to   = aws_iam_policy.irsa_karpenter[0]
}

resource "aws_iam_policy" "irsa_karpenter" {
  count = local.classic_karpenter_enabled ? 1 : 0

  name_prefix = "irsa_karpenter"
  description = "Policy for Karpenter ServiceAccounts for cluster ${local.eks_name}"
  policy      = <<EOT
{
    "Statement": [
        {
            "Action": [
                "pricing:GetProducts",
                "ec2:DescribeSubnets",
                "ec2:DescribeSpotPriceHistory",
                "ec2:DescribeSecurityGroups",
                "ec2:DescribeLaunchTemplates",
                "ec2:DescribeInstances",
                "ec2:DescribeInstanceTypes",
                "ec2:DescribeInstanceTypeOfferings",
                "ec2:DescribeImages",
                "ec2:DescribeAvailabilityZones",
                "ec2:DescribeCapacityReservations",
                "ec2:CreateTags",
                "ec2:CreateLaunchTemplate",
                "ec2:CreateFleet",
                "ec2:DescribeInstanceStatus",
                "ec2:DescribePlacementGroups",
                "arc-zonal-shift:GetManagedResource"
            ],
            "Effect": "Allow",
            "Resource": "*"
        },
        {
            "Action": [
                "ec2:TerminateInstances",
                "ec2:DeleteLaunchTemplate"
            ],
            "Condition": {
                "StringEquals": {
                    "ec2:ResourceTag/karpenter.sh/discovery": "${local.eks_name}"
                }
            },
            "Effect": "Allow",
            "Resource": "*"
        },
        {
            "Action": "ec2:RunInstances",
            "Condition": {
                "StringEquals": {
                    "ec2:ResourceTag/karpenter.sh/discovery": "${local.eks_name}"
                }
            },
            "Effect": "Allow",
            "Resource": "arn:aws:ec2:*:${var.aws_account_id}:launch-template/*"
        },
        {
            "Action": "ec2:RunInstances",
            "Effect": "Allow",
            "Resource": [
                "arn:aws:ec2:*::snapshot/*",
                "arn:aws:ec2:*::image/*",
                "arn:aws:ec2:*:*:volume/*",
                "arn:aws:ec2:*:*:subnet/*",
                "arn:aws:ec2:*:*:spot-instances-request/*",
                "arn:aws:ec2:*:*:security-group/*",
                "arn:aws:ec2:*:*:network-interface/*",
                "arn:aws:ec2:*:*:instance/*",
                "arn:aws:ec2:*:*:capacity-reservation/*",
                "arn:aws:ec2:*:*:placement-group/*"
            ]
        },
        {
            "Action": "ssm:GetParameter",
            "Effect": "Allow",
            "Resource": "arn:aws:ssm:*:*:parameter/aws/service/*"
        },
        {
            "Action": "eks:DescribeCluster",
            "Effect": "Allow",
            "Resource": "arn:aws:eks:*:${var.aws_account_id}:cluster/${local.eks_name}"
        },
        {
            "Action": "iam:PassRole",
            "Effect": "Allow",
            "Resource": "arn:aws:iam::${var.aws_account_id}:role/${local.eks_name}-*"
        },
        {
            "Action": [
                "sqs:ReceiveMessage",
                "sqs:GetQueueUrl",
                "sqs:GetQueueAttributes",
                "sqs:DeleteMessage"
            ],
            "Effect": "Allow",
            "Resource": "arn:aws:sqs:${var.region}:${var.aws_account_id}:queue-${var.region}-${var.environment}-karpenter"
        },
        {
            "Action": [
                "iam:TagInstanceProfile",
                "iam:RemoveRoleFromInstanceProfile",
                "iam:GetInstanceProfile",
                "iam:DeleteInstanceProfile",
                "iam:CreateInstanceProfile",
                "iam:ListInstanceProfiles",
                "iam:AddRoleToInstanceProfile"
            ],
            "Effect": "Allow",
            "Resource": "*"
        }
    ],
    "Version": "2012-10-17"
}
EOT
}

moved {
  from = module.irsa_karpenter
  to   = module.irsa_karpenter[0]
}

module "irsa_karpenter" {
  count = local.classic_karpenter_enabled ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "5.34.0"

  assume_role_condition_test = "StringEquals"
  create_role                = true
  role_name                  = "KarpenterIRSA-${local.eks_name}"
  role_policy_arns = {
    itgix_adp_agent_policy = aws_iam_policy.irsa_karpenter[0].arn
  }
  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["${local.karpenter_namespace}:karpenter"]
    }
  }
}

##########################
#IRSA for AI Bedrock   #
##########################
module "irsa_ai_bedrock" {
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "5.34.0"

  assume_role_condition_test = "StringLike"
  create_role                = true
  role_name                  = "ai-bedrock-${local.eks_name}"
  role_policy_arns = {
    aws_managed_policy            = "arn:aws:iam::aws:policy/AmazonBedrockFullAccess",
    irsa_ai_bedrock_custom_policy = aws_iam_policy.irsa_ai_bedrock_custom.arn
    irsa_ai_bedrock_s3_policy     = aws_iam_policy.irsa_ai_bedrock_s3.arn

  }
  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["*:*"]
    }
  }
}
resource "aws_iam_policy" "irsa_ai_bedrock_custom" {
  name_prefix = "irsa_ai_bedrock_custom"
  description = "Policy for ServiceAccounts allowing invoking bedrock model"
  policy      = <<EOT
  {
    "Statement": [
        {
             "Action": [
                "bedrock:InvokeModel",
                "bedrock:InvokeModelWithResponseStream"
            ],
            "Effect": "Allow",
            "Resource": "arn:aws:bedrock:${var.region}:${var.aws_account_id}:*/*"
        }
    ],
    "Version": "2012-10-17"
  }
 EOT
}
resource "aws_iam_policy" "irsa_ai_bedrock_s3" {
  name_prefix = "irsa_ai_bedrock_s3"
  description = "Policy for ServiceAccounts allowing S3 bucket access"
  policy      = <<EOT
  {
    "Statement": [
		{
			"Effect": "Allow",
			"Action": [
				"s3:ListBucket"
			],
			"Resource": "arn:aws:s3:::*"
		},
		{
			"Effect": "Allow",
			"Action": [
				"s3:GetObject",
				"s3:PutObject"
			],
			"Resource": "arn:aws:s3:::*/*"
		}
	],
    "Version": "2012-10-17"
  }
 EOT  

}
##########################
#IRSA for S3 bucket   #
##########################
module "s3_bucket_irsa_role" {

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "5.34.0"

  assume_role_condition_test = "StringLike"
  create_role                = true
  role_name                  = "s3-bucket-${local.eks_name}"
  role_policy_arns = {
    aws_managed_policy = "arn:aws:iam::aws:policy/AmazonS3FullAccess"
  }
  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["*:*"]
    }
  }
}


##########################
#IRSA for KEDA           #
##########################
module "irsa_keda" {
  count = var.enable_keda ? 1 : 0

  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts-eks"
  version = "5.34.0"

  assume_role_condition_test = "StringEquals"
  create_role                = true
  role_name                  = "irsa-keda-${local.eks_name}"
  role_policy_arns = {
    keda_policy = aws_iam_policy.irsa_keda[0].arn
  }
  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["keda:keda-operator"]
    }
  }
}

resource "aws_iam_policy" "irsa_keda" {
  count = var.enable_keda ? 1 : 0

  name_prefix = "irsa_keda"
  description = "Policy for KEDA to read CloudWatch metrics and SQS queue attributes for cluster ${local.eks_name}"
  policy      = <<EOT
{
    "Statement": [
        {
            "Action": [
                "cloudwatch:GetMetricData",
                "cloudwatch:GetMetricStatistics",
                "cloudwatch:ListMetrics",
                "cloudwatch:DescribeAlarms"
            ],
            "Effect": "Allow",
            "Resource": "*",
            "Sid": "AllowCloudWatchMetrics"
        },
        {
            "Action": [
                "sqs:GetQueueAttributes",
                "sqs:GetQueueUrl",
                "sqs:ListQueues",
                "sqs:ListQueueTags"
            ],
            "Effect": "Allow",
            "Resource": "arn:aws:sqs:${var.region}:${var.aws_account_id}:*",
            "Sid": "AllowSQSRead"
        }
    ],
    "Version": "2012-10-17"
}
EOT
}

##########################
#IRSA for MSK IAM Auth   #
##########################
data "aws_iam_policy_document" "msk_superuser_admin" {
  count = var.msk_superuser_irsa ? 1 : 0

  statement {
    sid    = "MSKACLAdministration"
    effect = "Allow"

    actions = [
      "kafka-cluster:Connect",
      "kafka-cluster:DescribeCluster",
      "kafka-cluster:AlterCluster",
      "kafka-cluster:DescribeTopic",
      "kafka-cluster:CreateTopic",
      "kafka-cluster:AlterTopic",
      "kafka-cluster:DeleteTopic",
      "kafka-cluster:DescribeGroup",
      "kafka-cluster:AlterGroup",
      "kafka-cluster:DescribeTransactionalId",
      "kafka-cluster:AlterTransactionalId",
      "kafka-cluster:WriteData",
      "kafka-cluster:ReadData",
      "kafka-cluster:DescribeClusterDynamicConfiguration",
      "kafka-cluster:AlterClusterDynamicConfiguration"
    ]

    resources = [
      local.msk_cluster_arn,
      "${local.msk_cluster_arn}/*"
    ]
  }
}

resource "aws_iam_policy" "msk_superuser_admin" {
  count       = var.msk_superuser_irsa ? 1 : 0
  name        = "${local.msk_name}-msk-superuser-admin"
  description = "IAM permissions for MSK Kafka Superuser administration"
  policy      = data.aws_iam_policy_document.msk_superuser_admin[0].json
}


module "kafka_superuser_irsa" {
  count   = var.msk_superuser_irsa ? 1 : 0
  source  = "terraform-aws-modules/iam/aws//modules/iam-role-for-service-accounts"
  version = "~> 6.0"

  name = "${local.msk_name}-msk-su"

  oidc_providers = {
    main = {
      provider_arn               = module.eks[0].oidc_provider_arn
      namespace_service_accounts = ["*:*"]
      trust_condition_test       = "StringLike"
    }
  }

  policies = {
    msk_superuser_admin = aws_iam_policy.msk_superuser_admin[0].arn
  }
}
