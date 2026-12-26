if ((get-module posh-git -ListAvailable).Count -lt 1) {
    Install-Module posh-git -Scope CurrentUser -Force
    Add-PoshGitToProfile -AllHosts
}

if ((Test-Path $Env:USERPROFILE\Documents\repos) -eq $false) {
    New-Item $Env:USERPROFILE\Documents\repos -ItemType Directory
}

New-PSDrive -Name repos -PSProvider Filesystem -Root $Env:USERPROFILE\Documents\repos

push-location repos:

if ((Test-Path LaptopBuddy) -eq $false) {
    git clone https://github.com/zackJKnight/LaptopBuddy.git
}

function Update-Pwsh {
    # Thanks, Thomas Maurer!

    if ($IsWindows) { iex "& { $(irm https://aka.ms/install-powershell.ps1) } -UseMSI -preview" }

    if ($IsLinux) { wget -O - https://aka.ms/install-powershell.sh | sudo bash }

    if ($IsMacOS) { brew cask install powershell }
}

function Get-Remotes {
    $remotes = New-Object 'System.Collections.Generic.List[string]'
    Push-Location repos:\
    Get-ChildItem | Select-Object -ExpandProperty name | ForEach-Object {
        $remotes.Add((& git "--git-dir=./$_/.git" config --get remote.origin.url))   
    }
    Pop-Location
    return $remotes
}

Write-Output "`r`n*********************** Get-Remotes *** to see the origin of your git repos. ***********************`r`n"

function Publish-Buddy {
    throw 'GitHub publishing is disabled. Keep personal profiles and repository lists in private iCloud Drive storage, not this Git repository.'
}

Write-Output 'LaptopBuddy: publishing personal configuration to GitHub is disabled.'

New-Item Env:\TERM_PROFILE -Value "$Env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\RoamingState\profiles.json"
Write-Output "Windows Term Settings Env Variable: `$Env:TERM_PROFILE"