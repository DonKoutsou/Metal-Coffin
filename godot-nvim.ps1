#Godot exec flags = -NoProfile -ExecutionPolicy Bypass -File ".\godot-nvim.ps1" {line} "{file}"

param(
    [int]$Line = 1,
    [string]$File
)

$Nvim = "C:\Program Files\Neovim\bin\nvim.exe"
$Server = "127.0.0.1:6004"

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
