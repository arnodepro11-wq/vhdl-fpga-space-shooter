# VHDL FPGA Space Shooter

A hardware-based Space Shooter game implemented in VHDL and synthesized using Xilinx Vivado.

## Overview
This project implements real-time game logic, sprite/object positioning, collision detection, and display output directly in RTL hardware using VHDL without relying on a soft-core CPU or software loops.

## Project Structure
* `src/` – VHDL source files (top-level entity, game logic, timing/control modules)
* `constraints/` – Pin assignment and timing constraint files (`.xdc`)

## Tools & Hardware
* **Language:** VHDL
* **Toolchain:** Xilinx Vivado

## Future Improvements
* Refactor state machines and modularize game entities for better readability
* Add comprehensive VHDL testbenches for automated simulation
* Improve gameplay mechanics (score display, enemy patterns, and sound effects)
