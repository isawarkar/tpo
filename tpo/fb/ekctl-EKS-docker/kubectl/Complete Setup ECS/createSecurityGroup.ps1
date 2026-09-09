
param(
    [string]$VpcId = "",
    [string]$Description = "Security Group for FresherBuddy application"
)

$ErrorActionPreference = "Stop"

# ============================================================
# Configuration
# ============================================================



Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host " AWS Security Group Creation" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""

# ------------------------------------------------------------
# Set AWS Region
# ------------------------------------------------------------

Write-Host "Region: $Region" -ForegroundColor Yellow

aws configure set region $Region

# ------------------------------------------------------------
# Check AWS credentials
# ------------------------------------------------------------

Write-Host ""
Write-Host "Checking AWS credentials..." -ForegroundColor Yellow

aws sts get-caller-identity | Out-Null

if ($LASTEXITCODE -ne 0) {
    throw "AWS credentials are not configured or are invalid."
}

Write-Host "AWS credentials OK." -ForegroundColor Green

# ------------------------------------------------------------
# Get VPC ID if not supplied
# ------------------------------------------------------------

if ([string]::IsNullOrWhiteSpace($VpcId)) {

    Write-Host ""
    Write-Host "Finding default VPC..." -ForegroundColor Yellow

    $VpcId = aws ec2 describe-vpcs `
        --region $Region `
        --filters "Name=is-default,Values=true" `
        --query "Vpcs[0].VpcId" `
        --output text

    if ([string]::IsNullOrWhiteSpace($VpcId) -or $VpcId -eq "None") {
        throw "Default VPC was not found. Please provide -VpcId."
    }
}

Write-Host "VPC ID: $VpcId" -ForegroundColor Green

# ------------------------------------------------------------
# Check existing Security Group
# ------------------------------------------------------------

Write-Host ""
Write-Host "Checking existing Security Group..." -ForegroundColor Yellow

$ExistingSG = aws ec2 describe-security-groups `
    --region $Region `
    --filters `
        "Name=group-name,Values=$SecurityGroupName" `
        "Name=vpc-id,Values=$VpcId" `
    --query "SecurityGroups[0].GroupId" `
    --output text

if ($ExistingSG -and $ExistingSG -ne "None") {

    Write-Host ""
    Write-Host "Security Group already exists:" -ForegroundColor Yellow
    Write-Host "$SecurityGroupName : $ExistingSG" -ForegroundColor Yellow
    Write-Host ""

    $answer = Read-Host "Do you want to use the existing Security Group? (Y/N)"

    if ($answer -notmatch "^[Yy]$") {
        Write-Host "Cancelled." -ForegroundColor Red
        exit
    }

    $SecurityGroupId = $ExistingSG
}
else {

    # --------------------------------------------------------
    # Create Security Group
    # --------------------------------------------------------

    Write-Host ""
    Write-Host "Creating Security Group..." -ForegroundColor Yellow

    $SecurityGroupId = aws ec2 create-security-group `
        --region $Region `
        --group-name $SecurityGroupName `
        --description $Description `
        --vpc-id $VpcId `
        --query "GroupId" `
        --output text

    if ([string]::IsNullOrWhiteSpace($SecurityGroupId)) {
        throw "Failed to create Security Group."
    }

    Write-Host ""
    Write-Host "Security Group created successfully." -ForegroundColor Green
    Write-Host "Name : $SecurityGroupName" -ForegroundColor Green
    Write-Host "ID   : $SecurityGroupId" -ForegroundColor Green
}

# ------------------------------------------------------------
# Public inbound ports
# ------------------------------------------------------------

$Ports = @(
    80
    443
    22
    8080
    8081
    8082
    8761
)

Write-Host ""
Write-Host "Adding public inbound rules..." -ForegroundColor Cyan
Write-Host ""

foreach ($Port in $Ports) {

    Write-Host "Adding TCP port $Port ..." -ForegroundColor Yellow

    try {

        aws ec2 authorize-security-group-ingress `
            --region $Region `
            --group-id $SecurityGroupId `
            --ip-permissions "IpProtocol=tcp,FromPort=$Port,ToPort=$Port,IpRanges=[{CidrIp=0.0.0.0/0,Description='Allow TCP port $Port'}]" `
            | Out-Null

        if ($LASTEXITCODE -eq 0) {
            Write-Host "  Port $Port added." -ForegroundColor Green
        }
        else {
            Write-Host "  Port $Port could not be added." -ForegroundColor Red
        }

    }
    catch {

        Write-Host "  Port $Port may already exist." -ForegroundColor Yellow
    }
}

# ============================================================
# SELF-REFERENCING MYSQL RULE
# ECS -> RDS using the same Security Group
# ============================================================

Write-Host ""
Write-Host "Adding MySQL Security Group rule..." -ForegroundColor Cyan
Write-Host ""

Write-Host "Security Group : $SecurityGroupId" -ForegroundColor Yellow
Write-Host "Protocol       : TCP" -ForegroundColor Yellow
Write-Host "Port           : 3306" -ForegroundColor Yellow
Write-Host "Source SG      : $SecurityGroupId" -ForegroundColor Yellow

try {

    aws ec2 authorize-security-group-ingress `
        --region $Region `
        --group-id $SecurityGroupId `
        --protocol tcp `
        --port 3306 `
        --source-group $SecurityGroupId `
        | Out-Null

    if ($LASTEXITCODE -eq 0) {
        Write-Host ""
        Write-Host "MySQL Security Group rule added successfully." -ForegroundColor Green
    }
    else {
        Write-Host ""
        Write-Host "MySQL Security Group rule could not be added." -ForegroundColor Red
    }

}
catch {

    Write-Host ""
    Write-Host "MySQL Security Group rule may already exist." -ForegroundColor Yellow
}

# ------------------------------------------------------------
# Display final Security Group rules
# ------------------------------------------------------------

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host " Security Group Created / Updated" -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

Write-Host ""
Write-Host "Security Group Name : $SecurityGroupName" -ForegroundColor Green
Write-Host "Security Group ID   : $SecurityGroupId" -ForegroundColor Green
Write-Host "VPC ID              : $VpcId" -ForegroundColor Green
Write-Host "Region              : $Region" -ForegroundColor Green

Write-Host ""
Write-Host "Inbound Rules:" -ForegroundColor Cyan

aws ec2 describe-security-groups `
    --region $Region `
    --group-ids $SecurityGroupId `
    --query "SecurityGroups[0].IpPermissions" `
    --output table

Write-Host ""
Write-Host "Done." -ForegroundColor Green
Write-Host ""

