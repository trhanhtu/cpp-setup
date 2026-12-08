@echo off
setlocal EnableExtensions DisableDelayedExpansion
chcp 65001 >nul 2>nul

:: ============================================================================
:: Win10/11 x64 (Primary Verified) & Win7 SP1-8.1 (Best-Effort) C++20 + Raylib 5.5 + Portable VS Code Installer
:: Pure CMD + ScriptBlock PowerShell 2.0+ (Zero temp .ps1, GPO-safe)
:: ============================================================================

set "ICRL_PS="
if defined PROCESSOR_ARCHITEW6432 (
    if exist "%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe" (
        set "ICRL_PS=%SystemRoot%\Sysnative\WindowsPowerShell\v1.0\powershell.exe"
        goto :icrl_ps_found
    )
)
if exist "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" (
    set "ICRL_PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
    goto :icrl_ps_found
)

where powershell.exe >nul 2>nul
if errorlevel 1 goto :icrl_ps_missing
for /f "delims=" %%P in ('where powershell.exe 2^>nul') do (
    set "ICRL_PS=%%P"
    goto :icrl_ps_found
)

:icrl_ps_missing
echo [ERROR][CMD01] Windows PowerShell executable not found. ^(Khong tim thay powershell.exe.^)
echo [FIX][CMD01] Enable Windows PowerShell 2.0+ in Windows Features or repair System32. ^(Bat tinh nang PowerShell 2.0+ trong Windows.^)
set "ICRL_RC=1"
goto :icrl_pause_check

:icrl_ps_found
set "INSTALLER_SELF=%~f0"
set "INSTALLER_DIR=%~dp0"
set "INSTALLER_ARGS="
set "ICRL_ARGC=0"

:icrl_arg_loop
if not "%~1"=="" goto :icrl_arg_store
for %%A in (%1) do goto :icrl_arg_store
goto :icrl_args_done

:icrl_arg_store
set "ICRL_CUR=%~1"
call set "ICRL_ARG_%%ICRL_ARGC%%=%%ICRL_CUR%%"
set /a ICRL_ARGC+=1
shift
goto :icrl_arg_loop

:icrl_args_done
set "ICRL_CUR="

"%ICRL_PS%" -NoProfile -STA -Command "$m='# === '+'BEGIN_PS_PAYLOAD ===';$raw=[IO.File]::ReadAllText($env:INSTALLER_SELF,[Text.Encoding]::UTF8);$idx=$raw.IndexOf($m);if($idx -lt 0){exit 91};. ([ScriptBlock]::Create($raw.Substring($idx+$m.Length)))"
set "ICRL_RC=%ERRORLEVEL%"

if "%ICRL_RC%"=="91" (
    echo [ERROR][CMD02] Embedded PowerShell payload marker not found. ^(Khong tim thay ma PowerShell nhung.^)
    echo [FIX][CMD02] Re-download install-cpp-raylib.cmd intact. ^(Tai lai file install-cpp-raylib.cmd nguyen ven.^)
    set "ICRL_RC=1"
    goto :icrl_pause_check
)

:icrl_pause_check
if not defined INSTALLER_NO_PAUSE goto :icrl_do_pause
set "ICRL_NP=%INSTALLER_NO_PAUSE:"=%"
set "ICRL_NP=%ICRL_NP: =%"
if /i not "%ICRL_NP%"=="1" goto :icrl_do_pause
exit /b %ICRL_RC%

:icrl_do_pause
pause
exit /b %ICRL_RC%

# === BEGIN_PS_PAYLOAD ===
# Strict PowerShell 2.0+ compatible installer payload.

$ErrorActionPreference = 'Stop'

# ----------------------------------------------------------------------------
# Guard & Logging Helpers
# ----------------------------------------------------------------------------
function Write-Step {
    param([string]$Stage, [string]$Message)
    Write-Host ("[{0}] {1}" -f $Stage, $Message) -ForegroundColor Cyan
}

function Write-Ok {
    param([string]$Stage, [string]$Message)
    Write-Host ("  [OK][{0}] {1}" -f $Stage, $Message) -ForegroundColor Green
}

function Write-WarnNote {
    param([string]$Stage, [string]$Message)
    Write-Host ("  [WARN][{0}] {1}" -f $Stage, $Message) -ForegroundColor Yellow
}

function Write-ErrNotFound {
    param(
        [string]$Code,
        [string]$EnMissing,
        [string]$ViMissing,
        [string]$EnFix,
        [string]$ViFix
    )
    Write-Host ("[ERROR][{0}] {1} ({2})" -f $Code, $EnMissing, $ViMissing) -ForegroundColor Red
    Write-Host ("[FIX][{0}] {1} ({2})" -f $Code, $EnFix, $ViFix) -ForegroundColor Yellow
}

function Assert-Guard {
    param(
        [bool]$Condition,
        [string]$Code,
        [string]$EnMissing,
        [string]$ViMissing,
        [string]$EnFix,
        [string]$ViFix,
        [int]$ExitCode = 1
    )
    if (-not $Condition) {
        Write-ErrNotFound -Code $Code -EnMissing $EnMissing -ViMissing $ViMissing -EnFix $EnFix -ViFix $ViFix
        exit $ExitCode
    }
}

function Show-Usage {
    Write-Host "======================================================================"
    Write-Host "  C++20 & Raylib 5.5 Setup Bootstrapper"
    Write-Host "  Primary-Verified: Windows 10/11 x64 (win10+_x64)"
    Write-Host "  Best-Effort     : Windows 7 SP1 / 8 / 8.1 (win7-8.1_*, unverified)"
    Write-Host "======================================================================"
    Write-Host "Usage: install-cpp-raylib.cmd [options]"
    Write-Host "  --root <dir>         Override install root (or --root=<dir>; default D:\dev / C:\dev)"
    Write-Host "  --force              Re-download and re-extract existing components"
    Write-Host "  --skip-path          Do not update HKCU\Environment\Path or process PATH"
    Write-Host "  --skip-download      Reuse cached installers in <ROOT>\_downloads only"
    Write-Host "  --clean-downloads    Delete <ROOT>\_downloads after verified install"
    Write-Host "  --prefer-webclient   Prefer .NET HttpWebRequest transport first"
    Write-Host "  --prefer-curl        Prefer native curl.exe transport first"
    Write-Host "  --prefer-bits        Prefer Windows BITS transport first"
    Write-Host "  --check-only         Verify OS, TLS 1.2, drive, locks, and tools (read-only)"
    Write-Host "  --dry-run            Validate guards and print plan without mutating disk"
    Write-Host "  --help               Show this help message"
}

function Split-InstallerArgs {
    param([string]$RawArgs)
    $tokens = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($RawArgs)) {
        return ,([string[]]$tokens.ToArray([string]))
    }
    $argMatches = [regex]::Matches($RawArgs, '(?:"[^"]*"|[^\s"])+')
    if ($null -ne $argMatches) {
        foreach ($m in $argMatches) {
            if ($null -eq $m -or -not $m.Success) { continue }
            $unquoted = [regex]::Replace($m.Value, '"([^"]*)"', '$1')
            [void]$tokens.Add($unquoted)
        }
    }
    return ,([string[]]$tokens.ToArray([string]))
}

function Parse-InstallerOptionTokens {
    param([string[]]$Tokens)
    $opts = New-Object PSObject -Property @{
        Help            = $false
        DryRun          = $false
        CheckOnly       = $false
        SkipDownload    = $false
        SkipPath        = $false
        Force           = $false
        CleanDownloads  = $false
        PreferTransport = ''
        RootOverride    = $null
        ErrorMessage    = $null
    }

    if ($null -eq $Tokens -or $Tokens.Length -eq 0) {
        return $opts
    }

    $i = 0
    while ($i -lt $Tokens.Length) {
        $tok = $Tokens[$i]
        if ([string]::IsNullOrEmpty($tok)) {
            $i++
            continue
        }
        $low = $tok.ToLowerInvariant()
        if ($low -eq '--help' -or $low -eq '-help' -or $low -eq '-h' -or $low -eq '/?') {
            $opts.Help = $true
        } elseif ($low -eq '--dry-run' -or $low -eq '-dryrun') {
            $opts.DryRun = $true
        } elseif ($low -eq '--check-only' -or $low -eq '-checkonly') {
            $opts.CheckOnly = $true
        } elseif ($low -eq '--skip-download' -or $low -eq '-skipdownload') {
            $opts.SkipDownload = $true
        } elseif ($low -eq '--skip-path' -or $low -eq '-skippath') {
            $opts.SkipPath = $true
        } elseif ($low -eq '--force' -or $low -eq '-force') {
            $opts.Force = $true
        } elseif ($low -eq '--clean-downloads' -or $low -eq '-cleandownloads') {
            $opts.CleanDownloads = $true
        } elseif ($low -eq '--prefer-webclient' -or $low -eq '-prefer-webclient' -or $low -eq '-preferwebclient') {
            $opts.PreferTransport = 'WebClient'
        } elseif ($low -eq '--prefer-curl' -or $low -eq '-prefer-curl' -or $low -eq '-prefercurl') {
            $opts.PreferTransport = 'CurlExe'
        } elseif ($low -eq '--prefer-bits' -or $low -eq '-prefer-bits' -or $low -eq '-preferbits') {
            $opts.PreferTransport = 'BitsAdmin'
        } elseif ($low.StartsWith('--root=') -or $low.StartsWith('-root=')) {
            $eqIdx = $tok.IndexOf('=')
            $val = if ($eqIdx -ge 0) { $tok.Substring($eqIdx + 1) } else { '' }
            if ([string]::IsNullOrEmpty($val) -or $val.StartsWith('-')) {
                $opts.ErrorMessage = ("Invalid --root directory value: '{0}'" -f $val)
                return $opts
            }
            $opts.RootOverride = $val
        } elseif ($low -eq '--root' -or $low -eq '-root') {
            if (($i + 1) -ge $Tokens.Length) {
                $opts.ErrorMessage = 'Missing directory value after --root'
                return $opts
            }
            $i++
            $val = $Tokens[$i]
            if ([string]::IsNullOrEmpty($val) -or $val.StartsWith('-')) {
                $opts.ErrorMessage = ("Invalid --root directory value: '{0}'" -f $val)
                return $opts
            }
            $opts.RootOverride = $val
        } else {
            $opts.ErrorMessage = ("Unknown CLI option: {0}" -f $tok)
            return $opts
        }
        $i++
    }
    return $opts
}

function Parse-InstallerOptions {
    param([string]$RawArgs)
    [string[]]$tokens = Split-InstallerArgs -RawArgs $RawArgs
    return (Parse-InstallerOptionTokens -Tokens $tokens)
}

function Get-InstallerCliTokens {
    $countRaw = $env:ICRL_ARGC
    $argc = 0
    if (-not [string]::IsNullOrEmpty($countRaw) -and [int]::TryParse($countRaw, [ref]$argc) -and $argc -gt 0) {
        $list = New-Object System.Collections.ArrayList
        for ($idx = 0; $idx -lt $argc; $idx++) {
            $v = [System.Environment]::GetEnvironmentVariable(('ICRL_ARG_' + $idx))
            if ($null -eq $v) { $v = '' }
            [void]$list.Add($v)
        }
        return ,([string[]]$list.ToArray([string]))
    }
    [string[]]$split = Split-InstallerArgs -RawArgs $env:INSTALLER_ARGS
    return ,$split
}

function Test-WriteProbe {
    param([string]$DirPath)
    if ([string]::IsNullOrEmpty($DirPath)) { return $false }
    $createdDir = $false
    try {
        if (-not (Test-Path -LiteralPath $DirPath)) {
            [void](New-Item -ItemType Directory -Path $DirPath -Force)
            $createdDir = $true
        }
        $probeFile = Join-Path $DirPath ('.write-probe-' + [Guid]::NewGuid().ToString('N') + '.tmp')
        [System.IO.File]::WriteAllText($probeFile, 'ok', (New-Object System.Text.UTF8Encoding($false)))
        $readBack = [System.IO.File]::ReadAllText($probeFile, [System.Text.Encoding]::UTF8)
        Remove-Item -LiteralPath $probeFile -Force -ErrorAction SilentlyContinue
        if ($createdDir) {
            $remaining = @(Get-ChildItem -LiteralPath $DirPath -Force -ErrorAction SilentlyContinue)
            if ($remaining.Length -eq 0) {
                Remove-Item -LiteralPath $DirPath -Force -ErrorAction SilentlyContinue
            }
        }
        return ($readBack -eq 'ok')
    } catch {
        return $false
    }
}

function Test-MagicBytes {
    param(
        [string]$FilePath,
        [string]$ExpectedMagic
    )
    if ([string]::IsNullOrEmpty($FilePath) -or -not (Test-Path -LiteralPath $FilePath -PathType Leaf)) { return $false }
    $fs = $null
    try {
        $fs = [System.IO.File]::OpenRead($FilePath)
        if ($fs.Length -lt 2) { return $false }
        $b0 = $fs.ReadByte()
        $b1 = $fs.ReadByte()
        if ($ExpectedMagic -eq 'MZ') {
            return ($b0 -eq 0x4D -and $b1 -eq 0x5A)
        }
        if ($ExpectedMagic -eq 'PK') {
            return ($b0 -eq 0x50 -and $b1 -eq 0x4B)
        }
        return $false
    } catch {
        return $false
    } finally {
        if ($null -ne $fs) { $fs.Dispose() }
    }
}

function Get-FileSha256Hex {
    param([string]$FilePath)
    if ([string]::IsNullOrEmpty($FilePath) -or -not (Test-Path -LiteralPath $FilePath -PathType Leaf)) {
        return ''
    }
    $fs = $null
    $sha = $null
    try {
        $sha = [System.Security.Cryptography.SHA256]::Create()
        $fs = [System.IO.File]::OpenRead($FilePath)
        $hashBytes = $sha.ComputeHash($fs)
        return ([System.BitConverter]::ToString($hashBytes).Replace('-', '').ToLowerInvariant())
    } catch {
        return ''
    } finally {
        if ($null -ne $fs) { $fs.Dispose() }
        if ($null -ne $sha) { $sha.Clear() }
    }
}

function Invoke-NativeCapture {
    param(
        [string]$ExePath,
        [string[]]$ArgArray
    )
    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $rawOut = $null
    $exitCode = 1
    try {
        $argCount = if ($null -ne $ArgArray) { $ArgArray.Length } else { 0 }
        switch ($argCount) {
            0 { $rawOut = & $ExePath 2>&1 }
            1 { $rawOut = & $ExePath $ArgArray[0] 2>&1 }
            2 { $rawOut = & $ExePath $ArgArray[0] $ArgArray[1] 2>&1 }
            3 { $rawOut = & $ExePath $ArgArray[0] $ArgArray[1] $ArgArray[2] 2>&1 }
            4 { $rawOut = & $ExePath $ArgArray[0] $ArgArray[1] $ArgArray[2] $ArgArray[3] 2>&1 }
            default { $rawOut = & $ExePath @ArgArray 2>&1 }
        }
        if ($null -ne $LASTEXITCODE) {
            $exitCode = [int]$LASTEXITCODE
        } else {
            $exitCode = 0
        }
    } catch {
        $exitCode = 1
        $rawOut = @($_.Exception.Message)
    } finally {
        $ErrorActionPreference = $prevEap
    }

    $lines = New-Object System.Collections.ArrayList
    if ($null -ne $rawOut) {
        foreach ($entry in @($rawOut)) {
            if ($null -eq $entry) { continue }
            [void]$lines.Add($entry.ToString())
        }
    }
    return (New-Object PSObject -Property @{
        ExitCode = $exitCode
        Output   = ($lines.ToArray([string]) -join "`n")
    })
}

function Test-ZipArchiveIntegrity {
    param(
        [string]$UnzipExe,
        [string]$ArchivePath
    )
    if ([string]::IsNullOrEmpty($UnzipExe) -or -not (Test-Path -LiteralPath $UnzipExe -PathType Leaf)) {
        return (New-Object PSObject -Property @{ Checked = $false; Ok = $true; Output = '' })
    }
    $res = Invoke-NativeCapture -ExePath $UnzipExe -ArgArray @('-tq', $ArchivePath)
    return (New-Object PSObject -Property @{
        Checked = $true
        Ok      = ($res.ExitCode -eq 0)
        Output  = $res.Output
    })
}

function Test-ArtifactFile {
    param(
        [string]$FilePath,
        [long]$MinBytes = 0L,
        [string]$ExpectedMagic = '',
        [string]$Label = '',
        [long]$ExpectedBytes = 0L,
        [string]$ExpectedSha256 = '',
        [string]$UnzipExe = ''
    )
    $exists = (-not [string]::IsNullOrEmpty($FilePath)) -and (Test-Path -LiteralPath $FilePath -PathType Leaf)
    $byteLen = 0L
    if ($exists) {
        try {
            $fi = Get-Item -LiteralPath $FilePath -ErrorAction Stop
            $byteLen = [long]$fi.Length
        } catch {
            $byteLen = 0L
        }
    }

    if ($ExpectedBytes -gt 0L) {
        if (-not $exists -or $byteLen -ne $ExpectedBytes) {
            return (New-Object PSObject -Property @{
                IsValid    = $false
                FailCode   = 'DL01'
                ByteLength = $byteLen
                ActualSha  = ''
                EnMissing  = ("'{0}' exact size mismatch: expected {1} bytes, got {2}" -f $Label, $ExpectedBytes, $byteLen)
                ViMissing  = ("file '{0}' sai dung lượng: cần {1} bytes, nhận {2}" -f $Label, $ExpectedBytes, $byteLen)
                EnFix      = 'Delete partial files in _downloads\ and retry with stable internet.'
                ViFix      = 'Xóa file tải lỗi trong _downloads\ và thử tải lại.'
            })
        }
    } elseif ($MinBytes -gt 0L -and (-not $exists -or $byteLen -lt $MinBytes)) {
        return (New-Object PSObject -Property @{
            IsValid    = $false
            FailCode   = 'DL01'
            ByteLength = $byteLen
            ActualSha  = ''
            EnMissing  = ("'{0}' is incomplete: expected >= {1} bytes, got {2}" -f $Label, $MinBytes, $byteLen)
            ViMissing  = ("file '{0}' chưa đủ dung lượng >= {1} bytes (hiện {2})" -f $Label, $MinBytes, $byteLen)
            EnFix      = 'Delete partial files in _downloads\ and check internet connection.'
            ViFix      = 'Xóa file tải dở trong _downloads\ và kiểm tra kết nối mạng.'
        })
    } elseif (-not $exists) {
        return (New-Object PSObject -Property @{
            IsValid    = $false
            FailCode   = 'DL01'
            ByteLength = $byteLen
            ActualSha  = ''
            EnMissing  = ("Downloaded file '{0}' does not exist" -f $Label)
            ViMissing  = ("Không tìm thấy file '{0}'" -f $Label)
            EnFix      = 'Verify download directory permissions and retry.'
            ViFix      = 'Kiểm tra quyền ghi thư mục tải và thử lại.'
        })
    }

    if (-not [string]::IsNullOrEmpty($ExpectedMagic) -and -not (Test-MagicBytes -FilePath $FilePath -ExpectedMagic $ExpectedMagic)) {
        return (New-Object PSObject -Property @{
            IsValid    = $false
            FailCode   = 'DL02'
            ByteLength = $byteLen
            ActualSha  = ''
            EnMissing  = ("Invalid {0} binary/ZIP header signature in '{1}'" -f $ExpectedMagic, $Label)
            ViMissing  = ("Chữ ký file {0} trong '{1}' không hợp lệ" -f $ExpectedMagic, $Label)
            EnFix      = 'Proxy or captive portal may have returned HTML instead of binary; check URL access.'
            ViFix      = 'Mạng hoặc proxy có thể đã trả về HTML lỗi thay vì file nén; kiểm tra mạng và thử lại.'
        })
    }

    $actualSha = ''
    if (-not [string]::IsNullOrEmpty($ExpectedSha256)) {
        $expectedNorm = $ExpectedSha256.Trim().ToLowerInvariant()
        $actualSha = Get-FileSha256Hex -FilePath $FilePath
        if ([string]::IsNullOrEmpty($actualSha) -or $actualSha -ne $expectedNorm) {
            return (New-Object PSObject -Property @{
                IsValid    = $false
                FailCode   = 'DL03'
                ByteLength = $byteLen
                ActualSha  = $actualSha
                EnMissing  = ("SHA256 mismatch for '{0}': expected {1}, got {2}" -f $Label, $expectedNorm, $actualSha)
                ViMissing  = ("Mã kiểm tra SHA256 của '{0}' không khớp (kỳ vọng {1}, nhận {2})" -f $Label, $expectedNorm, $actualSha)
                EnFix      = 'Corrupt or tampered download detected; delete _downloads\ files and re-download.'
                ViFix      = 'File tải bị hỏng hoặc sai lệch; hãy xóa file trong _downloads\ và tải lại.'
            })
        }
    }

    if ($ExpectedMagic -eq 'PK' -and -not [string]::IsNullOrEmpty($UnzipExe) -and (Test-Path -LiteralPath $UnzipExe -PathType Leaf)) {
        $zipChk = Test-ZipArchiveIntegrity -UnzipExe $UnzipExe -ArchivePath $FilePath
        if ($zipChk.Checked -and -not $zipChk.Ok) {
            return (New-Object PSObject -Property @{
                IsValid    = $false
                FailCode   = 'DL04'
                ByteLength = $byteLen
                ActualSha  = $actualSha
                EnMissing  = ("Archive '{0}' failed unzip -tq integrity test ({1})" -f $Label, $zipChk.Output)
                ViMissing  = ("File nén '{0}' bị lỗi khi kiểm tra unzip -tq" -f $Label)
                EnFix      = 'Re-download the archive with --force.'
                ViFix      = 'Chạy lại với --force để tải lại file nén nguyên vẹn.'
            })
        }
    }

    return (New-Object PSObject -Property @{
        IsValid    = $true
        FailCode   = ''
        ByteLength = $byteLen
        ActualSha  = $actualSha
        EnMissing  = ''
        ViMissing  = ''
        EnFix      = ''
        ViFix      = ''
    })
}

function Write-Utf8NoBom {
    param(
        [string]$Path,
        [string]$Content
    )
    $parent = [System.IO.Path]::GetDirectoryName($Path)
    if (-not [string]::IsNullOrEmpty($parent) -and -not (Test-Path -LiteralPath $parent)) {
        [void](New-Item -ItemType Directory -Path $parent -Force)
    }
    $enc = New-Object System.Text.UTF8Encoding($false)
    [System.IO.File]::WriteAllText($Path, $Content, $enc)
}

function Escape-JsonValue {
    param([string]$Text)
    if ($null -eq $Text) { return '' }
    $s = $Text.Replace('\', '\\').Replace('"', '\"').Replace("`r", '\r').Replace("`n", '\n').Replace("`t", '\t')
    return $s
}

# ----------------------------------------------------------------------------
# Stage 2: :detect_os_arch — OS Version, UCRT & CPU Architecture Matrix
# ----------------------------------------------------------------------------
function Resolve-OsArchMatrix {
    param(
        [System.Version]$OsVer,
        [int]$SpMajor,
        [string]$ArchRaw
    )
    if ($null -eq $OsVer) {
        return (New-Object PSObject -Property @{
            IsSupported = $false
            FailCode    = 'OS01'
            EnMissing   = 'Unsupported Windows version (null); Windows 7 SP1 or newer is required'
            ViMissing   = 'Phiên bản Windows không xác định; cần Windows 7 SP1 trở lên'
            EnFix       = 'Upgrade operating system to Windows 7 SP1, 8.1, 10, or 11.'
            ViFix       = 'Nâng cấp hệ điều hành lên Windows 7 SP1, 8.1, 10 hoặc 11.'
            OsVersion   = $null
            Arch        = ''
            Track       = ''
            Artifacts   = @()
        })
    }

    $isWin7Plus = ($OsVer.Major -gt 6) -or ($OsVer.Major -eq 6 -and $OsVer.Minor -ge 1)
    if (-not $isWin7Plus) {
        return (New-Object PSObject -Property @{
            IsSupported = $false
            FailCode    = 'OS01'
            EnMissing   = ("Unsupported Windows version NT {0}.{1}; Windows 7 SP1+ is required" -f $OsVer.Major, $OsVer.Minor)
            ViMissing   = ("Phiên bản Windows NT {0}.{1} quá cũ; cần Windows 7 SP1 trở lên" -f $OsVer.Major, $OsVer.Minor)
            EnFix       = 'Upgrade operating system to Windows 7 SP1, 8.1, 10, or 11.'
            ViFix       = 'Nâng cấp hệ điều hành lên Windows 7 SP1, 8.1, 10 hoặc 11.'
            OsVersion   = $OsVer
            Arch        = ''
            Track       = ''
            Artifacts   = @()
        })
    }

    if ($null -eq $ArchRaw) { $ArchRaw = '' }
    $archUpper = $ArchRaw.Trim().ToUpperInvariant()
    $archNorm = ''
    if ($archUpper -eq 'AMD64' -or $archUpper -eq 'X64') {
        $archNorm = 'x64'
    } elseif ($archUpper -eq 'X86') {
        $archNorm = 'x86'
    }

    $supportedArchs = @('x86', 'x64')
    $isArchValid = ($archUpper -notmatch 'ARM64') -and ($supportedArchs -contains $archNorm)
    if (-not $isArchValid) {
        return (New-Object PSObject -Property @{
            IsSupported = $false
            FailCode    = 'OS02'
            EnMissing   = ("Unsupported CPU architecture '{0}'; only x86 and x64 are supported" -f $ArchRaw)
            ViMissing   = ("Kiến trúc CPU '{0}' không được hỗ trợ; chỉ hỗ trợ x86/x64" -f $ArchRaw)
            EnFix       = 'Run on an x86 or x64 Windows PC (ARM64 is unsupported).'
            ViFix       = 'Chạy trên máy tính Windows x86 hoặc x64 (không hỗ trợ ARM64).'
            OsVersion   = $OsVer
            Arch        = $archNorm
            Track       = ''
            Artifacts   = @()
        })
    }

    if ($OsVer.Major -eq 6 -and $OsVer.Minor -eq 1 -and $SpMajor -lt 1) {
        return (New-Object PSObject -Property @{
            IsSupported = $false
            FailCode    = 'OS03'
            EnMissing   = 'Windows 7 Service Pack 1 (SP1) is required'
            ViMissing   = 'Cần cài đặt bản vá Windows 7 Service Pack 1 (SP1)'
            EnFix       = 'Install Windows 7 SP1 before running this installer.'
            ViFix       = 'Cài đặt Windows 7 SP1 trước khi chạy trình cài đặt này.'
            OsVersion   = $OsVer
            Arch        = $archNorm
            Track       = ''
            Artifacts   = @()
        })
    }

    $isLegacyWin = ($OsVer.Major -eq 6 -and $OsVer.Minor -ge 1 -and $OsVer.Minor -le 3)
    $track = ''
    $artifacts = @()

    if ($isLegacyWin -and $archNorm -eq 'x64') {
        $track = 'win7-8.1_x64'
        $artifacts = @(
            (New-Object PSObject -Property @{
                Key = 'w64devkit'; FileName = 'w64devkit-x64-2.11.0.7z.exe'; Version = 'v2.11.0'
                Url = 'https://github.com/skeeto/w64devkit/releases/download/v2.11.0/w64devkit-x64-2.11.0.7z.exe'
                ExpectedBytes = 68801240L; MinBytes = 68801240L; Magic = 'MZ'
                Sha256 = '54c2bb9962e8a30c8270e34c5efc3d5fee579f53087fa7d435b95fbba2af7b2b'
            }),
            (New-Object PSObject -Property @{
                Key = 'vscode'; FileName = 'VSCode-win32-x64-1.70.2.zip'; Version = '1.70.2'
                Url = 'https://update.code.visualstudio.com/1.70.2/win32-x64-archive/stable'
                ExpectedBytes = 116142817L; MinBytes = 116142817L; Magic = 'PK'
                Sha256 = '3b20ef59eb1e6446e8c3ed65ada0af4531e52aa6f8add052a7f5740221e76323'
            }),
            (New-Object PSObject -Property @{
                Key = 'cpptools'; FileName = 'cpptools-win64-1.14.5.vsix'; Version = 'v1.14.5'
                Url = 'https://github.com/microsoft/vscode-cpptools/releases/download/v1.14.5/cpptools-win64.vsix'
                ExpectedBytes = 86893402L; MinBytes = 86893402L; Magic = 'PK'
                Sha256 = 'bba05484e27e046070dd3cbfac10d321d6701d82bbf5dcb011c5ed9d7185c455'
            }),
            (New-Object PSObject -Property @{
                Key = 'raylib'; FileName = 'raylib-5.5_win64_mingw-w64.zip'; Version = '5.5'
                Url = 'https://github.com/raysan5/raylib/releases/download/5.5/raylib-5.5_win64_mingw-w64.zip'
                ExpectedBytes = 1691618L; MinBytes = 1691618L; Magic = 'PK'
                Sha256 = 'fe8feda1b92fc02826e2d19c631d648fd0563b93b144893fe18140e9fe4fb6fd'
            })
        )
    } elseif ($isLegacyWin -and $archNorm -eq 'x86') {
        $track = 'win7-8.1_x86'
        $artifacts = @(
            (New-Object PSObject -Property @{
                Key = 'w64devkit'; FileName = 'w64devkit-x86-2.11.0.7z.exe'; Version = 'v2.11.0'
                Url = 'https://github.com/skeeto/w64devkit/releases/download/v2.11.0/w64devkit-x86-2.11.0.7z.exe'
                ExpectedBytes = 62665208L; MinBytes = 62665208L; Magic = 'MZ'
                Sha256 = 'f7e8c79eacc4cbdd718a4cbb6519f2f370311017dc08f7750abedb4340d1b65d'
            }),
            (New-Object PSObject -Property @{
                Key = 'vscode'; FileName = 'VSCode-win32-ia32-1.70.2.zip'; Version = '1.70.2'
                Url = 'https://update.code.visualstudio.com/1.70.2/win32-archive/stable'
                ExpectedBytes = 110386694L; MinBytes = 110386694L; Magic = 'PK'
                Sha256 = '33aee343f24390abfc3d358bc6ab8afd893f54f0200cb1b9cfd6baaa3c153b03'
            }),
            (New-Object PSObject -Property @{
                Key = 'cpptools'; FileName = 'cpptools-win32-1.14.5.vsix'; Version = 'v1.14.5'
                Url = 'https://github.com/microsoft/vscode-cpptools/releases/download/v1.14.5/cpptools-win32.vsix'
                ExpectedBytes = 80523851L; MinBytes = 80523851L; Magic = 'PK'
                Sha256 = 'e8f9fdd47026c21fc2e7ad6df6c3fca9a524a0bb8cf7b5f4329959469800dc8c'
            }),
            (New-Object PSObject -Property @{
                Key = 'raylib'; FileName = 'raylib-5.5_win32_mingw-w64.zip'; Version = '5.5'
                Url = 'https://github.com/raysan5/raylib/releases/download/5.5/raylib-5.5_win32_mingw-w64.zip'
                ExpectedBytes = 814893L; MinBytes = 814893L; Magic = 'PK'
                Sha256 = '150379531e1f4bf58fc92560e486ba7ca878027b1116f71e4eae4f84aed24c6c'
            })
        )
    } elseif ($archNorm -eq 'x86') {
        $track = 'win10+_x86'
        $artifacts = @(
            (New-Object PSObject -Property @{
                Key = 'w64devkit'; FileName = 'w64devkit-x86-2.11.0.7z.exe'; Version = 'v2.11.0'
                Url = 'https://github.com/skeeto/w64devkit/releases/download/v2.11.0/w64devkit-x86-2.11.0.7z.exe'
                ExpectedBytes = 62665208L; MinBytes = 62665208L; Magic = 'MZ'
                Sha256 = 'f7e8c79eacc4cbdd718a4cbb6519f2f370311017dc08f7750abedb4340d1b65d'
            }),
            (New-Object PSObject -Property @{
                Key = 'vscode'; FileName = 'VSCode-win32-ia32-1.83.1.zip'; Version = '1.83.1'
                Url = 'https://update.code.visualstudio.com/1.83.1/win32-archive/stable'
                ExpectedBytes = 126256290L; MinBytes = 126256290L; Magic = 'PK'
                Sha256 = '91f1e91dfc17caaa23d7c0bdf889581b79621362eb10bda00ed0a9bb0c13ff77'
            }),
            (New-Object PSObject -Property @{
                Key = 'cpptools'; FileName = 'cpptools-windows-x86-1.21.6.vsix'; Version = 'v1.21.6'
                Url = 'https://github.com/microsoft/vscode-cpptools/releases/download/v1.21.6/cpptools-windows-x86.vsix'
                ExpectedBytes = 84079443L; MinBytes = 84079443L; Magic = 'PK'
                Sha256 = '20dc748f4c9fea92d7cf65e45d16bebcedb7a067c40fd2388e1d3091d798ebe9'
            }),
            (New-Object PSObject -Property @{
                Key = 'raylib'; FileName = 'raylib-5.5_win32_mingw-w64.zip'; Version = '5.5'
                Url = 'https://github.com/raysan5/raylib/releases/download/5.5/raylib-5.5_win32_mingw-w64.zip'
                ExpectedBytes = 814893L; MinBytes = 814893L; Magic = 'PK'
                Sha256 = '150379531e1f4bf58fc92560e486ba7ca878027b1116f71e4eae4f84aed24c6c'
            })
        )
    } else {
        $track = 'win10+_x64'
        $artifacts = @(
            (New-Object PSObject -Property @{
                Key = 'w64devkit'; FileName = 'w64devkit-x64-2.11.0.7z.exe'; Version = 'v2.11.0'
                Url = 'https://github.com/skeeto/w64devkit/releases/download/v2.11.0/w64devkit-x64-2.11.0.7z.exe'
                ExpectedBytes = 68801240L; MinBytes = 68801240L; Magic = 'MZ'
                Sha256 = '54c2bb9962e8a30c8270e34c5efc3d5fee579f53087fa7d435b95fbba2af7b2b'
            }),
            (New-Object PSObject -Property @{
                Key = 'vscode'; FileName = 'VSCode-win32-x64-1.98.2.zip'; Version = '1.98.2'
                Url = 'https://update.code.visualstudio.com/1.98.2/win32-x64-archive/stable'
                ExpectedBytes = 150607136L; MinBytes = 150607136L; Magic = 'PK'
                Sha256 = '8e53f5792a206a7683353926bdb3beb6f3b098063088655955f4aafe5d9945ef'
            }),
            (New-Object PSObject -Property @{
                Key = 'cpptools'; FileName = 'cpptools-windows-x64-1.30.5.vsix'; Version = 'v1.30.5'
                Url = 'https://github.com/microsoft/vscode-cpptools/releases/download/v1.30.5/cpptools-windows-x64.vsix'
                ExpectedBytes = 95153410L; MinBytes = 95153410L; Magic = 'PK'
                Sha256 = '5a488ba08e5561fadccef725e941fdef07034416559cdac6a30d61028440cc56'
            }),
            (New-Object PSObject -Property @{
                Key = 'raylib'; FileName = 'raylib-5.5_win64_mingw-w64.zip'; Version = '5.5'
                Url = 'https://github.com/raysan5/raylib/releases/download/5.5/raylib-5.5_win64_mingw-w64.zip'
                ExpectedBytes = 1691618L; MinBytes = 1691618L; Magic = 'PK'
                Sha256 = 'fe8feda1b92fc02826e2d19c631d648fd0563b93b144893fe18140e9fe4fb6fd'
            })
        )
    }

    return (New-Object PSObject -Property @{
        IsSupported = $true
        FailCode    = ''
        EnMissing   = ''
        ViMissing   = ''
        EnFix       = ''
        ViFix       = ''
        OsVersion   = $OsVer
        Arch        = $archNorm
        Track       = $track
        Artifacts   = $artifacts
    })
}

function Get-RegistryOsVersionFallback {
    $regPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
    $ver = $null
    $spFromReg = 0
    if (Test-Path -LiteralPath $regPath) {
        try {
            $props = Get-ItemProperty -LiteralPath $regPath -ErrorAction Stop
            $buildNum = 0
            if ($null -ne $props.CurrentBuildNumber) {
                [void][int]::TryParse([string]$props.CurrentBuildNumber, [ref]$buildNum)
            }
            if ($null -ne $props.CurrentMajorVersionNumber) {
                $maj = [int]$props.CurrentMajorVersionNumber
                $min = if ($null -ne $props.CurrentMinorVersionNumber) { [int]$props.CurrentMinorVersionNumber } else { 0 }
                $ver = New-Object System.Version($maj, $min, $buildNum, 0)
            } elseif (-not [string]::IsNullOrEmpty([string]$props.CurrentVersion)) {
                $parsed = New-Object System.Version([string]$props.CurrentVersion)
                $ver = New-Object System.Version($parsed.Major, $parsed.Minor, $buildNum, 0)
            }
            if (-not [string]::IsNullOrEmpty([string]$props.CSDVersion)) {
                if (([string]$props.CSDVersion) -match 'Service Pack\s+(\d+)') {
                    [void][int]::TryParse($matches[1], [ref]$spFromReg)
                }
            }
        } catch {
            $ver = $null
        }
    }
    if ($spFromReg -eq 0) {
        $winKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Windows'
        if (Test-Path -LiteralPath $winKey) {
            try {
                $wProps = Get-ItemProperty -LiteralPath $winKey -ErrorAction Stop
                if ($null -ne $wProps.CSDVersion) {
                    $csdDword = [int]$wProps.CSDVersion
                    $spFromReg = [int][Math]::Floor($csdDword / 256)
                }
            } catch {
                $spFromReg = 0
            }
        }
    }
    return (New-Object PSObject -Property @{
        Version = $ver
        SpMajor = $spFromReg
    })
}

function Invoke-DetectOsArch {
    Write-Step '2/10' 'Detecting Windows version and CPU architecture... (Kiểm tra Windows & CPU...)'

    $osObj = $null
    try {
        $osObj = Get-WmiObject -Class Win32_OperatingSystem -ErrorAction Stop
    } catch {
        $osObj = $null
        Write-WarnNote '2/10' ("WMI Win32_OperatingSystem unavailable, using Registry fallback ({0})" -f $_.Exception.Message)
    }

    $osVer = [System.Environment]::OSVersion.Version
    if ($null -ne $osObj -and -not [string]::IsNullOrEmpty($osObj.Version)) {
        try {
            $wmiVer = New-Object System.Version($osObj.Version)
            if ($wmiVer -gt $osVer) {
                $osVer = $wmiVer
            }
        } catch {
            Write-WarnNote '2/10' ("Could not parse WMI OS version '{0}': {1}" -f $osObj.Version, $_.Exception.Message)
        }
    }

    $regFallback = Get-RegistryOsVersionFallback
    if ($null -ne $regFallback -and $null -ne $regFallback.Version) {
        if ($null -eq $osObj -or $regFallback.Version -gt $osVer) {
            $osVer = $regFallback.Version
        }
    }

    $archRaw = $env:PROCESSOR_ARCHITECTURE
    if (-not [string]::IsNullOrEmpty($env:PROCESSOR_ARCHITEW6432)) {
        $archRaw = $env:PROCESSOR_ARCHITEW6432
    }
    if ($null -eq $archRaw) { $archRaw = '' }

    $spMajor = 0
    if ($null -ne $osObj -and $null -ne $osObj.ServicePackMajorVersion) {
        $spMajor = [int]$osObj.ServicePackMajorVersion
    } elseif ($null -ne $regFallback) {
        $spMajor = [int]$regFallback.SpMajor
    }

    $meta = Resolve-OsArchMatrix -OsVer $osVer -SpMajor $spMajor -ArchRaw $archRaw
    Assert-Guard $meta.IsSupported $meta.FailCode $meta.EnMissing $meta.ViMissing $meta.EnFix $meta.ViFix

    $ucrtReady = $true
    if ($meta.OsVersion.Major -eq 6 -and $meta.OsVersion.Minor -eq 1 -and -not [string]::IsNullOrEmpty($env:SystemRoot)) {
        $ucrtSys32 = Join-Path (Join-Path $env:SystemRoot 'System32') 'ucrtbase.dll'
        $ucrtReady = Test-Path -LiteralPath $ucrtSys32 -PathType Leaf
        if (-not $ucrtReady) {
            Write-WarnNote '2/10' 'Win7 ucrtbase.dll not found in System32. Install KB2999226 (Universal CRT) so VS Code & cpptools run smoothly. (Thiếu ucrtbase.dll trên Win7; nên cài KB2999226 để VS Code hoạt động ổn định.)'
        }
    }
    Add-Member -InputObject $meta -MemberType NoteProperty -Name 'UcrtReady' -Value $ucrtReady -Force

    Write-Ok '2/10' ("OS NT {0}.{1} | Arch {2} | Track {3}" -f $meta.OsVersion.Major, $meta.OsVersion.Minor, $meta.Arch, $meta.Track)
    if ($meta.Track -like 'win7-8.1_*') {
        Write-WarnNote -Stage '2/10' -Message 'Legacy Windows 7/8/8.1 runs in best-effort unverified mode; Windows 10/11 is recommended (Windows 7/8/8.1 chạy ở chế độ thử nghiệm best-effort, chưa kiểm chứng thực tế; khuyến nghị dùng Windows 10/11).'
    }
    return $meta
}

# ----------------------------------------------------------------------------
# Stage 3: :check_netfx_tls — Multi-Tier HTTPS TLS 1.2 Transport Detection
# ----------------------------------------------------------------------------
function Find-NativeExe {
    param([string]$ExeName)
    if ([string]::IsNullOrEmpty($ExeName)) { return $null }
    if (-not [string]::IsNullOrEmpty($env:SystemRoot)) {
        $sysCand = Join-Path (Join-Path $env:SystemRoot 'System32') $ExeName
        if (Test-Path -LiteralPath $sysCand -PathType Leaf) {
            return $sysCand
        }
    }
    if (-not [string]::IsNullOrEmpty($env:PATH)) {
        foreach ($dir in @($env:PATH -split ';')) {
            if ([string]::IsNullOrEmpty($dir)) { continue }
            $trimmed = $dir.Trim().Trim('"')
            if ([string]::IsNullOrEmpty($trimmed)) { continue }
            try {
                $cand = Join-Path $trimmed $ExeName
                if (Test-Path -LiteralPath $cand -PathType Leaf) {
                    return $cand
                }
            } catch {
                Write-WarnNote '3/10' ("PATH entry scan skipped '{0}': {1}" -f $trimmed, $_.Exception.Message)
            }
        }
    }
    return $null
}

function Resolve-ForcedTransport {
    $raw = $env:ICRL_FORCE_TRANSPORT
    if ([string]::IsNullOrEmpty($raw)) { return '' }
    $norm = $raw.Trim().ToLowerInvariant()
    if ($norm -eq 'webclient') { return 'WebClient' }
    if ($norm -eq 'curl' -or $norm -eq 'curlexe') { return 'CurlExe' }
    if ($norm -eq 'bits' -or $norm -eq 'bitsadmin') { return 'BitsAdmin' }
    if ($norm -eq 'none') { return 'None' }
    Write-WarnNote '3/10' ("Ignoring unrecognized ICRL_FORCE_TRANSPORT='{0}'" -f $raw)
    return ''
}

function Test-ServiceRunnable {
    param([string]$ServiceName)
    if ([string]::IsNullOrEmpty($ServiceName)) {
        return (New-Object PSObject -Property @{ Ok = $false; Reason = 'empty service name' })
    }
    $svc = $null
    try {
        $svc = Get-Service -Name $ServiceName -ErrorAction SilentlyContinue
    } catch {
        $svc = $null
    }
    if ($null -eq $svc) {
        return (New-Object PSObject -Property @{ Ok = $false; Reason = ("service '{0}' not found" -f $ServiceName) })
    }
    $startMode = -1
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$ServiceName"
    if (Test-Path -LiteralPath $regPath) {
        try {
            $props = Get-ItemProperty -LiteralPath $regPath -ErrorAction Stop
            if ($null -ne $props.Start) {
                $startMode = [int]$props.Start
            }
        } catch {
            $startMode = -1
        }
    }
    if ($startMode -eq 4) {
        return (New-Object PSObject -Property @{ Ok = $false; Reason = ("service '{0}' is Disabled (Start=4)" -f $ServiceName) })
    }
    return (New-Object PSObject -Property @{
        Ok     = $true
        Reason = ("{0} ({1}, Start={2})" -f $ServiceName, $svc.Status, $startMode)
    })
}

function Test-WinHttpDefaultSecureProtocols {
    $subPath = 'SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp'
    $is64Os = ([IntPtr]::Size -eq 8) -or (-not [string]::IsNullOrEmpty($env:PROCESSOR_ARCHITEW6432))
    $regViewType = 'Microsoft.Win32.RegistryView' -as [type]

    $has64 = $false
    $has32 = $false
    $errList = New-Object System.Collections.ArrayList

    if ($null -ne $regViewType) {
        if ($is64Os) {
            $base64 = $null
            $k64 = $null
            try {
                $base64 = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry64)
                $k64 = $base64.OpenSubKey($subPath, $false)
                if ($null -ne $k64) {
                    $v64 = $k64.GetValue('DefaultSecureProtocols', $null)
                    if ($null -ne $v64 -and (([int]$v64 -band 2048) -eq 2048)) {
                        $has64 = $true
                    }
                }
            } catch {
                [void]$errList.Add('64-bit: ' + $_.Exception.Message)
            } finally {
                if ($null -ne $k64) { $k64.Close() }
                if ($null -ne $base64) { $base64.Close() }
            }
        }

        $base32 = $null
        $k32 = $null
        try {
            $base32 = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, [Microsoft.Win32.RegistryView]::Registry32)
            $k32 = $base32.OpenSubKey($subPath, $false)
            if ($null -ne $k32) {
                $v32 = $k32.GetValue('DefaultSecureProtocols', $null)
                if ($null -ne $v32 -and (([int]$v32 -band 2048) -eq 2048)) {
                    $has32 = $true
                }
            }
        } catch {
            [void]$errList.Add('32-bit: ' + $_.Exception.Message)
        } finally {
            if ($null -ne $k32) { $k32.Close() }
            if ($null -ne $base32) { $base32.Close() }
        }
    } else {
        $nativePath = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp'
        $wowPath = 'HKLM:\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Internet Settings\WinHttp'
        if (Test-Path -LiteralPath $nativePath) {
            try {
                $np = Get-ItemProperty -LiteralPath $nativePath -ErrorAction Stop
                if ($null -ne $np.DefaultSecureProtocols -and (([int]$np.DefaultSecureProtocols -band 2048) -eq 2048)) {
                    if ($is64Os) { $has64 = $true } else { $has32 = $true }
                }
            } catch {
                [void]$errList.Add('native: ' + $_.Exception.Message)
            }
        }
        if ($is64Os -and (Test-Path -LiteralPath $wowPath)) {
            try {
                $wp = Get-ItemProperty -LiteralPath $wowPath -ErrorAction Stop
                if ($null -ne $wp.DefaultSecureProtocols -and (([int]$wp.DefaultSecureProtocols -band 2048) -eq 2048)) {
                    $has32 = $true
                }
            } catch {
                [void]$errList.Add('Wow6432Node: ' + $_.Exception.Message)
            }
        }
    }

    $ok = if ($is64Os) { $has64 } else { $has32 }
    $note = ''
    if (-not $ok) {
        if ($is64Os) {
            $note = ("Win7 WinHttp DefaultSecureProtocols lacks 0x800 (64-bit={0}, Wow6432Node={1}; install KB3140245 EasyFix)" -f $has64, $has32)
        } else {
            $note = "Win7 WinHttp DefaultSecureProtocols lacks 0x800 (install KB3140245 EasyFix)"
        }
        if ($errList.Count -gt 0) {
            $note = $note + ' [' + ($errList.ToArray([string]) -join '; ') + ']'
        }
    } elseif ($is64Os -and -not $has32) {
        $note = '64-bit WinHttp 0x800 OK (note: Wow6432Node lacks 0x800)'
    }
    return (New-Object PSObject -Property @{
        Ok    = $ok
        Has64 = $has64
        Has32 = $has32
        Note  = $note
    })
}

function Resolve-TransportOrder {
    param(
        [PSObject]$Capabilities,
        [string]$PreferTransport
    )
    $base = @('WebClient', 'CurlExe', 'BitsAdmin')
    $ordered = New-Object System.Collections.ArrayList
    if (-not [string]::IsNullOrEmpty($PreferTransport) -and ($base -contains $PreferTransport)) {
        [void]$ordered.Add($PreferTransport)
    }
    foreach ($t in $base) {
        if (-not $ordered.Contains($t)) {
            [void]$ordered.Add($t)
        }
    }

    $active = New-Object System.Collections.ArrayList
    foreach ($t in $ordered) {
        if ($null -eq $Capabilities) { continue }
        if ($t -eq 'WebClient' -and $Capabilities.WebClientOk) {
            [void]$active.Add($t)
        } elseif ($t -eq 'CurlExe' -and $Capabilities.CurlOk) {
            [void]$active.Add($t)
        } elseif ($t -eq 'BitsAdmin' -and $Capabilities.BitsOk) {
            [void]$active.Add($t)
        }
    }
    return ,([string[]]$active.ToArray([string]))
}

function Resolve-DownloadCapabilities {
    param(
        [System.Version]$OsVersion,
        [bool]$DryRun,
        [bool]$SkipDownload,
        [string]$PreferTransport = ''
    )
    $forced = Resolve-ForcedTransport
    $clrMajor = [System.Environment]::Version.Major

    # --- Tier 1: .NET 4.5+ HttpWebRequest + TLS 1.2 (3072) ---
    $netfxRelease = 0
    $webClientOk = $false
    $webClientCode = ''
    $webClientReason = ''

    if (-not [string]::IsNullOrEmpty($forced) -and $forced -ne 'WebClient') {
        $webClientCode = 'OVERRIDE'
        $webClientReason = ("disabled by ICRL_FORCE_TRANSPORT={0}" -f $forced)
    } elseif ($clrMajor -lt 4) {
        $webClientCode = 'NET01'
        $webClientReason = ("PowerShell is running on CLR {0}; CLR 4.0+ (.NET 4.5+) is required for Tier 1 TLS 1.2" -f [System.Environment]::Version.ToString())
    } else {
        $netfxOk = $false
        $netfxErr = ''
        $ndpPath = 'HKLM:\SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full'
        if (Test-Path -LiteralPath $ndpPath) {
            try {
                $ndpProps = Get-ItemProperty -LiteralPath $ndpPath -ErrorAction Stop
                if ($null -ne $ndpProps.Release) {
                    $netfxRelease = [int]$ndpProps.Release
                    if ($netfxRelease -ge 378389) {
                        $netfxOk = $true
                    }
                }
            } catch {
                $netfxOk = $false
                $netfxErr = $_.Exception.Message
            }
        }
        if (-not $netfxOk) {
            $webClientCode = 'NET01'
            $webClientReason = if ([string]::IsNullOrEmpty($netfxErr)) {
                ".NET Framework 4.5+ not found (Release={0}, required >= 378389)" -f $netfxRelease
            } else {
                ".NET Framework 4.5+ registry check failed (Release={0}, {1})" -f $netfxRelease, $netfxErr
            }
        } else {
            $tlsSetOk = $false
            $tlsErr = ''
            try {
                $tls12 = [System.Enum]::ToObject([System.Net.SecurityProtocolType], 3072)
                [System.Net.ServicePointManager]::SecurityProtocol = $tls12
                $currentProto = [int][System.Net.ServicePointManager]::SecurityProtocol
                if (($currentProto -band 3072) -eq 3072) {
                    $tlsSetOk = $true
                }
            } catch {
                $tlsSetOk = $false
                $tlsErr = $_.Exception.Message
            }
            if (-not $tlsSetOk) {
                $webClientCode = 'TLS01'
                $webClientReason = ("TLS 1.2 SecurityProtocol=3072 unavailable{0}" -f $(if ([string]::IsNullOrEmpty($tlsErr)) { '' } else { ': ' + $tlsErr }))
            } elseif ($DryRun -or $SkipDownload) {
                $webClientOk = $true
                $webClientReason = (".NET Release={0}, TLS 1.2 (3072) ready" -f $netfxRelease)
            } else {
                $allProbesOk = $true
                $probeFailures = New-Object System.Collections.ArrayList
                $probeUrls = @('https://update.code.visualstudio.com/1.98.2/win32-x64-archive/stable', 'https://github.com')
                foreach ($u in $probeUrls) {
                    $resp = $null
                    try {
                        $req = [System.Net.HttpWebRequest]([System.Net.WebRequest]::Create($u))
                        $req.Method = 'HEAD'
                        $req.Timeout = 20000
                        $req.ReadWriteTimeout = 30000
                        $req.AllowAutoRedirect = $true
                        $req.UserAgent = 'AICodingTutorialFactory-CppSetup/1.0'
                        $sysProxy = [System.Net.WebRequest]::GetSystemWebProxy()
                        if ($null -ne $sysProxy) {
                            $sysProxy.Credentials = [System.Net.CredentialCache]::DefaultCredentials
                            $req.Proxy = $sysProxy
                        }
                        $resp = $req.GetResponse()
                        $code = [int]$resp.StatusCode
                        if ($code -lt 200 -or $code -ge 400) {
                            $allProbesOk = $false
                            [void]$probeFailures.Add(("{0} returned HTTP {1}" -f $u, $code))
                        }
                    } catch {
                        $allProbesOk = $false
                        [void]$probeFailures.Add(("{0} ({1})" -f $u, $_.Exception.Message))
                    } finally {
                        if ($null -ne $resp) { $resp.Close() }
                    }
                }
                if ($allProbesOk) {
                    $webClientOk = $true
                    $webClientReason = (".NET Release={0}, TLS 1.2 HEAD probes OK (VS Code CDN + GitHub)" -f $netfxRelease)
                } else {
                    $webClientCode = 'TLS02'
                    $webClientReason = ("HTTPS TLS 1.2 HEAD probe failed: {0}" -f ($probeFailures.ToArray([string]) -join '; '))
                }
            }
        }
    }

    # --- Tier 2: Native curl.exe ---
    $curlPath = $null
    $curlOk = $false
    $curlReason = ''
    if (-not [string]::IsNullOrEmpty($forced) -and $forced -ne 'CurlExe') {
        $curlReason = ("disabled by ICRL_FORCE_TRANSPORT={0}" -f $forced)
    } else {
        $curlPath = Find-NativeExe -ExeName 'curl.exe'
        if ([string]::IsNullOrEmpty($curlPath)) {
            $curlReason = 'curl.exe binary not found in System32 or PATH'
        } elseif ($DryRun -or $SkipDownload) {
            $curlOk = $true
            $curlReason = ("binary ready at {0}" -f $curlPath)
        } else {
            try {
                $curlProbeArgs = '-sIL --fail --max-time 15 -A "AICodingTutorialFactory-CppSetup/1.0" -o NUL "https://github.com"'
                $cProc = Start-Process -FilePath $curlPath -ArgumentList $curlProbeArgs -Wait -PassThru -WindowStyle Hidden
                $cExit = if ($null -ne $cProc) { [int]$cProc.ExitCode } else { -1 }
                if ($cExit -eq 0) {
                    $curlOk = $true
                    $curlReason = ("HEAD probe OK via {0}" -f $curlPath)
                } else {
                    $curlReason = ("curl.exe HEAD probe failed (exit={0})" -f $cExit)
                }
            } catch {
                $curlOk = $false
                $curlReason = ("curl.exe launch failed ({0})" -f $_.Exception.Message)
            }
        }
    }

    # --- Tier 3: bitsadmin.exe + BITS/NlaSvc + WinHTTP TLS 1.2 ---
    $bitsPath = $null
    $bitsOk = $false
    $bitsReason = ''
    if (-not [string]::IsNullOrEmpty($forced) -and $forced -ne 'BitsAdmin') {
        $bitsReason = ("disabled by ICRL_FORCE_TRANSPORT={0}" -f $forced)
    } else {
        $bitsPath = Find-NativeExe -ExeName 'bitsadmin.exe'
        if ([string]::IsNullOrEmpty($bitsPath)) {
            $bitsReason = 'bitsadmin.exe binary not found in System32 or PATH'
        } else {
            $bitsSvc = Test-ServiceRunnable -ServiceName 'BITS'
            $nlaSvc = Test-ServiceRunnable -ServiceName 'NlaSvc'
            if (-not $bitsSvc.Ok -or -not $nlaSvc.Ok) {
                $bitsReason = ("service dependency unhealthy (BITS: {0}; NlaSvc: {1})" -f $bitsSvc.Reason, $nlaSvc.Reason)
            } else {
                $isWin7 = ($null -ne $OsVersion) -and ($OsVersion.Major -eq 6 -and $OsVersion.Minor -eq 1)
                $winHttpRegOk = $true
                $winHttpRegNote = ''
                if ($isWin7) {
                    $whChk = Test-WinHttpDefaultSecureProtocols
                    $winHttpRegOk = $whChk.Ok
                    $winHttpRegNote = $whChk.Note
                }

                if ($DryRun -or $SkipDownload) {
                    if ($isWin7 -and -not $winHttpRegOk) {
                        $bitsOk = $false
                        $bitsReason = $winHttpRegNote
                    } else {
                        $bitsOk = $true
                        $bitsReason = ("binary & services ready ({0}; {1})" -f $bitsSvc.Reason, $nlaSvc.Reason)
                        if (-not [string]::IsNullOrEmpty($winHttpRegNote)) {
                            $bitsReason = $bitsReason + '; ' + $winHttpRegNote
                        }
                    }
                } else {
                    $wh = $null
                    try {
                        $wh = New-Object -ComObject WinHttp.WinHttpRequest.5.1
                        $wh.SetTimeouts(5000, 5000, 5000, 15000)
                        $wh.Open('HEAD', 'https://github.com', $false)
                        $wh.Send()
                        $whStatus = [int]$wh.Status
                        if ($whStatus -ge 200 -and $whStatus -lt 400) {
                            if ($isWin7 -and -not $winHttpRegOk) {
                                $bitsOk = $false
                                $bitsReason = $winHttpRegNote
                            } else {
                                $bitsOk = $true
                                $bitsReason = ("WinHttp TLS HEAD OK (HTTP {0}) & services healthy" -f $whStatus)
                                if (-not [string]::IsNullOrEmpty($winHttpRegNote)) {
                                    $bitsReason = $bitsReason + '; ' + $winHttpRegNote
                                }
                            }
                        } else {
                            $bitsReason = ("WinHttp HEAD returned HTTP {0}" -f $whStatus)
                        }
                    } catch {
                        $whErr = $_.Exception.Message
                        if ($whErr -match 'WinHttp\.WinHttpRequest' -or $whErr -match 'CLSID' -or $whErr -match 'Cannot create') {
                            if ($isWin7 -and -not $winHttpRegOk) {
                                $bitsOk = $false
                                $bitsReason = ("{0}; WinHttp COM unavailable ({1})" -f $winHttpRegNote, $whErr)
                            } else {
                                $bitsOk = $true
                                $bitsReason = ("bitsadmin & services healthy (WinHttp COM probe unavailable: {0})" -f $whErr)
                            }
                        } else {
                            $bitsOk = $false
                            if ($isWin7 -and -not $winHttpRegOk) {
                                $bitsReason = ("{0}; WinHttp probe failed ({1})" -f $winHttpRegNote, $whErr)
                            } else {
                                $bitsReason = ("WinHttp TLS 1.2 probe failed ({0})" -f $whErr)
                            }
                        }
                    } finally {
                        if ($null -ne $wh) {
                            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($wh) } catch { Write-WarnNote '3/10' ("WinHttp COM release warning: {0}" -f $_.Exception.Message) }
                        }
                    }
                }
            }
        }
    }

    $caps = New-Object PSObject -Property @{
        NetFxRelease     = $netfxRelease
        ClrMajor         = $clrMajor
        WebClientOk      = $webClientOk
        WebClientCode    = $webClientCode
        WebClientReason  = $webClientReason
        CurlOk           = $curlOk
        CurlPath         = $curlPath
        CurlReason       = $curlReason
        BitsOk           = $bitsOk
        BitsPath         = $bitsPath
        BitsReason       = $bitsReason
        ForcedTransport  = $forced
        ActiveTransports = @()
        HasAnyTransport  = $false
    }
    [string[]]$activeOrder = Resolve-TransportOrder -Capabilities $caps -PreferTransport $PreferTransport
    $caps.ActiveTransports = $activeOrder
    $caps.HasAnyTransport = ($activeOrder.Length -gt 0)
    return $caps
}

function Invoke-CheckNetFxTls {
    param(
        [System.Version]$OsVersion = $null,
        [bool]$DryRun = $false,
        [bool]$SkipDownload = $false,
        [string]$PreferTransport = ''
    )
    Write-Step '3/10' 'Probing HTTPS TLS 1.2 download transports (HttpWebRequest -> curl -> bitsadmin)... (Kiểm tra kênh tải TLS 1.2...)'

    $caps = Resolve-DownloadCapabilities -OsVersion $OsVersion -DryRun $DryRun -SkipDownload $SkipDownload -PreferTransport $PreferTransport

    if ($caps.WebClientOk) {
        Write-Ok '3/10' ("Tier 1 [HttpWebRequest]: {0}" -f $caps.WebClientReason)
    } else {
        Write-WarnNote '3/10' ("Tier 1 [HttpWebRequest] unavailable [{0}]: {1}" -f $caps.WebClientCode, $caps.WebClientReason)
    }

    if ($caps.CurlOk) {
        Write-Ok '3/10' ("Tier 2 [CurlExe]: {0}" -f $caps.CurlReason)
    } else {
        Write-WarnNote '3/10' ("Tier 2 [CurlExe] unavailable: {0}" -f $caps.CurlReason)
    }

    if ($caps.BitsOk) {
        Write-Ok '3/10' ("Tier 3 [BitsAdmin]: {0}" -f $caps.BitsReason)
    } else {
        Write-WarnNote '3/10' ("Tier 3 [BitsAdmin] unavailable: {0}" -f $caps.BitsReason)
    }

    return $caps
}

function Test-W64DevkitComplete {
    param([string]$W64Dir)
    if ([string]::IsNullOrEmpty($W64Dir) -or -not (Test-Path -LiteralPath $W64Dir)) { return $false }
    $reqBins = @('bin\g++.exe', 'bin\gcc.exe', 'bin\gdb.exe', 'bin\make.exe', 'bin\unzip.exe')
    foreach ($rel in $reqBins) {
        $p = Join-Path $W64Dir $rel
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { return $false }
        try {
            if ((Get-Item -LiteralPath $p -ErrorAction Stop).Length -le 0) { return $false }
        } catch {
            return $false
        }
    }
    $pthreadCands = @(
        (Join-Path $W64Dir 'lib\libwinpthread.a'),
        (Join-Path $W64Dir 'lib32\libwinpthread.a'),
        (Join-Path $W64Dir 'x86_64-w64-mingw32\lib\libwinpthread.a'),
        (Join-Path $W64Dir 'i686-w64-mingw32\lib\libwinpthread.a')
    )
    $pthreadOk = $false
    foreach ($cand in $pthreadCands) {
        if (Test-Path -LiteralPath $cand -PathType Leaf) {
            try {
                if ((Get-Item -LiteralPath $cand -ErrorAction Stop).Length -gt 0) {
                    $pthreadOk = $true
                    break
                }
            } catch {
                $pthreadOk = $false
            }
        }
    }
    return $pthreadOk
}

function Get-InstalledCpptoolsDirs {
    param([string]$Root)
    $found = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Root)) { return ,([string[]]$found.ToArray([string])) }
    $extDir = Join-Path $Root 'vscode\data\extensions'
    if (-not (Test-Path -LiteralPath $extDir)) {
        return ,([string[]]$found.ToArray([string]))
    }
    $dirs = @(Get-ChildItem -LiteralPath $extDir -Filter 'ms-vscode.cpptools-*' -ErrorAction SilentlyContinue)
    foreach ($d in $dirs) {
        if ($null -eq $d -or -not $d.PSIsContainer) { continue }
        $pkg = Join-Path $d.FullName 'package.json'
        if (Test-Path -LiteralPath $pkg -PathType Leaf) {
            [void]$found.Add($d.FullName)
        }
    }
    return ,([string[]]$found.ToArray([string]))
}

function Get-ComponentInstallStatus {
    param([string]$Root)
    $w64Ok = Test-W64DevkitComplete -W64Dir (Join-Path $Root 'w64devkit')
    $vscOk = (Test-Path -LiteralPath (Join-Path $Root 'vscode\Code.exe') -PathType Leaf) -and
             (Test-Path -LiteralPath (Join-Path $Root 'vscode\bin\code.cmd') -PathType Leaf)
    [string[]]$cppDirs = Get-InstalledCpptoolsDirs -Root $Root
    $cppOk = ($cppDirs.Length -gt 0)
    $rayOk = (Test-Path -LiteralPath (Join-Path $Root 'raylib\include\raylib.h') -PathType Leaf) -and
             (Test-Path -LiteralPath (Join-Path $Root 'raylib\lib\libraylib.a') -PathType Leaf)
    return (New-Object PSObject -Property @{
        w64devkit = $w64Ok
        vscode    = $vscOk
        cpptools  = $cppOk
        raylib    = $rayOk
        AllReady  = ($w64Ok -and $vscOk -and $cppOk -and $rayOk)
    })
}

function Test-AllArtifactsCached {
    param(
        [string]$Root,
        [array]$Artifacts
    )
    if ([string]::IsNullOrEmpty($Root) -or $null -eq $Artifacts) { return $false }
    $dlDir = Join-Path $Root '_downloads'
    if (-not (Test-Path -LiteralPath $dlDir)) { return $false }

    $unzipExe = Join-Path $Root 'w64devkit\bin\unzip.exe'
    $checkedCount = 0
    foreach ($item in @($Artifacts)) {
        if ($null -eq $item) { continue }
        $dest = Join-Path $dlDir $item.FileName
        $chk = Test-ArtifactFile -FilePath $dest -MinBytes $item.MinBytes -ExpectedMagic $item.Magic -Label $item.FileName -ExpectedBytes $item.ExpectedBytes -ExpectedSha256 $item.Sha256 -UnzipExe $unzipExe
        if (-not $chk.IsValid) {
            return $false
        }
        $checkedCount++
    }
    return ($checkedCount -gt 0)
}

function Assert-DownloadChannelReady {
    param(
        [string]$Root,
        [bool]$AllCached,
        [PSObject]$Capabilities,
        [bool]$Force,
        [bool]$SkipDownload,
        [bool]$AllInstalled = $false
    )
    if ($SkipDownload) { return }
    if ($AllInstalled -and -not $Force) {
        if ($null -eq $Capabilities -or -not $Capabilities.HasAnyTransport) {
            Write-Ok '4/10' ("All tools under {0} already verified intact; skipping network requirement." -f $Root)
        }
        return
    }
    if ($AllCached -and -not $Force) {
        if ($null -eq $Capabilities -or -not $Capabilities.HasAnyTransport) {
            Write-Ok '4/10' ("Offline cache in {0}\_downloads\ is verified complete; bypassing network requirement." -f $Root)
        }
        return
    }
    if ($null -ne $Capabilities -and $Capabilities.HasAnyTransport) {
        return
    }

    Assert-Guard $false 'NET99' `
        'No working HTTPS TLS 1.2 download channel found (HttpWebRequest, curl.exe, and bitsadmin all failed)' `
        'Không có kênh tải HTTPS TLS 1.2 nào hoạt động (HttpWebRequest, curl.exe và bitsadmin đều thất bại)' `
        ("Install .NET 4.5.2+/4.8 + KB3140245, OR place the 4 verified files manually into '{0}\_downloads\' for offline install." -f $Root) `
        ("Cài .NET 4.5.2+/4.8 + KB3140245, HOẶC chép thủ công 4 file hợp lệ vào '{0}\_downloads\' để cài offline." -f $Root)
}

# ----------------------------------------------------------------------------
# Stage 4: :select_install_root — ASCII/No-Space + Non-Root + Fixed Drive + Locks
# ----------------------------------------------------------------------------
function Test-InstallRootPathAscii {
    param([string]$FullPath)
    if ([string]::IsNullOrEmpty($FullPath)) { return $false }
    if ($FullPath -match '\s') { return $false }
    if ($FullPath -match '[^\x21-\x7E]') { return $false }
    $trimmed = $FullPath.TrimEnd('\')
    if ($trimmed -match '^[A-Za-z]:$') { return $false }
    if ($trimmed -notmatch '^[A-Za-z]:\\[A-Za-z0-9_.\-~]+(\\[A-Za-z0-9_.\-~]+)*$') { return $false }
    return $true
}

function Select-InstallRootCandidate {
    param(
        [string[]]$CandidateRoots,
        [bool]$ReadOnly,
        [bool]$SkipDownload,
        [string]$BaseDir,
        [bool]$Force = $false
    )
    $minFreeBytes = 2147483648L
    $chosenRoot = $null
    $lastFailCode = 'DRV01'
    $lastEn = 'No ready fixed drive D: or C: found'
    $lastVi = 'Không tìm thấy ổ cứng cố định D: hoặc C: sẵn sàng'
    $lastEnFix = 'Mount a fixed NTFS drive D:\ or C:\ with >= 2 GB free space.'
    $lastViFix = 'Đảm bảo ổ đĩa D:\ hoặc C:\ là ổ cứng cố định NTFS còn trống >= 2 GB.'

    if ([string]::IsNullOrEmpty($BaseDir)) {
        $BaseDir = (Get-Location).Path
    }

    if ($null -ne $CandidateRoots) {
        foreach ($cand in $CandidateRoots) {
            if ([string]::IsNullOrEmpty($cand)) { continue }
            if ($cand.Trim() -match '^[A-Za-z]:\\?$') {
                $lastFailCode = 'DRV04'
                $lastEn = ("Install root '{0}' cannot be a bare drive root; specify a subfolder such as D:\dev" -f $cand)
                $lastVi = ("Thư mục cài đặt '{0}' không thể là gốc ổ đĩa; hãy chọn thư mục con như D:\dev" -f $cand)
                $lastEnFix = 'Pass a subfolder path such as D:\dev or C:\dev.'
                $lastViFix = 'Chọn đường dẫn thư mục con như D:\dev hoặc C:\dev.'
                continue
            }

            $fullCand = $cand
            try {
                if (-not [System.IO.Path]::IsPathRooted($cand)) {
                    $fullCand = [System.IO.Path]::GetFullPath((Join-Path $BaseDir $cand))
                } else {
                    $fullCand = [System.IO.Path]::GetFullPath($cand)
                }
            } catch {
                $lastFailCode = 'DRV01'
                $lastEn = ("Invalid rooted path '{0}': {1}" -f $cand, $_.Exception.Message)
                $lastVi = ("Đường dẫn gốc '{0}' không hợp lệ" -f $cand)
                $lastEnFix = 'Pass an absolute path to --root (for example D:\dev).'
                $lastViFix = 'Truyền đường dẫn tuyệt đối cho --root (ví dụ D:\dev).'
                continue
            }

            if (-not (Test-InstallRootPathAscii -FullPath $fullCand)) {
                $lastFailCode = 'DRV04'
                $lastEn = ("Install root '{0}' must be a non-root ASCII subfolder without spaces or diacritics (e.g. D:\dev)" -f $fullCand)
                $lastVi = ("Thư mục cài đặt '{0}' phải là thư mục con ASCII không khoảng trắng, không dấu (vd: D:\dev)" -f $fullCand)
                $lastEnFix = 'Use a short non-root ASCII subfolder without spaces or Vietnamese accents (for example D:\dev or C:\dev).'
                $lastViFix = 'Dùng thư mục con ASCII ngắn không dấu, không khoảng trắng (ví dụ D:\dev hoặc C:\dev).'
                continue
            }

            $driveRoot = [System.IO.Path]::GetPathRoot($fullCand)
            $driveInfo = $null
            try {
                $driveInfo = New-Object System.IO.DriveInfo($driveRoot)
            } catch {
                $driveInfo = $null
                Write-WarnNote '4/10' ("DriveInfo check skipped for '{0}': {1}" -f $fullCand, $_.Exception.Message)
            }

            if ($null -eq $driveInfo -or -not $driveInfo.IsReady -or $driveInfo.DriveType -ne [System.IO.DriveType]::Fixed) {
                $lastFailCode = 'DRV01'
                $lastEn = ("Drive '{0}' is not a ready fixed disk" -f $driveRoot)
                $lastVi = ("Ổ đĩa '{0}' không phải ổ cứng cố định sẵn sàng" -f $driveRoot)
                $lastEnFix = 'Ensure target drive is a ready Fixed disk (or use --root <PATH>).'
                $lastViFix = 'Đảm bảo ổ đĩa đích là ổ cứng cố định (hoặc dùng --root <PATH>).'
                continue
            }

            $compStatus = Get-ComponentInstallStatus -Root $fullCand.TrimEnd('\')
            $needSpaceCheck = ($Force -or (-not $compStatus.AllReady)) -and (-not $SkipDownload)
            if ($needSpaceCheck -and $driveInfo.AvailableFreeSpace -lt $minFreeBytes) {
                $freeGb = [Math]::Round($driveInfo.AvailableFreeSpace / 1GB, 2)
                $lastFailCode = 'DRV02'
                $lastEn = ("Insufficient free disk space on {0}: {1} GB available, need >= 2 GB" -f $driveRoot, $freeGb)
                $lastVi = ("Không đủ dung lượng trống >= 2 GB trên ổ {0}: hiện còn {1} GB" -f $driveRoot, $freeGb)
                $lastEnFix = 'Free up at least 2 GB of disk space or pass --root <PATH>.'
                $lastViFix = 'Giải phóng ít nhất 2 GB dung lượng trống hoặc dùng --root <PATH>.'
                continue
            }

            $writable = $false
            if ($ReadOnly) {
                $checkDir = $fullCand
                while (-not [string]::IsNullOrEmpty($checkDir) -and -not (Test-Path -LiteralPath $checkDir)) {
                    $checkDir = [System.IO.Path]::GetDirectoryName($checkDir)
                }
                $writable = (-not [string]::IsNullOrEmpty($checkDir)) -and (Test-Path -LiteralPath $checkDir)
            } else {
                $writable = Test-WriteProbe -DirPath $fullCand
            }

            if (-not $writable) {
                $lastFailCode = 'DRV03'
                $lastEn = ("Install root '{0}' is not writable" -f $fullCand)
                $lastVi = ("Thư mục cài đặt '{0}' không có quyền ghi" -f $fullCand)
                $lastEnFix = 'Choose a writable directory with --root <PATH> or fix NTFS permissions.'
                $lastViFix = 'Chọn thư mục có quyền ghi bằng --root <PATH> hoặc cấp quyền NTFS.'
                continue
            }

            $chosenRoot = $fullCand.TrimEnd('\')
            break
        }
    }

    return (New-Object PSObject -Property @{
        Success    = (-not [string]::IsNullOrEmpty($chosenRoot))
        ChosenRoot = $chosenRoot
        FailCode   = $lastFailCode
        EnMissing  = $lastEn
        ViMissing  = $lastVi
        EnFix      = $lastEnFix
        ViFix      = $lastViFix
    })
}

function Invoke-SelectInstallRoot {
    param(
        [string]$RootOverride,
        [bool]$ReadOnly,
        [bool]$SkipDownload,
        [bool]$Force = $false
    )
    Write-Step '4/10' 'Selecting install root directory (D:\dev preferred, C:\dev fallback)... (Chọn thư mục cài đặt...)'

    $candidates = @()
    if (-not [string]::IsNullOrEmpty($RootOverride)) {
        $candidates = @($RootOverride)
    } else {
        $candidates = @('D:\dev', 'C:\dev')
    }

    $res = Select-InstallRootCandidate -CandidateRoots $candidates -ReadOnly $ReadOnly -SkipDownload $SkipDownload -BaseDir (Get-Location).Path -Force $Force
    Assert-Guard $res.Success $res.FailCode $res.EnMissing $res.ViMissing $res.EnFix $res.ViFix

    if (-not $ReadOnly -and -not (Test-Path -LiteralPath $res.ChosenRoot)) {
        [void](New-Item -ItemType Directory -Path $res.ChosenRoot -Force)
    }

    Write-Ok '4/10' ("Install root: {0}" -f $res.ChosenRoot)
    return $res.ChosenRoot
}

function Get-RunningToolchainLocks {
    param([string]$Root)
    $locks = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrEmpty($Root)) {
        return ,([string[]]$locks.ToArray([string]))
    }
    $rootPrefix = $Root.TrimEnd('\') + '\'
    $wmiProcs = $null
    try {
        $wmiProcs = Get-WmiObject -Class Win32_Process -Filter "Name='Code.exe' OR Name='g++.exe' OR Name='gdb.exe'" -ErrorAction Stop
    } catch {
        $wmiProcs = $null
        Write-WarnNote '4/10' ("Process lock inspection fallback ({0})" -f $_.Exception.Message)
    }

    if ($null -ne $wmiProcs) {
        foreach ($p in @($wmiProcs)) {
            if ($null -eq $p) { continue }
            $exePath = [string]$p.ExecutablePath
            if (-not [string]::IsNullOrEmpty($exePath) -and $exePath.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                [void]$locks.Add(("{0} (PID {1}: {2})" -f $p.Name, $p.ProcessId, $exePath))
            }
        }
    } else {
        foreach ($pName in @('Code', 'g++', 'gdb')) {
            $procs = @(Get-Process -Name $pName -ErrorAction SilentlyContinue)
            foreach ($proc in $procs) {
                if ($null -eq $proc) { continue }
                try {
                    $modPath = $proc.MainModule.FileName
                    if (-not [string]::IsNullOrEmpty($modPath) -and $modPath.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
                        [void]$locks.Add(("{0}.exe (PID {1}: {2})" -f $pName, $proc.Id, $modPath))
                    }
                } catch {
                    Write-WarnNote '4/10' ("Could not inspect process path for {0} PID {1}: {2}" -f $pName, $proc.Id, $_.Exception.Message)
                }
            }
        }
    }
    return ,([string[]]$locks.ToArray([string]))
}

function Find-SystemPathShadows {
    param([string]$Root)
    $shadows = New-Object System.Collections.ArrayList
    $sysEnvKey = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'
    if (-not (Test-Path -LiteralPath $sysEnvKey)) {
        return ,([string[]]$shadows.ToArray([string]))
    }
    $sysPathRaw = ''
    try {
        $props = Get-ItemProperty -LiteralPath $sysEnvKey -ErrorAction Stop
        if ($null -ne $props.Path) {
            if ($props.Path -is [string[]]) {
                $sysPathRaw = (@($props.Path) | Where-Object { -not [string]::IsNullOrEmpty($_) }) -join ';'
            } else {
                $sysPathRaw = [string]$props.Path
            }
        }
    } catch {
        return ,([string[]]$shadows.ToArray([string]))
    }

    if ([string]::IsNullOrEmpty($sysPathRaw)) {
        return ,([string[]]$shadows.ToArray([string]))
    }

    $ownW64 = (Join-Path $Root 'w64devkit\bin').TrimEnd('\').ToLowerInvariant()
    $ownVsc = (Join-Path $Root 'vscode\bin').TrimEnd('\').ToLowerInvariant()
    $watchBins = @('g++.exe', 'gcc.exe', 'gdb.exe', 'make.exe', 'code.cmd', 'code.exe')

    foreach ($seg in @($sysPathRaw -split ';')) {
        if ([string]::IsNullOrEmpty($seg)) { continue }
        $expanded = [System.Environment]::ExpandEnvironmentVariables($seg.Trim().Trim('"'))
        if ([string]::IsNullOrEmpty($expanded)) { continue }
        $normSeg = $expanded.TrimEnd('\').ToLowerInvariant()
        if ($normSeg -eq $ownW64 -or $normSeg -eq $ownVsc) { continue }
        foreach ($bin in $watchBins) {
            try {
                $cand = Join-Path $expanded $bin
                if (Test-Path -LiteralPath $cand -PathType Leaf) {
                    [void]$shadows.Add($cand)
                }
            } catch {
                Write-WarnNote '4/10' ("System PATH check skipped '{0}': {1}" -f $expanded, $_.Exception.Message)
            }
        }
    }
    return ,([string[]]$shadows.ToArray([string]))
}

# ----------------------------------------------------------------------------
# Stage 5: :download_artifacts — Multi-Tier Cascade + ExactBytes + SHA256 + unzip -tq
# ----------------------------------------------------------------------------
function Invoke-DownloadViaWebClient {
    param(
        [string]$Url,
        [string]$PartPath,
        [long]$ExpectedBytes = 0L
    )
    $resp = $null
    $respStream = $null
    $fs = $null
    $ok = $false
    $err = ''
    try {
        $req = [System.Net.HttpWebRequest]([System.Net.WebRequest]::Create($Url))
        $req.Method = 'GET'
        $req.Timeout = 20000
        $req.ReadWriteTimeout = 30000
        $req.AllowAutoRedirect = $true
        $req.UserAgent = 'AICodingTutorialFactory-CppSetup/1.0'
        $sysProxy = [System.Net.WebRequest]::GetSystemWebProxy()
        if ($null -ne $sysProxy) {
            $sysProxy.Credentials = [System.Net.CredentialCache]::DefaultCredentials
            $req.Proxy = $sysProxy
        }

        $resp = $req.GetResponse()
        $statusCode = [int]$resp.StatusCode
        if ($statusCode -lt 200 -or $statusCode -ge 400) {
            throw ("HTTP status {0}" -f $statusCode)
        }

        $totalBytes = [long]$resp.ContentLength
        if ($totalBytes -le 0L -and $ExpectedBytes -gt 0L) {
            $totalBytes = $ExpectedBytes
        }

        $respStream = $resp.GetResponseStream()
        $fs = New-Object System.IO.FileStream($PartPath, [System.IO.FileMode]::Create, [System.IO.FileAccess]::Write, [System.IO.FileShare]::None)
        $buffer = New-Object byte[] 65536
        $downloaded = 0L
        $nextPctMilestone = 20
        $lastAdvanceUtc = [DateTime]::UtcNow

        while ($true) {
            $readCount = $respStream.Read($buffer, 0, $buffer.Length)
            if ($readCount -le 0) { break }
            $fs.Write($buffer, 0, $readCount)
            $downloaded += $readCount
            $lastAdvanceUtc = [DateTime]::UtcNow
            if ($totalBytes -gt 0L) {
                $pct = [int][Math]::Floor(($downloaded * 100.0) / $totalBytes)
                if ($pct -ge $nextPctMilestone) {
                    $shownPct = if ($pct -gt 100) { 100 } else { $nextPctMilestone }
                    Write-Host ("    ... {0}% ({1:N0} / {2:N0} B)" -f $shownPct, $downloaded, $totalBytes)
                    while ($nextPctMilestone -le $pct -and $nextPctMilestone -le 100) {
                        $nextPctMilestone += 20
                    }
                }
            }
            if (([DateTime]::UtcNow - $lastAdvanceUtc).TotalSeconds -ge 30) {
                throw 'Download stalled for >= 30 seconds'
            }
        }
        $fs.Flush()
        $ok = (Test-Path -LiteralPath $PartPath -PathType Leaf) -and ($downloaded -gt 0L)
        if (-not $ok) {
            $err = 'HttpWebRequest completed with 0 bytes'
        }
    } catch {
        $ok = $false
        $err = $_.Exception.Message
    } finally {
        if ($null -ne $respStream) {
            try { $respStream.Close() } catch { Write-WarnNote '5/10' ("Stream close warning: {0}" -f $_.Exception.Message) }
        }
        if ($null -ne $fs) {
            try { $fs.Close() } catch { Write-WarnNote '5/10' ("FileStream close warning: {0}" -f $_.Exception.Message) }
        }
        if ($null -ne $resp) {
            try { $resp.Close() } catch { Write-WarnNote '5/10' ("HttpWebResponse close warning: {0}" -f $_.Exception.Message) }
        }
    }
    return (New-Object PSObject -Property @{
        Success = $ok
        Error   = $err
    })
}

function Invoke-DownloadViaCurl {
    param(
        [string]$CurlExe,
        [string]$Url,
        [string]$PartPath
    )
    $ok = $false
    $err = ''
    try {
        if ([string]::IsNullOrEmpty($CurlExe) -or -not (Test-Path -LiteralPath $CurlExe -PathType Leaf)) {
            return (New-Object PSObject -Property @{ Success = $false; Error = 'curl.exe binary not found' })
        }
        $fullPart = [System.IO.Path]::GetFullPath($PartPath)
        $argStr = '-sS -fL --retry 2 --connect-timeout 20 --speed-time 30 --speed-limit 1024 -A "AICodingTutorialFactory-CppSetup/1.0" -o "{0}" "{1}"' -f $fullPart, $Url
        $proc = Start-Process -FilePath $CurlExe -ArgumentList $argStr -Wait -PassThru -WindowStyle Hidden
        $exitCode = if ($null -ne $proc) { [int]$proc.ExitCode } else { -1 }
        if ($exitCode -eq 0 -and (Test-Path -LiteralPath $fullPart -PathType Leaf)) {
            $ok = $true
        } else {
            $err = ("curl.exe exited with code {0}" -f $exitCode)
        }
    } catch {
        $ok = $false
        $err = $_.Exception.Message
    }
    return (New-Object PSObject -Property @{
        Success = $ok
        Error   = $err
    })
}

function Invoke-DownloadViaBits {
    param(
        [string]$BitsExe,
        [string]$Url,
        [string]$PartPath,
        [int]$JobSeq
    )
    $ok = $false
    $err = ''
    $completed = $false
    $jobCreated = $false
    $jobName = "icrl_${PID}_${JobSeq}"
    try {
        if ([string]::IsNullOrEmpty($BitsExe) -or -not (Test-Path -LiteralPath $BitsExe -PathType Leaf)) {
            return (New-Object PSObject -Property @{ Success = $false; Error = 'bitsadmin.exe binary not found' })
        }
        $fullPart = [System.IO.Path]::GetFullPath($PartPath)

        $rCreate = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/create', '/download', $jobName)
        if ($rCreate.ExitCode -ne 0) {
            return (New-Object PSObject -Property @{ Success = $false; Error = ("bitsadmin /create failed ({0}): {1}" -f $rCreate.ExitCode, $rCreate.Output) })
        }
        $jobCreated = $true

        $rAdd = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/addfile', $jobName, $Url, $fullPart)
        if ($rAdd.ExitCode -ne 0) {
            return (New-Object PSObject -Property @{ Success = $false; Error = ("bitsadmin /addfile failed ({0}): {1}" -f $rAdd.ExitCode, $rAdd.Output) })
        }

        $rPrio = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/setpriority', $jobName, 'foreground')
        if ($rPrio.ExitCode -ne 0) {
            Write-WarnNote '5/10' ("bitsadmin /setpriority foreground warning: {0}" -f $rPrio.Output)
        }

        $rResume = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/resume', $jobName)
        if ($rResume.ExitCode -ne 0) {
            return (New-Object PSObject -Property @{ Success = $false; Error = ("bitsadmin /resume failed ({0}): {1}" -f $rResume.ExitCode, $rResume.Output) })
        }

        $lastBytes = -1L
        $lastAdvanceUtc = [DateTime]::UtcNow
        $startUtc = [DateTime]::UtcNow
        $stallLimitSec = 45
        $maxWaitSec = 1800
        $nextPctMilestone = 20

        while ($true) {
            Start-Sleep -Milliseconds 1000
            $rState = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/getstate', $jobName)
            $state = if ($null -ne $rState.Output) { $rState.Output.Trim().ToUpperInvariant() } else { '' }

            if ($state -eq 'TRANSFERRED' -or $state -eq 'ACKNOWLEDGED') {
                $rComp = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/complete', $jobName)
                if ($rComp.ExitCode -eq 0 -and (Test-Path -LiteralPath $fullPart -PathType Leaf)) {
                    $completed = $true
                    $ok = $true
                } else {
                    $err = ("bitsadmin /complete failed ({0}): {1}" -f $rComp.ExitCode, $rComp.Output)
                }
                break
            }

            if ($state -eq 'ERROR' -or $state -eq 'CANCELLED') {
                $rErr = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/geterror', $jobName)
                $err = ("BITS job {0}: {1}" -f $state, $rErr.Output)
                break
            }

            $rDone = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/getbytestransferred', $jobName)
            $rTot = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/rawreturn', '/getbytestotal', $jobName)
            $curBytes = 0L
            $totBytes = 0L
            [void][long]::TryParse(([string]$rDone.Output).Trim(), [ref]$curBytes)
            [void][long]::TryParse(([string]$rTot.Output).Trim(), [ref]$totBytes)

            if ($curBytes -gt $lastBytes) {
                $lastBytes = $curBytes
                $lastAdvanceUtc = [DateTime]::UtcNow
            }
            if ($totBytes -gt 0L) {
                $pct = [int][Math]::Floor(($curBytes * 100.0) / $totBytes)
                if ($pct -ge $nextPctMilestone) {
                    $shownPct = if ($pct -gt 100) { 100 } else { $nextPctMilestone }
                    Write-Host ("    ... BITS {0}% ({1:N0} / {2:N0} B)" -f $shownPct, $curBytes, $totBytes)
                    while ($nextPctMilestone -le $pct -and $nextPctMilestone -le 100) {
                        $nextPctMilestone += 20
                    }
                }
            }

            if (([DateTime]::UtcNow - $lastAdvanceUtc).TotalSeconds -ge $stallLimitSec) {
                $err = ("BITS transfer stalled >= {0}s in state '{1}'" -f $stallLimitSec, $state)
                break
            }
            if (([DateTime]::UtcNow - $startUtc).TotalSeconds -ge $maxWaitSec) {
                $err = ("BITS transfer exceeded {0}s timeout" -f $maxWaitSec)
                break
            }
        }
    } catch {
        $ok = $false
        $err = $_.Exception.Message
    } finally {
        if ($jobCreated -and -not $completed -and -not [string]::IsNullOrEmpty($BitsExe) -and (Test-Path -LiteralPath $BitsExe -PathType Leaf)) {
            $rCancel = Invoke-NativeCapture -ExePath $BitsExe -ArgArray @('/cancel', $jobName)
            if ($rCancel.ExitCode -ne 0) {
                Write-WarnNote '5/10' ("BITS /cancel cleanup warning for {0}: {1}" -f $jobName, $rCancel.Output)
            }
        }
    }
    return (New-Object PSObject -Property @{
        Success = $ok
        Error   = $err
    })
}

function Invoke-DownloadArtifacts {
    param(
        [string]$Root,
        [array]$Artifacts,
        [bool]$Force,
        [bool]$SkipDownload,
        [PSObject]$Capabilities = $null,
        [string]$PreferTransport = '',
        [PSObject]$InstalledStatus = $null
    )
    Write-Step '5/10' 'Downloading / verifying pinned toolchain archives... (Tải và kiểm tra SHA256 các gói công cụ...)'

    if ($null -eq $InstalledStatus) {
        $InstalledStatus = Get-ComponentInstallStatus -Root $Root
    }

    $dlDir = Join-Path $Root '_downloads'
    $existingUnzip = Join-Path $Root 'w64devkit\bin\unzip.exe'
    $resultMap = @{}
    if ($null -eq $Artifacts) { return $resultMap }

    $jobCounter = 0
    foreach ($item in $Artifacts) {
        if ($null -eq $item) { continue }

        $alreadyInstalled = $false
        if (-not $Force -and $null -ne $InstalledStatus) {
            if ($item.Key -eq 'w64devkit' -and $InstalledStatus.w64devkit) { $alreadyInstalled = $true }
            elseif ($item.Key -eq 'vscode' -and $InstalledStatus.vscode) { $alreadyInstalled = $true }
            elseif ($item.Key -eq 'cpptools' -and $InstalledStatus.cpptools) { $alreadyInstalled = $true }
            elseif ($item.Key -eq 'raylib' -and $InstalledStatus.raylib) { $alreadyInstalled = $true }
        }
        if ($alreadyInstalled) {
            Write-Ok '5/10' ("Skipping download for {0}: already installed & verified intact" -f $item.Key)
            $resultMap[$item.Key] = ''
            continue
        }

        if (-not (Test-Path -LiteralPath $dlDir)) {
            [void](New-Item -ItemType Directory -Path $dlDir -Force)
        }

        $dest = Join-Path $dlDir $item.FileName
        $part = $dest + '.part'

        $cacheCheck = Test-ArtifactFile -FilePath $dest -MinBytes $item.MinBytes -ExpectedMagic $item.Magic -Label $item.FileName -ExpectedBytes $item.ExpectedBytes -ExpectedSha256 $item.Sha256 -UnzipExe $existingUnzip
        if ($cacheCheck.IsValid -and -not $Force) {
            Write-Ok '5/10' ("Reusing verified cache {0} ({1:N0} B, SHA256 OK)" -f $item.FileName, $cacheCheck.ByteLength)
            $resultMap[$item.Key] = $dest
            continue
        }

        Assert-Guard (-not $SkipDownload) 'DL00' `
            ("Missing or invalid cached archive '{0}' in --skip-download mode" -f $dest) `
            ("Thiếu hoặc hỏng file tải sẵn '{0}' khi bật --skip-download" -f $dest) `
            'Run without --skip-download so required archives can be fetched and SHA256-verified.' `
            'Chạy lại không kèm --skip-download để tải và xác minh SHA256 các gói cần thiết.'

        if ($null -eq $Capabilities) {
            $Capabilities = Resolve-DownloadCapabilities -OsVersion $null -DryRun $false -SkipDownload $false -PreferTransport $PreferTransport
        }
        [string[]]$tierOrder = Resolve-TransportOrder -Capabilities $Capabilities -PreferTransport $PreferTransport
        Assert-Guard ($tierOrder.Length -gt 0) 'NET99' `
            'No working HTTPS TLS 1.2 download channel found (HttpWebRequest, curl.exe, and bitsadmin all failed)' `
            'Không có kênh tải HTTPS TLS 1.2 nào hoạt động (HttpWebRequest, curl.exe và bitsadmin đều thất bại)' `
            ("Install .NET 4.5.2+/4.8 + KB3140245, OR place the 4 verified files manually into '{0}\_downloads\' for offline install." -f $Root) `
            ("Cài .NET 4.5.2+/4.8 + KB3140245, HOẶC chép thủ công 4 file hợp lệ vào '{0}\_downloads\' để cài offline." -f $Root)

        Write-Host ("  Downloading {0} ({1}, {2:N0} B)..." -f $item.FileName, $item.Version, $item.ExpectedBytes)
        $verifiedOk = $false
        $usedTier = ''
        $verifiedBytes = 0L
        $lastFailCode = 'DL00'
        $lastEn = ("Failed to download '{0}'" -f $item.FileName)
        $lastVi = ("Tải '{0}' thất bại" -f $item.FileName)
        $lastEnFix = 'Check network stability / proxy settings and retry.'
        $lastViFix = 'Kiểm tra đường truyền mạng / proxy và thử lại.'

        foreach ($tier in $tierOrder) {
            $maxAttempts = if ($tier -eq 'CurlExe') { 1 } else { 2 }
            for ($attempt = 1; $attempt -le $maxAttempts; $attempt++) {
                if (Test-Path -LiteralPath $part) {
                    Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
                }

                $dlRes = $null
                if ($tier -eq 'WebClient') {
                    $dlRes = Invoke-DownloadViaWebClient -Url $item.Url -PartPath $part -ExpectedBytes $item.ExpectedBytes
                } elseif ($tier -eq 'CurlExe') {
                    $dlRes = Invoke-DownloadViaCurl -CurlExe $Capabilities.CurlPath -Url $item.Url -PartPath $part
                } elseif ($tier -eq 'BitsAdmin') {
                    $jobCounter++
                    $dlRes = Invoke-DownloadViaBits -BitsExe $Capabilities.BitsPath -Url $item.Url -PartPath $part -JobSeq $jobCounter
                }

                if ($null -ne $dlRes -and $dlRes.Success) {
                    $partCheck = Test-ArtifactFile -FilePath $part -MinBytes $item.MinBytes -ExpectedMagic $item.Magic -Label $item.FileName -ExpectedBytes $item.ExpectedBytes -ExpectedSha256 $item.Sha256 -UnzipExe $existingUnzip
                    if ($partCheck.IsValid) {
                        $verifiedOk = $true
                        $usedTier = $tier
                        $verifiedBytes = $partCheck.ByteLength
                        break
                    }
                    if (Test-Path -LiteralPath $part) {
                        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
                    }
                    $lastFailCode = $partCheck.FailCode
                    $lastEn = $partCheck.EnMissing
                    $lastVi = $partCheck.ViMissing
                    $lastEnFix = $partCheck.EnFix
                    $lastViFix = $partCheck.ViFix
                    Write-WarnNote '5/10' ("Tier [{0}] returned invalid artifact ({1}: {2}); trying next tier..." -f $tier, $partCheck.FailCode, $partCheck.EnMissing)
                    break
                } else {
                    if (Test-Path -LiteralPath $part) {
                        Remove-Item -LiteralPath $part -Force -ErrorAction SilentlyContinue
                    }
                    $errMsg = if ($null -ne $dlRes) { $dlRes.Error } else { 'unknown transport error' }
                    $lastFailCode = 'DL00'
                    $lastEn = ("Failed to download '{0}' via {1}: {2}" -f $item.FileName, $tier, $errMsg)
                    $lastVi = ("Tải '{0}' qua {1} thất bại: {2}" -f $item.FileName, $tier, $errMsg)
                    $lastEnFix = 'Check network stability / proxy settings and retry, or place verified files in _downloads\.'
                    $lastViFix = 'Kiểm tra mạng / proxy và thử lại, hoặc chép sẵn file hợp lệ vào _downloads\.'
                    Write-WarnNote '5/10' ("Tier [{0}] attempt {1}/{2} failed for {3}: {4}" -f $tier, $attempt, $maxAttempts, $item.FileName, $errMsg)
                    if ($attempt -lt $maxAttempts) {
                        Start-Sleep -Seconds 1
                    }
                }
            }
            if ($verifiedOk) { break }
        }

        Assert-Guard $verifiedOk $lastFailCode $lastEn $lastVi $lastEnFix $lastViFix

        if (Test-Path -LiteralPath $dest) {
            Remove-Item -LiteralPath $dest -Force
        }
        Move-Item -LiteralPath $part -Destination $dest -Force
        Write-Ok '5/10' ("Verified {0} ({1:N0} B, {2}, SHA256 OK) via {3}" -f $item.FileName, $verifiedBytes, $item.Magic, $usedTier)
        $resultMap[$item.Key] = $dest
    }

    return $resultMap
}

# ----------------------------------------------------------------------------
# Stage 6: :install_w64devkit — Staged SFX Extraction + Full Tool Verification
# ----------------------------------------------------------------------------
function Invoke-InstallW64Devkit {
    param(
        [string]$Root,
        [string]$SfxPath,
        [bool]$Force
    )
    Write-Step '6/10' 'Installing w64devkit toolchain (g++, gcc, gdb, make, unzip)... (Cài đặt bộ công cụ C++ w64devkit...)'

    $w64Dir = Join-Path $Root 'w64devkit'
    $gppExe = Join-Path $w64Dir 'bin\g++.exe'
    $unzipExe = Join-Path $w64Dir 'bin\unzip.exe'

    if ((Test-W64DevkitComplete -W64Dir $w64Dir) -and -not $Force) {
        Write-Ok '6/10' ("Existing w64devkit verified intact at {0}" -f $w64Dir)
        return (New-Object PSObject -Property @{
            W64Dir   = $w64Dir
            GppExe   = $gppExe
            UnzipExe = $unzipExe
        })
    }

    Assert-Guard (-not [string]::IsNullOrEmpty($SfxPath) -and (Test-Path -LiteralPath $SfxPath -PathType Leaf)) 'W6402' `
        'w64devkit SFX installer archive missing for extraction' `
        'Thiếu file cài đặt w64devkit SFX để giải nén' `
        'Re-run without --skip-download or place w64devkit .7z.exe in _downloads\.' `
        'Chạy lại không kèm --skip-download hoặc đặt w64devkit .7z.exe vào _downloads\.'

    $stageParent = Join-Path $Root '_stage_w64devkit'
    if (Test-Path -LiteralPath $stageParent) {
        Remove-Item -LiteralPath $stageParent -Recurse -Force
    }
    [void](New-Item -ItemType Directory -Path $stageParent -Force)

    $argStr = '-y "-o{0}"' -f $stageParent
    $proc = Start-Process -FilePath $SfxPath -ArgumentList $argStr -Wait -PassThru -WindowStyle Hidden
    $sfxExit = if ($null -ne $proc) { [int]$proc.ExitCode } else { -1 }
    Assert-Guard ($sfxExit -eq 0) 'W6401' `
        ("w64devkit SFX extraction failed with exit code {0}" -f $sfxExit) `
        ("Giải nén w64devkit thất bại với mã thoát {0}" -f $sfxExit) `
        'Check free disk space or antivirus locks on _stage_w64devkit and retry.' `
        'Kiểm tra dung lượng trống hoặc phần mềm diệt virus đang khóa thư mục và thử lại.'

    $stagedW64 = Join-Path $stageParent 'w64devkit'
    if (-not (Test-Path -LiteralPath $stagedW64) -and (Test-Path -LiteralPath (Join-Path $stageParent 'bin\g++.exe'))) {
        $stagedW64 = $stageParent
    }

    Assert-Guard (Test-W64DevkitComplete -W64Dir $stagedW64) 'W6402' `
        'Required w64devkit tools (g++, gcc, gdb, make, unzip, libwinpthread.a) missing after extraction' `
        'Thiếu tệp công cụ bắt buộc (g++, gcc, gdb, make, unzip, libwinpthread.a) sau khi giải nén w64devkit' `
        'Re-run with --force to re-download and re-extract w64devkit.' `
        'Chạy lại với --force để tải và giải nén lại w64devkit.'

    Write-Utf8NoBom -Path (Join-Path $stagedW64 '.icrl-complete') -Content ("completed=" + [DateTime]::UtcNow.ToString('o'))

    if (Test-Path -LiteralPath $w64Dir) {
        Remove-Item -LiteralPath $w64Dir -Recurse -Force
    }
    Move-Item -LiteralPath $stagedW64 -Destination $w64Dir -Force
    if ($stagedW64 -ne $stageParent -and (Test-Path -LiteralPath $stageParent)) {
        Remove-Item -LiteralPath $stageParent -Recurse -Force -ErrorAction SilentlyContinue
    }

    Assert-Guard (Test-W64DevkitComplete -W64Dir $w64Dir) 'W6402' `
        'w64devkit verification failed after staging swap' `
        'Kiểm tra w64devkit thất bại sau khi chuyển thư mục cài đặt' `
        'Check antivirus locks on w64devkit\ and re-run with --force.' `
        'Kiểm tra diệt virus khóa w64devkit\ và chạy lại với --force.'

    Write-Ok '6/10' ("w64devkit verified & ready at {0}" -f $w64Dir)
    return (New-Object PSObject -Property @{
        W64Dir   = $w64Dir
        GppExe   = $gppExe
        UnzipExe = $unzipExe
    })
}

# ----------------------------------------------------------------------------
# Stage 7: :extract_zip_safe — unzip.exe -> .NET ZipFile -> COM Shell.Application
# ----------------------------------------------------------------------------
function Test-ZipMaxPathSafe {
    param(
        [string]$ZipPath,
        [string]$StageDir,
        [string]$Label
    )
    if ($StageDir.Length -gt 85) {
        Assert-Guard $false 'ZIP02' `
            ("Staging path '{0}' ({1} chars) risks exceeding Windows MAX_PATH when extracting {2}" -f $StageDir, $StageDir.Length, $Label) `
            ("Đường dẫn giải nén '{0}' ({1} ký tự) có nguy cơ vượt giới hạn MAX_PATH của Windows" -f $StageDir, $StageDir.Length) `
            'Use a shorter install root via --root D:\dev.' `
            'Chọn thư mục cài đặt ngắn hơn như --root D:\dev.'
    }
    if ([System.Environment]::Version.Major -ge 4) {
        $zipArchType = $null
        try {
            Add-Type -AssemblyName 'System.IO.Compression' -ErrorAction Stop
            Add-Type -AssemblyName 'System.IO.Compression.FileSystem' -ErrorAction Stop
            $zipArchType = 'System.IO.Compression.ZipFile' -as [type]
        } catch {
            $zipArchType = $null
        }
        if ($null -ne $zipArchType) {
            $za = $null
            try {
                $za = [System.IO.Compression.ZipFile]::OpenRead($ZipPath)
                if ($null -ne $za -and $null -ne $za.Entries) {
                    foreach ($ent in $za.Entries) {
                        if ($null -eq $ent) { continue }
                        $targetLen = $StageDir.Length + 1 + $ent.FullName.Length
                        if ($targetLen -ge 258) {
                            Assert-Guard $false 'ZIP02' `
                                ("Archive entry '{0}' exceeds Windows MAX_PATH under '{1}' ({2} >= 258)" -f $ent.FullName, $StageDir, $targetLen) `
                                ("Đường dẫn giải nén vượt quá giới hạn MAX_PATH Windows ({0} >= 258 ký tự)" -f $targetLen) `
                                'Use a shorter install root such as D:\dev.' `
                                'Dùng thư mục cài đặt ngắn hơn như D:\dev.'
                        }
                    }
                }
            } catch {
                Write-WarnNote '7/10' ("Zip entry length pre-scan skipped for {0}: {1}" -f $Label, $_.Exception.Message)
            } finally {
                if ($null -ne $za) { $za.Dispose() }
            }
        }
    }
}

function Expand-ZipSafe {
    param(
        [string]$ZipPath,
        [string]$StageDir,
        [string]$UnzipExe,
        [string]$Label
    )

    if (Test-Path -LiteralPath $StageDir) {
        Remove-Item -LiteralPath $StageDir -Recurse -Force
    }
    [void](New-Item -ItemType Directory -Path $StageDir -Force)

    $fullZip = [System.IO.Path]::GetFullPath($ZipPath)
    $fullStage = [System.IO.Path]::GetFullPath($StageDir)
    Test-ZipMaxPathSafe -ZipPath $fullZip -StageDir $fullStage -Label $Label

    $forceNet = ($env:ICRL_FORCE_NET_UNZIP -eq '1')
    $forceShell = ($env:ICRL_FORCE_SHELL_UNZIP -eq '1')

    # Tier 1: w64devkit unzip.exe
    if (-not $forceNet -and -not $forceShell -and -not [string]::IsNullOrEmpty($UnzipExe) -and (Test-Path -LiteralPath $UnzipExe -PathType Leaf)) {
        $unzipArgStr = '-o -q "{0}" -d "{1}"' -f $fullZip, $fullStage
        $unzipProc = Start-Process -FilePath $UnzipExe -ArgumentList $unzipArgStr -Wait -PassThru -WindowStyle Hidden
        $unzipExit = if ($null -ne $unzipProc) { [int]$unzipProc.ExitCode } else { 1 }
        $items = @(Get-ChildItem -LiteralPath $fullStage -Recurse -Force -ErrorAction SilentlyContinue)
        if ($unzipExit -eq 0 -and $items.Length -gt 0) {
            return
        }
        Write-WarnNote '7/10' ("unzip.exe failed for {0} (exit={1}); falling back to .NET / Shell extraction." -f $Label, $unzipExit)
        if (Test-Path -LiteralPath $fullStage) {
            Remove-Item -LiteralPath $fullStage -Recurse -Force
        }
        [void](New-Item -ItemType Directory -Path $fullStage -Force)
    }

    # Tier 2: .NET 4.5+ [System.IO.Compression.ZipFile]::ExtractToDirectory
    if (-not $forceShell -and [System.Environment]::Version.Major -ge 4) {
        $zipFileType = $null
        try {
            Add-Type -AssemblyName 'System.IO.Compression.FileSystem' -ErrorAction Stop
            $zipFileType = 'System.IO.Compression.ZipFile' -as [type]
        } catch {
            $zipFileType = $null
            Write-WarnNote '7/10' ("System.IO.Compression.ZipFile unavailable: {0}" -f $_.Exception.Message)
        }
        if ($null -ne $zipFileType) {
            try {
                [System.IO.Compression.ZipFile]::ExtractToDirectory($fullZip, $fullStage)
                $netItems = @(Get-ChildItem -LiteralPath $fullStage -Recurse -Force -ErrorAction SilentlyContinue)
                if ($netItems.Length -gt 0) {
                    return
                }
            } catch {
                Write-WarnNote '7/10' (".NET ZipFile extraction warning for {0}: {1}; falling back to COM Shell." -f $Label, $_.Exception.Message)
                if (Test-Path -LiteralPath $fullStage) {
                    Remove-Item -LiteralPath $fullStage -Recurse -Force
                }
                [void](New-Item -ItemType Directory -Path $fullStage -Force)
            }
        }
    }

    # Tier 3: Guarded COM Shell.Application (-STA) fallback (flags 1044 = 4 + 16 + 1024)
    $shellOk = $false
    $shellCount = 0
    $shellErr = ''
    $shell = $null
    $zipNs = $null
    $dstNs = $null
    try {
        $shell = New-Object -ComObject Shell.Application
        $zipNs = $shell.NameSpace($fullZip)
        $dstNs = $shell.NameSpace($fullStage)
        if ($null -ne $zipNs -and $null -ne $dstNs) {
            $zipItems = $zipNs.Items()
            $expectedTop = if ($null -ne $zipItems) { [int]$zipItems.Count } else { 0 }
            $dstNs.CopyHere($zipItems, 1044)

            $lastCount = -1
            $lastBytes = -1L
            $stableTicks = 0
            $maxTicks = 1800
            for ($tick = 0; $tick -lt $maxTicks; $tick++) {
                Start-Sleep -Milliseconds 500
                $topEntries = @(Get-ChildItem -LiteralPath $fullStage -Force -ErrorAction SilentlyContinue)
                $all = @(Get-ChildItem -LiteralPath $fullStage -Recurse -Force -ErrorAction SilentlyContinue)
                $curCount = $all.Length
                $curBytes = 0L
                foreach ($entry in $all) {
                    if ($null -ne $entry -and -not $entry.PSIsContainer) {
                        $curBytes += $entry.Length
                    }
                }
                $topReady = ($expectedTop -le 0) -or ($topEntries.Length -ge $expectedTop)
                if ($curCount -gt 0 -and $topReady -and $curCount -eq $lastCount -and $curBytes -eq $lastBytes) {
                    $stableTicks++
                    if ($stableTicks -ge 20) {
                        $shellCount = $curCount
                        $shellOk = $true
                        break
                    }
                } else {
                    $stableTicks = 0
                    $lastCount = $curCount
                    $lastBytes = $curBytes
                }
            }
        }
    } catch {
        $shellOk = $false
        $shellErr = $_.Exception.Message
    } finally {
        if ($null -ne $zipNs) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($zipNs) } catch { Write-WarnNote '7/10' ("COM zipNs release warning: {0}" -f $_.Exception.Message) }
        }
        if ($null -ne $dstNs) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($dstNs) } catch { Write-WarnNote '7/10' ("COM dstNs release warning: {0}" -f $_.Exception.Message) }
        }
        if ($null -ne $shell) {
            try { [void][System.Runtime.InteropServices.Marshal]::ReleaseComObject($shell) } catch { Write-WarnNote '7/10' ("COM Shell.Application release warning: {0}" -f $_.Exception.Message) }
        }
    }

    Assert-Guard ($shellOk -and $shellCount -gt 0) 'ZIP01' `
        ("Failed to extract '{0}' cleanly{1}" -f $Label, $(if ([string]::IsNullOrEmpty($shellErr)) { '' } else { ' (' + $shellErr + ')' })) `
        ("Giải nén '{0}' thất bại" -f $Label) `
        'Verify archive integrity and disk space, then re-run with --force.' `
        'Kiểm tra tính toàn vẹn file nén và dung lượng trống rồi chạy lại với --force.'
}

function Invoke-ExtractZipSafe {
    param(
        [string]$Root,
        [string]$VscodeZip,
        [string]$RaylibZip,
        [string]$UnzipExe,
        [bool]$Force,
        [PSObject]$VscodeArt = $null,
        [PSObject]$RaylibArt = $null
    )
    Write-Step '7/10' 'Extracting VS Code and Raylib archives safely... (Giải nén VS Code và Raylib...)'

    # 7a. VS Code (preserve <ROOT>\vscode\data across --force)
    $vscodeDir = Join-Path $Root 'vscode'
    $codeExe = Join-Path $vscodeDir 'Code.exe'
    $codeCmd = Join-Path $vscodeDir 'bin\code.cmd'
    $dataDir = Join-Path $vscodeDir 'data'
    $preserveDir = Join-Path $Root '_preserve_vscode_data'

    if ((Test-Path -LiteralPath $preserveDir) -and -not (Test-Path -LiteralPath $dataDir)) {
        if (Test-Path -LiteralPath $vscodeDir) {
            Move-Item -LiteralPath $preserveDir -Destination $dataDir -Force
        }
    }

    if ((Test-Path -LiteralPath $codeExe -PathType Leaf) -and (Test-Path -LiteralPath $codeCmd -PathType Leaf) -and -not $Force) {
        Write-Ok '7/10' ("Existing VS Code verified intact at {0}" -f $vscodeDir)
    } else {
        Assert-Guard (-not [string]::IsNullOrEmpty($VscodeZip) -and (Test-Path -LiteralPath $VscodeZip -PathType Leaf)) 'VSC01' `
            'VS Code ZIP archive missing for extraction' `
            'Thiếu file nén VS Code để giải nén' `
            'Re-run without --skip-download or place VS Code archive in _downloads\.' `
            'Chạy lại không kèm --skip-download hoặc đặt file VS Code vào _downloads\.'

        if ($null -ne $VscodeArt) {
            $vscZipChk = Test-ArtifactFile -FilePath $VscodeZip -MinBytes $VscodeArt.MinBytes -ExpectedMagic $VscodeArt.Magic -Label $VscodeArt.FileName -ExpectedBytes $VscodeArt.ExpectedBytes -ExpectedSha256 $VscodeArt.Sha256 -UnzipExe $UnzipExe
            Assert-Guard $vscZipChk.IsValid $vscZipChk.FailCode $vscZipChk.EnMissing $vscZipChk.ViMissing $vscZipChk.EnFix $vscZipChk.ViFix
        }

        $vscStage = Join-Path $Root '_stage_vscode'
        Expand-ZipSafe -ZipPath $VscodeZip -StageDir $vscStage -UnzipExe $UnzipExe -Label 'VS Code'

        $preservedData = $false
        if (Test-Path -LiteralPath $dataDir) {
            if (Test-Path -LiteralPath $preserveDir) {
                $preserveDir = Join-Path $Root ('_preserve_vscode_data_' + [DateTime]::UtcNow.ToString('yyyyMMddHHmmss'))
            }
            Move-Item -LiteralPath $dataDir -Destination $preserveDir -Force
            $preservedData = $true
            Write-Ok '7/10' ("Preserved existing portable vscode\data across --force at {0}" -f $preserveDir)
        }

        if (Test-Path -LiteralPath $vscodeDir) {
            Remove-Item -LiteralPath $vscodeDir -Recurse -Force
        }
        Move-Item -LiteralPath $vscStage -Destination $vscodeDir -Force

        if ($preservedData -and (Test-Path -LiteralPath $preserveDir)) {
            if (Test-Path -LiteralPath $dataDir) {
                Remove-Item -LiteralPath $dataDir -Recurse -Force
            }
            Move-Item -LiteralPath $preserveDir -Destination $dataDir -Force
        }
        Write-Utf8NoBom -Path (Join-Path $vscodeDir '.icrl-complete') -Content ("completed=" + [DateTime]::UtcNow.ToString('o'))
    }

    Assert-Guard ((Test-Path -LiteralPath $codeExe -PathType Leaf) -and (Test-Path -LiteralPath $codeCmd -PathType Leaf)) 'VSC01' `
        'VS Code binaries (Code.exe / bin\code.cmd) missing in vscode\' `
        'Thiếu Code.exe hoặc bin\code.cmd trong thư mục vscode\' `
        'Re-run with --force to re-extract the VS Code archive.' `
        'Chạy lại với --force để giải nén lại VS Code.'

    # 7b. Raylib (flatten top-level raylib-5.5_win*_mingw-w64\ into <ROOT>\raylib\)
    $raylibDir = Join-Path $Root 'raylib'
    $raylibHeader = Join-Path $raylibDir 'include\raylib.h'
    $raylibLib = Join-Path $raylibDir 'lib\libraylib.a'

    if ((Test-Path -LiteralPath $raylibHeader -PathType Leaf) -and (Test-Path -LiteralPath $raylibLib -PathType Leaf) -and -not $Force) {
        Write-Ok '7/10' ("Existing Raylib 5.5 verified intact at {0}" -f $raylibDir)
    } else {
        Assert-Guard (-not [string]::IsNullOrEmpty($RaylibZip) -and (Test-Path -LiteralPath $RaylibZip -PathType Leaf)) 'RAY01' `
            'Raylib ZIP archive missing for extraction' `
            'Thiếu file nén Raylib để giải nén' `
            'Re-run without --skip-download or place Raylib archive in _downloads\.' `
            'Chạy lại không kèm --skip-download hoặc đặt file Raylib vào _downloads\.'

        if ($null -ne $RaylibArt) {
            $rayZipChk = Test-ArtifactFile -FilePath $RaylibZip -MinBytes $RaylibArt.MinBytes -ExpectedMagic $RaylibArt.Magic -Label $RaylibArt.FileName -ExpectedBytes $RaylibArt.ExpectedBytes -ExpectedSha256 $RaylibArt.Sha256 -UnzipExe $UnzipExe
            Assert-Guard $rayZipChk.IsValid $rayZipChk.FailCode $rayZipChk.EnMissing $rayZipChk.ViMissing $rayZipChk.EnFix $rayZipChk.ViFix
        }

        $rayStage = Join-Path $Root '_stage_raylib'
        Expand-ZipSafe -ZipPath $RaylibZip -StageDir $rayStage -UnzipExe $UnzipExe -Label 'Raylib 5.5'

        $srcRoot = $rayStage
        if (-not (Test-Path -LiteralPath (Join-Path $rayStage 'include\raylib.h'))) {
            $subDirs = @(Get-ChildItem -LiteralPath $rayStage | Where-Object { $_.PSIsContainer })
            if ($subDirs.Length -eq 1) {
                $srcRoot = $subDirs[0].FullName
            }
        }

        if (Test-Path -LiteralPath $raylibDir) {
            Remove-Item -LiteralPath $raylibDir -Recurse -Force
        }
        if ($srcRoot -ne $rayStage) {
            Move-Item -LiteralPath $srcRoot -Destination $raylibDir -Force
            Remove-Item -LiteralPath $rayStage -Recurse -Force -ErrorAction SilentlyContinue
        } else {
            Move-Item -LiteralPath $rayStage -Destination $raylibDir -Force
        }
        Write-Utf8NoBom -Path (Join-Path $raylibDir '.icrl-complete') -Content ("completed=" + [DateTime]::UtcNow.ToString('o'))
    }

    Assert-Guard ((Test-Path -LiteralPath $raylibHeader -PathType Leaf) -and (Test-Path -LiteralPath $raylibLib -PathType Leaf)) 'RAY01' `
        'Raylib headers or static library missing in raylib\ (include\raylib.h / lib\libraylib.a)' `
        'Thiếu include\raylib.h hoặc lib\libraylib.a trong thư mục raylib\' `
        'Verify Raylib 5.5 MinGW archive and re-run with --force.' `
        'Kiểm tra file nén Raylib 5.5 MinGW và chạy lại với --force.'

    Write-Ok '7/10' ("VS Code and Raylib extracted cleanly under {0}" -f $Root)
    return (New-Object PSObject -Property @{
        VscodeDir = $vscodeDir
        CodeExe   = $codeExe
        CodeCmd   = $codeCmd
        RaylibDir = $raylibDir
    })
}

# ----------------------------------------------------------------------------
# Stage 8: :configure_portable_vscode — Portable Mode + Settings + VSIX + Starter
# ----------------------------------------------------------------------------
function Set-PortableVscodeSettings {
    param(
        [string]$DataDir,
        [bool]$Force
    )
    $userDir = Join-Path (Join-Path $DataDir 'user-data') 'User'
    if (-not (Test-Path -LiteralPath $userDir)) {
        [void](New-Item -ItemType Directory -Path $userDir -Force)
    }
    $settingsPath = Join-Path $userDir 'settings.json'

    $requiredPairs = @(
        @{ Key = 'update.mode'; JsonVal = '"none"' },
        @{ Key = 'extensions.autoUpdate'; JsonVal = 'false' },
        @{ Key = 'extensions.autoCheckUpdates'; JsonVal = 'false' },
        @{ Key = 'telemetry.telemetryLevel'; JsonVal = '"off"' }
    )

    if (-not $Force -and (Test-Path -LiteralPath $settingsPath -PathType Leaf)) {
        $raw = [System.IO.File]::ReadAllText($settingsPath, [System.Text.Encoding]::UTF8)
        $trimmed = if ($null -ne $raw) { $raw.Trim() } else { '' }
        if (-not [string]::IsNullOrEmpty($trimmed) -and $trimmed.StartsWith('{') -and $trimmed.EndsWith('}')) {
            $updated = $raw
            $missingLines = New-Object System.Collections.ArrayList
            foreach ($pair in $requiredPairs) {
                $escapedKey = [regex]::Escape($pair.Key)
                $pat = '(?m)("' + $escapedKey + '"\s*:\s*)(?:"(?:\\.|[^"\\])*"|true|false|null|-?\d+(?:\.\d+)?)'
                if ([regex]::IsMatch($updated, $pat)) {
                    $updated = [regex]::Replace($updated, $pat, ('${1}' + $pair.JsonVal), 1)
                } else {
                    [void]$missingLines.Add(('  "{0}": {1}' -f $pair.Key, $pair.JsonVal))
                }
            }
            if ($missingLines.Count -gt 0) {
                $braceIdx = $updated.IndexOf('{')
                $afterBrace = $updated.Substring($braceIdx + 1)
                $hasExistingProps = ($afterBrace -match '"[^"]+"\s*:')
                $suffix = if ($hasExistingProps) { ',' } else { '' }
                $insertBlock = "`r`n" + ($missingLines.ToArray([string]) -join ",`r`n") + $suffix
                $updated = $updated.Substring(0, $braceIdx + 1) + $insertBlock + $afterBrace
            }
            Write-Utf8NoBom -Path $settingsPath -Content $updated
            return $settingsPath
        } elseif (-not [string]::IsNullOrEmpty($trimmed)) {
            $bakPath = $settingsPath + '.bak'
            Copy-Item -LiteralPath $settingsPath -Destination $bakPath -Force
            Write-WarnNote '8/10' ("Existing settings.json was non-object; backed up to {0}" -f $bakPath)
        }
    }

    $freshJson = @"
{
  "update.mode": "none",
  "extensions.autoUpdate": false,
  "extensions.autoCheckUpdates": false,
  "telemetry.telemetryLevel": "off"
}
"@
    Write-Utf8NoBom -Path $settingsPath -Content $freshJson
    return $settingsPath
}

function Test-StarterPathSafe {
    param([string]$DirPath)
    if ([string]::IsNullOrEmpty($DirPath)) { return $false }
    if ($DirPath.StartsWith('\\')) { return $false }
    if ($DirPath -match '\s') { return $false }
    if ($DirPath -match '[^\x21-\x7E]') { return $false }
    return $true
}

function Invoke-ConfigurePortableVscode {
    param(
        [string]$Root,
        [string]$Arch,
        [string]$ScriptDir,
        [string]$CodeCmd,
        [string]$VsixPath,
        [bool]$Force,
        [string]$UnzipExe = '',
        [PSObject]$CpptoolsArt = $null
    )
    Write-Step '8/10' 'Configuring Portable VS Code, settings, cpptools VSIX, and raylib-starter... (Cấu hình VS Code Portable & project...)'

    $dataDir = Join-Path $Root 'vscode\data'
    if (-not (Test-Path -LiteralPath $dataDir)) {
        [void](New-Item -ItemType Directory -Path $dataDir -Force)
    }
    Assert-Guard (Test-Path -LiteralPath $dataDir) 'VSC02' `
        'Failed to create portable vscode\data directory' `
        'Không thể tạo thư mục portable vscode\data' `
        'Ensure write permissions in <ROOT>\vscode\data.' `
        'Đảm bảo quyền ghi trong thư mục <ROOT>\vscode\data.'

    $settingsFile = Set-PortableVscodeSettings -DataDir $dataDir -Force $Force
    Write-Ok '8/10' ("Portable VS Code self-preservation settings applied: {0}" -f $settingsFile)

    [string[]]$existingExt = Get-InstalledCpptoolsDirs -Root $Root
    $vsixExit = 0
    $vsixOutput = ''
    $extListRaw = ''
    $prevElectronRunAsNode = $env:ELECTRON_RUN_AS_NODE
    try {
        $env:ELECTRON_RUN_AS_NODE = $null
        if ($existingExt.Length -eq 0 -or $Force) {
            Assert-Guard (-not [string]::IsNullOrEmpty($VsixPath) -and (Test-Path -LiteralPath $VsixPath -PathType Leaf)) 'VSC03' `
                'cpptools .vsix package missing for installation' `
                'Thiếu gói .vsix của ms-vscode.cpptools để cài đặt' `
                'Re-run without --skip-download or place the pinned .vsix in _downloads\.' `
                'Chạy lại không kèm --skip-download hoặc đặt file .vsix vào _downloads\.'

            if ($null -ne $CpptoolsArt) {
                $vsixChk = Test-ArtifactFile -FilePath $VsixPath -MinBytes $CpptoolsArt.MinBytes -ExpectedMagic $CpptoolsArt.Magic -Label $CpptoolsArt.FileName -ExpectedBytes $CpptoolsArt.ExpectedBytes -ExpectedSha256 $CpptoolsArt.Sha256 -UnzipExe $UnzipExe
                Assert-Guard $vsixChk.IsValid $vsixChk.FailCode $vsixChk.EnMissing $vsixChk.ViMissing $vsixChk.EnFix $vsixChk.ViFix
            }

            $installRes = Invoke-NativeCapture -ExePath $CodeCmd -ArgArray @('--install-extension', $VsixPath, '--force')
            $vsixExit = $installRes.ExitCode
            $vsixOutput = $installRes.Output
        }

        $listRes = Invoke-NativeCapture -ExePath $CodeCmd -ArgArray @('--list-extensions')
        $extListRaw = $listRes.Output
        if ($listRes.ExitCode -ne 0 -and -not [string]::IsNullOrEmpty($listRes.Output)) {
            Write-WarnNote '8/10' ("code.cmd --list-extensions returned exit {0}: {1}" -f $listRes.ExitCode, $listRes.Output)
        }
    } finally {
        $env:ELECTRON_RUN_AS_NODE = $prevElectronRunAsNode
    }

    [string[]]$installedDirs = Get-InstalledCpptoolsDirs -Root $Root
    $cpptoolsReady = ($vsixExit -eq 0) -and ($installedDirs.Length -gt 0) -and (($listRes.ExitCode -ne 0) -or ($extListRaw -match 'ms-vscode\.cpptools'))
    if (-not $cpptoolsReady -and -not [string]::IsNullOrEmpty($vsixOutput)) {
        Write-WarnNote '8/10' ("cpptools install output: {0}" -f $vsixOutput)
    }

    Assert-Guard $cpptoolsReady 'VSC03' `
        ("Failed to install or verify ms-vscode.cpptools in vscode\data\extensions (exit={0})" -f $vsixExit) `
        ("Không thể cài đặt hoặc xác minh extension ms-vscode.cpptools trong vscode\data\extensions (exit={0})" -f $vsixExit) `
        'Verify vscode\data\extensions permissions, KB2999226 (Win7 UCRT), and matching VSIX version, then retry.' `
        'Kiểm tra quyền thư mục vscode\data\extensions, KB2999226 (Win7 UCRT) và phiên bản VSIX rồi thử lại.'

    # Always isolate generated starter workspace under <ROOT>\raylib-starter (never write into $ScriptDir)
    $starterDir = Join-Path $Root 'raylib-starter'
    $starterPathSafe = Test-StarterPathSafe -DirPath $starterDir
    Assert-Guard $starterPathSafe 'CFG01' `
        ("Starter directory '{0}' contains spaces, non-ASCII accents, or UNC prefix" -f $starterDir) `
        ("Thư mục starter '{0}' chứa khoảng trắng, dấu tiếng Việt hoặc đường dẫn UNC" -f $starterDir) `
        'Pass an ASCII subfolder without spaces via --root <PATH> (for example D:\dev).' `
        'Truyền đường dẫn ASCII không khoảng trắng qua --root <PATH> (ví dụ D:\dev).'
    if (-not (Test-Path -LiteralPath $starterDir)) {
        [void](New-Item -ItemType Directory -Path $starterDir -Force)
    }

    $starterMain = Join-Path $starterDir 'main.cpp'
    $seedMain = ''
    if (-not [string]::IsNullOrEmpty($ScriptDir)) {
        $seedMain = Join-Path $ScriptDir 'raylib-starter\main.cpp'
    }
    $hasSeedMain = (-not [string]::IsNullOrEmpty($seedMain)) -and (Test-Path -LiteralPath $seedMain -PathType Leaf)
    $seedIsTarget = $hasSeedMain -and $seedMain.Equals($starterMain, [System.StringComparison]::OrdinalIgnoreCase)

    if ((-not (Test-Path -LiteralPath $starterMain -PathType Leaf)) -or ($Force -and -not $seedIsTarget)) {
        if ($hasSeedMain -and -not $seedIsTarget) {
            Copy-Item -LiteralPath $seedMain -Destination $starterMain -Force
        } else {
            $defaultCpp = @"
// Build command (after running install-cpp-raylib.cmd):
//   g++ -std=c++20 main.cpp -I$Root\raylib\include -L$Root\raylib\lib -lraylib -lopengl32 -lgdi32 -lwinmm -o app.exe
// (Replace $Root with your chosen install root if installed elsewhere.)

#include "raylib.h"

int main() {
    const int screenWidth = 800;
    const int screenHeight = 450;

    InitWindow(screenWidth, screenHeight, "C++ & Raylib Starter - Ep01 (Xin chao!)");
    SetTargetFPS(60);

    while (!WindowShouldClose()) {
        BeginDrawing();
            ClearBackground(RAYWHITE);
            DrawText("Hello C++ & Raylib!", 225, 160, 32, DARKBLUE);
            DrawText("Xin chao lap trinh C++ & Raylib - Ep01!", 165, 210, 22, DARKGRAY);
            DrawText("Press ESC or close window to exit (Nhan ESC de thoat).", 140, 265, 18, GRAY);
        EndDrawing();
    }

    CloseWindow();
    return 0;
}
"@
            Write-Utf8NoBom -Path $starterMain -Content $defaultCpp
        }
    }

    $vscodeProjDir = Join-Path $starterDir '.vscode'
    if (-not (Test-Path -LiteralPath $vscodeProjDir)) {
        [void](New-Item -ItemType Directory -Path $vscodeProjDir -Force)
    }

    $gppWin = Join-Path $Root 'w64devkit\bin\g++.exe'
    $gdbWin = Join-Path $Root 'w64devkit\bin\gdb.exe'
    $gppForward = $gppWin.Replace('\', '/')
    $rayIncludeWin = Join-Path $Root 'raylib\include'
    $rayIncludeForward = $rayIncludeWin.Replace('\', '/')
    $rayLibWin = Join-Path $Root 'raylib\lib'
    $intelliMode = if ($Arch -eq 'x86') { 'windows-gcc-x86' } else { 'windows-gcc-x64' }

    $cCppProps = Join-Path $vscodeProjDir 'c_cpp_properties.json'
    $cCppJson = @"
{
  "version": 4,
  "configurations": [
    {
      "name": "Win32-w64devkit",
      "includePath": [
        "`${workspaceFolder}/**",
        "$(Escape-JsonValue $rayIncludeForward)"
      ],
      "defines": [
        "_DEBUG",
        "UNICODE",
        "_UNICODE"
      ],
      "compilerPath": "$(Escape-JsonValue $gppForward)",
      "cStandard": "c17",
      "cppStandard": "c++20",
      "intelliSenseMode": "$intelliMode"
    }
  ]
}
"@
    Write-Utf8NoBom -Path $cCppProps -Content $cCppJson

    $tasksJson = Join-Path $vscodeProjDir 'tasks.json'
    $tasksContent = @"
{
  "version": "2.0.0",
  "tasks": [
    {
      "type": "process",
      "label": "C++20: Build Raylib App",
      "command": "$(Escape-JsonValue $gppWin)",
      "args": [
        "-g",
        "-std=c++20",
        "`${file}",
        "-I$(Escape-JsonValue $rayIncludeWin)",
        "-L$(Escape-JsonValue $rayLibWin)",
        "-lraylib",
        "-lopengl32",
        "-lgdi32",
        "-lwinmm",
        "-o",
        "`${fileDirname}\\app.exe"
      ],
      "options": {
        "cwd": "`${fileDirname}"
      },
      "problemMatcher": [
        "`$gcc"
      ],
      "group": {
        "kind": "build",
        "isDefault": true
      }
    },
    {
      "type": "process",
      "label": "C++20: Build & Run Raylib App",
      "command": "`${fileDirname}\\app.exe",
      "args": [],
      "dependsOn": [
        "C++20: Build Raylib App"
      ],
      "dependsOrder": "sequence",
      "options": {
        "cwd": "`${fileDirname}"
      },
      "presentation": {
        "reveal": "always",
        "panel": "shared"
      },
      "problemMatcher": []
    }
  ]
}
"@
    Write-Utf8NoBom -Path $tasksJson -Content $tasksContent

    $launchJson = Join-Path $vscodeProjDir 'launch.json'
    $launchContent = @"
{
  "version": "0.2.0",
  "configurations": [
    {
      "name": "C++20: Debug Raylib App (gdb)",
      "type": "cppdbg",
      "request": "launch",
      "program": "`${fileDirname}\\app.exe",
      "args": [],
      "stopAtEntry": false,
      "cwd": "`${fileDirname}",
      "environment": [],
      "externalConsole": false,
      "MIMode": "gdb",
      "miDebuggerPath": "$(Escape-JsonValue $gdbWin)",
      "setupCommands": [
        {
          "description": "Enable pretty-printing for gdb",
          "text": "-enable-pretty-printing",
          "ignoreFailures": true
        }
      ],
      "preLaunchTask": "C++20: Build Raylib App"
    }
  ]
}
"@
    Write-Utf8NoBom -Path $launchJson -Content $launchContent

    $rootLauncher = Join-Path $Root 'open-vscode.cmd'
    $codeExeWin = Join-Path $Root 'vscode\Code.exe'
    $w64BinWin = Join-Path $Root 'w64devkit\bin'
    $vscBinWin = Join-Path $Root 'vscode\bin'
    $launcherContent = "@echo off`r`nsetlocal EnableExtensions`r`nset `"ELECTRON_RUN_AS_NODE=`"`r`nset `"PATH=$w64BinWin;$vscBinWin;%PATH%`"`r`nstart `"`" `"$codeExeWin`" `"$starterDir`" `"$starterMain`"`r`n"
    Write-Utf8NoBom -Path $rootLauncher -Content $launcherContent

    $starterLauncher = Join-Path $starterDir 'open-vscode.cmd'
    if (-not $starterLauncher.Equals($rootLauncher, [System.StringComparison]::OrdinalIgnoreCase)) {
        Write-Utf8NoBom -Path $starterLauncher -Content $launcherContent
    }

    $cfgOk = (Test-Path -LiteralPath $starterMain -PathType Leaf) -and
             (Test-Path -LiteralPath $cCppProps -PathType Leaf) -and
             (Test-Path -LiteralPath $tasksJson -PathType Leaf) -and
             (Test-Path -LiteralPath $launchJson -PathType Leaf) -and
             (Test-Path -LiteralPath $rootLauncher -PathType Leaf) -and
             (Test-Path -LiteralPath $starterLauncher -PathType Leaf)
    Assert-Guard $cfgOk 'CFG01' `
        'Failed to write raylib-starter\main.cpp, .vscode configs, or open-vscode.cmd' `
        'Không thể ghi raylib-starter\main.cpp, cấu hình .vscode hoặc open-vscode.cmd' `
        'Verify write permissions inside raylib-starter and <ROOT> folders and retry.' `
        'Kiểm tra quyền ghi trong thư mục raylib-starter và <ROOT> rồi thử lại.'

    Write-Ok '8/10' ("Portable VS Code + cpptools + starter ready at {0}" -f $starterDir)
    return (New-Object PSObject -Property @{
        StarterDir   = $starterDir
        StarterMain  = $starterMain
        CCppProps    = $cCppProps
        TasksJson    = $tasksJson
        LaunchJson   = $launchJson
        SettingsJson = $settingsFile
        LauncherCmd  = $rootLauncher
    })
}

# ----------------------------------------------------------------------------
# Stage 9: :update_user_path — Safe HKCU\Environment + Reflection.Emit Broadcast
# ----------------------------------------------------------------------------
function Broadcast-EnvChange {
    try {
        $typeName = 'IcrlNativeEnvBroadcast'
        $t = $typeName -as [type]
        if ($null -eq $t) {
            $asmName = New-Object System.Reflection.AssemblyName('IcrlNativeEnvAsm')
            $asmBuilder = [System.AppDomain]::CurrentDomain.DefineDynamicAssembly($asmName, [System.Reflection.Emit.AssemblyBuilderAccess]::Run)
            $modBuilder = $asmBuilder.DefineDynamicModule('IcrlNativeEnvMod')
            $tb = $modBuilder.DefineType($typeName, [System.Reflection.TypeAttributes]'Public, Class')
            $paramTypes = [type[]]@([IntPtr], [uint32], [UIntPtr], [string], [uint32], [uint32], [UIntPtr].MakeByRefType())
            $mb = $tb.DefinePInvokeMethod(
                'SendMessageTimeoutW',
                'user32.dll',
                [System.Reflection.MethodAttributes]'Public, Static, PinvokeImpl',
                [System.Reflection.CallingConventions]::Standard,
                [IntPtr],
                $paramTypes,
                [System.Runtime.InteropServices.CallingConvention]::Winapi,
                [System.Runtime.InteropServices.CharSet]::Unicode
            )
            $mb.SetImplementationFlags([System.Reflection.MethodImplAttributes]::PreserveSig)
            $t = $tb.CreateType()
        }
        $res = [UIntPtr]::Zero
        [void]$t::SendMessageTimeoutW([IntPtr]0xffff, [uint32]0x001A, [UIntPtr]::Zero, 'Environment', [uint32]2, [uint32]3000, [ref]$res)
    } catch {
        Write-WarnNote '9/10' ("Broadcast WM_SETTINGCHANGE warning: {0}" -f $_.Exception.Message)
    }
}

function Merge-UserPathEntries {
    param(
        [string]$ExistingRaw,
        [string[]]$PrependEntries
    )
    $seen = @{}
    $ordered = New-Object System.Collections.ArrayList

    if ($null -ne $PrependEntries) {
        foreach ($p in @($PrependEntries)) {
            if ([string]::IsNullOrEmpty($p)) { continue }
            $norm = $p.Trim().TrimEnd('\')
            if ([string]::IsNullOrEmpty($norm)) { continue }
            $key = $norm.ToLowerInvariant()
            if (-not $seen.ContainsKey($key)) {
                $seen[$key] = $true
                [void]$ordered.Add($norm)
            }
        }
    }

    if (-not [string]::IsNullOrEmpty($ExistingRaw)) {
        foreach ($seg in @($ExistingRaw -split ';')) {
            if ([string]::IsNullOrEmpty($seg)) { continue }
            $trimmed = $seg.Trim()
            if ([string]::IsNullOrEmpty($trimmed)) { continue }
            $key = $trimmed.TrimEnd('\').ToLowerInvariant()
            if (-not $seen.ContainsKey($key)) {
                $seen[$key] = $true
                [void]$ordered.Add($trimmed)
            }
        }
    }

    return ($ordered.ToArray([string]) -join ';')
}

function Resolve-SafeUserPath {
    param(
        [string]$ExistingRaw,
        [string[]]$AddEntries
    )
    $merged = Merge-UserPathEntries -ExistingRaw $ExistingRaw -PrependEntries $AddEntries
    if ([string]::IsNullOrEmpty($merged)) {
        return (New-Object PSObject -Property @{
            IsValid   = $false
            FailCode  = 'PTH02'
            Value     = ''
            EnMissing = 'Merged User Path cannot be empty'
            ViMissing = 'Giá trị User Path không được rỗng'
            EnFix     = 'Provide at least one valid toolchain bin directory before updating PATH.'
            ViFix     = 'Cần ít nhất một đường dẫn thư mục bin hợp lệ trước khi cập nhật PATH.'
        })
    }
    if ($merged.Length -gt 32767) {
        return (New-Object PSObject -Property @{
            IsValid   = $false
            FailCode  = 'PTH02'
            Value     = $merged
            EnMissing = ("User Path exceeds Windows 32767 character limit ({0} chars)" -f $merged.Length)
            ViMissing = ("Độ dài User Path vượt quá giới hạn 32767 ký tự (hiện {0})" -f $merged.Length)
            EnFix     = 'Clean unused entries from your User Path before re-running.'
            ViFix     = 'Dọn bớt các đường dẫn cũ không dùng trong User Path rồi chạy lại.'
        })
    }
    return (New-Object PSObject -Property @{
        IsValid   = $true
        FailCode  = ''
        Value     = $merged
        EnMissing = ''
        ViMissing = ''
        EnFix     = ''
        ViFix     = ''
    })
}

function Test-PathSegmentsContain {
    param(
        [string]$PathValue,
        [string]$ExpectedEntry
    )
    if ([string]::IsNullOrEmpty($PathValue) -or [string]::IsNullOrEmpty($ExpectedEntry)) { return $false }
    $target = $ExpectedEntry.Trim().TrimEnd('\').ToLowerInvariant()
    foreach ($seg in @($PathValue -split ';')) {
        if ([string]::IsNullOrEmpty($seg)) { continue }
        $norm = $seg.Trim().Trim('"').TrimEnd('\').ToLowerInvariant()
        if ($norm -eq $target) {
            return $true
        }
    }
    return $false
}

function Invoke-UpdateUserPath {
    param(
        [string]$Root,
        [bool]$SkipPath
    )
    Write-Step '9/10' 'Updating User PATH (HKCU\Environment ExpandString)... (Cập nhật biến môi trường User PATH...)'

    if ($SkipPath) {
        Write-WarnNote '9/10' 'Skipped HKCU\Environment\Path and process $env:PATH mutation (--skip-path).'
        return
    }

    $w64Bin = Join-Path $Root 'w64devkit\bin'
    $vscBin = Join-Path $Root 'vscode\bin'

    [string[]]$shadows = Find-SystemPathShadows -Root $Root
    if ($shadows.Length -gt 0) {
        Write-WarnNote '9/10' ("System PATH (HKLM) contains shadowing tools that take precedence over User PATH: {0}. Consider removing old MinGW/VS Code from System PATH or launch via open-vscode.cmd. (System PATH đang chứa bản g++/code cũ có thể đè User PATH; nên dọn System PATH hoặc mở bằng open-vscode.cmd.)" -f ($shadows -join ', '))
    }

    $env:PATH = Merge-UserPathEntries -ExistingRaw $env:PATH -PrependEntries @($w64Bin, $vscBin)

    $hkcuEnvKey = $null
    $regErr = ''
    try {
        $hkcuEnvKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
        if ($null -eq $hkcuEnvKey) {
            $hkcuEnvKey = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
        }
    } catch {
        $hkcuEnvKey = $null
        $regErr = $_.Exception.Message
    }

    Assert-Guard ($null -ne $hkcuEnvKey) 'PTH01' `
        ("Cannot open writable HKCU\Environment registry key{0}" -f $(if ([string]::IsNullOrEmpty($regErr)) { '' } else { ': ' + $regErr })) `
        'Không thể mở khóa Registry HKCU\Environment để ghi' `
        'Open Windows Environment Variables dialog and verify User Path is writable.' `
        'Mở cài đặt Environment Variables của Windows và kiểm tra quyền sửa User Path.'

    $readback = ''
    try {
        $rawObj = $hkcuEnvKey.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $existingVal = ''
        if ($null -eq $rawObj) {
            $existingVal = ''
        } elseif ($rawObj -is [string[]]) {
            Write-WarnNote '9/10' 'Existing HKCU\Environment\Path was REG_MULTI_SZ; normalizing to semicolon-separated REG_EXPAND_SZ.'
            $existingVal = (@($rawObj) | Where-Object { -not [string]::IsNullOrEmpty($_) }) -join ';'
        } elseif ($rawObj -is [string]) {
            $existingVal = $rawObj
        } else {
            Write-WarnNote '9/10' ("Existing HKCU\Environment\Path had unexpected type '{0}'; converting safely." -f $rawObj.GetType().Name)
            $existingVal = [string]$rawObj
        }

        $pathCheck = Resolve-SafeUserPath -ExistingRaw $existingVal -AddEntries @($w64Bin, $vscBin)
        Assert-Guard $pathCheck.IsValid $pathCheck.FailCode $pathCheck.EnMissing $pathCheck.ViMissing $pathCheck.EnFix $pathCheck.ViFix

        $hkcuEnvKey.SetValue('Path', $pathCheck.Value, [Microsoft.Win32.RegistryValueKind]::ExpandString)
        $rbObj = $hkcuEnvKey.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
        $readback = if ($rbObj -is [string[]]) { ($rbObj -join ';') } else { [string]$rbObj }
    } finally {
        if ($null -ne $hkcuEnvKey) { $hkcuEnvKey.Close() }
    }

    $pathOk = (Test-PathSegmentsContain -PathValue $readback -ExpectedEntry $w64Bin) -and
              (Test-PathSegmentsContain -PathValue $readback -ExpectedEntry $vscBin)
    Assert-Guard $pathOk 'PTH03' `
        'Failed to verify w64devkit\bin and vscode\bin segments in HKCU\Environment\Path' `
        'Không xác minh được w64devkit\bin và vscode\bin trong HKCU Path sau khi lưu' `
        'Open Windows Environment Variables and add w64devkit\bin and vscode\bin manually.' `
        'Mở Environment Variables và thêm thủ công w64devkit\bin và vscode\bin vào User Path.'

    Broadcast-EnvChange
    Write-Ok '9/10' ("HKCU\Environment\Path updated with {0} and {1}" -f $w64Bin, $vscBin)
}

# ----------------------------------------------------------------------------
# Stage 10: :verify_raylib_compile — Compile & Link Starter Smoke Binary
# ----------------------------------------------------------------------------
function Invoke-VerifyRaylibCompile {
    param(
        [string]$Root,
        [string]$GppExe,
        [string]$StarterMain
    )
    Write-Step '10/10' 'Compiling raylib-starter\main.cpp smoke test... (Biên dịch kiểm thử raylib-starter\main.cpp...)'

    $smokeDir = Join-Path $Root '_smoke'
    if (-not (Test-Path -LiteralPath $smokeDir)) {
        [void](New-Item -ItemType Directory -Path $smokeDir -Force)
    }
    $smokeExe = Join-Path $smokeDir 'raylib_starter_smoke.exe'
    if (Test-Path -LiteralPath $smokeExe) {
        Remove-Item -LiteralPath $smokeExe -Force -ErrorAction SilentlyContinue
    }

    $rayInc = Join-Path $Root 'raylib\include'
    $rayLib = Join-Path $Root 'raylib\lib'

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    $gppRawOut = $null
    $gppExit = 1
    try {
        $gppRawOut = & $GppExe '-std=c++20' $StarterMain ('-I' + $rayInc) ('-L' + $rayLib) '-lraylib' '-lopengl32' '-lgdi32' '-lwinmm' '-o' $smokeExe 2>&1
        $gppExit = if ($null -ne $LASTEXITCODE) { [int]$LASTEXITCODE } else { 1 }
    } catch {
        $gppExit = 1
        $gppRawOut = @($_.Exception.Message)
    } finally {
        $ErrorActionPreference = $prevEap
    }

    $compilerText = ''
    if ($null -ne $gppRawOut) {
        $outLines = New-Object System.Collections.ArrayList
        foreach ($ln in @($gppRawOut)) {
            if ($null -eq $ln) { continue }
            [void]$outLines.Add($ln.ToString())
        }
        $compilerText = ($outLines.ToArray([string]) -join "`n").Trim()
    }

    $exeExists = Test-Path -LiteralPath $smokeExe -PathType Leaf
    $exeLen = if ($exeExists) { (Get-Item -LiteralPath $smokeExe).Length } else { 0L }
    $exeMagic = if ($exeExists) { Test-MagicBytes -FilePath $smokeExe -ExpectedMagic 'MZ' } else { $false }

    $compileOk = ($gppExit -eq 0 -and $exeExists -and $exeLen -ge 4096 -and $exeMagic)
    if (-not $compileOk -and -not [string]::IsNullOrEmpty($compilerText)) {
        Write-Host $compilerText -ForegroundColor Red
    }

    $errSuffix = if ([string]::IsNullOrEmpty($compilerText)) { '' } else { '; ' + $compilerText.Split("`n")[0].Trim() }
    Assert-Guard $compileOk 'BLD01' `
        ("Failed to compile & link raylib-starter\main.cpp (g++ exit={0}, bytes={1}{2})" -f $gppExit, $exeLen, $errSuffix) `
        ("Biên dịch thử raylib-starter\main.cpp thất bại (g++ exit={0}, bytes={1})" -f $gppExit, $exeLen) `
        'Verify g++.exe and raylib\lib\libraylib.a architecture match and inspect compiler error above.' `
        'Kiểm tra kiến trúc g++.exe khớp với raylib\lib\libraylib.a và xem chi tiết lỗi biên dịch ở trên.'

    if (Test-Path -LiteralPath $smokeExe) {
        Remove-Item -LiteralPath $smokeExe -Force -ErrorAction SilentlyContinue
    }
    $remainingSmoke = @(Get-ChildItem -LiteralPath $smokeDir -Force -ErrorAction SilentlyContinue)
    if ($remainingSmoke.Length -eq 0) {
        Remove-Item -LiteralPath $smokeDir -Force -ErrorAction SilentlyContinue
    }

    Write-Ok '10/10' ("Smoke compile & link passed ({0:N0} B verified, temporary binary cleaned)" -f $exeLen)
    return $exeLen
}

# === BEGIN_MAIN_ORCHESTRATION ===
# ============================================================================
# Main Orchestration
# ============================================================================
try {
    try {
        [Console]::OutputEncoding = [System.Text.Encoding]::UTF8
    } catch {
        Write-WarnNote '1/10' ("Console UTF-8 OutputEncoding unavailable: {0}" -f $_.Exception.Message)
    }

    Write-Step '1/10' 'Preflight PowerShell runtime and CLI flags... (Kiểm tra PowerShell & tham số dòng lệnh...)'

    $psMajor = 0
    if ($null -ne $PSVersionTable -and $null -ne $PSVersionTable.PSVersion) {
        $psMajor = [int]$PSVersionTable.PSVersion.Major
    }
    Assert-Guard ($psMajor -ge 2) 'PS01' `
        'PowerShell v2.0+ runtime is required' `
        'Cần PowerShell v2.0+ trở lên' `
        'Install Windows Management Framework 2.0+ on Windows 7.' `
        'Cài đặt Windows Management Framework 2.0+ trên Windows 7.'

    if ([System.Environment]::Version.Major -lt 4) {
        Write-WarnNote '1/10' ("PowerShell is running on CLR {0} (CLR 2.0); Tier 1 TLS 1.2 & .NET ZipFile disabled, using curl/bitsadmin/unzip/Shell fallbacks." -f [System.Environment]::Version.ToString())
    }

    [string[]]$cliTokens = Get-InstallerCliTokens
    $opts = Parse-InstallerOptionTokens -Tokens $cliTokens
    Assert-Guard ([string]::IsNullOrEmpty($opts.ErrorMessage)) 'CLI01' `
        ("Invalid CLI option: {0}" -f $opts.ErrorMessage) `
        ("Tham số dòng lệnh không hợp lệ: {0}" -f $opts.ErrorMessage) `
        'Re-run with --help to inspect valid options.' `
        'Chạy lại với --help để xem các tùy chọn hợp lệ.'

    if ($opts.Help) {
        Show-Usage
        exit 0
    }

    Write-Ok '1/10' ("PowerShell v{0}.{1} (CLR {2}) ready." -f $PSVersionTable.PSVersion.Major, $PSVersionTable.PSVersion.Minor, [System.Environment]::Version.ToString())

    $scriptDir = $env:INSTALLER_DIR
    if ([string]::IsNullOrEmpty($scriptDir)) {
        $scriptDir = (Get-Location).Path
    }
    $scriptDir = $scriptDir.TrimEnd('\')

    $isReadOnlyMode = ($opts.DryRun -or $opts.CheckOnly)
    $osMeta = Invoke-DetectOsArch
    $netCaps = Invoke-CheckNetFxTls -OsVersion $osMeta.OsVersion -DryRun $opts.DryRun -SkipDownload $opts.SkipDownload -PreferTransport $opts.PreferTransport
    $installRoot = Invoke-SelectInstallRoot -RootOverride $opts.RootOverride -ReadOnly $isReadOnlyMode -SkipDownload $opts.SkipDownload -Force $opts.Force
    $allCached = Test-AllArtifactsCached -Root $installRoot -Artifacts $osMeta.Artifacts
    $instStatus = Get-ComponentInstallStatus -Root $installRoot
    [string[]]$locks = Get-RunningToolchainLocks -Root $installRoot
    [string[]]$pathShadows = Find-SystemPathShadows -Root $installRoot

    if ($isReadOnlyMode) {
        $activeSummary = if ($netCaps.HasAnyTransport) { ($netCaps.ActiveTransports -join ' -> ') } else { 'NONE' }
        $locksSummary = if ($locks.Length -gt 0) { ($locks -join '; ') } else { 'NONE' }
        $shadowsSummary = if ($pathShadows.Length -gt 0) { ($pathShadows -join ', ') } else { 'NONE' }
        Write-Host ""
        Write-Host "======================================================================"
        Write-Host ("  [{0}] Matrix & Guard Summary (Read-Only)" -f $(if ($opts.DryRun) { 'DRY-RUN' } else { 'CHECK-ONLY' }))
        Write-Host "======================================================================"
        Write-Host ("  Track        : {0}" -f $osMeta.Track)
        Write-Host ("  OS / Arch    : NT {0}.{1} / {2}" -f $osMeta.OsVersion.Major, $osMeta.OsVersion.Minor, $osMeta.Arch)
        Write-Host ("  PS / CLR     : v{0}.{1} / CLR {2}" -f $PSVersionTable.PSVersion.Major, $PSVersionTable.PSVersion.Minor, [System.Environment]::Version.ToString())
        if ($osMeta.OsVersion.Major -eq 6 -and $osMeta.OsVersion.Minor -eq 1) {
            Write-Host ("  Win7 UCRT    : {0}" -f $(if ($osMeta.UcrtReady) { 'OK (ucrtbase.dll present)' } else { 'MISSING (recommend KB2999226)' }))
        }
        Write-Host ("  Install Root : {0}" -f $installRoot)
        Write-Host ("  Transports   : {0} (HttpWebRequest={1}, CurlExe={2}, BitsAdmin={3})" -f $activeSummary, $netCaps.WebClientOk, $netCaps.CurlOk, $netCaps.BitsOk)
        Write-Host ("  Cache Ready  : {0} ({1}\_downloads)" -f $allCached, $installRoot)
        Write-Host ("  Tools Ready  : w64devkit={0}, vscode={1}, cpptools={2}, raylib={3}" -f $instStatus.w64devkit, $instStatus.vscode, $instStatus.cpptools, $instStatus.raylib)
        Write-Host ("  Active Locks : {0}" -f $locksSummary)
        Write-Host ("  PATH Shadows : {0}" -f $shadowsSummary)
        if ($null -ne $osMeta.Artifacts) {
            foreach ($art in $osMeta.Artifacts) {
                if ($null -eq $art) { continue }
                Write-Host ("  - {0,-10} : {1} ({2:N0} B, sha256={3}...) -> {4}" -f $art.Key, $art.Version, $art.ExpectedBytes, $art.Sha256.Substring(0, 12), $art.Url)
            }
        }
        Write-Host "======================================================================"

        Assert-DownloadChannelReady -Root $installRoot -AllCached $allCached -Capabilities $netCaps -Force $opts.Force -SkipDownload $opts.SkipDownload -AllInstalled $instStatus.AllReady
        exit 0
    }

    Assert-Guard ($locks.Length -eq 0) 'LCK01' `
        ("Running toolchain process is locking '{0}': {1}" -f $installRoot, ($locks -join '; ')) `
        ("Phát hiện tiến trình đang chạy và khóa thư mục '{0}': {1}" -f $installRoot, ($locks -join '; ')) `
        'Close VS Code, g++.exe, and gdb.exe under this root folder, then re-run.' `
        'Đóng VS Code, g++.exe và gdb.exe đang chạy trong thư mục cài đặt rồi chạy lại.'

    Assert-DownloadChannelReady -Root $installRoot -AllCached $allCached -Capabilities $netCaps -Force $opts.Force -SkipDownload $opts.SkipDownload -AllInstalled $instStatus.AllReady

    $artByKey = @{}
    foreach ($art in @($osMeta.Artifacts)) {
        if ($null -ne $art) { $artByKey[$art.Key] = $art }
    }

    $dlFiles = Invoke-DownloadArtifacts -Root $installRoot -Artifacts $osMeta.Artifacts -Force $opts.Force -SkipDownload $opts.SkipDownload -Capabilities $netCaps -PreferTransport $opts.PreferTransport -InstalledStatus $instStatus
    $w64Info = Invoke-InstallW64Devkit -Root $installRoot -SfxPath $dlFiles['w64devkit'] -Force $opts.Force
    $extractInfo = Invoke-ExtractZipSafe -Root $installRoot -VscodeZip $dlFiles['vscode'] -RaylibZip $dlFiles['raylib'] -UnzipExe $w64Info.UnzipExe -Force $opts.Force -VscodeArt $artByKey['vscode'] -RaylibArt $artByKey['raylib']
    $cfgInfo = Invoke-ConfigurePortableVscode -Root $installRoot -Arch $osMeta.Arch -ScriptDir $scriptDir -CodeCmd $extractInfo.CodeCmd -VsixPath $dlFiles['cpptools'] -Force $opts.Force -UnzipExe $w64Info.UnzipExe -CpptoolsArt $artByKey['cpptools']
    Invoke-UpdateUserPath -Root $installRoot -SkipPath $opts.SkipPath
    $smokeBytes = Invoke-VerifyRaylibCompile -Root $installRoot -GppExe $w64Info.GppExe -StarterMain $cfgInfo.StarterMain

    if ($opts.CleanDownloads) {
        $dlCleanDir = Join-Path $installRoot '_downloads'
        if (Test-Path -LiteralPath $dlCleanDir) {
            Remove-Item -LiteralPath $dlCleanDir -Recurse -Force
            Write-Ok 'CLEAN' ("Removed cached downloads folder {0} (--clean-downloads)." -f $dlCleanDir)
        }
    }

    Write-Host ""
    Write-Host "======================================================================"
    Write-Host "  [SUCCESS] C++20 + Raylib 5.5 + Portable VS Code Setup Complete!"
    Write-Host "======================================================================"
    Write-Host ("  Root         : {0}" -f $installRoot)
    Write-Host ("  w64devkit    : {0}" -f $w64Info.W64Dir)
    Write-Host ("  VS Code      : {0} (Portable Data: {0}\data)" -f $extractInfo.VscodeDir)
    Write-Host ("  Raylib 5.5   : {0}" -f $extractInfo.RaylibDir)
    Write-Host ("  Starter      : {0}" -f $cfgInfo.StarterMain)
    Write-Host ("  Launcher     : {0}" -f $cfgInfo.LauncherCmd)
    Write-Host ("  Smoke Check  : PASSED ({0:N0} B verified, temporary binary cleaned)" -f $smokeBytes)
    Write-Host "----------------------------------------------------------------------"
    Write-Host "  Next Steps / Các bước tiếp theo:"
    Write-Host ("    1. Double-click {0} (Mở VS Code Portable sẵn sàng code C++)" -f $cfgInfo.LauncherCmd)
    Write-Host "    2. Press Ctrl+Shift+B to build, or F5 to debug with gdb (Bấm Ctrl+Shift+B để build hoặc F5 để chạy/debug)"
    Write-Host "    3. Or run Task 'C++20: Build & Run Raylib App' from Terminal -> Run Task"
    Write-Host "======================================================================"
    exit 0
} catch {
    Write-ErrNotFound -Code 'RUN99' `
        ("Unexpected installer error: {0}" -f $_.Exception.Message) `
        ("Lỗi thực thi không mong muốn: {0}" -f $_.Exception.Message) `
        'Review the error detail above, close any locking apps, and re-run.' `
        'Xem chi tiết lỗi ở trên, đóng các ứng dụng đang khóa file rồi chạy lại.'
    exit 1
}
