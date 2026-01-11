# Laboratory Experiments

This directory contains controlled experiments designed to isolate and demonstrate specific diagnostic challenges in Kubernetes environments.

## Experimental Methodology

All labs follow a consistent protocol:

### Environment Design
- Small-scale clusters (3-10 nodes)
- Standard Kubernetes distributions (kind, k3s)
- Common observability stack (Prometheus, Grafana)
- Default configuration unless otherwise specified

### Failure Injection
- Deliberate, reproducible failure scenarios
- Controlled timing and progression
- Instrumented at multiple layers

### Data Collection
- Metrics (15-second intervals via Prometheus)
- Events (Kubernetes event stream)
- Logs (container stdout/stderr, kubelet, system)
- Traces (when applicable)

### Investigation Delay
- Realistic human response time (60-120 seconds)
- Simulates alert propagation + context switching
- Critical for demonstrating signal decay

### Analysis Framework
- What signals were available?
- What signals were missing?
- What manual correlation was required?
- What diagnostic primitives would help?

## Active Labs

### Lab 01: Memory Pressure & Temporal Fragmentation
**Status**: In progress  
**Hypothesis**: Kubernetes diagnostic signals degrade over time due to event rotation, log truncation, and metric resets  
**[View Lab →](lab-01-memory-pressure/)**

## Planned Labs

### Lab 02: CNI Latency & Correlation Fragmentation
**Hypothesis**: Network failure symptoms scatter across observability systems with no automated correlation

### Lab 03: CPU Throttling & Spec/State Disconnect  
**Hypothesis**: Container metrics show throttling while pod specs obscure the mis-configuration that caused it

### Lab 04: DNS Degradation
**Hypothesis**: DNS failures leave minimal diagnostic trace despite severe user impact

### Lab 05: API Server Pressure
**Hypothesis**: Control plane slowdowns manifest as application-layer symptoms with no clear causal link

## Reproducibility

Each lab includes:
- Complete setup scripts
- Detailed methodology documentation  
- Raw result data (when practical)
- Analysis and interpretation

To reproduce:
1. Navigate to lab directory
2. Follow README setup instructions
3. Execute experiment scripts
4. Compare your results with documented findings

## Related Work

This research complements practical tooling for Kubernetes operations:

- **[kubectl-health-snapshot](https://github.com/opscart/kubectl-health-snapshot)**: Production-ready cluster health diagnostics
- **[kosva](https://github.com/opscart/kosva)**: Kubernetes Optimization Security Validator
- **[k8s-cost-optimizer](https://github.com/opscart/k8s-cost-optimizer)**: Cost optimization recommendations

While those tools address operational challenges, this repository explores fundamental diagnostic primitives and information loss patterns in Kubernetes troubleshooting.

## Contributing Results

If you reproduce these experiments:
1. Create a new `results/run-NNN` directory
2. Document your environment (cluster version, node specs, etc.)
3. Include your data collection
4. Submit a PR with your findings

Variations in timing or exact metrics are expected. We're looking for **consistent patterns**, not identical numbers.
