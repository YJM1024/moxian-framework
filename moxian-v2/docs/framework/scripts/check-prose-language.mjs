#!/usr/bin/env node
// 散文语言检查器：扫描 docs/framework/**/*.md，按 PF-01 至 PF-09 报问题。
// 历史快照（archive/、v2/CHANGELOG.md 等）只记 warning；--strict 有 error 时退出 1。
import { existsSync, readdirSync, readFileSync, statSync } from 'node:fs'
import { join, relative } from 'node:path'

const BANNED = ['非常', '极其', '深入', '全面', '系统性', '赋能', '闭环', '抓手', '颗粒度', '说白了', '搞一下', '这东西']
const CLICHES = ['首先', '其次', '最后', '总之', '综上', '值得注意的是', '需要说明的是', '换句话说', '简单来说', '总的来说']
const PATTERNS = [
  ['PF-03', /不是[^，。；\n]{0,30}而是/, '对照句式：不是…而是'],
  ['PF-03', /不仅[^，。；\n]{0,30}而且/, '对照句式：不仅…而且'],
  ['PF-03', /既[^，。；\n]{0,20}又[^，。；\n]{0,20}/, '对照句式：既…又…'],
  ['PF-03', /一方面[^。\n]{0,40}另一方面/, '对照句式：一方面…另一方面'],
  ['PF-04', /作为\s*AI|作为一个语言模型|我帮你|我理解你的需求/, '自我指涉'],
  ['PF-05', /[→←↑↓⇒⇐➜➔➡]/, '箭头承担逻辑关系'],
  ['PF-05', /[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}]/u, 'emoji'],
  ['PF-06', /！/, '感叹号'],
]
const HISTORY = [/^archive\//, /^v2\/CHANGELOG\.md$/, /^accept\//, /^absorb\//, /^v2\/(DESIGN|IMPLEMENT|JOURNAL|ACCEPT|CUT-PLAN)\.md$/]

// 白名单逐条登记文件、规则、行内特征与理由，不放宽整类规则。
const WHITELIST = [
  { file: 'v2/sources/sdd.md', code: 'PF-05', match: (l) => l.includes('✅ Converged'), reason: '引用上游 CLI 的原样输出，删表情会改变引用内容' },
  { file: 'MOXIAN.md', code: 'PF-03', match: (l) => l.includes('「不是 X 而是 Y」'), reason: '规则正文引用被禁句式本身，不是在使用它' },
]

function isHistorical(rel) {
  return HISTORY.some((re) => re.test(rel))
}

export function scanText(text, rel = 'sample.md') {
  const out = []
  const lines = text.split(/\r?\n/)
  let fenced = false
  let singles = 0
  lines.forEach((line, index) => {
    const n = index + 1
    if (/^\s*```/.test(line)) { fenced = !fenced; singles = 0; return }
    if (fenced) return
    const hit = (code, msg) => out.push({ file: rel, line: n, code, level: isHistorical(rel) ? 'warning' : 'error', message: msg })
    for (const w of BANNED) if (line.includes(w)) hit('PF-01', `禁用词「${w}」`)
    for (const w of CLICHES) {
      const atStart = line.trim().startsWith(w)
      const transitional = line.includes(w + '，') || line.includes(w + '。') || line.includes(w + '：')
      if (atStart || transitional) hit('PF-02', `套话「${w}」`)
    }
    for (const [code, re, msg] of PATTERNS) {
      if (WHITELIST.some((w) => w.file === rel && w.code === code && w.match(line))) continue
      if (code === 'PF-05' && (line.trim().startsWith('|') || line.trim().startsWith('>'))) continue
      if (code === 'PF-03' && line.includes('「不是 X 而是 Y」')) continue
      if (re.test(line)) hit(code, msg)
    }
    if (/你(可以|需要|应|要|可|得|必须)/.test(line)) hit('PF-07', '第二人称泛指「你」')
    const isProse = /^[\u4e00-\u9fa5]/.test(line.trim()) && !line.trim().startsWith('#') && !line.trim().startsWith('-') && !line.trim().startsWith('|')
    if (line.trim() === '') return
    const sentenceEnds = (line.match(/[。！？]/g) || []).length
    if (isProse && sentenceEnds <= 1) singles += 1
    else if (!isProse) singles = 0
    if (singles >= 3) out.push({ file: rel, line: n, code: 'PF-09', level: 'warning', message: '连续三段以上单句成段，建议合并' })
    if (isProse && line.length > 120) out.push({ file: rel, line: n, code: 'PF-08', level: 'warning', message: `超长行 ${line.length} 字符` })
  })
  return out
}

function walk(dir, root, files = []) {
  for (const name of readdirSync(dir)) {
    const full = join(dir, name)
    const st = statSync(full)
    if (st.isDirectory()) walk(full, root, files)
    else if (name.endsWith('.md')) files.push(full)
  }
  return files
}

function selfTest() {
  const cases = [
    ['非常快。\n', 'PF-01'],
    ['首先做这件事。\n', 'PF-02'],
    ['这不是方案而是补丁。\n', 'PF-03'],
    ['作为一个语言模型我帮你。\n', 'PF-04'],
    ['A → B，完成。\n', 'PF-05'],
    ['这样就行了！\n', 'PF-06'],
    ['你可以直接改。\n', 'PF-07'],
    ['这一行'.repeat(70) + '。\n', 'PF-08'],
    ['第一句。\n\n第二句。\n\n第三句。\n', 'PF-09'],
  ]
  let ok = 0
  for (const [text, code] of cases) {
    const hits = scanText(text)
    if (hits.some((h) => h.code === code)) { console.log(`PASS ${code}`); ok += 1 }
    else console.log(`FAIL ${code}`)
  }
  const clean = scanText('规则写在这里。\n\n执行时按规则核对。\n')
  console.log(clean.length === 0 ? 'PASS clean' : `FAIL clean ${clean[0].code}`)
  if (clean.length === 0) ok += 1
  console.log(`${ok}/${cases.length + 1} 自检用例通过`)
  return ok === cases.length + 1
}

function main() {
  const args = process.argv.slice(2)
  const rootIdx = args.indexOf('--root')
  const root = rootIdx >= 0 ? args[rootIdx + 1] : process.cwd()
  const strict = args.includes('--strict')
  const json = args.includes('--json')
  if (args.includes('--self-test')) return process.exit(selfTest() ? 0 : 1)
  const candidate = join(root, 'docs', 'framework')
  const base = existsSync(candidate) ? candidate : root
  let files = []
  try { files = walk(base, root) } catch { console.error(`目录不可读：${base}`); return process.exit(2) }
  const findings = []
  for (const file of files) {
    const rel = relative(base, file).split('\\').join('/')
    findings.push(...scanText(readFileSync(file, 'utf8'), rel))
  }
  if (json) {
    console.log(JSON.stringify(findings, null, 2))
  } else {
    for (const f of findings) console.log(`${f.file}:${f.line}: ${f.code} ${f.level === 'warning' ? 'WARN' : 'FAIL'} ${f.message}`)
    const errors = findings.filter((f) => f.level === 'error').length
    const warns = findings.length - errors
    console.log(`files=${files.length} errors=${errors} warnings=${warns}`)
    const dist = {}
    for (const f of findings) dist[f.code] = (dist[f.code] || 0) + 1
    console.log('by-rule ' + Object.entries(dist).sort().map(([k, v]) => `${k}:${v}`).join(' '))
  }
  const errors = findings.filter((f) => f.level === 'error').length
  process.exit(strict && errors ? 1 : 0)
}

main()
