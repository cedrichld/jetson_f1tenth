# Jetson F1Tenth backup

A minimal snapshot of what's needed to bring a new Jetson Orin Nano Super up to the same MPPI-running state.

## Contents

- **`jax_wheels/`** — three custom-built wheels for `jaxlib`, `jax_cuda12_plugin`, `jax_cuda12_pjrt` (sm_87, CUDA 12.6, cuDNN 9.3). Skips ~10 h of source build. See `mppi_ops_notes.md` for context on why a custom build is needed.
- **`bashrc`** — copy the F1Tenth-specific lines into the new Jetson's `~/.bashrc`.
- **`tmux.conf`** — drop in as `~/.tmux.conf` (uses helper scripts in `~/.local/bin/tmux-*` for status bar — those scripts are not in this backup; recreate them if you want the CPU/GPU/RAM in the bar).
- **`mppi_ops_notes.md`** — runbook for tmux, build, run, common gotchas.
- **`f1tenth_ws_src/`** — git submodules of the 5 workspace packages.

## Clone on a new machine

```bash
git clone --recurse-submodules https://github.com/cedrichld/jetson_f1tenth.git ~/jetson_backup
```

If you already cloned without `--recurse-submodules`:
```bash
git -C ~/jetson_backup submodule update --init --recursive
```

## Update submodules to latest

```bash
~/jetson_backup/update_submodules.sh
```

Pulls each submodule to the latest of its tracked branch (see `.gitmodules`). Then `git commit -am 'bump submodules' && git push` to record the new pins.

## Setting up a new Jetson (quick path)

1. JetPack 6.x flashed, CUDA 12.6, cuDNN 9.3 installed (standard JetPack).
2. ROS2 Humble installed.
3. Create venv and install JAX wheels:
   ```bash
   sudo apt install -y python3.10-venv
   python3 -m venv --system-site-packages ~/venvs/mppi
   source ~/venvs/mppi/bin/activate
   pip install --upgrade pip wheel setuptools numpy
   pip install ~/jetson_backup/jax_wheels/*.whl
   ```
4. Copy the F1Tenth lines from `bashrc` into `~/.bashrc`. Source it.
5. Symlink the workspace src into your ROS2 workspace:
   ```bash
   mkdir -p ~/f1tenth_ws/src
   ln -s ~/jetson_backup/f1tenth_ws_src/* ~/f1tenth_ws/src/
   ```
6. `roboracer && colcon build --symlink-install`.
7. `mppi_roboracer && ros2 launch mppi_bringup real.launch.py`.

For the JAX source-build details, the GitHub issue we followed is **jax-ml/jax#32166**.
