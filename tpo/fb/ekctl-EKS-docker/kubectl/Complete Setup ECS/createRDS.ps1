# ============================================================
# Fresher Buddy - AWS RDS MySQL Setup
# ============================================================

Clear-Host

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " Fresher Buddy - AWS RDS MySQL Setup" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""


# ============================================================
# 1. CONFIGURATION
# ============================================================

$Region = "us-east-1"

$RdsIdentifier = "fresher-buddy-new"

$DbInstanceClass = "db.t3.micro"

$Engine = "mysql"

$MasterUsername = "root"

# ============================================================
# RDS MASTER PASSWORD
# ============================================================

$MasterPassword = "TeeJarDni1984"

$AllocatedStorage = 20

$DBName = "fb"

# Free Tier compatible
$BackupRetentionPeriod = 0

$AvailabilityZone = "us-east-1a"




# ============================================================
# SQL DUMP
# ============================================================

$SqlDumpFile = "D:\latestworks\tpo\fb\dbbackup\Dump20260814.sql"


# ============================================================
# AWS SECRETS MANAGER
# ============================================================

$SecretName = "fresher-buddy/rds/mysql"


# ============================================================
# APPLICATION PROPERTY FILES
# ============================================================

$ApplicationPropertiesFiles = @(
    "D:\latestworks\tpo\fb\src\main\resources\application-prod.properties"
    "D:\latestworks\tpo\exam\src\main\resources\application-prod.properties"
    "D:\latestworks\tpo\student\src\main\resources\application-prod.properties"
)


# ============================================================
# 2. INITIAL VALIDATION
# ============================================================

if ($MasterPassword -eq "YOUR_RDS_PASSWORD") {

    Write-Host ""
    Write-Host "ERROR: Please change YOUR_RDS_PASSWORD." -ForegroundColor Red
    Write-Host ""
    exit 1
}

if ($MasterPassword.Length -lt 8 -or $MasterPassword.Length -gt 41) {

    Write-Host ""
    Write-Host "ERROR: RDS MySQL password must be between 8 and 41 characters." -ForegroundColor Red
    Write-Host ""
    exit 1
}

if ($MasterPassword -match '[/@" ]') {

    Write-Host ""
    Write-Host "ERROR: Password contains an unsupported character." -ForegroundColor Red
    Write-Host 'Avoid: / " @ and spaces.' -ForegroundColor Yellow
    Write-Host ""
    exit 1
}


# ============================================================
# 3. CHECK AWS CLI
# ============================================================

Write-Host "Checking AWS CLI..." -ForegroundColor Cyan

$AwsCommand = Get-Command aws -ErrorAction SilentlyContinue

if (-not $AwsCommand) {

    Write-Host ""
    Write-Host "ERROR: AWS CLI is not installed or not in PATH." -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host "AWS CLI found." -ForegroundColor Green


# ============================================================
# 4. CHECK AWS CREDENTIALS
# ============================================================

Write-Host ""
Write-Host "Checking AWS credentials..." -ForegroundColor Cyan

aws sts get-caller-identity --region $Region

if ($LASTEXITCODE -ne 0) {

    Write-Host ""
    Write-Host "ERROR: AWS credentials are not configured correctly." -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host "AWS credentials are valid." -ForegroundColor Green


# ============================================================
# DISPLAY SETUP INFORMATION
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "                    CONFIGURATION" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "AWS Region          : $Region"
Write-Host "RDS Identifier      : $RdsIdentifier"
Write-Host "Engine              : $Engine"
Write-Host "Instance Class      : $DbInstanceClass"
Write-Host "Database            : $DBName"
Write-Host "Master Username     : $MasterUsername"
Write-Host "Availability Zone   : $AvailabilityZone"
Write-Host "Security Group      : $SecurityGroupName"
Write-Host "Secret Name         : $SecretName"
Write-Host "SQL Dump             : $SqlDumpFile"

Write-Host ""


# ============================================================
# 5. CLEANUP CONFIRMATION
# ============================================================

Write-Host "============================================================" -ForegroundColor Yellow
Write-Host "                    CLEANUP CONFIRMATION" -ForegroundColor Yellow
Write-Host "============================================================" -ForegroundColor Yellow
Write-Host ""

Write-Host "The cleanup phase will check for existing RDS resources." -ForegroundColor Yellow
Write-Host ""

Write-Host "If the RDS instance exists:" -ForegroundColor Yellow
Write-Host "  - It will be deleted"
Write-Host "  - Automated backups will be deleted"
Write-Host "  - No final snapshot will be created"
Write-Host "  - The script will WAIT until deletion is complete"
Write-Host ""

Write-Host "WARNING: Existing RDS data will be permanently deleted." -ForegroundColor Red
Write-Host ""

$CleanupConfirmation = Read-Host "Type 'yes' to start cleanup"

if ($CleanupConfirmation -ne "yes") {

    Write-Host ""
    Write-Host "Cleanup cancelled." -ForegroundColor Red
    exit
}


# ============================================================
# 6. CLEANUP EXISTING RDS
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "                    CLEANUP STARTED" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "Checking RDS instance: $RdsIdentifier" -ForegroundColor Cyan

$RdsStatus = aws rds describe-db-instances `
    --db-instance-identifier $RdsIdentifier `
    --region $Region `
    --query "DBInstances[0].DBInstanceStatus" `
    --output text 2>$null

if (
    $RdsStatus -eq "None" -or
    [string]::IsNullOrWhiteSpace($RdsStatus)
) {

    Write-Host ""
    Write-Host "RDS instance does not exist." -ForegroundColor Green
    Write-Host "Nothing to delete." -ForegroundColor Green
    Write-Host ""
}
else {

    Write-Host ""
    Write-Host "Existing RDS instance found." -ForegroundColor Yellow
    Write-Host ""
    Write-Host "RDS Identifier : $RdsIdentifier" -ForegroundColor Cyan
    Write-Host "Current Status : $RdsStatus" -ForegroundColor Cyan
    Write-Host ""

    Write-Host "Deleting RDS instance..." -ForegroundColor Red

    aws rds delete-db-instance `
        --db-instance-identifier $RdsIdentifier `
        --skip-final-snapshot `
        --delete-automated-backups `
        --region $Region

    if ($LASTEXITCODE -ne 0) {

        Write-Host ""
        Write-Host "ERROR: Failed to delete RDS instance." -ForegroundColor Red
        Write-Host ""
        exit 1
    }

    Write-Host ""
    Write-Host "RDS deletion started." -ForegroundColor Yellow
    Write-Host "Waiting until RDS is completely deleted..." -ForegroundColor Cyan
    Write-Host ""

    aws rds wait db-instance-deleted `
        --db-instance-identifier $RdsIdentifier `
        --region $Region

    if ($LASTEXITCODE -ne 0) {

        Write-Host ""
        Write-Host "ERROR: RDS deletion did not complete successfully." -ForegroundColor Red
        Write-Host ""
        exit 1
    }

    Write-Host ""
    Write-Host "RDS instance deleted successfully." -ForegroundColor Green
    Write-Host ""
}


# ============================================================
# CLEANUP COMPLETE
# ============================================================

Write-Host "============================================================" -ForegroundColor Green
Write-Host "                    CLEANUP COMPLETE" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""


# ============================================================
# 7. SETUP CONFIRMATION
# ============================================================

Write-Host "============================================================" -ForegroundColor Yellow
Write-Host "                     SETUP CONFIRMATION" -ForegroundColor Yellow
Write-Host "============================================================" -ForegroundColor Yellow
Write-Host ""

Write-Host "Cleanup has completed successfully." -ForegroundColor Green
Write-Host ""

Write-Host "The setup phase will now:" -ForegroundColor Cyan
Write-Host ""
Write-Host "  1. Get the default VPC"
Write-Host "  2. Detect your public IP"
Write-Host "  3. Configure MySQL port 3306"
Write-Host "  4. Create a new RDS MySQL instance"
Write-Host "  5. Wait for RDS to become AVAILABLE"
Write-Host "  6. Create/update AWS Secrets Manager secret"
Write-Host "  7. Wait until MySQL accepts connections"
Write-Host "  8. Create database '$DBName'"
Write-Host "  9. Optionally import SQL dump"
Write-Host " 10. Update application-prod.properties files"
Write-Host ""

Write-Host "RDS Endpoint will be publicly accessible only from:" -ForegroundColor Cyan
Write-Host "    $PublicIp/32" -ForegroundColor Yellow
Write-Host ""

$SetupConfirmation = Read-Host "Type 'yes' to start RDS setup"

if ($SetupConfirmation -ne "yes") {

    Write-Host ""
    Write-Host "RDS setup cancelled." -ForegroundColor Red
    exit
}

Write-Host ""
Write-Host "Setup confirmed. Starting RDS setup..." -ForegroundColor Green
Write-Host ""


# ============================================================
# 8. GET DEFAULT VPC
# ============================================================

Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "                    GETTING DEFAULT VPC" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$VpcId = aws ec2 describe-vpcs `
    --region $Region `
    --filters "Name=isDefault,Values=true" `
    --query "Vpcs[0].VpcId" `
    --output text

if (
    $LASTEXITCODE -ne 0 -or
    [string]::IsNullOrWhiteSpace($VpcId) -or
    $VpcId -eq "None"
) {

    Write-Host ""
    Write-Host "ERROR: Could not find default VPC." -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host "Default VPC: $VpcId" -ForegroundColor Green


# ============================================================
# 9. GET PUBLIC IP
# ============================================================

Write-Host ""
Write-Host "Detecting your public IP..." -ForegroundColor Cyan

try {

    $PublicIp = (Invoke-RestMethod `
        -Uri "https://checkip.amazonaws.com").Trim()

}
catch {

    Write-Host ""
    Write-Host "ERROR: Could not determine public IP." -ForegroundColor Red
    Write-Host ""
    exit 1
}

if ([string]::IsNullOrWhiteSpace($PublicIp)) {

    Write-Host ""
    Write-Host "ERROR: Public IP is empty." -ForegroundColor Red
    Write-Host ""
    exit 1
}

$MyCidr = "$PublicIp/32"

Write-Host "Public IP : $PublicIp" -ForegroundColor Green
Write-Host "CIDR      : $MyCidr" -ForegroundColor Green


# ============================================================
# 10. FIND OR CREATE SECURITY GROUP
# ============================================================

Write-Host ""
Write-Host "Checking security group..." -ForegroundColor Cyan

$SecurityGroupId = aws ec2 describe-security-groups `
    --region $Region `
    --filters `
        "Name=group-name,Values=$SecurityGroupName" `
        "Name=vpc-id,Values=$VpcId" `
    --query "SecurityGroups[0].GroupId" `
    --output text

if (
    $SecurityGroupId -eq "None" -or
    [string]::IsNullOrWhiteSpace($SecurityGroupId)
) {

    Write-Host "Security group does not exist. Creating..." -ForegroundColor Yellow

    $SecurityGroupId = aws ec2 create-security-group `
        --region $Region `
        --group-name $SecurityGroupName `
        --description "Security group for Fresher Buddy RDS MySQL" `
        --vpc-id $VpcId `
        --query "GroupId" `
        --output text

    if (
        $LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace($SecurityGroupId)
    ) {

        Write-Host ""
        Write-Host "ERROR: Failed to create security group." -ForegroundColor Red
        Write-Host ""
        exit 1
    }

    Write-Host "Security group created: $SecurityGroupId" -ForegroundColor Green
}
else {

    Write-Host "Security group already exists: $SecurityGroupId" -ForegroundColor Green
}


# ============================================================
# 11. CHECK MYSQL 3306 RULE
# ============================================================

Write-Host ""
Write-Host "Checking MySQL port 3306 access..." -ForegroundColor Cyan

$SecurityGroupJson = aws ec2 describe-security-groups `
    --region $Region `
    --group-ids $SecurityGroupId `
    --output json

if ($LASTEXITCODE -ne 0) {

    Write-Host ""
    Write-Host "ERROR: Could not inspect security group." -ForegroundColor Red
    Write-Host ""
    exit 1
}

$SecurityGroupObject = $SecurityGroupJson | ConvertFrom-Json

$Port3306Allowed = $false

foreach ($Permission in $SecurityGroupObject.SecurityGroups[0].IpPermissions) {

    if (
        $Permission.IpProtocol -eq "tcp" -and
        $Permission.FromPort -eq 3306 -and
        $Permission.ToPort -eq 3306
    ) {

        foreach ($IpRange in $Permission.IpRanges) {

            if ($IpRange.CidrIp -eq $MyCidr) {

                $Port3306Allowed = $true
                break
            }
        }
    }

    if ($Port3306Allowed) {
        break
    }
}


if ($Port3306Allowed) {

    Write-Host "Port 3306 already allows $MyCidr." -ForegroundColor Green

}
else {

    Write-Host "Adding port 3306 rule for $MyCidr..." -ForegroundColor Yellow

    aws ec2 authorize-security-group-ingress `
        --region $Region `
        --group-id $SecurityGroupId `
        --protocol tcp `
        --port 3306 `
        --cidr $MyCidr

    if ($LASTEXITCODE -ne 0) {

        Write-Host ""
        Write-Host "ERROR: Failed to add port 3306 rule." -ForegroundColor Red
        Write-Host ""
        exit 1
    }

    Write-Host "Port 3306 rule added." -ForegroundColor Green
}


# ============================================================
# 12. CREATE RDS
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "                    CREATING RDS MYSQL" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

aws rds create-db-instance `
    --db-instance-identifier $RdsIdentifier `
    --db-instance-class $DbInstanceClass `
    --engine $Engine `
    --allocated-storage $AllocatedStorage `
    --master-username $MasterUsername `
    --master-user-password $MasterPassword `
    --db-name $DBName `
    --vpc-security-group-ids $SecurityGroupId `
    --availability-zone $AvailabilityZone `
    --backup-retention-period $BackupRetentionPeriod `
    --publicly-accessible `
    --storage-encrypted `
    --copy-tags-to-snapshot `
    --region $Region

if ($LASTEXITCODE -ne 0) {

    Write-Host ""
    Write-Host "ERROR: Failed to create RDS instance." -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host ""
Write-Host "RDS creation started successfully." -ForegroundColor Green


# ============================================================
# 13. WAIT FOR RDS AVAILABLE
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "                 WAITING FOR RDS AVAILABLE" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "This may take several minutes." -ForegroundColor Yellow
Write-Host ""

aws rds wait db-instance-available `
    --db-instance-identifier $RdsIdentifier `
    --region $Region

if ($LASTEXITCODE -ne 0) {

    Write-Host ""
    Write-Host "ERROR: RDS did not become available." -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host ""
Write-Host "RDS instance is AVAILABLE." -ForegroundColor Green


# ============================================================
# 14. GET RDS ENDPOINT
# ============================================================

Write-Host ""
Write-Host "Getting RDS endpoint..." -ForegroundColor Cyan

$RdsEndpoint = aws rds describe-db-instances `
    --db-instance-identifier $RdsIdentifier `
    --region $Region `
    --query "DBInstances[0].Endpoint.Address" `
    --output text

$RdsPort = aws rds describe-db-instances `
    --db-instance-identifier $RdsIdentifier `
    --region $Region `
    --query "DBInstances[0].Endpoint.Port" `
    --output text

if (
    [string]::IsNullOrWhiteSpace($RdsEndpoint) -or
    $RdsEndpoint -eq "None"
) {

    Write-Host ""
    Write-Host "ERROR: Could not get RDS endpoint." -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host ""
Write-Host "RDS Endpoint : $RdsEndpoint" -ForegroundColor Green
Write-Host "RDS Port     : $RdsPort" -ForegroundColor Green
Write-Host "Database     : $DBName" -ForegroundColor Green


# ============================================================
# 15. CREATE / UPDATE AWS SECRET
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "                 AWS SECRETS MANAGER" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

Write-Host "Checking AWS Secrets Manager..." -ForegroundColor Cyan

$SecretExists = aws secretsmanager describe-secret `
    --secret-id $SecretName `
    --region $Region 2>$null

if ($LASTEXITCODE -eq 0) {

    Write-Host "Secret already exists." -ForegroundColor Yellow
    Write-Host "Updating secret with new RDS password..." -ForegroundColor Cyan

    aws secretsmanager put-secret-value `
        --secret-id $SecretName `
        --secret-string $MasterPassword `
        --region $Region

    if ($LASTEXITCODE -ne 0) {

        Write-Host ""
        Write-Host "ERROR: Failed to update AWS secret." -ForegroundColor Red
        Write-Host ""
        exit 1
    }

    Write-Host "Secret updated successfully." -ForegroundColor Green

}
else {

    Write-Host "Secret does not exist. Creating..." -ForegroundColor Yellow

    aws secretsmanager create-secret `
        --name $SecretName `
        --description "Fresher Buddy RDS MySQL password" `
        --secret-string $MasterPassword `
        --region $Region

    if ($LASTEXITCODE -ne 0) {

        Write-Host ""
        Write-Host "ERROR: Failed to create AWS secret." -ForegroundColor Red
        Write-Host ""
        exit 1
    }

    Write-Host "Secret created successfully." -ForegroundColor Green
}


# ============================================================
# 16. WAIT FOR MYSQL CONNECTION
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "               WAITING FOR MYSQL CONNECTION" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$env:MYSQL_PWD = $MasterPassword

$MysqlConnected = $false
$MaxMysqlAttempts = 30
$MysqlAttempt = 0

while (
    -not $MysqlConnected -and
    $MysqlAttempt -lt $MaxMysqlAttempts
) {

    $MysqlAttempt++

    Write-Host ""
    Write-Host "MySQL connection attempt $MysqlAttempt of $MaxMysqlAttempts..." -ForegroundColor Cyan

    mysql `
        -h $RdsEndpoint `
        -P $RdsPort `
        -u $MasterUsername `
        -e "SELECT VERSION();"

    if ($LASTEXITCODE -eq 0) {

        $MysqlConnected = $true

        Write-Host ""
        Write-Host "MySQL connection successful." -ForegroundColor Green
        Write-Host ""
    }
    else {

        if ($MysqlAttempt -lt $MaxMysqlAttempts) {

            Write-Host ""
            Write-Host "MySQL is not accepting connections yet." -ForegroundColor Yellow
            Write-Host "Waiting 15 seconds before retry..." -ForegroundColor Yellow

            Start-Sleep -Seconds 15
        }
    }
}


if (-not $MysqlConnected) {

    Write-Host ""
    Write-Host "ERROR: Could not connect to MySQL after $MaxMysqlAttempts attempts." -ForegroundColor Red
    Write-Host ""

    Remove-Item Env:\MYSQL_PWD -ErrorAction SilentlyContinue

    exit 1
}

Write-Host "MySQL connection successful." -ForegroundColor Green


# ============================================================
# 17. CREATE DATABASE
# ============================================================

Write-Host ""
Write-Host "Checking database: $DBName" -ForegroundColor Cyan

mysql `
    -h $RdsEndpoint `
    -P $RdsPort `
    -u $MasterUsername `
    -e "CREATE DATABASE IF NOT EXISTS ``$DBName``;"

if ($LASTEXITCODE -ne 0) {

    Write-Host ""
    Write-Host "ERROR: Could not create/check database." -ForegroundColor Red
    Write-Host ""

    Remove-Item Env:\MYSQL_PWD -ErrorAction SilentlyContinue

    exit 1
}

Write-Host "Database '$DBName' is ready." -ForegroundColor Green


# ============================================================
# 18. IMPORT SQL DUMP
# ============================================================

if (Test-Path $SqlDumpFile) {

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "                    SQL DUMP FOUND" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""

    Write-Host "SQL dump:" -ForegroundColor Cyan
    Write-Host $SqlDumpFile -ForegroundColor Gray
    Write-Host ""

    $ImportChoice = Read-Host "Do you want to import the SQL dump? (Y/N)"

    if ($ImportChoice -match "^[Yy]$") {

        Write-Host ""
        Write-Host "Importing SQL dump..." -ForegroundColor Cyan
        Write-Host "Please wait..." -ForegroundColor Yellow
        Write-Host ""

        $MysqlImportCommand = `
            "mysql -h `"$RdsEndpoint`" -P $RdsPort -u `"$MasterUsername`" `"$DBName`" < `"$SqlDumpFile`""

        cmd.exe /c $MysqlImportCommand

        if ($LASTEXITCODE -ne 0) {

            Write-Host ""
            Write-Host "ERROR: SQL import failed." -ForegroundColor Red
            Write-Host ""

            Remove-Item Env:\MYSQL_PWD -ErrorAction SilentlyContinue

            exit 1
        }

        Write-Host ""
        Write-Host "SQL dump imported successfully." -ForegroundColor Green

    }
    else {

        Write-Host ""
        Write-Host "SQL import skipped." -ForegroundColor Yellow
    }

}
else {

    Write-Host ""
    Write-Host "SQL dump file not found:" -ForegroundColor Yellow
    Write-Host $SqlDumpFile -ForegroundColor Gray
    Write-Host "Skipping SQL import." -ForegroundColor Yellow
}


# ============================================================
# 19. VERIFY TABLE COUNT
# ============================================================

Write-Host ""
Write-Host "Checking tables in database '$DBName'..." -ForegroundColor Cyan

$TableCount = mysql `
    -h $RdsEndpoint `
    -P $RdsPort `
    -u $MasterUsername `
    -N `
    -B `
    -e "SELECT COUNT(*) FROM information_schema.tables WHERE table_schema='$DBName';"

if ($LASTEXITCODE -eq 0) {

    Write-Host "Table count: $TableCount" -ForegroundColor Green
}


# ============================================================
# 20. UPDATE APPLICATION.PROPERTIES
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host "       UPDATING application-prod.properties" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$JdbcUrl = "jdbc:mysql://${RdsEndpoint}:${RdsPort}/${DBName}"

foreach ($ApplicationPropertiesFile in $ApplicationPropertiesFiles) {

    Write-Host ""
    Write-Host "Processing:" -ForegroundColor Cyan
    Write-Host $ApplicationPropertiesFile -ForegroundColor Gray


    # --------------------------------------------------------
    # CHECK FILE
    # --------------------------------------------------------

    if (-not (Test-Path $ApplicationPropertiesFile)) {

        Write-Host "WARNING: File does not exist." -ForegroundColor Yellow
        Write-Host "Skipping..." -ForegroundColor Yellow

        continue
    }


    # --------------------------------------------------------
    # CREATE BACKUP
    # --------------------------------------------------------

    $BackupPropertiesFile = "$ApplicationPropertiesFile.backup"

    try {

        Copy-Item `
            -Path $ApplicationPropertiesFile `
            -Destination $BackupPropertiesFile `
            -Force

        Write-Host "Backup created:" -ForegroundColor DarkGray
        Write-Host $BackupPropertiesFile -ForegroundColor DarkGray

    }
    catch {

        Write-Host "WARNING: Could not create backup." -ForegroundColor Yellow
    }


    # --------------------------------------------------------
    # READ PROPERTIES FILE
    # --------------------------------------------------------

    try {

        $PropertiesContent = [System.IO.File]::ReadAllText(
            $ApplicationPropertiesFile
        )

    }
    catch {

        Write-Host "ERROR: Could not read properties file." -ForegroundColor Red
        continue
    }


    # ========================================================
    # JDBC URL
    # ========================================================

    if ($PropertiesContent -match '(?m)^\s*jdbc\.url\s*=') {

        $PropertiesContent = [regex]::Replace(
            $PropertiesContent,
            '(?m)^\s*jdbc\.url\s*=.*$',
            "jdbc.url=$JdbcUrl"
        )

    }
    else {

        $PropertiesContent += "`r`njdbc.url=$JdbcUrl"
    }


    # ========================================================
    # JDBC SCHEMA NAME
    # ========================================================

    if ($PropertiesContent -match '(?m)^\s*jdbc\.schemaName\s*=') {

        $PropertiesContent = [regex]::Replace(
            $PropertiesContent,
            '(?m)^\s*jdbc\.schemaName\s*=.*$',
            "jdbc.schemaName=$DBName"
        )

    }
    else {

        $PropertiesContent += "`r`njdbc.schemaName=$DBName"
    }


    # ========================================================
    # HOSTNAME
    # ========================================================

    if ($PropertiesContent -match '(?m)^\s*hostname\s*=') {

        $PropertiesContent = [regex]::Replace(
            $PropertiesContent,
            '(?m)^\s*hostname\s*=.*$',
            "hostname=$RdsEndpoint"
        )

    }
    else {

        $PropertiesContent += "`r`nhostname=$RdsEndpoint"
    }


    # ========================================================
    # JDBC PASSWORD = SECRET NAME
    # ========================================================

    if ($PropertiesContent -match '(?m)^\s*jdbc\.password\s*=') {

        $PropertiesContent = [regex]::Replace(
            $PropertiesContent,
            '(?m)^\s*jdbc\.password\s*=.*$',
            "jdbc.password=$SecretName"
        )

    }
    else {

        $PropertiesContent += "`r`njdbc.password=$SecretName"
    }


    # ========================================================
    # SAVE FILE
    # ========================================================

    try {

        [System.IO.File]::WriteAllText(
            $ApplicationPropertiesFile,
            $PropertiesContent
        )

        Write-Host ""
        Write-Host "Updated successfully." -ForegroundColor Green

        Write-Host ""
        Write-Host "Properties:" -ForegroundColor Cyan
        Write-Host "jdbc.url=$JdbcUrl"
        Write-Host "jdbc.password=$SecretName"
        Write-Host "jdbc.schemaName=$DBName"
        Write-Host "hostname=$RdsEndpoint"

    }
    catch {

        Write-Host ""
        Write-Host "ERROR: Could not write properties file." -ForegroundColor Red
    }
}


# ============================================================
# 21. REMOVE MYSQL PASSWORD FROM ENVIRONMENT
# ============================================================

Remove-Item Env:\MYSQL_PWD -ErrorAction SilentlyContinue


# ============================================================
# 22. FINAL INFORMATION
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "                  RDS SETUP COMPLETED" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""

Write-Host "RDS Identifier : $RdsIdentifier"
Write-Host "RDS Endpoint   : $RdsEndpoint"
Write-Host "RDS Port       : $RdsPort"
Write-Host "Database       : $DBName"
Write-Host "Username       : $MasterUsername"
Write-Host "Region         : $Region"
Write-Host "Security Group : $SecurityGroupId"

Write-Host ""
Write-Host "AWS Secrets Manager:" -ForegroundColor Cyan
Write-Host "Secret Name : $SecretName" -ForegroundColor Yellow
Write-Host "Secret Value: ACTUAL RDS PASSWORD" -ForegroundColor Yellow

Write-Host ""
Write-Host "Application properties:" -ForegroundColor Cyan

foreach ($File in $ApplicationPropertiesFiles) {

    if (Test-Path $File) {

        Write-Host "[OK] $File" -ForegroundColor Green

    }
    else {

        Write-Host "[NOT FOUND] $File" -ForegroundColor Yellow
    }
}

Write-Host ""
Write-Host "All application files use:" -ForegroundColor Cyan
Write-Host ""

Write-Host "jdbc.url=jdbc:mysql://$RdsEndpoint`:$RdsPort/$DBName"
Write-Host "jdbc.password=$SecretName"
Write-Host "jdbc.schemaName=$DBName"
Write-Host "hostname=$RdsEndpoint"

Write-Host ""
Write-Host "The actual password is NOT written to the properties files." -ForegroundColor Green
Write-Host "The actual password is stored only in AWS Secrets Manager." -ForegroundColor Green

Write-Host ""
Write-Host "Backup files:" -ForegroundColor DarkGray
Write-Host "application-prod.properties.backup" -ForegroundColor DarkGray

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "                         DONE" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""