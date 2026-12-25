<!--
SPDX-FileCopyrightText: 2026 Kari Vierimaa, Kempele, Finland

Ancillary repository file (not Covered Source). RTL is under Apache-2.0; see NOTICE.
-->

# PoC SystemVerilog Library - Reusable AXI4 / FIFO / Sync RTL with Verilator and Yosys ASIC Checks

[![Verilator](https://github.com/kavierim/poc-sv/actions/workflows/verilator.yml/badge.svg)](https://github.com/kavierim/poc-sv/actions/workflows/verilator.yml)
[![ASIC synth](https://github.com/kavierim/poc-sv/actions/workflows/asic-synth.yml/badge.svg)](https://github.com/kavierim/poc-sv/actions/workflows/asic-synth.yml)
[![Formal (SBY)](https://github.com/kavierim/poc-sv/actions/workflows/formal.yml/badge.svg)](https://github.com/kavierim/poc-sv/actions/workflows/formal.yml)

`poc-sv` is an unofficial [SystemVerilog](https://en.wikipedia.org/wiki/SystemVerilog) port of the VHDL **[PoC-Library](https://github.com/VHDL/PoC)** (“Pile of Cores”) v3.1.1. It ships reusable **RTL** for **AXI4**, **AXI4-Lite**, and **AXI4-Stream**, plus FIFOs, synchronizers, on-chip memory, and arithmetic blocks. Regression uses **[Verilator](https://www.veripool.org/verilator/) 5**; CI also runs **Yosys ASIC synthesis** (`read_slang` + generic `synth`).

Pinned to upstream tag [**v3.1.1**](https://github.com/VHDL/PoC/releases/tag/v3.1.1) (commit [`d9558140`](https://github.com/VHDL/PoC/commit/d9558140)). Apache-2.0. Not endorsed by OSVG or the upstream PoC maintainers.

## Overview

PoC is a large VHDL IP catalog. This repository ports a working subset to SystemVerilog so SoC and FPGA projects can instantiate the same interconnect and glue blocks without a VHDL toolchain. Each translated entity has Purpose, Behaviour, and `REQ-*` IDs under [`docs/modules/`](docs/modules/index.md). Known gaps (untranslated UART / `bus/stream` / `bus/drp`, formal scaffolding only) are listed under [Status](#status).

```mermaid
flowchart LR
  subgraph Interconnect["AXI4 / AXI4-Lite / AXI4-Stream RTL (src/)"]
    MGR["AXI4 Manager"] --> MUX["axi4_Mux"]
    MUX --> DEMUX["axi4_DeMux (MASK_ADDRESS)"]
    DEMUX --> FIFO["axi4_FIFO / axi4_FIFO_CDC"]
    DEMUX --> CONV["axi4_AXI4Lite_Converter"]
    CONV --> LITE["axi4lite_Register / axi4lite_OCRAM_Adapter"]
    STRM["axi4stream_Mux"] --> SFIFO["axi4stream_FIFO / CDC"] --> SDEMUX["axi4stream_DeMux"]
  end
  subgraph Checks["Verification & Packaging"]
    V["Verilator 5 (28 TBs)"]
    Y["Yosys read_slang (65 pass, 1 skip)"]
    M["Python model/ (pytest)"]
    P["poc.f / Bender.yml / poc.core"]
  end
  Interconnect --> Checks
```

## Key features

- **Buses** under `src/bus/`: AXI4, AXI4-Lite, and AXI4-Stream (mux/demux, FIFOs including CDC, register file, OCRAM adapter, stream stage and termination) and a shared arbiter
- **FIFOs, sync, memory, arithmetic:** clock-domain FIFOs, synchronizers, on-chip RAM, portable arithmetic, out-of-order buffer
- **66** module documentation pages ([catalog](docs/modules/index.md)); **28** self-checking Verilator testbenches
- **CI:** Verilator suite + Yosys ASIC smoke (`read_slang` + generic `synth`) on every push/PR
- **Behavioral Python models** under `model/` (`uv run pytest`) for AXI-Stream FIFO and Mux before RTL edits
- **Integration manifests:** `poc.f`, `Bender.yml`, `poc.core`

## Architecture / tech stack

| Layer | Path / tool |
| --- | --- |
| SystemVerilog RTL | `src/` (`bus`, `fifo`, `sync`, `mem`, `arith`, `dstruct`, `common`) |
| Simulation | Verilator 5 (`--timing`, `--assert`); `verilator/run_all.sh` |
| ASIC smoke | Yosys via oss-cad-suite; `tools/synth_asic.py` (`read_slang` + `synth`) |
| Behavioral models | `model/poc_model/` + shared kernel; [uv](https://docs.astral.sh/uv/) + pytest |
| Requirements / SysML | `docs/modules/`, `sysml/`, `tools/check_sysml_ssot.py` |

ASIC smoke is a generic synthesis check, not a Liberty or SRAM macro signoff; on-chip memories may become flip-flops. **Exception:** `arith_TRNG` is listed as `SKIP` — it is a combinational-loop entropy source that no synthesizable parent instantiates (ABC rejects the loops). Details: [`docs/playbooks/asic-synth.md`](docs/playbooks/asic-synth.md).

## Quickstart / installation

Needs Verilator 5 and GNU `timeout(1)`. On Windows, use WSL or another Linux environment.

Try a single block in seconds (`axi4stream_FIFO`):

```sh
verilator --timing --binary --assert \
  -Wno-DECLFILENAME -Wno-MULTITOP -Wno-UNOPTFLAT \
  -Wno-WIDTHEXPAND -Wno-WIDTHTRUNC -Wno-PINMISSING -Wno-ASCRANGE -Wno-ZERODLY \
  --top axi4stream_FIFO_tb -Mdir obj_dir/axi4stream_FIFO_tb \
  +incdir+src +incdir+src/bus -f verilator/files/sim_bus_axi4stream.f \
  sim/bus/axi4stream/axi4stream_FIFO_tb.sv
./obj_dir/axi4stream_FIFO_tb/Vaxi4stream_FIFO_tb
```

Expected output:

```text
axi4stream_FIFO_tb: PASS
- sim/bus/axi4stream/axi4stream_FIFO_tb.sv:94: Verilog $finish
```

Run the full regression across all 28 `sim/**/*_tb.sv` testbenches from the repository root:

```sh
# from the repository root
sudo apt install verilator   # Debian/Ubuntu / WSL example
JOBS=1 SIM_TIMEOUT=180 ./verilator/run_all.sh
```

Exit 0 means all `sim/**/*_tb.sv` passed. Full notes: [`docs/playbooks/getting-started.md`](docs/playbooks/getting-started.md).

Optional ASIC smoke (oss-cad-suite with `read_slang`; do not commit machine-specific suite paths):

```sh
source "$HOME/oss-cad-suite/environment"
python3 tools/synth_asic.py
```

### cocotb example (Python / Verilator)

A minimal cocotb 2.x example lives under [`examples/cocotb/`](examples/cocotb/):

```sh
source "$HOME/oss-cad-suite/environment"
cd examples/cocotb
make
```

Optional behavioral model tests:

```sh
cd model
uv run pytest
```

## Benchmarks (Lattice ECP5 PPA)

Out-of-context (OOC) synthesis and timing-driven place-and-route via Yosys 0.69 (`read_slang` + `synth_ecp5`) and `nextpnr-ecp5` targeting **`LFE5U-85F-6BG756C`** (`--freq 100`). Each DUT is wrapped in registered input/output shift/capture flip-flops (`in_sr -> DUT -> out_q -> ^obs_o`) so `Core Fmax` reflects routed FF-to-FF paths rather than unconstrained package-spanning I/O routing. Reproduce with `python3 tools/ppa_report.py` (see [`docs/playbooks/ppa.md`](docs/playbooks/ppa.md)).

| Module | Config | LUT4 | FF | EBR (DP16KD) | Core Fmax (MHz) |
| --- | --- | ---: | ---: | ---: | ---: |
| `sync_Reset` | SYNC_DEPTH=2 | 0 | 3 | 0 | 629.3 |
| `bus_Arbiter` | RR, PORTS=4 | 37 | 4 | 0 | 220.0 |
| `fifo_Stage` | STAGES=1, 8b | 11 | 18 | 0 | 454.3 |
| `fifo_cc_got` | defaults (8b) | 25 | 14 | 0 | 286.6 |
| `fifo_cc_got` | 1024x32b (BRAM) | 22 | 22 | 2 | 133.2 |
| `axi4stream_FIFO` | defaults (32b) | 62 | 21 | 0 | 213.4 |
| `axi4stream_Mux` | PORTS=2, 32b | 63 | 3 | 0 | 298.5 |
| `axi4lite_Register` | defaults (32b) | 81 | 134 | 0 | 150.8 |
| `axi4_DeMux` | PORTS=2, 32b | 254 | 53 | 0 | 132.1 |

*`LUT4` / `FF` / `EBR` are pure DUT counts before wrapping (`LUT4` excludes carry `CCU2C` cells). `Core Fmax` is the minimum routed clock frequency reported by `nextpnr-ecp5` (the `629.3 MHz` ceiling on `sync_Reset` is the ECP5 wrapper shift-register FF-to-FF limit). Wrapping also lets wide-port modules like `axi4_DeMux` (647 I/O signals) route cleanly.*

## Formal verification (SymbiYosys)

Run unbounded **k-induction (`prove`)** and **reachability (`cover`)** proofs with SymbiYosys (`sby` + `smtbmc yices`, `read_slang` frontend):

```sh
source "$HOME/oss-cad-suite/environment"
bash tools/run_formal.sh
```

| Proof | Key properties proved (`prove` + `cover`) | Status |
| --- | --- | --- |
| `fv/sync/sync_Reset.sby` | Async assert drives output high; synchronous release after `SYNC_DEPTH` cycles | PASS |
| `fv/fifo/fifo_Stage.sby` | Valid/DataOut held under backpressure; exact 2-slot queue ordering & occupancy | PASS |
| `fv/bus/bus_Arbiter.sby` | `$onehot0` mutual exclusion; no spurious grant; `GrantIndex` matches active request | PASS |

CI runs the same script in [`.github/workflows/formal.yml`](.github/workflows/formal.yml). Details: [`docs/playbooks/formal.md`](docs/playbooks/formal.md).

## Usage / example

**Full Verilator regression** (repository root):

```sh
JOBS=1 SIM_TIMEOUT=180 ./verilator/run_all.sh
```

Logs land under `obj_dir/<tb_name>/` (`run.log`, `result`). Matrix and focus areas: [`docs/playbooks/verification.md`](docs/playbooks/verification.md).

**Yosys ASIC smoke** for every synthesizable `module` under `src/` (see [`asic-synth.md`](docs/playbooks/asic-synth.md)):

```sh
source "$HOME/oss-cad-suite/environment"
python3 tools/synth_asic.py
```

**Python stream models** (AXI-Stream FIFO / Mux; see [`docs/playbooks/model.md`](docs/playbooks/model.md)):

```sh
cd model
uv run pytest
```

Wire RTL via the file lists in `poc.f`, `Bender.yml`, or `poc.core`. Module ports and requirements are per-entity under [`docs/modules/`](docs/modules/index.md).

## Continuous integration

| Workflow | What it checks |
| --- | --- |
| [`.github/workflows/verilator.yml`](.github/workflows/verilator.yml) | Full Verilator suite (`verilator/run_all.sh`, 28 testbenches) |
| [`.github/workflows/asic-synth.yml`](.github/workflows/asic-synth.yml) | Yosys ASIC smoke via [`tools/synth_asic.py`](tools/synth_asic.py) |
| [`.github/workflows/formal.yml`](.github/workflows/formal.yml) | SymbiYosys (`sby`) formal proofs via [`tools/run_formal.sh`](tools/run_formal.sh) |

## Documentation

Published site: **[kavierim.github.io/poc-sv](https://kavierim.github.io/poc-sv/)** (built from [`docs/`](docs/index.md); [`llms.txt`](https://kavierim.github.io/poc-sv/llms.txt)).

| | |
| --- | --- |
| Start here | [`docs/index.md`](docs/index.md) |
| Run & verify | [`docs/playbooks/getting-started.md`](docs/playbooks/getting-started.md), [`verification.md`](docs/playbooks/verification.md), [`asic-synth.md`](docs/playbooks/asic-synth.md) |
| SysML & models | [`docs/playbooks/sysml.md`](docs/playbooks/sysml.md), [`model.md`](docs/playbooks/model.md) |
| Modules & requirements | [`docs/modules/index.md`](docs/modules/index.md) |
| Translation rules | [`CONVENTIONS.md`](CONVENTIONS.md) |

## Status

Regression is the Verilator suite plus the ASIC synth smoke in CI. Known limits:

- Not translated yet: AXI4-Lite UART / GitVersion / HighResolutionClock; `bus/stream`; `bus/drp`.
- `fv/` has SymbiYosys formal proofs (`sync_Reset`, `fifo_Stage`, `bus_Arbiter`) run via `tools/run_formal.sh` and CI.
- Full-library `verilator --lint-only -f verilator/poc.f` can hit a known Verilator ICE on `fifo_ic_got`; dedicated `fifo_ic_got_tb` builds and passes (see [`CONVENTIONS.md`](CONVENTIONS.md)).
- ASIC smoke skips `arith_TRNG` (combinational-loop TRNG); memories may map to flops — see [`asic-synth.md`](docs/playbooks/asic-synth.md).

Cite upstream PoC when you publish work that uses it (see the upstream README).

## Licence

Apache License 2.0 for Covered Source (`src/`, `sim/`, `fv/`). See [`LICENSES/Apache-2.0.txt`](LICENSES/Apache-2.0.txt), [`LICENSE.md`](LICENSE.md), [`NOTICE`](NOTICE). History: [`CHANGELOG.md`](CHANGELOG.md).

## Layout

| Path | Contents |
| --- | --- |
| `src/` | SystemVerilog RTL and packages |
| `sim/` | Self-checking Verilator testbenches |
| `docs/` | Module docs, playbooks, requirements |
| `sysml/` | SysML v2 parts, types, req stubs, [`PoC.sysml`](sysml/PoC.sysml) index — see [sysml playbook](docs/playbooks/sysml.md) |
| `model/` | Behavioral Python models (`poc_model/`) and shared kernel — see [model playbook](docs/playbooks/model.md) |
| `tools/check_sysml_ssot.py` | Checks SysML parts, stubs, and RTL ports |
| `tools/synth_asic.py` | Yosys ASIC smoke (`read_slang` + generic `synth`) |
| `tools/ppa_report.py` | Lattice ECP5 LUT4 / FF / EBR / Fmax benchmark |
| `tools/run_formal.sh` | SymbiYosys (`sby`) formal proofs (`fv/**/*.sby`) |
| `verilator/run_all.sh` | Full regression |
| `poc.f`, `Bender.yml`, `poc.core` | Integration manifests |
