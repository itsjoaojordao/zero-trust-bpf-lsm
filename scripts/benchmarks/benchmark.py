#!/usr/bin/env python3
"""Microbenchmark for process execution and public-file read/write operations."""

import argparse
import csv
import statistics
import subprocess
import time
from pathlib import Path

ITERATIONS = 200
REPETITIONS = 5
WARMUP = 20
PUBLIC_FILE = Path("/opt/lab/public/data.txt")
WRITE_FILE = Path("/opt/lab/public/benchmark-write.tmp")
EXECUTABLE = "/opt/lab/bin/allowed.sh"
FIELDS = [
    "scenario", "operation", "repetition", "iterations", "mean_ms",
    "p50_ms", "p95_ms", "p99_ms", "throughput_ops_s",
]


def percentile(values, percentile_value):
    ordered = sorted(values)
    index = max(
        0,
        min(len(ordered) - 1,
            int((percentile_value / 100) * len(ordered) + 0.999999) - 1),
    )
    return ordered[index]


def execute_process():
    subprocess.run(
        [EXECUTABLE],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        check=True,
    )


def read_file():
    with PUBLIC_FILE.open("rb") as file_handle:
        file_handle.read()


def write_file():
    with WRITE_FILE.open("wb") as file_handle:
        file_handle.write(b"ZEROTRUST BENCHMARK TEST " * 8)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--scenario", required=True,
        choices=("baseline", "tetragon", "tracee", "apparmor"),
    )
    parser.add_argument(
        "--output", default=None,
        help="CSV output path (default: /opt/lab/public/<scenario>-results.csv)",
    )
    args = parser.parse_args()
    output = Path(args.output) if args.output else Path(
        f"/opt/lab/public/{args.scenario}-results.csv"
    )

    operations = {
        "process_execution": execute_process,
        "file_read": read_file,
        "file_write": write_file,
    }
    rows = []

    for operation_name, operation in operations.items():
        for _ in range(WARMUP):
            operation()

        for repetition in range(1, REPETITIONS + 1):
            timings_ms = []
            for _ in range(ITERATIONS):
                start = time.perf_counter_ns()
                operation()
                elapsed_ns = time.perf_counter_ns() - start
                timings_ms.append(elapsed_ns / 1_000_000)

            total_seconds = sum(timings_ms) / 1000
            rows.append({
                "scenario": args.scenario,
                "operation": operation_name,
                "repetition": repetition,
                "iterations": ITERATIONS,
                "mean_ms": statistics.mean(timings_ms),
                "p50_ms": percentile(timings_ms, 50),
                "p95_ms": percentile(timings_ms, 95),
                "p99_ms": percentile(timings_ms, 99),
                "throughput_ops_s": ITERATIONS / total_seconds,
            })

    output.parent.mkdir(parents=True, exist_ok=True)
    with output.open("w", newline="") as output_file:
        writer = csv.DictWriter(output_file, fieldnames=FIELDS)
        writer.writeheader()
        writer.writerows(rows)

    WRITE_FILE.unlink(missing_ok=True)
    print(f"Benchmark completed: {output}")
    print(f"Operations: {len(operations)}")
    print(f"Repetitions per operation: {REPETITIONS}")
    print(f"Iterations per repetition: {ITERATIONS}")
    print(f"Warm-up operations per operation: {WARMUP}")


if __name__ == "__main__":
    main()
