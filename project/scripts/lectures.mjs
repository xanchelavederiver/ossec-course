import { cpSync, existsSync, mkdirSync, readFileSync, renameSync, rmSync } from 'node:fs'
import { dirname, join, resolve } from 'node:path'
import { spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

const root = resolve(dirname(fileURLToPath(import.meta.url)), '..')
const catalog = JSON.parse(readFileSync(join(root, 'lectures.json'), 'utf8'))
const [command = 'list', ...args] = process.argv.slice(2)
const valueOptions = [
  '--format', '--host', '--port', '--password',
  '--lecturer-name', '--lecturer-email', '--lecture-date',
]
const isAll = args.includes('--all')
const withNotes = args.includes('--with-notes')
function option(name) {
  const index = args.indexOf(name)
  return index >= 0 ? args[index + 1] : undefined
}
const format = option('--format') ?? 'pdf'
const host = option('--host')
const port = option('--port')
const password = option('--password')
const lecturerEnv = Object.fromEntries([
  ['VITE_LECTURER_NAME', option('--lecturer-name') ?? process.env.LECTURER_NAME],
  ['VITE_LECTURER_EMAIL', option('--lecturer-email') ?? process.env.LECTURER_EMAIL],
  ['VITE_LECTURE_DATE', option('--lecture-date') ?? process.env.LECTURE_DATE],
].filter(([, value]) => value !== undefined))
const target = args.find((argument, index) => (
  !argument.startsWith('--') && !valueOptions.includes(args[index - 1])
))
const formats = new Set(['html', 'pdf', 'all'])

const lectures = catalog.topics.flatMap((topic) => topic.lectures.map((lecture) => ({
  ...lecture,
  topicId: topic.id,
  topicTitle: topic.title,
  key: `${topic.id}/${lecture.id}`,
})))

function usage(message) {
  if (message) console.error(`Error: ${message}\n`)
  console.log('Usage: node scripts/lectures.mjs <list|dev|build|export|copy> [<topic>/<lecture>|--all] [--format html|pdf|all] [--with-notes] [--host <ip>] [--port <n>] [--password <secret>]')
  console.log('Lecturer metadata: [--lecturer-name <name>] [--lecturer-email <email>] [--lecture-date <date>]')
  process.exit(message ? 1 : 0)
}

function slidev(arguments_, env = {}) {
  const executable = process.platform === 'win32' ? 'slidev.cmd' : 'slidev'
  const binary = join(root, 'node_modules', '.bin', executable)
  const result = spawnSync(binary, arguments_, { cwd: root, stdio: 'inherit', env: { ...process.env, ...lecturerEnv, ...env } })
  if (result.error) throw result.error
  if (result.status !== 0) process.exit(result.status ?? 1)
}

function select() {
  if (isAll) return lectures
  if (!target) usage('A lecture target is required.')
  const lecture = lectures.find((item) => item.key === target)
  if (!lecture) usage(`Unknown lecture '${target}'. Run 'npm run list'.`)
  return [lecture]
}

function entryFor(lecture) {
  const entry = join(root, 'materials', 'lectures', lecture.topicId, lecture.id, 'slides.md')
  if (!existsSync(entry)) usage(`Missing source: ${entry}`)
  return entry
}

function exportName(lecture) {
  const name = lecture.title
    .replace(/[<>:"/\\|?*]/g, '')
    .replace(/\s+/g, ' ')
    .trim()
    .replace(/[. ]+$/g, '')
  if (!name) usage(`Lecture '${lecture.key}' has no usable title.`)
  return name
}

if (command === 'list') {
  for (const lecture of lectures) console.log(`${lecture.key}\t${lecture.title}`)
  process.exit(0)
}
if (!['dev', 'build', 'export', 'copy'].includes(command)) usage(`Unknown command '${command}'.`)
if (command === 'export' && !formats.has(format)) usage(`Unsupported format '${format}'.`)
if (port !== undefined && !/^\d+$/.test(port)) usage(`Invalid port '${port}'.`)

function devArguments(entry) {
  const result = ['--open', entry]
  if (port) result.push('--port', port)
  // Slidev listens only on localhost unless remote mode is enabled; --bind applies only in remote mode.
  if (host && host !== 'localhost') result.push('--remote', password ?? '', '--bind', host)
  return result
}

for (const lecture of select()) {
  const entry = entryFor(lecture)
  const outputDir = join(root, 'dist', lecture.topicId, lecture.id)
  const outputName = exportName(lecture)
  const htmlOutput = join(outputDir, `${outputName}.html`)

  if (command === 'copy') {
    const hasBuild = existsSync(join(outputDir, 'index.html')) || existsSync(htmlOutput)
    if (!hasBuild) usage(`Missing build for ${lecture.key}. Run npm run build:all or export:all first.`)
    const publicDir = resolve(root, '../public/lectures/slides', lecture.topicId, lecture.id)
    rmSync(publicDir, { recursive: true, force: true })
    cpSync(outputDir, publicDir, { recursive: true })
    console.log(`Copied ${lecture.key} to ${publicDir}`)
  }
  if (command === 'dev') slidev(devArguments(entry))
  if (command === 'build' || (command === 'export' && ['html', 'all'].includes(format))) {
    mkdirSync(outputDir, { recursive: true })
    const buildArguments = ['build', entry, '--out', outputDir, '--base', './']
    if (command === 'export') {
      buildArguments.push('--router-mode', 'hash')
      if (!withNotes) buildArguments.push('--without-notes')
    }
    slidev(buildArguments, command === 'export' ? { OSSEC_SINGLE_FILE: '1' } : {})
    if (command === 'export') {
      const indexOutput = join(outputDir, 'index.html')
      if (htmlOutput !== indexOutput) {
        rmSync(htmlOutput, { force: true })
        renameSync(indexOutput, htmlOutput)
      }
    }
  }
  if (command === 'export' && ['pdf', 'all'].includes(format)) {
    mkdirSync(outputDir, { recursive: true })
    slidev(['export', entry, '--output', join(outputDir, `${outputName}.pdf`), '--with-toc'])
  }
  if (command === 'export') {
    rmSync(join(outputDir, '404.html'), { force: true })
    rmSync(join(outputDir, '_redirects'), { force: true })
    for (const directory of ['demos', 'src']) {
      const sourceDir = join(dirname(entry), 'assets', directory)
      const output = join(outputDir, directory)
      rmSync(output, { recursive: true, force: true })
      if (existsSync(sourceDir)) {
        cpSync(sourceDir, output, {
          recursive: true,
          filter: (source) => directory !== 'demos' || source !== join(sourceDir, 'README.md'),
        })
      }
    }
  }
}
