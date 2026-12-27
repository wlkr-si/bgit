# bgit.wlkr.si

One static page. Git and bgit replay the same recorded command, and bgit's line splits into a strand for each core. The look is in [DESIGN.md](../DESIGN.md).

## Change it

`race.json` is a recording of real runs, and the times under it come from the tables in [docs/proof.md](../docs/proof.md#speed). Nothing on the page is timed by hand. After either changes, put the numbers in the page:

```sh
node site/page.mjs
```

`theme.css` is wlkr/ui's own colours and type, copied by `node site/theme.mjs`. Don't edit it.

To preview it with its real headers, run this from a [`wlkr-si/website`](https://github.com/wlkr-si/website) checkout:

```sh
npx --no-install wrangler dev --local --config /absolute/path/to/bgit/site/wrangler.jsonc
```

Look at it in light, dark, at phone size, with reduced motion and with JavaScript off.

## Drive it

| Address | What it does |
| --- | --- |
| `/?run=diff` | Runs that race, even with reduced motion |
| `/?run=diff&at=400` | Holds it still, 400 ms in |

In the page, `bgit` does the same:

| | |
| --- | --- |
| `bgit.names` | The races there are |
| `await bgit.run('log')` | Runs one at the speed it really ran, and resolves when both have finished and the light has settled |
| `bgit.seek(2500, 'log')` | Draws exactly 2,500 ms in, and holds |
| `bgit.state()` | The time, and how much each has printed |

For a video, call `seek` once for each frame, 1000 / 60 ms apart, and take a picture each time. It plays back at true speed however slow the pictures were to take.

## The pictures

`card.png`, `apple-touch-icon.png` and the `line-*.webp` stills are pictures of the page. The stills stand in where there is no JavaScript or no WebGL 2. With a preview running, take them again after changing how the line looks:

```sh
node site/stills.mjs /path/to/playwright-core/index.mjs http://127.0.0.1:8787/
```

## Publish

Commit first. From the `wlkr-si/website` checkout, with the Cloudflare token in memory:

```sh
npx --no-install wrangler deploy --config /absolute/path/to/bgit/site/wrangler.jsonc
```

To undo a release, use Wrangler's `rollback` with the previous version ID.
