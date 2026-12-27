import { readFileSync, writeFileSync } from 'node:fs'

const here = (name) => new URL(name, import.meta.url)
const race = JSON.parse(readFileSync(here('race.json'), 'utf8'))
const cores = Number(/(\d+) cores/.exec(race.machine)[1])
const words = { 2: 'two', 4: 'four', 6: 'six', 8: 'eight' }
const number = new Intl.NumberFormat('en-US')
const chosen = { log: 'log', 'diff v6.0 v6.1': 'diff', 'blame MAINTAINERS': 'blame', 'add -A': 'add', 'log -20': 'log -20' }

const time = (ms, most) => (most < 100 ? `${ms.toFixed(1)} ms` : most < 1000 ? `${Math.round(ms)} ms` : `${(ms / 1000).toFixed(2)} s`)
const compared = (git, bgit) => {
  const times = git / bgit
  return times >= 1.05 ? `${times.toFixed(1)}× faster` : times > 0.95 ? 'No faster' : 'Git is faster'
}
const bar = (side, ms, most) => `<span><svg aria-hidden="true"><rect width="${((ms / most) * 100).toFixed(1)}%" height="6" rx="1"/></svg><em><b>${side}</b>${time(ms, most)}</em></span>`

const measured = ['log', 'diff v6.0 v6.1', 'blame MAINTAINERS', 'log -p -2000', 'merge-base v5.0 v6.1', 'status', 'grep mutex_lock', 'log -20', 'log --oneline -100 -- tools', 'shortlog -sn v6.0..v6.1']
const proof = readFileSync(here('../docs/proof.md'), 'utf8')
const speed = proof.slice(proof.indexOf('## Speed'))
const timed = measured.map((command) => {
  const row = speed.split('\n').find((line) => line.startsWith(`| \`${command}\` |`))
  if (!row) throw new Error(`docs/proof.md has no time for ${command}`)
  const [git, bgit] = row.split('|').slice(2, 4).map((cell) => Number(cell.replace(/[^\d.]/g, '')))
  return { command, git, bgit }
})

const [first] = race.runs
const machine = race.machine.replace(/(\d+) cores, (\d+) threads/, (_, cores, threads) => `${words[cores] ?? cores} cores${threads === cores ? '' : `, ${threads} threads`}`)
const parts = {
  'git-command': `git ${first.command}`,
  'bgit-command': `bgit ${first.command}`,
  'git-count': `${number.format(first.total)} ${first.unit}`,
  'bgit-count': `${number.format(first.total)} ${first.unit}`,
  'git-time': time(first.git.ms, Math.max(first.git.ms, first.bgit.ms)),
  'bgit-time': time(first.bgit.ms, Math.max(first.git.ms, first.bgit.ms)),
  faster: compared(first.git.ms, first.bgit.ms),
  times: timed.map(({ command, git, bgit }) => `\n<li><div class="what"><code>${command}</code></div><div class="bars">${bar('bgit', bgit, Math.max(git, bgit))}${bar('git', git, Math.max(git, bgit))}</div><span class="than">${compared(git, bgit)}</span></li>`).join('') + '\n',
}

let page = readFileSync(here('index.html'), 'utf8')
const fill = (find, text) => {
  if (!find.test(page)) throw new Error(`index.html has no place for ${find}`)
  page = page.replace(find, (_, open, close) => open + text + close)
}
for (const [id, text] of Object.entries(parts)) fill(new RegExp(`( id="${id}"[^>]*>)[\\s\\S]*?(${id === 'times' ? '</ul>' : '</'})`), text)
fill(/(<div class="pick"[^>]*>)[\s\S]*?(<\/div>)/, race.runs.filter(({ name }) => chosen[name]).map(({ name }) => `<button type="button" value="${name}" aria-pressed="${name === first.name}">${chosen[name]}</button>`).join('') + '<button type="button" class="again"><svg viewBox="0 0 16 16" aria-hidden="true"><path d="M3 8a5 5 0 1 0 1.6-3.7L3 5.8M3 2.6v3.2h3.2"/></svg><span>Run again</span></button>')
fill(/(<p class="note">)[^<]*(<\/p>)/, `${race.draft ? 'Draft replays of real runs on the Linux kernel, recorded while the machine was busy' : 'Replays of real runs on the Linux kernel'}, one program at a time, with everything they print written to a file. ${machine}, with Git ${race.git} and bgit ${race.bgit.split(' ')[0]}.`)
fill(/(aria-label="One line splits into )[^"]*( and comes back together as one line")/, `${words[cores] ?? cores} coloured strands, one for each core,`)
writeFileSync(here('index.html'), page)
