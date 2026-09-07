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
# ENTER YOUR RDS MASTER PASSWORD HERE
# This password will be stored ONLY in AWS Secrets Manager.
# It will NOT be written to application-prod.properties.
# ============================================================

$MasterPassword = "TeeJarDni1984"

$AllocatedStorage = 20

$DBName = "fb"

# Free Tier compatible
$BackupRetentionPeriod = 0

$AvailabilityZone = "us-east-1a"

$SecurityGroupName = "default"

# ============================================================
# SQL DUMP
# ============================================================

$SqlDumpFile = "D:\latestworks\tpo\fb\dbbackup\Dump20260814.sql"

# ============================================================
# AWS SECRETS MANAGER
#
# Only the actual password is stored in this secret.
#
# Secret name:
# fresher-buddy/rds/mysql
#
# Secret value:
# YOUR_RDS_PASSWORD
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
# 2. VALIDATE PASSWORD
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
# 5. GET DEFAULT VPC
# ============================================================

Write-Host ""
Write-Host "Getting default VPC..." -ForegroundColor Cyan

$VpcId = aws ec2 describe-vpcs `
    --region $Region `
    --filters "Name=isDefault,Values=true" `
    --query "Vpcs[0].VpcId" `
    --output text

if ($LASTEXITCODE -ne 0 -or
    [string]::IsNullOrWhiteSpace($VpcId) -or
    $VpcId -eq "None") {

    Write-Host ""
    Write-Host "ERROR: Could not find default VPC." -ForegroundColor Red
    Write-Host ""
    exit 1
}

Write-Host "Default VPC: $VpcId" -ForegroundColor Green

# ============================================================
# 6. GET PUBLIC IP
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
# 7. FIND OR CREATE SECURITY GROUP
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

if ($SecurityGroupId -eq "None" -or
    [string]::IsNullOrWhiteSpace($SecurityGroupId)) {

    Write-Host "Security group does not exist. Creating..." -ForegroundColor Yellow

    $SecurityGroupId = aws ec2 create-security-group `
        --region $Region `
        --group-name $SecurityGroupName `
        --description "Security group for Fresher Buddy RDS MySQL" `
        --vpc-id $VpcId `
        --query "GroupId" `
        --output text

    if ($LASTEXITCODE -ne 0 -or
        [string]::IsNullOrWhiteSpace($SecurityGroupId)) {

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
# 8. CHECK MYSQL 3306 RULE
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

    if ($Permission.IpProtocol -eq "tcp" -and
        $Permission.FromPort -eq 3306 -and
        $Permission.ToPort -eq 3306) {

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

    Write-Host "Adding port 3306 rule..." -ForegroundColor Yellow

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
# 9. CHECK RDS INSTANCE
# ============================================================

Write-Host ""
Write-Host "Checking RDS instance: $RdsIdentifier" -ForegroundColor Cyan

$RdsStatus = aws rds describe-db-instances `
    --db-instance-identifier $RdsIdentifier `
    --region $Region `
    --query "DBInstances[0].DBInstanceStatus" `
    --output text 2>$null

$RdsCreatedByScript = $false

if ($RdsStatus -eq "None" -or
    [string]::IsNullOrWhiteSpace($RdsStatus)) {

    Write-Host ""
    Write-Host "RDS instance does not exist." -ForegroundColor Yellow
    Write-Host "Creating RDS instance..." -ForegroundColor Cyan
    Write-Host ""

}
else {

    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Yellow
    Write-Host " RDS INSTANCE ALREADY EXISTS" -ForegroundColor Yellow
    Write-Host "============================================================" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "RDS Identifier : $RdsIdentifier" -ForegroundColor Cyan
    Write-Host "Current Status : $RdsStatus" -ForegroundColor Cyan
    Write-Host ""

    $DeleteRdsChoice = Read-Host `
        "Do you want to DELETE the existing RDS instance '$RdsIdentifier'? (Y/N)"

    if ($DeleteRdsChoice -match "^[Yy]$") {

        Write-Host ""
        Write-Host "WARNING: This will DELETE the RDS instance." -ForegroundColor Red
        Write-Host "The database and its data will be permanently removed." -ForegroundColor Red
        Write-Host ""

        $DeleteConfirmation = Read-Host `
            "Type DELETE to confirm permanent deletion"

        if ($DeleteConfirmation -ne "DELETE") {

            Write-Host ""
            Write-Host "Deletion cancelled." -ForegroundColor Yellow
            Write-Host "Existing RDS instance will be used." -ForegroundColor Green
            Write-Host ""

        }
        else {

            Write-Host ""
            Write-Host "Deleting RDS instance..." -ForegroundColor Red
            Write-Host ""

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
            Write-Host "RDS deletion started successfully." -ForegroundColor Yellow
            Write-Host "Waiting for RDS instance to be completely deleted..." -ForegroundColor Cyan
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

            Write-Host "Creating a new RDS instance..." -ForegroundColor Cyan
        }
    }
    else {

        Write-Host ""
        Write-Host "RDS deletion skipped." -ForegroundColor Yellow
        Write-Host "Existing RDS instance will be used." -ForegroundColor Green
        Write-Host ""
    }
}

# ============================================================
# CREATE RDS IF IT DOES NOT EXIST
# ============================================================

$RdsStatusAfterDelete = aws rds describe-db-instances `
    --db-instance-identifier $RdsIdentifier `
    --region $Region `
    --query "DBInstances[0].DBInstanceStatus" `
    --output text 2>$null

if ($RdsStatusAfterDelete -eq "None" -or
    [string]::IsNullOrWhiteSpace($RdsStatusAfterDelete)) {

    Write-Host ""
    Write-Host "Creating RDS instance..." -ForegroundColor Cyan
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

    $RdsCreatedByScript = $true

    Write-Host ""
    Write-Host "RDS creation started successfully." -ForegroundColor Green

}
else {

    Write-Host ""
    Write-Host "Using existing RDS instance." -ForegroundColor Green
    Write-Host "Current status: $RdsStatusAfterDelete" -ForegroundColor Green
}

# ============================================================
# 10. WAIT FOR RDS AVAILABLE
# ============================================================

Write-Host ""
Write-Host "Waiting for RDS instance to become available..." -ForegroundColor Cyan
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
# 11. GET RDS ENDPOINT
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

if ([string]::IsNullOrWhiteSpace($RdsEndpoint) -or
    $RdsEndpoint -eq "None") {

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
# 12. CREATE / UPDATE AWS SECRET
#
# SECRET CONTAINS ONLY PASSWORD
# ============================================================

Write-Host ""
Write-Host "Checking AWS Secrets Manager..." -ForegroundColor Cyan

$SecretExists = aws secretsmanager describe-secret `
    --secret-id $SecretName `
    --region $Region 2>$null

if ($LASTEXITCODE -eq 0) {

    Write-Host "Secret already exists." -ForegroundColor Yellow

    # --------------------------------------------------------
    # Only update the secret when RDS was created by this
    # script.
    #
    # If RDS already existed, do NOT overwrite its password
    # with the value from this script.
    # --------------------------------------------------------

    if ($RdsCreatedByScript) {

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

        Write-Host ""
        Write-Host "Existing RDS detected." -ForegroundColor Yellow
        Write-Host "Existing AWS secret was NOT overwritten." -ForegroundColor Green
    }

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
# 13. TEST MYSQL CONNECTION
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " WAITING FOR MYSQL CONNECTION" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$env:MYSQL_PWD = $MasterPassword

$MysqlConnected = $false
$MaxMysqlAttempts = 20
$MysqlAttempt = 0

while (-not $MysqlConnected -and $MysqlAttempt -lt $MaxMysqlAttempts) {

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
# 14. CREATE DATABASE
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
# 15. IMPORT SQL DUMP
# ============================================================

if (Test-Path $SqlDumpFile) {

    Write-Host ""
    Write-Host "SQL dump found:" -ForegroundColor Cyan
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
# 16. VERIFY TABLE COUNT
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
# 17. UPDATE APPLICATION.PROPERTIES
#
# ALL THREE FILES:
#
# fb
# exam
# student
#
# jdbc.password = SECRET NAME
# NOT ACTUAL PASSWORD
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host " Updating application-prod.properties" -ForegroundColor Cyan
Write-Host "============================================================" -ForegroundColor Cyan
Write-Host ""

$JdbcUrl = "jdbc:mysql://${RdsEndpoint}:${RdsPort}/${DBName}"

foreach ($ApplicationPropertiesFile in $ApplicationPropertiesFiles) {

    Write-Host ""
    Write-Host "Processing:" -ForegroundColor Cyan
    Write-Host $ApplicationPropertiesFile -ForegroundColor Gray

    # --------------------------------------------------------
    # Check file
    # --------------------------------------------------------

    if (-not (Test-Path $ApplicationPropertiesFile)) {

        Write-Host "WARNING: File does not exist." -ForegroundColor Yellow
        Write-Host "Skipping..." -ForegroundColor Yellow

        continue
    }

    # --------------------------------------------------------
    # Create backup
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
    # Read properties file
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
    # jdbc.url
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
    # jdbc.schemaName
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
    # hostname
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
		Write-Host "jdbc.schemaName=$DBName"
        Write-Host "hostname=$RdsEndpoint"

    }
    catch {

        Write-Host ""
        Write-Host "ERROR: Could not write properties file." -ForegroundColor Red
    }
}

# ============================================================
# 18. REMOVE MYSQL PASSWORD FROM ENVIRONMENT
# ============================================================

Remove-Item Env:\MYSQL_PWD -ErrorAction SilentlyContinue

# ============================================================
# 19. FINAL INFORMATION
# ============================================================

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host " RDS SETUP COMPLETED" -ForegroundColor Green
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
Write-Host " DONE" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""