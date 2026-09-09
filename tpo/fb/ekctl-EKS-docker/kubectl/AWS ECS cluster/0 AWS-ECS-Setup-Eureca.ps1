param(
    [switch]$Force,
    [switch]$CleanupOnly,
    [switch]$DeployOnly
)

# ============================================================
# CONFIGURATION
# ============================================================

$clusterName = "EUREKA"
$taskName = "EUREKA_TASK"
$serviceName = "EUREKA_SERVICE"
$region = "us-east-1"
$awsAccountId = "356723301672"

$imageName = "$awsAccountId.dkr.ecr.$region.amazonaws.com/eureka"

$port = 8761

$ecsTaskExecutionRoleName = "ecsTaskExecutionRole"

$ApplicationLoadBalancerName = "EUREKA-LB"
$targetGroupName = "EUREKA-Target-Group"
$containerName = "EUREKA-Container"
$logGroupName = "/ecs/EUREKA-logGroup"

# ============================================================
# RUN MODE
# ============================================================
# $true  = Run standalone ECS Fargate task
# $false = Run ECS service behind ALB
#
# IMPORTANT:
# When $true, the task receives a public IP.
# When $false, ALB is created and ECS service is deployed.
# ============================================================

$flag = $true


# ============================================================
# HELPER FUNCTION
# ============================================================

function Try-AwsCommand {
    param (
        [scriptblock]$Command,
        [string]$ErrorMessage
    )

    try {
        & $Command

        if ($LASTEXITCODE -ne 0) {
            Write-Host "$ErrorMessage" -ForegroundColor Red
        }
    }
    catch {
        Write-Host "${ErrorMessage}: $_" -ForegroundColor Red
    }
}


# ============================================================
# DISPLAY CONFIGURATION
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "                 EUREKA AWS DEPLOYMENT" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "AWS Region              : $region"
Write-Host "AWS Account             : $awsAccountId"
Write-Host "ECS Cluster             : $clusterName"
Write-Host "ECS Task Definition     : $taskName"
Write-Host "ECS Service             : $serviceName"
Write-Host "Container               : $containerName"
Write-Host "Container Port           : $port"
Write-Host "ECR Image               : $imageName"
Write-Host "Execution Role          : $ecsTaskExecutionRoleName"
Write-Host "CloudWatch Log Group    : $logGroupName"
Write-Host ""

if ($flag) {
    Write-Host "Deployment mode         : Standalone Fargate Task" -ForegroundColor Green
}
else {
    Write-Host "Deployment mode         : ECS Service + Application Load Balancer" -ForegroundColor Green
}

Write-Host ""


# ============================================================
# CONFIRM CLEANUP
# ============================================================

if (-not $DeployOnly) {

    if (-not $Force) {

        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host "                    CLEANUP CONFIRMATION" -ForegroundColor Yellow
        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host ""
        Write-Host "WARNING: Existing AWS resources may be deleted." -ForegroundColor Red
        Write-Host ""
        Write-Host "The cleanup may delete:"
        Write-Host "  - ECS services"
        Write-Host "  - ECS running tasks"
        Write-Host "  - Target Group: $targetGroupName"
        Write-Host "  - Load Balancer: $ApplicationLoadBalancerName"
        Write-Host "  - CloudWatch Log Group: $logGroupName"
        Write-Host "  - ECS Cluster: $clusterName"
        Write-Host ""
        Write-Host "This action can cause service downtime." -ForegroundColor Red
        Write-Host ""

        $confirmation = Read-Host "Type 'yes' to continue with cleanup"

        if ($confirmation -ne "yes") {
            Write-Host ""
            Write-Host "Cleanup cancelled." -ForegroundColor Red
            exit
        }

        Write-Host ""
        Write-Host "Cleanup confirmed." -ForegroundColor Green
        Write-Host ""
    }
    else {
        Write-Host "Force mode enabled - cleanup confirmation skipped." -ForegroundColor Yellow
        Write-Host ""
    }
}


# ============================================================
# CLEANUP
# ============================================================

if (-not $DeployOnly) {

    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "                       CLEANUP START" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""

    # --------------------------------------------------------
    # ECS SERVICES
    # --------------------------------------------------------

    Write-Host "Checking ECS services..." -ForegroundColor Cyan

    $serviceArns = aws ecs list-services `
        --cluster $clusterName `
        --query "serviceArns[]" `
        --output text 2>$null

    if (
        -not [string]::IsNullOrWhiteSpace($serviceArns) `
        -and $serviceArns -ne "None"
    ) {

        $services = $serviceArns -split '\s+'

        foreach ($service in $services) {

            if (-not [string]::IsNullOrWhiteSpace($service)) {

                Write-Host "Scaling down service: $service" -ForegroundColor Yellow

                aws ecs update-service `
                    --cluster $clusterName `
                    --service $service `
                    --desired-count 0

                Write-Host "Deleting service: $service" -ForegroundColor Yellow

                aws ecs delete-service `
                    --cluster $clusterName `
                    --service $service `
                    --force

                Write-Host "Service deleted: $service" -ForegroundColor Green
            }
        }
    }
    else {
        Write-Host "No services found in cluster '$clusterName'." -ForegroundColor Gray
    }


    # --------------------------------------------------------
    # ECS TASKS
    # --------------------------------------------------------

    Write-Host ""
    Write-Host "Checking ECS tasks..." -ForegroundColor Cyan

    $taskArns = aws ecs list-tasks `
        --cluster $clusterName `
        --query "taskArns[]" `
        --output text 2>$null

    if (
        -not [string]::IsNullOrWhiteSpace($taskArns) `
        -and $taskArns -ne "None"
    ) {

        $taskList = $taskArns -split '\s+'

        foreach ($task in $taskList) {

            if (-not [string]::IsNullOrWhiteSpace($task)) {

                Write-Host "Stopping task: $task" -ForegroundColor Yellow

                aws ecs stop-task `
                    --cluster $clusterName `
                    --task $task

                Write-Host "Task stopped: $task" -ForegroundColor Green
            }
        }
    }
    else {
        Write-Host "No running tasks found in cluster '$clusterName'." -ForegroundColor Gray
    }


    # --------------------------------------------------------
    # TARGET GROUP
    # --------------------------------------------------------

    Write-Host ""
    Write-Host "Checking Target Group..." -ForegroundColor Cyan

    $tgArn = aws elbv2 describe-target-groups `
        --names $targetGroupName `
        --query "TargetGroups[0].TargetGroupArn" `
        --output text 2>$null

    if (
        -not [string]::IsNullOrWhiteSpace($tgArn) `
        -and $tgArn -ne "None"
    ) {

        Write-Host "Deleting Target Group: $targetGroupName" -ForegroundColor Yellow

        aws elbv2 delete-target-group `
            --target-group-arn $tgArn

        Write-Host "Target Group deleted." -ForegroundColor Green
    }
    else {
        Write-Host "Target Group '$targetGroupName' does not exist." -ForegroundColor Gray
    }


    # --------------------------------------------------------
    # LOAD BALANCER
    # --------------------------------------------------------

    Write-Host ""
    Write-Host "Checking Load Balancer..." -ForegroundColor Cyan

    $lbArn = aws elbv2 describe-load-balancers `
        --names $ApplicationLoadBalancerName `
        --query "LoadBalancers[0].LoadBalancerArn" `
        --output text 2>$null

    if (
        -not [string]::IsNullOrWhiteSpace($lbArn) `
        -and $lbArn -ne "None"
    ) {

        Write-Host "Deleting Load Balancer: $ApplicationLoadBalancerName" -ForegroundColor Yellow

        aws elbv2 delete-load-balancer `
            --load-balancer-arn $lbArn

        Write-Host "Load Balancer deletion requested." -ForegroundColor Green
    }
    else {
        Write-Host "Load Balancer '$ApplicationLoadBalancerName' does not exist." -ForegroundColor Gray
    }


    # --------------------------------------------------------
    # CLOUDWATCH LOG GROUP
    # --------------------------------------------------------

    Write-Host ""
    Write-Host "Checking CloudWatch Log Group..." -ForegroundColor Cyan

    $existingLog = aws logs describe-log-groups `
        --log-group-name-prefix $logGroupName `
        --query 'logGroups[0].logGroupName' `
        --output text 2>$null

    if (
        $existingLog -ne "None" `
        -and -not [string]::IsNullOrWhiteSpace($existingLog)
    ) {

        aws logs delete-log-group `
            --log-group-name $logGroupName

        Write-Host "Deleted existing log group: $logGroupName" -ForegroundColor Green
    }
    else {
        Write-Host "Log Group '$logGroupName' does not exist." -ForegroundColor Gray
    }


    # --------------------------------------------------------
    # WAIT FOR LOAD BALANCER DELETION
    # --------------------------------------------------------

    if (
        -not [string]::IsNullOrWhiteSpace($lbArn) `
        -and $lbArn -ne "None"
    ) {

        Write-Host ""
        Write-Host "Waiting for Load Balancer deletion..." -ForegroundColor Yellow

        for ($i = 1; $i -le 30; $i++) {

            $checkLb = aws elbv2 describe-load-balancers `
                --names $ApplicationLoadBalancerName `
                --query "LoadBalancers[0].LoadBalancerArn" `
                --output text 2>$null

            if (
                [string]::IsNullOrWhiteSpace($checkLb) `
                -or $checkLb -eq "None"
            ) {
                Write-Host "Load Balancer deleted successfully." -ForegroundColor Green
                break
            }

            Write-Host "Waiting... $i/30"
            Start-Sleep -Seconds 5
        }
    }


    # --------------------------------------------------------
    # ECS CLUSTER
    # --------------------------------------------------------

    Write-Host ""
    Write-Host "Deleting ECS Cluster: $clusterName" -ForegroundColor Yellow

    aws ecs delete-cluster `
        --cluster $clusterName `
        2>$null

    Write-Host "ECS cluster deletion completed/requested." -ForegroundColor Green

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "                       CLEANUP COMPLETE" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""
}


# ============================================================
# INSTALL / DEPLOY
# ============================================================

if (-not $CleanupOnly) {

    # --------------------------------------------------------
    # SECOND CONFIRMATION
    # --------------------------------------------------------

    if (-not $Force) {

        Write-Host ""
        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host "                INSTALL / DEPLOY CONFIRMATION" -ForegroundColor Yellow
        Write-Host "============================================================" -ForegroundColor Yellow
        Write-Host ""

        Write-Host "Cleanup phase has completed." -ForegroundColor Green
        Write-Host ""
        Write-Host "The installation/deployment will now create/configure:"
        Write-Host ""
        Write-Host "  IAM Role:"
        Write-Host "      $ecsTaskExecutionRoleName"
        Write-Host ""
        Write-Host "  ECS Cluster:"
        Write-Host "      $clusterName"
        Write-Host ""
        Write-Host "  CloudWatch Log Group:"
        Write-Host "      $logGroupName"
        Write-Host ""
        Write-Host "  ECS Task Definition:"
        Write-Host "      $taskName"
        Write-Host ""
        Write-Host "  ECR Image:"
        Write-Host "      $imageName"
        Write-Host ""
        Write-Host "  Container:"
        Write-Host "      $containerName"
        Write-Host ""
        Write-Host "  Container Port:"
        Write-Host "      $port"
        Write-Host ""
        Write-Host "  AWS Region:"
        Write-Host "      $region"
        Write-Host ""

        if ($flag) {
            Write-Host "  Deployment:"
            Write-Host "      Standalone Fargate Task"
            Write-Host "      Public IP will be assigned"
        }
        else {
            Write-Host "  Deployment:"
            Write-Host "      ECS Service + Application Load Balancer"
        }

        Write-Host ""
        Write-Host "WARNING: AWS resources will now be created." -ForegroundColor Yellow
        Write-Host ""

        $installConfirmation = Read-Host "Type 'yes' to start installation/deployment"

        if ($installConfirmation -ne "yes") {

            Write-Host ""
            Write-Host "Installation/deployment cancelled." -ForegroundColor Red
            exit
        }

        Write-Host ""
        Write-Host "Installation/deployment confirmed." -ForegroundColor Green
        Write-Host ""

    }
    else {

        Write-Host "Force mode enabled - installation confirmation skipped." -ForegroundColor Yellow
        Write-Host ""
    }


    # ========================================================
    # ENSURE ECS EXECUTION ROLE
    # ========================================================

    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "                  CONFIGURING IAM ROLE" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""

    $roleArn = aws iam get-role `
        --role-name $ecsTaskExecutionRoleName `
        --query "Role.Arn" `
        --output text 2>$null

    if (
        -not [string]::IsNullOrWhiteSpace($roleArn) `
        -and $roleArn -ne "None"
    ) {

        Write-Host "Role $ecsTaskExecutionRoleName exists." -ForegroundColor Green

    }
    else {

        Write-Host "Creating ECS Task Execution Role..." -ForegroundColor Yellow

        # ----------------------------------------------------
        # TRUST POLICY
        # ----------------------------------------------------

        $ecsTrustPolicy = @"
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": {
        "Service": "ecs-tasks.amazonaws.com"
      },
      "Action": "sts:AssumeRole"
    }
  ]
}
"@

        $trustFile = "$env:TEMP\ecs-trust-policy.json"

        $ecsTrustPolicy | Out-File `
            -Encoding ASCII `
            -FilePath $trustFile

        aws iam create-role `
            --role-name $ecsTaskExecutionRoleName `
            --assume-role-policy-document "file://$trustFile"

        # ----------------------------------------------------
        # ECS TASK EXECUTION POLICY
        # ----------------------------------------------------

        aws iam attach-role-policy `
            --role-name $ecsTaskExecutionRoleName `
            --policy-arn arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy

        # ----------------------------------------------------
        # S3 FULL ACCESS
        # ----------------------------------------------------

        aws iam attach-role-policy `
            --role-name $ecsTaskExecutionRoleName `
            --policy-arn arn:aws:iam::aws:policy/AmazonS3FullAccess

        Write-Host "Managed policies attached." -ForegroundColor Green
    }


    # ========================================================
    # ECS LOG + SECRETS POLICY
    # ========================================================

    Write-Host ""
    Write-Host "Configuring CloudWatch and Secrets Manager permissions..." -ForegroundColor Cyan

    $ecsLogPolicy = @"
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "logs:CreateLogStream",
        "logs:PutLogEvents"
      ],
      "Resource": "*"
    },
    {
      "Effect": "Allow",
      "Action": [
        "secretsmanager:GetSecretValue"
      ],
      "Resource": [
        "arn:aws:secretsmanager:us-east-1:356723301672:secret:eureka/aws-credentials-*",
        "arn:aws:secretsmanager:*:*:secret:fresher-buddy/rds/mysql*"
      ]
    }
  ]
}
"@

    $logPolicyFile = "$env:TEMP\ecs-log-policy.json"

    $ecsLogPolicy | Out-File `
        -Encoding ASCII `
        -FilePath $logPolicyFile

    aws iam put-role-policy `
        --role-name $ecsTaskExecutionRoleName `
        --policy-name "MyEcsTaskLoggingPolicy" `
        --policy-document "file://$logPolicyFile"

    # --------------------------------------------------------
    # SECRETS MANAGER POLICY
    # --------------------------------------------------------

    $secretsPolicy = @"
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": [
        "secretsmanager:GetSecretValue"
      ],
      "Resource": [
        "arn:aws:secretsmanager:us-east-1:356723301672:secret:eureka/aws-credentials-*",
        "arn:aws:secretsmanager:*:*:secret:fresher-buddy/rds/mysql*"
      ]
    }
  ]
}
"@

    $secretsPolicyFile = "$env:TEMP\ecs-secrets-policy.json"

    $secretsPolicy | Out-File `
        -Encoding ASCII `
        -FilePath $secretsPolicyFile

    aws iam put-role-policy `
        --role-name $ecsTaskExecutionRoleName `
        --policy-name "EurekaSecretsManagerAccess" `
        --policy-document "file://$secretsPolicyFile"

    Write-Host "IAM policies configured successfully." -ForegroundColor Green


    # ========================================================
    # RECREATE ECS CLUSTER
    # ========================================================

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "                  CREATING ECS CLUSTER" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""

    aws ecs create-cluster `
        --cluster-name $clusterName

    Write-Host "ECS Cluster created: $clusterName" -ForegroundColor Green


    # ========================================================
    # CREATE CLOUDWATCH LOG GROUP
    # ========================================================

    aws logs create-log-group `
        --log-group-name $logGroupName 2>$null

    Write-Host "Log Group created: $logGroupName" -ForegroundColor Green


    # ========================================================
    # GET EUREKA SECRET
    # ========================================================

    Write-Host ""
    Write-Host "Getting AWS credentials secret ARN..." -ForegroundColor Cyan

    $secretArn = aws secretsmanager describe-secret `
        --secret-id "eureka/aws-credentials" `
        --query "ARN" `
        --output text

    if (
        [string]::IsNullOrWhiteSpace($secretArn) `
        -or $secretArn -eq "None"
    ) {

        Write-Host ""
        Write-Host "ERROR: Secret 'eureka/aws-credentials' was not found." -ForegroundColor Red
        Write-Host ""
        exit 1
    }

    Write-Host "Secret ARN: $secretArn" -ForegroundColor Green


    # ========================================================
    # CONTAINER DEFINITION
    # ========================================================

    $containerDef = @"
[
  {
    "name": "$containerName",
    "image": "$imageName",
    "essential": true,

    "secrets": [
      {
        "name": "AWS_ACCESS_KEY",
        "valueFrom": "${secretArn}:accessKey::"
      },
      {
        "name": "AWS_SECRET_KEY",
        "valueFrom": "${secretArn}:secretKey::"
      }
    ],

    "logConfiguration": {
      "logDriver": "awslogs",
      "options": {
        "awslogs-group": "$logGroupName",
        "awslogs-region": "$region",
        "awslogs-stream-prefix": "ecs"
      }
    },

    "portMappings": [
      {
        "containerPort": $port,
        "protocol": "tcp"
      }
    ]
  }
]
"@


    # ========================================================
    # NETWORK CONFIGURATION
    # ========================================================

    Write-Host ""
    Write-Host "Getting default subnets and security group..." -ForegroundColor Cyan

    $subnet1 = aws ec2 describe-subnets `
        --filters "Name=default-for-az,Values=true" `
        --query "Subnets[0].SubnetId" `
        --output text

    $subnet2 = aws ec2 describe-subnets `
        --filters "Name=default-for-az,Values=true" `
        --query "Subnets[1].SubnetId" `
        --output text

$vpcId = aws ec2 describe-vpcs `
    --filters "Name=isDefault,Values=true" `
    --query "Vpcs[0].VpcId" `
    --output text
	
	$sg = aws ec2 describe-security-groups `
    --filters `
        "Name=group-name,Values=$securityGroupName" `
        "Name=vpc-id,Values=$vpcId" `
    --query "SecurityGroups[0].GroupId" `
    --output text



    Write-Host "Subnet 1: $subnet1"
    Write-Host "Subnet 2: $subnet2"
    Write-Host "Security Group: $sg"

    if (
        [string]::IsNullOrWhiteSpace($subnet1) `
        -or $subnet1 -eq "None" `
        -or [string]::IsNullOrWhiteSpace($subnet2) `
        -or $subnet2 -eq "None" `
        -or [string]::IsNullOrWhiteSpace($sg) `
        -or $sg -eq "None"
    ) {

        Write-Host ""
        Write-Host "Missing required network resources." -ForegroundColor Red
        Write-Host "Required: two default subnets and default security group." -ForegroundColor Red
        exit 1
    }


    # ========================================================
    # GET IAM ROLE ARN
    # ========================================================

    $ecsTaskExecutionRoleArn = aws iam get-role `
        --role-name $ecsTaskExecutionRoleName `
        --query "Role.Arn" `
        --output text

    if (
        [string]::IsNullOrWhiteSpace($ecsTaskExecutionRoleArn) `
        -or $ecsTaskExecutionRoleArn -eq "None"
    ) {

        Write-Host "Unable to retrieve ECS execution role ARN." -ForegroundColor Red
        exit 1
    }


    # ========================================================
    # REGISTER ECS TASK DEFINITION
    # ========================================================

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "                REGISTERING TASK DEFINITION" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""

    $taskDefArn = aws ecs register-task-definition `
        --family $taskName `
        --requires-compatibilities FARGATE `
        --network-mode awsvpc `
        --cpu "256" `
        --memory "512" `
        --execution-role-arn $ecsTaskExecutionRoleArn `
        --task-role-arn $ecsTaskExecutionRoleArn `
        --container-definitions $containerDef `
        --query "taskDefinition.taskDefinitionArn" `
        --output text

    if (
        [string]::IsNullOrWhiteSpace($taskDefArn) `
        -or $taskDefArn -eq "None"
    ) {

        Write-Host "Failed to register ECS task definition." -ForegroundColor Red
        exit 1
    }

    Write-Host "Task definition registered:" -ForegroundColor Green
    Write-Host $taskDefArn


    # ========================================================
    # STANDALONE FARGATE TASK
    # ========================================================

    if ($flag) {

        Write-Host ""
        Write-Host "============================================================" -ForegroundColor Cyan
        Write-Host "                 STARTING EUREKA TASK" -ForegroundColor Cyan
        Write-Host "============================================================" -ForegroundColor Cyan
        Write-Host ""

        $taskArn = aws ecs run-task `
            --cluster $clusterName `
            --task-definition $taskName `
            --launch-type FARGATE `
            --enable-execute-command `
            --network-configuration "awsvpcConfiguration={subnets=[$subnet1,$subnet2],securityGroups=[$sg],assignPublicIp='ENABLED'}" `
            --query "tasks[0].taskArn" `
            --output text

        if (
            -not [string]::IsNullOrWhiteSpace($taskArn) `
            -and $taskArn -ne "None"
        ) {

            Write-Host ""
            Write-Host "Task started successfully:" -ForegroundColor Green
            Write-Host $taskArn
            Write-Host ""

            # ------------------------------------------------
            # WAIT FOR TASK NETWORKING
            # ------------------------------------------------

            Write-Host "Waiting for task networking to initialize..." -ForegroundColor Yellow

            Start-Sleep -Seconds 30


            # ------------------------------------------------
            # GET ENI
            # ------------------------------------------------

            Write-Host "Getting task ENI..." -ForegroundColor Cyan

            $eniId = aws ecs describe-tasks `
                --cluster $clusterName `
                --tasks $taskArn `
                --query "tasks[0].attachments[0].details[?name=='networkInterfaceId'].value" `
                --output text

            if (
                -not [string]::IsNullOrWhiteSpace($eniId) `
                -and $eniId -ne "None"
            ) {

                Write-Host "ENI ID: $eniId" -ForegroundColor Green


                # --------------------------------------------
                # GET PUBLIC IP
                # --------------------------------------------

                Write-Host "Getting Public IP..." -ForegroundColor Cyan

                $publicIp = aws ec2 describe-network-interfaces `
                    --network-interface-ids $eniId `
                    --query "NetworkInterfaces[0].Association.PublicIp" `
                    --output text

                if (
                    -not [string]::IsNullOrWhiteSpace($publicIp) `
                    -and $publicIp -ne "None"
                ) {

                    Write-Host ""
                    Write-Host "============================================================" -ForegroundColor Green
                    Write-Host "                  EUREKA TASK READY" -ForegroundColor Green
                    Write-Host "============================================================" -ForegroundColor Green
                    Write-Host ""
                    Write-Host "Public IP : $publicIp" -ForegroundColor Green
                    Write-Host "Port      : $port" -ForegroundColor Green
                    Write-Host "URL       : http://${publicIp}:${port}" -ForegroundColor Green
                    Write-Host ""


                    # ----------------------------------------
                    # WINDOWS POPUP
                    # ----------------------------------------

                    Add-Type -AssemblyName System.Windows.Forms

                    [System.Windows.Forms.MessageBox]::Show(
                        "🚀 Task Public IP: $publicIp`n`nPlease update IP in all application.yaml files.`n`nIt will be updated automatically. Please check.",
                        "Task IP Info",
                        [System.Windows.Forms.MessageBoxButtons]::OK,
                        [System.Windows.Forms.MessageBoxIcon]::Information
                    )


                    # ----------------------------------------
                    # UPDATE EUREKA CONFIGURATION
                    # ----------------------------------------

                    Write-Host ""
                    Write-Host "Updating Eureka configuration files..." -ForegroundColor Cyan

                    & .\Update-EurekaDefaultZone.ps1 `
                        -RootFolder "D:\latestworks\tpo\fb" `
                        -NewEurekaHost "$publicIp"

                    & .\Update-EurekaDefaultZone.ps1 `
                        -RootFolder "D:\latestworks\tpo\exam" `
                        -NewEurekaHost "$publicIp"

                    & .\Update-EurekaDefaultZone.ps1 `
                        -RootFolder "D:\latestworks\tpo\student" `
                        -NewEurekaHost "$publicIp"

                    Write-Host ""
                    Write-Host "Eureka configuration update completed." -ForegroundColor Green
                    Write-Host ""
                    Write-Host "Access your Eureka application at:" -ForegroundColor Cyan
                    Write-Host "http://${publicIp}:${port}" -ForegroundColor Green
                    Write-Host ""
                }
                else {

                    Write-Host ""
                    Write-Host "Public IP not assigned yet." -ForegroundColor Red
                    Write-Host "You can check the ENI later:" -ForegroundColor Yellow
                    Write-Host $eniId
                }
            }
            else {

                Write-Host ""
                Write-Host "Failed to retrieve ENI ID for the task." -ForegroundColor Red
            }

        }
        else {

            Write-Host ""
            Write-Host "Task failed to start." -ForegroundColor Red
            exit 1
        }
    }


    # ========================================================
    # ECS SERVICE + ALB
    # ========================================================

    else {

        Write-Host ""
        Write-Host "============================================================" -ForegroundColor Cyan
        Write-Host "              CREATING APPLICATION LOAD BALANCER" -ForegroundColor Cyan
        Write-Host "============================================================" -ForegroundColor Cyan
        Write-Host ""

        # ----------------------------------------------------
        # CREATE ALB
        # ----------------------------------------------------

        $albArn = aws elbv2 create-load-balancer `
            --name $ApplicationLoadBalancerName `
            --subnets $subnet1 $subnet2 `
            --security-groups $sg `
            --scheme internet-facing `
            --type application `
            --ip-address-type ipv4 `
            --query "LoadBalancers[0].LoadBalancerArn" `
            --output text

        if (
            [string]::IsNullOrWhiteSpace($albArn) `
            -or $albArn -eq "None"
        ) {

            Write-Host "Failed to create Application Load Balancer." -ForegroundColor Red
            exit 1
        }

        Write-Host "ALB created: $albArn" -ForegroundColor Green


        # ----------------------------------------------------
        # GET VPC
        # ----------------------------------------------------

        $vpcId = aws ec2 describe-vpcs `
            --filters "Name=isDefault,Values=true" `
            --query "Vpcs[0].VpcId" `
            --output text

        if (
            [string]::IsNullOrWhiteSpace($vpcId) `
            -or $vpcId -eq "None"
        ) {

            Write-Host "Default VPC not found." -ForegroundColor Red
            exit 1
        }

        Write-Host "VPC ID: $vpcId" -ForegroundColor Green


        # ----------------------------------------------------
        # CREATE TARGET GROUP
        # ----------------------------------------------------

        $targetGroupArn = aws elbv2 create-target-group `
            --name $targetGroupName `
            --protocol HTTP `
            --port 80 `
            --vpc-id $vpcId `
            --target-type ip `
            --query "TargetGroups[0].TargetGroupArn" `
            --output text

        if (
            [string]::IsNullOrWhiteSpace($targetGroupArn) `
            -or $targetGroupArn -eq "None"
        ) {

            Write-Host "Failed to create Target Group." -ForegroundColor Red
            exit 1
        }

        Write-Host "Target Group created: $targetGroupArn" -ForegroundColor Green


        # ----------------------------------------------------
        # CREATE LISTENER
        # ----------------------------------------------------

        aws elbv2 create-listener `
            --load-balancer-arn $albArn `
            --protocol HTTP `
            --port 80 `
            --default-actions "Type=forward,TargetGroupArn=$targetGroupArn"

        Write-Host "ALB listener created." -ForegroundColor Green


        # ----------------------------------------------------
        # CREATE ECS SERVICE
        # ----------------------------------------------------

        Write-Host ""
        Write-Host "Creating ECS service..." -ForegroundColor Cyan

        aws ecs create-service `
            --cluster $clusterName `
            --service-name $serviceName `
            --task-definition $taskName `
            --desired-count 1 `
            --launch-type FARGATE `
            --network-configuration "awsvpcConfiguration={subnets=[$subnet1,$subnet2],securityGroups=[$sg],assignPublicIp='ENABLED'}" `
            --load-balancers "targetGroupArn=$targetGroupArn,containerName=$containerName,containerPort=$port"

        Write-Host "ECS service created." -ForegroundColor Green


        # ----------------------------------------------------
        # WAIT FOR SERVICE
        # ----------------------------------------------------

        Write-Host ""
        Write-Host "Waiting for ECS service to stabilize..." -ForegroundColor Yellow

        aws ecs wait services-stable `
            --cluster $clusterName `
            --services $serviceName

        Write-Host "ECS service is stable." -ForegroundColor Green


        # ----------------------------------------------------
        # WAIT FOR ALB
        # ----------------------------------------------------

        Write-Host ""
        Write-Host "Waiting for Load Balancer..." -ForegroundColor Yellow

        Start-Sleep -Seconds 30


        # ----------------------------------------------------
        # GET ALB DNS
        # ----------------------------------------------------

        $albDns = aws elbv2 describe-load-balancers `
            --names $ApplicationLoadBalancerName `
            --query "LoadBalancers[0].DNSName" `
            --output text

        Write-Host ""
        Write-Host "============================================================" -ForegroundColor Green
        Write-Host "                   EUREKA DEPLOYED" -ForegroundColor Green
        Write-Host "============================================================" -ForegroundColor Green
        Write-Host ""
        Write-Host "ALB DNS:" -ForegroundColor Cyan
        Write-Host $albDns -ForegroundColor Green
        Write-Host ""
        Write-Host "Application URL:" -ForegroundColor Cyan
        Write-Host "http://$albDns" -ForegroundColor Green
        Write-Host ""
    }
}


# ============================================================
# FINAL MESSAGE
# ============================================================

if ($CleanupOnly) {

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Green
    Write-Host "                 CLEANUP ONLY COMPLETED" -ForegroundColor Green
    Write-Host "============================================================" -ForegroundColor Green
    Write-Host ""
}
else {

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Green
    Write-Host "              EUREKA DEPLOYMENT COMPLETED" -ForegroundColor Green
    Write-Host "============================================================" -ForegroundColor Green
    Write-Host ""
}