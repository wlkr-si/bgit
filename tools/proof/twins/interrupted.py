CHECKS = [
    ('rename-killed', 'refs/rename-killed.sh', 'linux'),
    ('interrupted', 'refs/interrupted.sh', ''),
    ('ignored-signal', 'refs/ignored-signal.sh', ''),
    ('dates', 'refs/dates.sh', ''),
    ('rename-stopped', 'stops/rename-stopped.sh', 'slow'),
]


def run(twins):
    twins.scripts(CHECKS)
