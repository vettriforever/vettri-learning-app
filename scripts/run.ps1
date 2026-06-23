# RRB Course App - PowerShell helper scripts
# Use semicolons (;) instead of && for chaining commands in PowerShell

param(
    [Parameter(Position=0)]
    [ValidateSet("get", "analyze", "run", "build", "clean")]
    [string]$Command = "get"
)

$ProjectRoot = Split-Path -Parent $PSScriptRoot
Set-Location $ProjectRoot

switch ($Command) {
    "get"   { flutter pub get }
    "analyze" { flutter pub get; flutter analyze }
    "run"   { flutter run }
    "build" { flutter pub get; flutter build apk }
    "clean" { flutter clean; flutter pub get }
}
