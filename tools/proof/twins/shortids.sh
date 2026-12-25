=== setup
export LC_ALL=C TZ=UTC GIT_AUTHOR_NAME=T GIT_COMMITTER_NAME=T GIT_AUTHOR_EMAIL=t@example.invalid GIT_COMMITTER_EMAIL=t@example.invalid
export GIT_AUTHOR_DATE='1700000000 +0000' GIT_COMMITTER_DATE='1700000000 +0000'
unset GIT_EDITOR GIT_CONFIG_COUNT XDG_CONFIG_HOME
many() {
  git init -q -b main .; git config core.abbrev 4; git config gc.auto 0; git config maintenance.auto false
  for i in $(seq 1 700); do echo "v $i" > f$i; done; git add .; git commit -qm one
  for i in $(seq 1 700); do echo "w $i" > f$i; done; git commit -qam two
  p=$(git rev-parse HEAD); for i in $(seq 1 300); do p=$(git commit-tree -p $p -m c$i HEAD^{tree}); echo "create refs/heads/b$i $p"; done | git update-ref --stdin
  git update-ref refs/heads/main $p
}
reads() { $G log --oneline; $G log --format='%h %t %p'; $G log --raw --abbrev-commit -3; $G log -p --skip=300; $G show HEAD~300; $G diff HEAD~301 HEAD~300; $G branch -v; $G rev-list --abbrev-commit HEAD | head -50; $G status; }
export -f many reads

=== check loose-ids
many; echo "loose $(git count-objects | cut -d' ' -f1)"; reads

=== check loose-ids-in-blame linux
many; $G blame f1; $G blame -s f2; echo "z 1" > f1; $G blame f1 | sed 's/ [0-9-]* [0-9:]* +0000/ then/'

=== check loose-ids-borrowed
mkdir in; cd in; many; cd ..; git clone -q -s in out; cd out; git config core.abbrev 4; reads

=== check loose-ids-of-unsaved-files
many; for i in $(seq 1 700); do echo "x $i" > f$i; done; $G diff

=== check loose-ids-in-a-commit-summary state
many; for i in $(seq 1 60); do echo "y $i" > f$i; $G commit -qam y$i; echo "y again $i" > f$i; $G commit -am z$i; done

=== check loose-ids-on-switching state
many; for i in $(seq 1 40); do $G switch -q --detach b$i; $G status; $G branch -v | head -2; $G switch main; done 2>&1
