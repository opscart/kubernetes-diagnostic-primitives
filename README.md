# Kubernetes Diagnostic Primitives

Research repository exploring signal fragmentation, information loss, and missing diagnostic capabilities in Kubernetes troubleshooting.

## Overview

Modern Kubernetes observability provides extensive visibility into system behavior through metrics, logs, events, and traces. However, production incident response reveals systematic gaps: temporal signal decay, cross-system correlation failures, and opacity in decision reasoning.

This repository contains controlled laboratory experiments that isolate and demonstrate these diagnostic challenges independent of production scale.

## Research Questions

1. **Temporal Fragmentation**: How does Kubernetes lose diagnostic signals over time?
2. **Correlation Fragmentation**: Why do distributed symptoms fail to connect causally?
3. **Intent Opacity**: Where does Kubernetes hide its decision reasoning?

## Laboratory Experiments

### Active Research
- **[Lab 01: Memory Pressure & Temporal Fragmentation](labs/lab-01-memory-pressure/)** - How Kubernetes forgets failure evidence over time

### Planned Research
- **Lab 02: CNI Latency & Correlation Gaps** - When network symptoms scatter across observability systems
- **Lab 03: CPU Throttling & Spec/State Disconnect** - Where container metrics show suffering but pod specs hide the cause
- **Lab 04: DNS Degradation** - Service discovery failures that leave no trace
- **Lab 05: API Server Pressure** - When control plane slowdowns mask as application issues

## Methodology

All experiments follow a consistent protocol:

1. **Controlled environment**: 3-node Minikube cluster (Kubernetes v1.31+)
2. **Instrumented failures**: Deliberate, reproducible failure injection
3. **Multi-system capture**: Metrics (Prometheus), logs, events, traces
4. **Delayed investigation**: Realistic human response timing (60-120 seconds)
5. **Signal analysis**: Documentation of what's available vs what's needed

**No production data is used. All results are reproducible.**

## Quick Start
```bash
# Prerequisites: Minikube cluster with monitoring stack
# Verify your environment
kubectl get nodes  # Should show 3 nodes
kubectl top nodes  # Verify metrics-server
kubectl get pods -n monitoring  # Verify Prometheus/Grafana

# Navigate to specific lab
cd labs/lab-01-memory-pressure

# Follow lab-specific README for experiment execution
```

## Repository Structure
```
kubernetes-diagnostic-primitives/
├── papers/              # Published research papers
├── labs/                # Experimental environments
│   ├── lab-01-memory-pressure/
│   ├── lab-02-cni-latency/
│   └── ...
└── tools/               # Diagnostic utilities
    ├── snapshot-capture/
    └── signal-correlator/
```

## Environment Requirements

**Minimum:**
- Minikube (or any Kubernetes cluster) with 3 nodes
- Kubernetes v1.30+
- Metrics-server installed
- Prometheus + Grafana (or equivalent monitoring)
- 8GB+ total memory across cluster

**Lab 01 runs on a local Minikube cluster with existing monitoring stack.**

## Citation
```bibtex
@misc{k8s-diagnostic-primitives-2025,
  author = {Khan, Shamsher},
  title = {Kubernetes Diagnostic Primitives: Signal Fragmentation Research},
  year = {2025},
  publisher = {GitHub},
  url = {https://github.com/opscart/kubernetes-diagnostic-primitives}
}
```

## License

MIT License - See [LICENSE](LICENSE)

## Contact

**Shamsher Khan**
- GitHub: [@opscart](https://github.com/opscart)
- Website: [OpsCart](https://opscart.com)
- LinkedIn: [Shamsher Khan](https://linkedin.com/in/shamsher-khan)

---

**Status**: Active research - Lab 01 in progress (January 2026)