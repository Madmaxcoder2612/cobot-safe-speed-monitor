# Design: safely limited speed monitor (SF-03)

Design notes for the Simulink and Stateflow model in this repository. All numbers are assumptions of a fictional collaborative robot cell, see the limitations in the [README](README.md).

## Goal

Model safety function SF-03 (safely limited speed) from [cobot-hara-safety-concept](https://github.com/Madmaxcoder2612/cobot-hara-safety-concept) with a Stateflow chart (Normal, Warning, SafeStop, Fault) and pass/fail test scenarios.

Links to the concept: SR-09 (speed at most 250 mm/s), SR-10 (protective stop when exceeded), the stopping distance (reaction time 0.10 s, deceleration 6 m/s2, both assumed) and the two-channel idea of the category 3 architecture.

## Decisions

| # | Decision | Value |
|---|---|---|
| Q1 | Speed limit and warning level | stop above 250 mm/s, warning above 225 mm/s (90 %) |
| Q2 | Speed used for the check | the higher of the two channels (cautious) |
| Q3 | Channel disagreement is a fault | difference above 30 mm/s (placeholder value) |
| Q4 | After a stop | SafeStop and Fault stay latched until a deliberate reset; reset only works when speed is near zero and the channels agree |

Standstill is defined as below 5 mm/s.

## Block diagram

```text
vA ──┐                          ┌─ state (0..3)
vB ──┼─> [ Stateflow chart ] ───┼─ stop_cmd (1 in SafeStop and Fault)
reset┘
vmax = max(vA,vB) ──> [ stopping distance ] ──> d_stop (mm)
```

Chart inputs: vA, vB (mm/s) and reset (0/1). Constants: V_LIM = 250, V_WARN = 225, DIFF_MAX = 30, V_STILL = 5.

## States and transitions

| From | To | Condition |
|---|---|---|
| any | Fault | difference > DIFF_MAX |
| Normal, Warning | SafeStop | vmax > V_LIM |
| Normal | Warning | vmax > V_WARN |
| Warning | Normal | vmax <= V_WARN |
| SafeStop, Fault | Normal | reset rising edge, vmax < V_STILL, difference <= DIFF_MAX |

To avoid depending on transition priority numbers, the conditions in the chart are written to be mutually exclusive: every arrow except the Fault arrows also requires `abs(vA-vB) <= DIFF_MAX`, and Warning also requires `vmax <= V_LIM`. The behaviour is the one in the table.

Outputs: stop_cmd is 0 in Normal and Warning and 1 (latched) in SafeStop and Fault. Fault is checked first, so a broken channel always wins over a speed check.

Stopping distance: `d = v*0.1 + v^2/(2*6000)` with v in mm/s and d in mm. At 250 mm/s this gives 30.2 mm.

## Test scenarios T1 to T10

| ID | Input | Expected | Covers |
|---|---|---|---|
| T1 | vA = vB = 100 for 5 s | Normal, stop_cmd = 0 | SR-09 |
| T2 | both ramp 0 to 240 over 10 s | Warning from 225 on, stop_cmd = 0 | SR-09 |
| T3 | both step to 260 at 2 s, back to 0 without reset | SafeStop at 2 s, stop_cmd = 1, stays latched | SR-10 |
| T4 | vA = 100, vB = 140 (difference 40) | Fault, stop_cmd = 1 | D-01 |
| T5 | vA = 200, vB stuck at 0 | Fault, stop_cmd = 1, not Normal | D-01 |
| T6 | after SafeStop: reset at speed 100, then speed 0 and reset | first reset ignored, second returns to Normal | D-02 |
| T7 | boundaries: 250 and 250.1, difference 30 and 30.1 | 250: Warning, 250.1: SafeStop, 30: no fault, 30.1: Fault | SR-09 |
| T8 | vmax = 250 | stopping distance about 30.2 mm (35.2 mm in v2) | stopping distance |
| T9 | vA = 255, vB = 230 (difference 25) | SafeStop (an average of 242.5 would only warn, so this checks Q2) | SR-10 |
| T10 | Fault, reset at standstill, then channel stuck again | Normal after reset, then Fault again | D-01, D-02 |

D-01 (channel cross-check) and D-02 (reset only at standstill) are derived requirements invented for this model. They are not in the cobot repository.

## Phase 2: noise and fault injection

Goal: show what the monitor detects, what it reports falsely and what it cannot detect. Results are recorded as Detected, False alarm or Missed and are not forced to pass. Both channels start from the same true speed and faults are injected on the measured signals. Random noise uses a fixed seed (1).

| ID | Injected fault | Expected with version 1 | What it shows |
|---|---|---|---|
| F1 | uniform noise +-5 mm/s on both channels at 100 mm/s | stays Normal | the 30 mm/s tolerance covers small noise |
| F2 | uniform noise +-20 mm/s on both channels at 240 mm/s | false alarm | without debounce single noisy samples latch |
| F3 | channel B drops to 0 for 5 ms at 100 mm/s | Fault, latched | short dropouts are latched |
| F4 | channel B delayed by 50 ms in a 2000 mm/s2 ramp | Fault | tolerance against delay and acceleration |
| F5 | channel A stuck at 200 mm/s while the true speed falls to 0 | Fault | detected by the cross-check |
| F6 | channel B drifts by 4 mm/s per second | Fault when the difference passes 30 | detection time of slow drift |
| F7 | both channels read 20 % low, true speed 300 mm/s | not detected | limit of comparing identical channels |

### Version 2: debounce

- A fault (difference above 30) or a limit violation (above 250) must last N_DEB = 20 consecutive 1 ms samples before the chart goes to Fault or SafeStop. That is about 20 ms plus one sample of evaluation delay.
- Warning and the reset conditions are not debounced.
- The reaction time of the stopping distance becomes 0.10 s + 0.02 s = 0.12 s, so 250 mm/s gives 35.2 mm instead of 30.2 mm.
- Version 1 stays unchanged as the baseline. Version 2 is created from it by `model/add_debounce.m`.
- Tests on version 2: `MODEL_UNDER_TEST = 'sls_monitor_v2'; run_tests` and `run_fault_tests`. T1 to T10 use a settling time of 0.05 s and 35.2 mm for T8.

### Results (MATLAB R2024a)

T1 to T10: 10/10 PASS on version 1 and on version 2 (saved in `tests/test_results_sls_monitor.txt` and `tests/test_results_sls_monitor_v2.txt`).

| Scenario | v1 (no debounce) | v2 (20 ms debounce) |
|---|---|---|
| F1 noise +-5 mm/s | Correct, no alarm | Correct, no alarm |
| F2 noise +-20 mm/s at 240 | False alarm at 0.001 s | Correct, no alarm (stays Warning) |
| F3 5 ms dropout on B | Detected at 0.500 s | Missed (shorter than 20 ms) |
| F4 50 ms delay on B in a ramp | Detected at 0.016 s | Detected at 0.036 s |
| F5 channel A stuck at 200 | Detected at 1.150 s | Detected at 1.170 s |
| F6 drift +4 mm/s per s | Detected at 7.501 s | Detected at 7.521 s |
| F7 both channels 20 % low | Missed | Missed |

Findings:

1. Without a debounce one noisy sample latches a Fault (F2), so noise near the limit causes nuisance stops.
2. A delayed channel is flagged during fast acceleration (F4), so the 30 mm/s tolerance depends on the acceleration.
3. Drift is only found once the difference passes 30 mm/s (F6).
4. The debounce removes the false alarm, adds 20 ms to every detection and ignores dropouts shorter than 20 ms (F3). The 20 ms value is an assumed example, not a derived requirement.
5. A common error on both channels (F7) is not found by comparing them with each other, in either version.

Result files: `tests/fault_results_sls_monitor.csv` and `tests/fault_results_sls_monitor_v2.csv`.
