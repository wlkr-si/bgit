=== setup
refused() { "$@" >/dev/null 2>&1 && echo "went through" || echo refused; }

=== step source
git init -q -b main src; cd src; for i in $(seq 40); do mkdir -p d$((i%4)); echo "file $i" > d$((i%4))/f$i; done; ln -s d1/f1 l; echo x > run; chmod +x run; git add -A; git commit -qm one; git tag -a t1 -m t1; echo more >> d1/f1; git commit -qam two; git branch side HEAD~; git tag light; echo three >> d2/f2; git commit -qam three; cd ..; git clone -q --bare src served.git

=== step folder
$G clone -q src folder; echo "rc $?"; git -C folder log --oneline -3

=== step file-url
$G clone -q file://$PWD/src byurl; echo "rc $?"

=== step bare
$G clone -q --bare src mirror.git; echo "rc $?"

=== step ssh
$G clone -q far@x:$PWD/served.git over; echo "rc $?"

=== step depth
$G clone -q --depth 1 file://$PWD/src shallow; echo "rc $?"; git -C shallow log --oneline

=== step tag
$G clone -q -b t1 src tagged 2>/dev/null; echo "rc $?"

=== step branch
$G clone -q -b side src sided; echo "rc $?"

=== step no-checkout
$G clone -q --no-checkout src hollow; echo "rc $?"

=== step occupied
mkdir taken; echo mine > taken/keep; refused $G clone -q src taken; ls taken; cat taken/keep

=== step missing
refused $G clone -q far@x:$PWD/nothing gone; ls -d gone 2>/dev/null; echo end
