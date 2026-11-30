# One-time setup on Windows. In PowerShell:
#   irm https://raw.githubusercontent.com/Spyroth/claude-dotfiles/main/bootstrap.ps1 | iex
# Use another repo: set $env:DOTFILES_REPO = "<owner>/<repo>" first.
$ErrorActionPreference = "Stop"
$repo = if ($env:DOTFILES_REPO) { $env:DOTFILES_REPO } else { "Spyroth/claude-dotfiles" }

function Fail($msg) { Write-Host "Error: $msg" -ForegroundColor Red; exit 1 }

if ($IsMacOS) { Fail "macOS isn't supported yet. Supported: Linux and Windows." }
if ($IsLinux) { Fail "On Linux, run bootstrap.sh instead (see the README)." }

function Find-Bash {
  $git = Get-Command git -ErrorAction SilentlyContinue
  if (-not $git) { return $null }
  $root = Split-Path (Split-Path $git.Source)
  $bash = Join-Path $root "bin\bash.exe"
  if (Test-Path $bash) { return $bash } else { return $null }
}

if (-not (Find-Bash)) {
  Write-Host "==> Installing Git for Windows" -ForegroundColor Cyan
  if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
    Fail "winget isn't available. Install Git for Windows from https://git-scm.com/download/win, then run this again."
  }
  winget install --id Git.Git -e --source winget --accept-package-agreements --accept-source-agreements
  $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
              [Environment]::GetEnvironmentVariable("Path", "User")
  if (-not (Find-Bash)) { Fail "Git was installed but not found. Open a new PowerShell window and run this again." }
}

# Some plugins run Node.js in their hooks. Missing Node isn't fatal: those hooks just fail.
if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
  Write-Host "==> Installing Node.js, used by some plugins' hooks" -ForegroundColor Cyan
  if (Get-Command winget -ErrorAction SilentlyContinue) {
    winget install --id OpenJS.NodeJS.LTS -e --source winget --accept-package-agreements --accept-source-agreements
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                [Environment]::GetEnvironmentVariable("Path", "User")
  }
  if (-not (Get-Command node -ErrorAction SilentlyContinue)) {
    Write-Host "Warning: Node.js couldn't be installed. Get it from https://nodejs.org: some plugins' hooks need it." -ForegroundColor Yellow
  }
}

$bash = Find-Bash
Write-Host "==> Running the setup with Git Bash" -ForegroundColor Cyan
& $bash -lc "curl -fsSL https://raw.githubusercontent.com/$repo/main/bootstrap.sh | bash -s -- $repo"
if ($LASTEXITCODE -ne 0) { Fail "The setup failed (see the messages above)." }
