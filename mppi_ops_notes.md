# MPPI Ops Notes — Jetson Orin Nano

Quick reference for day-to-day MPPI work on the car.

---

## Shell functions (from `~/.bashrc`)

- `roboracer` — plain ROS2 (sources `install/setup.bash`). **Use this for `colcon build`**.
- `mppi_roboracer` — activates JAX venv + sets `LD_LIBRARY_PATH` (CUDA + cuDNN) + sources ROS2. **Use this for running MPPI**.

Golden rule: **build with `roboracer`, run with `mppi_roboracer`**. Don't build from inside the venv (setuptools conflicts with colcon-core).

`mppi_roboracer` exports `PYTHONPATH=~/venvs/mppi/lib/python3.10/site-packages:$PYTHONPATH` so the ros2-generated node entry-point (whose shebang is hardcoded to `/usr/bin/python3` at build time) can still find `jax` and friends from the venv.

---

## Build

```bash
roboracer
colcon build --packages-select mppi_example mppi_bringup --symlink-install
```

`--symlink-install` means Python source edits in `src/mppi/...` take effect without rebuild. Only rebuild when:
- `setup.py`, `package.xml`, or `CMakeLists.txt` changes
- Launch files or config YAMLs change
- Waypoint files change

---

## Run

```bash
mppi_roboracer
ros2 launch mppi_bringup mppi.launch.py                  # uses params_sim.yaml
# OR for real hardware:
ros2 launch mppi_bringup mppi.launch.py \
  params_file:=$(ros2 pkg prefix mppi_bringup)/share/mppi_bringup/config/params_real.yaml
```

First launch blocks ~30–60 s while JAX JIT-compiles. After that, `~/jax_cache` (enabled via env var `JAX_CACHE_DIR`, default `~/jax_cache`) makes it ~5 s. Cache invalidates when jax/jaxlib version, GPU arch, CUDA version, or jitted code changes.

Launch file already publishes 20 zero-drive messages at 10 Hz (2 s) before starting MPPI, so VESC stays quiet during first-time JIT.

---

## tmux

Prefix key is `Ctrl+b` — press, release, then the next key.

### Sessions (outside tmux)
```
tmux new -s car        create session "car"
tmux ls                list sessions
tmux a -t car          attach
tmux a                 attach to most recent
tmux kill-session -t car   kill from outside
```

### Inside tmux
```
Ctrl+b d       detach (keeps session alive)
Ctrl+b s       session picker
Ctrl+b $       rename session

Ctrl+b c       new window
Ctrl+b ,       rename current window
Ctrl+b n / p   next / prev window
Ctrl+b 0..9    jump to window by number
Ctrl+b &       kill window (confirms)

Ctrl+b "       split pane horizontal (top/bottom)
Ctrl+b %       split pane vertical (left/right)
Ctrl+b arrow   move between panes
Ctrl+b z       zoom/unzoom current pane (toggle fullscreen)
Ctrl+b x       kill current pane
Ctrl+b space   cycle layouts

Ctrl+b [       scrollback mode (arrow keys, PgUp/PgDn). q to exit.
```

### My default layout
Window 0 = launch pane (one big pane). Window 1 = jtop.

Switching: `Ctrl+b 0` and `Ctrl+b 1`.

---

## jtop

```bash
jtop
```

Keys:
- `1` through `7` — switch pages (CPU / GPU / memory / engines / ctrl / info / jetson-stats)
- `q` — quit
- `h` — help

Most useful pages: `1` (CPU/GPU live load + temps + power), `3` (memory detail).

---

## Resources / safety

- RAM: 7.4 GiB total. Watch `available` in `free -h` (or jtop memory page).
- If `available` drops below ~500 MiB while MPPI is running, something's leaking or too many sampled rollouts — reduce `n_samples` in the yaml.
- Thermal: Orin Nano throttles around 80 °C. If jtop shows CPU/GPU at that sustained, ensure the fan is on (`sudo jetson_clocks --fan`) and that MAXN power mode (`sudo nvpmodel -m 0`) is active.

---

## GNOME desktop — disable for production runs

GNOME eats ~1.5 GiB RAM even idle. To go fully headless (TTY on screen + SSH still work):

```bash
sudo systemctl set-default multi-user.target
sudo reboot
```

Undo: `sudo systemctl set-default graphical.target && sudo reboot`.
One-shot toggle (no reboot, resets on next boot): `sudo systemctl isolate multi-user.target`.

---

## Clock / NTP note

We manually bumped the system clock forward once to unblock apt. If the clock drifts again (Jetson has no RTC battery), re-sync with:
```bash
sudo timedatectl set-ntp true
```
If NTP won't sync in a reasonable time, manually `sudo date -u -s "YYYY-MM-DD HH:MM:SS"`.

---

## Common gotchas

1. **"no supported devices found for platform CUDA"** at JAX import → `LD_LIBRARY_PATH` is missing `/lib/aarch64-linux-gnu` (cuDNN 9). Use `mppi_roboracer`, not `roboracer`, when running JAX.
1b. **`ModuleNotFoundError: No module named 'jax'` when ros2 launches the node** → ros2 entry-point shebang is `/usr/bin/python3` which doesn't see the venv. Make sure `mppi_roboracer` is sourced so `PYTHONPATH` includes the venv site-packages.
2. **`jaxlib 0.6.2` installed instead of our `0.6.2.dev20260416`** (after `pip install .` or any upgrade) → PyPI jaxlib *does not work* on sm_87. Reinstall our custom build:
   ```bash
   pip install --force-reinstall --no-deps ~/src/jax/dist/jaxlib-0.6.2.dev20260416-*.whl
   ```
3. **`colcon build` fails with setuptools error** → you're inside the venv. Exit (`deactivate`) or open a fresh shell and use plain `roboracer`.
4. **VESC moves unexpectedly at startup** → MPPI published before JIT was done. Increase the zero-drive pre-roll in `mppi.launch.py` (`--times 20` to 40).
