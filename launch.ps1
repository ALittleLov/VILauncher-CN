param([string]$Exe)
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$logPath=Join-Path $PSScriptRoot 'diagnostic.log'
Set-Content -LiteralPath $logPath -Value 'VILauncher CN 0.4 - dynamic-port diagnostics' -Encoding UTF8
function Log([string]$message) {
    $line="[$([DateTime]::Now.ToString('HH:mm:ss'))] $message"
    Write-Host $line
    Add-Content -LiteralPath $logPath -Value $line -Encoding UTF8
}
$script:stage='initialization'
$script:seenListener=$false
$script:seenTargets=''
function Await($task) { if (-not $task.Wait(5000)) { throw 'CDP timeout' }; $task.GetAwaiter().GetResult() }
function Is-Child([int]$childId,[int]$rootId) {
    for($i=0; $i -lt 16; $i++) {
        if($childId -eq $rootId){return $true}
        if($childId -le 0){return $false}
        $p=Get-CimInstance Win32_Process -Filter "ProcessId=$childId" -ErrorAction SilentlyContinue
        if(!$p -or $p.ParentProcessId -eq $childId){return $false}
        $childId=[int]$p.ParentProcessId
    }
    return $false
}
# Use netstat as independent evidence: Get-NetTCPConnection may fail on some systems.
function Check-Listener([int]$port,[int]$rootId) {
    $rows=@(& "$env:SystemRoot\System32\netstat.exe" -ano -p tcp | ForEach-Object {
        if($_ -match '^\s*TCP\s+(\S+):(\d+)\s+\S+\s+LISTENING\s+(\d+)\s*$' -and [int]$Matches[2] -eq $port){
            [pscustomobject]@{Address=$Matches[1];Owner=[int]$Matches[3]}
        }
    })
    if(!$rows.Count){return $false}
    foreach($l in $rows){
        if($l.Address -notin @('127.0.0.1','[::1]')){throw 'Unsafe non-loopback debugging listener. Close VILauncher.'}
        $owner=Get-Process -Id $l.Owner -ErrorAction SilentlyContinue
        if(!$owner -or $owner.ProcessName -ne 'msedgewebview2' -or !(Is-Child $l.Owner $rootId)){throw 'Debugging port owner is not the launched WebView2 process.'}
    }
    return $true
}
$script:browserSummary=@{}
function Find-DebugPort([int]$rootId,[DateTime]$started) {
    $children=@(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" -ErrorAction Stop | Where-Object { Is-Child $_.ProcessId $rootId })
    foreach($c in $children){
        $line=[string]$c.CommandLine
        if($line -notmatch '(?:^|\s)--remote-debugging-port=0(?:\s|$|")'){continue}
        $childId=[int]$c.ProcessId
        if(!$script:browserSummary.ContainsKey($childId)){
            $ver='unknown'
            if($c.ExecutablePath){try{$ver=(Get-Item -LiteralPath $c.ExecutablePath).VersionInfo.ProductVersion}catch{}}
            $script:browserSummary[$childId]=$true
            Log "WebView2 PID=$childId, runtime=$ver, dynamic-debug-flag=True"
        }
        # Chromium Windows command lines may quote the whole switch or just its value.
        $dir=$null
        if($line -match '"--user-data-dir=([^"]+)"'){$dir=$Matches[1]}
        elseif($line -match '--user-data-dir="([^"]+)"'){$dir=$Matches[1]}
        elseif($line -match '--user-data-dir=([^\s"]+)'){$dir=$Matches[1]}
        if(!$dir -or ![IO.Path]::IsPathRooted($dir)){continue}
        foreach($file in @((Join-Path $dir 'DevToolsActivePort'),(Join-Path $dir 'EBWebView\DevToolsActivePort'))){
            if(!(Test-Path -LiteralPath $file -PathType Leaf)){continue}
            $info=Get-Item -LiteralPath $file
            if($info.LastWriteTimeUtc -lt $started.AddSeconds(-2)){continue}
            try{$first=Get-Content -LiteralPath $file -TotalCount 1 -ErrorAction Stop}catch{continue}
            $n=0
            if([int]::TryParse([string]$first,[ref]$n) -and $n -ge 1 -and $n -le 65535){return $n}
        }
    }
    return 0
}
function Get-Target([int]$port) {
    $http=[Net.HttpWebRequest]::Create("http://127.0.0.1:$port/json/list")
    $http.Proxy=$null
    $http.Timeout=2000
    $http.ReadWriteTimeout=2000
    $http.AllowAutoRedirect=$false
    $response=$http.GetResponse()
    try {
        $reader=[IO.StreamReader]::new($response.GetResponseStream())
        try { $raw=$reader.ReadToEnd() } finally { $reader.Dispose() }
    } finally { $response.Dispose() }
    $all=@(ConvertFrom-Json $raw)
    # Log only type and whether origin matches; no page paths or project names.
    $summary=(@($all | ForEach-Object { "type=$($_.type), tauri=$($_.url -match '^(https?://tauri\.localhost|tauri://localhost)(/|$)')" }) -join '; ')
    if($summary -ne $script:seenTargets){Log "Targets: $summary"; $script:seenTargets=$summary}
    $targets=@($all | Where-Object { $_.type -eq 'page' -and $_.url -match '^(https?://tauri\.localhost|tauri://localhost)(/|$)' -and $_.webSocketDebuggerUrl })
    if($targets.Count -ne 1){return $null}
    $u=[Uri]$targets[0].webSocketDebuggerUrl
    if($u.Scheme -ne 'ws' -or $u.Host -ne '127.0.0.1' -or $u.Port -ne $port -or !$u.AbsolutePath.StartsWith('/devtools/page/')) {throw 'Unexpected debugger URL.'}
    return $u
}
function Invoke-Eval($uri,[string]$expr) {
    $ws=New-Object System.Net.WebSockets.ClientWebSocket
    $cts=New-Object System.Threading.CancellationTokenSource
    $cts.CancelAfter(5000)
    try {
        $null=Await ($ws.ConnectAsync($uri,$cts.Token))
        $msg=@{id=1;method='Runtime.evaluate';params=@{expression=$expr;returnByValue=$true}} | ConvertTo-Json -Depth 6 -Compress
        $bytes=[Text.Encoding]::UTF8.GetBytes($msg)
        $null=Await ($ws.SendAsync([ArraySegment[byte]]::new($bytes),[Net.WebSockets.WebSocketMessageType]::Text,$true,$cts.Token))
        $buffer=New-Object byte[] 16384
        do {
            $stream=New-Object IO.MemoryStream
            try {
                do {
                    $r=Await ($ws.ReceiveAsync([ArraySegment[byte]]::new($buffer),$cts.Token))
                    if($r.MessageType -eq [Net.WebSockets.WebSocketMessageType]::Close){throw 'Debug connection closed.'}
                    $stream.Write($buffer,0,$r.Count)
                    if($stream.Length -gt 1048576){throw 'Unexpectedly large debug response.'}
                } while(!$r.EndOfMessage)
                $response=ConvertFrom-Json ([Text.Encoding]::UTF8.GetString($stream.ToArray()))
            } finally {$stream.Dispose()}
        } while($response.id -ne 1)
        if($response.error){throw "CDP evaluation failed: $($response.error.code) $($response.error.message)"}
        if($response.result.exceptionDetails){throw "Translation script evaluation failed: $($response.result.exceptionDetails.text)"}
        return $response.result.result.value
    } finally {$ws.Dispose();$cts.Dispose()}
}
try {
    $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
    $principal=[Security.Principal.WindowsPrincipal]::new($identity)
    if($principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'Do not run as administrator. Use normal Windows permissions.'}
    if(Get-Process -Name VILauncher -ErrorAction SilentlyContinue){throw 'Close all VILauncher windows first, then try again.'}
    if(!$Exe){
        $near=Join-Path $PSScriptRoot 'VILauncher.exe'
        if(Test-Path -LiteralPath $near){$Exe=$near}else{
            Add-Type -AssemblyName System.Windows.Forms
            $dialog=New-Object System.Windows.Forms.OpenFileDialog
            $dialog.Title='Select official VILauncher.exe (not the installer)'
            $dialog.Filter='VILauncher.exe|VILauncher.exe'
            if($dialog.ShowDialog() -ne [Windows.Forms.DialogResult]::OK){exit 0}
            $Exe=$dialog.FileName
            $dialog.Dispose()
        }
    }
    $Exe=(Resolve-Path -LiteralPath $Exe).Path
    if([IO.Path]::GetFileName($Exe) -ine 'VILauncher.exe'){throw 'Select VILauncher.exe, not an installer.'}
    $dict=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'translations.json') -Raw -Encoding UTF8
    $null=ConvertFrom-Json $dict
    $js=Get-Content -LiteralPath (Join-Path $PSScriptRoot 'translate.js') -Raw -Encoding UTF8
    $expr=$js.Trim()+"("+$dict+")"
    $psi=New-Object Diagnostics.ProcessStartInfo
    $psi.FileName=$Exe
    $psi.WorkingDirectory=[IO.Path]::GetDirectoryName($Exe)
    $psi.UseShellExecute=$false
    if($psi.EnvironmentVariables['WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS']){throw 'Existing WebView2 flags found. This preview will not override them.'}
    $psi.EnvironmentVariables['WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS']='--remote-debugging-port=0'
    $started=[DateTime]::UtcNow
    $port=0
    $app=[Diagnostics.Process]::Start($psi)
    Log "Launched PID $($app.Id), dynamic port requested."
    Log 'Waiting for WebView2 (up to 45 seconds)...'
    $script:stage='waiting for DevToolsActivePort' 
    $deadline=[DateTime]::UtcNow.AddSeconds(45)
    $ok=$false
    do {
        if($app.HasExited){throw 'Launcher exited before translation could start.'}
        if(!$port){
            $port=Find-DebugPort $app.Id $started
            if($port){Log "Fresh DevToolsActivePort: $port"; $script:stage='waiting for listener'}
        }
        if($port -and (Check-Listener $port $app.Id)){
            if(!$script:seenListener){Log 'PASS: loopback listener and process ownership verified.'; $script:seenListener=$true}
            $script:stage='discovering Tauri page'
            try { $uri=Get-Target $port } catch [Net.WebException] { $uri=$null }
            if($uri){
                $script:stage='evaluating translation'
                Log 'PASS: matching Tauri page found; connecting to WebSocket.'
                $res=Invoke-Eval $uri $expr
                Log "Script status=$($res.status), replacements=$($res.count)"
                if($res.status -in @('active','already-active') -and $res.count -gt 0){$ok=$true;break}
            }
        }
        Start-Sleep -Milliseconds 850
    } while([DateTime]::UtcNow -lt $deadline)
    if(!$ok){
        if(!$script:seenListener){
            $children=@(Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" -ErrorAction SilentlyContinue | Where-Object { Is-Child $_.ProcessId $app.Id })
            Log "WebView2 descendants: $($children.Count)"
            foreach($c in $children){
                $hasFlag=([string]$c.CommandLine).Contains('--remote-debugging-port=0')
                $ver='unknown'; if($c.ExecutablePath){try{$ver=(Get-Item -LiteralPath $c.ExecutablePath).VersionInfo.ProductVersion}catch{}}
                Log "WebView2 PID=$($c.ProcessId), runtime=$ver, dynamic-debug-flag=$hasFlag"
            }
            Log 'No verified debug endpoint. Do not change security settings or downgrade WebView2.' 
        }
        throw "Timed out at stage: $script:stage. Close the launcher; normal launch still works."
    }
    Log "PASS: Translation connected. Replaced nodes/attributes: $($res.count)."
    Write-Host 'Keep this window open. Official updates still run. After an update or reload, close the app and run launch.cmd again.'
    # The observer is page-local. No periodic debug connection or background service.
    $app.WaitForExit()
    Write-Host 'Launcher exited. If the official updater opened a new instance, close it and restart through launch.cmd.'
    exit 0
} catch {
    Log "ERROR at [$script:stage]: $($_.Exception.Message)"
    Log "Exception type: $($_.Exception.GetType().FullName)"
    Write-Host 'If the official launcher is still running, close it normally. Nothing was patched.'
    exit 1
}
