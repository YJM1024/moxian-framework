#!/usr/bin/env node
// 五份 spec 的机器检查：验收标准结构、类型、覆盖、错误顺序、禁用词、首部状态、
// 文件引用、哈希、章节结构、跨文件口径。用法：node check-specs.mjs <变更目录> [--project-root 路径] [--json 文件]
// 检查项：AC-STRUCT、AC-TYPE、AC-COVER、ERR-ORDER、BAN-WORD、HDR-STATE、
// REF-BOUND、REF-MISS、REF-DRIFT、HASH-STALE、SEC-MISS、CONV-CONFLICT。
// 行号口径：行号与行数一律按物理行（末尾空行不计），不使用非空行口径；
// 项目根只来自 --project-root；没有该参数时不解析外部引用，直接记 REF-EXT SKIP，
// 视为独立基线（纯 spec 检查），不从目录层级或 spec 里的绝对路径猜项目根。
import { readFileSync, writeFileSync, existsSync, statSync, mkdirSync } from 'node:fs'
import { resolve, join, dirname, isAbsolute, basename, relative } from 'node:path'
import { createHash } from 'node:crypto'

const SPEC_FILES = ['product.md', 'design.md', 'tech.md', 'frontend.md', 'backend.md']
const AC_FIELDS = ['Trigger', 'Observe', 'Criterion', 'Script', 'Owner']
const BAN_WORDS = ['台账', '台帐', '判据', '冻结']
const KNOWN_EXT = /\.(?:md|go|tsx|ts|css|json|mjs|cjs|js|jsx|ps1|sh|py|bat|cmd|txt|ya?ml|toml|html|svg|png)$/i
const CODE_EXT = /\.(?:css|tsx?|jsx?|go|py|sh|ps1|mjs|cjs)$/i
const PATH_PREFIX = /^(?:specs|docs|backend|frontend|design|scripts|archive|deploy|evals|harness|skeleton)[\\/]/
const AC_ID_SOURCE = 'AC-[A-Za-z0-9]+(?:-\\d+)+'
const ROLE_SECTIONS = {
  'product.md': { '3.1': /影响/, '3.2': /回写/, '3.3': /派单/ },
  'design.md': { '3.1': /影响/, '3.2': /回写/, '3.3': /派单/ },
  'tech.md': { '3.1': /改动定位/, '3.2': /影响/, '3.3': /回写/, '3.4': /派单/ },
  'frontend.md': { '3.1': /改动定位/, '3.2': /测试结果与证据/, '3.3': /影响/, '3.4': /回写/, '3.5': /派单/ },
  'backend.md': { '3.1': /改动定位/, '3.2': /测试结果与证据/, '3.3': /影响/, '3.4': /回写/, '3.5': /派单/ },
}
const CN_NUM = { 零: 0, 一: 1, 二: 2, 两: 2, 三: 3, 四: 4, 五: 5, 六: 6, 七: 7, 八: 8, 九: 9, 十: 10 }

function relFile(file) {
  const rel = relative(process.cwd(), file)
  return rel && !rel.startsWith('..') ? rel.split('\\').join('/') : file
}

function splitTableRow(line) {
  let text = String(line || '').trim()
  if (text.startsWith('|')) text = text.slice(1)
  if (text.endsWith('|')) text = text.slice(0, -1)
  const cells = []
  let cell = ''
  let inCode = false
  for (let i = 0; i < text.length; i += 1) {
    const ch = text[i]
    if (ch === '`') inCode = !inCode
    if (ch === '|' && !inCode) {
      cells.push(cell.trim())
      cell = ''
    } else {
      cell += ch
    }
  }
  cells.push(cell.trim())
  return cells
}

function stripTicks(text) {
  return String(text || '').replace(/`/g, '').trim()
}

function stripParentheticals(text) {
  return String(text || '').replace(/（[^）]*）|\([^)]*\)/g, ' ')
}

function isYear(n) {
  return (n >= 1900 && n <= 2099) || (n >= 0 && n <= 31 && false)
}

function matchAcIds(text) {
  return [...String(text || '').matchAll(new RegExp(AC_ID_SOURCE, 'g'))].map((m) => m[0])
}

function parseLineSpecs(text, options = {}) {
  const nums = new Set()
  const ranges = []
  const source = String(text || '')
    .replace(new RegExp(AC_ID_SOURCE, 'g'), ' ')
    .replace(/AC-\d+/g, ' ')
    .replace(/sha256/gi, ' ')
    .replace(/\b[0-9a-fA-F]{64}\b/g, ' ')
  const rangeRe = /第\s*(\d+)\s*(?:至|到|[-–—~])\s*(\d+)\s*行/g
  for (const m of source.matchAll(rangeRe)) {
    const a = Number(m[1])
    const b = Number(m[2])
    nums.add(a)
    nums.add(b)
    ranges.push([a, b])
  }
  const singleRe = /第\s*(\d+)\s*行/g
  for (const m of source.matchAll(singleRe)) {
    const n = Number(m[1])
    if (!isYear(n)) nums.add(n)
  }
  if (options.bareRanges) {
    const bareRe = /(?:^|[^\dA-Za-z])(\d{1,5})\s*[-–—~]\s*(\d{1,5})(?![\dA-Za-z])/g
    for (const m of source.matchAll(bareRe)) {
      const a = Number(m[1])
      const b = Number(m[2])
      if (isYear(a) || isYear(b)) continue
      nums.add(a)
      nums.add(b)
      ranges.push([a, b])
    }
    for (const m of source.matchAll(/(?:^|[^\dA-Za-z])(\d{1,5})(?=[、,，;；\s]|$)/g)) {
      const n = Number(m[1])
      if (!isYear(n)) nums.add(n)
    }
  }
  return { nums: [...nums].sort((a, b) => a - b), ranges }
}

function parseTableLineCell(cell) {
  const parsed = parseLineSpecs(cell, { bareRanges: true })
  const nums = new Set(parsed.nums)
  const clean = stripParentheticals(cell)
    .replace(/之后|附近|以前|以后|起|止|前|后/g, ' ')
    .trim()
  if (/^[\s\d、,，;；\-–—~至到]+$/.test(clean) && /\d/.test(clean)) {
    for (const n of parseBareSpec(clean)) nums.add(n)
  }
  return { nums: [...nums].sort((a, b) => a - b), ranges: parsed.ranges }
}

function parseBareSpec(text) {
  const out = new Set()
  for (const part of String(text || '').split(/[、,，;；\s]+/)) {
    if (!part) continue
    const range = part.match(/^(\d+)\s*[-–—~]\s*(\d+)$/)
    if (range) {
      out.add(Number(range[1]))
      out.add(Number(range[2]))
    } else if (/^\d+$/.test(part)) {
      out.add(Number(part))
    }
  }
  return [...out].filter((n) => Number.isInteger(n) && n > 0)
}

function isPathCandidate(token) {
  const raw = stripTicks(token)
  if (!raw || raw.length > 400) return false
  if (/^N\/A$/i.test(raw)) return false
  if (raw.includes('://') || /^(GET|POST|PUT|PATCH|DELETE)\s+/i.test(raw)) return false
  if (/^\/api\//.test(raw) || /^\/sessions\//.test(raw)) return false
  if (/[<>{}]/.test(raw)) return false
  if (/^[@#]/.test(raw)) return false
  if (raw.startsWith('-') && !/^-[A-Za-z]:/.test(raw)) return false
  const pathPart = raw.replace(/:\d+(?:-\d+)?$/, '')
  if (/^[A-Za-z]:[\\/]/.test(pathPart) || /^\\\\/.test(pathPart)) return true
  if (KNOWN_EXT.test(pathPart)) return true
  if ((pathPart.includes('/') || pathPart.includes('\\')) && PATH_PREFIX.test(pathPart)) return true
  // 裸文件名（dispatch.md 等）由 KNOWN_EXT 收；带斜杠但没有前缀/扩展名的字段列表不当路径。
  return false
}

function findBacktickTokens(line) {
  const out = []
  for (const m of line.matchAll(/`([^`\n]+)`/g)) {
    out.push({ raw: m[1].trim(), index: m.index, end: m.index + m[0].length })
  }
  return out
}

function findBarePathTokens(line) {
  const masked = line.replace(/`[^`\n]*`/g, (text) => ' '.repeat(text.length))
  const out = []
  const patterns = [
    /[A-Za-z]:\\[^\s，。；、）)]+/g,
    /(?:^|[\s|（(、；;])((?:[\w.-]+[\\/])+[\w.-]+\.(?:md|go|tsx|ts|css|json|mjs|cjs|js|jsx|ps1|sh|py|bat|cmd|txt|ya?ml))/g,
    /(?:^|[\s|（(、；;])([\w.-]+\.(?:md|go|tsx|ts|css|json|mjs|cjs|js|jsx|ps1|sh|py|bat|cmd|txt|ya?ml))/g,
  ]
  for (const re of patterns) {
    for (const m of masked.matchAll(re)) {
      const raw = (m[1] || m[0]).trim()
      const index = m.index + Math.max(0, m[0].indexOf(raw))
      out.push({ raw, index, end: index + raw.length })
    }
  }
  return out
}

function findSectionRefs(text) {
  const out = new Set()
  for (const m of String(text || '').matchAll(/§\s*(\d+(?:\.\d+)*)/g)) out.add(m[1])
  for (const m of String(text || '').matchAll(/第\s*([0-9][0-9.、,，和及\s]*?)\s*节/g)) {
    for (const part of m[1].split(/[、,，和及\s]+/)) {
      if (/^\d+(?:\.\d+)*$/.test(part)) out.add(part)
    }
  }
  return [...out]
}

function hasHeading(lines, number) {
  const escaped = number.replace(/\./g, '\\.')
  const re = new RegExp('^#{1,6}\\s+' + escaped + '(?:[.、．\\s]|$)')
  return lines.some((line) => re.test(line.trim()))
}

function collectPathTokens(line) {
  const tokens = [...findBacktickTokens(line), ...findBarePathTokens(line)]
  const seen = new Set()
  const out = []
  for (const token of tokens) {
    if (!isPathCandidate(token.raw)) continue
    const key = token.index + '|' + token.raw
    if (seen.has(key)) continue
    seen.add(key)
    out.push(token)
  }
  return out.sort((a, b) => a.index - b.index)
}

function parseACBlocks(lines) {
  const blocks = []
  let cur = null
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i]
    let head = line.match(new RegExp('^\\s*-\\s*\\*\\*(' + AC_ID_SOURCE + ')\\s+([^*]+?)\\*\\*\\s*$'))
    if (!head) head = line.match(new RegExp('^\\s*-\\s+(' + AC_ID_SOURCE + ')\\s+(.+?)\\s*$'))
    if (!head) head = line.match(new RegExp('^#{3,6}\\s+(' + AC_ID_SOURCE + ')\\s+(.+?)\\s*$'))
    if (head) {
      cur = { id: head[1], title: head[2].trim(), line: i + 1, fields: {}, fieldLines: {} }
      blocks.push(cur)
      continue
    }
    if (!cur) continue
    if (/^##\s+/.test(line) || /^###\s+/.test(line) || /^-\s+/.test(line)) {
      cur = null
      continue
    }
    const field = line.match(/^\s*-\s*(Trigger|Observe|Criterion|Script|Owner)[:：]\s*(.*)$/)
    if (field) {
      cur.fields[field[1]] = field[2].trim()
      cur.fieldLines[field[1]] = i + 1
    }
  }
  return blocks
}

function parseHeader(lines) {
  const map = new Map()
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i]
    if (/^##\s+/.test(line.trim())) break
    const bullet = line.match(/^\s*-\s*([^：:]{1,24})[：:]\s*(.*)$/)
    if (bullet) {
      map.set(bullet[1].trim(), { value: bullet[2].trim(), line: i + 1 })
      continue
    }
    if (line.trim().startsWith('|')) {
      const cells = splitTableRow(line)
      if (cells.length >= 2 && cells[0]) map.set(cells[0].trim(), { value: cells[1].trim(), line: i + 1 })
    }
  }
  return map
}

function findAcceptanceList(name, lines, productACs) {
  if (name === 'product.md') {
    return { found: true, line: productACs.length ? productACs[0].line : 1, acs: new Set(productACs.map((ac) => ac.id)) }
  }
  const acs = new Set()
  let found = false
  let firstLine = 1
  const addIds = (text) => {
    for (const id of matchAcIds(text)) acs.add(id)
  }
  for (let i = 0; i < lines.length; i += 1) {
    const line = lines[i]
    if (/^\*\*\s*验收/.test(line.trim())) {
      found = true
      if (firstLine === 1) firstLine = i + 1
      for (let j = i + 1; j < lines.length; j += 1) {
        const next = lines[j]
        if (/^#{2,4}\s+/.test(next) || /^\*\*[^*]+\*\*\s*$/.test(next.trim())) break
        addIds(next)
      }
    }
    if (/^\s*-\s*验收[:：]/.test(line)) {
      found = true
      if (firstLine === 1) firstLine = i + 1
      addIds(line)
      const indent = (line.match(/^\s*/) || [''])[0].length
      for (let j = i + 1; j < lines.length; j += 1) {
        const next = lines[j]
        if (/^#{2,4}\s+/.test(next)) break
        const nextIndent = (next.match(/^\s*/) || [''])[0].length
        if (/^\s*-\s*(?:目标|要求|理由|验收|边界)/.test(next) && nextIndent <= indent) break
        if (/^\s*-\s*/.test(next) && nextIndent < indent) break
        if (nextIndent > indent) addIds(next)
        else break
      }
    }
    if (/^#{2,4}\s+.*验收清单/.test(line)) {
      found = true
      if (firstLine === 1) firstLine = i + 1
      for (let j = i + 1; j < lines.length; j += 1) {
        if (/^#{2,4}\s+/.test(lines[j])) break
        addIds(lines[j])
      }
    }
  }
  return { found, line: firstLine, acs }
}

function findSection2(lines) {
  const start = lines.findIndex((line) => /^##\s+2[.、\s]/.test(line))
  if (start < 0) return ''
  let end = lines.length
  for (let i = start + 1; i < lines.length; i += 1) {
    if (/^##\s+3[.、\s]/.test(lines[i])) {
      end = i
      break
    }
  }
  return lines.slice(start, end).join('\n')
}

function normalizeApiPath(raw) {
  let path = stripTicks(raw).trim()
  path = path.replace(/[，。；、）)\]]+$/g, '')
  path = path.split('?')[0]
  path = path.replace(/^(GET|POST|PUT|PATCH|DELETE)\s+/i, '')
  path = path.replace(/\/:[A-Za-z_][A-Za-z0-9_]*/g, '/{param}')
  path = path.replace(/\/\{[^}/]+\}/g, '/{param}')
  return path
}

function okRef(path) {
  try {
    const st = statSync(path)
    return { status: 'ok', path, isFile: st.isFile() }
  } catch {
    return { status: 'missing' }
  }
}

// 项目根只来自 --project-root：没有参数时项目模式关闭，外部引用一律记 REF-EXT SKIP，
// 不从变更目录的层级或 spec 里的绝对路径反推。显式根同时用根本身与父目录做解析起点，
// 兼容带一层包装目录的引用；不按固定目录名猜。
function projectRoots(root) {
  const roots = [root]
  const parent = dirname(root)
  if (parent && parent !== root) roots.push(parent)
  return [...new Set(roots)]
}

function detectProject(explicitRoot) {
  const root = resolve(explicitRoot)
  return { codeRoot: root, roots: projectRoots(root), explicit: true }
}

function buildVocabulary(specs) {
  const vocab = new Map()
  for (const spec of specs.values()) {
    for (const token of collectPathTokens(spec.text)) {
      const raw = stripTicks(token.raw).replace(/:\d+(?:-\d+)?$/, '').replace(/\\/g, '/')
      if (!raw || !raw.includes('/') || raw.endsWith('/')) continue
      if (raw.includes('*') || raw.includes('{')) continue
      const key = raw.split('/').pop().toLowerCase()
      if (!key) continue
      if (!vocab.has(key)) vocab.set(key, new Set())
      vocab.get(key).add(raw)
    }
  }
  return vocab
}

function makeResolver(changeDir, project, vocab) {
  const cache = new Map()
  return function resolveRef(rawValue) {
    const raw = stripTicks(rawValue).replace(/:\d+(?:-\d+)?$/, '').trim()
    if (!raw) return { status: 'missing' }
    if (cache.has(raw)) return cache.get(raw)
    let result
    if (isAbsolute(raw)) {
      // 没有显式项目根时，绝对路径也属于外部引用，只记 REF-EXT SKIP，不解析、不判错。
      result = project ? okRef(raw) : { status: 'external' }
    } else if (!project) {
      // 独立基线（只有五份 spec、没有代码树）：只在变更目录内解析，其余外部引用只记 SKIP。
      const local = join(changeDir, raw)
      result = existsSync(local) ? okRef(local) : { status: 'external' }
    } else {
      const { roots } = project
      const normalized = raw.replace(/\\/g, '/')
      const candidates = []
      const push = (file) => {
        if (file && !candidates.includes(file)) candidates.push(file)
      }
      push(join(changeDir, raw))
      if (normalized.includes('/')) {
        for (const root of roots) push(join(root, raw))
      } else {
        const alone = vocab.get(normalized.toLowerCase()) || vocab.get(basename(normalized).toLowerCase())
        if (alone && alone.size === 1) {
          const only = [...alone][0]
          if (isAbsolute(only)) push(only)
          else {
            push(join(changeDir, only))
            for (const root of roots) push(join(root, only))
          }
        } else {
          // 裸文件名在词汇表里找不到或不唯一：不按 basename 全盘搜索，只在已识别的根里试。
          for (const root of roots) push(join(root, raw))
        }
      }
      let found = null
      for (const file of candidates) {
        if (existsSync(file)) {
          found = file
          break
        }
      }
      result = found ? okRef(found) : { status: 'missing' }
    }
    cache.set(raw, result)
    return result
  }
}

function main() {
  const args = process.argv.slice(2)
  let jsonArg = null
  let rootArg = null
  let jsonSeen = false
  let rootSeen = false
  const positional = []
  for (let i = 0; i < args.length; i += 1) {
    const arg = args[i]
    if (arg === '--json') {
      jsonSeen = true
      jsonArg = args[i + 1] || null
      i += 1
    } else if (arg.startsWith('--json=')) {
      jsonSeen = true
      jsonArg = arg.slice('--json='.length)
    } else if (arg === '--project-root') {
      rootSeen = true
      rootArg = args[i + 1] || null
      i += 1
    } else if (arg.startsWith('--project-root=')) {
      rootSeen = true
      rootArg = arg.slice('--project-root='.length)
    } else {
      positional.push(arg)
    }
  }
  if (!positional.length) {
    console.error('用法：node check-specs.mjs <变更目录> [--project-root 路径] [--json 文件]')
    return 2
  }
  if (jsonSeen && !jsonArg) {
    console.error('--json 缺少文件路径')
    return 2
  }
  if (rootSeen && !rootArg) {
    console.error('--project-root 缺少目录路径')
    return 2
  }
  const changeDir = resolve(positional[0])
  if (!existsSync(changeDir)) {
    console.error(`变更目录不存在：${changeDir}`)
    return 2
  }
  if (rootArg) {
    const rootPath = resolve(rootArg)
    let isDir = false
    try {
      isDir = statSync(rootPath).isDirectory()
    } catch {
      isDir = false
    }
    if (!isDir) {
      console.error(`项目根不存在或不是目录：${rootPath}`)
      return 2
    }
  }
  const issues = []
  const skips = []
  const addIssue = (code, file, line, message) => issues.push({ code, file: relFile(file), line, message })
  const addSkip = (code, file, line, message) => skips.push({ code, file: relFile(file), line, message })

  const specs = new Map()
  for (const name of SPEC_FILES) {
    const file = join(changeDir, name)
    if (!existsSync(file)) {
      addIssue('SEC-MISS', name, 1, `缺少 ${name}`)
      continue
    }
    const text = readFileSync(file, 'utf8')
    specs.set(name, { file, text, lines: text.split(/\r?\n/) })
  }
  if (!specs.size) return 2

  const project = rootArg ? detectProject(rootArg) : null
  const vocab = buildVocabulary(specs)
  const resolveRef = makeResolver(changeDir, project, vocab)
  const fileLines = new Map()
  const getLines = (file) => {
    if (!fileLines.has(file)) fileLines.set(file, readFileSync(file, 'utf8').split(/\r?\n/))
    return fileLines.get(file)
  }

  const product = specs.get('product.md')
  const productACs = product ? parseACBlocks(product.lines) : []

  // 收集带行号或节号的文件引用；表格按「文件 / 行号」列成对读取，正文按路径到下一个路径的片段读取。
  const makeRecordCollector = (spec) => {
    const lines = spec.lines
    const records = []
    const seen = new Set()
    const addRecord = (line, raw, nums, sections, text) => {
      if (!raw) return
      // 「当前 180 行」这类登记也是行号断言，先收进来，代码文件再按物理行核。
      const claims = [...new Set([...String(text || '').matchAll(/(?:当前|为|共|计)\s*(\d+)\s*行(?!\s*至)/g)].map((m) => Number(m[1])))].sort((a, b) => a - b)
      const parsedNums = [...new Set(nums)].sort((a, b) => a - b)
      const allNums = [...new Set([...parsedNums, ...claims])].sort((a, b) => a - b)
      if (!allNums.length && !sections.length) return
      const key = `${line}|${raw}|${allNums.join(',')}|${sections.join(',')}`
      if (seen.has(key)) return
      seen.add(key)
      records.push({ line, raw, nums: parsedNums, claims, sections, text: text || '' })
    }
    let pending = null
    let tableHeader = null
    for (let i = 0; i < lines.length; i += 1) {
      const line = lines[i]
      const lineNo = i + 1
      const cells = line.trim().startsWith('|') ? splitTableRow(line) : []
      if (line.trim().startsWith('|') && i + 1 < lines.length && /^\s*\|?\s*:?-{3,}/.test(lines[i + 1])) {
        tableHeader = cells
        i += 1
        continue
      }
      if (tableHeader && line.trim().startsWith('|')) {
        const fileCol = tableHeader.findIndex((cell) => /文件/.test(cell))
        const lineCol = tableHeader.findIndex((cell) => /行号/.test(cell))
        if (fileCol >= 0 && lineCol >= 0) {
          const raw = stripTicks(cells[fileCol] || '')
          const lineCell = cells[lineCol] || ''
          const skipCell = /计划新建|待定位|当前不存在|文件当前不存在|尚未建立|行号待定|^N\/A$/i.test(`${lineCell} ${raw}`)
          if (raw && !skipCell && isPathCandidate(raw)) {
            const parsed = parseTableLineCell(lineCell)
            const sections = findSectionRefs(lineCell)
            addRecord(lineNo, raw, parsed.nums, sections, `${raw} ${lineCell}`)
          }
          for (const token of collectPathTokens(line)) {
            if (stripTicks(token.raw) === raw) continue
            const segment = line.slice(token.end, line.length)
            const parsed = parseLineSpecs(segment)
            addRecord(lineNo, token.raw, parsed.nums, [], `${token.raw} ${segment}`)
          }
          continue
        }
      }
      if (line.trim().startsWith('|') && !tableHeader) continue
      if (!line.trim().startsWith('|')) tableHeader = null
      const tokens = collectPathTokens(line)
      if (tokens.length) {
        for (let t = 0; t < tokens.length; t += 1) {
          const token = tokens[t]
          const end = t + 1 < tokens.length ? tokens[t + 1].index : line.length
          const segment = line.slice(token.end, end)
          const parsed = parseLineSpecs(segment)
          let sections = findSectionRefs(segment)
          if (sections.length && /本\s*spec/.test(segment)) {
            // 「本 spec 第 N 节」指当前这份 spec，不能记到前一个路径上。
            addRecord(lineNo, spec.file, [], sections, segment)
            sections = []
          }
          addRecord(lineNo, token.raw, parsed.nums, sections, segment)
        }
        pending = { raw: tokens[tokens.length - 1].raw, line: lineNo }
        continue
      }
      const parsed = parseLineSpecs(line)
      if ((parsed.nums.length || findSectionRefs(line).length) && pending && lineNo - pending.line <= 2) {
        addRecord(lineNo, pending.raw, parsed.nums, findSectionRefs(line), line)
      }
      if (line.trim() && !/^#/.test(line.trim())) pending = pending || null
    }
    return records
  }

  const recordsBySpec = new Map()
  for (const [name, spec] of specs) recordsBySpec.set(name, makeRecordCollector(spec))

  // 1. AC-STRUCT：product.md 每条 AC 必须有五段且非空。
  for (const ac of productACs) {
    for (const field of AC_FIELDS) {
      if (!ac.fields[field]) addIssue('AC-STRUCT', product.file, ac.line, `${ac.id} 缺少 ${field} 段`)
      else if (!ac.fields[field].trim()) addIssue('AC-STRUCT', product.file, ac.line, `${ac.id} 的 ${field} 段为空`)
    }
  }
  if (product && productACs.length === 0) addIssue('AC-STRUCT', product.file, 1, '未找到产品验收标准块（形如 - **AC-... 标题** 或 ### AC-...）')

  // 2. AC-TYPE：AC 声明类型与 Script 内容一致；自动 AC 给命令或脚本，人工 AC 只能是走查步骤。
  for (const ac of productACs) {
    if (!product) break
    const script = ac.fields.Script || ''
    const declaredText = `${ac.title} ${ac.fields.Trigger || ''} ${ac.fields.Observe || ''} ${ac.fields.Criterion || ''}`
    const declaredManual = /人工|走查/.test(declaredText)
    const declaredAuto = /自动/.test(declaredText)
    const manualScript = /人工|手工|走查|观察点/.test(script)
    const command = /(?:^|[\s：:，,])(?:node|npm|pnpm|yarn|go\s+test|pytest|python|pwsh|powershell|bash|sh)\b|(?:^|[\s：:，,])(?:\.{0,2}[\\/])?[\w.-]+\.(?:mjs|js|ts|ps1|sh|py|go|bat|cmd)\b/.test(script)
    if (declaredAuto && declaredManual) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 同时声明自动与人工`)
    if (declaredAuto && manualScript && !command) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 声明为自动 AC，但 Script 是人工走查`)
    if (declaredManual && command && !manualScript) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 声明为人工 AC，但 Script 出现可执行命令`)
    if (manualScript && command) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 的人工走查 Script 混入可执行命令`)
    if (manualScript && !/观察点|观察|核对|检查|对照/.test(script)) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 的人工走查 Script 未写观察点`)
    if (command && !/(?:node|npm|pnpm|yarn|go\s+test|pytest|python|pwsh|powershell|bash|sh)\s+\S+|\.(?:mjs|js|ts|ps1|sh|py|go|bat|cmd)\b/.test(script)) {
      addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 的自动 Script 未给脚本路径或可执行命令`)
    }
    if (!manualScript && !command) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 的 Script 既不是人工走查也不是可执行命令，无法判定类型`)
    if (declaredAuto && !command) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 声明为自动 AC，但 Script 未给脚本路径或可执行命令`)
    if (declaredManual && !manualScript) addIssue('AC-TYPE', product.file, ac.line, `${ac.id} 声明为人工 AC，但 Script 不是走查步骤`)
  }
  const testFile = join(changeDir, 'test.md')
  if (!existsSync(testFile)) {
    addSkip('AC-TYPE', 'test.md', 1, 'test.md 不存在，用例表归属无法核对')
  } else {
    const testLines = readFileSync(testFile, 'utf8').split(/\r?\n/)
    const headerIndex = testLines.findIndex((line) => line.trim().startsWith('|') && /用例/.test(line) && /AC/.test(line))
    if (headerIndex < 0) {
      addIssue('AC-TYPE', testFile, 1, 'test.md 未找到带 AC 编号的用例表')
    } else {
      const header = splitTableRow(testLines[headerIndex])
      const acCol = header.findIndex((cell) => /AC/.test(cell))
      const rowACs = new Set()
      for (let i = headerIndex + 2; i < testLines.length; i += 1) {
        if (!testLines[i].trim().startsWith('|')) break
        const cells = splitTableRow(testLines[i])
        for (const id of matchAcIds(cells[acCol] || '')) rowACs.add(id)
      }
      for (const ac of productACs) {
        if (!rowACs.has(ac.id)) addIssue('AC-TYPE', testFile, headerIndex + 1, `test.md 用例表未归属 ${ac.id}`)
      }
      const productIds = new Set(productACs.map((ac) => ac.id))
      for (const id of rowACs) {
        if (!productIds.has(id)) addIssue('AC-TYPE', testFile, headerIndex + 1, `test.md 用例表引用了 product.md 不存在的 ${id}`)
      }
    }
  }

  // 3. AC-COVER：各 spec 验收清单覆盖自己声明的 AC；执行 spec 并集覆盖 product.md 全部 AC；
  // 首部/1.1 自述的「P-xxx 与 N 条 AC」也要与验收清单条数一致。
  const acceptance = new Map()
  for (const [name, spec] of specs) acceptance.set(name, findAcceptanceList(name, spec.lines, productACs))
  for (const [name, spec] of specs) {
    const list = acceptance.get(name)
    if (!list.found) {
      addIssue('SEC-MISS', spec.file, 1, '找不到验收清单节（- 验收：、**验收** 或 验收清单）')
      continue
    }
    if (name === 'product.md') continue
    const declared = new Set(matchAcIds(findSection2(spec.lines)))
    for (const id of declared) {
      if (!list.acs.has(id)) addIssue('AC-COVER', spec.file, list.line, `流程点声明服务 ${id}，但本 spec 验收清单未列`)
    }
  }
  const executionACs = new Set()
  for (const name of ['design.md', 'tech.md', 'frontend.md', 'backend.md']) {
    const list = acceptance.get(name)
    if (list && list.found) for (const id of list.acs) executionACs.add(id)
  }
  for (const ac of productACs) {
    if (!executionACs.has(ac.id)) {
      addIssue('AC-COVER', product.file, ac.line, `${ac.id} 未被任何执行 spec 的验收清单覆盖`)
    }
  }
  for (const name of ['backend.md', 'frontend.md', 'tech.md', 'design.md']) {
    const spec = specs.get(name)
    const list = acceptance.get(name)
    if (!spec || !list || !list.found) continue
    const claimRe = /(P-(?:REQ|DES|ARC|DEV|TST)-[A-Za-z0-9-]+)[^\n]{0,60}?([一二三四五六七八九十两\d]+)\s*条\s*AC/g
    for (const m of spec.text.matchAll(claimRe)) {
      const claimed = CN_NUM[m[2]] ?? Number(m[2])
      if (claimed && list.acs.size < claimed) {
        addIssue('AC-COVER', spec.file, list.line, `${m[1]} 声明 ${claimed} 条 AC，验收清单只列 ${list.acs.size} 条`)
      }
    }
  }

  // 4. ERR-ORDER：frontend.md 中涉及错误响应的接口，三层文案读取顺序必须正确。
  const frontend = specs.get('frontend.md')
  if (frontend) {
    const errorLines = frontend.lines.map((line, i) => ({ line, n: i + 1 })).filter(({ line }) => /404|500|错误响应|错误态|error\.message/.test(line))
    if (!errorLines.length) {
      addSkip('ERR-ORDER', frontend.file, 1, 'frontend.md 未见错误响应描述，三层顺序无法核对')
    } else {
      const candidate = errorLines.find(({ line }) => /error\.message/.test(line) && /顺序|先取|先读/.test(line) && /回退|固定文案|固定文本|兜底/.test(line))
      if (!candidate) {
        addIssue('ERR-ORDER', frontend.file, errorLines[0].n, '涉及错误响应，但未找到「先 error.message、再顶层 error、最后固定文案」的读取顺序')
      } else {
        const line = candidate.line
        const nested = line.indexOf('error.message')
        let fallback = -1
        for (const m of line.matchAll(/(?:body\.)?error(?![\w.])/g)) {
          if (m.index > nested) {
            fallback = m.index
            break
          }
        }
        const fixed = line.search(/回退字面|固定文案|固定文本|兜底文案|回退到字面/)
        if (nested < 0 || fallback < 0 || fixed < 0 || !(nested < fallback && fallback < fixed)) {
          addIssue('ERR-ORDER', frontend.file, candidate.n, '三层顺序不完整或颠倒：应为嵌套 error.message → 顶层 error → 固定文案')
        }
      }
    }
  } else {
    addSkip('ERR-ORDER', 'frontend.md', 1, 'frontend.md 不存在，错误顺序无法核对')
  }

  // 5. BAN-WORD：五份 spec 正文禁用词。
  for (const [, spec] of specs) {
    let fenced = false
    for (let i = 0; i < spec.lines.length; i += 1) {
      const line = spec.lines[i]
      if (/^\s*```/.test(line)) {
        fenced = !fenced
        continue
      }
      if (fenced) continue
      for (const word of BAN_WORDS) {
        if (line.includes(word)) addIssue('BAN-WORD', spec.file, i + 1, `禁用词「${word}」`)
      }
    }
  }

  // 6. HDR-STATE：首部状态、完成依据与签字时刻。
  for (const [name, spec] of specs) {
    const header = parseHeader(spec.lines)
    const status = header.get('状态')
    const basis = header.get('完成依据')
    const signedAt = header.get('签字时刻')
    if (!status) {
      addIssue('HDR-STATE', spec.file, 1, '首部缺少状态字段')
    } else {
      const value = status.value.trim()
      if (/草稿|评审尚未签字|未完成|进行中|待评审|待签字|未签字/.test(value)) {
        addIssue('HDR-STATE', spec.file, status.line, `首部状态仍为「${value}」`)
      } else if (!/^(完成|已完成|已签字|已验收|accepted)(?:[（(].*)?$/i.test(value)) {
        addIssue('HDR-STATE', spec.file, status.line, `首部状态「${value}」不是完成或框架允许的已签字状态`)
      }
    }
    const basisText = basis ? basis.value : ''
    const timestamp = /(\d{4}-\d{2}-\d{2})[ T](\d{2}:\d{2})(?::\d{2})?/
    if (!basis || !basisText) {
      addIssue('HDR-STATE', spec.file, basis ? basis.line : 1, '首部缺少完成依据')
    } else if (!timestamp.test(basisText) && !(signedAt && timestamp.test(signedAt.value))) {
      addIssue('HDR-STATE', spec.file, basis.line, '完成依据或签字时刻里没有可核对的签字时间（YYYY-MM-DD HH:MM）')
    }
  }

  // 7. REF-BOUND / REF-MISS / REF-DRIFT：文件行号、节标题与行号漂移。
  // 行号与行数一律按物理行（末尾空行不计）核对，代码文件的「当前 N 行」与「文件末尾/之后」同样按物理行。
  for (const [name, spec] of specs) {
    const externalBySpec = new Map()
    const records = recordsBySpec.get(name) || []
    for (const record of records) {
      const target = resolveRef(record.raw)
      if (target.status === 'external') {
        externalBySpec.set(name, (externalBySpec.get(name) || 0) + 1)
        continue
      }
      if (target.status !== 'ok' || !target.isFile) {
        addIssue('REF-MISS', spec.file, record.line, `引用的文件 ${stripTicks(record.raw)} 不存在`)
        continue
      }
      const targetLines = getLines(target.path)
      let physical = targetLines.length
      if (physical && targetLines[physical - 1] === '') physical -= 1
      for (const n of record.nums) {
        if (n > physical) addIssue('REF-BOUND', spec.file, record.line, `行号 ${n} 超出 ${stripTicks(record.raw)} 的 ${physical} 行`)
      }
      for (const [a, b] of (record.ranges || [])) {
        if (a > b) addIssue('REF-BOUND', spec.file, record.line, `行号区间起点大于终点：${a}-${b}`)
      }
      if (record.claims.length) {
        const claimed = Math.max(...record.claims)
        if (claimed > physical) addIssue('REF-BOUND', spec.file, record.line, `${stripTicks(record.raw)}：登记 ${claimed} 行，实际 ${physical} 行`)
      }
      if (CODE_EXT.test(target.path) && record.nums.length) {
        const notes = []
        const max = Math.max(...record.nums)
        if (/文件末尾|末尾|(?:\d+\s*[-–—~至到]\s*\d+|\d+\s*行)\s*(?:之后|以后)/.test(record.text) && max > physical) notes.push(`末尾行号 ${max} 超出 ${physical} 行`)
        if (notes.length) addIssue('REF-BOUND', spec.file, record.line, `${stripTicks(record.raw)}：${notes.join('；')}`)
      }
      for (const section of record.sections) {
        if (!hasHeading(targetLines, section)) addIssue('REF-MISS', spec.file, record.line, `第 ${section} 节在 ${stripTicks(record.raw)} 中找不到对应标题`)
      }
      // 行号漂移：同一行 `path:line` 后附的反引号片段，必须出现在目标行 ±2 行内。
      const colon = stripTicks(record.raw).match(/:(\d+)$/)
      if (colon) {
        const snippets = findBacktickTokens(spec.lines[record.line - 1] || '')
          .map((token) => token.raw)
          .filter((raw) => raw !== record.raw && !/^[A-Za-z]:[\\/]/.test(raw) && raw.length >= 2)
        if (snippets.length) {
          const lineNo = Number(colon[1])
          const window = targetLines.slice(Math.max(0, lineNo - 3), lineNo + 2).join('\n')
          if (!snippets.some((snippet) => window.includes(snippet))) {
            addIssue('REF-DRIFT', spec.file, record.line, `行号 ${lineNo} 附带的代码片段在目标行 ±2 行内未出现：${snippets[0]}`)
          }
        }
      }
    }
    if (externalBySpec.get(name)) {
      addSkip('REF-EXT', name, 1, `独立基线没有代码根，${externalBySpec.get(name)} 处外部引用未核对`)
    }
  }

  // 8. HASH-STALE：spec 写的 sha256 必须与目标文件实际哈希一致。
  for (const [name, spec] of specs) {
    for (let i = 0; i < spec.lines.length; i += 1) {
      const line = spec.lines[i]
      const hashes = [...line.matchAll(/\b[0-9a-fA-F]{64}\b/g)]
      if (!hashes.length) continue
      const candidates = collectPathTokens(line)
        .map((token) => ({ token, resolved: resolveRef(token.raw) }))
      const tokens = candidates.filter((entry) => entry.resolved.status === 'ok' && entry.resolved.isFile)
      for (const hash of hashes) {
        const before = tokens.filter((entry) => entry.token.index < hash.index).sort((a, b) => b.token.index - a.token.index)[0]
        const after = tokens.filter((entry) => entry.token.index > hash.index).sort((a, b) => a.token.index - b.token.index)[0]
        const target = before || after
        if (!target) {
          // 独立基线的外部引用已由 REF-EXT 汇总，不再重复记一条 HASH-STALE SKIP。
          const externalOnly = !project && candidates.length > 0 && candidates.every((entry) => entry.resolved.status === 'external')
          if (!externalOnly) addSkip('HASH-STALE', spec.file, i + 1, 'sha256 同行找不到可解析的目标文件')
          continue
        }
        const actual = createHash('sha256').update(readFileSync(target.resolved.path)).digest('hex')
        if (actual.toLowerCase() !== hash[0].toLowerCase()) {
          addIssue('HASH-STALE', spec.file, i + 1, `${target.token.raw} 的 sha256 不一致：写的是 ${hash[0].slice(0, 12)}…，实际是 ${actual.slice(0, 12)}…`)
        }
      }
    }
  }

  // 9. SEC-MISS：三块结构、概览三节、点清单、角色收口节与每个点节五段。
  for (const [name, spec] of specs) {
    const h2 = new Map()
    const h3 = new Map()
    const lines = spec.lines
    for (let i = 0; i < lines.length; i += 1) {
      const line = lines[i]
      const m2 = line.match(/^##\s+(\d+)[.、]?\s+(.+)$/)
      if (m2) h2.set(m2[1], { title: m2[2].trim(), line: i + 1 })
      const m3 = line.match(/^###\s+(\d+(?:\.\d+)*)[.、]?\s+(.+)$/)
      if (m3) h3.set(m3[1], { title: m3[2].trim(), line: i + 1 })
    }
    const requiredH2 = [['1', /概览/], ['2', /流程点/], ['3', /收口/]]
    for (const [num, re] of requiredH2) {
      const got = h2.get(num)
      if (!got) addIssue('SEC-MISS', spec.file, 1, `缺少第 ${num} 章`)
      else if (!re.test(got.title)) addIssue('SEC-MISS', spec.file, got.line, `第 ${num} 章标题不是「${re.source.replace(/[\\^$.*+?()[\]{}|]/g, '')}」`)
    }
    const requiredH3 = {
      '1.1': /标识与输入/,
      '1.2': /./,
      '1.3': /跨点共享约定/,
      '2.1': /点清单/,
    }
    for (const [num, re] of Object.entries(requiredH3)) {
      const got = h3.get(num)
      if (!got) addIssue('SEC-MISS', spec.file, 1, `缺少 ${num} 节`)
      else if (!re.test(got.title)) addIssue('SEC-MISS', spec.file, got.line, `${num} 节标题不符合模板：${got.title}`)
    }
    for (const [num, re] of Object.entries(ROLE_SECTIONS[name] || {})) {
      const got = h3.get(num)
      if (!got) addIssue('SEC-MISS', spec.file, 1, `缺少收口节 ${num}`)
      else if (!re.test(got.title)) addIssue('SEC-MISS', spec.file, got.line, `收口节 ${num} 标题不符合模板：${got.title}`)
    }
    for (let i = 0; i < lines.length; i += 1) {
      const point = lines[i].match(/^###\s+(?:([\d.]+)\s+)?((?:P-)?(?:REQ|ARC|DEV|DES|TST)-[A-Za-z0-9-]+)/)
      if (!point) continue
      const start = i + 1
      let end = lines.length
      for (let j = start; j < lines.length; j += 1) {
        if (/^###\s+/.test(lines[j]) || /^##\s+/.test(lines[j])) {
          end = j
          break
        }
      }
      const segment = lines.slice(start, end)
      for (const word of ['目标', '要求', '理由', '验收', '边界']) {
        const re = new RegExp('^\\s*(?:[-*]\\s*)?(?:\\*\\*)?' + word + '(?:\\*\\*)?\\s*[：:]?')
        if (!segment.some((line) => re.test(line))) {
          addIssue('SEC-MISS', spec.file, i + 1, `${point[2]} 缺少「${word}」段`)
        }
      }
    }
  }

  // 10. CONV-CONFLICT：tech.md 口径表的值要在其它 spec 一致；接口路径、kind 取值与标签跨文件一致。
  const tech = specs.get('tech.md')
  if (tech) {
    let table = null
    for (let i = 0; i < tech.lines.length; i += 1) {
      if (/口径表/.test(tech.lines[i])) {
        let headerIndex = -1
        for (let j = i + 1; j < tech.lines.length; j += 1) {
          if (/^\s*\|/.test(tech.lines[j])) {
            headerIndex = j
            break
          }
          if (tech.lines[j].trim() && !/^\s*\|/.test(tech.lines[j])) break
        }
        if (headerIndex >= 0) {
          const header = splitTableRow(tech.lines[headerIndex])
          const rows = []
          let j = headerIndex + 2
          for (; j < tech.lines.length; j += 1) {
            if (!tech.lines[j].trim().startsWith('|')) break
            rows.push({ cells: splitTableRow(tech.lines[j]), line: j + 1 })
          }
          table = { header, rows, line: headerIndex + 1 }
          i = j
        }
        break
      }
    }
    if (!table) {
      addIssue('CONV-CONFLICT', tech.file, 1, 'tech.md 未找到「口径表」')
    } else {
      const rowOf = (key) => table.rows.find((row) => (row.cells[0] || '').includes(key)) || null
      const kindRow = rowOf('kind')
      const pathRow = rowOf('路径')
      const fieldRow = rowOf('共享字段')
      const stateRow = rowOf('状态与计数')
      const errorRow = rowOf('错误信封')
      if (!kindRow || !pathRow || !fieldRow || !stateRow || !errorRow) {
        addIssue('CONV-CONFLICT', tech.file, table.line, '口径表缺少行（需要错误信封、kind 取值、路径、共享字段、状态与计数）')
      }
      const backtickWords = (text) => [...new Set([...text.matchAll(/`([A-Za-z][A-Za-z0-9_-]*)`/g)]
        .map((m) => m[1])
        .filter((word) => word !== 'kind'))]
      const kindValues = new Set(kindRow ? backtickWords(kindRow.cells.slice(1).join(' ')) : [])
      if (kindRow && kindValues.size === 0) {
        addIssue('CONV-CONFLICT', tech.file, kindRow.line, 'kind 取值未登记')
      }
      const fieldText = fieldRow ? (fieldRow.cells[1] || fieldRow.cells.join(' ')) : ''
      const techFields = [...new Set([...fieldText.matchAll(/`([^`]+)`/g)]
        .flatMap((m) => m[1].split('/'))
        .map((item) => item.trim())
        .filter((item) => item && !item.endsWith('.md') && /^[A-Za-z][A-Za-z0-9]*$/.test(item)))]
      const backend = specs.get('backend.md')
      if (backend) {
        const headerIndex = backend.lines.findIndex((line, index) => {
          if (!line.trim().startsWith('|')) return false
          const cells = splitTableRow(line)
          return cells.length >= 2 && /^字段名$/.test(stripTicks(cells[0])) && index + 1 < backend.lines.length && /^\s*\|?\s*:?-{3,}/.test(backend.lines[index + 1])
        })
        const backendFields = []
        if (headerIndex >= 0) {
          for (let i = headerIndex + 2; i < backend.lines.length; i += 1) {
            if (!backend.lines[i].trim().startsWith('|')) break
            const cells = splitTableRow(backend.lines[i])
            const nameCell = stripTicks(cells[0] || '')
            if (nameCell) backendFields.push(nameCell)
          }
        }
        if (!backendFields.length) {
          addSkip('CONV-CONFLICT', tech.file, fieldRow ? fieldRow.line : table.line, 'backend.md 未找到字段表，共享字段数量与逐项对照无法核对')
        } else {
          if (techFields.length !== backendFields.length) {
            addIssue('CONV-CONFLICT', tech.file, fieldRow ? fieldRow.line : table.line, `共享字段数量与 backend.md 不一致：tech ${techFields.length} 项，backend ${backendFields.length} 项`)
          }
          for (const field of techFields) {
            if (!backendFields.includes(field)) addIssue('CONV-CONFLICT', tech.file, fieldRow ? fieldRow.line : table.line, `共享字段 ${field} 与 backend.md 字段表不一致`)
          }
          for (const field of backendFields) {
            if (!techFields.includes(field)) addIssue('CONV-CONFLICT', tech.file, fieldRow ? fieldRow.line : table.line, `backend.md 字段 ${field} 未在 tech.md 口径表登记`)
          }
        }
        const backendKindRow = (() => {
          if (headerIndex < 0) return null
          for (let i = headerIndex + 2; i < backend.lines.length; i += 1) {
            if (!backend.lines[i].trim().startsWith('|')) break
            const cells = splitTableRow(backend.lines[i])
            if (stripTicks(cells[0] || '') === 'kind') return { cells, line: i + 1 }
          }
          return null
        })()
        if (backendKindRow && kindValues.size) {
          const backendKindValues = new Set(backtickWords(backendKindRow.cells.slice(1).join(' ')))
          const same = backendKindValues.size === kindValues.size && [...kindValues].every((value) => backendKindValues.has(value))
          if (backendKindValues.size && !same) {
            addIssue('CONV-CONFLICT', tech.file, kindRow ? kindRow.line : table.line, `kind 取值与 backend.md 字段表不一致：tech=${[...kindValues].sort().join('、')}；backend=${[...backendKindValues].sort().join('、')}`)
          }
        }
      }
      const stateText = stateRow ? (stateRow.cells[1] || stateRow.cells.join(' ')) : ''
      const states = [...stateText.matchAll(/`([^`]+)`/g)].flatMap((m) => m[1].split('/')).map((item) => item.trim()).filter(Boolean)
      for (const state of states) {
        const others = ['product.md', 'design.md', 'frontend.md', 'backend.md'].filter((other) => other !== 'tech.md')
        if (!others.some((other) => specs.get(other) && specs.get(other).text.includes(state))) {
          addIssue('CONV-CONFLICT', tech.file, stateRow.line, `状态 ${state} 未在其它 spec 出现`)
        }
      }
      // 错误信封：写了 error.message 的 spec 必须使用嵌套 error.code/message，不能只写扁平 error。
      const nestedEnvelope = (text) => /["']?error["']?\s*:\s*\{[^}]*?["']?code["']?\s*[,:][^}]*?["']?message["']?/s.test(text)
      for (const name of ['product.md', 'frontend.md', 'backend.md']) {
        const spec = specs.get(name)
        if (!spec || !/error\.message/.test(spec.text)) continue
        if ((name === 'frontend.md' || name === 'backend.md') && !nestedEnvelope(spec.text)) {
          addIssue('CONV-CONFLICT', tech.file, errorRow.line, `${name} 的错误信封不是嵌套 error:{code,message}`)
        }
      }
      // 接口路径跨文件一致：/api/sessions/<id>/files 归一后只能有一种写法。
      const apiPaths = new Set()
      const pathSegments = (raw) => stripTicks(raw).replace(/^(GET|POST|PUT|PATCH|DELETE)\s+/i, '').split('?')[0].split('/')
      const isParamSegment = (segment) => /^\{[^/]+\}$/.test(segment) || /^:[A-Za-z_]/.test(segment)
      const contractPaths = pathRow
        ? [...pathRow.cells.slice(1).join(' ').matchAll(/(?:GET|POST|PUT|PATCH|DELETE)\s+(\/api\/[^\s`，。；、）)]+)/g)]
          .map((m) => stripTicks(m[1]).replace(/[，。；、）)\]]+$/g, ''))
        : []
      const templates = contractPaths.map((raw) => {
        const segments = pathSegments(raw)
        return { key: segments[2] || '', segments, params: segments.map(isParamSegment) }
      })
      const matchesTemplate = (raw, template) => {
        const segments = pathSegments(raw)
        if (segments.length !== template.segments.length) return false
        for (let i = 0; i < segments.length; i += 1) {
          if (template.params[i]) continue
          if (segments[i] !== template.segments[i]) return false
        }
        return true
      }
      for (const [, spec] of specs) {
        for (const m of spec.text.matchAll(/(?:GET|POST|PUT|PATCH|DELETE)\s+\/api\/[^\s`，。；、）)]+|\/api\/[^\s`，。；、）)]+/g)) {
          const raw = stripTicks(m[0]).replace(/[，。；、）)\]]+$/g, '')
          const template = templates.find((candidate) => matchesTemplate(raw, candidate))
          if (template) apiPaths.add(normalizeApiPath(template.segments.join('/')))
          else if (!templates.length || templates.some((candidate) => candidate.key && pathSegments(raw)[2] === candidate.key)) {
            apiPaths.add(normalizeApiPath(raw))
          }
        }
      }
      const pathList = [...apiPaths].sort((a, b) => b.length - a.length)
      const leafPaths = pathList.filter((path) => !pathList.some((other) => other !== path && other.startsWith(`${path}/`)))
      if (leafPaths.length > 1) {
        addIssue('CONV-CONFLICT', tech.file, pathRow ? pathRow.line : table.line, `接口路径写法不一致：${leafPaths.join('、')}`)
      }
      // kind 的界面标签在 design.md 与 frontend.md 必须一致。
      const labelMap = (text) => {
        const map = {}
        for (const m of text.matchAll(/`([A-Za-z][A-Za-z0-9_-]*)`\s*(?:显示|文本)「([^」]+)」/g)) map[m[1]] = m[2]
        return map
      }
      const design = specs.get('design.md')
      const frontendSpec = specs.get('frontend.md')
      if (design && frontendSpec) {
        const a = labelMap(design.text)
        const b = labelMap(frontendSpec.text)
        for (const key of new Set([...Object.keys(a), ...Object.keys(b)])) {
          if (a[key] && b[key] && a[key] !== b[key]) {
            addIssue('CONV-CONFLICT', tech.file, kindRow ? kindRow.line : table.line, `kind ${key} 的标签不一致：design=${a[key]}，frontend=${b[key]}`)
          }
        }
      }
    }
  }

  // 输出：问题按文件顺序与行号排序；SKIP 单列，不当作通过。
  const order = new Map(SPEC_FILES.map((name, index) => [name, index]))
  issues.sort((a, b) => {
    const ai = order.get(a.file)
    const bi = order.get(b.file)
    if (ai !== bi) return (ai === undefined ? 99 : ai) - (bi === undefined ? 99 : bi)
    return a.line - b.line || a.code.localeCompare(b.code)
  })
  for (const issue of issues) console.log(`${issue.code} ${issue.file}:${issue.line} ${issue.message}`)
  for (const skip of skips) console.log(`SKIP ${skip.code} ${skip.file}:${skip.line} ${skip.message}`)
  console.log(`checked ${specs.size} files; issues=${issues.length}; skips=${skips.length}`)

  const exitCode = issues.length ? 1 : 0
  if (jsonArg) {
    const jsonFile = resolve(process.cwd(), jsonArg)
    const payload = {
      changeDir,
      mode: project ? 'project' : 'standalone',
      projectRoot: project ? project.codeRoot : null,
      projectRoots: project ? project.roots : null,
      generatedAt: new Date().toISOString(),
      exitCode,
      issues,
      skips,
      summary: { files: specs.size, issues: issues.length, skips: skips.length },
    }
    try {
      mkdirSync(dirname(jsonFile), { recursive: true })
      writeFileSync(jsonFile, JSON.stringify(payload, null, 2) + '\n', 'utf8')
    } catch (error) {
      console.error(`写 JSON 失败：${jsonFile}：${error.message}`)
      return 2
    }
  }
  return exitCode
}

process.exit(main())
