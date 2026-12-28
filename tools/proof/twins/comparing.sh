=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_AUTHOR_DATE='1700000000 +0000' GIT_COMMITTER_DATE='1700000000 +0000'
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
seed() { git init -q -b main .; git config core.abbrev 12; }
rows() { printf '%s\n' "$@"; }
two() { seed; rows $1 > f; git add f; git commit -qm one; rows $2 > f; git commit -qam two; }
hot() { seed; { echo u; for i in $(seq 1 70); do echo; done; } > f; git add f; git commit -qm one; { for i in $(seq 1 30); do echo; done; echo v; for i in $(seq 1 40); do echo; done; echo u; } > f; git commit -qam two; }
moved() { seed; for i in $(seq 1 60); do echo "int f$i(void)"; echo "{"; echo "    return $i;"; echo "}"; echo; done > f; git add f; git commit -qm one; { sed -n '101,200p' f; sed -n '1,100p' f | sed 's/return 7;/return 77;/'; sed -n '201,300p' f; } > g; mv g f; printf 'tail' >> f; git commit -qam two; }
every() { for a in myers minimal patience histogram default HISTOGRAM; do git config diff.algorithm $a; echo "== $a"; $G diff HEAD~1; $G diff --stat HEAD~1; $G diff --numstat HEAD~1; $G diff --shortstat HEAD~1; $G show HEAD; $G log -p; $G log --stat; $G blame -s f; done; git config --unset diff.algorithm; }
flags() { for a in --minimal --patience --histogram --diff-algorithm=myers --diff-algorithm=histogram ; do echo "== $a"; $G diff $a HEAD~1; $G log -p $a; done; $G diff --diff-algorithm patience HEAD~1; for a in minimal patience histogram; do $G blame -s --diff-algorithm=$a f; $G blame -s --diff-algorithm $a f; done; git config diff.algorithm histogram; $G diff --diff-algorithm=myers HEAD~1; git config --unset diff.algorithm; }
export -f seed rows two hot moved every flags

=== check unique-line-moved
two "u p p p" "p p p u"; every; flags

=== check no-shared-unique-line
two "a a a a" "b c d a e a f"; every; flags

=== check common-end-taken-first
two "a a b" "a b a b b"; every; flags

=== check later-copy-after-mending
two "b c b b c b" "c c b a"; every

=== check mended-lines-gone-over-again
two "a c b c b c d" "b d b a b c b d"; every; flags

=== check later-of-two-runs
two "b f e d" "e f f e b b f f e"; every

=== check more-than-sixty-four-copies
hot; every; flags

=== check moved-blocks-and-no-last-newline
moved; every; flags

=== check returns-before-newlines
seed; printf 'z\r\na\r\n\r\nb\r\n}\r\n' > f; git add f; git commit -qm one; printf 'b\r\n}\r\nz\r\nc\r\n\r\na\r\n' > f; git commit -qam two; every

=== check search-by-change-ignores-the-way
two "a c b c b c d x" "b d b a b c b d x"; for a in myers histogram patience; do git config diff.algorithm $a; for n in a b c d; do echo "$a $n"; $G log --oneline -G$n; done; done

=== check combined-diff-of-a-merge
seed; rows 1 a c b c b c d 2 3 4 5 6 > f; git add f; git commit -qm one; git branch side; rows 1 b d b a b c b d 2 3 4 5 6 > f; git commit -qam two; git switch -q side; rows 1 a c b c b c d 2 3 4 5 six > f; git commit -qam three; git switch -q main; git merge -q --no-commit side; rows z 1 b d b a b c b d 2 3 4 5 six > f; git commit -qam four; for a in patience histogram; do git config diff.algorithm $a; $G show HEAD; $G log --cc -p -3; done

=== check summary-of-a-commit
two "x" "u p p p"; git config diff.algorithm histogram; rows p p p u > f; $G commit -am three

=== check summary-of-a-pull
two "u p p p" "p p p u"; git clone -q . ../near; git -C ../near config diff.algorithm histogram; git -C ../near reset -q --hard HEAD~1; cd ../near; $G pull 2>/dev/null

=== check blame-flags linux
seed; printf 'a\na\na\na\na' > f; git add f; git commit -qm one; printf 'b\nb\nb\nb\nb\na\nb\nb\n' > f; git commit -qam two; for a in --minimal --diff-algorithm=patience --diff-algorithm=histogram; do echo "== $a"; $G blame -s $a f; done; for c in minimal histogram; do git config diff.algorithm $c; echo "== $c"; $G blame -s f; $G blame -s --diff-algorithm=myers f; done

=== refuse blame-minimal-with-histogram
two "a" "b"
--- then
$G blame --histogram --diff-algorithm=histogram --minimal f

=== refuse diff-algorithm-unknown-in-log
two "a" "b"; git config diff.algorithm fastest
--- then
$G log --oneline

=== refuse diff-algorithm-unknown-in-status
two "a" "b"; git config diff.algorithm fastest
--- then
$G status

=== refuse diff-algorithm-unknown
two "a" "b"; git config diff.algorithm fastest
--- then
$G diff HEAD~1

=== refuse diff-algorithm-flag-unknown
two "a" "b"
--- then
$G diff --diff-algorithm=fastest HEAD~1

=== check attributes-of-both-sides
seed; rows 1 2 3 4 5 6 7 8 9 > f; cp f h; ln -s target k; cp f m; git add .; git commit -qm one
sed 's/5/five/' f > g; rm f; rm h; ln -s target h; rm k; rows a b c > k; mv m n; git add -A; git commit -qm two
all() { for o in --stat --numstat --shortstat --dirstat=lines --compact-summary '--stat --no-renames' -p '-p -w' '-p -R' '--stat -R' '-p --text' '-p --word-diff' --check '-S5 --stat' '-Gfive --stat'; do echo "== $o"; $G diff $o HEAD~1 HEAD; echo rc=$?; done; $G log --stat --format=%s; $G show --format=%s; $G diff --cached --numstat HEAD~1; }
for a in '* -diff' 'f -diff' 'g -diff' 'h -diff' 'k -diff' 'f diff' 'g diff'; do echo "$a" > .git/info/attributes; echo "== $a"; all; done

=== refuse textconv-under-the-old-name
two "a b c d e f g h" "a b c d x f g h"; git mv f g; git commit -qm three; git config diff.up.textconv cat; echo 'f diff=up' > .git/info/attributes
--- then
$G show

=== refuse textconv-under-the-old-name-with-an-edit
two "a b c d e f g h" "a b c d x f g h"; git mv f g; rows a b c d e f g h > g; git commit -qam three; git config diff.up.textconv cat; echo 'f diff=up' > .git/info/attributes
--- then
$G show
