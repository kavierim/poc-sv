# Formal verification (SymbiYosys)

`fv/` holds standalone SymbiYosys (`.sby`) proofs using the `read_slang` frontend and `smtbmc yices` engine. Each proof runs both unbounded **k-induction (`prove`)** and **reachability (`cover`)**.

## Reproduce

Activate `oss-cad-suite` (containing `sby`, `yosys`, and `yices-smt2`), then run from the repository root:

```sh
source "$HOME/oss-cad-suite/environment"
bash tools/run_formal.sh
```

## Proof suite

| SBY config | Wrapper | Properties | Status |
| --- | --- | --- | --- |
| `fv/sync/sync_Reset.sby` | `fv/sync/sync_Reset_formal.sv` | Async assert drives output high; synchronous release after `SYNC_DEPTH` cycles | PASS (`prove` + `cover`) |
| `fv/fifo/fifo_Stage.sby` | `fv/fifo/fifo_Stage_formal.sv` | Valid/DataOut held under backpressure; exact 2-slot queue ordering & occupancy | PASS (`prove` + `cover`) |
| `fv/bus/bus_Arbiter.sby` | `fv/bus/bus_Arbiter_formal.sv` | `$onehot0` mutual exclusion; no spurious grant; `GrantIndex` matches active request | PASS (`prove` + `cover`) |

GitHub Actions runs the same script on every push and pull request in [`.github/workflows/formal.yml`](../../.github/workflows/formal.yml).
