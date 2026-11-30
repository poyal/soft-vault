$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$destination = Join-Path $repoRoot '.tools/ffmpeg'
New-Item -ItemType Directory -Force -Path $destination | Out-Null
$archive = Join-Path $destination 'ffmpeg-9.1-essentials_build.zip'
$expected = 'B9BBBB3ACECE000CBEEC994F856649354E52C773807841E78908374B24D658FD'
if (-not (Test-Path -LiteralPath $archive)) {
  Invoke-WebRequest 'https://github.com/GyanD/codexffmpeg/releases/download/9.1/ffmpeg-9.1-essentials_build.zip' -OutFile $archive
}
if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ne $expected) { throw 'FFmpeg archive checksum mismatch.' }
Expand-Archive -LiteralPath $archive -DestinationPath (Join-Path $destination 'extracted') -Force
