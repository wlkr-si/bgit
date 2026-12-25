import { writeFileSync } from 'node:fs'

const { cssVars } = await (await fetch('https://ui.wlkr.si/r/theme.json')).json()
const own = (values) => Object.entries(values).filter(([name]) => name.startsWith('wlkr-')).map(([name, value]) => `  --${name}: ${value};`).join('\n')
writeFileSync(new URL('theme.css', import.meta.url), `:root {\n${own(cssVars.light)}\n}\n@media (prefers-color-scheme: dark) {\n  :root {\n${own(cssVars.dark).replace(/^/gm, '  ')}\n  }\n}\n`)
