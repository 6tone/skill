<#
.SYNOPSIS
  Install the shared AI skill pack into a project.

.DESCRIPTION
  Core (every tool):
    - skills/* is copied to <Target>/.agents/skills. Skills with the same name are
      replaced, so re-run this script to upgrade.
    - templates/AGENTS.md -> AGENTS.md and templates/glossary.md -> docs/glossary.md,
      only when they do not exist yet.
  Adapters (adapters/<tool>/install.txt) add what one AI tool needs: a second skills
  folder, an entry file, a permission rules file, reminders. Every adapter is applied
  unless -Tools names a subset.
  Project skills: docs/agent-skills/<name>/SKILL.md (committed with the project) is
  copied to every skills folder with a "generated copy" note; a name that clashes with
  a pack skill stops the install.
  Installed skill folders are copies: same-name skills are replaced, and folders that are
  in neither the pack nor docs/agent-skills are listed, never deleted. The project's own
  files (AGENTS.md, glossary, docs/agent-skills, adapter rules files) are never edited. Install reports when they are behind:
  a pack-template version mismatch in AGENTS.md, template rules missing from an
  adapter's rules file, and a missing required line.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File C:\path\to\skill-pack\install.ps1 -Target C:\path\to\project

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File C:\path\to\skill-pack\install.ps1 -Target . -Tools claude-code,antigravity
#>
# CmdletBinding makes a mistyped parameter (e.g. -Toolz) an error instead of being ignored
[CmdletBinding()]
param(
  [string]$Target = (Get-Location).Path,
  [string[]]$Tools
)

$ErrorActionPreference = 'Stop'
$Pack = $PSScriptRoot

# -Target "C:\proj\" reaches the script as C:\proj" (the backslash escapes the quote)
$Target = $Target.Trim().TrimEnd('"')
$Target = (Resolve-Path -LiteralPath $Target).Path.TrimEnd('\')

if ($Target -eq $Pack) {
  throw "Target is the skill pack itself. Run from the project root or pass -Target <project root>."
}

# Adapters to apply. With -File, "-Tools a,b" arrives as one string: split it.
$available = @(Get-ChildItem -LiteralPath (Join-Path $Pack 'adapters') -Directory | ForEach-Object { $_.Name })
if (-not $Tools) { $Tools = $available }
$Tools = @($Tools | ForEach-Object { $_ -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
foreach ($tool in $Tools) {
  if ($available -notcontains $tool) {
    throw "Unknown tool '$tool'. Available adapters: $($available -join ', ')"
  }
}

$skills = @(Get-ChildItem -LiteralPath (Join-Path $Pack 'skills') -Directory)
$packNames = @($skills | ForEach-Object { $_.Name })

# Returns the name in a SKILL.md frontmatter ("" when the key is missing), or $null when
# there is no closed frontmatter. BOM, CRLF and quotes do not matter.
function Get-FrontmatterName([string]$SkillFile) {
  $m = [regex]::Match([IO.File]::ReadAllText($SkillFile), '\A---[ \t]*\r?\n([\s\S]*?\r?\n)?---[ \t]*(\r?\n|\r?\z)')
  if (-not $m.Success) { return $null }
  $n = [regex]::Match($m.Groups[1].Value, '(?m)^name:[ \t]*([^\r\n]*?)[ \t]*\r?$')
  return ($n.Groups[1].Value -replace '^(["''])(.*)\1$', '$2')
}

# Project skills: docs/agent-skills/<name>/SKILL.md is the source (committed with the
# project); install copies them next to the pack skills and never edits the source.
$projectSkillDir = 'docs/agent-skills'
$projectSkills = @()
$projectRoot = Join-Path $Target $projectSkillDir
if (Test-Path -LiteralPath $projectRoot -PathType Container) {
  foreach ($item in @(Get-ChildItem -LiteralPath $projectRoot -Force)) {
    if (-not $item.PSIsContainer) {
      Write-Warning "$projectSkillDir/$($item.Name) is not a skill folder; skipped."
      continue
    }
    if (-not (Test-Path -LiteralPath (Join-Path $item.FullName 'SKILL.md') -PathType Leaf)) {
      Write-Warning "$projectSkillDir/$($item.Name) has no SKILL.md; skipped."
      continue
    }
    if ($packNames -contains $item.Name) {
      throw "$projectSkillDir/$($item.Name) has the same name as a pack skill. Rename it (project skills start with 'project-')."
    }
    if (-not $item.Name.StartsWith('project-')) {
      Write-Warning "$projectSkillDir/$($item.Name) does not start with 'project-'. Rename it so it can never clash with a pack skill."
    }
    # Without frontmatter there is nothing to compare: Add-CopyNote warns about that
    $fmName = Get-FrontmatterName (Join-Path $item.FullName 'SKILL.md')
    if ($null -ne $fmName -and $fmName -cne $item.Name) {
      Write-Warning "$projectSkillDir/$($item.Name)/SKILL.md has frontmatter name '$fmName'; it must equal the folder name '$($item.Name)' or tools may not load the skill."
    }
    $projectSkills += $item
  }
}
$projectNames = @($projectSkills | ForEach-Object { $_.Name })
$noFrontmatter = @()

# Marks an installed project skill as a copy, right after its frontmatter
function Add-CopyNote([string]$SkillFile, [string]$Name) {
  $bytes = [IO.File]::ReadAllBytes($SkillFile)
  $hasBom = $bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF
  $utf8 = New-Object System.Text.UTF8Encoding $hasBom
  $text = [IO.File]::ReadAllText($SkillFile, $utf8)
  $m = [regex]::Match($text, '\A---[ \t]*\r?\n([\s\S]*?\r?\n)?---[ \t]*(\r?\n|\r?\z)')
  if (-not $m.Success) {
    # Warn once, not once per skills folder
    if ($script:noFrontmatter -notcontains $Name) {
      Write-Warning "$projectSkillDir/$Name/SKILL.md has no frontmatter (name, description); copied without the copy note."
      $script:noFrontmatter += $Name
    }
    return
  }
  $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
  $head = $m.Value
  # Closing --- at the end of the file: finish its line before the note
  if ($head.EndsWith("`r")) { $head += "`n" } elseif (-not $head.EndsWith("`n")) { $head += $nl }
  $note = "<!-- Generated copy. Edit $projectSkillDir/$Name/SKILL.md and re-run install. -->"
  [IO.File]::WriteAllText($SkillFile, $head + $note + $nl + $text.Substring($m.Length), $utf8)
}

function Install-Skills([string]$RelDir) {
  $root = Join-Path $Target $RelDir
  New-Item -ItemType Directory -Force -Path $root | Out-Null
  foreach ($skill in @($skills) + @($projectSkills)) {
    $dest = Join-Path $root $skill.Name
    if (Test-Path -LiteralPath $dest) {
      Remove-Item -LiteralPath $dest -Recurse -Force
    }
    Copy-Item -LiteralPath $skill.FullName -Destination $dest -Recurse
  }
  foreach ($skill in $projectSkills) {
    Add-CopyNote (Join-Path (Join-Path $root $skill.Name) 'SKILL.md') $skill.Name
  }
  Write-Host "skills  -> $RelDir ($($skills.Count) pack, $($projectSkills.Count) project)"
  # Skills that are gone from the pack and from docs/agent-skills stay behind: list them, never delete
  foreach ($dir in @(Get-ChildItem -LiteralPath $root -Directory)) {
    if ($packNames -notcontains $dir.Name -and $projectNames -notcontains $dir.Name) {
      Write-Warning "$RelDir/$($dir.Name) is not in the pack or $projectSkillDir (removed, renamed, or added by hand). Delete it by hand, or move a project skill to $projectSkillDir."
    }
  }
}

# Returns $true when the destination already existed (and was left untouched)
function Copy-IfMissing([string]$From, [string]$RelTo) {
  $dest = Join-Path $Target $RelTo
  if (Test-Path -LiteralPath $dest) {
    Write-Host "skip    $RelTo (already exists)"
    return $true
  }
  New-Item -ItemType Directory -Force -Path (Split-Path $dest -Parent) | Out-Null
  Copy-Item -LiteralPath $From -Destination $dest
  Write-Host "added   $RelTo"
  return $false
}

# Rules files keep one quoted rule per line, e.g.   "Bash(git push*--force*)",
# A template "deny" rule must be in the project's deny list too: a rule the pack tightened
# (e.g. ask -> deny) is reported until the project moves it. Any other rule counts as present
# in any list, so a project may make it stricter on purpose.
function Show-MissingRules([string]$Template, [string]$ProjectFile, [string]$RelTo) {
  $have = [IO.File]::ReadAllText($ProjectFile)
  $deny = $null
  try { $deny = @((ConvertFrom-Json $have).permissions.deny) } catch { }
  $list = ''
  $missing = @()
  foreach ($line in [IO.File]::ReadAllLines($Template)) {
    if ($line -match '^\s*"(\w+)"\s*:\s*\[') { $list = $Matches[1]; continue }
    if ($line -match '^\s*"([^"]*\([^"]*\))"\s*,?\s*$') {
      $rule = $Matches[1]
      if ($list -eq 'deny' -and $null -ne $deny) {
        $present = $deny -ccontains $rule
      } else {
        $present = $have.Contains('"' + $rule + '"')
      }
      if (-not $present) { $missing += "  $list`t$rule" }
    }
  }
  if ($missing.Count -gt 0) {
    Write-Warning "$RelTo lacks $($missing.Count) rule(s) from the current template. Add the ones you want:"
    $missing | ForEach-Object { Write-Host $_ }
  }
}

function Get-TemplateVersion([string]$Path) {
  $m = Select-String -LiteralPath $Path -Pattern 'pack-template:\s*(v[0-9.]+)' | Select-Object -First 1
  if ($m) { return $m.Matches[0].Groups[1].Value }
  return $null
}

# Core: every tool
Install-Skills '.agents/skills'
$agentsExisted = Copy-IfMissing (Join-Path $Pack 'templates/AGENTS.md') 'AGENTS.md'
[void](Copy-IfMissing (Join-Path $Pack 'templates/glossary.md') 'docs/glossary.md')

# Adapters
$notes = @()
foreach ($tool in $Tools) {
  $dir = Join-Path $Pack "adapters/$tool"
  $manifest = Join-Path $dir 'install.txt'
  if (-not (Test-Path -LiteralPath $manifest)) { continue }
  Write-Host "adapter $tool"
  foreach ($raw in [IO.File]::ReadAllLines($manifest)) {
    $line = $raw.Trim()
    if (-not $line -or $line.StartsWith('#')) { continue }
    $parts = $line -split '\s+', 3
    $action = $parts[0]
    switch ($action) {
      'skills' {
        Install-Skills $parts[1]
      }
      'file' {
        [void](Copy-IfMissing (Join-Path $dir $parts[1]) $parts[2])
      }
      'rules' {
        if (Copy-IfMissing (Join-Path $dir $parts[1]) $parts[2]) {
          Show-MissingRules (Join-Path $dir $parts[1]) (Join-Path $Target $parts[2]) $parts[2]
        }
      }
      'require-line' {
        $file = Join-Path $Target $parts[1]
        $found = $false
        if (Test-Path -LiteralPath $file) {
          $found = @([IO.File]::ReadAllLines($file) | Where-Object { $_.StartsWith($parts[2]) }).Count -gt 0
        }
        if (-not $found) {
          Write-Warning "$($parts[1]) has no line starting with '$($parts[2])'. The $tool adapter needs it."
        }
      }
      'note' {
        $notes += "[$tool] " + $line.Substring(4).Trim()
      }
      default {
        throw "Unknown action '$action' in $manifest"
      }
    }
  }
}

# Existing AGENTS.md: compare the template version marker
if ($agentsExisted) {
  $packVer = Get-TemplateVersion (Join-Path $Pack 'templates/AGENTS.md')
  $projVer = Get-TemplateVersion (Join-Path $Target 'AGENTS.md')
  if ($projVer -ne $packVer) {
    $shown = if ($projVer) { $projVer } else { 'unknown (no pack-template marker)' }
    Write-Warning "AGENTS.md was made from template $shown; the pack template is $packVer. Read README -> Version History, merge the new rules by hand, then update the pack-template marker."
  }
}

Write-Host ''
foreach ($n in $notes) { Write-Host "Note: $n" }
Write-Host 'Next: fill in the [placeholders] in AGENTS.md and docs/glossary.md.'
