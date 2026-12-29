#!/usr/bin/env bash
# Samples a container's memory (like docker stats: usage minus inactive page cache) every 0.5 s,
# and its CPU time, until the stop file appears. Prints: peak_mem_mb avg_mem_mb cpu_cores_used
set -euo pipefail
cid=$(docker inspect -f '{{.Id}}' "$1"); stop="$2"
mem=/sys/fs/cgroup/memory/docker/$cid; cpu=/sys/fs/cgroup/cpuacct/docker/$cid
if [ -f /sys/fs/cgroup/system.slice/docker-$cid.scope/memory.current ]; then v2=/sys/fs/cgroup/system.slice/docker-$cid.scope; else v2=; fi
read_mem() {
  if [ -n "$v2" ]; then u=$(cat $v2/memory.current); i=$(awk '/^inactive_file /{print $2}' $v2/memory.stat)
  else u=$(cat $mem/memory.usage_in_bytes); i=$(awk '/^total_inactive_file /{print $2}' $mem/memory.stat); fi
  echo $(( u - i ))
}
read_cpu() { if [ -n "$v2" ]; then awk '/^usage_usec/{print $2*1000}' $v2/cpu.stat; else cat $cpu/cpuacct.usage; fi; }
c0=$(read_cpu); t0=$(date +%s%N); peak=0; sum=0; n=0
while [ ! -f "$stop" ]; do
  m=$(read_mem); (( m > peak )) && peak=$m; sum=$((sum + m)); n=$((n + 1)); sleep 0.5
done
c1=$(read_cpu); t1=$(date +%s%N)
awk -v p=$peak -v s=$sum -v n=$n -v c=$((c1 - c0)) -v t=$((t1 - t0)) 'BEGIN{printf "%.1f %.1f %.3f\n", p/1048576, (n?s/n:0)/1048576, c/t}'
