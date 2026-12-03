# Installs Dudeling in Claude Desktop on 64-bit Windows (Intel or AMD), from PowerShell:
#   irm https://raw.githubusercontent.com/EASHVI-INFOTECH/dudeling-claude/main/scripts/install.ps1 | iex
# It downloads the latest release's bundle, checks it against the release's checksum, and opens it, which is the
# same as double-clicking it: Claude Desktop then asks you to install it. Run it again to update.
# $env:DUDELING_DOWNLOAD_ONLY = "1" stops before opening the file.

& {
  $ErrorActionPreference = "Stop"
  $ProgressPreference = "SilentlyContinue" # Invoke-WebRequest is many times slower with its progress bar
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

  $repo = "EASHVI-INFOTECH/dudeling-claude"
  $file = "dudeling-win32-x64.mcpb"
  $base = "https://github.com/$repo/releases/latest/download"

  function Fail($message) { Write-Host "Dudeling: $message" -ForegroundColor Red; throw "Dudeling wasn't installed." }

  if ($env:OS -ne "Windows_NT") { Fail "this command is for Windows. On a Mac, see https://github.com/$repo#install" }
  # Architecture 12 is ARM64; ask the processor, since an x64 PowerShell on ARM reports AMD64.
  $arch = (Get-CimInstance Win32_Processor | Select-Object -First 1).Architecture
  if ($arch -eq 12 -or -not [Environment]::Is64BitOperatingSystem) {
    Fail "needs a 64-bit Intel or AMD processor. ARM Windows PCs aren't supported yet."
  }

  # Look for Claude Desktop before downloading ~300 MB. Only a warning: it can be installed in ways not checked here.
  if ($env:DUDELING_DOWNLOAD_ONLY -ne "1") {
    $claude = (Test-Path (Join-Path $env:LOCALAPPDATA "AnthropicClaude")) -or
      (Test-Path "Registry::HKEY_CLASSES_ROOT\.mcpb") -or
      [bool](Get-AppxPackage -Name "*Claude*" -ErrorAction SilentlyContinue)
    if (-not $claude) {
      Write-Host "Dudeling: Claude Desktop wasn't found. If the file doesn't open, install it from https://claude.ai/download and run this again." -ForegroundColor Yellow
    }
  }

  $dir = Join-Path ([IO.Path]::GetTempPath()) ("dudeling-" + [Guid]::NewGuid().ToString("N").Substring(0, 8))
  New-Item -ItemType Directory -Path $dir | Out-Null # left in place: Claude Desktop reads the file after this ends
  $path = Join-Path $dir $file

  Write-Host "Downloading Dudeling..."
  try {
    Invoke-WebRequest -UseBasicParsing -Uri "$base/$file" -OutFile $path
    $sums = (Invoke-WebRequest -UseBasicParsing -Uri "$base/$file.sha256").Content
  } catch { Fail "couldn't download $base/$file ($($_.Exception.Message))" }
  if ($sums -is [byte[]]) { $sums = [Text.Encoding]::UTF8.GetString($sums) }
  $want = ($sums.Trim() -split "\s+")[0].ToLower()
  $got = (Get-FileHash -Algorithm SHA256 -Path $path).Hash.ToLower()
  if ($want -ne $got) { Fail "the download doesn't match its checksum. Nothing was installed; try again." }

  if ($env:DUDELING_DOWNLOAD_ONLY -eq "1") { Write-Host "Downloaded and checked: $path"; return }
  try { Start-Process -FilePath $path } catch {
    Fail "couldn't open the file in Claude Desktop. Install Claude Desktop from https://claude.ai/download, then run this again."
  }
  Write-Host "Claude Desktop is opening Dudeling: click Install."
  Write-Host 'Then ask Claude for a lesson, and choose "Always allow" when it asks to use Dudeling.'
}
