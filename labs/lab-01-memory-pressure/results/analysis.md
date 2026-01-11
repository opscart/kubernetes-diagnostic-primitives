# Lab 01: Aggregated Analysis

## Summary of Findings

Across experimental runs, we consistently observe **temporal fragmentation** in Kubernetes diagnostic signals.

## Run 20260110-231951 - Key Findings

### Timeline
- OOMKill occurred at T+3s
- Pod restarted at T+5s  
- Investigation at T+90s

### Critical Evidence Loss

**OOM Events:**
- At T+3s: Event exists in Kubernetes event stream
- At T+90s: Event has rotated out (0 OOM events visible)
- **Evidence decay time: < 90 seconds**

This demonstrates that default Kubernetes event retention (1 hour OR 1000 events, whichever comes first) is insufficient for realistic incident response times.

### What Was Available at Investigation Time

✅ Pod restart count (visible in status)  
✅ Last termination reason in pod.status (if not overwritten)  
✅ Previous container logs (in this case - varies by configuration)  
✅ Current healthy state  

### What Was Missing at Investigation Time

❌ OOM event (rotated out)  
❌ Memory growth pattern (requires Prometheus query)  
❌ Root cause trigger (no context preserved)  
❌ Pre-failure state snapshot  
❌ Time-correlated view of events/metrics/logs  

## Implications for SRE Practice

An engineer investigating this failure 90 seconds after it occurred would:

1. See a healthy pod with RESTARTS=1
2. Find no OOM events in the event stream  
3. Need to manually query Prometheus for memory history
4. Lack context about what triggered the spike
5. Be unable to determine if this is a pattern

**Diagnosis time: Estimated 30-45 minutes of manual investigation**

When it could be: <5 minutes with proper diagnostic primitives.

## Recommended Mitigations

### Short-term (Tactical)
- Increase event retention to 24 hours minimum
- Enable terminated container log retention
- Create Prometheus recording rules for common diagnostic queries
- Build runbooks with historical query templates

### Long-term (Strategic)  
- Implement state snapshot capability (`kubectl describe --at-time`)
- Build time-bounded correlation tools
- Preserve intent vs outcome decision trails
- Consider diagnostic checkpoints that outlive events

## Next Steps

- Lab 02: Correlation fragmentation in network failures
- Lab 03: Intent opacity in HPA scaling decisions  
- Tool development: State snapshot capture utility
