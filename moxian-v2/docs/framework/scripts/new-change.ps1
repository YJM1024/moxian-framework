<#
.SYNOPSIS
    为新需求初始化变更目录。

.DESCRIPTION
    在 specs/changes/<CHG-ID>/ 下建立变更目录与空的 tasks/ 子目录；传入 -NewDomain 时
    同时建立 specs/contract/<域代码>/ 目录。默认不生成任何文档，传入 -WithRequirement 时
    只按 templates/artifacts/requirement.md 生成需求骨架。
    其余文件由各角色在轮到自己时按 docs/framework/templates/ 下对应模板自行创建。
    模板位置按脚本自身位置解析，与当前工作目录无关。

.PARAMETER ChangeId
    变更号，格式 CHG-<域代码>-<三位序号>，例如 CHG-ORDER-001；域代码只用大写字母。

.PARAMETER NewDomain
    同时建立 specs/contract/<域代码>/ 目录，不预建六份长期 spec。

.PARAMETER ProjectRoot
    项目根目录，默认当前目录。脚本只在它下面读写。

.PARAMETER WithRequirement
    只为需求方生成 requirement.md 骨架，内容来自 templates/artifacts/requirement.md，
    替换变更号、域代码与当天日期；默认关闭。

.PARAMETER WhatIf
    只打印将创建的目录与文件，不写任何文件。

.EXAMPLE
    pwsh -NoProfile -File .\docs\framework\scripts\new-change.ps1 -ChangeId CHG-ORDER-001

.EXAMPLE
    pwsh -NoProfile -File .\docs\framework\scripts\new-change.ps1 -ChangeId CHG-PAY-002 -NewDomain -ProjectRoot D:\work\shop

.EXAMPLE
    pwsh -NoProfile -File .\docs\framework\scripts\new-change.ps1 -ChangeId CHG-AUTH-003 -WithRequirement -WhatIf

.NOTES
    退出码：0 成功；2 用法错误（参数不合法、项目根或模板缺失）；3 目标目录已存在；1 创建失败。
    不覆盖、不合并；创建失败时把本次已建目录移到 <ProjectRoot>\.tmp\new-change-failed-<时间戳>\，不删除。
#>

param(
    [Parameter(Mandatory)]
    [string]$ChangeId,

    [switch]$NewDomain,

    [string]$ProjectRoot = (Get-Location).Path,

    [switch]$WithRequirement,

    [switch]$WhatIf
)

$ErrorActionPreference = 'Stop'

function Fail {
    param(
        [int]$Code,
        [string[]]$Message
    )
    foreach ($line in $Message) { [Console]::Error.WriteLine($line) }
    exit $Code
}

function Convert-TemplateContent {
    param(
        [Parameter(Mandatory)][string]$Text,
        [Parameter(Mandatory)][string]$ChangeId,
        [Parameter(Mandatory)][string]$Domain,
        [Parameter(Mandatory)][string]$Today
    )

    $normalized = $Text.Replace("`r`n", "`n")
    $endsWithNewline = $normalized.EndsWith("`n")
    if ($endsWithNewline) {
        $normalized = $normalized.Substring(0, $normalized.Length - 1)
    }

    $lines = [System.Collections.Generic.List[string]]::new()
    if ($normalized.Length -gt 0) {
        foreach ($line in ($normalized -split "`n")) { $lines.Add($line) }
    }

    # 删除模板顶部的说明行；它前后各有一个空行时，连同其中一个空行删掉，避免留下连续空行。
    $hintIndex = -1
    for ($i = 0; $i -lt [Math]::Min($lines.Count, 10); $i++) {
        if ($lines[$i].TrimStart().StartsWith('> 模板：')) {
            $hintIndex = $i
            break
        }
    }
    if ($hintIndex -ge 0) {
        $hasPrevBlank = $hintIndex -gt 0 -and $lines[$hintIndex - 1] -eq ''
        $hasNextBlank = $hintIndex -lt ($lines.Count - 1) -and $lines[$hintIndex + 1] -eq ''
        if ($hasPrevBlank -and $hasNextBlank) {
            $lines.RemoveAt($hintIndex + 1)
            $lines.RemoveAt($hintIndex)
        } else {
            $lines.RemoveAt($hintIndex)
        }
    }

    $result = $lines -join "`n"
    if ($endsWithNewline) { $result += "`n" }

    $result = $result.Replace('<CHG-域代码-三位序号>', $ChangeId)
    $result = $result.Replace('<CHG-域代码-001>', $ChangeId)
    $result = $result.Replace('<CHG-ID>', $ChangeId)
    $result = $result.Replace('<域代码>', $Domain)
    $result = $result.Replace('<YYYY-MM-DD>', $Today)

    return $result
}

function Move-CreatedTree {
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)][string]$DestParent
    )
    if (-not (Test-Path -LiteralPath $Source)) { return }
    if (-not (Test-Path -LiteralPath $DestParent -PathType Container)) {
        New-Item -ItemType Directory -Path $DestParent -Force -ErrorAction Stop | Out-Null
    }
    Move-Item -LiteralPath $Source -Destination $DestParent -ErrorAction Stop
}

if ($ChangeId -cnotmatch '^CHG-([A-Z]+)-([0-9]{3})$') {
    Fail -Code 2 -Message @(
        "变更号不合法：$ChangeId",
        '格式应为 CHG-<域代码>-<三位序号>，域代码只用大写字母，例如 CHG-ORDER-001。'
    )
}
$domain = $Matches[1]

if ([string]::IsNullOrWhiteSpace($ProjectRoot) -or -not (Test-Path -LiteralPath $ProjectRoot -PathType Container)) {
    Fail -Code 2 -Message @("项目根不存在或不是目录：$ProjectRoot")
}
$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).ProviderPath

$specsRoot = Join-Path $ProjectRoot 'specs'
$changesRoot = Join-Path $specsRoot 'changes'
$changeDir = Join-Path $changesRoot $ChangeId
$tasksDir = Join-Path $changeDir 'tasks'
$contractRoot = Join-Path $specsRoot 'contract'
$domainDir = Join-Path $contractRoot $domain

$requirementSource = $null
$requirementTarget = $null
$requirementContent = $null
if ($WithRequirement) {
    if ([string]::IsNullOrEmpty($PSScriptRoot)) {
        Fail -Code 2 -Message @('无法确定脚本位置，请用 -File 方式运行脚本。')
    }
    $templateRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\templates'))
    $requirementSource = Join-Path $templateRoot 'artifacts\requirement.md'
    if (-not (Test-Path -LiteralPath $requirementSource -PathType Leaf)) {
        Fail -Code 2 -Message @("需求模板缺失：$requirementSource")
    }
    $requirementTarget = Join-Path $changeDir 'requirement.md'
    try {
        $text = [System.IO.File]::ReadAllText($requirementSource, [System.Text.Encoding]::UTF8)
        $requirementContent = Convert-TemplateContent -Text $text -ChangeId $ChangeId -Domain $domain -Today (Get-Date -Format 'yyyy-MM-dd')
    } catch {
        Fail -Code 2 -Message @("读取或处理需求模板失败：$($_.Exception.Message)")
    }
}

if (-not $WhatIf) {
    $conflicts = [System.Collections.Generic.List[string]]::new()
    foreach ($path in @($specsRoot, $changesRoot)) {
        if (Test-Path -LiteralPath $path -PathType Leaf) {
            $conflicts.Add("路径已被文件占用：$path")
        }
    }
    if (Test-Path -LiteralPath $changeDir) {
        $conflicts.Add("变更目录已存在：$changeDir")
    }
    if ($NewDomain) {
        if (Test-Path -LiteralPath $contractRoot -PathType Leaf) {
            $conflicts.Add("路径已被文件占用：$contractRoot")
        }
        if (Test-Path -LiteralPath $domainDir) {
            $conflicts.Add("域目录已存在：$domainDir")
        }
    }
    if ($WithRequirement -and (Test-Path -LiteralPath $requirementTarget)) {
        $conflicts.Add("目标文件已存在：$requirementTarget")
    }
    if ($conflicts.Count -gt 0) {
        [Console]::Error.WriteLine('目标已存在，未做任何修改：')
        foreach ($conflict in $conflicts) { [Console]::Error.WriteLine('  ' + $conflict) }
        [Console]::Error.WriteLine('退出码 3。')
        exit 3
    }
}

$dirsToCreate = [System.Collections.Generic.List[string]]::new()
foreach ($dir in @($specsRoot, $changesRoot, $changeDir, $tasksDir)) {
    $dirsToCreate.Add($dir)
}
if ($NewDomain) {
    $dirsToCreate.Add($contractRoot)
    $dirsToCreate.Add($domainDir)
}

if ($WhatIf) {
    Write-Output "变更号：$ChangeId（域代码 $domain）"
    Write-Output "项目根：$ProjectRoot"
    foreach ($dir in $dirsToCreate) { Write-Output "[目录] $dir" }
    if ($WithRequirement) {
        Write-Output "[文件] $requirementTarget"
        Write-Output "[模板] $requirementSource"
    }
    $fileCount = if ($WithRequirement) { 1 } else { 0 }
    Write-Output ("合计 {0} 个目录、{1} 个文件（-WhatIf，未写入磁盘）。" -f $dirsToCreate.Count, $fileCount)
    exit 0
}

$createdDirs = [System.Collections.Generic.List[string]]::new()
try {
    foreach ($dir in $dirsToCreate) {
        if (-not (Test-Path -LiteralPath $dir -PathType Container)) {
            if (Test-Path -LiteralPath $dir) { throw "路径已存在且不是目录：$dir" }
            New-Item -ItemType Directory -Path $dir -ErrorAction Stop | Out-Null
            $createdDirs.Add($dir)
        }
    }
    if ($WithRequirement) {
        [System.IO.File]::WriteAllText($requirementTarget, $requirementContent, [System.Text.UTF8Encoding]::new($false))
    }
} catch {
    [Console]::Error.WriteLine("创建失败：$($_.Exception.Message)")
    if ($createdDirs.Count -gt 0) {
        try {
            $stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
            $tmpRoot = Join-Path $ProjectRoot '.tmp'
            $quarantine = Join-Path $tmpRoot "new-change-failed-$stamp"
            $suffix = 1
            while (Test-Path -LiteralPath $quarantine) {
                $suffix++
                $quarantine = Join-Path $tmpRoot "new-change-failed-$stamp-$suffix"
            }

            if ($createdDirs -contains $specsRoot) {
                Move-CreatedTree -Source $specsRoot -DestParent $quarantine
            } else {
                if ($createdDirs -contains $changesRoot) {
                    Move-CreatedTree -Source $changesRoot -DestParent (Join-Path $quarantine 'specs')
                } elseif (Test-Path -LiteralPath $changeDir) {
                    Move-CreatedTree -Source $changeDir -DestParent (Join-Path $quarantine 'specs\changes')
                }
                if ($NewDomain) {
                    if ($createdDirs -contains $contractRoot) {
                        Move-CreatedTree -Source $contractRoot -DestParent (Join-Path $quarantine 'specs')
                    } elseif (Test-Path -LiteralPath $domainDir) {
                        Move-CreatedTree -Source $domainDir -DestParent (Join-Path $quarantine 'specs\contract')
                    }
                }
            }

            if (Test-Path -LiteralPath $quarantine) {
                [Console]::Error.WriteLine("已把本次已建目录移到：$quarantine")
            }
        } catch {
            [Console]::Error.WriteLine("清理失败，未删除任何内容：$($_.Exception.Message)")
        }
    }
    exit 1
}

Write-Output '已创建：'
foreach ($dir in $createdDirs) { Write-Output "  [目录] $dir" }
if ($WithRequirement) { Write-Output "  [文件] $requirementTarget" }
Write-Output '提示：各角色按 templates/change/、templates/artifacts/ 下对应模板自行创建文件。'

exit 0

#requires -Version 7.0
