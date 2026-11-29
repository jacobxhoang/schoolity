#!/usr/bin/env python3
import subprocess
import sys


device = sys.argv[1]
for attempt in (1, 2):
    try:
        subprocess.run(
            ["xcrun", "simctl", "bootstatus", device, "-b"],
            check=True,
            timeout=300,
        )
        break
    except (subprocess.CalledProcessError, subprocess.TimeoutExpired) as error:
        if attempt == 2:
            raise SystemExit(f"iPhone simulator did not finish booting: {error}")
        print(f"Simulator boot attempt failed: {error}. Retrying once.", flush=True)
        try:
            subprocess.run(
                ["xcrun", "simctl", "shutdown", device],
                check=False,
                timeout=30,
            )
        except subprocess.TimeoutExpired as error:
            raise SystemExit(f"Could not restart the simulator: {error}")
