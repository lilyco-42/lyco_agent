# ============================================================
#  lyco 一键安装 —— lycore.exe + mpkg 包，零依赖（不需要 python / node / uv）
#  用法（PowerShell，普通用户权限即可）:
#    powershell -ExecutionPolicy ByPass -c "irm https://lain42.top/lyco-dl/bootstrap.ps1 | iex"
# ============================================================
$ErrorActionPreference = "Stop"
$Base = "https://lain42.top/lyco-dl"
$BinDir = "$env:LOCALAPPDATA\lyco\bin"
$PackDir = "$env:LOCALAPPDATA\lyco\packs"

# --- SHA256 校验（安全欠账修复）---
# 从服务器拉取 SHA256SUMS 清单，对下载产物逐一校验：哈希不符立即 throw，拒绝安装。
# 向后兼容：若清单尚不存在（404 / 网络失败），不阻断安装，仅打印醒目警告——
# 避免服务器还没上传清单时把现存用户挡在门外；清单一旦存在即强制生效。
function Get-ExpectedHash {
    param([string]$SumsPath, [string]$FileName)
    if (-not (Test-Path $SumsPath)) { return $null }
    foreach ($line in (Get-Content $SumsPath)) {
        if ([string]::IsNullOrWhiteSpace($line) -or $line.TrimStart().StartsWith('#')) { continue }
        # 兼容 "<hash>  <name>" 与 "<hash> *<name>" 两种格式（sha256sum 输出）
        if ($line -match '^\s*([0-9a-fA-F]{64})\s+\*?([^\s]+)') {
            if ($matches[2] -eq $FileName) { return $matches[1].ToLowerInvariant() }
        }
    }
    return $null
}

function Assert-FileHash {
    param([string]$Path, [string]$Expected)
    if (-not $Expected) {
        Write-Warning "SHA256SUMS 里没有该文件的条目或清单缺失 —— 跳过校验（无法验证是否被篡改）: $([System.IO.Path]::GetFileName($Path))"
        return
    }
    $actual = (Get-FileHash -Algorithm SHA256 -Path $Path).Hash.ToLowerInvariant()
    if ($actual -ne $Expected.ToLowerInvariant()) {
        throw "SHA256 校验失败！$([System.IO.Path]::GetFileName($Path)) 与官方清单不一致（期望 $Expected，实际 $actual）。拒绝安装 —— 请勿从不明来源运行此脚本。"
    }
    Write-Host "  sha256 OK: $([System.IO.Path]::GetFileName($Path))" -ForegroundColor DarkGray
}

Write-Host "== lyco 一键安装 ==" -ForegroundColor Cyan
Write-Host "目标: $BinDir"

# 0) 拉取校验清单（可选，缺失则警告放行）
$SumsPath = "$env:TEMP\lyco-SHA256SUMS"
$sumsOk = $true
try {
    curl.exe -fsSL "$Base/SHA256SUMS" -o $SumsPath
    if ($LASTEXITCODE -ne 0) { $sumsOk = $false }
} catch { $sumsOk = $false }
if (-not $sumsOk) {
    Write-Warning "未能获取 SHA256SUMS 清单 —— 本次安装无法校验产物完整性（旧服务器兼容模式）。"
    Remove-Item $SumsPath -Force -ErrorAction SilentlyContinue
}

# 1) lycore.exe（Rust 单文件，无任何运行时依赖）
New-Item -ItemType Directory -Force -Path $BinDir | Out-Null
Write-Host "[1/3] 下载 lycore.exe ..."
curl.exe -fsSL "$Base/lycore.exe" -o "$BinDir\lycore.exe"
if ($LASTEXITCODE -ne 0) { throw "lycore.exe 下载失败，请检查网络" }
if ($sumsOk) { Assert-FileHash -Path "$BinDir\lycore.exe" -Expected (Get-ExpectedHash -SumsPath $SumsPath -FileName "lycore.exe") }

# 2) mpkg 记忆包（机房自举等）
Write-Host "[2/3] 下载 mpkg 包 ..."
New-Item -ItemType Directory -Force -Path $PackDir | Out-Null
curl.exe -fsSL "$Base/packs.zip" -o "$env:TEMP\lyco-packs.zip"
if ($LASTEXITCODE -eq 0) {
    if ($sumsOk) { Assert-FileHash -Path "$env:TEMP\lyco-packs.zip" -Expected (Get-ExpectedHash -SumsPath $SumsPath -FileName "packs.zip") }
    Expand-Archive -Force -Path "$env:TEMP\lyco-packs.zip" -DestinationPath $PackDir
    Remove-Item "$env:TEMP\lyco-packs.zip" -Force
}
if ($sumsOk) { Remove-Item $SumsPath -Force -ErrorAction SilentlyContinue }

# 3) 用户级 PATH 永久生效
Write-Host "[3/3] 写入用户 PATH ..."
$UserPath = [Environment]::GetEnvironmentVariable("PATH", "User")
if ($UserPath -notlike "*lyco\bin*") {
    [Environment]::SetEnvironmentVariable("PATH", "$BinDir;$UserPath", "User")
}
$env:PATH = "$BinDir;$env:PATH"

# 冒烟：能定身 = 装好了
& lycore mpkg-id "$PackDir\lab-python-env"
if ($LASTEXITCODE -eq 0) {
    Write-Host ""
    Write-Host "✅ lycore 就位（新开终端可直接用 lycore 命令）" -ForegroundColor Green
    Write-Host "   机房自举:  lycore mpkg-verify $PackDir\lab-python-env"
    Write-Host "   查看命令:  lycore （无参数）"
} else {
    Write-Warning "安装后冒烟未过 —— 请把上面的报错原样反馈"
}
