param([switch]$CheckOnly)
$ErrorActionPreference = 'Stop'
$global:StoreConnectProjectRoot = Split-Path -Parent $PSScriptRoot
$global:StoreConnectFlutterRoot = 'C:\Users\rodri\develop\flutter_3.32.6'
$global:StoreConnectApprovedLock = '00222efda04c56ec1f9d36e9e7c1e555a9da8e66987b95249f662c33c242cf77'

function global:Assert-StoreConnectEnvironment {
    $metadata = Get-Content -LiteralPath (Join-Path $global:StoreConnectFlutterRoot 'bin\cache\flutter.version.json') -Raw | ConvertFrom-Json
    if ($metadata.frameworkVersion -ne '3.32.6' -or $metadata.dartSdkVersion -ne '3.8.1') {
        throw 'SDK do Store&Connect divergente: requer Flutter 3.32.6 / Dart 3.8.1.'
    }
    $text = [IO.File]::ReadAllText((Join-Path $global:StoreConnectProjectRoot 'pubspec.lock')).Replace("`r`n", "`n")
    $algorithm = [Security.Cryptography.SHA256]::Create()
    try { $digest = -join ($algorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($text)) | ForEach-Object { $_.ToString('x2') }) }
    finally { $algorithm.Dispose() }
    if ($digest -ne $global:StoreConnectApprovedLock) { throw 'pubspec.lock divergente do checkpoint ef59c654. Interrompido; nao atualizar dependencias.' }
    $current = (Get-Location).ProviderPath
    if ($current -ne $global:StoreConnectProjectRoot -and -not $current.StartsWith($global:StoreConnectProjectRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Este terminal e exclusivo do Store&Connect. Abra outro terminal para outros projetos.'
    }
}

function global:Invoke-StoreConnectSdk {
    param([string]$Tool, [string[]]$ToolArguments)
    Assert-StoreConnectEnvironment
    $arguments = @($ToolArguments)
    $commands = @($arguments | Where-Object { -not $_.StartsWith('-') })
    if ($commands.Count -gt 0 -and $commands[0] -in @('upgrade', 'downgrade', 'channel', 'config', 'clean', 'create')) {
        throw 'Comando de alteracao de SDK/configuracao bloqueado no ambiente fixado do projeto.'
    }
    if ($commands.Count -gt 0 -and $commands[0] -eq 'pub') {
        if ($commands.Count -lt 2 -or $commands[1] -notin @('get', 'deps')) { throw 'Dependencias fixadas: somente pub get com lock obrigatorio ou pub deps.' }
        if ($commands[1] -eq 'get' -and $arguments -notcontains '--enforce-lockfile') { $arguments += '--enforce-lockfile' }
        if ($arguments -contains '--no-enforce-lockfile') { throw 'Nao e permitido desativar a verificacao do lock.' }
    }
    if ($Tool -eq 'flutter' -and $commands.Count -gt 0 -and $commands[0] -in @('analyze', 'build', 'run', 'test', 'drive') -and $arguments -notcontains '--no-pub') {
        if ($arguments -contains '--pub') { throw 'Use pub get --enforce-lockfile separadamente; o comando deve usar --no-pub.' }
        $arguments += '--no-pub'
    }
    if ($Tool -eq 'flutter') { & (Join-Path $global:StoreConnectFlutterRoot 'bin\flutter.bat') @arguments }
    else { & (Join-Path $global:StoreConnectFlutterRoot 'bin\cache\dart-sdk\bin\dart.exe') @arguments }
    $sdkExitCode = $LASTEXITCODE
    Assert-StoreConnectEnvironment
    $global:LASTEXITCODE = $sdkExitCode
    if ($sdkExitCode -ne 0) { Write-Error ('O comando terminou com codigo {0}. Nao ha repeticao automatica.' -f $sdkExitCode) }
}
function global:flutter { Invoke-StoreConnectSdk -Tool 'flutter' -ToolArguments $args }
function global:dart { Invoke-StoreConnectSdk -Tool 'dart' -ToolArguments $args }

# Process-local only: neither Windows PATH nor the other installed SDK is changed.
$env:Path = (Join-Path $global:StoreConnectFlutterRoot 'bin') + ';' + $env:Path
$env:FLUTTER_ROOT = $global:StoreConnectFlutterRoot
Set-Location -LiteralPath $global:StoreConnectProjectRoot
Assert-StoreConnectEnvironment
if ($CheckOnly) {
    [pscustomobject]@{Project=$global:StoreConnectProjectRoot; Flutter='3.32.6'; Dart='3.8.1'; FlutterCommand=(Get-Command flutter).CommandType.ToString(); FlutterExecutable=(Join-Path $global:StoreConnectFlutterRoot 'bin\flutter.bat'); Lock='ef59c654'; Scope='Process only'} | ConvertTo-Json -Compress
} else {
    Write-Host 'Store&Connect: Flutter 3.32.6 / Dart 3.8.1; dependencias fixadas em ef59c654.'
    Write-Host 'Este terminal nao altera o PATH global e nao contorna o Smart App Control.'
}
