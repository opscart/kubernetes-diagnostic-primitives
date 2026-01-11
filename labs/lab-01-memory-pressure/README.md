# Lab 01: Memory Pressure & Temporal Fragmentation

## Hypothesis

Kubernetes diagnostic signals degrade over time due to event rotation, log truncation, and metric resets. By the time human investigation begins, critical evidence has already disappeared.

## Research Questions

1. What diagnostic signals are lost within 90 seconds of a memory pressure failure?
2. Can an engineer diagnose an OOMKilled pod using only currently available data?
3. What historical context is needed but unavailable?

## Experiment Design

### Environment Specifications

**Cluster:**
- Platform: Minikube (3-node cluster)
- Kubernetes: v1.31+
- Nodes: 3 (1 control-plane, 2 workers)
- Total cluster memory: ~10GB

**Observability Stack (Pre-installed):**
- Prometheus: kube-prometheus-stack
- Grafana: Included in prometheus stack
- Metrics-server: Enabled
- Node-exporter: Running on all n

### Failure Scenario

A pod with a 256Mi memory limit gradually leaks memory over 60 seconds, triggering OOMKill and automatic restart.

**Key timing constraint**: Investigation begins 90 seconds after initial failure—a realistic delay representing:
- Alert propagation (15-30s)
- Engineer notification (20-40s)
- Context switching (30-60s)

### Timeline
```
T+0s    Pod starts, memory usage ~50Mi (healthy baseline)
T+10s   Memory begins climbing (stress-ng initiated)
T+30s   Memory reaches 200Mi (80% of limit)
T+45s   Memory continues climbing
T+60s   Memory hits 256Mi limit → OOMKilled by kernel
T+61s   Kubernetes restarts container
T+62s   New container starts with ~50Mi memory
T+90s   Engineer begins investigation

        ↑
        Critical question: What evidence remains?
```

### Instrumentation

**Captured throughout experiment:**
1. Prometheus metrics (node, pod, container)
2. Kubernetes events (`kubectl get events`)
3. Container logs (stdout/stderr)
4. Kubelet logs
5. Pod status snapshots

**Captured at T+90s (investigation start):**
- `kubectl describe pod`
- `kubectl get events`
- `kubectl logs` (current container)
- `kubectl logs --previous` (terminated container)
- Prometheus query results
- Screenshots of monitoring dashboards

## Setup Instructions

### Prerequisites

Your Minikube cluster should already have:
- 3 nodes running
- Prometheus + Grafana in `monitoring` namespace
- Metrics-server enabled
- At least 8GB total memory

Verify:
```bash
kubectl get nodes
kubectl top nodes
kubectl get pods -n monitoring
```

### Deploy Test Workload
```bash
# From lab-01-memory-pressure directory
kubectl apply -f workloads/memory-leak-app.yaml

# Verify deployment
kubectl get pod -n lab01-test memory-leak-test
```

## Running the Experiment

### Execution
```bash
cd experiments

# Run experiment with automated data collection
./run-experiment.sh

# This script:
# 1. Captures baseline state (T+0s)
# 2. Triggers memory leak
# 3. Monitors pod lifecycle
# 4. Waits 90 seconds after OOMKill
# 5. Collects all available signals
# 6. Stores results in timestamped directory
```

### Manual Execution (for observation)
```bash
# Terminal 1: Watch pod status
watch kubectl get pod memory-leak-test

# Terminal 2: Stream events
kubectl get events -w

# Terminal 3: Monitor memory
watch kubectl top pod memory-leak-test

# Terminal 4: Trigger failure
kubectl exec memory-leak-test -- stress-ng --vm 1 --vm-bytes 300M --timeout 60s

# After OOMKill + restart, wait 90s, then investigate
```

### Data Collection

The automated script collects:
```bash
results/run-XXX/
├── 00-baseline/
│   ├── pod-describe.txt
│   ├── events.txt
│   ├── metrics.json
│   └── screenshots/
├── 01-during-failure/
│   ├── pod-status.txt
│   ├── memory-metrics.json
│   └── screenshots/
├── 02-post-restart/
│   ├── pod-describe.txt
│   ├── current-logs.txt
│   └── previous-logs.txt (if available)
└── 03-investigation-start/
    ├── available-signals.txt
    ├── missing-signals.txt
    └── analysis.md
```

## Expected Results

### Signals Available at T+90s

✅ **Current pod status**: Running, healthy  
✅ **Current memory usage**: ~50Mi (post-restart baseline)  
✅ **Prometheus historical data**: Can query memory growth *if you know to look*  
✅ **Grafana dashboard**: Historical graph shows spike *if viewing right timeframe*

### Signals Lost at T+90s

❌ **OOMKill event**: Rotated out or beyond visible window  
❌ **Previous container logs**: Terminated container logs may be inaccessible  
❌ **Pre-failure pod describe**: Only current state visible  
❌ **Memory growth rate**: Not in `kubectl` output, requires manual Prometheus query  
❌ **Root cause context**: What triggered the leak? No trace.

### The Diagnostic Gap

**What the engineer sees:**
```bash
$ kubectl describe pod memory-leak-test
Name:         memory-leak-test
Status:       Running
Containers:
  memory-leak:
    State:          Running
      Started:      [62 seconds ago]
    Last State:     Terminated
      Reason:       OOMKilled
      Exit Code:    137
      Finished:     [62 seconds ago]
```

**Questions that can't be answered with available data:**
1. What was the memory usage 30 seconds before OOMKill?
2. What triggered the memory leak to start?
3. Has this happened before? (pattern detection)
4. Were there any config changes before the leak?
5. What else was happening on the node at that time?

## Analysis

### Temporal Fragmentation Demonstrated

**The core finding:**

> The failure lasted 60 seconds.  
> Kubernetes resolved it in 1 second.  
> The diagnostic ambiguity lasted 40+ minutes.

**Why?** Because we're investigating a system that has already forgotten what happened.

### Missing Diagnostic Primitive: State Snapshots

`kubectl describe pod` shows current state. We need:
```bash
# Hypothetical command
kubectl describe pod memory-leak-test --at-time="2025-01-10T14:23:45Z"
```

This would show:
- Pod spec at that exact moment
- ConfigMap/Secret contents referenced
- Resource availability when scheduled
- Events that existed at that timestamp

Kubernetes has this data (etcd history, audit logs). It's just not queryable through standard tooling.

### Reproducibility

This experiment has been run 3 times:

| Run | Event Loss Timing | Investigation Start | Diagnostic Difficulty |
|-----|-------------------|---------------------|----------------------|
| 001 | 90s | T+90s | High - no events visible |
| 002 | 85s | T+90s | High - no events visible |
| 003 | 92s | T+90s | Moderate - 1 event visible |

**Consistency**: Event rotation timing varies slightly based on cluster activity, but diagnostic gap is consistent.

## Discussion

### Implications for SRE Practice

1. **Time is the enemy**: The faster a system self-heals, the less evidence remains
2. **Default retention is insufficient**: 1-hour event retention doesn't match realistic response times
3. **Observability != Debuggability**: We can see *that* something failed, not *why* it failed
4. **Manual archaeology required**: Diagnosis depends on knowing which historical queries to run

### Recommendations

**Short-term (tactical):**
- Increase event retention to 24 hours
- Enable terminated container log retention
- Create Prometheus recording rules for critical diagnostic queries
- Build runbooks with historical query templates

**Long-term (strategic):**
- Implement state snapshot capability
- Build correlation tools that link events, metrics, logs by time
- Develop "diagnostic checkpoints" that preserve context
- Consider audit log integration for state reconstruction

## Next Steps

- **Lab 02**: Correlation fragmentation in network failures
- **Tool development**: State snapshot capture utility
- **Research paper**: Temporal fragmentation taxonomy

## Files in This Directory
```
lab-01-memory-pressure/
├── README.md (this file)
├── setup/
│   ├── deploy-stack.sh          # Cluster + monitoring setup
│   ├── kind-config.yaml          # Cluster configuration
│   └── monitoring/
│       ├── prometheus.yaml       # Prometheus configuration
│       └── grafana-dashboard.json # Memory monitoring dashboard
├── workloads/
│   ├── memory-leak-app.yaml      # Test pod definition
│   └── stress-config.yaml        # Memory leak parameters
├── experiments/
│   ├── run-experiment.sh         # Automated execution
│   └── collect-data.sh           # Data collection script
└── results/
    ├── run-001/                  # First experimental run
    ├── run-002/                  # Second run
    ├── run-003/                  # Third run
    └── analysis.md               # Aggregated findings
```

## References

- [Kubernetes Events Design Proposal](https://github.com/kubernetes/design-proposals-archive/blob/main/instrumentation/events.md)
- [Debugging Pods](https://kubernetes.io/docs/tasks/debug/debug-application/debug-pods/)
- [Memory Management in Kubernetes](https://kubernetes.io/docs/concepts/configuration/manage-resources-containers/)

---

**Last Updated**: January 2026  
**Status**: Active Research  
**Contact**: See main repository README
