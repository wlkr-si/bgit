CHECKS = [
    ('unreadable-lists', 'stops/shut-links.sh', 'notroot'),
    ('lists-as-git-finds-them', 'stops/lists-fine.sh', 'notroot'),
    ('diff-algorithm', 'stops/algorithm.sh', ''),
    ('pull-rebase', 'stops/pull-rebase.sh', 'slow'),
    ('ordinary-places', 'stops/ordinary-places.sh', 'slow'),
]
