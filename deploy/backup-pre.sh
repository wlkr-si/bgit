#!/bin/sh
exec runuser -u @USER@ -- /srv/bgit/bgit snapshot --root /srv/bgit/data --to /srv/bgit/backup/repositories
