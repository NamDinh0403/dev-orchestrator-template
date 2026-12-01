<#
.SYNOPSIS
  0-token deterministic branch/worktree creator for Trello card links.

.DESCRIPTION
  Parses the slug from a Trello card URL (e.g. https://trello.com/c/<shortLink>/<slug>),
  resolves the branch prefix (<prefix>/<slug>), verifies clean/dirty working tree state,
  resolves the base branch (explicit -BaseBranch or origin/HEAD), fetches origin, and creates
  or checks out the target branch (or a sibling git worktree with -Worktree).

  Prefix resolution order:
    1. -Prefix parameter
    2. ~/.copilot/branch-config.json ("prefix")
    3. $env:DEV_ORCH_BRANCH_PREFIX
    4. Sanitized `git config user.name` (lowercase alphanumeric)

  Exit codes:
    0 = success (created_and_checked_out | checked_out_existing | already_on_branch | worktree_created | worktree_exists)
    1 = invalid input or git error
    2 = DIRTY_WORKTREE (refuses to switch branches over uncommitted edits without -Worktree)

.EXAMPLE
  .\start-trello-branch.ps1 -Url "https://trello.com/c/abc12345/101-fix-login-bug"
  .\start-trello-branch.ps1 -Url "https://trello.com/c/abc12345/101-fix-login-bug" -BaseBranch development -Worktree
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Url,
    [string]$RepoPath = (Get-Location).Path,
    [string]$BaseBranch = '',
    [string]$Prefix = '',
    [string]$Slug = '',
    [int]$MaxSlugLength = 120,
    [switch]$Worktree,
    [switch]$NoFetch,
    [switch]$DryRun,
    [switch]$Json
)

$ErrorActionPreference = 'Stop'

function Invoke-Git {
    param(
        [string]$WorkingDir,
        [string[]]$GitArgs
    )
    $oldPref = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    try {
        $output = & git -C $WorkingDir @GitArgs 2>&1
        $code = $LASTEXITCODE
        $lines = @($output | ForEach-Object { $_.ToString() } | Where-Object { $_.Trim().Length -gt 0 })
        return @{
            ExitCode = $code
            Lines    = $lines
            Text     = ($lines -join "`n").Trim()
        }
    } finally {
        $ErrorActionPreference = $oldPref
    }
}

function Emit-Result {
    param(
        [hashtable]$Payload,
        [int]$ExitCode = 0
    )
    if ($Json) {
        $Payload | ConvertTo-Json -Depth 4
    } else {
        Write-Host ("[{0}] branch={1} base={2} repo={3}" -f $Payload.status, $Payload.targetBranch, $Payload.baseBranch, $Payload.repoRoot)
        if ($Payload.worktreePath) { Write-Host ("  worktreePath: {0}" -f $Payload.worktreePath) }
        if ($Payload.message) { Write-Host ("  {0}" -f $Payload.message) }
    }
    exit $ExitCode
}

function Resolve-CleanSlug {
    param(
        [string]$RawUrl,
        [string]$ExplicitSlug,
        [int]$MaxLen
    )
    $raw = $ExplicitSlug
    if (-not $raw) {
        if ($RawUrl -match 'trello\.com/c/[^/]+/([^/?#]+)') {
            $raw = $Matches[1]
        } elseif ($RawUrl -match 'trello\.com/c/([^/?#]+)') {
            $raw = $Matches[1]
        } else {
            $raw = $RawUrl
        }
    }
    $clean = $raw.ToLowerInvariant()
    $clean = [regex]::Replace($clean, '[^a-z0-9-]+', '-')
    $clean = [regex]::Replace($clean, '-{2,}', '-').Trim('-')
    if ($MaxLen -gt 0 -and $clean.Length -gt $MaxLen) {
        $clean = $clean.Substring(0, $MaxLen).TrimEnd('-')
    }
    return $clean
}

function Resolve-BranchPrefix {
    param(
        [string]$ExplicitPrefix,
        [string]$RepoRoot
    )
    if ($ExplicitPrefix) {
        return ([regex]::Replace($ExplicitPrefix.ToLowerInvariant(), '[^a-z0-9._-]+', '')).Trim('/')
    }
    $cfgPath = Join-Path $env:USERPROFILE '.copilot\branch-config.json'
    if (Test-Path -LiteralPath $cfgPath -PathType Leaf) {
        try {
            $cfg = Get-Content -LiteralPath $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($cfg -and $cfg.prefix) {
                return ([regex]::Replace($cfg.prefix.ToString().ToLowerInvariant(), '[^a-z0-9._-]+', '')).Trim('/')
            }
        } catch {
            # Fall through if config JSON is malformed
        }
    }
    if ($env:DEV_ORCH_BRANCH_PREFIX) {
        return ([regex]::Replace($env:DEV_ORCH_BRANCH_PREFIX.ToLowerInvariant(), '[^a-z0-9._-]+', '')).Trim('/')
    }
    $gitUser = Invoke-Git -WorkingDir $RepoRoot -GitArgs @('config', 'user.name')
    if ($gitUser.ExitCode -eq 0 -and $gitUser.Text) {
        return ([regex]::Replace($gitUser.Text.ToLowerInvariant(), '[^a-z0-9]+', ''))
    }
    return ''
}

function Resolve-BaseBranch {
    param(
        [string]$RepoRoot,
        [string]$RequestedBase,
        [string]$FallbackBranch
    )
    if ($RequestedBase) {
        return $RequestedBase.Trim()
    }
    $sym = Invoke-Git -WorkingDir $RepoRoot -GitArgs @('symbolic-ref', '--short', 'refs/remotes/origin/HEAD')
    if ($sym.ExitCode -eq 0 -and $sym.Text -match '^origin/(.+)$') {
        return $Matches[1].Trim()
    }
    foreach ($cand in @('master', 'main', 'development')) {
        $refCheck = Invoke-Git -WorkingDir $RepoRoot -GitArgs @('show-ref', '--verify', '--quiet', "refs/remotes/origin/$cand")
        if ($refCheck.ExitCode -eq 0) { return $cand }
    }
    foreach ($cand in @('master', 'main', 'development')) {
        $refCheck = Invoke-Git -WorkingDir $RepoRoot -GitArgs @('show-ref', '--verify', '--quiet', "refs/heads/$cand")
        if ($refCheck.ExitCode -eq 0) { return $cand }
    }
    return $FallbackBranch
}

if (-not (Test-Path -LiteralPath $RepoPath -PathType Container)) {
    Emit-Result -Payload @{ status = 'error'; repoRoot = $RepoPath; targetBranch = ''; baseBranch = ''; message = "RepoPath not found: $RepoPath" } -ExitCode 1
}

$topRes = Invoke-Git -WorkingDir $RepoPath -GitArgs @('rev-parse', '--show-toplevel')
if ($topRes.ExitCode -ne 0 -or -not $topRes.Text) {
    Emit-Result -Payload @{ status = 'error'; repoRoot = $RepoPath; targetBranch = ''; baseBranch = ''; message = "Not a git repository: $RepoPath" } -ExitCode 1
}
$repoRoot = ($topRes.Lines[0] -replace '/', '\')

$cleanSlug = Resolve-CleanSlug -RawUrl $Url -ExplicitSlug $Slug -MaxLen $MaxSlugLength
if (-not $cleanSlug) {
    Emit-Result -Payload @{ status = 'error'; repoRoot = $repoRoot; targetBranch = ''; baseBranch = ''; message = "Could not extract a valid slug from: $Url" } -ExitCode 1
}

$cardNum = ''
if ($cleanSlug -match '^(\d+)-') {
    $cardNum = $Matches[1]
}

$resolvedPrefix = Resolve-BranchPrefix -ExplicitPrefix $Prefix -RepoRoot $repoRoot
$targetBranch = if ($resolvedPrefix) { "$resolvedPrefix/$cleanSlug" } else { $cleanSlug }

$headRes = Invoke-Git -WorkingDir $repoRoot -GitArgs @('rev-parse', '--abbrev-ref', 'HEAD')
$currentBranch = if ($headRes.ExitCode -eq 0) { $headRes.Text } else { '' }

$statusRes = Invoke-Git -WorkingDir $repoRoot -GitArgs @('status', '--porcelain')
$isDirty = ($statusRes.ExitCode -eq 0 -and $statusRes.Lines.Count -gt 0)

# Already on matching branch?
$prefixEsc = if ($resolvedPrefix) { "(?:$([regex]::Escape($resolvedPrefix))/)?" } else { '' }
$matchesCardNum = ($cardNum -and $currentBranch -match "^${prefixEsc}$([regex]::Escape($cardNum))-")
if ($currentBranch -eq $targetBranch -or $matchesCardNum) {
    Emit-Result -Payload @{
        status        = 'already_on_branch'
        repoRoot      = $repoRoot
        currentBranch = $currentBranch
        targetBranch  = $currentBranch
        baseBranch    = $BaseBranch
        prefix        = $resolvedPrefix
        slug          = $cleanSlug
        isDirty       = $isDirty
        dryRun        = [bool]$DryRun
        worktreePath  = ''
        message       = "Already on matching branch '$currentBranch'."
    } -ExitCode 0
}

$localExists = ((Invoke-Git -WorkingDir $repoRoot -GitArgs @('show-ref', '--verify', '--quiet', "refs/heads/$targetBranch")).ExitCode -eq 0)
$wtPath = "${repoRoot}.worktrees\${cleanSlug}"

if ($localExists) {
    if ($Worktree) {
        if (Test-Path -LiteralPath $wtPath -PathType Container) {
            Emit-Result -Payload @{
                status        = 'worktree_exists'
                repoRoot      = $repoRoot
                currentBranch = $currentBranch
                targetBranch  = $targetBranch
                baseBranch    = $BaseBranch
                prefix        = $resolvedPrefix
                slug          = $cleanSlug
                isDirty       = $isDirty
                dryRun        = [bool]$DryRun
                worktreePath  = $wtPath
                message       = "Worktree already exists at '$wtPath'."
            } -ExitCode 0
        }
        if (-not $DryRun) {
            New-Item -ItemType Directory -Force -Path (Split-Path -Parent $wtPath) | Out-Null
            $wtRes = Invoke-Git -WorkingDir $repoRoot -GitArgs @('worktree', 'add', $wtPath, $targetBranch)
            if ($wtRes.ExitCode -ne 0) {
                Emit-Result -Payload @{ status = 'error'; repoRoot = $repoRoot; targetBranch = $targetBranch; baseBranch = $BaseBranch; message = "git worktree add failed: $($wtRes.Text)" } -ExitCode 1
            }
        }
        Emit-Result -Payload @{
            status        = 'worktree_created'
            repoRoot      = $repoRoot
            currentBranch = $currentBranch
            targetBranch  = $targetBranch
            baseBranch    = $BaseBranch
            prefix        = $resolvedPrefix
            slug          = $cleanSlug
            isDirty       = $isDirty
            dryRun        = [bool]$DryRun
            worktreePath  = $wtPath
            message       = "Created worktree at '$wtPath' for existing branch '$targetBranch'."
        } -ExitCode 0
    }

    if ($isDirty) {
        Emit-Result -Payload @{
            status        = 'DIRTY_WORKTREE'
            repoRoot      = $repoRoot
            currentBranch = $currentBranch
            targetBranch  = $targetBranch
            baseBranch    = $BaseBranch
            prefix        = $resolvedPrefix
            slug          = $cleanSlug
            isDirty       = $true
            dryRun        = [bool]$DryRun
            worktreePath  = ''
            message       = "Working tree on '$currentBranch' has uncommitted changes. Commit/stash first or re-run with -Worktree."
        } -ExitCode 2
    }

    if (-not $DryRun) {
        $coRes = Invoke-Git -WorkingDir $repoRoot -GitArgs @('checkout', $targetBranch)
        if ($coRes.ExitCode -ne 0) {
            Emit-Result -Payload @{ status = 'error'; repoRoot = $repoRoot; targetBranch = $targetBranch; baseBranch = $BaseBranch; message = "git checkout failed: $($coRes.Text)" } -ExitCode 1
        }
    }
    Emit-Result -Payload @{
        status        = 'checked_out_existing'
        repoRoot      = $repoRoot
        currentBranch = $currentBranch
        targetBranch  = $targetBranch
        baseBranch    = $BaseBranch
        prefix        = $resolvedPrefix
        slug          = $cleanSlug
        isDirty       = $false
        dryRun        = [bool]$DryRun
        worktreePath  = ''
        message       = "Checked out existing local branch '$targetBranch'."
    } -ExitCode 0
}

# Create new branch from base
$resolvedBase = Resolve-BaseBranch -RepoRoot $repoRoot -RequestedBase $BaseBranch -FallbackBranch $currentBranch
$hasOrigin = ((Invoke-Git -WorkingDir $repoRoot -GitArgs @('remote', 'get-url', 'origin')).ExitCode -eq 0)

if ($hasOrigin -and -not $NoFetch -and -not $DryRun) {
    $null = Invoke-Git -WorkingDir $repoRoot -GitArgs @('fetch', 'origin', $resolvedBase)
}

$originBaseRefExists = ($hasOrigin -and ((Invoke-Git -WorkingDir $repoRoot -GitArgs @('show-ref', '--verify', '--quiet', "refs/remotes/origin/$resolvedBase")).ExitCode -eq 0))
$startPoint = if ($originBaseRefExists) { "origin/$resolvedBase" } else { $resolvedBase }

if ($Worktree) {
    if (Test-Path -LiteralPath $wtPath -PathType Container) {
        Emit-Result -Payload @{
            status        = 'worktree_exists'
            repoRoot      = $repoRoot
            currentBranch = $currentBranch
            targetBranch  = $targetBranch
            baseBranch    = $startPoint
            prefix        = $resolvedPrefix
            slug          = $cleanSlug
            isDirty       = $isDirty
            dryRun        = [bool]$DryRun
            worktreePath  = $wtPath
            message       = "Worktree path already exists at '$wtPath'."
        } -ExitCode 0
    }
    if (-not $DryRun) {
        New-Item -ItemType Directory -Force -Path (Split-Path -Parent $wtPath) | Out-Null
        $wtRes = Invoke-Git -WorkingDir $repoRoot -GitArgs @('worktree', 'add', '-b', $targetBranch, $wtPath, $startPoint)
        if ($wtRes.ExitCode -ne 0) {
            Emit-Result -Payload @{ status = 'error'; repoRoot = $repoRoot; targetBranch = $targetBranch; baseBranch = $startPoint; message = "git worktree add -b failed: $($wtRes.Text)" } -ExitCode 1
        }
    }
    Emit-Result -Payload @{
        status        = 'worktree_created'
        repoRoot      = $repoRoot
        currentBranch = $currentBranch
        targetBranch  = $targetBranch
        baseBranch    = $startPoint
        prefix        = $resolvedPrefix
        slug          = $cleanSlug
        isDirty       = $isDirty
        dryRun        = [bool]$DryRun
        worktreePath  = $wtPath
        message       = "Created worktree '$wtPath' on new branch '$targetBranch' from '$startPoint'."
    } -ExitCode 0
}

if ($isDirty) {
    Emit-Result -Payload @{
        status        = 'DIRTY_WORKTREE'
        repoRoot      = $repoRoot
        currentBranch = $currentBranch
        targetBranch  = $targetBranch
        baseBranch    = $startPoint
        prefix        = $resolvedPrefix
        slug          = $cleanSlug
        isDirty       = $true
        dryRun        = [bool]$DryRun
        worktreePath  = ''
        message       = "Working tree on '$currentBranch' has uncommitted changes. Commit/stash first or re-run with -Worktree."
    } -ExitCode 2
}

if (-not $DryRun) {
    $coRes = Invoke-Git -WorkingDir $repoRoot -GitArgs @('checkout', '-b', $targetBranch, $startPoint)
    if ($coRes.ExitCode -ne 0) {
        Emit-Result -Payload @{ status = 'error'; repoRoot = $repoRoot; targetBranch = $targetBranch; baseBranch = $startPoint; message = "git checkout -b failed: $($coRes.Text)" } -ExitCode 1
    }
}

Emit-Result -Payload @{
    status        = 'created_and_checked_out'
    repoRoot      = $repoRoot
    currentBranch = $currentBranch
    targetBranch  = $targetBranch
    baseBranch    = $startPoint
    prefix        = $resolvedPrefix
    slug          = $cleanSlug
    isDirty       = $false
    dryRun        = [bool]$DryRun
    worktreePath  = ''
    message       = "Created and checked out '$targetBranch' from '$startPoint'."
} -ExitCode 0
