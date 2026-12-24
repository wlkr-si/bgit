import platform
import shutil


def run(twins):
    why = 'linux' if platform.system() != 'Linux' else '' if shutil.which('cc') else 'cc'
    if why:
        twins.skipped[why] = twins.skipped.get(why, 0) + 1
        return
    twins.script_of('flush.sh', ['bash'])
