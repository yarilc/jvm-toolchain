# Host unit tests for build.ps1 (Windows PowerShell 5.1, PowerShell 7 on
# Windows, and PowerShell 7 on Linux).
#
# Run from the repository root:
#   powershell -NoProfile -ExecutionPolicy Bypass -File tests\build_ps1_tests.ps1
#   pwsh -NoProfile -File tests/build_ps1_tests.ps1
Set-StrictMode -Version 3
$ErrorActionPreference = 'Stop'

$kit = Split-Path -Parent $PSScriptRoot
$buildScript = Join-Path $kit 'build.ps1'
# The Hull wrappers that the registration hint names, as in build.sh and README.md.
$expectedWrappers = 'hull-core, hull-amber, hull-cobalt, hull-jade, hull-opal, hull-quartz or hull-slate'
$javaRecipe = Join-Path (Join-Path $kit 'recipes') 'java21.x86_64.json'
$mavenRecipe = Join-Path (Join-Path $kit 'recipes') 'maven3.9.x86_64.json'
$javaArm64Recipe = Join-Path (Join-Path $kit 'recipes') 'java21.aarch64.json'
$mavenArm64Recipe = Join-Path (Join-Path $kit 'recipes') 'maven3.9.aarch64.json'
$mirrorFile = Join-Path (Join-Path $kit 'mirrors') 'maven-central.json'
$onWindows = ([IO.Path]::DirectorySeparatorChar -eq '\')
$tempRoot = if ($env:JVM_TOOLCHAIN_TEST_TMPDIR) {
    $env:JVM_TOOLCHAIN_TEST_TMPDIR
} elseif ($env:HULL_TEST_TMPDIR) {
    $env:HULL_TEST_TMPDIR
} else {
    [IO.Path]::GetTempPath()
}

if ($PSVersionTable.PSEdition -eq 'Desktop') {
    $psExe = Join-Path $PSHOME 'powershell.exe'
} else {
    $psExe = (Get-Process -Id $PID).Path
}

$script:Passed = 0
$script:Failed = 0

function ConvertTo-PsLiteral([string]$Value) {
    return "'" + $Value.Replace("'", "''") + "'"
}

function Invoke-BuildScript([string]$ScriptPath, [string]$ArgExpr, [hashtable]$EnvOverrides = @{}) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $psExe
    $psi.WorkingDirectory = Split-Path -Parent $ScriptPath
    $psi.UseShellExecute = $false
    $psi.RedirectStandardOutput = $true
    $psi.RedirectStandardError = $true

    $cmd = '& ' + (ConvertTo-PsLiteral $ScriptPath) + ' ' + $ArgExpr + '; exit $LASTEXITCODE'
    $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($cmd))
    if ($onWindows) {
        $psi.Arguments = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -EncodedCommand ' + $encoded
    } else {
        $psi.Arguments = '-NoProfile -NonInteractive -EncodedCommand ' + $encoded
    }

    foreach ($key in $EnvOverrides.Keys) {
        if ($null -eq $EnvOverrides[$key]) {
            if ($psi.EnvironmentVariables.ContainsKey($key)) {
                $psi.EnvironmentVariables.Remove($key)
            }
        } else {
            $psi.EnvironmentVariables[$key] = [string]$EnvOverrides[$key]
        }
    }

    $proc = New-Object System.Diagnostics.Process
    $proc.StartInfo = $psi
    [void]$proc.Start()
    $stdout = $proc.StandardOutput.ReadToEnd()
    $stderr = $proc.StandardError.ReadToEnd()
    $proc.WaitForExit()
    return [pscustomobject]@{
        Code = $proc.ExitCode
        Stdout = $stdout
        Stderr = $stderr
    }
}

function Confirm-Condition([bool]$Condition, [string]$Message) {
    if (-not $Condition) {
        throw ('Assertion failed: ' + $Message)
    }
}

function Confirm-ByteEqual([byte[]]$Left, [byte[]]$Right, [string]$Message) {
    Confirm-Condition ($Left.Length -eq $Right.Length) ($Message + ' (length mismatch)')
    for ($i = 0; $i -lt $Left.Length; $i++) {
        if ($Left[$i] -ne $Right[$i]) {
            throw ('Assertion failed: ' + $Message + ' (first diff at byte ' + $i + ')')
        }
    }
}

function Invoke-TestCase([string]$Title, [scriptblock]$Body) {
    $work = Join-Path $tempRoot ('jvm-tc-ps1-' + [Guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($work)
    try {
        & $Body $work
        $script:Passed++
        Write-Output ('PASS: ' + $Title)
    } catch {
        $script:Failed++
        [Console]::Error.WriteLine('FAIL: ' + $Title + ' -- ' + $_.Exception.Message)
    } finally {
        Remove-Item -LiteralPath $work -Recurse -Force -ErrorAction SilentlyContinue
    }
}

$expectedJava = [IO.File]::ReadAllBytes($javaRecipe)
$expectedMaven = [IO.File]::ReadAllBytes($mavenRecipe)
$expectedJavaArm64 = [IO.File]::ReadAllBytes($javaArm64Recipe)
$expectedMavenArm64 = [IO.File]::ReadAllBytes($mavenArm64Recipe)
$expectedMirror = [IO.File]::ReadAllBytes($mirrorFile)

Invoke-TestCase 'Default install writes all three exact files and ordered commands' {
    param($work)
    $localAppData = Join-Path $work 'LocalAppData'
    $r = Invoke-BuildScript $buildScript '-Arch x86_64' @{ LOCALAPPDATA = $localAppData }
    Confirm-Condition ($r.Code -eq 0) ('exit ' + $r.Code + ': ' + $r.Stderr)
    Confirm-Condition ($r.Stdout.Contains('any sandbox wrapper (' + $expectedWrappers + ')')) 'registration hint does not name all seven Hull wrappers'
    $outDir = Join-Path $localAppData 'jvm-toolchain'
    $javaOut = Join-Path $outDir 'java21-21.0.13.1.json'
    $mavenOut = Join-Path $outDir 'maven3.9-3.9.16.json'
    $mirrorOut = Join-Path $outDir 'maven-central-mirror-1.json'
    Confirm-ByteEqual ([IO.File]::ReadAllBytes($javaOut)) $expectedJava 'java21 bytes differ'
    Confirm-ByteEqual ([IO.File]::ReadAllBytes($mavenOut)) $expectedMaven 'maven3.9 bytes differ'
    Confirm-ByteEqual ([IO.File]::ReadAllBytes($mirrorOut)) $expectedMirror 'mirror bytes differ'
    $files = @(Get-ChildItem -LiteralPath $outDir -Force | ForEach-Object { $_.Name } | Sort-Object)
    Confirm-Condition ($files.Count -eq 3) ('unexpected file count: ' + ($files -join ', '))
    $javaIdx = $r.Stdout.IndexOf('java21-21.0.13.1.json')
    $mavenIdx = $r.Stdout.IndexOf('maven3.9-3.9.16.json')
    $javaAddIdx = $r.Stdout.IndexOf("--hull-toolchain add '" + $javaOut.Replace("'", "''") + "'")
    $mavenAddIdx = $r.Stdout.IndexOf("--hull-toolchain add '" + $mavenOut.Replace("'", "''") + "'")
    $mirrorAddIdx = $r.Stdout.IndexOf("--hull-mirror add '" + $mirrorOut.Replace("'", "''") + "'")
    Confirm-Condition ($javaIdx -ge 0 -and $mavenIdx -gt $javaIdx) 'recipe list order wrong'
    Confirm-Condition ($javaAddIdx -ge 0 -and $mavenAddIdx -gt $javaAddIdx) 'java21 must be registered before maven3.9'
    Confirm-Condition ($mirrorAddIdx -gt $mavenAddIdx) 'mirror add must follow toolchain adds'
    Confirm-Condition ($r.Stdout.Contains("hull-core --hull-mirror verify 'maven-central'")) 'missing mirror verify'
}

Invoke-TestCase 'Custom -RecipeDir with spaces and apostrophe quotes properly' {
    param($work)
    $outDir = Join-Path $work "operator's jvm dir"
    $r = Invoke-BuildScript $buildScript ('-Arch amd64 -RecipeDir ' + (ConvertTo-PsLiteral $outDir))
    Confirm-Condition ($r.Code -eq 0) ('exit ' + $r.Code + ': ' + $r.Stderr)
    Confirm-Condition (Test-Path -LiteralPath (Join-Path $outDir 'java21-21.0.13.1.json') -PathType Leaf) 'java21 missing'
    Confirm-Condition (Test-Path -LiteralPath (Join-Path $outDir 'maven3.9-3.9.16.json') -PathType Leaf) 'maven3.9 missing'
    Confirm-Condition (Test-Path -LiteralPath (Join-Path $outDir 'maven-central-mirror-1.json') -PathType Leaf) 'mirror missing'
    Confirm-Condition ($r.Stdout.Contains("operator''s jvm dir")) ('apostrophe not doubled: ' + $r.Stdout)
}

Invoke-TestCase 'Atomic reinstall replaces all three stale files cleanly' {
    param($work)
    $outDir = Join-Path $work 'out'
    [void][IO.Directory]::CreateDirectory($outDir)
    foreach ($name in @('java21-21.0.13.1.json', 'maven3.9-3.9.16.json', 'maven-central-mirror-1.json')) {
        [IO.File]::WriteAllText((Join-Path $outDir $name), '{"stale": true}')
    }
    $r = Invoke-BuildScript $buildScript ('-Arch x64 -RecipeDir ' + (ConvertTo-PsLiteral $outDir))
    Confirm-Condition ($r.Code -eq 0) ('exit ' + $r.Code + ': ' + $r.Stderr)
    Confirm-ByteEqual ([IO.File]::ReadAllBytes((Join-Path $outDir 'java21-21.0.13.1.json'))) $expectedJava 'java21 stale'
    Confirm-ByteEqual ([IO.File]::ReadAllBytes((Join-Path $outDir 'maven3.9-3.9.16.json'))) $expectedMaven 'maven3.9 stale'
    Confirm-ByteEqual ([IO.File]::ReadAllBytes((Join-Path $outDir 'maven-central-mirror-1.json'))) $expectedMirror 'mirror stale'
    $files = @(Get-ChildItem -LiteralPath $outDir -Force | ForEach-Object { $_.Name })
    Confirm-Condition ($files.Count -eq 3) ('leftover files: ' + ($files -join ', '))
}

Invoke-TestCase 'aarch64 and arm64 select exact aarch64 recipes' {
    param($work)
    foreach ($archArg in @('aarch64', 'arm64')) {
        $outDir = Join-Path $work ('out-' + $archArg)
        $r = Invoke-BuildScript $buildScript ('-Arch ' + $archArg + ' -RecipeDir ' + (ConvertTo-PsLiteral $outDir))
        Confirm-Condition ($r.Code -eq 0) ('exit ' + $r.Code + ': ' + $r.Stderr)
        Confirm-ByteEqual ([IO.File]::ReadAllBytes((Join-Path $outDir 'java21-21.0.13.1.json'))) $expectedJavaArm64 ('java21 arm64 bytes differ for ' + $archArg)
        Confirm-ByteEqual ([IO.File]::ReadAllBytes((Join-Path $outDir 'maven3.9-3.9.16.json'))) $expectedMavenArm64 ('maven arm64 bytes differ for ' + $archArg)
        Confirm-ByteEqual ([IO.File]::ReadAllBytes((Join-Path $outDir 'maven-central-mirror-1.json'))) $expectedMirror 'mirror bytes differ'
    }
}

Invoke-TestCase 'Windows recipes are published read-only, also over a read-only recipe' {
    param($work)
    $outDir = Join-Path $work 'out'
    [void][IO.Directory]::CreateDirectory($outDir)
    $recipes = @('java21-21.0.13.1.json', 'maven3.9-3.9.16.json')
    foreach ($name in $recipes) {
        $path = Join-Path $outDir $name
        [IO.File]::WriteAllText($path, '{"stale": true}')
        if ($onWindows) { (Get-Item -LiteralPath $path -Force).IsReadOnly = $true }
    }
    foreach ($pass in 1..2) {
        $r = Invoke-BuildScript $buildScript ('-Arch x64 -RecipeDir ' + (ConvertTo-PsLiteral $outDir))
        Confirm-Condition ($r.Code -eq 0) ('build ' + $pass + ': exit ' + $r.Code + ': ' + $r.Stderr)
        foreach ($name in $recipes) {
            $path = Join-Path $outDir $name
            Confirm-Condition (-not ([IO.File]::ReadAllText($path)).Contains('stale')) ('stale recipe kept: ' + $name)
            if ($onWindows) {
                Confirm-Condition ((Get-Item -LiteralPath $path -Force).IsReadOnly) ('recipe is not read-only: ' + $name)
            }
        }
    }
    $leftovers = @(Get-ChildItem -LiteralPath $outDir -Force | Where-Object { $_.Name.EndsWith('.tmp') })
    Confirm-Condition ($leftovers.Count -eq 0) 'a staged file was left behind'
}

Invoke-TestCase 'Unsupported architectures fail before writing' {
    param($work)
    foreach ($badArch in @('riscv64', 'ppc64le')) {
        $outDir = Join-Path $work ('arch-' + $badArch)
        $r = Invoke-BuildScript $buildScript ('-Arch ' + $badArch + ' -RecipeDir ' + (ConvertTo-PsLiteral $outDir))
        Confirm-Condition ($r.Code -ne 0) ('expected failure for ' + $badArch)
        Confirm-Condition ($r.Stderr.Contains('aarch64')) ('aarch64 not listed: ' + $r.Stderr)
        Confirm-Condition ($r.Stderr.Contains('x86_64')) ('x86_64 not listed: ' + $r.Stderr)
        Confirm-Condition (-not (Test-Path -LiteralPath $outDir)) ('created directory on failure for ' + $badArch)
    }
}

Invoke-TestCase 'Inside-kit -RecipeDir is refused before writing' {
    param($work)
    $null = $work  # the case needs no work directory
    foreach ($bad in @($kit, (Join-Path $kit 'nested-out'))) {
        $r = Invoke-BuildScript $buildScript ('-Arch x86_64 -RecipeDir ' + (ConvertTo-PsLiteral $bad))
        Confirm-Condition ($r.Code -ne 0) ('expected refusal for ' + $bad)
        Confirm-Condition ($r.Stderr.Contains('inside the kit')) ('missing reason: ' + $r.Stderr)
    }
}

if ($onWindows) {
    Invoke-TestCase 'UNC -RecipeDir is refused on Windows' {
        param($work)
        $null = $work  # the case needs no work directory
        $r = Invoke-BuildScript $buildScript "-Arch x86_64 -RecipeDir '\\server\share\jvm-recipes'"
        Confirm-Condition ($r.Code -ne 0) 'expected refusal for UNC path'
        Confirm-Condition ($r.Stderr.Contains('drive letter')) ('missing drive-letter diagnostic: ' + $r.Stderr)
    }
}

Invoke-TestCase 'Kit cloned directly under home parent uses tests directory for registration' {
    param($work)
    $fakeHome = Join-Path $work 'home'
    $kitCopy = Join-Path $fakeHome 'jvm-toolchain'
    $recipesCopy = Join-Path $kitCopy 'recipes'
    $mirrorsCopy = Join-Path $kitCopy 'mirrors'
    $testsCopy = Join-Path $kitCopy 'tests'
    [void][IO.Directory]::CreateDirectory($recipesCopy)
    [void][IO.Directory]::CreateDirectory($mirrorsCopy)
    [void][IO.Directory]::CreateDirectory($testsCopy)
    Copy-Item -LiteralPath $buildScript -Destination (Join-Path $kitCopy 'build.ps1')
    Copy-Item -LiteralPath $javaRecipe -Destination (Join-Path $recipesCopy 'java21.x86_64.json')
    Copy-Item -LiteralPath $mavenRecipe -Destination (Join-Path $recipesCopy 'maven3.9.x86_64.json')
    Copy-Item -LiteralPath $mirrorFile -Destination (Join-Path $mirrorsCopy 'maven-central.json')
    $localAppData = Join-Path (Join-Path $fakeHome 'AppData') 'Local'
    $r = Invoke-BuildScript (Join-Path $kitCopy 'build.ps1') '-Arch x86_64' @{ LOCALAPPDATA = $localAppData }
    Confirm-Condition ($r.Code -eq 0) ('exit ' + $r.Code + ': ' + $r.Stderr)
    $expectedLoc = "Set-Location -LiteralPath '" + $testsCopy.Replace("'", "''") + "'"
    Confirm-Condition ($r.Stdout.Contains($expectedLoc)) ('expected tests register dir: ' + $r.Stdout)
}

Invoke-TestCase 'Kit placed directly under home without tests directory is refused before writing' {
    param($work)
    $fakeHome = Join-Path $work 'home'
    $kitCopy = Join-Path $fakeHome 'jvm-toolchain-v1.1.0'
    $recipesCopy = Join-Path $kitCopy 'recipes'
    $mirrorsCopy = Join-Path $kitCopy 'mirrors'
    [void][IO.Directory]::CreateDirectory($recipesCopy)
    [void][IO.Directory]::CreateDirectory($mirrorsCopy)
    Copy-Item -LiteralPath $buildScript -Destination (Join-Path $kitCopy 'build.ps1')
    Copy-Item -LiteralPath $javaRecipe -Destination (Join-Path $recipesCopy 'java21.x86_64.json')
    Copy-Item -LiteralPath $mavenRecipe -Destination (Join-Path $recipesCopy 'maven3.9.x86_64.json')
    Copy-Item -LiteralPath $mirrorFile -Destination (Join-Path $mirrorsCopy 'maven-central.json')
    $localAppData = Join-Path (Join-Path $fakeHome 'AppData') 'Local'
    $r = Invoke-BuildScript (Join-Path $kitCopy 'build.ps1') '-Arch x86_64' @{ LOCALAPPDATA = $localAppData }
    Confirm-Condition ($r.Code -ne 0) 'expected refusal without a tests directory'
    $expected = 'the kit has no tests directory (' + (Join-Path $kitCopy 'tests') + '); move the kit into a subdirectory such as C:\Kits\ and run the build again'
    Confirm-Condition ($r.Stderr.Contains($expected)) ('missing relocation guidance: ' + $r.Stderr)
    Confirm-Condition (-not (Test-Path -LiteralPath (Join-Path $localAppData 'jvm-toolchain'))) 'recipe directory written'
}

Invoke-TestCase 'Custom -MirrorName, -MirrorDefault, and -NoRegisterHint write LF UTF-8 without BOM' {
    param($work)
    $outDir = Join-Path $work 'custom-mirror'
    $argsExpr = '-Arch x86_64 -RecipeDir ' + (ConvertTo-PsLiteral $outDir) +
        " -MirrorName 'corporate-maven' -MirrorDefault -NoRegisterHint"
    $r = Invoke-BuildScript $buildScript $argsExpr
    Confirm-Condition ($r.Code -eq 0) ('exit ' + $r.Code + ': ' + $r.Stderr)
    $mirrorOut = Join-Path $outDir 'corporate-maven-mirror-1.json'
    Confirm-Condition (Test-Path -LiteralPath $mirrorOut -PathType Leaf) 'custom mirror file missing'
    $raw = [IO.File]::ReadAllBytes($mirrorOut)
    Confirm-Condition (-not ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)) 'UTF-8 BOM present'
    Confirm-Condition (-not ($raw -contains 13)) 'CRLF found in mirror JSON'
    $parsed = [Text.Encoding]::UTF8.GetString($raw) | ConvertFrom-Json
    Confirm-Condition (($parsed.name -eq 'corporate-maven') -and ($parsed.default -eq $true)) 'custom fields mismatch'
    Confirm-Condition ($parsed.upstreams[0].base_url -eq 'https://repo1.maven.org/maven2/') 'base_url mismatch'
    Confirm-Condition (-not $r.Stdout.Contains('--hull-toolchain add')) 'toolchain hint not suppressed'
    Confirm-Condition (-not $r.Stdout.Contains('--hull-mirror add')) 'mirror hint not suppressed'
}

Invoke-TestCase 'Invalid -MirrorName is rejected before writing' {
    param($work)
    foreach ($bad in @('BadName', '', '../escape', 'maven central')) {
        $outDir = Join-Path $work ('bad-' + [Guid]::NewGuid().ToString('N'))
        $r = Invoke-BuildScript $buildScript ('-Arch x86_64 -RecipeDir ' + (ConvertTo-PsLiteral $outDir) +
            ' -MirrorName ' + (ConvertTo-PsLiteral $bad))
        Confirm-Condition ($r.Code -ne 0) ('expected rejection for ' + $bad)
        Confirm-Condition (-not (Test-Path -LiteralPath $outDir)) ('wrote dir on failure for ' + $bad)
    }
}

Write-Output ('Summary: ' + $script:Passed + ' passed, ' + $script:Failed + ' failed')
if ($script:Failed -gt 0) { exit 1 }
