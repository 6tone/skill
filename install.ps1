<#
.SYNOPSIS
  Install the shared AI skill pack into a project for Claude Code and Antigravity.

.DESCRIPTION
  - Pack-owned: skills/* is copied to <Target>/.claude/skills and <Target>/.agents/skills.
    Skills with the same name are replaced, so re-run this script to upgrade.
  - Project-owned: AGENTS.md, CLAUDE.md, docs/glossary.md and .claude/settings.json are
    copied from templates/ only when they do not exist yet. They are never overwritten.
    When they already exist, install reports what the current templates add:
    a pack-template version mismatch in AGENTS.md, and template permission rules
    missing from .claude/settings.json.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File C:\path\to\skill-pack\install.ps1 -Target C:\path\to\project
#>
param(
  [string]$Target = (Get-Location).Path
)

$ErrorActionPreference = 'Stop'
$Pack = $PSScriptRoot
$Target = (Resolve-Path -LiteralPath $Target).Path

if ($Target -eq $Pack) {
  throw "Target is the skill pack itself. Run from the project root or pass -Target <project root>."
}

# Pack-owned skills: replace on every install
$skills = Get-ChildItem -LiteralPath (Join-Path $Pack 'skills') -Directory
$skillRoots = @(
  (Join-Path $Target '.claude\skills'),
  (Join-Path $Target '.agents\skills')
)

foreach ($root in $skillRoots) {
  New-Item -ItemType Directory -Force -Path $root | Out-Null
  foreach ($skill in $skills) {
    $dest = Join-Path $root $skill.Name
    if (Test-Path -LiteralPath $dest) {
      Remove-Item -LiteralPath $dest -Recurse -Force
    }
    Copy-Item -LiteralPath $skill.FullName -Destination $dest -Recurse
  }
  Write-Host "skills  -> $root ($($skills.Count) skills)"
}

# Project-owned files: copy only when missing
$templates = @(
  @{ From = 'AGENTS.md';            To = 'AGENTS.md' },
  @{ From = 'CLAUDE.md';            To = 'CLAUDE.md' },
  @{ From = 'glossary.md';          To = 'docs\glossary.md' },
  @{ From = 'claude-settings.json'; To = '.claude\settings.json' }
)

$existing = @()
foreach ($t in $templates) {
  $dest = Join-Path $Target $t.To
  if (Test-Path -LiteralPath $dest) {
    Write-Host "skip    $($t.To) (already exists)"
    $existing += $t.To
    continue
  }
  New-Item -ItemType Directory -Force -Path (Split-Path $dest -Parent) | Out-Null
  Copy-Item -LiteralPath (Join-Path $Pack "templates\$($t.From)") -Destination $dest
  Write-Host "added   $($t.To)"
}

# Claude Code reads CLAUDE.md instead of AGENTS.md when a CLAUDE.md exists
$claudeMd = Join-Path $Target 'CLAUDE.md'
if (-not (Select-String -LiteralPath $claudeMd -Pattern '^@AGENTS\.md' -Quiet)) {
  Write-Warning "CLAUDE.md does not import AGENTS.md. Add a line '@AGENTS.md' or Claude Code will not load the shared rules."
}

# Existing project-owned files: report what the current templates add (never edit them)
function Get-TemplateVersion([string]$Path) {
  $m = Select-String -LiteralPath $Path -Pattern 'pack-template:\s*(v[0-9.]+)' | Select-Object -First 1
  if ($m) { return $m.Matches[0].Groups[1].Value }
  return $null
}

if ($existing -contains 'AGENTS.md') {
  $packVer = Get-TemplateVersion (Join-Path $Pack 'templates\AGENTS.md')
  $projVer = Get-TemplateVersion (Join-Path $Target 'AGENTS.md')
  if ($projVer -ne $packVer) {
    $shown = if ($projVer) { $projVer } else { 'unknown (no pack-template marker)' }
    Write-Warning "AGENTS.md was made from template $shown; the pack template is $packVer. Read README -> Version History, merge the new rules by hand, then update the pack-template marker."
  }
}

if ($existing -contains '.claude\settings.json') {
  $tpl = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $Pack 'templates\claude-settings.json') | ConvertFrom-Json
  $proj = $null
  try {
    $proj = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $Target '.claude\settings.json') | ConvertFrom-Json
  } catch {
    Write-Warning ".claude/settings.json is not valid JSON, so it cannot be compared with the template."
  }
  if ($proj) {
    # A rule counts as present in any list: a project may have moved it on purpose
    $have = @()
    foreach ($list in 'allow', 'deny', 'ask') {
      if ($proj.permissions.$list) { $have += $proj.permissions.$list }
    }
    $missing = @(foreach ($list in 'allow', 'deny', 'ask') {
      foreach ($rule in $tpl.permissions.$list) {
        if ($have -cnotcontains $rule) { "  $list`t$rule" }
      }
    })
    if ($missing.Count -gt 0) {
      Write-Warning ".claude/settings.json lacks $($missing.Count) rule(s) from the current template. Add the ones you want:"
      $missing | ForEach-Object { Write-Host $_ }
    }
  }
}

Write-Host ''
Write-Host 'Next: fill in the [placeholders] in AGENTS.md and docs/glossary.md.'
