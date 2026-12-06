# Comparing eBPF Runtime Security and AppArmor in Containers

This repository contains the configuration, workload, benchmark scripts, and recorded results for a small experimental comparison of **Tetragon**, **Tracee**, and **AppArmor** in a Docker-based Linux environment.

The experiments focus on two classes of operations:

- process execution;
- file access (read and write).

Tetragon is evaluated as synchronous enforcement through BPF-LSM hooks. AppArmor is evaluated as conventional LSM-based enforcement. Tracee is evaluated as an asynchronous runtime observability tool: in the configuration used here it records events but does not block the operations.

> **Scope and safety:** These policies and the AppArmor profile are laboratory examples, not production security policies. The Tetragon policies match absolute paths and are not restricted to a particular container identity. Run this project only in an isolated test VM.

## Repository layout

```text
.
├── configs/
│   ├── apparmor/          # AppArmor profile used in the experiment
│   ├── tetragon/          # BPF-LSM tracing policies
│   └── tracee/            # Tracee container-enrichment configuration
├── scripts/
│   ├── benchmarks/        # Python benchmark and runner
│   ├── cleanup/           # Remove containers and Tetragon policies
│   ├── monitoring/        # Docker and process resource monitors
│   ├── security-tests/    # Functional allow/deny/observe tests
│   └── setup/             # Build image, start container, load tools/configs
├── workload/
│   ├── bin/               # Authorized and unauthorized scripts
│   ├── public/            # Public test file
│   └── secure/            # Protected test file
├── results/
│   ├── apparmor/
│   ├── baseline/
│   ├── tetragon/
│   └── tracee/
├── Dockerfile
└── README.md
```

## Experimental environment

The recorded experiments used the following environment:

| Component | Version / configuration |
|---|---|
| Host | Windows 11; Lenovo Yoga Slim 7; Intel Core Ultra 7 155H; 32 GB RAM |
| Hypervisor | VMware |
| VM | 4 vCPUs, 6 GB RAM, 100 GB virtual disk |
| Guest OS | Ubuntu Server 26.04.1 LTS |
| Linux kernel | 7.0.0-38-generic |
| Docker Engine | 29.8.2 |
| Tetragon | 1.7.1 |
| Tracee | 0.24.1 (`aquasec/tracee:0.24.1`) |
| AppArmor | 5.0.2 |

The kernel must expose BTF and have BPF-LSM enabled. Verify before running the experiments:

```bash
ls /sys/kernel/btf/vmlinux
grep -o '\bbpf\b' /sys/kernel/security/lsm
```

The second command should show `bpf`. Tetragon must also report that its LSM probe is available:

```bash
sudo tetra status
sudo tetra probe
```

The commands below use the **rootful Docker daemon** at `/var/run/docker.sock`, matching the experiment setup. If your Docker installation uses a different socket, adapt the commands and scripts accordingly.

## 1. Build the workload image

From the repository root:

```bash
./scripts/setup/build-image.sh
```

The Dockerfile builds one reproducible image (`zerotrust-lab:latest`) containing Python 3 and the workload. The container runs as the non-root user `lab` (UID 1001). The public and protected files have ordinary Unix permissions that allow the test user to access them; the security mechanisms under test are responsible for the intended denials.

For each scenario, create a fresh workload container:

```bash
./scripts/setup/run-container.sh baseline
```

Supported modes are `baseline`, `tetragon`, `tracee`, and `apparmor`. The first three explicitly use `apparmor=unconfined`; the AppArmor mode uses the custom `zerotrust-lab` profile. This makes the intended AppArmor condition explicit for the comparison.

## 2. Functional security tests

The test script checks authorized process execution, unauthorized process execution, public/protected file reads, and public/protected file writes.

For an enforcement scenario (Tetragon or AppArmor):

```bash
./scripts/security-tests/test-security.sh enforce
```

For Tracee, the expected behavior is observation rather than blocking:

```bash
./scripts/security-tests/test-security.sh observe
```

In `observe` mode the operations should complete. Confirm that the corresponding events are present in Tracee's output, for example:

```bash
sudo docker -H unix:///var/run/docker.sock logs --since 5m tracee
```

The baseline should also allow all six operations. The functional checks validate the expected behavior; they do not measure detection latency.

## 3. Tetragon enforcement

Ensure Tracee is stopped and no other Tetragon policy from a previous run remains active. Start a fresh workload container:

```bash
./scripts/setup/run-container.sh tetragon
```

Load both policies in enforcement mode:

```bash
./scripts/setup/enable-tetragon-policies.sh
```

The policies use:

- `bprm_check_security` to deny execution of `/opt/lab/bin/forbidden.sh`;
- `file_permission` to deny read (`MAY_READ`, value `4`) and write (`MAY_WRITE`, value `2`) access under `/opt/lab/secure/`.

The policies use the `Override` action with `argError: -1` to return an access error. Run the functional tests with `enforce` mode.

After the experiment, remove the policies:

```bash
./scripts/cleanup/disable-tetragon-policies.sh
```

**Important:** these policies match absolute paths and are not container-scoped. Their use should therefore be limited to the isolated test VM.

## 4. Tracee observability

Make sure Tetragon policies are removed and the workload container is running in `tracee` mode:

```bash
./scripts/setup/run-container.sh tracee
./scripts/setup/start-tracee.sh
```

Tracee is configured to enrich Docker container information and to observe:

- `sched_process_exec`;
- `security_file_open`;
- `vfs_read`;
- `vfs_write`.

The container is started with host PID and cgroup namespaces and the privileges/mounts required by the tested Tracee setup. Docker log rotation is limited to 10 MB per file and three files. Run the functional tests in `observe` mode and inspect the Tracee output:

```bash
sudo docker -H unix:///var/run/docker.sock logs tracee
```

Stop Tracee after completing this scenario:

```bash
sudo docker -H unix:///var/run/docker.sock stop tracee
```

Tracee is used here for event detection and observability; this experiment does not configure a blocking response.

## 5. AppArmor enforcement

Ensure Tracee is stopped and Tetragon policies are removed. Load the profile and start the workload container with it:

```bash
./scripts/setup/load-apparmor-profile.sh
./scripts/setup/run-container.sh apparmor
```

Verify that the profile is applied:

```bash
sudo docker -H unix:///var/run/docker.sock exec zerotrust-container \
  cat /proc/self/attr/current
```

The output should identify `zerotrust-lab (enforce)`. Run:

```bash
./scripts/security-tests/test-security.sh enforce
```

The profile allows the public workload area and explicitly denies access to the protected area and execution of the unauthorized script. The profile is the experimental policy supplied with this project; do not treat its broad laboratory rules as a hardened general-purpose profile.

## 6. Performance benchmark

The benchmark executes three operations:

1. process execution (`allowed.sh`);
2. reading `/opt/lab/public/data.txt`;
3. writing a small payload to a temporary file in `/opt/lab/public/`.

For each operation it performs 20 warm-up operations followed by 5 repetitions of 200 measured iterations. It records mean latency, p50, p95, p99, and throughput. Timing uses Python's `time.perf_counter_ns()`.

Run one benchmark for the current scenario (the container must be named `zerotrust-container`):

```bash
./scripts/benchmarks/run-benchmark.sh baseline
```

Replace `baseline` with `tetragon`, `tracee`, or `apparmor` for the other scenarios. The script writes the CSV inside the container's public directory and copies it into the corresponding `results/<scenario>/` directory on the host.

### Resource monitoring

In a separate terminal, monitor the workload container during repeated benchmark runs:

```bash
./scripts/monitoring/monitor-docker-stats.sh \
  results/tetragon/tetragon-container-resources.csv zerotrust-container
```

For Tracee, include both containers:

```bash
./scripts/monitoring/monitor-docker-stats.sh \
  results/tracee/tracee-container-resources.csv zerotrust-container tracee
```

Stop the monitor with `Ctrl+C`. To obtain enough active samples, run the benchmark repeatedly in another terminal, for example:

```bash
for i in {1..10}; do
  ./scripts/benchmarks/run-benchmark.sh tetragon
 done
```

For Tetragon process-level CPU/RSS monitoring, identify its PID and run:

```bash
pgrep -af tetragon
./scripts/monitoring/monitor-process.sh <TETRAGON_PID> \
  results/tetragon/tetragon-process-resources.csv
```

`docker stats` reports container resource usage; it does not include the full kernel-side cost of BPF-LSM or AppArmor. The Tetragon process monitor reports only that process's CPU and RSS, not all kernel memory or CPU attributable to Tetragon.

## Recorded results

The `results/` directory contains the CSV files collected during the study. They are retained as recorded data; the benchmark script is provided to reproduce new measurements. Resource-monitor CSV files are sample streams, not synchronized per-operation measurements. The Tetragon process resource file contains CPU percentage and RSS in KiB.

The original Tracee event log was used during the experiment to confirm event detection but is not included: it is a large diagnostic log and is not required to rerun the experiment. New Tracee events can be inspected with `docker logs tracee`.

## Cleanup

```bash
./scripts/cleanup/cleanup.sh
```

This removes the workload and Tracee containers and attempts to delete the two Tetragon policies. The AppArmor profile remains loaded; unload it manually if appropriate for your host:

```bash
sudo apparmor_parser -R configs/apparmor/zerotrust-lab
```

## Reproducibility notes and limitations

- Use the same kernel, VM allocation, Docker version, workload image, and security configuration across scenarios when collecting a new comparison.
- The historical measurements were collected while the Docker images were being reconfigured between runs. The included Dockerfile now provides a single image with Python and the workload to make future runs more consistent; the committed CSVs remain the original recorded measurements and have not been regenerated from this Dockerfile.
- The Tracee configuration is observational. Do not compare it as if it were an enforcement policy.
- Tetragon's path-based policies are not container-scoped.
- Resource samples are taken at one-second intervals and may miss short-lived peaks. Container memory values are Docker's reported values; process RSS and container memory are different measurements.
- The experiment covers process execution and file read/write operations only. Network connections and TOCTOU attack scenarios were not tested.
- Results are specific to this workload and virtualized environment; they should not be generalized to all container workloads.

The committed resource CSVs were normalized only to remove terminal-control characters and add column headers; their recorded sample values were retained. No raw Tracee event dump is committed.
