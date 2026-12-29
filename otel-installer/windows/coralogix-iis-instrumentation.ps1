#Requires -Version 5.1
#Requires -RunAsAdministrator

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$InstrumentationHome,

    [Parameter(Mandatory)]
    [string]$StateDirectory,

    [string]$PoolAllowlistPath,

    [switch]$Recycle,
    [switch]$Uninstall
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if ($PSVersionTable.PSEdition -ne 'Desktop' -or $env:PROCESSOR_ARCHITECTURE -ne 'AMD64') {
    throw 'Run this script with x64 Windows PowerShell 5.1.'
}
if ($Recycle -and $Uninstall) {
    throw 'Use -Recycle only when configuring pools.'
}

$StateDirectory = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($StateDirectory)
$InstrumentationHome = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($InstrumentationHome)
if ($StateDirectory -notmatch '^[A-Za-z]:\\' -or $InstrumentationHome -notmatch '^[A-Za-z]:\\' -or
    $InstrumentationHome -match '[;%]') {
    throw 'Use local filesystem paths for IIS instrumentation and state.'
}
if (-not (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\InetStp')) {
    if ($Uninstall -and (Test-Path -LiteralPath $StateDirectory) -and
        @(Get-ChildItem -LiteralPath $StateDirectory -Filter 'pool-*.json' -File).Count -gt 0) {
        throw 'IIS is unavailable. Its pool settings cannot be checked for cleanup.'
    }
    return
}
if ((Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\InetStp').MajorVersion -ne 10) {
    throw 'IIS instrumentation requires IIS 10.'
}

# ServerManager follows IIS configuration redirection. Reject it before opening a writer.
function Assert-LocalIISConfiguration {
    $redirectionFile = Join-Path $env:windir 'System32\inetsrv\config\redirection.config'
    $redirection = [System.Xml.XmlDocument]::new()
    $redirection.XmlResolver = $null
    $redirection.Load($redirectionFile)
    $configurationRedirection = $redirection.SelectSingleNode('/configuration/configurationRedirection')
    if ($null -eq $configurationRedirection) {
        throw 'Cannot determine whether IIS Shared Configuration is enabled.'
    }
    $redirectionEnabled = $configurationRedirection.GetAttribute('enabled')
    if ($redirectionEnabled -notin '', 'false') {
        throw 'IIS Shared Configuration is enabled or cannot be verified. No IIS settings were changed.'
    }
}

Assert-LocalIISConfiguration

Add-Type -Path (Join-Path $env:windir 'System32\inetsrv\Microsoft.Web.Administration.dll')

$allowedPools = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
if ($PoolAllowlistPath -and -not $Uninstall) {
    $allowlist = Get-Content -LiteralPath $PoolAllowlistPath -Raw -Encoding UTF8
    if ($allowlist.TrimStart() -notmatch '^\[') {
        throw 'The IIS pool allowlist must be a JSON array of pool names.'
    }
    # Windows PowerShell returns the JSON array as a single pipeline object.
    [object[]]$poolNames = ConvertFrom-Json -InputObject $allowlist
    if ($null -eq $poolNames -or $poolNames.Count -eq 0) {
        throw 'The IIS pool allowlist must contain at least one pool name.'
    }
    foreach ($poolName in $poolNames) {
        if ($poolName -isnot [string] -or [string]::IsNullOrWhiteSpace($poolName)) {
            throw 'The IIS pool allowlist must contain only non-empty strings.'
        }
        [void]$allowedPools.Add($poolName)
    }
}

$apmPattern = 'dynatrace|oneagent|appdynamics|appd_agent|datadog|new.?relic|elastic.?apm|contrast.?security|application.?insights|status.?monitor|splunk.?otel|instana|signalfx|opentelemetry'
$startupPattern = '^(?:COR_|CORECLR_|OTEL_|DD_|DT_|NEW_RELIC_|NEWRELIC_|APPDYNAMICS_|ELASTIC_APM_|SPLUNK_|APPLICATIONINSIGHTS_|APPINSIGHTS_|COMPlus_|DOTNET_(?:.*PROFIL|.*DIAGNOSTIC|.*STARTUP|ADDITIONAL_DEPS$|SHARED_STORE$|HOST_PATH$|ROOT|ROLL_FORWARD))'
$runtimeRoot = Join-Path $env:ProgramFiles 'dotnet\shared'
$settings = [ordered]@{
    CORECLR_ENABLE_PROFILING = '1'
    CORECLR_PROFILER = '{918728DD-259F-4A6A-AC2B-B85E1B658318}'
    CORECLR_PROFILER_PATH_64 = Join-Path $InstrumentationHome 'win-x64\OpenTelemetry.AutoInstrumentation.Native.dll'
    DOTNET_STARTUP_HOOKS = Join-Path $InstrumentationHome 'net\OpenTelemetry.AutoInstrumentation.StartupHook.dll'
    OTEL_DOTNET_AUTO_HOME = $InstrumentationHome
    OTEL_SERVICE_NAME = ''
    OTEL_TRACES_EXPORTER = 'otlp'
    OTEL_METRICS_EXPORTER = 'none'
    OTEL_LOGS_EXPORTER = 'none'
    OTEL_DOTNET_AUTO_METRICS_INSTRUMENTATION_ENABLED = 'false'
    OTEL_DOTNET_AUTO_LOGS_INSTRUMENTATION_ENABLED = 'false'
    OTEL_EXPORTER_OTLP_ENDPOINT = 'http://127.0.0.1:4318'
    OTEL_EXPORTER_OTLP_PROTOCOL = 'http/protobuf'
}

function Assert-PinnedRelease {
    $files = @{
        'VERSION' = 'b2237f190a912f7f0eef14ad51c0c734c7e0688409643d7cf2bb425b33ab9032'
        'win-x64\OpenTelemetry.AutoInstrumentation.Native.dll' = '4494d7d88bdcd12d0ff0aac22321130a8d9538503a192b556b48ac5eab1638d7'
        'net\OpenTelemetry.AutoInstrumentation.StartupHook.dll' = 'd7ee335e29638e3082753b92125d7e950b7ef4fc0ee2117c128a0be12156973f'
        'net\OpenTelemetry.AutoInstrumentation.Loader.dll' = 'a1ffa498c1e5127c2bd31f2c439b38d6cdfbd2b053fe66637d7d3edfbf406c4f'
        'net\OpenTelemetry.AutoInstrumentation.dll' = 'cc31e1c22242d9955cd60776e665000eb812c8431fa136de789af7dc245e2d57'
        'net\net10.0\Microsoft.Extensions.Logging.Configuration.dll' = '52cbb4793651e6db0f5e9b1300661a8e0a8f76c15c9123e42c39aff35d571e24'
    }
    foreach ($file in $files.GetEnumerator()) {
        $path = Join-Path $InstrumentationHome $file.Key
        if (-not (Test-Path -LiteralPath $path -PathType Leaf) -or
            (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ine $file.Value) {
            throw "File '$path' is missing or differs from the v1.20.0 Windows release."
        }
    }
}

function Assert-CleanNames {
    param($Names, [string]$Scope)
    foreach ($name in $Names) {
        if ($name -match $startupPattern -or $name -match $apmPattern) {
            throw "Existing startup or instrumentation variable '$name' in $Scope."
        }
    }
}

function Get-VariableNames {
    param($Collection)
    foreach ($entry in $Collection) {
        [string]$entry.GetAttributeValue('name')
    }
}

function Assert-CleanHost {
    param($Manager)
    Assert-CleanNames ([Environment]::GetEnvironmentVariables('Machine').Keys) 'machine environment'
    Assert-CleanNames (Get-VariableNames ($Manager.ApplicationPoolDefaults.GetCollection('environmentVariables'))) 'IIS pool defaults'
    foreach ($service in 'WAS', 'W3SVC') {
        $registry = Get-Item -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$service"
        $names = foreach ($setting in $registry.GetValue('Environment')) { ($setting -split '=', 2)[0] }
        Assert-CleanNames $names "service '$service'"
    }
    foreach ($service in Get-Service) {
        if ($service.Name -notin 'opampsupervisor', 'otelcol-contrib' -and
            "$($service.Name) $($service.DisplayName)" -match $apmPattern) {
            throw "Found an installed APM service '$($service.Name)'."
        }
    }
    $globalModules = $Manager.GetApplicationHostConfiguration().GetSection('system.webServer/globalModules')
    foreach ($module in $globalModules.GetCollection()) {
        if ("$($module.GetAttributeValue('name')) $($module.GetAttributeValue('image'))" -match $apmPattern) {
            throw 'Found an APM module registered in IIS.'
        }
    }
}

function Get-JsonProperty {
    param($Object, [string]$Name)
    if ($null -ne $Object) {
        $property = $Object.PSObject.Properties[$Name]
        if ($null -ne $property) {
            $property.Value
        }
    }
}

function Assert-CleanApplication {
    param($Manager, $Target, $OwnedSettings = @())
    $pool = $Target.Pool
    $agentDirectory = $InstrumentationHome.TrimEnd('\') + '\'
    if ($pool.Enable32BitAppOnWin64 -or $pool.ManagedRuntimeVersion -ne '' -or
        $pool.ManagedPipelineMode -ne 'Integrated' -or $pool.ProcessModel.MaxProcesses -ne 1) {
        throw 'Requires an x64 Integrated pool with No Managed Code and one worker process.'
    }
    if ($pool.ProcessModel.LoadUserProfile) {
        $identity = switch ($pool.ProcessModel.IdentityType) {
            'ApplicationPoolIdentity' { "IIS APPPOOL\$($pool.Name)" }
            'LocalSystem' { 'NT AUTHORITY\SYSTEM' }
            'LocalService' { 'NT AUTHORITY\LOCAL SERVICE' }
            'NetworkService' { 'NT AUTHORITY\NETWORK SERVICE' }
            'SpecificUser' { $pool.ProcessModel.UserName }
        }
        $sid = [Security.Principal.NTAccount]::new($identity).Translate([Security.Principal.SecurityIdentifier]).Value
        $profile = "Registry::HKEY_USERS\$sid"
        if ($pool.ProcessModel.IdentityType -eq 'SpecificUser' -and -not (Test-Path -LiteralPath $profile)) {
            throw 'The custom worker identity profile is unloaded and its startup environment cannot be inspected.'
        }
        foreach ($key in "$profile\Environment", "$profile\Volatile Environment") {
            if (Test-Path -LiteralPath $key) {
                Assert-CleanNames ((Get-Item -LiteralPath $key).GetValueNames()) 'worker identity environment'
            }
        }
    }

    $configuration = $Manager.GetWebConfiguration($Target.SiteName, $Target.ApplicationPath)
    $ancm = $configuration.GetSection('system.webServer/aspNetCore')
    $dotnetPath = Join-Path $env:ProgramFiles 'dotnet\dotnet.exe'
    if ($ancm.GetAttributeValue('hostingModel') -ne 'InProcess' -or
        [Environment]::ExpandEnvironmentVariables([string]$ancm.GetAttributeValue('processPath')) -notin
            @('dotnet', 'dotnet.exe', $dotnetPath)) {
        throw 'Requires effective in-process ANCM configuration that launches the shared dotnet host.'
    }
    Assert-CleanNames (Get-VariableNames ($ancm.GetCollection('environmentVariables'))) 'effective ANCM configuration'
    $poolVariables = $pool.GetCollection('environmentVariables')
    $foreignVariables = foreach ($variable in $poolVariables) {
        $name = [string]$variable.GetAttributeValue('name')
        if ($name -notin $OwnedSettings) {
            $name
        }
    }
    Assert-CleanNames $foreignVariables "pool '$($pool.Name)'"
    $handlers = $configuration.GetSection('system.webServer/handlers').GetCollection()
    if (-not @($handlers | Where-Object { ($_.GetAttributeValue('modules') -split '\s*,\s*') -contains 'AspNetCoreModuleV2' }).Count) {
        throw 'The effective handler configuration does not use AspNetCoreModuleV2.'
    }

    if ($ancm.GetAttributeValue('arguments') -notmatch '^\s*(?:"([^"]+\.dll)"|([^\s"]+\.dll))(?:\s|$)') {
        throw 'The first effective ANCM argument must identify the application DLL.'
    }
    $assembly = if ($Matches[1]) { $Matches[1] } else { $Matches[2] }
    $physicalPath = [Environment]::ExpandEnvironmentVariables($Target.PhysicalPath)
    if ($physicalPath -notmatch '^[A-Za-z]:\\') {
        throw 'Requires a local application directory.'
    }
    $applicationRoot = [IO.Path]::GetFullPath($physicalPath).TrimEnd('\') + '\'
    if (-not [IO.Path]::IsPathRooted($assembly)) {
        $assembly = Join-Path $applicationRoot $assembly
    }
    $assembly = [IO.Path]::GetFullPath($assembly)
    if (-not $assembly.StartsWith($applicationRoot, [StringComparison]::OrdinalIgnoreCase) -or
        -not (Test-Path -LiteralPath $assembly -PathType Leaf)) {
        throw 'The application DLL is missing or outside the IIS application directory.'
    }
    $runtimeConfig = Get-Content -LiteralPath ([IO.Path]::ChangeExtension($assembly, 'runtimeconfig.json')) -Raw -Encoding UTF8 | ConvertFrom-Json
    $options = Get-JsonProperty $runtimeConfig 'runtimeOptions'
    $frameworks = @(
        Get-JsonProperty $options 'framework'
        Get-JsonProperty $options 'frameworks'
    )
    if ((Get-JsonProperty $options 'tfm') -ne 'net10.0' -or $frameworks.Count -eq 0 -or
        (Get-JsonProperty $options 'includedFrameworks') -or
        (Get-JsonProperty $options 'rollForward') -in 'Major', 'LatestMajor' -or
        (Get-JsonProperty $options 'rollForwardOnNoCandidateFx') -eq 2) {
        throw 'The runtime config must declare a framework-dependent .NET 10 application.'
    }
    foreach ($framework in $frameworks) {
        if ($framework.name -notin 'Microsoft.NETCore.App', 'Microsoft.AspNetCore.App', 'Microsoft.WindowsDesktop.App' -or
            $framework.version -notmatch '^10\.0\.\d+$' -or
            -not @(Get-ChildItem -LiteralPath (Join-Path $runtimeRoot $framework.name) -Directory |
                Where-Object { $_.Name -match '^10\.0\.\d+$' -and [version]$_.Name -ge [version]$framework.version }).Count) {
            throw 'The application must resolve to an installed x64 .NET 10 shared framework.'
        }
    }
    $dependencies = Get-Content -LiteralPath ([IO.Path]::ChangeExtension($assembly, 'deps.json')) -Raw -Encoding UTF8 | ConvertFrom-Json
    $libraries = Get-JsonProperty $dependencies 'libraries'
    foreach ($library in $libraries.PSObject.Properties.Name) {
        if ($library -match '^OpenTelemetry\.(?:Api|Instrumentation\.)' -and $library -notmatch '^OpenTelemetry\.Api\.ProviderBuilderExtensions/') {
            continue
        }
        if ($library -match $apmPattern) {
            throw "The application declares an existing instrumentation dependency '$library'."
        }
    }

    foreach ($worker in $pool.WorkerProcesses) {
        if ($worker.State -ne 'Running') {
            if ($OwnedSettings.Count -gt 0) {
                continue
            }
            throw 'Wait for the IIS worker to finish changing state.'
        }
        $process = Get-Process -Id $worker.ProcessId -ErrorAction SilentlyContinue
        if ($null -eq $process) {
            continue
        }
        try {
            if ($process.HasExited) {
                continue
            }
            if ($process.Path -ine (Join-Path $env:windir 'System32\inetsrv\w3wp.exe')) {
                throw 'The worker does not use the x64 IIS executable.'
            }
            foreach ($module in $process.Modules) {
                if ('CORECLR_PROFILER_PATH_64' -in $OwnedSettings -and 'OTEL_DOTNET_AUTO_HOME' -in $OwnedSettings -and
                    $module.ModuleName -like 'OpenTelemetry.*' -and
                    $module.FileName.StartsWith($agentDirectory, [StringComparison]::OrdinalIgnoreCase)) {
                    continue
                }
                if ($module.ModuleName -match "$apmPattern|profiler" -or $module.ModuleName -eq 'clr.dll') {
                    throw "The worker has loaded '$($module.ModuleName)'."
                }
                $expectedRuntime = '^' + [regex]::Escape((Join-Path $runtimeRoot 'Microsoft.NETCore.App')) + '\\10\.0\.\d+\\coreclr\.dll$'
                if ($module.ModuleName -eq 'coreclr.dll' -and $module.FileName -notmatch $expectedRuntime) {
                    throw 'The worker has loaded a CoreCLR outside the x64 .NET 10 shared runtime.'
                }
            }
        }
        catch {
            if (-not $process.HasExited) {
                throw
            }
        }
        finally {
            $process.Dispose()
        }
    }
}

function Get-PoolTargets {
    param($Manager, $Pool)
    foreach ($site in $Manager.Sites) {
        foreach ($application in $site.Applications) {
            if ($application.ApplicationPoolName -eq $Pool.Name) {
                [pscustomobject]@{
                    Pool = $Pool
                    SiteName = $site.Name
                    SiteId = $site.Id
                    ApplicationPath = $application.Path
                    PhysicalPath = $application.VirtualDirectories['/'].PhysicalPath
                }
            }
        }
    }
}

function Get-StatePath {
    param([string]$PoolName)
    $hash = [Security.Cryptography.SHA256]::Create()
    try {
        $bytes = $hash.ComputeHash([Text.Encoding]::UTF8.GetBytes($PoolName.ToUpperInvariant()))
        $name = [BitConverter]::ToString($bytes).Replace('-', '')
        Join-Path $StateDirectory "pool-$name.json"
    }
    finally {
        $hash.Dispose()
    }
}

function Save-PoolState {
    param([string]$Path, $State)
    $temporary = "$Path.$([guid]::NewGuid().ToString('N')).tmp"
    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes(($State | ConvertTo-Json -Depth 4))
        $stream = [IO.File]::Open($temporary, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try {
            $stream.Write($bytes, 0, $bytes.Length)
            $stream.Flush($true)
        }
        finally {
            $stream.Dispose()
        }
        if (Test-Path -LiteralPath $Path) {
            [IO.File]::Replace($temporary, $Path, [NullString]::Value)
        }
        else {
            [IO.File]::Move($temporary, $Path)
        }
    }
    finally {
        [IO.File]::Delete($temporary)
    }
}

function Read-PoolState {
    param([string]$Path)
    $state = Get-Content -LiteralPath $Path -Raw -Encoding UTF8 | ConvertFrom-Json
    if ($state.SchemaVersion -ne 1 -or $state.ComputerName -ne [Environment]::MachineName -or
        (Get-StatePath $state.AppPool) -ine $Path -or $state.Phase -notin 'Pending', 'Applied', 'Cleanup') {
        throw "Invalid IIS ownership manifest '$Path'."
    }
    $recorded = @($state.Variables.PSObject.Properties)
    if ($recorded.Count -ne $settings.Count) {
        throw "Unexpected number of owned settings in '$Path'."
    }
    foreach ($variable in $recorded) {
        $expected = if ($variable.Name -eq 'OTEL_SERVICE_NAME') { $state.SiteName } else { $settings[$variable.Name] }
        if ($variable.Name -cnotin $settings.Keys -or $variable.Value -isnot [string] -or $variable.Value -cne $expected) {
            throw "Unexpected owned setting '$($variable.Name)' in '$Path'."
        }
    }
    if (-not $state.PSObject.Properties['ActivationWorkers']) {
        $state | Add-Member -NotePropertyName ActivationWorkers -NotePropertyValue @()
        $state | Add-Member -NotePropertyName ActivationRecycleRequested -NotePropertyValue $false
    }
    $state
}

function Get-Ownership {
    param($Collection, $State)
    $owned = @()
    $changed = @()
    foreach ($entry in $Collection) {
        $variable = $State.Variables.PSObject.Properties[[string]$entry.GetAttributeValue('name')]
        if ($null -eq $variable) {
            continue
        }
        if ($entry.IsLocallyStored -and $entry.GetAttributeValue('value') -ceq $variable.Value) {
            $owned += $entry
        }
        else {
            $changed += $variable.Name
        }
    }
    [pscustomobject]@{ Owned = $owned; Changed = $changed }
}

function New-PoolResult {
    param([string]$PoolName, [string]$SiteName, [string]$Status, [string]$Reason, [int[]]$WorkerIds = @())
    [pscustomobject]@{
        AppPool = $PoolName
        Site = $SiteName
        ServiceName = $SiteName
        Status = $Status
        Reason = $Reason
        WorkerIds = $WorkerIds
        Recycled = $false
    }
}

function Test-TraceReceiver {
    try {
        $request = [Net.HttpWebRequest]::Create($settings.OTEL_EXPORTER_OTLP_ENDPOINT + '/v1/traces')
        $request.Method = 'POST'
        $request.ContentType = 'application/x-protobuf'
        $request.ContentLength = 0
        $request.Proxy = $null
        $request.AllowAutoRedirect = $false
        $request.Timeout = 2000
        $request.ReadWriteTimeout = 2000
        $response = $request.GetResponse()
        try {
            $mediaType = ($response.ContentType -split ';', 2)[0]
            return ([int]$response.StatusCode -eq 200 -and $mediaType -eq 'application/x-protobuf')
        }
        finally {
            $response.Dispose()
        }
    }
    catch [Net.WebException] {
        if ($null -ne $_.Exception.Response) {
            $_.Exception.Response.Dispose()
        }
        return $false
    }
}

function Get-WorkerIdentities {
    param($Workers)
    foreach ($worker in $Workers) {
        $process = Get-Process -Id $worker.ProcessId -ErrorAction SilentlyContinue
        if ($null -ne $process) {
            try {
                [pscustomobject]@{ Id = $process.Id; Start = $process.StartTime.ToUniversalTime().Ticks }
            }
            finally {
                $process.Dispose()
            }
        }
    }
}

function Get-RemainingWorkerIds {
    param($Identities)
    foreach ($previous in $Identities) {
        $process = Get-Process -Id $previous.Id -ErrorAction SilentlyContinue
        if ($null -ne $process) {
            try {
                if ($process.StartTime.ToUniversalTime().Ticks -eq $previous.Start) {
                    $process.Id
                }
            }
            finally {
                $process.Dispose()
            }
        }
    }
}

function Request-PoolRecycle {
    param([string]$PoolName, [int[]]$PreviousWorkerIds)
    # Reopen the pool after committing settings. IIS itself may already be recycling it.
    $manager = [Microsoft.Web.Administration.ServerManager]::new()
    try {
        $pool = $manager.ApplicationPools[$PoolName]
        if ($pool -and $pool.State -eq 'Started') {
            $workers = @($pool.WorkerProcesses)
            if ($workers.Count -eq 1 -and $workers[0].State -eq 'Running' -and
                $workers[0].ProcessId -in $PreviousWorkerIds) {
                $result = $pool.Recycle()
                if ($result -ne 'Started') {
                    throw "Recycle of IIS pool '$PoolName' returned '$result'."
                }
                return $true
            }
        }
        return $false
    }
    finally {
        $manager.Dispose()
    }
}

function Get-ActivationStatus {
    param($State, [string]$Path, [int[]]$WorkerIds, [bool]$ReceiverReady, [switch]$NewlyConfigured)
    $oldWorkers = @(Get-RemainingWorkerIds $State.ActivationWorkers)
    if ($oldWorkers.Count -eq 0) {
        if ($State.ActivationWorkers.Count -gt 0) {
            $State.ActivationWorkers = @()
            $State.ActivationRecycleRequested = $false
            Save-PoolState $Path $State
        }
        if (-not $ReceiverReady) {
            return New-PoolResult $State.AppPool $State.SiteName 'ReceiverUnavailable' 'Pool settings match. The local OTLP HTTP receiver did not accept a trace request.' $WorkerIds
        }
        if ($NewlyConfigured -or $WorkerIds.Count -eq 0) {
            return New-PoolResult $State.AppPool $State.SiteName 'Configured' 'The settings take effect when a new worker starts.' $WorkerIds
        }
        return New-PoolResult $State.AppPool $State.SiteName 'Managed' 'Pool settings match and the local receiver accepts requests. Verify application trace delivery separately.' $WorkerIds
    }

    $result = New-PoolResult $State.AppPool $State.SiteName 'RestartPending' 'Waiting for the worker that preceded activation to exit.' $oldWorkers
    if (-not $ReceiverReady) {
        $result.Reason = 'Waiting for a fresh worker and for the local OTLP HTTP receiver to accept requests.'
    }
    elseif ($Recycle -and -not $State.ActivationRecycleRequested) {
        try {
            if (Request-PoolRecycle $State.AppPool $oldWorkers) {
                $State.ActivationRecycleRequested = $true
                Save-PoolState $Path $State
                $result.Recycled = $true
                $result.Reason = 'Requested a recycle of the newly configured pool.'
            }
        }
        catch {
            $result.Reason = "Could not recycle the newly configured pool. A later scan can retry. $($_.Exception.Message)"
        }
    }
    $result
}

function Remove-PoolInstrumentation {
    param([string]$Path, [string]$Reason)
    $state = Read-PoolState $Path
    $manager = [Microsoft.Web.Administration.ServerManager]::new()
    try {
        $pool = $manager.ApplicationPools[$state.AppPool]
        if ($null -ne $pool) {
            $collection = $pool.GetCollection('environmentVariables')
            $ownership = Get-Ownership $collection $state
            if ($state.Phase -ne 'Cleanup' -or $ownership.Owned.Count -gt 0) {
                # Record potential users of the package before removing startup settings.
                $state.CleanupWorkers = @($state.CleanupWorkers) + @(Get-WorkerIdentities $pool.WorkerProcesses)
                $state.Phase = 'Cleanup'
                Save-PoolState $Path $state
            }
            foreach ($entry in $ownership.Owned) {
                $collection.Remove($entry)
            }
            if ($ownership.Owned.Count -gt 0) {
                Assert-LocalIISConfiguration
                $manager.CommitChanges()
            }
            if ($ownership.Changed.Count -gt 0) {
                return New-PoolResult $state.AppPool $state.SiteName 'Drifted' "Preserved changed settings: $($ownership.Changed -join ', ')."
            }
        }
        $workers = @(Get-RemainingWorkerIds $state.CleanupWorkers)
        if ($workers.Count -gt 0) {
            return New-PoolResult $state.AppPool $state.SiteName 'RestartPending' "Wait for these IIS workers to exit before removing instrumentation files. $Reason" $workers
        }
        [IO.File]::Delete($Path)
        New-PoolResult $state.AppPool $state.SiteName 'Removed' "Removed matching settings from the pool configuration. $Reason"
    }
    finally {
        $manager.Dispose()
    }
}

function Invoke-PoolReconciliation {
    param([string]$PoolName, [string]$HostConflict, [bool]$ReceiverReady)
    $path = Get-StatePath $PoolName
    $state = if (Test-Path -LiteralPath $path) { Read-PoolState $path }
    $manager = [Microsoft.Web.Administration.ServerManager]::new()
    try {
        $pool = $manager.ApplicationPools[$PoolName]
        $blocked = ''
        $siteName = ''
        $workers = @()
        if ($null -eq $pool) {
            $blocked = 'The pool no longer exists.'
        }
        elseif ($PoolAllowlistPath -and -not $allowedPools.Contains($PoolName)) {
            $blocked = 'The pool is outside the configured allowlist.'
        }
        else {
            $targets = @(Get-PoolTargets $manager $pool)
            $siteName = if ($targets.Count -eq 1) { $targets[0].SiteName } else { '' }
            $workers = @(foreach ($worker in $pool.WorkerProcesses) { $worker.ProcessId })
            $collection = $pool.GetCollection('environmentVariables')
            if ($targets.Count -ne 1) {
                $blocked = 'Requires exactly one IIS application assigned to the pool.'
            }
            elseif ($state -and ($state.SiteName -cne $siteName -or $state.SiteId -ne $targets[0].SiteId -or
                $state.ApplicationPath -cne $targets[0].ApplicationPath -or $state.PhysicalPath -cne $targets[0].PhysicalPath)) {
                $blocked = 'The pool assignment differs from the ownership manifest.'
            }
            elseif ($HostConflict) {
                $blocked = $HostConflict
            }
            elseif (-not $state -or $state.Phase -ne 'Cleanup') {
                $ownedNames = @()
                if ($state) {
                    $ownership = Get-Ownership $collection $state
                    if ($ownership.Changed.Count -gt 0 -or
                        ($ownership.Owned.Count -ne $settings.Count -and
                            ($state.Phase -eq 'Applied' -or $ownership.Owned.Count -gt 0))) {
                        $blocked = 'Owned pool settings are missing or changed.'
                    }
                    $ownedNames = @(Get-VariableNames $ownership.Owned)
                }
                if (-not $blocked) {
                    try {
                        Assert-CleanApplication $manager $targets[0] $ownedNames
                    }
                    catch {
                        $blocked = $_.Exception.Message
                    }
                }
            }
        }

        if ($state -and ($blocked -or $state.Phase -eq 'Cleanup')) {
            # Dispose the read snapshot before removing settings with a new manager.
            $manager.Dispose()
            $manager = $null
            return Remove-PoolInstrumentation $path -Reason $blocked
        }
        if ($blocked) {
            return New-PoolResult $PoolName $siteName 'Skipped' $blocked $workers
        }
        if ($state -and $ownership.Owned.Count -eq $settings.Count) {
            if ($state.Phase -eq 'Pending') {
                $state.Phase = 'Applied'
                Save-PoolState $path $state
            }
            return Get-ActivationStatus $state $path $workers $ReceiverReady
        }
        if (-not $ReceiverReady) {
            return New-PoolResult $PoolName $siteName 'ReceiverUnavailable' 'Waiting for the local OTLP HTTP receiver to accept trace requests.' $workers
        }
        if ($workers.Count -gt 0 -and -not $Recycle) {
            return New-PoolResult $PoolName $siteName 'Deferred' 'The pool has an active worker. A later run can configure it while idle.' $workers
        }
        if ($null -eq $state) {
            $settings['OTEL_SERVICE_NAME'] = $siteName
            $state = [pscustomobject]@{
                SchemaVersion = 1
                ComputerName = [Environment]::MachineName
                AppPool = $pool.Name
                SiteName = $siteName
                SiteId = $targets[0].SiteId
                ApplicationPath = $targets[0].ApplicationPath
                PhysicalPath = $targets[0].PhysicalPath
                Phase = 'Pending'
                ActivationWorkers = @()
                ActivationRecycleRequested = $false
                CleanupWorkers = @()
                Variables = [pscustomobject]$settings
            }
        }
        $state.ActivationWorkers = @(Get-WorkerIdentities $pool.WorkerProcesses)
        $state.ActivationRecycleRequested = $false
        Save-PoolState $path $state
        if (-not $Recycle -and $pool.WorkerProcesses.Count -gt 0) {
            return New-PoolResult $PoolName $siteName 'Deferred' 'A worker started during inspection.' $workers
        }
        foreach ($variable in $state.Variables.PSObject.Properties) {
            $entry = $collection.CreateElement('add')
            $entry.SetAttributeValue('name', $variable.Name)
            $entry.SetAttributeValue('value', $variable.Value)
            [void]$collection.Add($entry)
        }
        Assert-LocalIISConfiguration
        $manager.CommitChanges()
        $state.Phase = 'Applied'
        Save-PoolState $path $state
    }
    finally {
        if ($null -ne $manager) {
            $manager.Dispose()
        }
    }

    Get-ActivationStatus $state $path $workers $ReceiverReady -NewlyConfigured
}

$mutex = [Threading.Mutex]::new($false, 'Global\Coralogix-IisInstrumentation')
$lockHeld = $false
try {
    try {
        $lockHeld = $mutex.WaitOne([TimeSpan]::FromSeconds(60))
    }
    catch [Threading.AbandonedMutexException] {
        $lockHeld = $true
    }
    if (-not $lockHeld) {
        throw 'Another IIS instrumentation invocation is running.'
    }
    if ($Uninstall) {
        if (Test-Path -LiteralPath $StateDirectory -PathType Container) {
            $results = @(foreach ($manifest in Get-ChildItem -LiteralPath $StateDirectory -Filter 'pool-*.json' -File) {
                Remove-PoolInstrumentation $manifest.FullName
            })
            Save-PoolState (Join-Path $StateDirectory 'latest-run.json') ([pscustomobject]@{
                TimeUtc = [DateTime]::UtcNow.ToString('o')
                Action = 'Uninstall'
                Pools = $results
            })
            $results
            if (@($results | Where-Object { $_.Status -in 'Drifted', 'RestartPending' }).Count -gt 0) {
                throw "IIS instrumentation files are still in use or settings changed. See '$StateDirectory\latest-run.json' before retrying removal."
            }
        }
        return
    }

    Assert-PinnedRelease
    [void][IO.Directory]::CreateDirectory($StateDirectory)
    $manager = [Microsoft.Web.Administration.ServerManager]::new()
    try {
        $hostConflict = ''
        try {
            Assert-CleanHost $manager
        }
        catch {
            $hostConflict = $_.Exception.Message
        }
        $poolNames = @($manager.ApplicationPools | ForEach-Object { $_.Name })
    }
    finally {
        $manager.Dispose()
    }
    $stateErrors = @()
    $managedPools = foreach ($manifest in Get-ChildItem -LiteralPath $StateDirectory -Filter 'pool-*.json' -File) {
        try {
            (Read-PoolState $manifest.FullName).AppPool
        }
        catch {
            $stateErrors += [pscustomobject]@{ File = $manifest.Name; Reason = $_.Exception.Message }
        }
    }
    $receiverReady = Test-TraceReceiver
    $results = @(foreach ($poolName in (@($poolNames) + @($managedPools) | Where-Object { $_ } | Sort-Object -Unique)) {
        try {
            Invoke-PoolReconciliation $poolName $hostConflict $receiverReady
        }
        catch {
            New-PoolResult $poolName '' 'Error' $_.Exception.Message
        }
    })
    Save-PoolState (Join-Path $StateDirectory 'latest-run.json') ([pscustomobject]@{
        TimeUtc = [DateTime]::UtcNow.ToString('o')
        Action = 'Reconcile'
        TraceReceiverReady = $receiverReady
        StateErrors = $stateErrors
        Pools = $results
    })
    $results
}
finally {
    if ($lockHeld) {
        $mutex.ReleaseMutex()
    }
    $mutex.Dispose()
}
