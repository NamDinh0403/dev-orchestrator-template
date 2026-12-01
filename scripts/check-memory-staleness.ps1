<#
.SYNOPSIS
  0-token Active Staleness & Memory Hygiene Checker for Development Orchestrator Project Memory.

.DESCRIPTION
  Scans durable Project Memory entries (knowledge/, pitfalls/, decisions/active/) against each
  project's local Git repository to detect stale entries whose referenced source files were
  modified or deleted after verification. Also flags hygiene issues: active investigations with
  an existing implementation.md, aged active investigations, oversized reports (>MaxReportKB),
  and missing 5-Page Living Knowledge pages.

  Runs read-only (dry-run) by default. Use -Apply to mark Git-confirmed stale entries
  (with status 'verified' or 'accepted') as 'stale' in-place with an HTML provenance comment.

.PARAMETER MemoryRoot
  Path to project-memory root. Defaults to ~/.copilot/project-memory.

.PARAMETER ProjectKey
  Optional single project key under projects/ to inspect.

.PARAMETER StaleDays
  Age threshold in days for flagging aged active investigations and unreferenced aged entries.

.PARAMETER MaxReportKB
  Hard report size cap in KB from memory-evidence-policy.md §10 (default: 15).

.PARAMETER Apply
  When specified, updates Git-confirmed STALE entries whose current status is 'verified' or
  'accepted' to 'stale' in-place and appends a single-line HTML comment marker.

.PARAMETER Json
  Outputs structured JSON instead of human-readable tables.

.EXAMPLE
  .\check-memory-staleness.ps1
  .\check-memory-staleness.ps1 -ProjectKey owner--repo-name
  .\check-memory-staleness.ps1 -Apply
#>
[CmdletBinding()]
param(
    [string]$MemoryRoot = (Join-Path $env:USERPROFILE '.copilot\project-memory'),
    [string]$ProjectKey = '',
    [int]$StaleDays = 30,
    [int]$MaxReportKB = 15,
    [switch]$Apply,
    [switch]$Json
)

$ErrorActionPreference = 'Stop'

$script:LivingPages = @(
    'component-map.md',
    'core-concepts.md',
    'conventions-and-patterns.md',
    'key-decisions.md',
    'initiatives.md'
)

$script:TerminalStatuses = @('invalidated', 'superseded', 'rejected')
$script:MutableStatuses = @('verified', 'accepted')
$script:CodeExtensionsRegex = '\.(cs|ts|tsx|js|jsx|py|sql|json|csproj|sln|ps1|html|scss|css|yml|yaml|xml|config|razor)$'

function Parse-Registry {
    param([string]$RegistryPath)
    $roots = @{}
    if (-not (Test-Path -LiteralPath $RegistryPath -PathType Leaf)) {
        return $roots
    }
    $lines = Get-Content -LiteralPath $RegistryPath -Encoding UTF8
    foreach ($line in $lines) {
        if ($line -notmatch '^\s*\|') { continue }
        $cells = $line.Trim().Trim('|').Split('|') | ForEach-Object { $_.Trim() }
        if ($cells.Count -lt 3) { continue }
        $key = $cells[0].Trim('`', ' ')
        $localRoot = $cells[2].Trim('`', ' ')
        if (-not $key -or $key -eq 'Project key' -or $key -match '^-+$') { continue }
        if ($localRoot -and $localRoot -ne 'n/a') {
            $roots[$key] = $localRoot
        }
    }
    return $roots
}

function Invoke-Git {
    param(
        [string]$RepoPath,
        [string[]]$GitArgs
    )
    $oldPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & git -C $RepoPath @GitArgs 2>$null
        $code = $LASTEXITCODE
        return @{
            ExitCode = $code
            Lines    = @($output | Where-Object { $_ -ne $null -and $_.ToString().Trim().Length -gt 0 })
        }
    } finally {
        $ErrorActionPreference = $oldPref
    }
}

function Test-GitRepo {
    param([string]$RepoPath)
    if (-not $RepoPath -or -not (Test-Path -LiteralPath $RepoPath -PathType Container)) {
        return $false
    }
    $res = Invoke-Git -RepoPath $RepoPath -GitArgs @('rev-parse', '--is-inside-work-tree')
    return ($res.ExitCode -eq 0 -and ($res.Lines -join '').Trim() -eq 'true')
}

function Get-EntryStatus {
    param([string]$Content)
    $patterns = @(
        '(?im)^\s*status:\s*([a-zA-Z_-]+)',
        '(?im)^\s*-\s*\*\*Status:\*\*\s*([a-zA-Z_-]+)',
        '(?im)^\s*-\s*Status:\s*([a-zA-Z_-]+)'
    )
    foreach ($pat in $patterns) {
        $m = [regex]::Match($Content, $pat)
        if ($m.Success) {
            return $m.Groups[1].Value.ToLowerInvariant()
        }
    }
    return 'unspecified'
}

function Get-VerifiedDate {
    param(
        [string]$Content,
        [System.IO.FileInfo]$FileInfo
    )
    $checks = @(
        @{ Pattern = '(?i)verified\s+(\d{4}-\d{2}-\d{2})'; Source = 'provenance' },
        @{ Pattern = '(?i)Status:\*{0,2}\s*(?:verified|accepted)\s*\((\d{4}-\d{2}-\d{2})\)'; Source = 'status' },
        @{ Pattern = '(?im)^-\s*\*{0,2}Date:\*{0,2}\s*(\d{4}-\d{2}-\d{2})'; Source = 'date-field' },
        @{ Pattern = 'DEC-(\d{4})(\d{2})(\d{2})-'; Source = 'filename' }
    )
    foreach ($c in $checks) {
        $target = if ($c.Source -eq 'filename') { $FileInfo.Name } else { $Content }
        $m = [regex]::Match($target, $c.Pattern)
        if ($m.Success) {
            $dateStr = if ($c.Source -eq 'filename') {
                "{0}-{1}-{2}" -f $m.Groups[1].Value, $m.Groups[2].Value, $m.Groups[3].Value
            } else {
                $m.Groups[1].Value
            }
            [datetime]$parsed = [datetime]::MinValue
            if ([datetime]::TryParseExact($dateStr, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$parsed)) {
                return @{ Date = $dateStr; DateObj = $parsed; Source = $c.Source }
            }
        }
    }
    $mtime = $FileInfo.LastWriteTime
    return @{ Date = $mtime.ToString('yyyy-MM-dd'); DateObj = $mtime.Date; Source = 'mtime' }
}

function Normalize-CandidatePath {
    param([string]$RawToken)
    if (-not $RawToken) { return $null }
    $token = $RawToken.Trim().Trim('"', "'", ',', ';', ')', '(', '[', ']')
    if (-not $token) { return $null }
    if ($token -match '^(https?|ftp)://' -or $token -match '^<.*>$' -or $token -match '^~[/\\]' -or $token -match '\.copilot') {
        return $null
    }
    if ($token -match '[*?"<>|\s]') { return $null }
    # Strip pytest node IDs, line numbers, and GitHub line anchors
    $token = [regex]::Replace($token, '::.*$', '')
    $token = [regex]::Replace($token, '#L?\d+.*$', '')
    $token = [regex]::Replace($token, ':\d+.*$', '')
    $token = $token.Replace('\', '/').TrimStart('./')
    if (-not $token) { return $null }
    # Reject drive-rooted absolute paths or obvious non-path symbols
    if ($token -match '^[A-Za-z]:/' -or $token.StartsWith('/')) { return $null }
    if ($token -notmatch '/' -and $token -notmatch $script:CodeExtensionsRegex) {
        return $null
    }
    return $token
}

function Get-CandidateRepoPaths {
    param([string]$Content)
    $seen = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
    $list = New-Object 'System.Collections.Generic.List[string]'

    foreach ($m in [regex]::Matches($Content, '`([^`\r\n]+)`')) {
        $norm = Normalize-CandidatePath -RawToken $m.Groups[1].Value
        if ($norm -and $seen.Add($norm)) { $list.Add($norm) }
    }
    foreach ($m in [regex]::Matches($Content, '(?im)reference:\s*([^\s—\r\n]+)')) {
        $norm = Normalize-CandidatePath -RawToken $m.Groups[1].Value
        if ($norm -and $seen.Add($norm)) { $list.Add($norm) }
    }
    return ,$list.ToArray()
}

function Test-EntryAgainstGit {
    param(
        [string]$RepoRoot,
        [string]$VerifiedDate,
        [string[]]$CandidatePaths
    )
    $matchedCount = 0
    $staleReasons = New-Object 'System.Collections.Generic.List[string]'

    foreach ($relPath in $CandidatePaths) {
        $winRel = $relPath.Replace('/', '\')
        $fullPath = Join-Path $RepoRoot $winRel
        $existsOnDisk = Test-Path -LiteralPath $fullPath -PathType Leaf

        $inGitHistory = $false
        if (-not $existsOnDisk) {
            $hist = Invoke-Git -RepoPath $RepoRoot -GitArgs @('log', '-n', '1', '--format=%H', '--', $relPath)
            if ($hist.ExitCode -eq 0 -and $hist.Lines.Count -gt 0) {
                $inGitHistory = $true
            }
        }

        if (-not $existsOnDisk -and -not $inGitHistory) {
            continue
        }

        $matchedCount++
        if (-not $existsOnDisk -and $inGitHistory) {
            $staleReasons.Add("deleted/moved: $relPath")
            continue
        }

        $logRes = Invoke-Git -RepoPath $RepoRoot -GitArgs @('log', "--after=$VerifiedDate 23:59:59", '--format=%h %ad', '--date=short', '--', $relPath)
        if ($logRes.ExitCode -eq 0 -and $logRes.Lines.Count -gt 0) {
            $latest = $logRes.Lines[0].ToString().Trim()
            $staleReasons.Add("modified ($($logRes.Lines.Count) commits, latest $latest): $relPath")
        }
    }

    return @{
        MatchedPaths = $matchedCount
        StaleReasons = $staleReasons.ToArray()
    }
}

function Set-EntryStaleInPlace {
    param(
        [string]$FilePath,
        [string]$ReasonSummary
    )
    $raw = [IO.File]::ReadAllText($FilePath)
    $newline = if ($raw.Contains("`r`n")) { "`r`n" } else { "`n" }
    $updated = $raw
    $replaced = $false

    $statusPatterns = @(
        '(?im)^(\s*status:\s*)(verified|accepted)(\b.*)$',
        '(?im)^(\s*-\s*\*\*Status:\*\*\s*)(verified|accepted)(\b.*)$',
        '(?im)^(\s*-\s*Status:\s*)(verified|accepted)(\b.*)$'
    )
    foreach ($pat in $statusPatterns) {
        $rx = New-Object System.Text.RegularExpressions.Regex($pat)
        if ($rx.IsMatch($updated)) {
            $updated = $rx.Replace($updated, '${1}stale${3}', 1)
            $replaced = $true
            break
        }
    }

    if (-not $replaced) {
        return $false
    }

    $today = (Get-Date).ToString('yyyy-MM-dd')
    $safeReason = ($ReasonSummary -replace '-->', '- - >').Trim()
    $marker = "<!-- active-stale-check ${today}: ${safeReason} -->"
    if ($updated -notmatch [regex]::Escape($marker) -and $updated -notmatch '<!--\s*active-stale-check\s+\d{4}-\d{2}-\d{2}:') {
        $updated = $updated.TrimEnd("`r", "`n") + $newline + $newline + $marker + $newline
    }

    if ($updated -eq $raw) {
        return $false
    }

    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    [IO.File]::WriteAllText($FilePath, $updated, $utf8NoBom)
    return $true
}

if (-not (Test-Path -LiteralPath $MemoryRoot -PathType Container)) {
    throw "MemoryRoot not found: $MemoryRoot"
}

$projectsDir = Join-Path $MemoryRoot 'projects'
if (-not (Test-Path -LiteralPath $projectsDir -PathType Container)) {
    throw "Projects directory not found under: $MemoryRoot"
}

$registryRoots = Parse-Registry -RegistryPath (Join-Path $MemoryRoot 'registry.md')
$projectDirs = @(Get-ChildItem -LiteralPath $projectsDir -Directory | Sort-Object Name)
if ($ProjectKey) {
    $projectDirs = @($projectDirs | Where-Object { $_.Name -eq $ProjectKey })
    if ($projectDirs.Count -eq 0) {
        throw "ProjectKey '$ProjectKey' not found under $projectsDir"
    }
}

$now = Get-Date
$maxReportBytes = $MaxReportKB * 1024

$summary = [ordered]@{
    memoryRoot           = $MemoryRoot
    applyMode            = [bool]$Apply
    staleDaysThreshold   = $StaleDays
    maxReportKB          = $MaxReportKB
    projectsScanned      = $projectDirs.Count
    entriesTotal         = 0
    freshCount           = 0
    staleCount           = 0
    alreadyStaleCount    = 0
    terminalSkippedCount = 0
    reviewAgedCount      = 0
    noGitCount           = 0
    appliedCount         = 0
    livingPagesTotal     = $projectDirs.Count * $script:LivingPages.Count
    livingPagesPresent   = 0
    stuckActiveInvCount  = 0
    oversizedReportCount = 0
}

$staleEntries = New-Object 'System.Collections.Generic.List[object]'
$reviewEntries = New-Object 'System.Collections.Generic.List[object]'
$stuckInvestigations = New-Object 'System.Collections.Generic.List[object]'
$oversizedReports = New-Object 'System.Collections.Generic.List[object]'
$projectSummaries = New-Object 'System.Collections.Generic.List[object]'

foreach ($pDir in $projectDirs) {
    $key = $pDir.Name
    $localRoot = if ($registryRoots.ContainsKey($key)) { $registryRoots[$key] } else { '' }
    $hasGit = Test-GitRepo -RepoPath $localRoot

    # Living pages count
    $knowledgeDir = Join-Path $pDir.FullName 'knowledge'
    $lpCount = 0
    foreach ($lp in $script:LivingPages) {
        if (Test-Path -LiteralPath (Join-Path $knowledgeDir $lp) -PathType Leaf) {
            $lpCount++
        }
    }
    $summary.livingPagesPresent += $lpCount

    # Collect durable memory entries
    $entryTargets = @(
        (Join-Path $pDir.FullName 'knowledge'),
        (Join-Path $pDir.FullName 'pitfalls'),
        (Join-Path $pDir.FullName 'decisions\active')
    )
    $entryFiles = New-Object 'System.Collections.Generic.List[System.IO.FileInfo]'
    foreach ($targetDir in $entryTargets) {
        if (Test-Path -LiteralPath $targetDir -PathType Container) {
            foreach ($f in Get-ChildItem -LiteralPath $targetDir -Recurse -File -Filter '*.md') {
                $entryFiles.Add($f)
            }
        }
    }

    $projCounts = @{ fresh = 0; stale = 0; review = 0; noGit = 0; terminal = 0; alreadyStale = 0 }

    foreach ($file in $entryFiles) {
        $summary.entriesTotal++
        $relEntry = $file.FullName.Substring($pDir.FullName.Length).TrimStart('\').Replace('\', '/')
        $content = [IO.File]::ReadAllText($file.FullName)
        $status = Get-EntryStatus -Content $content

        if ($status -in $script:TerminalStatuses) {
            $summary.terminalSkippedCount++
            $projCounts.terminal++
            continue
        }
        if ($status -eq 'stale') {
            $summary.alreadyStaleCount++
            $projCounts.alreadyStale++
            continue
        }

        $ver = Get-VerifiedDate -Content $content -FileInfo $file
        $ageDays = [int][Math]::Floor(($now - $ver.DateObj).TotalDays)
        $candidates = Get-CandidateRepoPaths -Content $content

        if (-not $hasGit) {
            $summary.noGitCount++
            $projCounts.noGit++
            continue
        }

        $gitResult = Test-EntryAgainstGit -RepoRoot $localRoot -VerifiedDate $ver.Date -CandidatePaths $candidates
        if ($gitResult.StaleReasons.Count -gt 0) {
            $summary.staleCount++
            $projCounts.stale++
            $reasonText = $gitResult.StaleReasons -join '; '
            $applied = $false
            if ($Apply -and ($status -in $script:MutableStatuses)) {
                $applied = Set-EntryStaleInPlace -FilePath $file.FullName -ReasonSummary $reasonText
                if ($applied) { $summary.appliedCount++ }
            }
            $staleEntries.Add([pscustomobject]@{
                project    = $key
                entry      = $relEntry
                status     = $status
                verifiedAt = $ver.Date
                dateSource = $ver.Source
                reason     = $reasonText
                applied    = $applied
            })
        } elseif ($gitResult.MatchedPaths -gt 0) {
            $summary.freshCount++
            $projCounts.fresh++
        } elseif ($ageDays -gt $StaleDays) {
            $summary.reviewAgedCount++
            $projCounts.review++
            $reviewEntries.Add([pscustomobject]@{
                project    = $key
                entry      = $relEntry
                status     = $status
                verifiedAt = $ver.Date
                ageDays    = $ageDays
                reason     = "no tracked repo file matched and age > ${StaleDays}d"
            })
        } else {
            $summary.freshCount++
            $projCounts.fresh++
        }
    }

    # Hygiene: unclosed active investigations
    $activeInvDir = Join-Path $pDir.FullName 'investigations\active'
    if (Test-Path -LiteralPath $activeInvDir -PathType Container) {
        foreach ($invSub in Get-ChildItem -LiteralPath $activeInvDir -Directory) {
            $invFile = Join-Path $invSub.FullName 'investigation.md'
            if (-not (Test-Path -LiteralPath $invFile -PathType Leaf)) { continue }
            $invInfo = Get-Item -LiteralPath $invFile
            $hasImpl = Test-Path -LiteralPath (Join-Path $invSub.FullName 'implementation.md') -PathType Leaf
            $invAge = [int][Math]::Floor(($now - $invInfo.LastWriteTime).TotalDays)
            if ($hasImpl -or $invAge -gt $StaleDays) {
                $summary.stuckActiveInvCount++
                $reasons = New-Object 'System.Collections.Generic.List[string]'
                if ($hasImpl) { $reasons.Add('has implementation.md (unarchived)') }
                if ($invAge -gt $StaleDays) { $reasons.Add("age ${invAge}d > ${StaleDays}d") }
                $stuckInvestigations.Add([pscustomobject]@{
                    project = $key
                    slug    = $invSub.Name
                    ageDays = $invAge
                    hasImpl = $hasImpl
                    reason  = ($reasons -join '; ')
                })
            }
        }
    }

    # Hygiene: oversized investigation.md / implementation.md (> MaxReportKB)
    $invRoot = Join-Path $pDir.FullName 'investigations'
    if (Test-Path -LiteralPath $invRoot -PathType Container) {
        foreach ($rep in Get-ChildItem -LiteralPath $invRoot -Recurse -File | Where-Object { $_.Name -in @('investigation.md', 'implementation.md') }) {
            if ($rep.Length -gt $maxReportBytes) {
                $summary.oversizedReportCount++
                $oversizedReports.Add([pscustomobject]@{
                    project = $key
                    file    = $rep.FullName.Substring($pDir.FullName.Length).TrimStart('\').Replace('\', '/')
                    sizeKB  = [Math]::Round($rep.Length / 1024, 1)
                })
            }
        }
    }

    $projectSummaries.Add([pscustomobject]@{
        project     = $key
        hasGit      = $hasGit
        livingPages = "$lpCount/$($script:LivingPages.Count)"
        entries     = $entryFiles.Count
        fresh       = $projCounts.fresh
        stale       = $projCounts.stale
        alreadyStale = $projCounts.alreadyStale
        review      = $projCounts.review
        terminal    = $projCounts.terminal
        noGit       = $projCounts.noGit
    })
}

$result = [ordered]@{
    summary             = $summary
    projects            = $projectSummaries
    staleEntries        = $staleEntries
    reviewAgedEntries   = $reviewEntries
    stuckInvestigations = $stuckInvestigations
    oversizedReports    = $oversizedReports
}

if ($Json) {
    $result | ConvertTo-Json -Depth 6
    exit 0
}

Write-Host "=== Active Memory Staleness & Hygiene Check (0-token) ===" -ForegroundColor Cyan
Write-Host ("MemoryRoot: {0} | Mode: {1} | StaleDays: {2} | MaxReportKB: {3}" -f `
    $MemoryRoot, $(if ($Apply) { 'APPLY' } else { 'DRY-RUN' }), $StaleDays, $MaxReportKB)
Write-Host ("Projects: {0} | Entries: {1} (Fresh: {2}, Git-Stale: {3}, AlreadyStale: {4}, ReviewAged: {5}, TerminalSkipped: {6}, NoGit: {7})" -f `
    $summary.projectsScanned, $summary.entriesTotal, $summary.freshCount, $summary.staleCount, `
    $summary.alreadyStaleCount, $summary.reviewAgedCount, $summary.terminalSkippedCount, $summary.noGitCount)
if ($Apply) {
    Write-Host ("Applied 'stale' updates: {0}" -f $summary.appliedCount) -ForegroundColor Green
}
Write-Host ("Hygiene: LivingPages {0}/{1} | StuckActiveInvestigations: {2} | OversizedReports (>{3}KB): {4}" -f `
    $summary.livingPagesPresent, $summary.livingPagesTotal, $summary.stuckActiveInvCount, $MaxReportKB, $summary.oversizedReportCount)

if ($staleEntries.Count -gt 0) {
    Write-Host "`n--- Git-Confirmed Stale Entries ($($staleEntries.Count)) ---" -ForegroundColor Yellow
    $staleEntries | Format-Table project, entry, status, verifiedAt, applied, reason -AutoSize -Wrap
}
if ($reviewEntries.Count -gt 0) {
    Write-Host "`n--- Aged Entries Needing Manual Review ($($reviewEntries.Count)) ---" -ForegroundColor DarkYellow
    $reviewEntries | Format-Table project, entry, status, verifiedAt, ageDays, reason -AutoSize -Wrap
}
if ($stuckInvestigations.Count -gt 0) {
    Write-Host "`n--- Stuck Active Investigations ($($stuckInvestigations.Count)) ---" -ForegroundColor Yellow
    $stuckInvestigations | Format-Table project, slug, ageDays, hasImpl, reason -AutoSize
}
if ($oversizedReports.Count -gt 0) {
    Write-Host "`n--- Oversized Reports (>${MaxReportKB}KB) ($($oversizedReports.Count)) ---" -ForegroundColor Yellow
    $oversizedReports | Sort-Object sizeKB -Descending | Format-Table project, sizeKB, file -AutoSize
}
