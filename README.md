# Cobot safe speed monitor: safely limited speed in Simulink

[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)
[![MATLAB R2024a](https://img.shields.io/badge/MATLAB-R2024a-orange)](#quick-start)
[![Status: learning project](https://img.shields.io/badge/status-learning%20project-orange)](#limitations)

A small Simulink and Stateflow model of one safety function of a fictional collaborative robot cell: **safely limited speed (SF-03)**. Two speed signals are monitored. The model warns near the limit, commands a stop above it, reports a fault when the two signals disagree, and stays stopped until a deliberate reset. Ten test scenarios and seven noise and fault-injection scenarios are run from scripts.

The function comes from the safety concept in [cobot-hara-safety-concept](https://github.com/Madmaxcoder2612/cobot-hara-safety-concept) (requirements SR-09 and SR-10).

> **Learning project.** The cell is fictional and all numbers are assumptions. There is no real hardware. This is not a certified or validated safety function, and it makes no claim of compliance with any standard.

## Contents

- [How it works](#how-it-works)
- [Results at a glance](#results-at-a-glance)
- [Quick start](#quick-start)
- [Repository layout](#repository-layout)
- [Limitations](#limitations)
- [Next steps](#next-steps)
- [Trademarks and licence](#trademarks-and-licence)

## How it works

```mermaid
flowchart LR
    A["vA, vB<br/>(speed, mm/s)"] --> C["Stateflow chart<br/>Normal / Warning /<br/>SafeStop / Fault"]
    R["reset"] --> C
    C --> O["state, stop_cmd"]
    A --> M["max(vA, vB)"] --> D["stopping distance"]
```

| State | Entered when | stop_cmd |
|---|---|---|
| Normal | below the warning level | 0 |
| Warning | the higher channel is above 225 mm/s | 0 |
| SafeStop | the higher channel is above 250 mm/s | 1, latched |
| Fault | the channels differ by more than 30 mm/s | 1, latched |

SafeStop and Fault stay active until a reset (rising edge) at standstill (below 5 mm/s) with agreeing channels. The stopping distance uses an assumed reaction time and a constant deceleration of 6 m/s2. All decisions and the full state table are in [DESIGN.md](DESIGN.md).

![The Stateflow chart with four states](screenshots/01-chart.png)

*The Stateflow chart of version 1.*

![The top level of the model](screenshots/02-model.png)

*Top level: signals from the workspace go into the chart, outputs are logged.*

## Results at a glance

**Ten scenario tests pass on both versions.** They cover normal operation, the warning band, the stop and its latching, the channel cross-check, a stuck channel, reset behaviour, boundary values (exactly 250 mm/s, a difference of exactly 30 mm/s) and the stopping distance.

![Output of the ten tests](screenshots/03-tests.png)

*Console output of `run_tests` on version 1.*

**Noise and fault injection shows what the monitor can and cannot do.** Version 2 adds a 20 ms debounce: a fault or a limit violation must last 20 ms in a row before it latches.

| Scenario | v1 (no debounce) | v2 (20 ms debounce) |
|---|---|---|
| F1 noise +-5 mm/s | Correct, no alarm | Correct, no alarm |
| F2 noise +-20 mm/s near the limit | **False alarm** at 0.001 s | Correct, no alarm |
| F3 5 ms dropout on one channel | Detected at 0.500 s | **Missed** (shorter than 20 ms) |
| F4 50 ms delay on one channel in a ramp | Detected at 0.016 s | Detected at 0.036 s |
| F5 one channel stuck at 200 mm/s | Detected at 1.150 s | Detected at 1.170 s |
| F6 slow drift of one channel | Detected at 7.501 s | Detected at 7.521 s |
| F7 both channels read 20 % low | **Missed** | **Missed** |

The debounce removes the noise false alarm, delays every detection by 20 ms and ignores very short dropouts. A common error on both channels (F7) is not found by comparing the channels with each other. The 20 ms value is an assumed example.

## Quick start

Requires MATLAB, Simulink and Stateflow (R2024a was used). Open MATLAB, change into the `tests` folder and run:

```matlab
run_tests
run_fault_tests
```

Version 2 is created from version 1 by `model/add_debounce.m`. To test it:

```matlab
MODEL_UNDER_TEST = 'sls_monitor_v2';
run_tests
run_fault_tests
```

Result on the author's machine (MATLAB R2024a): `10/10 PASS` on both versions, saved in `tests/test_results_sls_monitor.txt` and `tests/test_results_sls_monitor_v2.txt`, and the fault table above in `tests/fault_results_*.csv`.

## Repository layout

```text
.
├── DESIGN.md              Decisions, state table, test scenarios, phase 2 results
├── model/
│   ├── sls_monitor.slx    Version 1
│   ├── sls_monitor_v2.slx Version 2 (20 ms debounce)
│   ├── add_transitions.m  Draws the chart transitions
│   ├── build_top_level.m  Wires inputs, outputs and the stopping distance block
│   └── add_debounce.m     Creates version 2 from version 1
├── tests/
│   ├── run_tests.m        Scenarios T1 to T10 with PASS/FAIL, writes test_results_*.txt
│   ├── run_fault_tests.m  Scenarios F1 to F7, writes fault_results_*.csv
│   ├── test_results_*.txt Saved output of T1 to T10 for both versions
│   └── fault_results_*.csv
└── screenshots/
```

## Limitations

- **The tests are not independent.** They were written together with the model, so they check the model against its own specification. There is no coverage measurement and no independent review.
- **Simplified model.** Ideal signals except for the injected faults, no timing jitter, no hysteresis, one simple stopping model.
- **Assumed values.** The limits come from the assumptions of the cobot concept and are not checked against a purchased standard. The 30 mm/s tolerance, the 5 mm/s standstill value, the reaction time and the 20 ms debounce are assumptions.
- **Derived requirements.** D-01 (channel cross-check) and D-02 (reset only at standstill) were invented for this model and are not in the cobot repository.
- **No automatic CI.** The tests need MATLAB, Simulink and Stateflow, so they are not run on GitHub.
- Not a medical device and not a safety product.

## Next steps

1. Derive the test cases from the requirements in a systematic way and measure coverage.
2. Model a diverse second channel, so that a common error (F7) can be found.
3. Replace the idealised signals with a sensor model, and derive the debounce time from a stopping-distance budget.

## Trademarks and licence

MATLAB, Simulink and Stateflow are registered trademarks of The MathWorks, Inc. This project is not affiliated with or endorsed by MathWorks. No MathWorks course material is included.

[MIT](LICENSE)
