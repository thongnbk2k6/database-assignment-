# =====================================================================
# InstallProcedures.ps1
# Script nạp các Stored Procedures, Triggers, Functions vào container MySQL
# =====================================================================

param (
    [string]$Container = "cgv_mysql"
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$BackendDir = Split-Path -Parent $ScriptDir
$RepoPath = Split-Path -Parent $BackendDir
$SqlDir = Join-Path $RepoPath "sql"

Write-Host "=== Bắt đầu nạp Procedures, Triggers, Functions vào container $Container ===" -ForegroundColor Cyan

# Kiểm tra container có đang chạy không
$running = docker ps --filter "name=$Container" --filter "status=running" --format "{{.Names}}"
if (-not $running) {
    Write-Error "Container '$Container' không chạy. Vui lòng chạy 'docker start $Container' hoặc kiểm tra Docker trước."
    exit 1
}

# Danh sách các file SQL cần nạp theo thứ tự
$filesToInstall = @(
    (Join-Path $SqlDir "03_procedures_movie.sql"),
    (Join-Path $SqlDir "04_triggers_room_capacity.sql"),
    (Join-Path $SqlDir "05_triggers_price_rule.sql"),
    (Join-Path $SqlDir "06_function_ticket_price.sql"),
    (Join-Path $SqlDir "07_procedure_search_movies.sql"),
    (Join-Path $SqlDir "08_procedure_occupancy_stats.sql"),
    (Join-Path $SqlDir "09_function_available_points.sql")
)

foreach ($filePath in $filesToInstall) {
    if (-not (Test-Path $filePath)) {
        Write-Error "Không tìm thấy file: $filePath"
        exit 1
    }

    $fileName = Split-Path -Leaf $filePath
    Write-Host "Đang nạp $fileName ... " -NoNewline

    try {
        $process = Start-Process -FilePath "docker" -ArgumentList "exec", "-i", $Container, "mysql", "-uroot", "-proot", "--default-character-set=utf8mb4", "cgv_db" -NoNewWindow -PassThru -RedirectStandardInput $filePath -Wait

        if ($process.ExitCode -eq 0) {
            Write-Host "[OK]" -ForegroundColor Green
        } else {
            Write-Host "[FAIL] ExitCode $($process.ExitCode)" -ForegroundColor Red
            exit 1
        }
    } catch {
        Write-Host "[FAIL] $($_.Exception.Message)" -ForegroundColor Red
        exit 1
    }
}

Write-Host "=== Nạp thành công tất cả thủ tục và hàm! ===" -ForegroundColor Green
