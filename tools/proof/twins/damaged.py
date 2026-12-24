def run(twins):
    if not twins.slow:
        twins.skipped['slow'] = twins.skipped.get('slow', 0) + 1
        return
    twins.script_of('fuzz-files.py', ['python3'], 3600)
