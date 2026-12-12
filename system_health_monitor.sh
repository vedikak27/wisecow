#!/usr/bin/env bash
# System Health Monitoring Script (Linux)
# Checks CPU, memory, disk and process count; prints alerts and appends them to a log file.
# Usage: ./system_health_monitor.sh [-c CPU%] [-m MEM%] [-d DISK%] [-p PROCS] [-l LOGFILE]
# Exit code: 0 = healthy, 1 = at least one threshold exceeded.

CPU_T=80; MEM_T=80; DISK_T=80; PROC_T=300; LOG="./system_health.log"
while getopts "c:m:d:p:l:h" o; do
  case $o in
    c) CPU_T=$OPTARG ;; m) MEM_T=$OPTARG ;; d) DISK_T=$OPTARG ;;
    p) PROC_T=$OPTARG ;; l) LOG=$OPTARG ;;
    *) sed -n '2,5p' "$0"; exit 2 ;;
  esac
done

alerts=0
ts() { date '+%Y-%m-%d %H:%M:%S'; }
alert() { echo "$(ts) [ALERT] $*" | tee -a "$LOG"; alerts=$((alerts+1)); }
info()  { echo "$(ts) [OK]    $*" | tee -a "$LOG"; }

# CPU: sample /proc/stat twice, 1 second apart
read -r _ u1 n1 s1 i1 w1 q1 sq1 _ < /proc/stat
sleep 1
read -r _ u2 n2 s2 i2 w2 q2 sq2 _ < /proc/stat
idle=$(( (i2 + w2) - (i1 + w1) ))
total=$(( (u2+n2+s2+i2+w2+q2+sq2) - (u1+n1+s1+i1+w1+q1+sq1) ))
cpu=$(( total > 0 ? 100 * (total - idle) / total : 0 ))
(( cpu > CPU_T )) && alert "CPU usage ${cpu}% exceeds ${CPU_T}%" || info "CPU usage ${cpu}%"

# Memory: used = total - available
mem=$(awk '/MemTotal/{t=$2} /MemAvailable/{a=$2} END{printf "%d", (t-a)*100/t}' /proc/meminfo)
(( mem > MEM_T )) && alert "Memory usage ${mem}% exceeds ${MEM_T}%" || info "Memory usage ${mem}%"

# Disk: every real mounted filesystem
while read -r usage mount; do
  usage=${usage%\%}
  (( usage > DISK_T )) && alert "Disk ${mount} at ${usage}% exceeds ${DISK_T}%" || info "Disk ${mount} at ${usage}%"
done < <(df -P -x tmpfs -x devtmpfs -x overlay 2>/dev/null | awk 'NR>1{print $5, $6}')

# Processes
procs=$(ps -e --no-headers | wc -l)
(( procs > PROC_T )) && alert "Running processes ${procs} exceeds ${PROC_T}" || info "Running processes ${procs}"
echo "Top 3 CPU processes:" | tee -a "$LOG"
ps -eo pid,comm,%cpu --sort=-%cpu | sed -n '2,4p' | tee -a "$LOG"

(( alerts > 0 )) && { echo "$(ts) Summary: ${alerts} alert(s)" | tee -a "$LOG"; exit 1; }
echo "$(ts) Summary: system healthy" | tee -a "$LOG"
