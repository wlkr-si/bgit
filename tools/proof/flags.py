import collections
import os
import random
import subprocess

DIFF = ['--stat', '--numstat', '--shortstat', '--name-only', '--name-status', '--raw', '--summary', '-p', '-U0', '-U1', '-U7', '--stat=60', '--stat=100,40', '--stat-width=50', '--compact-summary', '--no-renames', '-M', '-M90%', '-R', '-w', '-b', '--ignore-blank-lines', '--ignore-space-at-eol', '--color', '--no-color', '--no-prefix', '--full-index', '--abbrev=12', '-z', '--diff-filter=AM', '--diff-filter=D', '--diff-filter=R', '-a', '--text', '--src-prefix=x/', '--dst-prefix=y/', '--patch-with-stat', '--no-patch', '-s', '--exit-code', '--quiet', '--dirstat', '--check', '--binary', '--word-diff', '--function-context', '-W', '--inter-hunk-context=3', '--relative', '--no-ext-diff', '--minimal', '--patience', '--find-copies', '-C', '--ws-error-highlight=all', '--indent-heuristic', '--no-indent-heuristic', '--stat-count=3', '--submodule', '--output-indicator-new=>', '--skip-to=x', '-Gstatic', '-Sstatic', '--pickaxe-all', '-O/dev/null']
LOG = ['--oneline', '--reverse', '--merges', '--no-merges', '--first-parent', '--graph', '--decorate', '--decorate=full', '--no-decorate', '--date=iso', '--date=short', '--date=relative', '--date=raw', '--date=unix', '--date=rfc', '--date=iso-strict', '--date=local', '--date=human', '--date=format:%Y-%m-%d %H', '--abbrev-commit', '--no-abbrev-commit', '--parents', '--children', '--format=%H', '--format=%h %s', '--pretty=short', '--pretty=full', '--pretty=fuller', '--pretty=raw', '--pretty=email', '--pretty=reference', '--pretty=oneline', '--format=format:%an%n%b', '--format=%ar %cr|%aD|%ci|%cs|%as|%at|%cI', '--format=%d%D|%p|%t|%T|%P', '--format=%B%x00%N', '--format=%C(red)%h%Creset %<(20,trunc)%s|%>(12)%an', '--format=%gd %e %f %m', '--format=%(trailers)', '--format=%aN%aE%al%aL%ce%cL%cn', '--format=%C(auto)%h%d %s %C(bold blue)<%an>%Creset', '--format=%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset', '--format=%C(always,red bold)%h%C(reset)%C(#ff8800)%s', '--topo-order', '--date-order', '--author-date-order', '--all', '--branches', '--tags', '--since=2.years', '--until=2020-01-01', '--after=2015-06-01', '--before=1.week', '--max-parents=1', '--min-parents=2', '--cherry-mark', '--left-right', '--boundary', '--simplify-merges', '--full-history', '--simplify-by-decoration', '--follow', '--source', '--notes', '--no-notes', '--show-signature', '--log-size', '--no-walk', '--cc', '-c', '-m', '--diff-merges=first-parent', '--no-diff-merges', '--encoding=UTF-8', '--skip=5', '--invert-grep', '-i', '-E', '-F', '-P', '--all-match', '--no-mailmap', '--use-mailmap', '--clear-decorations', '--decorate-refs=refs/tags/*', '-t', '--expand-tabs', '--no-expand-tabs', '--not', '--stdin', '--ancestry-path', '--dense', '--sparse', '--remove-empty', '--no-commit-id', '--show-pulls']
REV_LIST = LOG[:5] + ['--count', '--parents', '--timestamp', '--objects', '--topo-order', '--date-order', '--children', '--all', '--no-commit-header', '--format=%h %s', '--header', '--left-right', '--boundary', '--disk-usage', '--no-walk']
BLAME = ['-l', '-s', '-e', '-f', '-n', '-p', '--line-porcelain', '--root', '--abbrev=10', '-t', '-w', '-M', '-C', '--date=short', '--date=iso', '--first-parent', '-c', '--incremental', '--show-stats', '-b', '--reverse', '--color-lines', '-L5,30', '-L10,+5', '-L/a/,+3']
STATUS = ['-s', '-b', '--porcelain', '--porcelain=v2', '--long', '-v', '-vv', '-u', '-uno', '-uall', '-unormal', '--ignored', '-z', '--no-renames', '--renames', '--show-stash', '--ahead-behind', '--no-ahead-behind', '--column', '--branch', '--find-renames=50']


def run(box, repository, count, seed):
    seed = random.randrange(1_000_000) if seed is None else seed
    chance = random.Random(seed)
    env = dict(box.env, GIT_OPTIONAL_LOCKS='0', GIT_CEILING_DIRECTORIES=os.path.dirname(repository), COLUMNS='80')

    def ask(args):
        return box.run(args, repository, env, timeout=60, merge=False)

    def listed(*args):
        return [x for x in ask(['git', *args])[1].decode(errors='replace').split('\n') if x]

    revs = listed('rev-list', '--all', '-n', '4000')
    tags = listed('tag')
    files = [x for x in listed('ls-files') if ' ' not in x and '"' not in x]
    dirs = sorted({os.path.dirname(f) for f in files if '/' in f})
    if not revs or not files:
        print(f'NOT PROVEN: {repository} is not a repository with commits and files')
        return 1

    def rev():
        r = chance.random()
        if r < .3 and tags:
            return chance.choice(tags)
        if r < .6:
            return chance.choice(revs)[:chance.choice([12, 40])]
        if r < .8:
            return f'HEAD~{chance.randrange(min(300, len(revs)))}'
        return 'HEAD'

    def path():
        return chance.choice(files) if chance.random() < .6 or not dirs else chance.choice(dirs)

    def pick(options, counts):
        return chance.sample(options, chance.choice(counts))

    def make():
        verb = chance.choice(['log'] * 4 + ['show'] * 2 + ['diff'] * 3 + ['rev-list', 'blame', 'status'])
        a = [verb]
        if verb == 'log':
            a += pick(LOG, [0, 1, 1, 2, 3]) + pick(DIFF, [0, 0, 1, 1, 2])
            if chance.random() < .15:
                a.append('--grep=' + chance.choice(['fix', 'test', 'the', 'static', 'Merge', 'TODO']))
            if chance.random() < .15:
                a.append('--author=' + chance.choice(['Junio', 'Jeff', 'a', 'torvalds']))
            a.append(chance.choice(['-5', '-20', '-n30', '--max-count=60']))
            r = chance.random()
            if r < .3:
                a.append(rev())
            elif r < .5:
                a.append(rev() + ('..' if r < .45 else '...') + rev())
            if chance.random() < .4:
                a += ['--', path()]
        elif verb == 'show':
            a += pick(LOG[:38], [0, 1, 1]) + pick(DIFF, [0, 1, 2])
            r = chance.random()
            if r < .6:
                a.append(rev())
            elif r < .7:
                a += [rev(), rev()]
            elif r < .8:
                a.append(rev() + ':' + path())
            elif r < .9:
                a.append(rev() + '^{tree}')
            if chance.random() < .15:
                a += ['--', path()]
        elif verb == 'diff':
            a += pick(DIFF, [0, 1, 1, 2, 3])
            r = chance.random()
            if r < .45:
                a += [rev(), rev()]
            elif r < .7:
                a.append(rev() + ('..' if r < .6 else '...') + rev())
            elif r < .8:
                a.append(rev())
            elif r < .9:
                a.append('--cached')
            if chance.random() < .5:
                a += ['--', path()]
        elif verb == 'rev-list':
            a += pick(REV_LIST, [0, 1, 2]) + [chance.choice(['-5', '-50', '--skip=3'])]
            a.append(chance.choice([rev(), rev() + '..' + rev(), 'HEAD']))
            if chance.random() < .3:
                a += ['--', path()]
        elif verb == 'blame':
            a += pick(BLAME, [0, 1, 1, 2])
            if chance.random() < .5:
                a.append(rev())
            a += ['--', chance.choice(files)]
        else:
            a += pick(STATUS, [0, 1, 2, 3])
            if chance.random() < .2:
                a += ['--', path()]
        return a

    print(f'{repository}, seed {seed}', flush=True)
    same = refused = 0
    wrong = []
    why = collections.Counter()
    for _ in range(count):
        a = make()
        gc, go, _ = ask(['git', *a])
        bc, bo, be = ask([box.bgit, *a])
        if bc == 2 and be.startswith(b'bgit: ') or bc not in (0, 1, 'timeout') and b'(unsupported)' in be:
            refused += 1
            why[be.decode(errors='replace').strip()[:90]] += 1
        elif 'timeout' not in (gc, bc) and (gc == 0) == (bc == 0) and go == bo:
            same += 1
        else:
            wrong.append(a)
            if len(wrong) <= 25:
                x, y = go.split(b'\n'), bo.split(b'\n')
                at = next((i for i in range(min(len(x), len(y))) if x[i] != y[i]), min(len(x), len(y)))
                print(f'DIFFERS {subprocess.list2cmdline(a)} (git exit {gc}, bgit exit {bc})')
                print('  git :', x[at][:110] if at < len(x) else b'<end>')
                print('  bgit:', y[at][:110] if at < len(y) else b'<end>', be[:90], flush=True)
    print(f'{same} the same, {len(wrong)} different, {refused} refused of {count}')
    for reason, n in why.most_common(15):
        print(f'  {n:5} {reason}')
    version = box.git_version()
    if wrong:
        print(f'NOT PROVEN: {len(wrong)} of {count} random commands differ from {version}. Repeat with --seed {seed}.')
        return 1
    print(f'PROVEN: bgit gave the output of {version} or refused, for {count} random commands on this repository (seed {seed}). It says nothing about other commands.')
    return 0
