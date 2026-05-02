# APB Slave Verification

A complete **SystemVerilog verification environment** for an AMBA APB3 compliant
slave peripheral. Built as a learning project for DV Jr VLSI Engineers, progressing
from a basic testbench (Week 1) to a structured class-based verification environment
with driver, monitor, scoreboard, SVA assertions, and functional coverage.

---

## 📁 Project Structure

```
apb_slave_verification/
├── rtl/
│   └── apb_slave.sv          # DUT — APB slave with 4×32-bit register file
│
├── tb/
│   ├── apb_if.sv             # SystemVerilog interface + SVA assertions
│   ├── apb_transaction.sv    # Transaction class (randomizable)
│   ├── apb_driver.sv         # Bus driver — SETUP/ACCESS protocol timing
│   ├── apb_monitor.sv        # Passive bus monitor — feeds scoreboard
│   ├── apb_scoreboard.sv     # Self-checking scoreboard + coverage
│   └── apb_tb.sv             # Top-level testbench
│
├── sim/
│   ├── scripts/
│   │   └── run_sim.sh        # Simulation runner (xsim / Questa / VCS)
│   └── waves/                # Waveform output directory
│
├── docs/
│   └── images/               # Block diagram, schematic, waveform screenshots
│
├── .github/
│   └── workflows/
│       └── sim.yml           # GitHub Actions CI (lint check)
│
├── Makefile                  # Build automation
└── README.md
```

---

## 🔌 DUT — APB Slave (`rtl/apb_slave.sv`)

A 3-state FSM APB3-compliant slave implementing the ARM AMBA APB protocol.

### Port List

| Signal      | Direction | Width  | Description                    |
|-------------|-----------|--------|--------------------------------|
| `PCLK`      | Input     | 1      | System clock                   |
| `PRESETn`   | Input     | 1      | Active-low asynchronous reset  |
| `PSEL`      | Input     | 1      | Slave select                   |
| `PENABLE`   | Input     | 1      | Transfer enable (2nd cycle)    |
| `PWRITE`    | Input     | 1      | 1=write, 0=read                |
| `PADDR`     | Input     | 32     | Address bus                    |
| `PWDATA`    | Input     | 32     | Write data                     |
| `PRDATA`    | Output    | 32     | Read data                      |
| `PREADY`    | Output    | 1      | Slave ready                    |
| `PSLVERR`   | Output    | 1      | Slave error (invalid address)  |

### State Machine

```
        PSEL=0               next clock
IDLE ──────────► SETUP ──────────────► ACCESS
  ▲                                      │
  │         PREADY=1, PSEL=0             │
  └──────────────────────────────────────┘
```

### Register Map

| Address  | Register | Reset Value |
|----------|----------|-------------|
| `0x00`   | reg[0]   | 0x00000000  |
| `0x04`   | reg[1]   | 0x00000000  |
| `0x08`   | reg[2]   | 0x00000000  |
| `0x0C`   | reg[3]   | 0x00000000  |

Addresses outside `0x00–0x0C` assert `PSLVERR`.

---

## 🧪 Testbench Architecture

```
┌─────────────────────────────────────────────────────────┐
│                   Testbench (apb_tb.sv)                 │
│                                                         │
│  ┌─────────────┐    apb_if    ┌──────────────────────┐  │
│  │  APB Driver │─────────────►│   DUT (apb_slave.sv) │  │
│  │  drive_write│              │                      │  │
│  │  drive_read │◄─────────────│   FSM + reg_file     │  │
│  └──────┬──────┘              └──────────────────────┘  │
│         │                              ▲                │
│         │         mailbox              │ monitor_cb     │
│  ┌──────▼──────┐              ┌────────┴─────┐          │
│  │  Scoreboard │◄─────────────│   Monitor    │          │
│  │  ref_model  │              │   captures   │          │
│  │  coverage   │              │   transfers  │          │
│  └─────────────┘              └──────────────┘          │
└─────────────────────────────────────────────────────────┘
```

### Components

| Component          | File                    | Purpose                              |
|--------------------|-------------------------|--------------------------------------|
| `apb_if`           | `tb/apb_if.sv`          | Interface + clocking blocks + SVA    |
| `apb_transaction`  | `tb/apb_transaction.sv` | Randomizable transaction object      |
| `apb_driver`       | `tb/apb_driver.sv`      | Drives APB stimulus via clocking block|
| `apb_monitor`      | `tb/apb_monitor.sv`     | Passively captures bus transactions  |
| `apb_scoreboard`   | `tb/apb_scoreboard.sv`  | Checks DUT vs golden model + coverage|

---

## ✅ SVA Assertions (in `apb_if.sv`)

| Assertion                    | Rule checked                                    |
|------------------------------|-------------------------------------------------|
| `assert_penable_needs_psel`  | PENABLE cannot be high when PSEL is low         |
| `assert_pready_pulses`       | PREADY deasserts after transfer completes       |
| `assert_paddr_stable`        | PADDR must not change during ACCESS phase       |
| `assert_pwdata_stable`       | PWDATA must not change during write ACCESS      |
| `assert_pslverr_with_pready` | PSLVERR can only assert with PREADY             |

---

## 📊 Functional Coverage (`apb_scoreboard.sv`)

| Coverpoint       | What is covered                          |
|------------------|------------------------------------------|
| `cp_direction`   | Read and write transactions              |
| `cp_addr`        | All 4 register addresses + invalid       |
| `cp_pslverr`     | Normal transfers and error responses     |
| `cp_data`        | Boundary values (0x0, 0xFFFFFFFF, other) |
| `cx_dir_addr`    | Cross: direction × address               |

---

## 🗂️ Test Cases

| Test                   | Description                                        |
|------------------------|----------------------------------------------------|
| Directed writes        | Write DEADBEEF/CAFEBABE/12345678/ABCDABCD to regs  |
| Directed reads         | Read back all 4 registers, compare vs written data |
| Random R/W             | 20 constrained-random transactions                 |
| Back-to-back transfers | PSEL held high between consecutive transfers       |
| Error injection        | Write to 0xFF000000 — verify PSLVERR asserts       |

---

## 🚀 How to Run

### Vivado xsim (recommended for beginners)

1. Create a new Vivado project
2. Add `rtl/apb_slave.sv` to **Design Sources** (set file type: SystemVerilog)
3. Add all `tb/*.sv` files to **Simulation Sources** (set file type: SystemVerilog)
4. Set `apb_tb` as simulation top module
5. Run Behavioral Simulation

### Command line (Questa / VCS)

```bash
# Questa
make sim TOOL=questa

# VCS
make sim TOOL=vcs

# xsim
make sim TOOL=xsim

# Open waveform
make waves

# Clean
make clean
```

---

## 📸 Results

### Vivado RTL Schematic
Generated via **RTL Analysis → Open Elaborated Design → Schematic (F4)**

Shows: 193 cells, 103 I/O ports, 297 nets including FSM flip-flops,
address decode MUXes, and 4× RTL_REG_ASYNC register blocks.


<img width="704" height="600" alt="image" src="https://github.com/user-attachments/assets/fde49362-cde1-431b-882d-f4132c386c0c" />

<img width="1423" height="840" alt="image" src="https://github.com/user-attachments/assets/ffe5ec3b-a941-4315-9dc4-606247b6e0f9" />


### Simulation Waveform
Clean waveform showing:
- `PCLK` toggling at 100MHz
- `PRESETn` releasing after 4 cycles
- 4 write transactions: `DEADBEEF → CAFEBABE → 12345678 → ABCDABCD`
- 4 read-back transactions with correct `PRDATA`
- `PREADY` pulsing once per transfer
- Final `FF000000` write asserting `PSLVERR`
<img width="1400" height="852" alt="image" src="https://github.com/user-attachments/assets/89d111ee-50e3-4026-a62a-e97fe173f98a" />

---

## 📚 References

- ARM AMBA APB Protocol Specification — IHI0024C
- SystemVerilog IEEE 1800-2017 Standard
- Vivado Design Suite User Guide (UG900)

---

## 🗓️ Project Roadmap

- [x] **Week 1** — APB Slave RTL + basic testbench + Vivado simulation
- [ ] **Week 2** — SystemVerilog interface + class-based driver/monitor
- [ ] **Week 3** — SVA protocol assertions
- [ ] **Week 4** — Functional coverage + constrained random
- [ ] **Week 5–6** — Coverage closure + final report

---

## 👤 Author

Souptik Roy, Jr VLSI Engineer DV
progressing toward MIPI DSI protocol verification.
