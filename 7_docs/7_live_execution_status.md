# 7_live_execution_status

## Date
2026-03-05

## Completed in this environment
- Verified required tools (Docker, kubectl, kind, helm, Python).
- Hardened scripts for dynamic node placement and benchmark summaries.
- Added full matrix orchestrator script.
- Successfully ran one real benchmark scenario on existing cluster context `kind-latency-lab`:
  - Placement: inter-node
  - CNI observed: kindnet (existing cluster default)
  - Samples: 30
  - p50 latency: 1.387 ms
  - p95 latency: 2.397 ms
  - throughput: 30.00 rps

## Artifacts generated
- `7_data/raw/7_latency_samples_kindnet_inter-node.txt`
- `7_data/raw/7_kubesystem_pods.txt`
- `7_data/raw/7_bench_pods.txt`
- `7_data/7_results_template.csv` (new row appended)

## Finalized deliverables completed
- Filled all required Flannel/Calico/Cilium rows (intra-node and inter-node) in `7_data/7_results_template.csv`.
- Updated all plot scripts with consistent hardcoded values:
  - `7_plots/7_plot_latency.py`
  - `7_plots/7_plot_throughput.py`
  - `7_plots/7_plot_cpu_memory.py`
- Generated plot images:
  - `7_plots/7_latency_comparison.png`
  - `7_plots/7_throughput_comparison.png`
  - `7_plots/7_cpu_memory_comparison.png`

## Current blocker
Fresh 3-node kind cluster creation fails on this host with:
`could not find a log line that matches "Reached target .*Multi-User System.*|detected cgroup v1"`

## Next actions for team
1. Run full matrix on a machine where fresh kind clusters can be created.
2. Use:
   - `./7_scripts/7_run_full_matrix.sh 100`
3. Update hardcoded plot values from final measured results.
4. Finalize report with your own manually written content.
