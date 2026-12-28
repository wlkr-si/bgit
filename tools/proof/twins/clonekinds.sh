=== setup
export HOME=$(dirname "$PWD")/home; mkdir -p "$HOME"
make() {
  git init -q -b main o; cd o
  for i in 1 2 3; do echo $i > f; mkdir -p d; echo $i > d/g$i; git add -A; git commit -qm $i; done
  git tag -a -m old old HEAD~2; git branch behind HEAD~1
  git switch -q -c side HEAD~1; echo s > s; git add s; git commit -qm side; git tag onside
  git switch -q main; git merge -q --no-ff -m merge side; echo 4 > f; git commit -qam 4
  git tag -a -m tip tip; git tag light HEAD~1; git gc -q; echo 5 > f; git commit -qam 5; cd ..
}

=== check single
make; $G clone -q --single-branch $PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check folder-depth
make; $G clone -q --depth 1 $PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-1
make; $G clone -q --depth 1 file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-2
make; $G clone -q --depth 2 file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-3
make; $G clone -q --depth 3 file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-past-the-end
make; $G clone -q --depth 99 file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-all-branches
make; $G clone -q --depth 2 --no-single-branch file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-branch
make; $G clone -q --depth 1 -b side file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-tag
make; $G clone -q --depth 1 -b tip file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-bare
make; $G clone -q --bare --depth 2 file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check single-url
make; $G clone -q --single-branch file://$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check single-ssh
make; $G clone -q --single-branch far:$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check depth-ssh
make; $G clone -q --depth 2 far:$PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check bare
make; $G clone -q --bare $PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check bare-single
make; $G clone -q --bare --single-branch $PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort

=== check single-named
make; $G clone -q -b side --single-branch $PWD/o got 2>err; echo "rc $?"; grep -i '^warning' err; rm err; git -C got log --all --format='%H %p %d'; cat got/shallow got/.git/shallow 2>/dev/null | sort
