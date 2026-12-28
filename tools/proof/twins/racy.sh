=== setup
export LC_ALL=C GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.invalid GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.invalid
fresh() { git init -q -b main "$1"; echo hello > "$1/a.txt"; git -C "$1" add a.txt; git -C "$1" commit -q -m first; }
racy() {
  for i in $(seq 1 80); do
    rm -rf racy; mkdir racy
    (cd racy && git init -q -b main . && printf 'aaaa\n' > f && git add f && git commit -qm a && git branch o && echo n > n && git add n && git commit -qm n
      $G switch -q o && printf 'bbbb\n' > f && sleep 0.02 && eval "$1") >/dev/null 2>&1 || true
    [ "$(cat racy/f)" = bbbb ]
    [ "$(git -C racy status --porcelain f)" = " M f" ]
  done
}

=== hold an-edit-within-one-tick-after-add slow linux seconds=600
racy 'echo x > g; $G add g'

=== hold an-edit-within-one-tick-after-commit slow linux seconds=600
racy 'echo x > g; git add g; $G commit -qm g'

=== hold an-edit-within-one-tick-after-commit-a slow linux seconds=600
racy 'echo x > n; git add n; $G commit -qm g; $G add f -n'
