param([switch]$PrepareOnly)

$ErrorActionPreference = 'Stop'
try {
    $utf8NoBom = [System.Text.UTF8Encoding]::new($false)
    [Console]::OutputEncoding = $utf8NoBom
    $OutputEncoding = $utf8NoBom
} catch {
}
$taskLogRoot = Join-Path $env:LOCALAPPDATA 'IronTide/startup-logs'
$taskStamp = (Get-Date -Format 'yyyyMMdd-HHmmss') + '-' + [guid]::NewGuid().ToString('N').Substring(0, 8)
$taskImportLog = Join-Path $taskLogRoot ($taskStamp + '-import.log')

$startupInteractive = -not [Console]::IsOutputRedirected -and [Console]::BufferWidth -gt 76
$startupWidth = if ($startupInteractive) { [Console]::BufferWidth - 1 } else { 112 }

function Measure-StartupCells([string]$Text) {
    return $Text.Length + [regex]::Matches($Text, '[^\x00-\x7F]').Count
}

function Format-StartupProgress([int]$Completed, [string]$Label, [int]$Percent, [int]$Elapsed, [string]$Status = '', [string]$Detail = '') {
    $summary = '总进度 {0}/6 | {1} | 分进度 ' -f $Completed, $Label
    if ($Status) { $summary += $Status }
    elseif ($Percent -lt 0) { $summary += if ($Detail) { '处理中' } else { '等待中' } }
    else {
        $filled = [int][Math]::Floor($Percent / 10)
        $summary += '[{0}{1}] {2,3}%' -f ('#' * $filled), ('-' * (10 - $filled)), $Percent
    }
    $summary += ' | 累计 {0} 秒' -f $Elapsed
    if (-not $Detail) { return $summary }
    $space = $startupWidth - (Measure-StartupCells $summary) - 3
    if ($space -lt 3) { return $summary }
    if ((Measure-StartupCells $Detail) -gt $space) {
        $length = 0
        $used = 0
        foreach ($char in $Detail.ToCharArray()) {
            $used += if ([int]$char -lt 128) { 1 } else { 2 }
            if ($used -gt ($space - 2)) { break }
            $length++
        }
        $Detail = $Detail.Substring(0, $length) + '…'
    }
    return $summary + ' | ' + $Detail
}

function Write-StartupProgress([string]$Text, [bool]$Interactive, [switch]$Finish) {
    if (-not $Interactive) { Write-Host $Text; return }
    # Pad to clear any remaining detail from the previous update.
    [Console]::Write("`r" + $Text + (' ' * [Math]::Max(0, $startupWidth - (Measure-StartupCells $Text))))
    if ($Finish) { [Console]::WriteLine() }
}

function Invoke-StartupImport([string]$Importer, [string]$ProjectPath, [string]$LogPath, $Clock) {
    $phases = [ordered]@{
        first_scan_filesystem = '初始化项目'
        update_scripts_classes = '注册脚本'
        _update_scan_actions = '扫描资源'
        reimport = '导入资源'
        loading_editor_layout = '收尾检查'
    }
    $keys = @($phases.Keys)
    $interactive = $startupInteractive
    $completed = 0
    $percent = -1
    $detail = '正在启动资源准备进程'
    $importPart = ''
    $importDone = $false
    $lastItem = ''
    $shownStage = 0
    $shownPercent = -1
    $liveLine = $interactive
    Write-StartupProgress (Format-StartupProgress 0 $phases[$keys[0]] -1 0 -Detail $detail) $interactive
    $reader = $null
    $pending = ''
    $import = Start-Process -FilePath $Importer -WorkingDirectory $ProjectPath -NoNewWindow -PassThru `
        -ArgumentList @('--headless', '--path', ('"' + $ProjectPath + '"'), '--import', '--log-file', ('"' + $LogPath + '"')) `
        -RedirectStandardOutput ($LogPath + '.console.txt') -RedirectStandardError ($LogPath + '.stderr.txt')
    try {
        # Windows PowerShell needs the handle retained to read ExitCode after polling.
        $null = $import.Handle
        do {
            $exited = $import.HasExited
            $elapsed = [int][Math]::Floor($Clock.Elapsed.TotalSeconds)
            if ($null -eq $reader -and [IO.File]::Exists($LogPath)) {
                $stream = [IO.File]::Open($LogPath, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
                $reader = [IO.StreamReader]::new($stream, [Text.Encoding]::UTF8)
            }
            if ($null -ne $reader) {
                # Keep a partial line until the writer finishes it.
                $chunk = $pending + $reader.ReadToEnd()
                if ($exited) { $chunk += "`n" }
                $lines = $chunk -split "`n"
                $pending = $lines[-1]
                for ($i = 0; $i -lt $lines.Length - 1; $i++) {
                    $line = $lines[$i]
                    $done = $false
                    $value = -1
                    $message = ''
                    if ($line -match '^\[\s*(\d{1,3})%\s*\]\s+(\w+)\s+\|(.*)$') {
                        $phase = $Matches[2]
                        $value = [Math]::Min(100, [int]$Matches[1])
                        $message = $Matches[3].Trim()
                    } elseif ($line -match '^\[ DONE \]\s+(\w+)') {
                        $phase = $Matches[1]
                        $done = $true
                    } else { continue }
                    $index = [Array]::IndexOf($keys, $phase)
                    if ($index -lt $completed) { continue }
                    # Cache hits can omit stages. Later phases acknowledge those as skipped.
                    while ($completed -lt $index) {
                        $label = $phases[$keys[$completed]]
                        $status = if ($percent -ge 0 -or $importDone) { '已结束' } else { '无需执行' }
                        $completed++
                        $text = if ($importDone) { Format-StartupProgress $completed $label 100 $elapsed } else { Format-StartupProgress $completed $label -1 $elapsed $status }
                        Write-StartupProgress $text $interactive -Finish
                        $liveLine = $false
                        $percent = -1
                        $detail = ''
                        $lastItem = ''
                        $importDone = $false
                    }
                    if ($done -and $phase -eq 'reimport') {
                        # Godot can report DONE before starting a second block for post-import work.
                        $importDone = $true
                        continue
                    }
                    if ($done) {
                        $completed++
                        $finishDetail = if ($lastItem) { '最后报告：' + $lastItem } else { '' }
                        Write-StartupProgress (Format-StartupProgress $completed $phases[$phase] 100 $elapsed -Detail $finishDetail) $interactive -Finish
                        $liveLine = $false
                        $percent = -1
                        $detail = ''
                        $lastItem = ''
                    } else {
                        $started = $message -match '^Started .+ \(\d+ steps?\)$'
                        $substepChanged = $false
                        if ($started) {
                            $percent = -1
                            $detail = ''
                            $lastItem = ''
                            $importDone = $false
                            if ($phase -eq 'reimport') { $importPart = '' }
                            continue
                        }
                        switch ($phase) {
                            'reimport' {
                                $part = switch -Regex ($message) {
                                    '准备重新导入|Preparing files to reimport' { '整理待导入文件'; break }
                                    '前置操作|pre-reimport' { '执行导入前置操作'; break }
                                    '结束资产导入|Finalizing Asset Import' { '整理导入结果'; break }
                                    '后置操作|post-reimport' { '执行导入后置操作'; break }
                                    default { '处理资源' }
                                }
                                $substepChanged = $part -ne $importPart
                                $importPart = $part
                                if ($part -eq '处理资源' -and $message) { $detail = '正在导入：' + $message }
                                else { $detail = $part }
                                if ($part -in @('执行导入前置操作', '整理导入结果', '执行导入后置操作')) { $value = -1 }
                            }
                            'update_scripts_classes' {
                                if ($message) { $lastItem = $message }
                                $detail = if ($message) { '正在注册：' + $message } else { '正在检查脚本' }
                            }
                            '_update_scan_actions' {
                                if ($message) { $lastItem = $message }
                                $detail = if ($message) { '正在扫描：' + $message } else { '正在扫描资源' }
                            }
                            default {
                                $substepChanged = $message -and $message -ne $detail
                                $detail = $message
                            }
                        }
                        # Use the latest engine percentage, including resets between import substeps.
                        $percent = $value
                        if ($substepChanged) {
                            # Keep short named checkpoints visible even if several arrive in one poll.
                            Write-StartupProgress (Format-StartupProgress $completed $phases[$phase] $percent $elapsed -Detail $detail) $interactive -Finish
                            $liveLine = $false
                            $shownStage = $completed
                            $shownPercent = $percent
                        }
                    }
                }
            }
            if ($exited -and $importDone) {
                $completed++
                Write-StartupProgress (Format-StartupProgress $completed $phases['reimport'] 100 $elapsed) $interactive -Finish
                $liveLine = $false
            } elseif (-not $exited -and $completed -lt $keys.Count) {
                $current = $keys[$completed]
                $liveDetail = $current -in @('update_scripts_classes', '_update_scan_actions') -or
                    ($current -eq 'reimport' -and $importPart -in @('整理待导入文件', '处理资源'))
                $refresh = if ($interactive) { $liveLine -or ($detail -and $liveDetail) } else {
                    $detail -and ($completed -ne $shownStage -or [Math]::Abs($percent - $shownPercent) -ge 10)
                }
                if ($refresh) {
                    Write-StartupProgress (Format-StartupProgress $completed $phases[$current] $percent $elapsed -Detail $detail) $interactive
                    $liveLine = $interactive
                    $shownStage = $completed
                    $shownPercent = $percent
                }
            }
            if (-not $exited) { Start-Sleep -Milliseconds 500 }
        } until ($exited)
        return $import.ExitCode
    } finally {
        if ($null -ne $reader) { $reader.Dispose() }
        $import.Dispose()
        if ($liveLine) { [Console]::WriteLine() }
    }
}

function Show-StartupCheck([string]$Step) {
    $elapsed = [int][Math]::Floor($taskClock.Elapsed.TotalSeconds)
    Write-StartupProgress (Format-StartupProgress 5 '核对启动' -1 $elapsed -Status $Step) $startupInteractive -Finish
}

function Read-GodotVersion([string]$Executable) {
    $log = [IO.Path]::GetTempFileName()
    try {
        $process = Start-Process -FilePath $Executable -ArgumentList '--version' -RedirectStandardOutput $log -WindowStyle Hidden -Wait -PassThru
        if ($process.ExitCode -ne 0) { throw "Cannot read version: $Executable" }
        return ([IO.File]::ReadAllText($log)).Trim()
    } finally {
        Remove-Item -LiteralPath $log -ErrorAction SilentlyContinue
    }
}

try {
    $taskEngine = $env:IRON_TIDE_GODOT
    if ([string]::IsNullOrWhiteSpace($taskEngine)) {
        $taskEngine = Join-Path $env:LOCALAPPDATA 'Programs/Godot/Godot_v4.7.2-stable_win64.exe'
    }
    if (-not (Test-Path -LiteralPath $taskEngine -PathType Leaf)) { throw "Godot not found: $taskEngine" }
    if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'project.godot'))) { throw 'project.godot is missing.' }
    New-Item -ItemType Directory -Path $taskLogRoot -Force | Out-Null
    # A normal Godot game process does not discover new class_name scripts.
    # Import in a separate process, then start the game with the refreshed registry.
    $taskImporter = $taskEngine -replace '(?<!_console)\.exe$', '_console.exe'
    if (-not (Test-Path -LiteralPath $taskImporter -PathType Leaf)) { $taskImporter = $taskEngine }
    Write-Host '正在准备游戏：总进度按已处理阶段计数；当前有进度数据时才显示百分比。'
    $taskClock = [Diagnostics.Stopwatch]::StartNew()
    $taskImportExit = Invoke-StartupImport $taskImporter $PSScriptRoot $taskImportLog $taskClock
    Show-StartupCheck '1/4 检查导入结果'
    if ($taskImportExit -ne 0) {
        throw "Godot 导入异常退出（退出码：$taskImportExit），未启动游戏。"
    }
    Show-StartupCheck '2/4 检查错误日志'
    if (-not (Test-Path -LiteralPath $taskImportLog)) { throw 'Godot 没有生成导入日志。' }
    $taskLog = [IO.File]::ReadAllText($taskImportLog)
    if ($taskLog -match '(?m)^(SCRIPT ERROR|ERROR):[^\r\n]*') {
        throw ('脚本或资源准备失败，未启动游戏。' + [Environment]::NewLine + $Matches[0])
    }
    Show-StartupCheck '3/4 检查脚本类缓存'
    if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.godot/global_script_class_cache.cfg'))) {
        throw 'Godot 没有生成脚本类缓存。'
    }
    Show-StartupCheck '4/4 检查游戏运行版本'
    # Import with the editor, but play with the locally installed release runtime.
    # An explicit IRON_TIDE_GODOT override retains its previous play-engine behavior.
    $taskRuntime = $env:IRON_TIDE_RUNTIME
    if ([string]::IsNullOrWhiteSpace($taskRuntime)) {
        $taskRuntime = $taskEngine
        $taskLocalRuntime = Join-Path $PSScriptRoot 'IronTideRuntime.exe'
        if ([string]::IsNullOrWhiteSpace($env:IRON_TIDE_GODOT) -and (Test-Path -LiteralPath $taskLocalRuntime -PathType Leaf)) {
            $taskRuntime = $taskLocalRuntime
        }
    }
    if (-not (Test-Path -LiteralPath $taskRuntime -PathType Leaf)) { throw "Runtime not found: $taskRuntime" }
    if ($taskRuntime -ne $taskEngine) {
        $taskEditorVersion = Read-GodotVersion $taskImporter
        $taskRuntimeVersion = Read-GodotVersion $taskRuntime
        if (-not $taskEditorVersion -or -not $taskRuntimeVersion -or $taskEditorVersion -ne $taskRuntimeVersion) {
            throw "Editor and play runtime versions differ ($taskEditorVersion / $taskRuntimeVersion). Refresh the local release runtime."
        }
    }
    Write-StartupProgress (Format-StartupProgress 6 '核对启动' 100 ([int][Math]::Floor($taskClock.Elapsed.TotalSeconds))) $false -Finish
    Write-Host '启动准备完成。'
    if (-not $PrepareOnly) {
        Write-Host '正在打开游戏……'
        # Normal play must not inherit an opt-in performance probe from a shell.
        $env:IRON_TIDE_CALL_LOG = '0'
        # Capture only this run's stderr. Godot keeps its normal player log as well.
        $taskRunLog = Join-Path $taskLogRoot ($taskStamp + '-runtime.log')
        $taskStart = @{
            FilePath = $taskRuntime
            WorkingDirectory = $PSScriptRoot
            RedirectStandardError = $taskRunLog
            Wait = $true
            PassThru = $true
        }
        if ($taskRuntime -eq $taskEngine) {
            $taskStart.ArgumentList = @('--path', ('"' + $PSScriptRoot + '"'))
        }
        $taskGame = Start-Process @taskStart
        $taskFailure = Select-String -LiteralPath $taskRunLog -Encoding UTF8 -Pattern '^\s*(?:(?:SCRIPT ERROR|ERROR|FATAL(?: ERROR)?|PANIC)\s*:|CrashHandlerException\b)' -List -Context 0,20
        if ($taskFailure -or $taskGame.ExitCode -ne 0) {
            Write-Host ("Game exit code: " + $taskGame.ExitCode)
            if ($taskFailure) {
                Write-Host $taskFailure.Line
                $taskFailure.Context.PostContext | ForEach-Object { Write-Host $_ }
            } else {
                Get-Content -LiteralPath $taskRunLog -Encoding UTF8 -Tail 20
            }
            Write-Host ("Runtime log: " + $taskRunLog)
            exit 1
        }
    }
    exit 0
} catch {
    Write-Host ('ERROR: ' + $_.Exception.Message) -ForegroundColor Red
    Write-Host ('Import log: ' + $taskImportLog)
    exit 1
}
