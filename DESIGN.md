---
version: alpha
name: bgit.wlkr.si
description: The one page that shows bgit off, in site/.
omitted:
  - section: colors
    reason: wlkr/ui holds them, copied into site/theme.css
  - section: typography
    reason: wlkr/ui holds them, copied into site/theme.css
  - section: rounded
    reason: wlkr/ui holds them
  - section: spacing
    reason: wlkr/ui holds them
  - section: motion
    reason: wlkr/ui holds them
  - section: components
    reason: wlkr/ui holds them
---

## Overview

The studio look: black and white, Geist, and green only for focus. The page has one job. Somebody on a phone feels the difference between git and bgit in five seconds, by watching both run the same command at the speed each really ran.

## Colors

The one place with colour is bgit's line. A single stroke splits into one strand for each core of the machine that was recorded, and comes back together as one. By night the strands add up to white. By day they add up to black. Git's line stays a single plain stroke, as thick as bgit's.

A strand is dim while its part of the answer has not come out, and bright once it has.

## Layout

The race fills the first screen, with the words, the choice of commands and the install line around it. Everything else goes below, as a short heading beside a few lines. Text never sits on a strand.

## Voice & Content Strategy

Short and plain, with a little wit. Say what bgit cannot do and where Git is faster as clearly as what it does well.

Every time and count comes from `site/race.json` or `docs/proof.md`, with Git's number beside bgit's.

## Do's and Don'ts

- Don't put a second light or any other colour on the page.
- Don't delay, trim or rescale either side of the race. Git is ahead at first in `log`, and the page shows it.
- Don't use glass, a drop of blood or Anomaly's artwork.
- Don't type a colour by hand. Use the wlkr/ui variables.
- Don't add an explaining line where the layout can show it.
