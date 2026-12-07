# Installs Hive on Windows from its release channel:
#
#   irm https://hive.hokuro.dev/install.ps1 | iex
#
# The app goes to %LOCALAPPDATA%\Programs\Hive, with a Start menu entry; the
# engine goes inside WSL (~/.local/bin/hived), through the same channel's
# `install`. From then on, Hive updates itself.
#
# HIVE_CHANNEL points it at another channel (a URL).

# Messages in Spanish when Windows is, else in English. Kept ASCII (accents as
# [char]s), because `irm | iex` may not read the file as UTF-8.
$script:es = (Get-Culture).TwoLetterISOLanguageName -eq 'es'
function T([string]$en, [string]$es) { if ($script:es) { $es } else { $en } }
$a = [char]0xE1; $i = [char]0xED; $o = [char]0xF3; $u = [char]0xFA; $n = [char]0xF1

function Install-Hive {
    $ProgressPreference = 'SilentlyContinue'
    $channel = if ($env:HIVE_CHANNEL) { $env:HIVE_CHANNEL.TrimEnd('/') } else { 'https://github.com/hokuro-dev/hive-releases/releases/latest/download' }
    $site = if ($env:HIVE_SITE) { $env:HIVE_SITE.TrimEnd('/') } else { 'https://hive.hokuro.dev' }
    $asset = 'hive-app-windows-x64.tar.gz'

    if (-not [Environment]::Is64BitOperatingSystem) { throw (T 'Hive needs 64-bit Windows.' "Hive necesita Windows de 64 bits.") }
    if (-not (Get-Command wsl.exe -ErrorAction SilentlyContinue)) {
        throw (T "Hive's engine runs in WSL. Install it first (in an administrator terminal: wsl --install), then run this again." "El motor de Hive funciona en WSL. Inst${a}lalo primero (en una terminal de administrador: wsl --install) y vuelve a ejecutar esto.")
    }
    & wsl.exe -e true 2>$null
    if ($LASTEXITCODE -ne 0) {
        throw (T "WSL has no Linux distribution yet. Install one (wsl --install -d Ubuntu), open it once, then run this again." "WSL a${u}n no tiene una distribuci${o}n de Linux. Instala una (wsl --install -d Ubuntu), $([char]0xE1)brela una vez y vuelve a ejecutar esto.")
    }
    # After the checks above: Windows PowerShell treats a native program's
    # stderr as an error when this is on.
    $ErrorActionPreference = 'Stop'

    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("hive-install-" + [Guid]::NewGuid())
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        Write-Host (T 'Downloading Hive...' 'Descargando Hive...')
        Invoke-WebRequest -UseBasicParsing "$channel/SHA256SUMS" -OutFile "$tmp\SHA256SUMS"
        Invoke-WebRequest -UseBasicParsing "$channel/$asset" -OutFile "$tmp\$asset"
        $want = (Get-Content "$tmp\SHA256SUMS" | Where-Object { ($_ -split '\s+')[1] -eq $asset } | ForEach-Object { ($_ -split '\s+')[0] })
        $got = (Get-FileHash -Algorithm SHA256 "$tmp\$asset").Hash
        if (-not $want -or $got -ne $want.ToUpper()) { throw ((T "$asset is damaged, try again" "$asset ha llegado da${n}ado, vuelve a intentarlo") + " (sha256 $got != $want).") }
        tar.exe -xzf "$tmp\$asset" -C $tmp
        if ($LASTEXITCODE -ne 0) { throw ((T "Couldn't unpack" "No se pudo descomprimir") + " $asset.") }

        $dir = Join-Path $env:LOCALAPPDATA 'Programs\Hive'
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
        $exe = Join-Path $dir 'hive-app.exe'
        if (Test-Path $exe) {
            # A running program can be renamed on Windows, but not written over.
            $old = Join-Path $dir 'hive-app.old.exe'
            Remove-Item $old -Force -ErrorAction SilentlyContinue
            Move-Item $exe $old -Force
        }
        Copy-Item "$tmp\hive-app.exe" $exe

        $menu = Join-Path ([Environment]::GetFolderPath('Programs')) 'Hive.lnk'
        $shell = New-Object -ComObject WScript.Shell
        $link = $shell.CreateShortcut($menu)
        $link.TargetPath = $exe
        $link.WorkingDirectory = $dir
        $link.Save()
    } finally {
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }

    Write-Host (T 'Installing the engine in WSL...' 'Instalando el motor en WSL...')
    $ErrorActionPreference = 'Continue'
    $env:WSLENV = 'HIVE_CHANNEL/u'
    & wsl.exe -e sh -c "curl -fsSL '$site/install' | sh"
    if ($LASTEXITCODE -ne 0) { throw (T "Installing the engine in WSL failed (is curl installed there?)." "La instalaci${o}n del motor en WSL ha fallado ($([char]0xBF)est${a} curl instalado all${i}?).") }

    Write-Host ''
    Write-Host (T "Hive is installed: open it from the Start menu ($exe)." "Hive est${a} instalado: $([char]0xE1)brelo desde el men${u} Inicio ($exe).")
}

Install-Hive
