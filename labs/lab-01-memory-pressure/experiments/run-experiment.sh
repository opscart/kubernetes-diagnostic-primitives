#!/bin/bash

set -e

NAMESPACE="lab01-test"
POD_NAME="memory-leak-test"
RESULTS_DIR="../results/run-$(date +%Y%m%d-%H%M%S)"

echo "========================================="
echo "Lab 01: Memory Pressure Experiment"
echo "========================================="
echo ""
echo "Results will be saved to: $RESULTS_DIR"
echo ""

# Create results directory structure
mkdir -p "$RESULTS_DIR"/{00-baseline,01-during-failure,02-post-restart,03-investigation-t90s}

# Verify pod is ready
echo "[+] Verifying test pod is ready..."
kubectl wait --for=condition=Ready pod/$POD_NAME -n $NAMESPACE --timeout=60s

# Get initial state
INITIAL_RESTARTS=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath='{.status.containerStatuses[0].restartCount}')
MEMORY_LIMIT=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath='{.spec.containers[0].resources.limits.memory}')

echo "    Pod: $POD_NAME"
echo "    Memory limit: $MEMORY_LIMIT"
echo "    Initial restart count: $INITIAL_RESTARTS"
echo ""

# ============================================
# PHASE 0: CAPTURE BASELINE (T+0s)
# ============================================
echo "[PHASE 0] Capturing baseline state (T+0s)..."

kubectl describe pod $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/00-baseline/pod-describe.txt"
kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' > "$RESULTS_DIR/00-baseline/events.txt"
kubectl logs $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/00-baseline/logs.txt" 2>&1 || echo "No logs yet"
kubectl top pod $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/00-baseline/metrics.txt" 2>&1 || echo "Metrics not available"
kubectl get pod $POD_NAME -n $NAMESPACE -o yaml > "$RESULTS_DIR/00-baseline/pod-full.yaml"

echo "    ✓ Baseline captured"
echo ""
echo "[!] Starting experiment in 5 seconds..."
sleep 5

# ============================================
# PHASE 1: TRIGGER OOMKILL
# ============================================
START_TIME=$(date +%s)
echo "[PHASE 1] Triggering OOMKill at T+0s..."
echo "    Allocating 200MB (exceeds $MEMORY_LIMIT limit)..."

# Trigger the OOMKill
kubectl exec $POD_NAME -n $NAMESPACE -- touch /tmp/trigger-oom 2>&1 || echo "Trigger sent"

# Monitor for restart
echo "[+] Monitoring for OOMKill (watching restart count)..."
OOMKILL_TIME=0

for i in {1..120}; do
    CURRENT_RESTARTS=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath='{.status.containerStatuses[0].restartCount}' 2>/dev/null || echo "0")
    CURRENT_STATUS=$(kubectl get pod $POD_NAME -n $NAMESPACE -o jsonpath='{.status.phase}' 2>/dev/null || echo "Unknown")
    
    if [ "$CURRENT_RESTARTS" -gt "$INITIAL_RESTARTS" ]; then
        OOMKILL_TIME=$(date +%s)
        ELAPSED=$((OOMKILL_TIME - START_TIME))
        echo ""
        echo "[!] OOMKill detected at T+${ELAPSED}s"
        echo "    Restart count: $INITIAL_RESTARTS → $CURRENT_RESTARTS"
        
        # Capture state immediately after OOMKill
        sleep 2
        kubectl describe pod $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/01-during-failure/pod-describe.txt" 2>&1 || true
        kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' > "$RESULTS_DIR/01-during-failure/events.txt" 2>&1 || true
        kubectl get pod $POD_NAME -n $NAMESPACE -o yaml > "$RESULTS_DIR/01-during-failure/pod-full.yaml" 2>&1 || true
        
        echo "    ✓ During-failure state captured"
        break
    fi
    
    # Progress indicator
    if [ $((i % 10)) -eq 0 ]; then
        echo "    T+${i}s: Status=$CURRENT_STATUS, Restarts=$CURRENT_RESTARTS"
    fi
    
    sleep 1
done

if [ $OOMKILL_TIME -eq 0 ]; then
    echo ""
    echo "[ERROR] OOMKill not detected within 120 seconds"
    echo "Current pod status:"
    kubectl describe pod $POD_NAME -n $NAMESPACE | tail -40
    exit 1
fi

# ============================================
# PHASE 2: CAPTURE POST-RESTART STATE
# ============================================
echo ""
echo "[PHASE 2] Waiting for pod to restart and become ready..."
kubectl wait --for=condition=Ready pod/$POD_NAME -n $NAMESPACE --timeout=60s

RESTART_TIME=$(date +%s)
RESTART_ELAPSED=$((RESTART_TIME - START_TIME))
echo "    ✓ Pod ready again at T+${RESTART_ELAPSED}s"

echo "[+] Capturing post-restart state..."
kubectl describe pod $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/02-post-restart/pod-describe.txt"
kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' > "$RESULTS_DIR/02-post-restart/events.txt"
kubectl logs $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/02-post-restart/current-logs.txt" 2>&1 || echo "No current logs"
kubectl logs $POD_NAME -n $NAMESPACE --previous > "$RESULTS_DIR/02-post-restart/previous-logs.txt" 2>&1 || echo "Previous logs not available"
kubectl top pod $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/02-post-restart/metrics.txt" 2>&1 || echo "Metrics not available"

echo "    ✓ Post-restart state captured"

# ============================================
# PHASE 3: SIMULATE INVESTIGATION DELAY
# ============================================
CURRENT_TIME=$(date +%s)
ELAPSED_TOTAL=$((CURRENT_TIME - START_TIME))
WAIT_TIME=$((90 - ELAPSED_TOTAL))

if [ $WAIT_TIME -gt 0 ]; then
    echo ""
    echo "[PHASE 3] Simulating realistic investigation delay..."
    echo "    Waiting ${WAIT_TIME}s to reach T+90s (alert propagation + engineer response)"
    sleep $WAIT_TIME
fi

# ============================================
# PHASE 4: INVESTIGATION AT T+90s
# ============================================
INVESTIGATION_TIME=$(date +%s)
INVESTIGATION_ELAPSED=$((INVESTIGATION_TIME - START_TIME))

echo ""
echo "[PHASE 4] Investigation phase (T+${INVESTIGATION_ELAPSED}s)..."
echo "    This simulates an engineer arriving ~90s after the initial failure"

kubectl describe pod $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/03-investigation-t90s/pod-describe.txt"
kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' > "$RESULTS_DIR/03-investigation-t90s/events.txt"
kubectl top pod $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/03-investigation-t90s/current-metrics.txt" 2>&1 || echo "Metrics not available"
kubectl logs $POD_NAME -n $NAMESPACE > "$RESULTS_DIR/03-investigation-t90s/current-logs.txt" 2>&1 || echo "No logs"

# Count OOM-related events still visible
OOM_EVENTS_COUNT=$(kubectl get events -n $NAMESPACE 2>/dev/null | grep -i "oom\|killed" | wc -l | tr -d ' ')
TOTAL_EVENTS=$(kubectl get events -n $NAMESPACE 2>/dev/null | wc -l | tr -d ' ')

# Check if previous logs are available
if [ -s "$RESULTS_DIR/02-post-restart/previous-logs.txt" ]; then
    PREV_LOGS_STATUS="AVAILABLE"
else
    PREV_LOGS_STATUS="NOT AVAILABLE"
fi

echo "    ✓ Investigation state captured"

# ============================================
# PHASE 5: GENERATE ANALYSIS
# ============================================
echo ""
echo "[PHASE 5] Generating analysis..."

cat > "$RESULTS_DIR/EXPERIMENT_SUMMARY.md" << EOF
# Lab 01: Memory Pressure & Temporal Fragmentation

## Experiment Metadata

**Date:** $(date '+%Y-%m-%d %H:%M:%S %Z')
**Pod:** $POD_NAME
**Namespace:** $NAMESPACE
**Memory Limit:** $MEMORY_LIMIT
**Trigger:** Manual (touch /tmp/trigger-oom)

## Timeline

| Event | Time | Elapsed |
|-------|------|---------|
| Experiment started | $(date -r $START_TIME '+%Y-%m-%d %H:%M:%S') | T+0s |
| OOMKill detected | $(date -r $OOMKILL_TIME '+%Y-%m-%d %H:%M:%S') | T+$((OOMKILL_TIME - START_TIME))s |
| Pod restarted | $(date -r $RESTART_TIME '+%Y-%m-%d %H:%M:%S') | T+$((RESTART_TIME - START_TIME))s |
| Investigation began | $(date -r $INVESTIGATION_TIME '+%Y-%m-%d %H:%M:%S') | T+$((INVESTIGATION_TIME - START_TIME))s |

## What Happened

1. Pod started with $MEMORY_LIMIT memory limit
2. Trigger file created to simulate memory leak
3. Container allocated 200MB (exceeds limit)
4. Kernel OOMKilled container at T+$((OOMKILL_TIME - START_TIME))s
5. Kubernetes restarted container automatically
6. Investigation simulated at T+90s (realistic human response time)

## Diagnostic Signals at Investigation Time (T+90s)

### ✅ Signals Available

- **Current pod status:** Running, healthy
- **Restart count:** $INITIAL_RESTARTS → $CURRENT_RESTARTS (visible in pod status)
- **Current memory usage:** See current-metrics.txt
- **Current container logs:** Available (but only from NEW container)
- **Total events in namespace:** $TOTAL_EVENTS events visible
- **OOM-related events still visible:** $OOM_EVENTS_COUNT

### ❌ Signals Missing or Degraded

- **Previous container logs:** $PREV_LOGS_STATUS
- **Memory growth pattern before OOM:** Not in kubectl output (requires Prometheus query)
- **Exact timestamp of OOM:** May only be visible in events (if not rotated)
- **Root cause trigger:** No trace of what caused memory spike
- **Pre-failure ConfigMap/Secret state:** Not queryable via kubectl
- **Node resource state at failure time:** Historical data requires Prometheus
- **What else was running on node:** No time-based correlation available

## The Diagnostic Gap

### What the Engineer Sees

\`\`\`bash
$ kubectl get pod $POD_NAME -n $NAMESPACE
NAME               READY   STATUS    RESTARTS      AGE
$POD_NAME          1/1     Running   $CURRENT_RESTARTS (Xs ago)   XXs

$ kubectl describe pod $POD_NAME -n $NAMESPACE
# Shows: Current healthy state, restart count visible
# Missing: WHY it restarted, WHEN exactly, WHAT triggered it

$ kubectl logs $POD_NAME -n $NAMESPACE
# Shows: Logs from CURRENT container only
# Missing: Logs from terminated container (may be unavailable)
\`\`\`

### Questions the Engineer Cannot Answer with kubectl Alone

1. ❓ **What was the memory usage 30 seconds before OOMKill?**
   - Answer requires: Prometheus query (not in kubectl)
   
2. ❓ **What triggered the memory spike?**
   - Answer requires: Context that's been lost
   
3. ❓ **Has this happened before?**
   - Answer requires: Historical pattern analysis (not available)
   
4. ❓ **What was the ConfigMap content when the pod started?**
   - Answer requires: State snapshot (Kubernetes doesn't preserve this)
   
5. ❓ **What else was happening on the node at failure time?**
   - Answer requires: Time-bounded correlation (not available via kubectl)

## Key Finding

> **The failure lasted ~$((OOMKILL_TIME - START_TIME)) seconds.**
> **Kubernetes resolved it in ~$((RESTART_TIME - OOMKILL_TIME)) seconds.**
> **But diagnostic evidence was already decaying by T+90s.**

An engineer arriving 90 seconds after the problem would need to:
- Query Prometheus manually for historical memory data
- Hope OOM events haven't rotated out
- Try to access previous container logs (may fail)
- Manually correlate timestamps across multiple systems
- Infer root cause with incomplete information

## Missing Diagnostic Primitives

This experiment demonstrates the need for:

1. **State Snapshots**
   \`\`\`bash
   # Hypothetical command
   kubectl describe pod $POD_NAME --at-time="$(date -r $OOMKILL_TIME '+%Y-%m-%dT%H:%M:%S')"
   \`\`\`

2. **Time-Bounded Correlation**
   \`\`\`bash
   # Hypothetical command
   kubectl correlate --time-range="$((OOMKILL_TIME - 60))s to $((OOMKILL_TIME + 60))s" \\
     --events --metrics --logs
   \`\`\`

3. **Intent vs Outcome Tracking**
   \`\`\`bash
   # Hypothetical command
   kubectl explain failure $POD_NAME --restart=1
   # Would show: Why Kubernetes made this decision, what it tried, what succeeded/failed
   \`\`\`

## How to Query Missing Data

### Prometheus Historical Memory Data

\`\`\`bash
kubectl port-forward -n monitoring svc/prometheus-kube-prometheus-prometheus 9090:9090
# Visit: http://localhost:9090
# Query: container_memory_working_set_bytes{pod="$POD_NAME",namespace="$NAMESPACE"}
# Time range: $((OOMKILL_TIME - 60)) to $OOMKILL_TIME
\`\`\`

### Check Event Retention

\`\`\`bash
kubectl get events -n $NAMESPACE --sort-by='.lastTimestamp' | grep -i oom
\`\`\`

### Try Previous Logs

\`\`\`bash
kubectl logs $POD_NAME -n $NAMESPACE --previous
# Status: $PREV_LOGS_STATUS
\`\`\`

## Files Generated

\`\`\`
$RESULTS_DIR/
├── 00-baseline/           # State before failure (T+0s)
│   ├── pod-describe.txt
│   ├── events.txt
│   ├── logs.txt
│   └── metrics.txt
├── 01-during-failure/     # Immediately after OOMKill (T+$((OOMKILL_TIME - START_TIME))s)
│   ├── pod-describe.txt
│   ├── events.txt
│   └── pod-full.yaml
├── 02-post-restart/       # After pod restarted (T+$((RESTART_TIME - START_TIME))s)
│   ├── pod-describe.txt
│   ├── events.txt
│   ├── current-logs.txt
│   ├── previous-logs.txt
│   └── metrics.txt
└── 03-investigation-t90s/ # What's visible at T+90s
    ├── pod-describe.txt
    ├── events.txt
    ├── current-metrics.txt
    └── current-logs.txt
\`\`\`

## Conclusion

This experiment demonstrates **temporal fragmentation** in Kubernetes diagnostics:
- Performance history is preserved (Prometheus metrics)
- Failure history is ephemeral (events rotate, logs lost, state not queryable)
- Engineers must manually assemble evidence from multiple systems
- Critical diagnostic context disappears within minutes

**Next Steps:**
1. Query Prometheus for historical data
2. Document which events are still visible
3. Compare available vs missing signals
4. Write up findings in analysis.md
EOF

echo "    ✓ Analysis generated"

# ============================================
# FINAL SUMMARY
# ============================================
echo ""
echo "========================================="
echo "EXPERIMENT COMPLETE"
echo "========================================="
echo ""
cat "$RESULTS_DIR/EXPERIMENT_SUMMARY.md"
echo ""
echo "========================================="
echo "Full results saved to:"
echo "$RESULTS_DIR"
echo "========================================="
echo ""
echo "Next steps:"
echo "1. Review EXPERIMENT_SUMMARY.md"
echo "2. Query Prometheus for historical memory data"
echo "3. Document findings in ../results/analysis.md"
echo "4. Use this data for your article"
echo ""
