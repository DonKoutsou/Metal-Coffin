#Godot exec flags = -NoProfile -ExecutionPolicy Bypass -File ".\godot-nvim.ps1" {line} "{file}"

param(
    [int]$Line = 1,
    [string]$File
)

$Nvim = "C:\Program Files\Neovim\bin\nvim.exe"
$Server = "127.0.0.1:6004"

# Ensure ripgrep is available in PATH
$Rg = Get-Command rg.exe -ErrorAction SilentlyContinue

if (-not $Rg) {
    # Common installation locations
    $SearchPaths = @(
        "$env:LOCALAPPDATA\nvim-data\mason\bin\rg.exe"
        "$env:LOCALAPPDATA\Programs\Scoop\shims\rg.exe"
        "$env:ChocolateyInstall\bin\rg.exe"
    )

    # Search WinGet packages dynamically (no version hardcoding)
    $WinGetPackages = "$env:LOCALAPPDATA\Microsoft\WinGet\Packages"

    if (Test-Path $WinGetPackages) {
        $SearchPaths += Get-ChildItem $WinGetPackages `
            -Filter rg.exe -Recurse -ErrorAction SilentlyContinue |
            Select-Object -ExpandProperty FullName
    }

    # Find the first working executable
    foreach ($Path in $SearchPaths) {
        if ($Path -and (Test-Path $Path -PathType Leaf)) {
            $Rg = Get-Item $Path
            break
        }
    }

    # Add its directory to PATH
    if ($Rg) {
        $env:PATH = "$($Rg.DirectoryName);$env:PATH"
    }
}

if (-not (Get-Command rg.exe -ErrorAction SilentlyContinue)) {
    Write-Warning "ripgrep (rg.exe) was not found. Some Neovim plugins may not work."
}

# Check whether Neovim is already running
& $Nvim --server $Server --remote-expr "1" 2>$null | Out-Null

if ($LASTEXITCODE -ne 0) {
    # Start Neovim in Windows Terminal
    Start-Process wt.exe -ArgumentList @(
        "-w", "0",
        "new-tab",
        "nvim",
        "--listen", $Server
    )

    # Wait for the Neovim server to become available
    $Connected = $false

    for ($i = 0; $i -lt 50; $i++) {
        Start-Sleep -Milliseconds 200

        & $Nvim --server $Server --remote-expr "1" 2>$null | Out-Null

        if ($LASTEXITCODE -eq 0) {
            $Connected = $true
            break
        }
    }

    if (-not $Connected) {
        Write-Error "Could not start Neovim server."
        exit 1
    }
}

# Open the requested file in the existing instance
$SafeFile = $File.Replace("'", "''")
$Line = [Math]::Max(1, $Line)

$Expression = "execute('edit ' . fnameescape('$SafeFile')) . execute('call cursor($Line, 1)')"

& $Nvim --server $Server --remote-expr $Expression
