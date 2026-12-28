=== setup
export LC_ALL=C GIT_AUTHOR_NAME=a GIT_AUTHOR_EMAIL=a@example.invalid GIT_COMMITTER_NAME=a GIT_COMMITTER_EMAIL=a@example.invalid
fresh() { git init -q -b main "$1"; echo hello > "$1/a.txt"; git -C "$1" add a.txt; git -C "$1" commit -q -m first; }
ends() { local r=0; "$@" > ../said 2>&1 || r=$?; cat ../said; [ $r -lt 128 ] && [ -s ../said ]; }
long=$(printf 'a%.0s' $(seq 200)); stars=$(printf '*a%.0s' $(seq 12))

=== hold a-config-that-includes-itself seconds=30
fresh r; for i in $(seq 40); do printf '[include]\n\tpath = config.extra\n'; done > r/.git/config.extra; printf '[include]\n\tpath = config.extra\n' >> r/.git/config; cd r; ends $G status

=== hold attributes-linked-to-dev-zero seconds=30
fresh r; ln -s /dev/zero r/.gitattributes; git -C r add .gitattributes; git -C r commit -qm link; echo more >> r/a.txt; cd r; ends $G status; ends $G diff

=== hold ignore-file-linked-to-dev-zero seconds=30
fresh r; ln -s /dev/zero r/.gitignore; git -C r add .gitignore; git -C r commit -qm link; touch r/new; cd r; ends $G status

=== hold cloning-attributes-linked-to-dev-zero seconds=30
fresh origin; ln -s /dev/zero origin/.gitattributes; git -C origin add .gitattributes; git -C origin commit -qm link; ends $G clone origin got

=== hold an-ignore-pattern-with-many-stars seconds=30
fresh r; printf '%sb\n' "$stars" > r/.gitignore; touch "r/$long"; cd r; ends $G status

=== hold an-attribute-pattern-with-many-stars seconds=30
fresh r; printf '%sb -diff\n' "$stars" > r/.gitattributes; echo 1 > "r/$long"; git -C r add -A; git -C r commit -qm s; echo 2 >> "r/$long"; cd r; ends $G diff

=== hold an-include-pattern-with-many-stars seconds=30
fresh r; printf '[includeIf "gitdir:%sb"]\n\tpath = none\n' "$stars" >> r/.git/config; cd r; ends $G status
