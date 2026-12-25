CHECKS = [
    ('damaged', 'packs/damaged.py', ''),
    ('fan-gone', 'packs/fan-gone.sh', ''),
    ('fan-mend', 'packs/fan-mend.sh', ''),
    ('gc-lock', 'packs/gc-lock.py', ''),
    ('gcpid-journal', 'packs/gcpid-journal.sh', ''),
    ('graph-chain', 'packs/graph-chain.py', ''),
    ('keep-race', 'packs/keep-race.py', ''),
    ('keep-same-name', 'packs/keep-same-name.py', ''),
    ('kept-pack', 'packs/kept.py', ''),
    ('repository-kinds', 'packs/kinds.py', ''),
    ('left-out', 'packs/left-out.py', ''),
    ('reuse', 'packs/reuse.sh', ''),
    ('ring', 'packs/ring.py', ''),
    ('killed-gc', 'packs/sample.sh', ''),
    ('sealed', 'packs/sealed.sh', ''),
    ('unsaid', 'packs/unsaid.sh', 'cc'),
    ('many-packs', 'packs/many-packs.py', 'slow'),
    ('gc-days', 'tidying/gc-days.sh', 'slow'),
    ('gc-stopped', 'tidying/gc-stopped.sh', 'slow'),
    ('holds', 'tidying/holds.sh', 'slow'),
    ('orphan-pack', 'tidying/orphan-pack.sh', ''),
    ('reused-piece-editor', 'tidying/reused-piece-editor.sh', ''),
    ('reused-piece', 'tidying/reused-piece.sh', 'slow'),
    ('readers', 'reading/readers.py', 'cc'),
    ('server-window', 'reading/server-window.sh', 'cc'),
    ('pack-window', 'reading/pack-window.py', 'slow cc'),
    ('pack-taken', 'stops/pack-taken.sh', 'cc'),
]


def run(twins):
    twins.scripts(CHECKS)
