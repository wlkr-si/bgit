const vertex = `#version 300 es
out vec2 q; void main() { q = vec2(gl_VertexID & 1, gl_VertexID >> 1) * 2.; gl_Position = vec4(q * 2. - 1., 0, 1); }`

const fragment = `#version 300 es
precision highp float;
in vec2 q; out vec4 o;
uniform vec2 size, split; uniform float ratio, middle, head, work, live, night, time, spread, cores;
vec3 hue(float w) { float h = w * 5.; return clamp(vec3(abs(h - 3.) - 1., 2. - abs(h - 2.), 2. - abs(h - 4.)), 0., 1.) * vec3(1.25, .8333, 1.); }
float ease(float t) { t = clamp(t, 0., 1.); return t * t * t * (t * (t * 6. - 15.) + 10.); }
float open(float x) { float k = (x - split.x) / (split.y - split.x); return ease(k / .42) * ease((1. - k) / .62); }
float strand(float x, float u) {
  float k = (x - split.x) / (split.y - split.x);
  float sway = sin(k * 6.2832 - .9 + u * .7 + time * .45);
  return open(x) * spread * (u * (.80 + .20 * cos(k * 5. - 1.2 + u)) - sway * .26);
}
void main() {
  vec2 p = vec2(q.x, 1. - q.y) * size; float y = p.y - middle, x = p.x;
  float edges = smoothstep(0., 70., size.y - p.y) * smoothstep(0., 36., p.y), past = 1. - smoothstep(head - 1.5, head + 1.5, x), lead = 1. - smoothstep(head - 90., head + 50., x);
  float near = exp(-max(head - x, 0.) / 130.) * live, apart = open(x), spill = smoothstep(0., .5, apart), whole = 0.;
  float gap = apart * spread * 2. / max(cores - 1., 1.), free = smoothstep(.2, 2.6, gap);
  vec3 ray = vec3(0), air = vec3(0);
  for (float i = 0.; i < cores; i++) {
    float u = cores > 1. ? i / (cores - 1.) * 2. - 1. : 0., a = strand(x, u);
    float slope = (strand(x + 1., u) - strand(x - 1., u)) * .5, d = (y - a) / sqrt(1. + slope * slope), r = abs(d);
    float wide = mix(1.4, .8, free), edge = .5 / ratio + .12, line = 1. - smoothstep(wide - edge, wide + edge, r);
    float below = max(d, 0.), fall = exp(-below / (spread * .46)) * smoothstep(-1.2, 1.2, d);
    vec3 c = hue((i + .5) / cores);
    ray += c * line * mix(1., cores * .55, free) * (past + (1. - past) * work * mix(.36, .22, night) * free);
    air += c * (exp(-r / 3.) * .20 + exp(-r / 14.) * (.05 + .12 * near) + fall * (.17 + .10 * near) * spill * edges) * (lead + (1. - lead) * work * .10 * spill);
    whole = max(whole, line);
  }
  float track = whole * (1. - past);
  vec3 c;
  if (night > .5) {
    vec3 beam = ray * 1.5 + ray.gbr * .12 + air * mix(.35, 1., spill);
    c = max(1. - exp(-beam * 1.35), vec3(track * .2));
    c = c * .965 + .0039;
  } else {
    vec3 soft = air * spill; float most = max(max(soft.r, soft.g), soft.b), sharp = max(max(ray.r, ray.g), ray.b), dim = min(min(ray.r, ray.g), ray.b);
    vec3 taken = (most - soft) * .85 + (sharp - ray) * .52 + sharp * .06 + dim * (1. - free) * 6.;
    c = min(exp(-taken), vec3(1. - track * .17));
  }
  o = vec4(c + (fract(52.9829189 * fract(dot(gl_FragCoord.xy, vec2(.06711056, .00583715)))) - .5) / 255., 1);
}`

const get = (id) => document.getElementById(id)
const canvas = document.querySelector('canvas'), picker = document.querySelector('.pick')
const dark = matchMedia('(prefers-color-scheme: dark)'), still = matchMedia('(prefers-reduced-motion: reduce)')
const asked = new URLSearchParams(location.search)
const whole = new Intl.NumberFormat('en-US')

const light = (cores) => {
  const gl = canvas.getContext('webgl2', { alpha: false, antialias: false, preserveDrawingBuffer: true })
  if (!gl) return
  const program = gl.createProgram()
  for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
    const shader = gl.createShader(type)
    gl.shaderSource(shader, source)
    gl.compileShader(shader)
    gl.attachShader(program, shader)
  }
  gl.linkProgram(program)
  if (!gl.getProgramParameter(program, gl.LINK_STATUS)) return console.error(gl.getProgramInfoLog(program))
  gl.useProgram(program)
  const at = Object.fromEntries(['size', 'split', 'ratio', 'middle', 'head', 'work', 'live', 'night', 'time', 'spread', 'cores'].map((name) => [name, gl.getUniformLocation(program, name)]))
  return ({ share, work, live, time }) => {
    const width = canvas.clientWidth, height = canvas.clientHeight, ratio = Math.min(devicePixelRatio || 1, 3), small = width < 760
    const w = Math.round(width * ratio), h = Math.round(height * ratio)
    if (canvas.width !== w || canvas.height !== h) { canvas.width = w; canvas.height = h }
    gl.viewport(0, 0, w, h)
    gl.uniform2f(at.size, width, height)
    gl.uniform2f(at.split, width * (small ? 0.04 : 0.1), width * (small ? 0.97 : 0.9))
    gl.uniform1f(at.middle, height * (small ? 0.62 : 0.57))
    gl.uniform1f(at.ratio, ratio)
    gl.uniform1f(at.head, share <= 0 ? -40 : share * (width + 40))
    gl.uniform1f(at.work, work)
    gl.uniform1f(at.live, live)
    gl.uniform1f(at.night, dark.matches ? 1 : 0)
    gl.uniform1f(at.time, time)
    gl.uniform1f(at.spread, small ? Math.min(height * 0.235, (height * 0.62 - 138) / 1.2) : height * 0.27)
    gl.uniform1f(at.cores, cores)
    gl.drawArrays(gl.TRIANGLES, 0, 3)
  }
}

const reached = ({ ms, points }, total, now) => {
  if (now >= ms) return total
  let low = 0, high = points.length - 1
  while (high - low > 1) { const middle = (low + high) >> 1; if (points[middle][0] <= now) low = middle; else high = middle }
  const [t0, c0] = points[low], [t1, c1] = points[high]
  return t1 > t0 ? c0 + (c1 - c0) * Math.min(1, Math.max(0, (now - t0) / (t1 - t0))) : c0
}
const time = (ms, most) => (most < 100 ? `${ms.toFixed(1)} ms` : most < 1000 ? `${Math.round(ms)} ms` : `${(ms / 1000).toFixed(2)} s`)
const compared = (git, bgit) => {
  const times = git / bgit
  return times >= 1.05 ? `${times.toFixed(1)}× faster` : times > 0.95 ? 'No faster' : 'Git is faster'
}

const lanes = document.querySelector('.race')
const settle = () => { canvas.hidden = true; document.querySelector('.bgit picture').hidden = false }
const numbers = { two: 2, four: 4, six: 6, eight: 8 }
const race = await fetch('/race.json').then((answer) => answer.json()).catch((error) => { settle(); lanes.classList.add('ready', 'told'); throw error })
const [cores] = race.machine.split(' ')
const paint = light(numbers[cores] ?? Number(cores))
if (!paint) settle()
canvas.addEventListener('webglcontextlost', settle)

let run, now = 0, held = false, began, frame = 0, done, waiting, drift = 0, moved = 0, stale = true

const draw = () => {
  const { git, bgit, total, unit } = run
  const over = Math.max(0, now - bgit.ms)
  moved = drift + Math.min(now, bgit.ms) / 1000 + 0.6 * (1 - Math.exp(-over / 600))
  for (const [name, side] of [['git', git], ['bgit', bgit]]) {
    const count = reached(side, total, now)
    get(`${name}-time`).textContent = time(Math.min(now, side.ms), Math.max(git.ms, bgit.ms))
    get(`${name}-count`).textContent = `${whole.format(Math.floor(count))} ${run.command === 'add -A' ? 'new files' : unit}`
    if (name === 'git') get('git-line').style.transform = `scaleX(${count / total})`
    else if (stale || held || over < 3200) paint?.({ share: count / total, work: still.matches ? 0 : Math.min(1, now / 180), live: Math.exp(-over / 500), time: still.matches ? 0 : moved })
  }
  stale = false
  get('faster').textContent = compared(git.ms, bgit.ms)
  get('faster').classList.toggle('on', now >= bgit.ms)
  return now >= Math.max(git.ms, bgit.ms)
}

const tell = () => { document.querySelector('.heard').textContent = `${run.command}: git ${get('git-time').textContent}, bgit ${get('bgit-time').textContent}.` }

const tick = (at) => {
  frame = 0
  if (held) return
  began ??= at
  now = at - began
  if (draw() && now > run.bgit.ms + 3000) {
    tell()
    done?.()
    done = undefined
  } else frame = requestAnimationFrame(tick)
}

const choose = (name) => {
  run = race.runs.find((one) => one.name === name) ?? race.runs.find((one) => one.name.startsWith(name)) ?? race.runs[0]
  get('git-command').textContent = `git ${run.command}`
  get('bgit-command').textContent = `bgit ${run.command}`
  for (const button of picker.querySelectorAll('[aria-pressed]')) button.setAttribute('aria-pressed', button.value === run.name)
}

window.bgit = {
  names: race.runs.map((one) => one.name),
  run: (name = run?.name) => {
    choose(name)
    done?.()
    held = false
    began = undefined
    now = 0
    drift = moved % 13.963
    draw()
    cancelAnimationFrame(frame)
    frame = requestAnimationFrame(tick)
    return new Promise((resolve) => { done = resolve })
  },
  seek: (ms, name = run?.name) => { if (name !== run?.name) choose(name); held = true; cancelAnimationFrame(frame); frame = 0; drift = 0; now = ms; draw(); return window.bgit.state() },
  state: () => ({ name: run.name, now, over: now >= run.git.ms && now >= run.bgit.ms, git: { ms: run.git.ms, count: reached(run.git, run.total, now) }, bgit: { ms: run.bgit.ms, count: reached(run.bgit, run.total, now) }, total: run.total, unit: run.unit }),
}

picker.addEventListener('click', ({ target }) => {
  const button = target.closest('button')
  if (!button) return
  if (!still.matches || !button.value) return window.bgit.run(button.value || run.name)
  window.bgit.seek(1e9, button.value)
  tell()
})

get('copy').addEventListener('click', async ({ currentTarget }) => {
  const line = document.querySelector('.install code')
  try { await navigator.clipboard.writeText(line.textContent); currentTarget.textContent = 'Copied' } catch { getSelection().selectAllChildren(line) }
  clearTimeout(waiting)
  waiting = setTimeout(() => { get('copy').textContent = 'Copy' }, 1600)
})

const again = () => { stale = true; if (run && !frame) draw() }
new ResizeObserver(again).observe(canvas)
dark.addEventListener('change', again)
document.addEventListener('visibilitychange', again)

const first = asked.get('run')
if (asked.has('at')) window.bgit.seek(Number(asked.get('at')), first ?? race.runs[0].name)
else if (still.matches && !first) window.bgit.seek(1e9, race.runs[0].name)
else window.bgit.run(first ?? race.runs[0].name)
lanes.classList.add('ready')
