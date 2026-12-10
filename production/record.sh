#!/bin/bash
set -eu
umask 077
job=$1
common=$2
base=$3
first_cpu=$4
uid=$(id -u)
cd "$job"
group=$(sed -n 's/^0:://p' /proc/self/cgroup)
case "$group" in /user.slice/user-"$uid".slice/user@"$uid".service/app.slice/*.scope) ;; *) exit 69 ;; esac
test "$(cat "/sys/fs/cgroup$group/memory.max")" = 3221225472
test "$(cat "/sys/fs/cgroup$group/memory.swap.max")" = 0
test "$(cat "/sys/fs/cgroup$group/pids.max")" = 256
lane=$(python3 -c 'import json; print(json.load(open("input/lane.json"))["lane"])')
case "$lane" in [0-3]) ;; *) exit 69 ;; esac
start=$((first_cpu+lane*2))
printf '%s\n' "$group" > scope
sha256sum -c inputs.sha256
mkdir result
python3 "$common/seccomp_profile.py" "$job/seccomp.bpf"
exec 9< "$job/seccomp.bpf"
ct=0
timeout 720 nice -n 10 taskset -c "$start,$((start+1))" bwrap --unshare-all --die-with-parent --new-session --clearenv --cap-drop ALL --seccomp 9 \
  --ro-bind /usr /usr --tmpfs /usr/local --symlink usr/lib /lib --symlink usr/lib64 /lib64 --symlink usr/bin /bin \
  --dir /var --dir /var/lib --dir /var/lib/xkb --dir /etc --ro-bind /etc/ld.so.cache /etc/ld.so.cache \
  --ro-bind /etc/fonts /etc/fonts --proc /proc --dev /dev --tmpfs /tmp \
  --ro-bind "$base/xdeb" /xdeb --ro-bind "$base/env" /runtime --ro-bind "$base/ffmpeg-static" /ffmpeg \
  --ro-bind "$base/Godot_v4.6.2-stable_linux.x86_64" /gd/Godot \
  --ro-bind "$base/gamecraft-bench/gamecraft_bench" /bench/gamecraft_bench \
  --ro-bind "$job/input" /input --ro-bind "$common/execution/tools" /tools \
  --ro-bind "$common/record_all.py" /lane.py --bind "$job/result" /out \
  --setenv PATH /tools:/runtime/bin:/usr/bin --setenv HOME /tmp --setenv PYTHONPATH /bench --setenv LP_NUM_THREADS 2 \
  /runtime/bin/python -B /lane.py > "$job/worker.log" 2>&1 || ct=$?
exec 9<&-
if test "$ct" != 0; then
  printf '%s\n' "$ct" > exit.code
  exit "$ct"
fi
printf '0\n' > exit.code
