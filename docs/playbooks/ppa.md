# Lattice ECP5 PPA benchmarks (OOC registered)

Out-of-context (OOC) synthesis and timing-driven place-and-route numbers for representative `poc-sv` modules using Yosys 0.69 (`read_slang` + `synth_ecp5`) and `nextpnr-ecp5` targeting **`LFE5U-85F-6BG756C`** (`--freq 100`).

Each DUT is synthesized alone first to record pure `LUT4` / `FF` / `EBR` counts, then wrapped against a blackbox stub in registered input shift-register / output capture flip-flops (`in_sr -> DUT -> out_q -> ^obs_o`) and merged in JSON before flattening and running `nextpnr-ecp5`. This avoids artificial chip-spanning I/O-pin routing and lets wide-port blocks like `axi4_DeMux` (647 I/O signals) route cleanly.

## Reproduce

Activate `oss-cad-suite` (containing `yosys` and `nextpnr-ecp5`), then run from the repository root:

```sh
source "$HOME/oss-cad-suite/environment"
python3 tools/ppa_report.py
```

Pass `--no-pnr` for synthesis-only counts or `--freq <MHz>` to change the target clock.

## Results (`LFE5U-85F-6BG756C`)

| Module | Config | LUT4 | FF | EBR (DP16KD) | Core Fmax (MHz) | Unconstrained I/O Fmax |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| `sync_Reset` | SYNC_DEPTH=2 | 0 | 3 | 0 | 629.3 | 995.0 |
| `bus_Arbiter` | RR, PORTS=4 | 37 | 4 | 0 | 220.0 | 262.7 |
| `fifo_Stage` | STAGES=1, 8b | 11 | 18 | 0 | 454.3 | 308.6 |
| `fifo_cc_got` | defaults (8b) | 25 | 14 | 0 | 286.6 | 279.5 |
| `fifo_cc_got` | 1024x32b (BRAM) | 22 | 22 | 2 | 133.2 | — |
| `axi4stream_FIFO` | defaults (32b) | 62 | 21 | 0 | 213.4 | 187.4 |
| `axi4stream_Mux` | PORTS=2, 32b | 63 | 3 | 0 | 298.5 | 300.3 |
| `axi4lite_Register` | defaults (32b) | 81 | 134 | 0 | 150.8 | 67.0 |
| `axi4_DeMux` | PORTS=2, 32b | 254 | 53 | 0 | 132.1 | n/a (I/O) |

`LUT4` counts Yosys `LUT4` cells (carry `CCU2C` cells excluded); `Core Fmax` is the minimum routed clock frequency reported by `nextpnr-ecp5`. The `629.3 MHz` ceiling on `sync_Reset` is the ECP5 wrapper shift-register FF-to-FF limit.
