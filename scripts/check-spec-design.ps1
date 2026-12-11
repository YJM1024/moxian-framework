# check-spec-design.ps1
# 设计 spec（design.md 主文件加同目录 design-NN.md 分件）固定自检脚本。
# 运行环境：Windows PowerShell 5.1
#   powershell.exe -NoProfile -ExecutionPolicy Bypass -File check-spec-design.ps1 ...
# 本脚本只读取输入文件，写 -LogPath 指定的日志；不改任何输入文件。
# 参数全部由调用方传入，脚本内不出现绝对路径。

param(
    [string]$SpecPath = '',
    [string]$ProductPath = '',
    [string]$TokensPath = '',
    [string]$TemplatePath = '',
    [string]$LogPath = '',
    [string]$TmpDir = ''
)

$ErrorActionPreference = 'Stop'

# 统一按 UTF-8 输出，避免依赖控制台代码页。
try {
    [Console]::OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {
}
try {
    $OutputEncoding = New-Object System.Text.UTF8Encoding($false)
} catch {
}

$script:Checks = New-Object System.Collections.ArrayList
$script:SpecFull = ''
$script:ProductFull = ''
$script:TokensFull = ''
$script:TemplateFull = ''
$script:LogFull = ''
$script:TmpFull = ''
$script:SpecDir = ''
$script:SpecRead = $null
$script:ProductRead = $null
$script:TokensRead = $null
$script:TemplateRead = $null
$script:Text = ''
$script:Lines = @()
$script:MainLines = @()
$script:Tables = @()
$script:TokensLines = @()
$script:TemplateLines = @()
$script:PartFiles = @()
$script:SpecFiles = @()

function New-Result {
    param([bool]$Pass, [string]$Evidence, [bool]$Undetermined = $false)
    return [pscustomobject]@{
        Pass         = $Pass
        Evidence     = $Evidence
        Undetermined = $Undetermined
    }
}

function Add-Check {
    param([string]$Name, [bool]$Pass, [string]$Evidence, [bool]$Undetermined = $false)
    [void]$script:Checks.Add([pscustomobject]@{
        Name         = $Name
        Pass         = $Pass
        Evidence     = $Evidence
        Undetermined = $Undetermined
    })
}

function Add-CheckFromScript {
    param([string]$Name, [scriptblock]$Body)
    try {
        $r = & $Body
        if ($null -eq $r) {
            Add-Check $Name $false '检查没有返回结果'
        } else {
            Add-Check $Name ([bool]$r.Pass) ([string]$r.Evidence) ([bool]$r.Undetermined)
        }
    } catch {
        Add-Check $Name $false ('检查异常：' + $_.Exception.Message)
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
    if ([System.IO.Path]::IsPathRooted($Path)) {
        return [System.IO.Path]::GetFullPath($Path)
    }
    return [System.IO.Path]::GetFullPath((Join-Path (Get-Location).Path $Path))
}

function Quote-CommandArg {
    param([string]$Value)
    if ($null -eq $Value) { $Value = '' }
    return "'" + ($Value -replace "'", "''") + "'"
}

function Split-Lines {
    param([string]$Text)
    return @([regex]::Split($Text, "\r?\n"))
}

function Read-TextFile {
    param([string]$Path)
    $result = [pscustomobject]@{
        Ok          = $false
        Text        = ''
        Bytes       = $null
        HasUtf8Bom  = $false
        HasUtf16Bom = $false
        ValidUtf8   = $false
        Error       = ''
    }
    try {
        if ([string]::IsNullOrWhiteSpace($Path)) {
            $result.Error = '路径为空'
            return $result
        }
        if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
            $result.Error = '文件不存在'
            return $result
        }
        $bytes = [System.IO.File]::ReadAllBytes($Path)
        $result.Bytes = $bytes
        $result.HasUtf8Bom = ($bytes.Length -ge 3 -and $bytes[0] -eq 239 -and $bytes[1] -eq 187 -and $bytes[2] -eq 191)
        $result.HasUtf16Bom = ($bytes.Length -ge 2 -and (($bytes[0] -eq 255 -and $bytes[1] -eq 254) -or ($bytes[0] -eq 254 -and $bytes[1] -eq 255)))
        $strict = New-Object System.Text.UTF8Encoding($false, $true)
        $text = ''
        try {
            $text = $strict.GetString($bytes)
            $result.ValidUtf8 = $true
        } catch {
            $result.ValidUtf8 = $false
            $text = [System.Text.Encoding]::UTF8.GetString($bytes)
            $result.Error = '不是合法 UTF-8'
        }
        if ($result.HasUtf8Bom -and $text.Length -gt 0 -and [int][char]$text[0] -eq 65279) {
            $text = $text.Substring(1)
        }
        $result.Text = $text
        $result.Ok = $true
        return $result
    } catch {
        $result.Error = $_.Exception.Message
        return $result
    }
}

function Get-Headings {
    param([string[]]$Lines, [int]$Level)
    $out = New-Object System.Collections.ArrayList
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $m = [regex]::Match($Lines[$i], '^(#{1,6})[ \t]+(.*)$')
        if ($m.Success -and $m.Groups[1].Value.Length -eq $Level) {
            [void]$out.Add([pscustomobject]@{
                Text = $m.Groups[2].Value.Trim()
                Line = $i
            })
        }
    }
    return $out
}

function Get-Section {
    param([string[]]$Lines, [string]$HeadingText, [int]$Level)
    $start = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $m = [regex]::Match($Lines[$i], '^(#{1,6})[ \t]+(.*)$')
        if ($m.Success -and $m.Groups[1].Value.Length -eq $Level -and $m.Groups[2].Value.Trim() -eq $HeadingText) {
            $start = $i
            break
        }
    }
    if ($start -lt 0) { return $null }
    $end = $Lines.Count
    for ($j = $start + 1; $j -lt $Lines.Count; $j++) {
        $m2 = [regex]::Match($Lines[$j], '^(#{1,6})[ \t]+')
        if ($m2.Success -and $m2.Groups[1].Value.Length -le $Level) {
            $end = $j
            break
        }
    }
    return [pscustomobject]@{
        Start        = $start
        EndExclusive = $end
    }
}

function Split-TableRow {
    param([string]$Line)
    $t = $Line.Trim()
    if ($t.StartsWith('|')) { $t = $t.Substring(1) }
    if ($t.EndsWith('|')) { $t = $t.Substring(0, $t.Length - 1) }
    $parts = [regex]::Split($t, '(?<!\\)\|')
    $out = New-Object System.Collections.ArrayList
    foreach ($p in $parts) { [void]$out.Add($p.Trim()) }
    return $out
}

function Get-TableList {
    param([string[]]$Lines)
    $tables = New-Object System.Collections.ArrayList
    $i = 0
    while ($i -lt ($Lines.Count - 1)) {
        $headerRaw = $Lines[$i].Trim()
        if (-not ($headerRaw.StartsWith('|') -and $headerRaw.EndsWith('|'))) {
            $i++
            continue
        }
        $sepRaw = $Lines[$i + 1].Trim()
        if (-not ($sepRaw.StartsWith('|') -and $sepRaw.EndsWith('|'))) {
            $i++
            continue
        }
        $sepCells = Split-TableRow $Lines[$i + 1]
        $isSep = ($sepCells.Count -gt 0)
        foreach ($c in $sepCells) {
            if ($c -notmatch '^:?-{2,}:?$') { $isSep = $false; break }
        }
        if (-not $isSep) {
            $i++
            continue
        }
        $headerCells = Split-TableRow $Lines[$i]
        $rows = New-Object System.Collections.ArrayList
        $j = $i + 2
        while ($j -lt $Lines.Count) {
            $rowRaw = $Lines[$j].Trim()
            if (-not ($rowRaw.StartsWith('|') -and $rowRaw.EndsWith('|'))) { break }
            $cells = Split-TableRow $Lines[$j]
            [void]$rows.Add([pscustomobject]@{
                Line  = $j
                Cells = $cells
                Raw   = $rowRaw
            })
            $j++
        }
        [void]$tables.Add([pscustomobject]@{
            HeaderLine  = $i
            HeaderCells = $headerCells
            Rows        = $rows
            Start       = $i
            EndExclusive = $j
        })
        $i = $j
    }
    return $tables
}

function Normalize-Header {
    param([string]$Cell)
    return $Cell.Trim().Trim([char]96).Trim()
}

function Normalize-Value {
    param([string]$Value)
    if ($null -eq $Value) { return '' }
    $s = $Value.Trim().Trim([char]96).Trim()
    $s = $s.ToLowerInvariant()
    $s = $s -replace '["'']', ''
    $s = $s -replace '\s+', ''
    return $s
}

# 从一段文本里取 AC 编号，去重保序。
function Get-AcIds {
    param([string]$Text)
    if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
    return @([regex]::Matches($Text, 'AC-[A-Za-z0-9]+-[0-9]{3}-[0-9]{2}') | ForEach-Object { $_.Value } | Select-Object -Unique)
}

# 去掉正文末尾的空行，供合并时拼接，避免两段内容粘连。
function Get-BodyLines {
    param([string[]]$Lines)
    if ($null -eq $Lines) { return @() }
    $end = $Lines.Count
    while ($end -gt 0 -and [string]$Lines[$end - 1] -eq '') { $end-- }
    if ($end -eq 0) { return @() }
    return @($Lines[0..($end - 1)])
}

# 1. 首部五字段与 product.md 的 SHA256
function Test-HeaderFields {
    try {
        if ($null -eq $script:SpecRead -or -not $script:SpecRead.Ok) {
            $why = '未读取'
            if ($null -ne $script:SpecRead) { $why = $script:SpecRead.Error }
            return New-Result $false ('设计 spec 主文件 design.md 读取失败：' + $why)
        }
        $firstH2 = $script:MainLines.Count
        for ($i = 0; $i -lt $script:MainLines.Count; $i++) {
            if ($script:MainLines[$i] -match '^##[ \t]+') { $firstH2 = $i; break }
        }
        $fields = @('变更号', '文件类型', 'owner 角色', '输入文件', '更新时间')
        $found = @{}
        $lineNos = @{}
        $dup = @()
        for ($i = 0; $i -lt $firstH2; $i++) {
            $m = [regex]::Match($script:MainLines[$i], '^\|[ \t]*(变更号|文件类型|owner 角色|输入文件|更新时间)[ \t]*\|[ \t]*(.*?)[ \t]*\|[ \t]*$')
            if ($m.Success) {
                $name = $m.Groups[1].Value
                $value = $m.Groups[2].Value.Trim().Trim([char]96).Trim()
                if ($found.ContainsKey($name)) {
                    $found[$name] = [string]$found[$name] + '|' + $value
                    $dup += $name
                } else {
                    $found[$name] = $value
                    $lineNos[$name] = $i + 1
                }
            }
        }
        $missing = @()
        $empty = @()
        foreach ($f in $fields) {
            if (-not $found.ContainsKey($f)) {
                $missing += $f
            } elseif ([string]::IsNullOrWhiteSpace([string]$found[$f])) {
                $empty += $f
            }
        }
        $inputVal = ''
        if ($found.ContainsKey('输入文件')) { $inputVal = [string]$found['输入文件'] }
        $hasProduct = ($inputVal -match 'product\.md')
        $hasDesignTree = ($inputVal -match '(设计角色树|specs/contract/design/INDEX\.md)')

        $actual = ''
        if ($null -ne $script:ProductRead -and $script:ProductRead.Ok) {
            $sha = [System.Security.Cryptography.SHA256]::Create()
            try {
                $hashBytes = $sha.ComputeHash($script:ProductRead.Bytes)
            } finally {
                $sha.Dispose()
            }
            $actual = ([System.BitConverter]::ToString($hashBytes)).Replace('-', '').ToUpperInvariant()
        }
        $registered = ''
        $hexes = [regex]::Matches($inputVal, '[0-9A-Fa-f]{64}')
        if ($hexes.Count -gt 0) { $registered = $hexes[0].Value.ToUpperInvariant() }
        $hashOk = ($registered -ne '' -and $actual -ne '' -and $registered -eq $actual)

        $pass = ($missing.Count -eq 0) -and ($empty.Count -eq 0) -and ($dup.Count -eq 0) -and $hasProduct -and $hasDesignTree -and $hashOk
        $parts = @()
        foreach ($f in $fields) {
            if ($found.ContainsKey($f)) {
                $parts += ($f + '（行 ' + $lineNos[$f] + '）')
            } else {
                $parts += ($f + '（缺）')
            }
        }
        $evidence = '首部字段：' + ($parts -join '、')
        if ($missing.Count -gt 0) { $evidence += '；缺失=' + ($missing -join '、') }
        if ($empty.Count -gt 0) { $evidence += '；空值=' + ($empty -join '、') }
        if ($dup.Count -gt 0) { $evidence += '；重复=' + (($dup | Select-Object -Unique) -join '、') }
        $evidence += '；输入文件含 product.md=' + (BoolText $hasProduct) + '、含设计角色树入口=' + (BoolText $hasDesignTree)
        if ($null -eq $script:ProductRead -or -not $script:ProductRead.Ok) {
            $evidence += '；product.md 读取失败，无法实测哈希'
        } else {
            $evidence += '；product.md SHA256 实测=' + $actual + '、登记=' + $registered
        }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 2. 三部分与模板结构、自证节
function Test-TemplateStructure {
    try {
        if ($null -eq $script:TemplateRead -or -not $script:TemplateRead.Ok) {
            $why = '未读取'
            if ($null -ne $script:TemplateRead) { $why = $script:TemplateRead.Error }
            return New-Result $false ('模板读取失败，无法比对：' + $why + '；路径=' + $script:TemplateFull)
        }
        $tplH2 = @(Get-Headings $script:TemplateLines 2)
        $specH2 = @(Get-Headings $script:Lines 2)
        $tplNames = @($tplH2 | ForEach-Object { $_.Text })
        $specNames = @($specH2 | ForEach-Object { $_.Text })
        $problems = @()

        for ($i = 0; $i -lt $tplNames.Count; $i++) {
            if ($i -ge $specH2.Count) {
                $problems += ('缺二级标题「' + $tplNames[$i] + '」')
                continue
            }
            if ($specNames[$i] -ne $tplNames[$i]) {
                $problems += ('第 ' + ($i + 1) + ' 个二级标题为「' + $specNames[$i] + '」（行 ' + ($specH2[$i].Line + 1) + '），模板要求「' + $tplNames[$i] + '」')
            }
        }
        $extras = @()
        if ($specH2.Count -gt $tplH2.Count) {
            for ($i = $tplH2.Count; $i -lt $specH2.Count; $i++) {
                if ($specH2[$i].Text -ne '自证') {
                    $extras += ('「' + $specH2[$i].Text + '」（行 ' + ($specH2[$i].Line + 1) + '）')
                }
            }
        }
        $hasSelf = $false
        $selfLine = -1
        for ($i = 0; $i -lt $specH2.Count; $i++) {
            if ($specH2[$i].Text -eq '自证') {
                $hasSelf = $true
                $selfLine = $specH2[$i].Line
            }
        }
        $selfLast = ($hasSelf -and ($selfLine -eq $specH2[$specH2.Count - 1].Line))
        $selfBody = $false
        if ($hasSelf) {
            for ($i = $selfLine + 1; $i -lt $script:Lines.Count; $i++) {
                if ($script:Lines[$i].Trim() -ne '') { $selfBody = $true; break }
            }
        }
        if (-not $hasSelf) { $problems += '缺「自证」一节' }
        elseif (-not $selfLast) { $problems += ('「自证」不是末尾二级标题（行 ' + ($selfLine + 1) + '）') }
        elseif (-not $selfBody) { $problems += ('「自证」一节没有内容（行 ' + ($selfLine + 1) + '）') }
        if ($extras.Count -gt 0) { $problems += ('多出二级标题：' + ($extras -join '、')) }

        $h3Problems = @()
        for ($p = 0; $p -lt $tplH2.Count; $p++) {
            $tplStart = $tplH2[$p].Line
            $tplEnd = $script:TemplateLines.Count
            if ($p + 1 -lt $tplH2.Count) { $tplEnd = $tplH2[$p + 1].Line }
            $tplH3 = @()
            for ($i = $tplStart + 1; $i -lt $tplEnd; $i++) {
                $m = [regex]::Match($script:TemplateLines[$i], '^###[ \t]+(.*)$')
                if ($m.Success) { $tplH3 += $m.Groups[1].Value.Trim() }
            }
            if ($p -ge $specH2.Count) { continue }
            $specStart = $specH2[$p].Line
            $specEnd = $script:Lines.Count
            if ($p + 1 -lt $specH2.Count) { $specEnd = $specH2[$p + 1].Line }
            $specH3 = @()
            for ($i = $specStart + 1; $i -lt $specEnd; $i++) {
                $m = [regex]::Match($script:Lines[$i], '^###[ \t]+(.*)$')
                if ($m.Success) { $specH3 += $m.Groups[1].Value.Trim() }
            }
            if (($tplH3 -join '|') -ne ($specH3 -join '|')) {
                $h3Problems += ('「' + $tplNames[$p] + '」模板 h3=' + ($tplH3 -join '/') + '，本文 h3=' + ($specH3 -join '/'))
            }
        }
        if ($h3Problems.Count -gt 0) { $problems += ('三级标题与模板不一致：' + ($h3Problems -join '；')) }

        $pass = ($problems.Count -eq 0)
        $tplLineList = @($tplH2 | ForEach-Object { $_.Line + 1 }) -join ','
        $specLineList = @($specH2 | ForEach-Object { $_.Line + 1 }) -join ','
        $evidence = '模板二级标题（行 ' + $tplLineList + '）=' + ($tplNames -join '|') + '；本文二级标题（行 ' + $specLineList + '）=' + ($specNames -join '|') + '；自证节=行 ' + ($selfLine + 1)
        if ($problems.Count -gt 0) { $evidence += '；异常：' + ($problems -join '；') }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 3. AC 承接表
function Test-AcCoverage {
    try {
        if ($null -eq $script:ProductRead -or -not $script:ProductRead.Ok) {
            $why = '未读取'
            if ($null -ne $script:ProductRead) { $why = $script:ProductRead.Error }
            return New-Result $false ('product.md 读取失败，无法核对 AC：' + $why)
        }
        $productIds = @([regex]::Matches($script:ProductRead.Text, 'AC-[A-Za-z0-9]+-[0-9]{3}-[0-9]{2}') | ForEach-Object { $_.Value } | Select-Object -Unique)
        $problems = @()
        if ($productIds.Count -ne 6) {
            $problems += ('product.md 的 AC 数=' + $productIds.Count + '，要求 6')
        }
        $section = Get-Section $script:Lines '设计点承接表' 3
        if ($null -eq $section) {
            return New-Result $false ('未找到「设计点承接表」一节；product.md 的 AC=' + ($productIds -join ','))
        }
        $tableList = @()
        foreach ($t in $script:Tables) {
            if ($t.Start -gt $section.Start -and $t.Start -lt $section.EndExclusive) {
                $tableList += $t
            }
        }
        if ($tableList.Count -eq 0) {
            return New-Result $false ('「设计点承接表」一节没有表格（行 ' + ($section.Start + 1) + '）；product.md 的 AC=' + ($productIds -join ','))
        }
        $rowCount = 0
        $covered = @{}
        $details = @()
        $headerLines = @()
        foreach ($table in $tableList) {
            $headerLines += ($table.HeaderLine + 1)
            $header = @()
            foreach ($c in $table.HeaderCells) { $header += (Normalize-Header $c) }
            $colDesign = -1
            $colPage = -1
            $colInteract = -1
            for ($k = 0; $k -lt $header.Count; $k++) {
                if ($header[$k] -eq '设计点') { $colDesign = $k }
                if ($header[$k] -eq '页面或组件') { $colPage = $k }
                if ($header[$k] -eq '交互说明') { $colInteract = $k }
            }
            foreach ($row in $table.Rows) {
                $rowCount++
                $lineNo = $row.Line + 1
                $ids = @([regex]::Matches($row.Raw, 'AC-[A-Za-z0-9]+-[0-9]{3}-[0-9]{2}') | ForEach-Object { $_.Value } | Select-Object -Unique)
                if ($ids.Count -eq 0) {
                    $problems += ('行 ' + $lineNo + ' 没有 AC 编号')
                    continue
                }
                if ($ids.Count -gt 1) {
                    $problems += ('行 ' + $lineNo + ' 含多个 AC：' + ($ids -join ','))
                }
                foreach ($id in $ids) {
                    if ($productIds -notcontains $id) {
                        $problems += ('行 ' + $lineNo + ' 的 ' + $id + ' 不在 product.md')
                    }
                    if ($covered.ContainsKey($id)) {
                        $covered[$id] = [int]$covered[$id] + 1
                    } else {
                        $covered[$id] = 1
                    }
                }
                if ($colDesign -ge 0 -and $colDesign -lt $row.Cells.Count -and [string]::IsNullOrWhiteSpace([string]$row.Cells[$colDesign])) {
                    $problems += ('行 ' + $lineNo + ' 设计点列为空')
                }
                if ($colPage -ge 0 -and $colPage -lt $row.Cells.Count -and [string]::IsNullOrWhiteSpace([string]$row.Cells[$colPage])) {
                    $problems += ('行 ' + $lineNo + ' 页面或组件列为空')
                }
                if ($colInteract -ge 0 -and $colInteract -lt $row.Cells.Count -and [string]::IsNullOrWhiteSpace([string]$row.Cells[$colInteract])) {
                    $problems += ('行 ' + $lineNo + ' 交互说明列为空')
                }
                $details += ('行 ' + $lineNo + '=' + ($ids -join '/'))
            }
        }
        foreach ($id in $productIds) {
            if (-not $covered.ContainsKey($id)) {
                $problems += ('未承接 ' + $id)
            } elseif ([int]$covered[$id] -ne 1) {
                $problems += ($id + ' 承接 ' + $covered[$id] + ' 次')
            }
        }
        $pass = ($rowCount -gt 0) -and ($problems.Count -eq 0)
        $evidence = 'product.md 的 AC=' + ($productIds -join ',') + '；承接表头行 ' + ($headerLines -join ',') + '；数据行=' + $rowCount + '（' + ($details -join '；') + '）'
        if ($problems.Count -gt 0) { $evidence += '；异常：' + ($problems -join '；') }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 4. 几何与视觉规则表
function Test-GeometryRules {
    try {
        $ruleTables = New-Object System.Collections.ArrayList
        foreach ($t in $script:Tables) {
            $hasSel = $false
            $hasProp = $false
            foreach ($c in $t.HeaderCells) {
                $h = Normalize-Header $c
                if ($h -eq '选择器') { $hasSel = $true }
                if ($h -eq '属性') { $hasProp = $true }
            }
            if ($hasSel -and $hasProp) { [void]$ruleTables.Add($t) }
        }
        if ($ruleTables.Count -eq 0) {
            return New-Result $false '未找到同时含「选择器」「属性」的几何或视觉规则表'
        }
        $expected = @('选择器', '属性', '数值', '单位', '断点', '采样点', '容差')
        $problems = @()
        $details = @()
        $roleTokens = 'button|a|input|select|textarea|tab|tablist|tabpanel|combobox|listbox|option|checkbox|radio|switch|slider|link|textbox|menuitem|menu|dialog|alert|status|progressbar|tree|treeitem|grid|gridcell|row|columnheader|rowheader|heading|img|navigation|main|form|search'
        foreach ($t in $ruleTables) {
            $header = @()
            foreach ($c in $t.HeaderCells) { $header += (Normalize-Header $c) }
            $tableName = '表头行 ' + ($t.HeaderLine + 1)
            for ($k = 0; $k -lt $header.Count; $k++) {
                if ([string]::IsNullOrWhiteSpace([string]$header[$k])) {
                    $problems += ($tableName + ' 第 ' + ($k + 1) + ' 个表头单元格为空')
                }
            }
            $selIdx = -1
            for ($k = 0; $k -lt $header.Count; $k++) {
                if ($header[$k] -eq '选择器') { $selIdx = $k; break }
            }
            $requiredIdx = @{}
            foreach ($name in $expected) {
                $requiredIdx[$name] = -1
                for ($k = 0; $k -lt $header.Count; $k++) {
                    if ($header[$k] -eq $name) { $requiredIdx[$name] = $k; break }
                }
                if ($requiredIdx[$name] -lt 0) {
                    $problems += ($tableName + ' 缺「' + $name + '」列')
                }
            }
            $rowCount = 0
            foreach ($row in $t.Rows) {
                $rowCount++
                $lineNo = $row.Line + 1
                $cells = $row.Cells
                if ($cells.Count -ne $header.Count) {
                    $problems += ('行 ' + $lineNo + ' 有 ' + $cells.Count + ' 列，表头有 ' + $header.Count + ' 列')
                }
                for ($k = 0; $k -lt $cells.Count; $k++) {
                    if ([string]::IsNullOrWhiteSpace([string]$cells[$k])) {
                        $problems += ('行 ' + $lineNo + ' 第 ' + ($k + 1) + ' 列为空')
                    }
                }
                foreach ($name in $expected) {
                    $idx = [int]$requiredIdx[$name]
                    if ($idx -ge 0 -and $idx -ge $cells.Count) {
                        $problems += ('行 ' + $lineNo + ' 缺「' + $name + '」单元格')
                    }
                }
                if ($selIdx -ge 0 -and $selIdx -lt $cells.Count) {
                    $sel = [string]$cells[$selIdx]
                    $scan = $sel -replace '"[^"]*"', '""'
                    $scan = $scan -replace "'[^']*'", "''"
                    if ($scan -match '(^|[^\w-])\.([A-Za-z_][\w-]*)') {
                        $problems += ('行 ' + $lineNo + ' 选择器含类名：' + $sel)
                    }
                    if ($scan -match '(^|[^\w-])#([A-Za-z_][\w-]*)') {
                        $problems += ('行 ' + $lineNo + ' 选择器含 ID：' + $sel)
                    }
                    if ($sel -match ':(first-child|last-child|nth-child|nth-of-type|first-of-type|last-of-type|only-child|only-of-type)\b') {
                        $problems += ('行 ' + $lineNo + ' 选择器含结构位置：' + $sel)
                    }
                    $isData = ($sel -match '\[data-[A-Za-z0-9_-]+')
                    $isRole = ($sel -match '\[role\s*=') -or ($sel -match '(^|[\s>+~,])role\s*=') -or ($sel -match ('^(?:' + $roleTokens + ')\b'))
                    $hasName = ($sel -match 'aria-label') -or ($sel -match 'aria-labelledby') -or ($sel -match '「[^」]+」') -or ($sel -match '\[name\s*=') -or ($sel -match ':text-is\(') -or ($sel -match ':has-text\(')
                    if (-not $isData) {
                        if (-not $isRole) {
                            $problems += ('行 ' + $lineNo + ' 选择器不是 role 加可访问名称，也不是 data-*：' + $sel)
                        } elseif (-not $hasName) {
                            $problems += ('行 ' + $lineNo + ' role 选择器缺可访问名称：' + $sel)
                        }
                    }
                }
            }
            if ($rowCount -eq 0) { $problems += ($tableName + ' 没有数据行') }
            $details += ($tableName + ' 共 ' + $rowCount + ' 行、' + $header.Count + ' 列')
        }
        $pass = ($problems.Count -eq 0)
        $evidence = '规则表=' + $ruleTables.Count + ' 个（' + ($details -join '；') + '）'
        if ($problems.Count -gt 0) {
            $shown = @($problems | Select-Object -First 8)
            $evidence += '；异常 ' + $problems.Count + ' 处：' + ($shown -join '；')
            if ($problems.Count -gt 8) { $evidence += '；其余略' }
        }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 5. 令牌镜像与 var(--…) 覆盖、N/A 与批准人
function Test-TokenMirror {
    try {
        if ($null -eq $script:TokensRead -or -not $script:TokensRead.Ok) {
            $why = '未读取'
            if ($null -ne $script:TokensRead) { $why = $script:TokensRead.Error }
            return New-Result $false ('tokens.css 读取失败：' + $why)
        }
        $cssMap = @{}
        for ($i = 0; $i -lt $script:TokensLines.Count; $i++) {
            $m = [regex]::Match($script:TokensLines[$i], '^\s*(--[A-Za-z0-9_-]+)\s*:\s*([^;]+);')
            if ($m.Success) {
                $cssMap[$m.Groups[1].Value] = [pscustomobject]@{
                    Value = $m.Groups[2].Value.Trim()
                    Line  = $i + 1
                }
            }
        }
        $mirror = $null
        foreach ($t in $script:Tables) {
            $tokenIdx = -1
            $valueIdx = -1
            for ($k = 0; $k -lt $t.HeaderCells.Count; $k++) {
                $h = Normalize-Header $t.HeaderCells[$k]
                if ($h -eq '令牌' -or $h -eq '令牌名' -or $h -eq '名称') { $tokenIdx = $k }
                if ($h -eq '$value' -or $h -eq '值' -or $h -eq '取值') { $valueIdx = $k }
            }
            if ($tokenIdx -ge 0 -and $valueIdx -ge 0) {
                $mirror = $t
                break
            }
        }
        if ($null -eq $mirror) {
            return New-Result $false '未找到令牌镜像表（需含「令牌 / 令牌名」与「$value」表头）'
        }
        $problems = @()
        $unknownTokens = @()
        $mirrorNames = @{}
        $rows = 0
        foreach ($row in $mirror.Rows) {
            $rows++
            $lineNo = $row.Line + 1
            if ($row.Cells.Count -le $tokenIdx -or $row.Cells.Count -le $valueIdx) {
                $problems += ('行 ' + $lineNo + ' 列数不足')
                continue
            }
            $name = [regex]::Match([string]$row.Cells[$tokenIdx], '(--[A-Za-z0-9_-]+)').Value
            $value = [string]$row.Cells[$valueIdx]
            if ($name -eq '') {
                $problems += ('行 ' + $lineNo + ' 令牌列没有 --name')
                continue
            }
            if ([string]::IsNullOrWhiteSpace($value)) {
                $problems += ('行 ' + $lineNo + ' 的 ' + $name + ' 值为空')
            }
            $mirrorNames[$name] = $lineNo
            if (-not $cssMap.ContainsKey($name)) {
                $unknownTokens += ($name + '（行 ' + $lineNo + '）')
                continue
            }
            $a = Normalize-Value $value
            $b = Normalize-Value ([string]$cssMap[$name].Value)
            if ($a -ne $b) {
                $problems += ('行 ' + $lineNo + ' 的 ' + $name + ' 值=' + $value.Trim() + '，tokens.css 行 ' + $cssMap[$name].Line + ' 值=' + $cssMap[$name].Value)
            }
        }
        if ($rows -eq 0) { $problems += '令牌镜像表没有数据行' }

        $varRefs = @{}
        $varMatches = [regex]::Matches($script:Text, 'var\(\s*(--[A-Za-z0-9_-]+)')
        foreach ($m in $varMatches) {
            $n = $m.Groups[1].Value
            if (-not $varRefs.ContainsKey($n)) {
                $lineNo = ([regex]::Split($script:Text.Substring(0, $m.Index), "\r?\n")).Count
                $varRefs[$n] = $lineNo
            }
        }
        foreach ($n in $varRefs.Keys) {
            if (-not $mirrorNames.ContainsKey($n)) {
                $problems += ('正文第 ' + $varRefs[$n] + ' 行引用 ' + $n + '，镜像无同名行')
            }
        }

        $tokenChangePath = ''
        $tokenChangeExists = $false
        if ($script:SpecDir -ne '') {
            $tokenChangePath = Join-Path $script:SpecDir 'token-change.md'
            $tokenChangeExists = (Test-Path -LiteralPath $tokenChangePath -PathType Leaf)
        }
        $tokenSection = Get-Section $script:Lines '令牌与可访问性' 3
        $naLine = -1
        $naReason = ''
        $approverLine = -1
        $approver = ''
        if ($null -ne $tokenSection) {
            for ($i = $tokenSection.Start + 1; $i -lt $tokenSection.EndExclusive; $i++) {
                $line = $script:Lines[$i]
                if ($naLine -lt 0) {
                    $m = [regex]::Match($line, 'N/A\s*[：:]\s*(.*)$')
                    if ($m.Success) {
                        $naLine = $i + 1
                        $naReason = $m.Groups[1].Value.Trim()
                    }
                }
                if ($approverLine -lt 0) {
                    $m = [regex]::Match($line, '批准人\s*[：:]\s*([^。；，\n|]+)')
                    if ($m.Success) {
                        $a = $m.Groups[1].Value.Trim().Trim([char]96).Trim()
                        if ($a -ne '') {
                            $approver = $a
                            $approverLine = $i + 1
                        }
                    }
                }
            }
        }
        if (-not $tokenChangeExists) {
            if ($null -eq $tokenSection) {
                $problems += '未找到「令牌与可访问性」一节，无法核对 N/A'
            } elseif ($naLine -lt 0) {
                $problems += '未命中令牌变更条件，但令牌一节没有「N/A：理由」'
            } else {
                $reasonPart = ($naReason -split '批准人')[0]
                $reasonPart = $reasonPart.Trim().Trim([char]96).Trim()
                $reasonClean = $reasonPart -replace '[\s`，。；、：:（）()]', ''
                if ($reasonClean.Length -lt 2) {
                    $problems += ('行 ' + $naLine + ' 的 N/A 缺理由')
                }
                if ($approverLine -lt 0) {
                    $problems += 'N/A 缺「批准人：」'
                } elseif ($approver -eq '无' -or $approver -eq '—' -or $approver -eq '-') {
                    $problems += ('行 ' + $approverLine + ' 的批准人为空值')
                }
            }
        } elseif ($unknownTokens.Count -gt 0) {
            # 命中令牌变更时新增令牌由 token-change.md 承载，本脚本无法比对文件内容。
            $undeterminedNote = '；新令牌待 token-change.md 人工核对：' + ($unknownTokens -join '、')
        }
        if (-not $tokenChangeExists -and $unknownTokens.Count -gt 0) {
            $problems += ('镜像含 tokens.css 没有的令牌：' + ($unknownTokens -join '、'))
        }

        $pass = ($problems.Count -eq 0)
        $undetermined = $false
        $evidence = '镜像行=' + $rows + '；镜像令牌=' + $mirrorNames.Count + '；正文 var(--…) 引用=' + $varRefs.Count + ' 个'
        if ($tokenSection -ne $null) {
            $evidence += '；N/A 行=' + $naLine + '、批准人行=' + $approverLine
            if ($approver -ne '') { $evidence += '（' + $approver + '）' }
        }
        if ($tokenChangeExists) { $evidence += '；已发现 token-change.md' }
        if ($unknownTokens.Count -gt 0) { $evidence += '；tokens.css 未登记：' + ($unknownTokens -join '、') }
        if ($problems.Count -gt 0) {
            $evidence += '；异常：' + ($problems -join '；')
        } elseif ($tokenChangeExists -and $unknownTokens.Count -gt 0) {
            $undetermined = $true
            $evidence += $undeterminedNote
        }
        return New-Result $pass $evidence $undetermined
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 6. 可访问性七项
function Test-Accessibility {
    try {
        $table = $null
        foreach ($t in $script:Tables) {
            $hasConclusion = $false
            $hasEvidence = $false
            foreach ($c in $t.HeaderCells) {
                $h = Normalize-Header $c
                if ($h.Contains('结论')) { $hasConclusion = $true }
                if ($h.Contains('证据')) { $hasEvidence = $true }
            }
            if ($hasConclusion -and $hasEvidence) {
                if ($null -eq $table -or $t.Rows.Count -eq 7) { $table = $t }
                if ($t.Rows.Count -eq 7) { break }
            }
        }
        if ($null -eq $table) {
            return New-Result $false '未找到可访问性七项表（需同时含「结论」「证据」列）'
        }
        $header = @()
        foreach ($c in $table.HeaderCells) { $header += (Normalize-Header $c) }
        $colConclusion = -1
        $colEvidence = -1
        $colItem = -1
        for ($k = 0; $k -lt $header.Count; $k++) {
            if ($header[$k].Contains('结论')) { $colConclusion = $k }
            if ($header[$k].Contains('证据')) { $colEvidence = $k }
            if ($header[$k] -eq '项' -or $header[$k].Contains('检查项')) { $colItem = $k }
        }
        if ($colItem -lt 0) { $colItem = 0 }
        $items = @('键盘操作', '焦点可见', '可访问名称', '对比度', '错误识别', '减少动效', '目标尺寸')
        $problems = @()
        $found = @{}
        $details = @()
        foreach ($item in $items) {
            $row = $null
            foreach ($r in $table.Rows) {
                $cellText = ''
                if ($colItem -lt $r.Cells.Count) { $cellText = [string]$r.Cells[$colItem] }
                if ($cellText.Contains($item)) { $row = $r; break }
            }
            if ($null -eq $row) {
                foreach ($r in $table.Rows) {
                    if ($r.Raw.Contains($item)) { $row = $r; break }
                }
            }
            if ($null -eq $row) {
                $problems += ('缺「' + $item + '」项')
                continue
            }
            $found[$item] = $row
            $lineNo = $row.Line + 1
            $concl = ''
            $evid = ''
            if ($colConclusion -ge 0 -and $colConclusion -lt $row.Cells.Count) { $concl = [string]$row.Cells[$colConclusion] }
            if ($colEvidence -ge 0 -and $colEvidence -lt $row.Cells.Count) { $evid = [string]$row.Cells[$colEvidence] }
            if ([string]::IsNullOrWhiteSpace($concl)) { $problems += ('行 ' + $lineNo + '「' + $item + '」结论为空') }
            if ([string]::IsNullOrWhiteSpace($evid)) { $problems += ('行 ' + $lineNo + '「' + $item + '」证据落点为空') }
            if ($concl -match '(?<!未)通过') { $problems += ('行 ' + $lineNo + '「' + $item + '」标了「通过」') }
            if ($evid -match '(未产出|待产出|待实现后|本阶段|当前未)') {
                if ($concl -notmatch '待验证') {
                    $problems += ('行 ' + $lineNo + '「' + $item + '」证据未产出但结论未标「待验证」')
                }
            }
            $details += ($item + '@行 ' + $lineNo)
        }
        $tableText = ''
        foreach ($r in $table.Rows) { $tableText += $r.Raw + "`n" }
        foreach ($code in @('1.4.3', '1.4.11', '2.5.8', '2.4.11')) {
            if (-not $tableText.Contains($code)) {
                $problems += ('可访问性表缺 WCAG 条目 ' + $code)
            }
        }
        if ($found.ContainsKey('对比度')) {
            if (-not ([regex]::IsMatch([string]$found['对比度'].Raw, '\d+(?:\.\d+)?\s*:\s*1'))) {
                $problems += ('行 ' + ($found['对比度'].Line + 1) + ' 对比度没有比例数值')
            }
        } else {
            $problems += '缺对比度项，无法核对数值'
        }
        if ($found.ContainsKey('焦点可见')) {
            if (-not ([regex]::IsMatch([string]$found['焦点可见'].Raw, '\d+(?:\.\d+)?\s*(px|%|:\s*1)'))) {
                $problems += ('行 ' + ($found['焦点可见'].Line + 1) + ' 焦点轮廓没有数值')
            }
        } else {
            $problems += '缺焦点可见项，无法核对数值'
        }
        if ($found.ContainsKey('目标尺寸')) {
            if (-not ([regex]::IsMatch([string]$found['目标尺寸'].Raw, '\d'))) {
                $problems += ('行 ' + ($found['目标尺寸'].Line + 1) + ' 目标尺寸没有数值')
            }
        } else {
            $problems += '缺目标尺寸项，无法核对数值'
        }
        $occ = $null
        foreach ($r in $table.Rows) {
            if ($r.Raw.Contains('2.4.11') -or $r.Raw.Contains('遮挡')) {
                $occ = $r
                break
            }
        }
        if ($null -eq $occ) {
            $problems += '没有焦点遮挡（2.4.11）项'
        } elseif (-not ([regex]::IsMatch([string]$occ.Raw, '\d'))) {
            $problems += ('行 ' + ($occ.Line + 1) + ' 焦点遮挡没有数值')
        }
        $pass = ($problems.Count -eq 0)
        $evidence = '七项表头行 ' + ($table.HeaderLine + 1) + '；' + ($details -join '、') + '；WCAG 条目 1.4.3/1.4.11/2.5.8/2.4.11'
        if ($problems.Count -gt 0) { $evidence += '；异常：' + ($problems -join '；') }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 7. 空、加载、错误、权限四类状态与权限入口
function Test-StateCoverage {
    try {
        $section = Get-Section $script:Lines '空态、加载、错误与权限' 3
        if ($null -eq $section) {
            return New-Result $false '未找到「空态、加载、错误与权限」一节'
        }
        $problems = @()
        $cats = @('空态', '加载', '错误', '权限')
        $catLines = @{}
        $catTexts = @{}
        foreach ($c in $cats) {
            $catLines[$c] = @()
            $catTexts[$c] = ''
        }
        foreach ($t in $script:Tables) {
            if ($t.Start -le $section.Start -or $t.Start -ge $section.EndExclusive) { continue }
            $trigIdx = -1
            $showIdx = -1
            for ($k = 0; $k -lt $t.HeaderCells.Count; $k++) {
                $h = Normalize-Header $t.HeaderCells[$k]
                if ($h.Contains('触发')) { $trigIdx = $k }
                if ($h.Contains('界面表现') -or $h.Contains('表现') -or $h.Contains('界面')) { $showIdx = $k }
            }
            foreach ($r in $t.Rows) {
                if ($r.Cells.Count -eq 0) { continue }
                $first = [string]$r.Cells[0]
                foreach ($c in $cats) {
                    if ($first.StartsWith($c) -or $first.Contains($c)) {
                        $catLines[$c] += ($r.Line + 1)
                        $catTexts[$c] += (($t.HeaderCells -join ' ') + "`n" + $r.Raw + "`n")
                        if ($trigIdx -ge 0) {
                            if ($trigIdx -ge $r.Cells.Count -or [string]::IsNullOrWhiteSpace([string]$r.Cells[$trigIdx])) {
                                $problems += ('行 ' + ($r.Line + 1) + ' 的「' + $c + '」触发单元格为空')
                            }
                        }
                        if ($showIdx -ge 0) {
                            if ($showIdx -ge $r.Cells.Count -or [string]::IsNullOrWhiteSpace([string]$r.Cells[$showIdx])) {
                                $problems += ('行 ' + ($r.Line + 1) + ' 的「' + $c + '」表现单元格为空')
                            }
                        }
                        break
                    }
                }
            }
        }
        for ($i = $section.Start + 1; $i -lt $section.EndExclusive; $i++) {
            $line = $script:Lines[$i]
            $m = [regex]::Match($line, '^[ \t]*(?:[-*][ \t]+)?(空态|加载|错误|权限)[ \t]*[：:]')
            if ($m.Success) {
                $c = $m.Groups[1].Value
                $catLines[$c] += ($i + 1)
                $catTexts[$c] += ($line + "`n")
                continue
            }
            $h = [regex]::Match($line, '^####[ \t]+(空态|加载|错误|权限)[ \t]*$')
            if ($h.Success) {
                $c = $h.Groups[1].Value
                $catLines[$c] += ($i + 1)
                $catTexts[$c] += ($line + "`n")
                for ($j = $i + 1; $j -lt $section.EndExclusive; $j++) {
                    if ($script:Lines[$j] -match '^#{1,4}[ \t]+') { break }
                    $catTexts[$c] += ($script:Lines[$j] + "`n")
                }
            }
        }
        $details = @()
        foreach ($c in $cats) {
            if ($catLines[$c].Count -eq 0) {
                $problems += ('缺「' + $c + '」状态')
                continue
            }
            $txt = [string]$catTexts[$c]
            $hasTrigger = ($txt.Contains('触发') -or $txt.Contains('不涉及'))
            $hasShow = ($txt.Contains('界面表现') -or $txt.Contains('展示') -or $txt.Contains('表现') -or $txt.Contains('界面') -or $txt.Contains('渲染') -or $txt.Contains('提示'))
            if (-not $hasTrigger) { $problems += ('「' + $c + '」（行 ' + ($catLines[$c] -join ',') + '）缺触发条件') }
            if (-not $hasShow) { $problems += ('「' + $c + '」（行 ' + ($catLines[$c] -join ',') + '）缺界面表现') }
            $details += ($c + '@行 ' + ($catLines[$c] -join ',') + '（触发=' + (BoolText $hasTrigger) + '，表现=' + (BoolText $hasShow) + '）')
        }
        $permText = [string]$catTexts['权限']
        $entrance = $false
        $positive = '(展示|显示|渲染|保留|提供|给出|设置|主按钮|按钮|入口|链接)[^。；，\n]{0,10}(申请|联系)'
        foreach ($m in [regex]::Matches($permText, $positive)) {
            $start = $m.Index
            $beforeStart = [Math]::Max(0, $start - 4)
            $before = $permText.Substring($beforeStart, $start - $beforeStart)
            if ($before -match '[不无未缺]') { continue }
            $entrance = $true
            break
        }
        if (-not $entrance) {
            $m2 = [regex]::Match($permText, '「\s*(申请|联系)')
            if ($m2.Success) { $entrance = $true }
        }
        if (-not $entrance) {
            if ($catLines['权限'].Count -gt 0) {
                $problems += ('权限错误没有「申请」或「联系」入口（行 ' + ($catLines['权限'] -join ',') + '）')
            } else {
                $problems += '权限错误没有「申请」或「联系」入口'
            }
        }
        $pass = ($problems.Count -eq 0)
        $evidence = '四类状态：' + ($details -join '；') + '；权限入口=' + (BoolText $entrance)
        if ($problems.Count -gt 0) { $evidence += '；异常：' + ($problems -join '；') }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 8. 待验证决策的确认人与验证结果落地
function Test-PendingDecisions {
    try {
        $section = Get-Section $script:Lines '待验证的设计决策' 3
        if ($null -eq $section) {
            return New-Result $false '未找到「待验证的设计决策」一节'
        }
        $table = $null
        foreach ($t in $script:Tables) {
            if ($t.Start -gt $section.Start -and $t.Start -lt $section.EndExclusive) {
                $table = $t
                break
            }
        }
        if ($null -eq $table) {
            $body = @()
            for ($i = $section.Start + 1; $i -lt $section.EndExclusive; $i++) {
                if ($script:Lines[$i].Trim() -ne '') { $body += $script:Lines[$i].Trim() }
            }
            if ($body.Count -eq 0) {
                return New-Result $false ('「待验证的设计决策」一节为空（行 ' + ($section.Start + 1) + '）')
            }
            $t = ($body -join '') -replace '^[-*]\s*', ''
            if ($t -match '^无[。]?$') {
                return New-Result $true ('「待验证的设计决策」为「无」（行 ' + ($section.Start + 1) + '）')
            }
            return New-Result $false ('「待验证的设计决策」没有表格，内容也不是「无」（行 ' + ($section.Start + 1) + '）')
        }
        $problems = @()
        $rowCount = 0
        $details = @()
        foreach ($row in $table.Rows) {
            $rowCount++
            $lineNo = $row.Line + 1
            $missing = @()
            if (-not $row.Raw.Contains('确认人：')) { $missing += '确认人：' }
            if (-not $row.Raw.Contains('验证结果落地：')) { $missing += '验证结果落地：' }
            if ($missing.Count -gt 0) {
                $problems += ('行 ' + $lineNo + ' 缺 ' + ($missing -join '、'))
            }
            $details += ('行 ' + $lineNo)
        }
        if ($rowCount -eq 0) {
            return New-Result $false ('「待验证的设计决策」表格没有数据行（表头行 ' + ($table.HeaderLine + 1) + '）')
        }
        $pass = ($problems.Count -eq 0)
        $evidence = '决策行=' + $rowCount + '（' + ($details -join '、') + '）'
        if ($problems.Count -gt 0) { $evidence += '；异常：' + ($problems -join '；') }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 9. 变更目录文件清单与分件登记
function Test-ChangeDirFiles {
    try {
        if ($script:SpecDir -eq '' -or -not (Test-Path -LiteralPath $script:SpecDir -PathType Container)) {
            return New-Result $false ('变更目录不存在：' + $script:SpecDir)
        }
        $entries = @(Get-ChildItem -LiteralPath $script:SpecDir -Force -ErrorAction Stop)
        $files = @($entries | Where-Object { -not $_.PSIsContainer })
        $subdirs = @($entries | Where-Object { $_.PSIsContainer })
        $names = @($files | ForEach-Object { $_.Name })
        $lower = @($names | ForEach-Object { $_.ToLowerInvariant() })
        $allowed = @('requirement.md', 'product.md', 'design.md', 'status.md')
        $tokenChangeExists = (Test-Path -LiteralPath (Join-Path $script:SpecDir 'token-change.md') -PathType Leaf)
        if ($tokenChangeExists) { $allowed += 'token-change.md' }
        $extras = @()
        for ($i = 0; $i -lt $names.Count; $i++) {
            if ($allowed -contains $lower[$i]) { continue }
            # 分件按正则在目录里匹配，其它命名都算清单外文件。
            if ($lower[$i] -match '^design-[0-9]{2}\.md$') { continue }
            $extras += $names[$i]
        }
        $missing = @()
        foreach ($a in @('requirement.md', 'product.md', 'design.md', 'status.md')) {
            if ($lower -notcontains $a) { $missing += $a }
        }
        $problems = @()
        if ($extras.Count -gt 0) { $problems += ('清单外文件：' + ($extras -join ',')) }
        if ($subdirs.Count -gt 0) { $problems += ('含子目录：' + (($subdirs | ForEach-Object { $_.Name }) -join ',')) }
        if ($missing.Count -gt 0) { $problems += ('缺文件：' + ($missing -join ',')) }

        # 分件编号、首部承接 AC 与主文件索引
        $partNames = @($names | Where-Object { $_ -match '(?i)^design-[0-9]{2}\.md$' } | Sort-Object { [int]([regex]::Match($_, '[0-9]{2}').Value) })
        $partDetails = @()
        if ($partNames.Count -gt 0) {
            $numbers = @($partNames | ForEach-Object { [int]([regex]::Match($_, '[0-9]{2}').Value) })
            $sortedNumbers = @($numbers | Sort-Object)
            $actualSeq = (($sortedNumbers | ForEach-Object { $_.ToString('00') }) -join ',')
            $expectedSeq = ((1..$sortedNumbers.Count | ForEach-Object { $_.ToString('00') }) -join ',')
            if ($actualSeq -ne $expectedSeq) {
                $problems += ('分件编号应从 01 起连续：实际=' + $actualSeq + '，应为=' + $expectedSeq)
            }
            $mainLines = @()
            if ($null -ne $script:SpecRead -and $script:SpecRead.Ok) {
                $mainLines = @(Split-Lines $script:SpecRead.Text)
            }
            foreach ($pn in $partNames) {
                $info = $null
                foreach ($p in $script:PartFiles) {
                    if ($p.Name -eq $pn) { $info = $p; break }
                }
                if ($null -eq $info) {
                    $problems += ('分件未读取：' + $pn)
                    $partDetails += ($pn + '：未读取')
                    continue
                }
                if (-not $info.Read.Ok) {
                    $problems += ('分件读取失败：' + $pn + '（' + $info.Read.Error + '）')
                    $partDetails += ($pn + '：读取失败')
                    continue
                }
                if ($info.AcIds.Count -eq 0) {
                    $problems += ('分件首部缺「承接 AC：」或未写承接 AC：' + $pn)
                    $partDetails += ($pn + '：缺承接 AC')
                } else {
                    $known = @()
                    if ($null -ne $script:ProductRead -and $script:ProductRead.Ok) {
                        $known = @(Get-AcIds $script:ProductRead.Text)
                    }
                    foreach ($id in $info.AcIds) {
                        if ($known.Count -gt 0 -and $known -notcontains $id) {
                            $problems += ('分件 ' + $pn + ' 的承接 AC 不在 product.md：' + $id)
                        }
                    }
                    $indexLine = 0
                    $indexIds = @()
                    for ($i = 0; $i -lt $mainLines.Count; $i++) {
                        if ($mainLines[$i] -notmatch [regex]::Escape($pn)) { continue }
                        $ids = @(Get-AcIds $mainLines[$i])
                        if ($ids.Count -eq 0) { continue }
                        $indexLine = $i + 1
                        $indexIds = $ids
                        break
                    }
                    if ($indexLine -eq 0) {
                        $problems += ('主文件缺分件索引：' + $pn + ' 没有与承接 AC 同处一行的索引')
                        $partDetails += ($pn + '：承接=' + ($info.AcIds -join '/') + '，主文件缺索引')
                    } else {
                        foreach ($id in $info.AcIds) {
                            if ($indexIds -notcontains $id) {
                                $problems += ('主文件索引 ' + $pn + ' 未列出承接 AC：' + $id)
                            }
                        }
                        $partDetails += ($pn + '：承接=' + ($info.AcIds -join '/') + '（主文件索引行 ' + $indexLine + '）')
                    }
                }
            }
        }

        $pass = ($problems.Count -eq 0)
        $evidence = '变更目录=' + $script:SpecDir + '（目录清单，无文档行号）；文件=' + ($names -join ',') + '；子目录=' + (($subdirs | ForEach-Object { $_.Name }) -join ',')
        if ($partNames.Count -gt 0) {
            $evidence += '；分件=' + ($partNames -join ',') + '（' + ($partDetails -join '；') + '）'
        } else {
            $evidence += '；未拆分（无 design-NN.md）'
        }
        if ($problems.Count -gt 0) { $evidence += '；异常：' + ($problems -join '；') }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

# 10. 禁用词与编码
function Test-BannedWordsAndEncoding {
    try {
        $problems = @()
        $hits = @()
        foreach ($w in @('判据', '基本完成', '差不多通过', '应该可以', '暂时通过', '原则通过')) {
            for ($i = 0; $i -lt $script:Lines.Count; $i++) {
                if ($script:Lines[$i].Contains($w)) {
                    $hits += ($w + '（行 ' + ($i + 1) + '）')
                }
            }
        }
        if ($hits.Count -gt 0) { $problems += ('禁用词：' + ($hits -join '、')) }
        $enc = @()
        if ($null -eq $script:SpecRead -or -not $script:SpecRead.Ok) {
            $enc += '主文件 design.md 读取失败'
        } else {
            if ($script:SpecRead.HasUtf8Bom) { $enc += '含 UTF-8 BOM' }
            if ($script:SpecRead.HasUtf16Bom) { $enc += '含 UTF-16 BOM' }
            if (-not $script:SpecRead.ValidUtf8) { $enc += '不是合法 UTF-8' }
            if ($script:SpecRead.Text.Contains("`r")) { $enc += '含 CR（非 LF 换行）' }
        }
        foreach ($p in $script:PartFiles) {
            if ($null -eq $p.Read -or -not $p.Read.Ok) {
                $enc += ('分件 ' + $p.Name + ' 读取失败')
                continue
            }
            if ($p.Read.HasUtf8Bom) { $enc += ('分件 ' + $p.Name + ' 含 UTF-8 BOM') }
            if ($p.Read.HasUtf16Bom) { $enc += ('分件 ' + $p.Name + ' 含 UTF-16 BOM') }
            if (-not $p.Read.ValidUtf8) { $enc += ('分件 ' + $p.Name + ' 不是合法 UTF-8') }
            if ($p.Read.Text.Contains("`r")) { $enc += ('分件 ' + $p.Name + ' 含 CR（非 LF 换行）') }
        }
        if ($enc.Count -gt 0) { $problems += ('编码：' + ($enc -join '、')) }
        $pass = ($problems.Count -eq 0)
        $bomText = '否'
        $lfText = '是'
        $utf8Text = '是'
        if ($null -ne $script:SpecRead -and $script:SpecRead.Ok) {
            if ($script:SpecRead.HasUtf8Bom -or $script:SpecRead.HasUtf16Bom) { $bomText = '是' }
            if ($script:SpecRead.Text.Contains("`r")) { $lfText = '否' }
            if (-not $script:SpecRead.ValidUtf8) { $utf8Text = '否' }
        }
        $evidence = '禁用词命中=' + $hits.Count + ' 处；BOM=' + $bomText + '；LF=' + $lfText + '；UTF-8=' + $utf8Text
        if ($hits.Count -gt 0) { $evidence += '；行号=' + ($hits -join '、') }
        if ($problems.Count -gt 0 -and $enc.Count -gt 0) { $evidence += '；编码异常=' + ($enc -join '、') }
        return New-Result $pass $evidence
    } catch {
        return New-Result $false ('检查异常：' + $_.Exception.Message)
    }
}

function Write-LogFile {
    param([string]$Path, [string]$Text)
    try {
        $dir = [System.IO.Path]::GetDirectoryName($Path)
        if (-not [string]::IsNullOrWhiteSpace($dir)) {
            [void][System.IO.Directory]::CreateDirectory($dir)
        }
        $enc = New-Object System.Text.UTF8Encoding($false)
        [System.IO.File]::WriteAllText($Path, $Text, $enc)
        return $true
    } catch {
        return $false
    }
}

# ---------------- 主流程 ----------------

$scriptPath = $PSCommandPath
if ([string]::IsNullOrWhiteSpace($scriptPath)) {
    try { $scriptPath = $MyInvocation.MyCommand.Path } catch { $scriptPath = '' }
}

$script:SpecFull = Get-AbsolutePath $SpecPath
$script:ProductFull = Get-AbsolutePath $ProductPath
$script:TokensFull = Get-AbsolutePath $TokensPath
$script:TemplateFull = Get-AbsolutePath $TemplatePath
$script:LogFull = Get-AbsolutePath $LogPath
$script:TmpFull = Get-AbsolutePath $TmpDir
if ($script:SpecFull -ne '') {
    $script:SpecDir = [System.IO.Path]::GetDirectoryName($script:SpecFull)
}

try {
    $script:SpecRead = Read-TextFile $script:SpecFull
    $mainOk = ($null -ne $script:SpecRead -and $script:SpecRead.Ok)
    $mainLines = @()
    if ($mainOk) {
        $script:Text = $script:SpecRead.Text
        $script:Lines = @(Split-Lines $script:Text)
        $mainLines = @($script:Lines)
        $script:MainLines = @($mainLines)
    }

    # 主文件之外的 design-NN.md 分件，按序号升序读取；分件数不限。
    $partItems = New-Object System.Collections.ArrayList
    if ($script:SpecDir -ne '' -and (Test-Path -LiteralPath $script:SpecDir -PathType Container)) {
        $partEntries = @(Get-ChildItem -LiteralPath $script:SpecDir -Force -ErrorAction SilentlyContinue |
            Where-Object { (-not $_.PSIsContainer) -and ($_.Name -match '(?i)^design-[0-9]{2}\.md$') } |
            Sort-Object @{ Expression = { [int]([regex]::Match($_.Name, '[0-9]{2}').Value) } }, @{ Expression = { $_.Name } })
        foreach ($entry in $partEntries) {
            $read = Read-TextFile $entry.FullName
            $lines = @()
            if ($read.Ok) { $lines = @(Split-Lines $read.Text) }
            $acIds = @()
            if ($read.Ok) {
                # 「承接 AC：」必须写在分件首部，按前 20 行判定。
                $headLimit = [Math]::Min(20, $lines.Count)
                for ($i = 0; $i -lt $headLimit; $i++) {
                    if ($lines[$i] -match '承接\s*AC\s*[：:]') {
                        $acIds = @(Get-AcIds $lines[$i])
                        break
                    }
                }
            }
            [void]$partItems.Add([pscustomobject]@{
                Name     = $entry.Name
                Number   = [int]([regex]::Match($entry.Name, '[0-9]{2}').Value)
                FullPath = $entry.FullName
                Read     = $read
                Lines    = $lines
                AcIds    = $acIds
            })
        }
    }
    $script:PartFiles = @($partItems)

    # 读取清单：主文件在前，分件按序号在后；命中分件时把正文合并成一份供各项检查使用。
    $script:SpecFiles = New-Object System.Collections.ArrayList
    if ($script:PartFiles.Count -gt 0) {
        $merged = New-Object System.Collections.ArrayList
        if ($mainOk) {
            foreach ($l in @(Get-BodyLines $mainLines)) { [void]$merged.Add($l) }
        }
        foreach ($p in $script:PartFiles) {
            if ($merged.Count -gt 0) { [void]$merged.Add('') }
            foreach ($l in @(Get-BodyLines $p.Lines)) { [void]$merged.Add($l) }
            [void]$script:SpecFiles.Add([pscustomobject]@{
                Name   = $p.Name
                Kind   = 'part'
                AcIds  = $p.AcIds
                ReadOk = $p.Read.Ok
            })
        }
        $script:Lines = @($merged)
        $script:Text = ($script:Lines -join "`n")
    }
    [void]$script:SpecFiles.Insert(0, [pscustomobject]@{
        Name   = 'design.md'
        Kind   = 'main'
        AcIds  = @()
        ReadOk = $mainOk
    })
    if ($mainOk -or $script:PartFiles.Count -gt 0) {
        $script:Tables = @(Get-TableList $script:Lines)
    }
    $script:ProductRead = Read-TextFile $script:ProductFull
    $script:TokensRead = Read-TextFile $script:TokensFull
    if ($script:TokensRead.Ok) {
        $script:TokensLines = @(Split-Lines $script:TokensRead.Text)
    }
    $script:TemplateRead = Read-TextFile $script:TemplateFull
    if ($script:TemplateRead.Ok) {
        $script:TemplateLines = @(Split-Lines $script:TemplateRead.Text)
    }

    Add-CheckFromScript '1. 首部五字段与 product.md SHA256' { Test-HeaderFields }
    Add-CheckFromScript '2. 三部分、模板结构与自证节' { Test-TemplateStructure }
    Add-CheckFromScript '3. AC 承接表' { Test-AcCoverage }
    Add-CheckFromScript '4. 几何与视觉规则表' { Test-GeometryRules }
    Add-CheckFromScript '5. 令牌镜像与 var(--…) 覆盖' { Test-TokenMirror }
    Add-CheckFromScript '6. 可访问性七项' { Test-Accessibility }
    Add-CheckFromScript '7. 空、加载、错误、权限四类状态' { Test-StateCoverage }
    Add-CheckFromScript '8. 待验证决策的确认人与验证结果落地' { Test-PendingDecisions }
    Add-CheckFromScript '9. 变更目录文件清单与分件登记' { Test-ChangeDirFiles }
    Add-CheckFromScript '10. 禁用词与编码' { Test-BannedWordsAndEncoding }
} catch {
    Add-Check '脚本执行' $false ('未预期异常：' + $_.Exception.Message)
}

if ($script:Checks.Count -eq 0) {
    Add-Check '脚本执行' $false '没有产生任何检查结果'
}

$passCount = @($script:Checks | Where-Object { $_.Pass -and (-not $_.Undetermined) }).Count
$failCount = @($script:Checks | Where-Object { (-not $_.Pass) -and (-not $_.Undetermined) }).Count
$undeterminedCount = @($script:Checks | Where-Object { $_.Undetermined }).Count
$failedChecks = @($script:Checks | Where-Object { (-not $_.Pass) -and (-not $_.Undetermined) })
$undeterminedChecks = @($script:Checks | Where-Object { $_.Undetermined })
$code = 0
if ($failCount -gt 0) { $code = 1 }

$quoteScript = Quote-CommandArg $scriptPath
$quoteSpec = Quote-CommandArg $script:SpecFull
$quoteProduct = Quote-CommandArg $script:ProductFull
$quoteTokens = Quote-CommandArg $script:TokensFull
$quoteTemplate = Quote-CommandArg $script:TemplateFull
$quoteLog = Quote-CommandArg $script:LogFull
$quoteTmp = Quote-CommandArg $script:TmpFull
$commandText = 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File ' + $quoteScript +
    ' -SpecPath ' + $quoteSpec +
    ' -ProductPath ' + $quoteProduct +
    ' -TokensPath ' + $quoteTokens +
    ' -TemplatePath ' + $quoteTemplate +
    ' -LogPath ' + $quoteLog +
    ' -TmpDir ' + $quoteTmp

$nl = "`n"
$logLines = New-Object System.Collections.ArrayList
[void]$logLines.Add('【命令原文】')
[void]$logLines.Add($commandText)
[void]$logLines.Add('【读取文件】')
foreach ($f in $script:SpecFiles) {
    $fileLine = $f.Name + '：'
    if ($f.Kind -eq 'main') {
        $fileLine += '主文件'
    } else {
        $fileLine += '分件'
        if ($f.AcIds.Count -gt 0) {
            $fileLine += '；承接 AC：' + ($f.AcIds -join '、')
        } else {
            $fileLine += '；承接 AC：缺'
        }
    }
    if (-not $f.ReadOk) { $fileLine += '；读取失败' }
    [void]$logLines.Add($fileLine)
}
$splitText = '未拆分'
if ($script:PartFiles.Count -gt 0) { $splitText = '已拆分，分件 ' + $script:PartFiles.Count + ' 个' }
[void]$logLines.Add('合计：读取 ' + $script:SpecFiles.Count + ' 个文件（' + $splitText + '）')
[void]$logLines.Add('【逐项判定】')
foreach ($c in $script:Checks) {
    $verdict = '不通过'
    if ($c.Undetermined) {
        $verdict = '无法判定'
    } elseif ($c.Pass) {
        $verdict = '通过'
    }
    [void]$logLines.Add($c.Name + '：' + $c.Evidence + '；结论：' + $verdict)
}
[void]$logLines.Add('【结果】')
[void]$logLines.Add('通过 ' + $passCount + ' 项、不通过 ' + $failCount + ' 项、无法判定 ' + $undeterminedCount + ' 项')
if ($failCount -gt 0) {
    [void]$logLines.Add('不通过项：' + (($failedChecks | ForEach-Object { $_.Name }) -join '；'))
}
if ($undeterminedCount -gt 0) {
    [void]$logLines.Add('无法判定项：' + (($undeterminedChecks | ForEach-Object { $_.Name }) -join '；'))
}
[void]$logLines.Add('【exit code】')
[void]$logLines.Add('EXIT ' + $code)
$logText = ($logLines -join $nl) + $nl

$logWriteOk = $false
if (-not [string]::IsNullOrWhiteSpace($script:LogFull)) {
    $logWriteOk = Write-LogFile $script:LogFull $logText
}
if (-not $logWriteOk) {
    $code = 1
    Write-Output $logText
    exit $code
}

$summary = '通过 ' + $passCount + ' 项、不通过 ' + $failCount + ' 项、无法判定 ' + $undeterminedCount + ' 项，EXIT ' + $code
if ($failCount -gt 0) {
    $summary += '；不通过项编号：' + (($failedChecks | ForEach-Object { ($_.Name -split '\.')[0] }) -join '、')
}
if ($undeterminedCount -gt 0) {
    $summary += '；无法判定项：' + (($undeterminedChecks | ForEach-Object { $_.Name }) -join '；')
}
Write-Output $summary
exit $code
