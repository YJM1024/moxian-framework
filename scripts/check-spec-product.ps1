# check-spec-product.ps1
# 产品 spec（product.md）统一机械检查器。
# 运行环境：Windows PowerShell 5.1
# 用法：
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File check-spec-product.ps1 `
#     -SpecPath <product.md> -RequirementPath <requirement.md> `
#     -TemplatePath <模板 product.md> -LogPath <日志> `
#     [-ChangeDir <变更目录>] [-TmpDir <.tmp/CHG-ID 目录>] `
#     [-ExpectedRequirementSha256 <64 位哈希>] [-AcPrefix <AC 前缀>] `
#     [-Stage product|full] [-ExpectedAcCount <N>]
# 只读输入文件，只写 -LogPath；不修改任何输入文件。

param(
    [string]$SpecPath = '',
    [string]$RequirementPath = '',
    [string]$TemplatePath = '',
    [string]$LogPath = '',
    [string]$ChangeDir = '',
    [string]$TmpDir = '',
    [string]$ExpectedRequirementSha256 = '',
    [string]$AcPrefix = '',
    [string]$Stage = 'full',
    [int]$ExpectedAcCount = 0
)

$ErrorActionPreference = 'Stop'

try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {
}
try {
    $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {
}

$script:Checks = New-Object System.Collections.ArrayList
$script:InvocationLine = ''
try {
    $script:InvocationLine = [string]$MyInvocation.Line
} catch {
}

function New-Result {
    param([string]$Verdict, [string]$LineText, [string]$Detail)
    return [pscustomobject]@{
        Verdict  = $Verdict
        LineText = $LineText
        Detail   = $Detail
    }
}

function Add-Check {
    param([string]$Id, [string]$MRef, [string]$Name, [string]$Verdict, [string]$LineText, [string]$Detail)
    [void]$script:Checks.Add([pscustomobject]@{
        Id       = $Id
        MRef     = $MRef
        Name     = $Name
        Verdict  = $Verdict
        LineText = $LineText
        Detail   = $Detail
    })
}

function Add-CheckFromScript {
    param([string]$Id, [string]$MRef, [string]$Name, [scriptblock]$Body)
    try {
        $r = & $Body
        if ($null -eq $r) {
            Add-Check $Id $MRef $Name '不通过' '行 —' '检查没有返回结果'
            return
        }
        Add-Check $Id $MRef $Name ([string]$r.Verdict) ([string]$r.LineText) ([string]$r.Detail)
    } catch {
        Add-Check $Id $MRef $Name '不通过' '行 —' ('检查异常：' + $_.Exception.Message)
    }
}

function BoolText {
    param([bool]$Value)
    if ($Value) { return '是' }
    return '否'
}

function Get-AbsolutePath {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    try {
        if ([System.IO.Path]::IsPathRooted($Path)) {
            return [System.IO.Path]::GetFullPath($Path)
        }
        return [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Path))
    } catch {
        return $Path
    }
}

function Normalize-PathForCompare {
    param([string]$Path)
    if ([string]::IsNullOrWhiteSpace($Path)) { return '' }
    $full = $Path
    try { $full = [System.IO.Path]::GetFullPath($Path) } catch { }
    return $full.TrimEnd([char[]]@('\', '/')).ToLowerInvariant()
}

function Quote-CommandArg {
    param([string]$Value)
    if ($null -eq $Value) { $Value = '' }
    return "'" + ($Value -replace "'", "''") + "'"
}

function Read-TextInfo {
    param([string]$Path)
    $info = [pscustomobject]@{
        Ok           = $false
        Text         = ''
        Bytes        = 0
        HasUtf8Bom   = $false
        HasUtf16Bom  = $false
        ValidUtf8    = $false
        HasCr        = $false
        Error        = ''
        Path         = $Path
    }
    try {
        if ([string]::IsNullOrWhiteSpace($Path)) {
            $info.Error = '路径为空'
            return $info
        }
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
            $info.Error = '文件不存在'
            return $info
        }
        $bytes = [System.IO.File]::ReadAllBytes($Path)
        $info.Bytes = $bytes.Length
        $info.HasUtf8Bom = ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)
        $info.HasUtf16Bom = ($bytes.Length -ge 2 -and (($bytes[0] -eq 0xFF -and $bytes[1] -eq 0xFE) -or ($bytes[0] -eq 0xFE -and $bytes[1] -eq 0xFF)))
        $strict = New-Object System.Text.UTF8Encoding($false, $true)
        $text = ''
        try {
            $text = $strict.GetString($bytes)
            $info.ValidUtf8 = $true
        } catch {
            $text = [System.Text.Encoding]::UTF8.GetString($bytes)
            $info.Error = '不是合法 UTF-8'
        }
        $info.HasCr = $text.Contains("`r")
        if ($info.HasUtf8Bom -and $text.Length -gt 0 -and [int][char]$text[0] -eq 0xFEFF) {
            $text = $text.Substring(1)
        }
        $info.Text = $text
        $info.Ok = $true
    } catch {
        $info.Error = $_.Exception.Message
    }
    return $info
}

function Split-Lines {
    param([string]$Text)
    return @([regex]::Split($Text, '\r\n|\n|\r'))
}

function Get-HeadingInfo {
    param([string]$Line)
    $m = [regex]::Match($Line, '^(#{1,6})[ \t]+(.*?)[ \t]*$')
    if (-not $m.Success) { return $null }
    return [pscustomobject]@{
        Level = $m.Groups[1].Value.Length
        Text  = $m.Groups[2].Value.Trim()
    }
}

function Get-SectionRange {
    param([string[]]$Lines, [string]$Text, [int]$Level, [bool]$Contains = $false)
    $start = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $h = Get-HeadingInfo $Lines[$i]
        if ($null -eq $h) { continue }
        if ($h.Level -ne $Level) { continue }
        $isMatch = $false
        if ($Contains) { $isMatch = $h.Text.Contains($Text) } else { $isMatch = ($h.Text -eq $Text) }
        if ($isMatch) {
            $start = $i
            break
        }
    }
    if ($start -lt 0) { return $null }
    $end = $Lines.Count
    for ($j = $start + 1; $j -lt $Lines.Count; $j++) {
        $h2 = Get-HeadingInfo $Lines[$j]
        if ($null -ne $h2 -and $h2.Level -le $Level) {
            $end = $j
            break
        }
    }
    return [pscustomobject]@{
        Start = $start
        End   = $end
    }
}

function Get-FirstContentLine {
    param([string[]]$Lines, [int]$Start, [int]$End)
    for ($i = $Start + 1; $i -lt $End; $i++) {
        if ($Lines[$i].Trim() -ne '') { return $i }
    }
    return -1
}

function Split-TableRow {
    param([string]$Line)
    $text = $Line.Trim()
    if ($text.StartsWith('|')) { $text = $text.Substring(1) }
    if ($text.EndsWith('|')) { $text = $text.Substring(0, $text.Length - 1) }
    $cells = New-Object System.Collections.ArrayList
    $cell = ''
    $inCode = $false
    for ($i = 0; $i -lt $text.Length; $i++) {
        $ch = $text[$i]
        if ($ch -eq [char]'`') {
            $inCode = -not $inCode
        }
        if ($ch -eq [char]'|' -and -not $inCode) {
            [void]$cells.Add($cell.Trim())
            $cell = ''
        } else {
            $cell += $ch
        }
    }
    [void]$cells.Add($cell.Trim())
    return ,$cells
}

function Get-AcBlocks {
    param([string[]]$Lines, [string]$Prefix)
    $blocks = New-Object System.Collections.ArrayList
    if ([string]::IsNullOrWhiteSpace($Prefix)) { return }
    $headingIndexes = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $h = Get-HeadingInfo $Lines[$i]
        if ($null -eq $h) { continue }
        if ($h.Level -lt 3 -or $h.Level -gt 6) { continue }
        $m = [regex]::Match($h.Text, '^(' + [regex]::Escape($Prefix) + '-\d{2})(?:[ \t]+(.*))?$')
        if (-not $m.Success) { continue }
        [void]$headingIndexes.Add([pscustomobject]@{
            Index = $i
            Level = $h.Level
            Id    = $m.Groups[1].Value
            Title = [string]$m.Groups[2].Value
        })
    }
    for ($k = 0; $k -lt $headingIndexes.Count; $k++) {
        $head = $headingIndexes[$k]
        $end = $Lines.Count
        for ($j = $head.Index + 1; $j -lt $Lines.Count; $j++) {
            $h2 = Get-HeadingInfo $Lines[$j]
            if ($null -ne $h2 -and $h2.Level -le $head.Level) {
                $end = $j
                break
            }
        }
        [void]$blocks.Add([pscustomobject]@{
            Index = $head.Index
            End   = $end
            Level = $head.Level
            Id    = $head.Id
            Title = $head.Title
            Line  = $head.Index + 1
        })
    }
    return $blocks
}

function Get-AcSegments {
    param([string[]]$Lines, [object]$Block)
    $segments = New-Object System.Collections.ArrayList
    for ($i = $Block.Index + 1; $i -lt $Block.End; $i++) {
        $m = [regex]::Match($Lines[$i], '^\s*(?:[-*]\s*)?(?:\*\*)?(Trigger|Observe|Criterion|Script|Owner)(?:\*\*)?\s*[：:]\s*(.*)$')
        if (-not $m.Success) { continue }
        [void]$segments.Add([pscustomobject]@{
            Name    = $m.Groups[1].Value
            Content = $m.Groups[2].Value.Trim()
            Line    = $i + 1
        })
    }
    return $segments
}

function Get-DetectedAcPrefix {
    param([string[]]$Lines)
    $counts = @{}
    $order = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $h = Get-HeadingInfo $Lines[$i]
        if ($null -eq $h) { continue }
        if ($h.Level -lt 3 -or $h.Level -gt 6) { continue }
        $m = [regex]::Match($h.Text, '^(AC-[A-Za-z0-9][A-Za-z0-9.\-]*-\d{2})(?:[ \t]+|$)')
        if (-not $m.Success) { continue }
        $id = $m.Groups[1].Value
        $stem = $id.Substring(0, $id.Length - 3)
        if (-not $counts.ContainsKey($stem)) {
            $counts[$stem] = 0
            [void]$order.Add($stem)
        }
        $counts[$stem] = [int]$counts[$stem] + 1
    }
    if ($counts.Count -eq 0) {
        $text = ($Lines -join "`n")
        $matches = [regex]::Matches($text, 'AC-[A-Za-z0-9][A-Za-z0-9.\-]*-\d{2}(?!\d)')
        foreach ($m in $matches) {
            $id = $m.Value
            $stem = $id.Substring(0, $id.Length - 3)
            if (-not $counts.ContainsKey($stem)) {
                $counts[$stem] = 0
                [void]$order.Add($stem)
            }
            $counts[$stem] = [int]$counts[$stem] + 1
        }
    }
    if ($counts.Count -eq 0) { return '' }
    $best = ''
    $bestCount = -1
    $tie = $false
    foreach ($stem in $order) {
        $count = [int]$counts[$stem]
        if ($count -gt $bestCount) {
            $best = $stem
            $bestCount = $count
            $tie = $false
        } elseif ($count -eq $bestCount) {
            $tie = $true
        }
    }
    if ($tie) { return '' }
    return $best
}

function Resolve-AcPrefix {
    param([string]$Raw, [string]$SpecPath, [string[]]$Lines)
    $detected = Get-DetectedAcPrefix $Lines
    $explicit = -not [string]::IsNullOrWhiteSpace($Raw)
    $candidate = ''
    $source = ''
    if ($explicit) {
        $candidate = $Raw.Trim()
        $source = '参数'
    } else {
        $dirName = ''
        if (-not [string]::IsNullOrWhiteSpace($SpecPath)) {
            $dir = [System.IO.Path]::GetDirectoryName($SpecPath)
            if (-not [string]::IsNullOrWhiteSpace($dir)) {
                $dirName = [System.IO.Path]::GetFileName($dir)
            }
        }
        if (-not [string]::IsNullOrWhiteSpace($dirName)) {
            $dirName = $dirName.Trim()
            if ($dirName -match '^AC-[A-Za-z0-9][A-Za-z0-9.\-]*$') {
                $candidate = $dirName
                $source = '目录名'
            } elseif ($dirName -match '^CHG-[A-Za-z0-9][A-Za-z0-9.\-]*$') {
                $candidate = 'AC-' + $dirName
                $source = '目录名'
            }
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($candidate)) {
        $candidate = $candidate.Trim().TrimEnd('-')
        if (-not $candidate.ToUpperInvariant().StartsWith('AC-')) {
            $candidate = 'AC-' + $candidate
        }
        if ($explicit) {
            return [pscustomobject]@{ Prefix = $candidate; Source = $source; Detected = $detected }
        }
        $candidateOk = $false
        if ([string]::IsNullOrWhiteSpace($detected)) {
            $candidateOk = $true
        } elseif ($candidate -eq $detected) {
            $candidateOk = $true
        }
        if ($candidateOk) {
            return [pscustomobject]@{ Prefix = $candidate; Source = $source; Detected = $detected }
        }
    }
    if (-not [string]::IsNullOrWhiteSpace($detected)) {
        return [pscustomobject]@{ Prefix = $detected; Source = '自动识别'; Detected = $detected }
    }
    return [pscustomobject]@{ Prefix = ''; Source = '无法识别'; Detected = $detected }
}

function Get-RequirementTableInfo {
    param([string[]]$Lines)
    $info = [pscustomobject]@{
        Section        = $null
        HeaderIndex    = -1
        HeaderCells    = @()
        DataRows       = @()
        ColumnCount    = 0
        ColumnMismatch = @()
        CellIndex      = -1
        Problems       = @()
    }
    $problems = New-Object System.Collections.ArrayList
    $section = Get-SectionRange $Lines '需求点清单' 3 $true
    if ($null -eq $section) {
        [void]$problems.Add('未找到三级标题「需求点清单」')
        $info.Problems = @($problems)
        return $info
    }
    $info.Section = $section
    $headerIndex = -1
    $separatorSeen = $false
    $columnCount = -1
    $rows = New-Object System.Collections.ArrayList
    $mismatches = New-Object System.Collections.ArrayList
    for ($i = $section.Start + 1; $i -lt $section.End; $i++) {
        $trimmed = $Lines[$i].Trim()
        if ($trimmed -eq '') { continue }
        if (-not $trimmed.StartsWith('|')) {
            if ($headerIndex -ge 0 -and $separatorSeen) { break }
            continue
        }
        $cells = Split-TableRow $Lines[$i]
        if ($headerIndex -lt 0) {
            $isHeader = $false
            foreach ($c in $cells) {
                if (([string]$c).Contains('需求点编号')) { $isHeader = $true }
            }
            if ($isHeader) {
                $headerIndex = $i
                $columnCount = $cells.Count
                $info.HeaderIndex = $i
                $info.HeaderCells = $cells
                for ($k = 0; $k -lt $cells.Count; $k++) {
                    if (([string]$cells[$k]).Contains('验收标准')) { $info.CellIndex = $k }
                }
                if ($info.CellIndex -lt 0) { $info.CellIndex = $cells.Count - 1 }
            }
            continue
        }
        $isSeparator = $true
        foreach ($c in $cells) {
            if (([string]$c).Trim() -notmatch '^:?-{3,}:?$') {
                $isSeparator = $false
                break
            }
        }
        if ($isSeparator) {
            $separatorSeen = $true
            continue
        }
        if ($cells.Count -ne $columnCount) {
            [void]$mismatches.Add($i + 1)
        }
        [void]$rows.Add([pscustomobject]@{
            Index = $i
            Cells = $cells
        })
    }
    $info.DataRows = @($rows)
    $info.ColumnCount = $columnCount
    $info.ColumnMismatch = @($mismatches)
    if ($headerIndex -lt 0) { [void]$problems.Add('未找到含「需求点编号」的表头') }
    if (-not $separatorSeen) { [void]$problems.Add('表头下缺分隔行') }
    $info.Problems = @($problems)
    return $info
}

function Test-Precheck {
    param([object]$SpecInfo, [object]$ReqInfo, [object]$TplInfo, [string]$LogFull, [string]$CommandText, [string]$StageValue, [bool]$StageValid)
    $problems = New-Object System.Collections.ArrayList
    if (-not $StageValid) {
        [void]$problems.Add('Stage 取值只能是 product 或 full')
    }
    if ($null -eq $SpecInfo -or -not $SpecInfo.Ok) {
        $reason = '未读取'
        if ($null -ne $SpecInfo) { $reason = $SpecInfo.Error }
        [void]$problems.Add('product.md 读取失败：' + $reason)
    }
    if ($null -eq $ReqInfo -or -not $ReqInfo.Ok) {
        $reason = '未读取'
        if ($null -ne $ReqInfo) { $reason = $ReqInfo.Error }
        [void]$problems.Add('requirement.md 读取失败：' + $reason)
    }
    if ($null -eq $TplInfo -or -not $TplInfo.Ok) {
        $reason = '未读取'
        if ($null -ne $TplInfo) { $reason = $TplInfo.Error }
        [void]$problems.Add('模板读取失败：' + $reason)
    }
    if ([string]::IsNullOrWhiteSpace($LogFull)) {
        [void]$problems.Add('未提供 -LogPath')
    }
    $requiredFlags = @('-File', '-SpecPath', '-RequirementPath', '-TemplatePath', '-LogPath')
    if ([string]::IsNullOrWhiteSpace($CommandText)) {
        [void]$problems.Add('命令原文为空')
    } else {
        foreach ($flag in $requiredFlags) {
            if (-not $CommandText.Contains($flag)) {
                [void]$problems.Add('命令原文缺参数 ' + $flag)
            }
        }
    }
    $detail = 'SpecPath=' + (BoolText ($null -ne $SpecInfo -and $SpecInfo.Ok)) +
        '，RequirementPath=' + (BoolText ($null -ne $ReqInfo -and $ReqInfo.Ok)) +
        '，TemplatePath=' + (BoolText ($null -ne $TplInfo -and $TplInfo.Ok)) +
        '，LogPath=' + (BoolText (-not [string]::IsNullOrWhiteSpace($LogFull))) +
        '；Stage=' + $StageValue +
        '；命令原文长度=' + $CommandText.Length
    if ($problems.Count -gt 0) {
        return New-Result '不通过' '行 —' ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' '行 —' ($detail + '；四个输入参数与自检命令齐全')
}

function Test-HeaderFields {
    param([string[]]$Lines, [object]$SpecInfo, [object]$ReqInfo)
    if ($null -eq $SpecInfo -or -not $SpecInfo.Ok) {
        $reason = '未读取'
        if ($null -ne $SpecInfo) { $reason = $SpecInfo.Error }
        return New-Result '不通过' '行 —' ('product spec 读取失败：' + $reason)
    }
    $fields = @('变更号', '文件类型', 'owner 角色', '输入文件', '更新时间')
    $found = @{}
    $dups = New-Object System.Collections.ArrayList
    $firstH2 = $Lines.Count
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $h = Get-HeadingInfo $Lines[$i]
        if ($null -ne $h -and $h.Level -eq 2) {
            $firstH2 = $i
            break
        }
    }
    for ($i = 0; $i -lt $firstH2; $i++) {
        $lineText = $Lines[$i]
        if ([string]::IsNullOrWhiteSpace($lineText)) { continue }
        $name = ''
        $value = ''
        if ($lineText.TrimStart().StartsWith('|')) {
            $cells = Split-TableRow $lineText
            if ($cells.Count -ge 2) {
                $name = ([string]$cells[0]).Trim()
                $value = ([string]$cells[1]).Trim()
            }
        } else {
            $m = [regex]::Match($lineText, '^\s*[-*]\s*([^：:]{1,24})[：:]\s*(.*)$')
            if ($m.Success) {
                $name = $m.Groups[1].Value.Trim()
                $value = $m.Groups[2].Value.Trim()
            }
        }
        if ([string]::IsNullOrWhiteSpace($name)) { continue }
        $normalized = $name -replace '\s', ''
        $key = ''
        foreach ($f in $fields) {
            if (($f -replace '\s', '') -eq $normalized) {
                $key = $f
                break
            }
        }
        if ([string]::IsNullOrWhiteSpace($key)) { continue }
        $cleanValue = ($value -replace '`', '').Trim()
        if ($found.ContainsKey($key)) {
            [void]$dups.Add($key)
            continue
        }
        $found[$key] = [pscustomobject]@{
            Value = $cleanValue
            Line  = $i + 1
        }
    }
    $missing = New-Object System.Collections.ArrayList
    $empty = New-Object System.Collections.ArrayList
    $problems = New-Object System.Collections.ArrayList
    foreach ($f in $fields) {
        if (-not $found.ContainsKey($f)) {
            [void]$missing.Add($f)
            continue
        }
        if ([string]::IsNullOrWhiteSpace([string]$found[$f].Value)) {
            [void]$empty.Add($f)
        }
    }
    if ($dups.Count -gt 0) { [void]$problems.Add('重复字段：' + ($dups -join '、')) }
    if ($missing.Count -gt 0) { [void]$problems.Add('缺字段：' + ($missing -join '、')) }
    if ($empty.Count -gt 0) { [void]$problems.Add('字段为空：' + ($empty -join '、')) }
    if ($found.ContainsKey('更新时间')) {
        $v = [string]$found['更新时间'].Value
        if ($v -notmatch '^\d{4}-\d{2}-\d{2}$') {
            [void]$problems.Add('更新时间不是 YYYY-MM-DD：' + $v)
        }
    }
    if ($found.ContainsKey('输入文件')) {
        $v = [string]$found['输入文件'].Value
        if ($v -notmatch '(?i)requirement\.md') {
            [void]$problems.Add('输入文件未指向 requirement.md：' + $v)
        }
    }
    if ($null -eq $ReqInfo -or -not $ReqInfo.Ok) {
        $reason = '未提供'
        if ($null -ne $ReqInfo) { $reason = $ReqInfo.Error }
        [void]$problems.Add('需求文档读取失败：' + $reason)
    }
    $lineNos = New-Object System.Collections.ArrayList
    foreach ($f in $fields) {
        if ($found.ContainsKey($f)) { [void]$lineNos.Add([int]$found[$f].Line) }
    }
    $sorted = @($lineNos | Sort-Object)
    $lineText = '行 ' + (($sorted | ForEach-Object { [string]$_ }) -join ',')
    if ($sorted.Count -eq 0) { $lineText = '行 —' }
    $parts = New-Object System.Collections.ArrayList
    foreach ($f in $fields) {
        if ($found.ContainsKey($f)) {
            [void]$parts.Add($f + '=有')
        } else {
            [void]$parts.Add($f + '=缺')
        }
    }
    $detail = '首部字段：' + ($parts -join '、')
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    $detail += '；五字段齐全、非空，更新时间为日期格式，输入文件指向 requirement.md，需求文档可读'
    return New-Result '通过' $lineText $detail
}

function Test-TemplateSections {
    param([string[]]$Lines, [object]$TemplateInfo)
    if ($null -eq $TemplateInfo -or -not $TemplateInfo.Ok) {
        $reason = '未提供'
        if ($null -ne $TemplateInfo) { $reason = $TemplateInfo.Error }
        return New-Result '无法判定' '行 —' ('模板读取失败：' + $reason + '；无法与模板比对')
    }
    $tplLines = Split-Lines $TemplateInfo.Text
    $tplH2 = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $tplLines.Count; $i++) {
        $h = Get-HeadingInfo $tplLines[$i]
        if ($null -ne $h -and $h.Level -eq 2) { [void]$tplH2.Add($h.Text) }
    }
    $specH2 = New-Object System.Collections.ArrayList
    $specLineNos = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $h = Get-HeadingInfo $Lines[$i]
        if ($null -ne $h -and $h.Level -eq 2) {
            [void]$specH2.Add($h.Text)
            [void]$specLineNos.Add($i + 1)
        }
    }
    $lineText = '行 ' + (($specLineNos | ForEach-Object { [string]$_ }) -join ',')
    if ($specLineNos.Count -eq 0) { $lineText = '行 —' }
    $tplJoined = $tplH2 -join '|'
    $specJoined = $specH2 -join '|'
    $detail = '模板二级标题=' + $tplJoined + '；本文二级标题=' + $specJoined
    $problems = New-Object System.Collections.ArrayList
    if ($tplH2.Count -ne 3) {
        [void]$problems.Add('模板二级标题数=' + $tplH2.Count + '，不是三部分')
    }
    if ($specH2.Count -ne $tplH2.Count) {
        [void]$problems.Add('本文二级标题数=' + $specH2.Count + '，模板=' + $tplH2.Count)
    }
    if ($specJoined -ne $tplJoined) {
        [void]$problems.Add('二级标题名称或顺序与模板不一致')
    }
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；三部分名称与顺序同模板')
}

function Test-AcHeadings {
    param([string[]]$Lines, [string]$Prefix, [int]$ExpectedAcCount)
    if ([string]::IsNullOrWhiteSpace($Prefix)) {
        return New-Result '不通过' '行 —' '无法确定 AC 前缀；请用 -AcPrefix 指定，或保证 AC 标题形如 AC-<前缀>-NN'
    }
    $blocks = @(Get-AcBlocks $Lines $Prefix)
    if ($blocks.Count -eq 0) {
        return New-Result '不通过' '行 —' ('未找到前缀为 ' + $Prefix + ' 的 AC 标题')
    }
    $actualCount = @($blocks | Where-Object { $_.Level -eq 4 }).Count
    $expectedText = '未提供'
    if ($ExpectedAcCount -gt 0) { $expectedText = [string]$ExpectedAcCount }
    if ($actualCount -le 0) {
        return New-Result '不通过' '行 —' ('实测 AC 条数=0；期望条数=' + $expectedText + '；未找到四级 #### AC 标题')
    }
    $expected = New-Object System.Collections.ArrayList
    for ($n = 1; $n -le $actualCount; $n++) {
        [void]$expected.Add($Prefix + '-' + $n.ToString('00'))
    }
    $expectedIds = @($expected)
    $foundIds = @($blocks | ForEach-Object { [string]$_.Id })
    $lineNos = @($blocks | ForEach-Object { [int]$_.Line })
    $lineText = '行 ' + (($lineNos | ForEach-Object { [string]$_ }) -join ',')
    $problems = New-Object System.Collections.ArrayList
    if ($blocks.Count -ne $actualCount) {
        [void]$problems.Add('AC 标题数=' + $blocks.Count + '，其中四级标题=' + $actualCount + '，AC 标题必须全部为四级')
    }
    if ($ExpectedAcCount -gt 0 -and $actualCount -ne $ExpectedAcCount) {
        [void]$problems.Add('实测 AC 条数=' + $actualCount + '，期望=' + $ExpectedAcCount)
    }
    foreach ($e in $expectedIds) {
        $count = @($foundIds | Where-Object { $_ -eq $e }).Count
        if ($count -eq 0) {
            [void]$problems.Add('缺编号 ' + $e)
        } elseif ($count -gt 1) {
            [void]$problems.Add('编号重复 ' + $e + ' ' + $count + ' 次')
        }
    }
    foreach ($id in $foundIds) {
        if (-not ($expectedIds -contains $id)) {
            [void]$problems.Add('多出编号 ' + $id)
        }
    }
    if (($foundIds -join ',') -ne ($expectedIds -join ',')) {
        [void]$problems.Add('编号顺序=' + ($foundIds -join ',') + '，应为 ' + ($expectedIds -join ','))
    }
    foreach ($b in $blocks) {
        $raw = [string]$Lines[$b.Index]
        $m = [regex]::Match($raw, '^(#{1,6})[ \t]+(' + [regex]::Escape($Prefix) + '-\d{2})([ \t]+)(.*)$')
        if (-not $m.Success) {
            [void]$problems.Add($b.Id + ' 标题格式不符：编号后没有单个空格与标题（行 ' + $b.Line + '）')
            continue
        }
        if ($m.Groups[1].Value.Length -ne 4) {
            [void]$problems.Add($b.Id + ' 不是四级标题，实际 ' + $m.Groups[1].Value.Length + ' 级（行 ' + $b.Line + '）')
        }
        if ($m.Groups[3].Value -ne ' ') {
            [void]$problems.Add($b.Id + ' 编号与标题之间不是单个空格（行 ' + $b.Line + '）')
        }
        $title = $m.Groups[4].Value.Trim()
        if ([string]::IsNullOrWhiteSpace($title)) {
            [void]$problems.Add($b.Id + ' 标题为空（行 ' + $b.Line + '）')
        }
        if ($title.Contains('`')) {
            [void]$problems.Add($b.Id + ' 标题含反引号（行 ' + $b.Line + '）')
        }
    }
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $h = Get-HeadingInfo $Lines[$i]
        if ($null -eq $h -or $h.Level -ne 4) { continue }
        $prefixPattern = '^' + [regex]::Escape($Prefix) + '-\d{2}(?:[ \t]|$)'
        if ($h.Text -notmatch $prefixPattern) {
            [void]$problems.Add('四级标题不是 AC 标题：' + $h.Text + '（行 ' + ($i + 1) + '）')
        }
    }
    $detail = 'AC 标题=' + $blocks.Count + ' 条；实测条数=' + $actualCount + '；期望条数=' + $expectedText + '；编号=' + ($foundIds -join ',') + '；格式=四级、编号后单空格、标题无反引号'
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；' + $actualCount + ' 条编号连续，标题格式符合模板')
}

function Test-AcSegments {
    param([string[]]$Lines, [object[]]$Blocks)
    if ($null -eq $Blocks -or $Blocks.Count -eq 0) {
        return New-Result '不通过' '行 —' '未找到 AC 块，无法核对五段'
    }
    $problems = New-Object System.Collections.ArrayList
    $lineNos = New-Object System.Collections.ArrayList
    foreach ($b in $Blocks) {
        [void]$lineNos.Add([int]$b.Line)
        $segments = @(Get-AcSegments $Lines $b)
        $names = @($segments | ForEach-Object { [string]$_.Name })
        if (($names -join ',') -ne 'Trigger,Observe,Criterion,Script,Owner') {
            $segLines = @($segments | ForEach-Object { '行 ' + [string]$_.Line + ' ' + [string]$_.Name })
            [void]$problems.Add($b.Id + ' 五段顺序或数量不符：' + ($names -join ',') + '（' + ($segLines -join '；') + '）')
        }
        foreach ($s in $segments) {
            if ([string]::IsNullOrWhiteSpace([string]$s.Content)) {
                [void]$problems.Add($b.Id + ' 的 ' + $s.Name + ' 段为空（行 ' + $s.Line + '）')
            }
        }
    }
    $lineText = '行 ' + (($lineNos | ForEach-Object { [string]$_ }) -join ',')
    $detail = 'AC=' + $Blocks.Count + ' 条；五段顺序=Trigger、Observe、Criterion、Script、Owner'
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；五段齐全、顺序固定、内容非空')
}

function Test-Scenes {
    param([string[]]$Lines, [object[]]$Blocks)
    if ($null -eq $Blocks -or $Blocks.Count -eq 0) {
        return New-Result '不通过' '行 —' '未找到 AC 块，无法核对场景'
    }
    $scenePattern = '^[ \t]*(?:[-*]\s*)?场景：给定.+；[ \t]*当.+；[ \t]*那么.+$'
    $allSceneLines = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match '^[ \t]*(?:[-*]\s*)?场景：') { [void]$allSceneLines.Add($i) }
    }
    $problems = New-Object System.Collections.ArrayList
    $lineNos = New-Object System.Collections.ArrayList
    foreach ($b in $Blocks) {
        $first = Get-FirstContentLine $Lines $b.Index $b.End
        if ($first -lt 0) {
            [void]$problems.Add($b.Id + ' 无内容（行 ' + $b.Line + '）')
            continue
        }
        if ($Lines[$first] -match $scenePattern) {
            [void]$lineNos.Add($first + 1)
        } else {
            [void]$problems.Add($b.Id + ' 首行不是「场景：给定……；当……；那么……」句式（行 ' + ($first + 1) + '）')
        }
        $inBlock = 0
        for ($j = $b.Index + 1; $j -lt $b.End; $j++) {
            if ($Lines[$j] -match '^[ \t]*(?:[-*]\s*)?场景：') { $inBlock++ }
        }
        if ($inBlock -ne 1) {
            [void]$problems.Add($b.Id + ' 场景条数=' + $inBlock + '，应为 1（行 ' + $b.Line + '）')
        }
    }
    if ($allSceneLines.Count -ne $Blocks.Count) {
        [void]$problems.Add('全文场景条数=' + $allSceneLines.Count + '，AC 条数=' + $Blocks.Count + '，两者应相等')
    }
    $lineText = '行 ' + (($lineNos | ForEach-Object { [string]$_ }) -join ',')
    if ($lineNos.Count -eq 0) { $lineText = '行 —' }
    $detail = 'AC=' + $Blocks.Count + ' 条；场景行=' + $allSceneLines.Count + ' 条；首行为合规场景=' + $lineNos.Count + '/' + $Blocks.Count
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；场景条数与 AC 条数相等且句式照模板')
}

function Test-Criterion {
    param([string[]]$Lines, [object[]]$Blocks)
    if ($null -eq $Blocks -or $Blocks.Count -eq 0) {
        return New-Result '不通过' '行 —' '未找到 AC 块，无法核对 Criterion'
    }
    $pattern = '^比较符\s*[：:]\s*([^；;]*)[；;]\s*数值\s*[：:]\s*([^；;]*)[；;]\s*单位\s*[：:]\s*([^；;]*)[；;]\s*容差\s*[：:]\s*([^；;]*)[；;]\s*阈值来源\s*[：:]\s*([^；;]*)[；;]\s*批准人\s*[：:]\s*([^；;。]*)。?\s*$'
    $problems = New-Object System.Collections.ArrayList
    $critLines = New-Object System.Collections.ArrayList
    $summaries = New-Object System.Collections.ArrayList
    $numbers = New-Object System.Collections.ArrayList
    foreach ($b in $Blocks) {
        $segments = @(Get-AcSegments $Lines $b)
        $crit = $null
        foreach ($s in $segments) {
            if ($s.Name -eq 'Criterion') {
                $crit = $s
                break
            }
        }
        if ($null -eq $crit) {
            [void]$problems.Add($b.Id + ' 缺 Criterion 段（行 ' + $b.Line + '）')
            continue
        }
        [void]$critLines.Add([int]$crit.Line)
        $content = [string]$crit.Content
        if ($content.Contains('（') -or $content.Contains('）') -or $content.Contains('(') -or $content.Contains(')')) {
            [void]$problems.Add($b.Id + ' Criterion 含括号（行 ' + $crit.Line + '）')
        }
        $dateMatch = [regex]::Match($content, '\d{4}\s*[-/年]\s*\d{1,2}\s*[-/月]\s*\d{1,2}')
        if ($dateMatch.Success) {
            [void]$problems.Add($b.Id + ' Criterion 含日期（行 ' + $crit.Line + '）：' + $dateMatch.Value)
        }
        if ($content.Contains('以下断言全部成立')) {
            [void]$problems.Add($b.Id + ' Criterion 含「以下断言全部成立」（行 ' + $crit.Line + '）')
        }
        $m = [regex]::Match($content, $pattern)
        if (-not $m.Success) {
            [void]$problems.Add($b.Id + ' Criterion 六项不齐或顺序不符，应为比较符、数值、单位、容差、阈值来源、批准人（行 ' + $crit.Line + '）')
            continue
        }
        $fields = @()
        for ($k = 1; $k -le 6; $k++) { $fields += $m.Groups[$k].Value.Trim() }
        $empty = @()
        for ($k = 0; $k -lt 6; $k++) {
            if ([string]::IsNullOrWhiteSpace($fields[$k])) { $empty += ($k + 1) }
        }
        if ($empty.Count -gt 0) {
            [void]$problems.Add($b.Id + ' Criterion 有空项（行 ' + $crit.Line + '）')
        }
        if ($fields[1] -notmatch '^-?\d+(?:\.\d+)?$') {
            [void]$problems.Add($b.Id + ' 数值不是单个数字：' + $fields[1] + '（行 ' + $crit.Line + '）')
        } else {
            $dec = [decimal]::Parse($fields[1], [System.Globalization.CultureInfo]::InvariantCulture)
            $duplicate = $false
            foreach ($existing in $numbers) {
                if ($existing -eq $dec) {
                    $duplicate = $true
                    [void]$problems.Add($b.Id + ' 数值与其它 AC 重复：' + $fields[1] + '（行 ' + $crit.Line + '）')
                    break
                }
            }
            if (-not $duplicate) { [void]$numbers.Add($dec) }
        }
        if (-not ($fields[5] -eq '需求方' -or $fields[5] -eq '授权设计决定')) {
            [void]$problems.Add($b.Id + ' 批准人不合规：' + $fields[5] + '（行 ' + $crit.Line + '）')
        }
        [void]$summaries.Add($b.Id + '：数值=' + $fields[1] + '，单位=' + $fields[2] + '，批准人=' + $fields[5])
    }
    $lineNos = @($critLines | Sort-Object)
    $lineText = '行 ' + (($lineNos | ForEach-Object { [string]$_ }) -join ',')
    if ($lineNos.Count -eq 0) { $lineText = '行 —' }
    $detail = 'Criterion 行=' + $critLines.Count + ' 条；' + ($summaries -join '；')
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；六项顺序固定、数值互不相同、无括号与日期、批准人合规')
}

function Test-BannedWords {
    param([string[]]$Lines)
    $banned = @('判据', '合理', '尽快', '良好', '适当', '基本', '差不多', '应该可以')
    $hits = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        foreach ($w in $banned) {
            if ($Lines[$i].Contains($w)) {
                $snippet = $Lines[$i].Trim()
                if ($snippet.Length -gt 120) { $snippet = $snippet.Substring(0, 120) + '…' }
                [void]$hits.Add([pscustomobject]@{
                    Line = $i + 1
                    Word = $w
                    Text = $snippet
                })
            }
        }
    }
    $lineNos = @($hits | ForEach-Object { [int]$_.Line } | Sort-Object -Unique)
    $lineText = '行 ' + (($lineNos | ForEach-Object { [string]$_ }) -join ',')
    if ($lineNos.Count -eq 0) { $lineText = '行 —' }
    if ($hits.Count -eq 0) {
        return New-Result '通过' $lineText ('禁用词命中=0；检索词=' + ($banned -join '、'))
    }
    $details = New-Object System.Collections.ArrayList
    foreach ($h in $hits) {
        [void]$details.Add('第 ' + $h.Line + ' 行「' + $h.Word + '」：' + $h.Text)
    }
    return New-Result '不通过' $lineText ('禁用词命中=' + $hits.Count + ' 处；' + ($details -join '；'))
}

function Test-RequirementSummary {
    param([string[]]$Lines, [string]$Prefix, [int]$ActualAcCount)
    $info = Get-RequirementTableInfo $Lines
    $sectionLine = '—'
    if ($null -ne $info.Section) { $sectionLine = [string]($info.Section.Start + 1) }
    $lineNos = New-Object System.Collections.ArrayList
    if ($sectionLine -ne '—') { [void]$lineNos.Add([int]$sectionLine) }
    foreach ($r in $info.DataRows) { [void]$lineNos.Add($r.Index + 1) }
    $sorted = @($lineNos | Sort-Object)
    $lineText = '行 ' + (($sorted | ForEach-Object { [string]$_ }) -join ',')
    if ($sorted.Count -eq 0) { $lineText = '行 —' }
    $problems = New-Object System.Collections.ArrayList
    foreach ($p in $info.Problems) { [void]$problems.Add([string]$p) }
    if ($info.ColumnMismatch.Count -gt 0) {
        [void]$problems.Add('表格列数与表头不一致，行 ' + (($info.ColumnMismatch | ForEach-Object { [string]$_ }) -join ','))
    }
    if ($info.DataRows.Count -ne 1) {
        [void]$problems.Add('需求点表数据行=' + $info.DataRows.Count + '，应为 1 行摘要')
    }
    if ([string]::IsNullOrWhiteSpace($Prefix)) {
        [void]$problems.Add('AC 前缀为空，无法核对单元格编号')
    }
    if ($ActualAcCount -le 0) {
        [void]$problems.Add('实测 AC 条数为 0，无法核对单元格编号')
    }
    if ($info.DataRows.Count -ge 1) {
        $row = $info.DataRows[0]
        $cell = ''
        if ($info.CellIndex -ge 0 -and $info.CellIndex -lt $row.Cells.Count) {
            $cell = [string]$row.Cells[$info.CellIndex]
        } else {
            $cell = [string]$row.Cells[$row.Cells.Count - 1]
        }
        $cell = $cell.Trim()
        $rowLine = $row.Index + 1
        if ([string]::IsNullOrWhiteSpace($cell)) {
            [void]$problems.Add('第 ' + $rowLine + ' 行验收标准单元格为空')
        } else {
            $refWords = @('见下文', '见下方', '详见', '明细见', '表格下方', '本节下方', '同上', '见上文', '如上所述', '前述')
            foreach ($w in $refWords) {
                if ($cell.Contains($w)) {
                    [void]$problems.Add('第 ' + $rowLine + ' 行含指代词「' + $w + '」')
                }
            }
            foreach ($w in @('待补', 'TBD')) {
                if ($cell.ToUpperInvariant().Contains($w.ToUpperInvariant())) {
                    [void]$problems.Add('第 ' + $rowLine + ' 行摘要含占位词「' + $w + '」')
                }
            }
            if (-not [string]::IsNullOrWhiteSpace($Prefix)) {
                $idMatches = [regex]::Matches($cell, [regex]::Escape($Prefix) + '-\d{2}')
                $ids = @($idMatches | ForEach-Object { $_.Value })
                $expected = New-Object System.Collections.ArrayList
                for ($n = 1; $n -le $ActualAcCount; $n++) {
                    [void]$expected.Add($Prefix + '-' + $n.ToString('00'))
                }
                $expectedIds = @($expected)
                if ($ids.Count -ne $ActualAcCount) {
                    [void]$problems.Add('第 ' + $rowLine + ' 行 AC 编号数=' + $ids.Count + '，应为 ' + $ActualAcCount)
                }
                foreach ($e in $expectedIds) {
                    if (-not ($ids -contains $e)) {
                        [void]$problems.Add('第 ' + $rowLine + ' 行缺编号 ' + $e)
                    }
                }
                foreach ($id in $ids) {
                    if (-not ($expectedIds -contains $id)) {
                        [void]$problems.Add('第 ' + $rowLine + ' 行多出编号 ' + $id)
                    }
                }
                if (($ids -join ',') -ne ($expectedIds -join ',')) {
                    [void]$problems.Add('第 ' + $rowLine + ' 行编号顺序不符：' + ($ids -join ','))
                }
                $trimChars = [char[]]("`t、,，;；。：:至 " + [char]96)
                for ($k = 0; $k -lt $idMatches.Count; $k++) {
                    $m = $idMatches[$k]
                    $tailStart = $m.Index + $m.Length
                    $tailEnd = $cell.Length
                    if ($k + 1 -lt $idMatches.Count) {
                        $tailEnd = $idMatches[$k + 1].Index
                    }
                    $tail = ''
                    if ($tailEnd -gt $tailStart) {
                        $tail = $cell.Substring($tailStart, $tailEnd - $tailStart)
                    }
                    $tail = $tail.Trim().Trim($trimChars)
                    if ($tail -match '^\d+[.、)]$' -or $tail -match '^\d+$' -or $tail -match '^第\s*\d+\s*[条项]?$' -or $tail -match '^[（(]\d+[）)]$') {
                        $tail = ''
                    }
                    if ((($tail -replace '\s', '').Length) -lt 2) {
                        [void]$problems.Add('第 ' + $rowLine + ' 行 ' + $m.Value + ' 后缺至少两个字的短主题')
                    }
                }
            }
        }
    }
    $detail = '需求点数据行=' + $info.DataRows.Count + '；验收标准列=' + $info.CellIndex + '；实测 AC 条数=' + $ActualAcCount + '；摘要=编号加短主题并排除指代'
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；只有一行摘要，' + $ActualAcCount + ' 个编号各带短主题，无指代词')
}

function Test-RequirementMount {
    param([string[]]$Lines, [string]$Prefix, [object[]]$Blocks)
    $info = Get-RequirementTableInfo $Lines
    $problems = New-Object System.Collections.ArrayList
    $lineNos = New-Object System.Collections.ArrayList
    $sectionLine = 0
    if ($null -ne $info.Section) { $sectionLine = $info.Section.Start + 1 }
    if ($sectionLine -gt 0) { [void]$lineNos.Add($sectionLine) }
    if ($info.DataRows.Count -ne 1) {
        [void]$problems.Add('需求点表数据行=' + $info.DataRows.Count + '，应为 1')
    }
    $reqId = ''
    if ($info.DataRows.Count -ge 1) {
        $row = $info.DataRows[0]
        [void]$lineNos.Add($row.Index + 1)
        $reqId = ([string]$row.Cells[0]).Trim().Trim([char]96)
        if ($reqId -notmatch '^REQ-[A-Za-z0-9]+-\d{3}$') {
            [void]$problems.Add('需求点编号不是 REQ-<分类>-<三位序号>：' + $reqId + '（行 ' + ($row.Index + 1) + '）')
        }
        if ($reqId.ToUpperInvariant().StartsWith('REQ-FILE-')) {
            [void]$problems.Add('需求点编号使用了 REQ-FILE- 形式：' + $reqId + '（行 ' + ($row.Index + 1) + '）')
        }
    }
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i].ToUpperInvariant().Contains('REQ-FILE-')) {
            [void]$problems.Add('全文出现 REQ-FILE-（行 ' + ($i + 1) + '）：' + $Lines[$i].Trim())
        }
    }
    $allReqIds = New-Object System.Collections.ArrayList
    $reqMatches = [regex]::Matches((($Lines -join "`n")), 'REQ-[A-Za-z0-9]+-\d{3}')
    foreach ($m in $reqMatches) {
        if (-not ($allReqIds -contains $m.Value)) { [void]$allReqIds.Add($m.Value) }
    }
    if ($allReqIds.Count -gt 1) {
        [void]$problems.Add('全文出现多个需求点编号：' + ($allReqIds -join '、'))
    }
    $handoff = Get-SectionRange $Lines '交接与依赖' 3 $true
    if ($null -eq $handoff) {
        [void]$problems.Add('未找到「交接与依赖」一节，无法核对 AC 挂载')
    }
    if ($null -eq $Blocks -or $Blocks.Count -eq 0) {
        [void]$problems.Add('未找到 AC 块')
    } elseif ($info.DataRows.Count -ge 1 -and $null -ne $handoff) {
        $dataRowIndex = $info.DataRows[0].Index
        foreach ($b in $Blocks) {
            [void]$lineNos.Add([int]$b.Line)
            if (-not ($b.Index -gt $dataRowIndex -and $b.Index -lt $handoff.Start)) {
                [void]$problems.Add($b.Id + ' 未挂在需求点表与「交接与依赖」之间（行 ' + $b.Line + '）')
            }
        }
    }
    $sorted = @($lineNos | Sort-Object -Unique)
    $lineText = '行 ' + (($sorted | ForEach-Object { [string]$_ }) -join ',')
    if ($sorted.Count -eq 0) { $lineText = '行 —' }
    $detail = '需求点编号=' + $reqId + '；全文需求点编号=' + ($allReqIds -join '、') + '；AC 数=' + $Blocks.Count
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；只有一个需求点，' + $Blocks.Count + ' 条 AC 挂在它下面且编号连续')
}

function Test-PendingSection {
    param([string[]]$Lines)
    $section = Get-SectionRange $Lines '待确认' 3 $false
    if ($null -eq $section) {
        return New-Result '不通过' '行 —' '未找到三级标题「待确认」'
    }
    $contentIndexes = New-Object System.Collections.ArrayList
    for ($i = $section.Start + 1; $i -lt $section.End; $i++) {
        $t = $Lines[$i].Trim()
        if ($t -eq '' -or $t.StartsWith('>')) { continue }
        [void]$contentIndexes.Add($i)
    }
    if ($contentIndexes.Count -eq 0) {
        return New-Result '不通过' ('行 ' + ($section.Start + 1)) '「待确认」一节为空'
    }
    $normalized = New-Object System.Collections.ArrayList
    foreach ($idx in $contentIndexes) {
        $t = $Lines[$idx].Trim()
        $t = $t -replace '^[-*]\s*', ''
        $t = $t -replace '[\s。；;，,]', ''
        [void]$normalized.Add($t)
    }
    $isNone = (($normalized -join '') -eq '无')
    $lineNos = New-Object System.Collections.ArrayList
    [void]$lineNos.Add($section.Start + 1)
    foreach ($idx in $contentIndexes) { [void]$lineNos.Add($idx + 1) }
    $problems = New-Object System.Collections.ArrayList
    if ($isNone) {
        $delegationPattern = '(?:待|由|请|交|需|留待)\s*(?:设计|架构|项目经理)\s*(?:确认|定稿|裁决)'
        for ($i = 0; $i -lt $Lines.Count; $i++) {
            if ($i -gt $section.Start -and $i -lt $section.End) { continue }
            $m = [regex]::Match($Lines[$i], $delegationPattern)
            if ($m.Success) {
                [void]$problems.Add('「待确认」写「无」，但其它位置把确认推给设计/架构/项目经理（行 ' + ($i + 1) + '）：' + $m.Value)
            }
        }
    } else {
        foreach ($idx in $contentIndexes) {
            $t = $Lines[$idx].Trim()
            $lineNo = $idx + 1
            if (-not $t.Contains('确认人')) {
                [void]$problems.Add('第 ' + $lineNo + ' 行缺确认人')
            }
            if (-not $t.Contains('确认前影响')) {
                [void]$problems.Add('第 ' + $lineNo + ' 行缺确认前影响')
            }
            $confirmer = [regex]::Match($t, '确认人\s*[：:]\s*([^；;。\s][^；;。]*)')
            if ($t.Contains('确认人') -and (-not $confirmer.Success -or [string]::IsNullOrWhiteSpace($confirmer.Groups[1].Value.Trim()))) {
                [void]$problems.Add('第 ' + $lineNo + ' 行确认人为空')
            }
            $impact = [regex]::Match($t, '确认前影响\s*[：:]\s*(.+)')
            if ($t.Contains('确认前影响') -and (-not $impact.Success -or [string]::IsNullOrWhiteSpace($impact.Groups[1].Value.Trim()))) {
                [void]$problems.Add('第 ' + $lineNo + ' 行确认前影响为空')
            }
        }
    }
    $sorted = @($lineNos | Sort-Object)
    $lineText = '行 ' + (($sorted | ForEach-Object { [string]$_ }) -join ',')
    $detail = '「待确认」内容行=' + $contentIndexes.Count + '；模式=' + $(if ($isNone) { '无' } else { '逐条写确认人与确认前影响' })
    if ($problems.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' $lineText ($detail + '；' + $(if ($isNone) { '写「无」且其它位置未推给设计、架构、项目经理' } else { '每条都有确认人与确认前影响' }))
}

function Test-NoSamplePlacement {
    param([string[]]$Lines)
    $needle = '无样例、不补造'
    $occurrences = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i].Contains($needle)) { [void]$occurrences.Add($i) }
    }
    if ($occurrences.Count -eq 0) {
        return New-Result '无法判定' '行 —' '全文未出现「无样例、不补造」；需人工确认本次变更是否属于无样例场景'
    }
    $lineNos = @($occurrences | ForEach-Object { $_ + 1 })
    $lineText = '行 ' + (($lineNos | ForEach-Object { [string]$_ }) -join ',')
    $section = Get-SectionRange $Lines '约束与依赖' 3 $true
    if ($null -eq $section) {
        return New-Result '不通过' $lineText ('出现 ' + $occurrences.Count + ' 处，但「约束与依赖」一节不存在')
    }
    $outside = New-Object System.Collections.ArrayList
    foreach ($idx in $occurrences) {
        if (-not ($idx -gt $section.Start -and $idx -lt $section.End)) {
            [void]$outside.Add($idx + 1)
        }
    }
    $insideCount = $occurrences.Count - $outside.Count
    $detail = '出现=' + $occurrences.Count + ' 处；约束与依赖节内=' + $insideCount + ' 处；节外=' + $outside.Count + ' 处（节标题行 ' + ($section.Start + 1) + '）'
    if ($outside.Count -gt 0) {
        return New-Result '不通过' $lineText ($detail + '；节外行号=' + (($outside | ForEach-Object { [string]$_ }) -join ','))
    }
    return New-Result '通过' $lineText ($detail + '；全部位于「约束与依赖」一节')
}

function Test-Scope {
    param([string]$SpecFull, [string]$ReqFull, [string]$ChangeDirFull, [string]$TmpDirFull, [string]$LogFull, [string]$Stage)
    $problems = New-Object System.Collections.ArrayList
    $changeFull = $ChangeDirFull
    $changeSource = '参数'
    if ([string]::IsNullOrWhiteSpace($changeFull)) {
        $changeFull = [System.IO.Path]::GetDirectoryName($SpecFull)
        $changeSource = '由 SpecPath 推导'
    }
    if ([string]::IsNullOrWhiteSpace($changeFull)) {
        return New-Result '不通过' '行 —' '无法确定变更目录'
    }
    if (-not (Test-Path -LiteralPath $changeFull -PathType Container)) {
        return New-Result '不通过' '行 —' ('变更目录不存在：' + $changeFull)
    }
    $changeNorm = Normalize-PathForCompare $changeFull
    $specParent = Normalize-PathForCompare ([System.IO.Path]::GetDirectoryName($SpecFull))
    $reqParent = Normalize-PathForCompare ([System.IO.Path]::GetDirectoryName($ReqFull))
    if ($specParent -ne $changeNorm) {
        [void]$problems.Add('SpecPath 不在 ChangeDir 下：' + $SpecFull)
    }
    if ($reqParent -ne $changeNorm) {
        [void]$problems.Add('RequirementPath 不在 ChangeDir 下：' + $ReqFull)
    }
    if ([System.IO.Path]::GetFileName($SpecFull).ToLowerInvariant() -ne 'product.md') {
        [void]$problems.Add('SpecPath 文件名不是 product.md：' + $SpecFull)
    }
    if ([System.IO.Path]::GetFileName($ReqFull).ToLowerInvariant() -ne 'requirement.md') {
        [void]$problems.Add('RequirementPath 文件名不是 requirement.md：' + $ReqFull)
    }
    $allowedDesignPart = $false
    if ($Stage -eq 'product') {
        $allowedChangeFiles = @('requirement.md', 'product.md', 'status.md')
    } else {
        $allowedChangeFiles = @('requirement.md', 'product.md', 'status.md', 'design.md', 'tech.md', 'frontend.md', 'backend.md', 'test.md', 'token-change.md')
        $allowedDesignPart = $true
    }
    $allowedTmpFiles = @('product-selfcheck.log', 'check-spec-product.log', 'design-selfcheck.log', 'design-selfcheck.ps1', 'design-selfcheck.mjs', 'design-selfcheck.cjs', 'design.draft.md')
    $changeEntries = @()
    try {
        $changeEntries = @(Get-ChildItem -LiteralPath $changeFull -Force -ErrorAction Stop)
    } catch {
        [void]$problems.Add('变更目录读取失败：' + $_.Exception.Message)
    }
    $changeDirs = @($changeEntries | Where-Object { $_.PSIsContainer })
    $changeFiles = @($changeEntries | Where-Object { -not $_.PSIsContainer })
    $unexpectedChange = @($changeFiles | Where-Object {
        $changeName = $_.Name.ToLowerInvariant()
        $changeAllowed = ($allowedChangeFiles -contains $changeName)
        if (-not $changeAllowed -and $allowedDesignPart -and $changeName -match '^design-\d{2}\.md$') {
            $changeAllowed = $true
        }
        -not $changeAllowed
    })
    if ($changeDirs.Count -gt 0) {
        [void]$problems.Add('变更目录含子目录：' + (($changeDirs | ForEach-Object { $_.Name }) -join ','))
    }
    if ($unexpectedChange.Count -gt 0) {
        [void]$problems.Add('变更目录含白名单外文件：' + (($unexpectedChange | ForEach-Object { $_.Name }) -join ','))
    }
    $tmpCheck = '未提供 -TmpDir，无法核对 .tmp 落点'
    $tmpVerdict = '无法判定'
    if (-not [string]::IsNullOrWhiteSpace($TmpDirFull)) {
        $tmpVerdict = '通过'
        if (-not (Test-Path -LiteralPath $TmpDirFull -PathType Container)) {
            [void]$problems.Add('.tmp 目录不存在：' + $TmpDirFull)
        } else {
            $tmpEntries = @()
            try {
                $tmpEntries = @(Get-ChildItem -LiteralPath $TmpDirFull -Force -ErrorAction Stop)
            } catch {
                [void]$problems.Add('.tmp 目录读取失败：' + $_.Exception.Message)
            }
            $tmpDirs = @($tmpEntries | Where-Object { $_.PSIsContainer })
            $tmpFiles = @($tmpEntries | Where-Object { -not $_.PSIsContainer })
            $unexpectedTmp = @($tmpFiles | Where-Object { $allowedTmpFiles -notcontains $_.Name.ToLowerInvariant() })
            if ($tmpDirs.Count -gt 0) {
                [void]$problems.Add('.tmp 含子目录：' + (($tmpDirs | ForEach-Object { $_.Name }) -join ','))
            }
            if ($unexpectedTmp.Count -gt 0) {
                [void]$problems.Add('.tmp 含白名单外文件：' + (($unexpectedTmp | ForEach-Object { $_.Name }) -join ','))
            }
            $logNorm = Normalize-PathForCompare $LogFull
            $tmpNorm = Normalize-PathForCompare $TmpDirFull
            $logName = [System.IO.Path]::GetFileName($LogFull).ToLowerInvariant()
            if (-not ($logNorm.StartsWith($tmpNorm + '\'))) {
                [void]$problems.Add('日志不在 -TmpDir 下：' + $LogFull)
            }
            if ($logName -ne 'product-selfcheck.log' -and $logName -ne 'check-spec-product.log') {
                [void]$problems.Add('日志文件名不是 product-selfcheck.log 或 check-spec-product.log：' + $LogFull)
            }
            $tmpCheck = '.tmp 落点已核对'
        }
    } else {
        [void]$problems.Add('-TmpDir 未提供，无法核对 .tmp 白名单与日志落点')
    }
    $changeFilesText = @($changeFiles | ForEach-Object { $_.Name }) -join ','
    $allowedChangeDisplay = ($allowedChangeFiles -join '/')
    if ($allowedDesignPart) { $allowedChangeDisplay += '/design-\d{2}.md' }
    $detail = 'Stage=' + $Stage + '；变更目录=' + $changeFull + '（来源=' + $changeSource + '）；文件=' + $changeFilesText + '；子目录=' + $changeDirs.Count +
        '；允许文件=' + $allowedChangeDisplay +
        '；.tmp 允许=' + ($allowedTmpFiles -join '/') +
        '；' + $tmpCheck
    if ($problems.Count -gt 0) {
        return New-Result '不通过' '行 —' ($detail + '；异常：' + ($problems -join '；'))
    }
    if ($tmpVerdict -eq '无法判定') {
        return New-Result '无法判定' '行 —' ($detail + '；需人工确认 .tmp 落点')
    }
    return New-Result '通过' '行 —' ($detail + '；变更目录与 .tmp 均在白名单内，日志落在 -TmpDir 下')
}

function Test-RequirementHash {
    param([string]$Path, [string]$Expected)
    if ([string]::IsNullOrWhiteSpace($Expected)) {
        return New-Result '无法判定' '行 —' '未提供 -ExpectedRequirementSha256，无法核对 requirement.md 的哈希'
    }
    if ([string]::IsNullOrWhiteSpace($Path) -or -not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        return New-Result '无法判定' '行 —' ('requirement.md 不存在：' + $Path)
    }
    $expectedNorm = $Expected.Trim().ToUpperInvariant()
    if ($expectedNorm -notmatch '^[0-9A-F]{64}$') {
        return New-Result '不通过' '行 —' ('传入的哈希不是 64 位十六进制：' + $Expected)
    }
    try {
        $bytes = [System.IO.File]::ReadAllBytes($Path)
        $sha = [System.Security.Cryptography.SHA256]::Create()
        try {
            $hashBytes = $sha.ComputeHash($bytes)
        } finally {
            $sha.Dispose()
        }
        $actual = ([System.BitConverter]::ToString($hashBytes)).Replace('-', '').ToUpperInvariant()
        $detail = '期望=' + $expectedNorm + '；实际=' + $actual
        if ($actual -ne $expectedNorm) {
            return New-Result '不通过' '行 —' ($detail + '；哈希不一致')
        }
        return New-Result '通过' '行 —' ($detail + '；哈希一致')
    } catch {
        return New-Result '不通过' '行 —' ('哈希计算失败：' + $_.Exception.Message)
    }
}

function Test-Encoding {
    param([object]$SpecInfo)
    if ($null -eq $SpecInfo -or -not $SpecInfo.Ok) {
        $reason = '未读取'
        if ($null -ne $SpecInfo) { $reason = $SpecInfo.Error }
        return New-Result '无法判定' '行 —' ('product spec 读取失败：' + $reason)
    }
    $problems = New-Object System.Collections.ArrayList
    if ($SpecInfo.HasUtf8Bom) { [void]$problems.Add('含 UTF-8 BOM') }
    if ($SpecInfo.HasUtf16Bom) { [void]$problems.Add('含 UTF-16 BOM') }
    if (-not $SpecInfo.ValidUtf8) { [void]$problems.Add('不是合法 UTF-8') }
    if ($SpecInfo.HasCr) { [void]$problems.Add('含 CR，不是纯 LF') }
    $detail = '字节=' + $SpecInfo.Bytes + '；UTF-8 BOM=' + (BoolText $SpecInfo.HasUtf8Bom) + '；UTF-16 BOM=' + (BoolText $SpecInfo.HasUtf16Bom) + '；合法 UTF-8=' + (BoolText $SpecInfo.ValidUtf8) + '；含 CR=' + (BoolText $SpecInfo.HasCr)
    if ($problems.Count -gt 0) {
        return New-Result '不通过' '行 —' ($detail + '；异常：' + ($problems -join '；'))
    }
    return New-Result '通过' '行 —' ($detail + '；UTF-8 无 BOM，LF 换行')
}

function Write-LogFile {
    param([string]$Path, [string]$Text)
    try {
        $dir = [System.IO.Path]::GetDirectoryName($Path)
        if (-not [string]::IsNullOrWhiteSpace($dir)) {
            [void][System.IO.Directory]::CreateDirectory($dir)
        }
        $encoding = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($Path, $Text, $encoding)
        return $true
    } catch {
        return $false
    }
}

# ---------------- 主流程 ----------------

$scriptPath = $PSCommandPath
if ([string]::IsNullOrWhiteSpace($scriptPath)) {
    try {
        $scriptPath = $MyInvocation.MyCommand.Path
    } catch {
        $scriptPath = ''
    }
}

$specFull = Get-AbsolutePath $SpecPath
$reqFull = Get-AbsolutePath $RequirementPath
$tplFull = Get-AbsolutePath $TemplatePath
$logFull = Get-AbsolutePath $LogPath
$changeFull = Get-AbsolutePath $ChangeDir
$tmpFull = Get-AbsolutePath $TmpDir

$stageRaw = $Stage
$stageNorm = $stageRaw.Trim().ToLowerInvariant()
$stageValid = ($stageNorm -eq 'product' -or $stageNorm -eq 'full')
if (-not $stageValid) { $stageNorm = 'full' }

$specInfo = Read-TextInfo $specFull
$reqInfo = Read-TextInfo $reqFull
$tplInfo = Read-TextInfo $tplFull

$lines = @()
if ($specInfo.Ok) {
    $lines = @(Split-Lines $specInfo.Text)
}

$prefixInfo = Resolve-AcPrefix -Raw $AcPrefix -SpecPath $specFull -Lines $lines
$blocks = @()
if ($specInfo.Ok -and -not [string]::IsNullOrWhiteSpace($prefixInfo.Prefix)) {
    $blocks = @(Get-AcBlocks $lines $prefixInfo.Prefix)
}
$actualAcCount = @($blocks | Where-Object { $_.Level -eq 4 }).Count
$expectedAcCountText = '未提供'
if ($ExpectedAcCount -gt 0) { $expectedAcCountText = [string]$ExpectedAcCount }

$commandText = $script:InvocationLine.Trim()
if ([string]::IsNullOrWhiteSpace($commandText) -or -not $commandText.Contains('-File')) {
    $cmdParts = New-Object System.Collections.ArrayList
    [void]$cmdParts.Add('powershell.exe')
    [void]$cmdParts.Add('-NoProfile')
    [void]$cmdParts.Add('-ExecutionPolicy')
    [void]$cmdParts.Add('Bypass')
    [void]$cmdParts.Add('-File')
    [void]$cmdParts.Add((Quote-CommandArg $scriptPath))
    if ($PSBoundParameters.ContainsKey('SpecPath')) {
        [void]$cmdParts.Add('-SpecPath')
        [void]$cmdParts.Add((Quote-CommandArg $SpecPath))
    }
    if ($PSBoundParameters.ContainsKey('RequirementPath')) {
        [void]$cmdParts.Add('-RequirementPath')
        [void]$cmdParts.Add((Quote-CommandArg $RequirementPath))
    }
    if ($PSBoundParameters.ContainsKey('TemplatePath')) {
        [void]$cmdParts.Add('-TemplatePath')
        [void]$cmdParts.Add((Quote-CommandArg $TemplatePath))
    }
    if ($PSBoundParameters.ContainsKey('LogPath')) {
        [void]$cmdParts.Add('-LogPath')
        [void]$cmdParts.Add((Quote-CommandArg $LogPath))
    }
    if ($PSBoundParameters.ContainsKey('ChangeDir')) {
        [void]$cmdParts.Add('-ChangeDir')
        [void]$cmdParts.Add((Quote-CommandArg $ChangeDir))
    }
    if ($PSBoundParameters.ContainsKey('TmpDir')) {
        [void]$cmdParts.Add('-TmpDir')
        [void]$cmdParts.Add((Quote-CommandArg $TmpDir))
    }
    if ($PSBoundParameters.ContainsKey('ExpectedRequirementSha256')) {
        [void]$cmdParts.Add('-ExpectedRequirementSha256')
        [void]$cmdParts.Add((Quote-CommandArg $ExpectedRequirementSha256))
    }
    if ($PSBoundParameters.ContainsKey('AcPrefix')) {
        [void]$cmdParts.Add('-AcPrefix')
        [void]$cmdParts.Add((Quote-CommandArg $AcPrefix))
    }
    if ($PSBoundParameters.ContainsKey('Stage')) {
        [void]$cmdParts.Add('-Stage')
        [void]$cmdParts.Add((Quote-CommandArg $Stage))
    }
    if ($PSBoundParameters.ContainsKey('ExpectedAcCount')) {
        [void]$cmdParts.Add('-ExpectedAcCount')
        [void]$cmdParts.Add((Quote-CommandArg ([string]$ExpectedAcCount)))
    }
    $commandText = $cmdParts -join ' '
}

if (-not $specInfo.Ok) {
    Add-Check 'P-00' '' '前置输入与自检命令' '不通过' '行 —' ('product spec 读取失败：' + $specInfo.Error)
    Add-Check 'P-01' '' '首部五字段' '不通过' '行 —' ('product spec 读取失败：' + $specInfo.Error)
    $reason = 'product spec 读取失败（' + $specInfo.Error + '），无法核对'
    Add-Check 'P-02' '' '三部分与模板一致' '无法判定' '行 —' $reason
    Add-Check 'P-03' 'M-28' 'AC 标题格式与编号' '无法判定' '行 —' $reason
    Add-Check 'P-04' 'M-04' 'AC 五段顺序' '无法判定' '行 —' $reason
    Add-Check 'P-05' 'M-02' '场景条数与句式' '无法判定' '行 —' $reason
    Add-Check 'P-06' 'M-10' 'Criterion 六项与数值' '无法判定' '行 —' $reason
    Add-Check 'P-07' 'M-08' '禁用词全文检索' '无法判定' '行 —' $reason
    Add-Check 'P-08' 'M-29' '需求点表摘要与短主题' '无法判定' '行 —' $reason
    Add-Check 'P-09' '' '需求点编号与 AC 挂载' '无法判定' '行 —' $reason
    Add-Check 'P-10' '' '待确认节' '无法判定' '行 —' $reason
    Add-Check 'P-11' '' '无样例、不补造位置' '无法判定' '行 —' $reason
    Add-Check 'P-12' '' '变更目录与 .tmp 白名单' '无法判定' '行 —' $reason
    Add-Check 'P-13' 'M-27' 'requirement 的 SHA256' '无法判定' '行 —' $reason
    Add-Check 'P-14' '' '编码与换行' '无法判定' '行 —' $reason
} else {
    Add-CheckFromScript 'P-00' '' '前置输入与自检命令' {
        Test-Precheck -SpecInfo $specInfo -ReqInfo $reqInfo -TplInfo $tplInfo -LogFull $logFull -CommandText $commandText -StageValue $stageNorm -StageValid $stageValid
    }
    Add-CheckFromScript 'P-01' '' '首部五字段' {
        Test-HeaderFields -Lines $lines -SpecInfo $specInfo -ReqInfo $reqInfo
    }
    Add-CheckFromScript 'P-02' '' '三部分与模板一致' {
        Test-TemplateSections -Lines $lines -TemplateInfo $tplInfo
    }
    Add-CheckFromScript 'P-03' 'M-28' 'AC 标题格式与编号' {
        Test-AcHeadings -Lines $lines -Prefix $prefixInfo.Prefix -ExpectedAcCount $ExpectedAcCount
    }
    Add-CheckFromScript 'P-04' 'M-04' 'AC 五段顺序' {
        Test-AcSegments -Lines $lines -Blocks $blocks
    }
    Add-CheckFromScript 'P-05' 'M-02' '场景条数与句式' {
        Test-Scenes -Lines $lines -Blocks $blocks
    }
    Add-CheckFromScript 'P-06' 'M-10' 'Criterion 六项与数值' {
        Test-Criterion -Lines $lines -Blocks $blocks
    }
    Add-CheckFromScript 'P-07' 'M-08' '禁用词全文检索' {
        Test-BannedWords -Lines $lines
    }
    Add-CheckFromScript 'P-08' 'M-29' '需求点表摘要与短主题' {
        Test-RequirementSummary -Lines $lines -Prefix $prefixInfo.Prefix -ActualAcCount $actualAcCount
    }
    Add-CheckFromScript 'P-09' '' '需求点编号与 AC 挂载' {
        Test-RequirementMount -Lines $lines -Prefix $prefixInfo.Prefix -Blocks $blocks
    }
    Add-CheckFromScript 'P-10' '' '待确认节' {
        Test-PendingSection -Lines $lines
    }
    Add-CheckFromScript 'P-11' '' '无样例、不补造位置' {
        Test-NoSamplePlacement -Lines $lines
    }
    Add-CheckFromScript 'P-12' '' '变更目录与 .tmp 白名单' {
        Test-Scope -SpecFull $specFull -ReqFull $reqFull -ChangeDirFull $changeFull -TmpDirFull $tmpFull -LogFull $logFull -Stage $stageNorm
    }
    Add-CheckFromScript 'P-13' 'M-27' 'requirement 的 SHA256' {
        Test-RequirementHash -Path $reqFull -Expected $ExpectedRequirementSha256
    }
    Add-CheckFromScript 'P-14' '' '编码与换行' {
        Test-Encoding -SpecInfo $specInfo
    }
}

$passCount = @($script:Checks | Where-Object { $_.Verdict -eq '通过' }).Count
$failCount = @($script:Checks | Where-Object { $_.Verdict -eq '不通过' }).Count
$undeterminedCount = @($script:Checks | Where-Object { $_.Verdict -eq '无法判定' }).Count
$failedNames = @($script:Checks | Where-Object { $_.Verdict -eq '不通过' } | ForEach-Object {
    $failTag = '[' + $_.Id + ']'
    if (-not [string]::IsNullOrWhiteSpace($_.MRef)) { $failTag += '[' + $_.MRef + ']' }
    $failTag + ' ' + $_.Name
})
$exitCode = 0
if ($failCount -gt 0) { $exitCode = 1 }

$logLines = New-Object System.Collections.ArrayList
[void]$logLines.Add($commandText)
[void]$logLines.Add('输入：SpecPath=' + $specFull + '；RequirementPath=' + $reqFull + '；TemplatePath=' + $tplFull + '；ChangeDir=' + $changeFull + '；TmpDir=' + $tmpFull + '；Stage=' + $stageNorm + '；实测 AC 条数=' + $actualAcCount + '；期望 AC 条数=' + $expectedAcCountText + '；AC 前缀=' + $prefixInfo.Prefix + '（' + $prefixInfo.Source + '）')
[void]$logLines.Add('【逐项判定】')
foreach ($c in $script:Checks) {
    $tag = '[' + $c.Id + ']'
    if (-not [string]::IsNullOrWhiteSpace($c.MRef)) { $tag += '[' + $c.MRef + ']' }
    [void]$logLines.Add($tag + ' ' + $c.Name + '：' + $c.Verdict + '；' + $c.LineText + '；' + $c.Detail)
}
if ($undeterminedCount -gt 0) {
    $undeterminedNames = @($script:Checks | Where-Object { $_.Verdict -eq '无法判定' } | ForEach-Object { '[' + $_.Id + '] ' + $_.Name })
    [void]$logLines.Add('无法判定 ' + $undeterminedCount + ' 项：' + ($undeterminedNames -join '；'))
}
if ($failCount -gt 0) {
    [void]$logLines.Add('不通过项：' + ($failedNames -join '；'))
}
[void]$logLines.Add('通过 ' + $passCount + ' 项、不通过 ' + $failCount + ' 项')
[void]$logLines.Add('EXIT ' + $exitCode)

$logText = ($logLines -join "`n") + "`n"
$logWritten = $false
if (-not [string]::IsNullOrWhiteSpace($logFull)) {
    $logWritten = Write-LogFile $logFull $logText
}

if (-not $logWritten) {
    $exitCode = 1
    Write-Output ('日志写入失败：' + $logFull)
}
if ($script:Checks.Count -eq 0) {
    $exitCode = 1
    Write-Output '没有产生任何检查结果'
}

$summary = '通过 ' + $passCount + ' 项、不通过 ' + $failCount + ' 项'
if ($undeterminedCount -gt 0) {
    $summary += '，无法判定 ' + $undeterminedCount + ' 项'
}
$summary += '；exit ' + $exitCode
if ($failCount -gt 0) {
    $summary += '；不通过项：' + ($failedNames -join '；')
}
Write-Output $summary
exit $exitCode
