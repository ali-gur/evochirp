# 🐦 Evochirp: Evolutionary Birdsong Simulator in GNU Assembly

**Evochirp** is a low-level music evolution simulator developed entirely in **GNU Assembly**. It interprets and transforms sequences of musical notes using **species-specific transformation rules** applied over multiple generations. The simulation is inspired by bird song patterns and serves as a deep dive into **systems programming**, **macro-based modularity**, and **memory management without high-level abstractions**.

## 🎯 Project Goal

The program models how different bird species (Sparrow, Warbler, and Nightingale) evolve a musical "song" by interpreting symbolic sequences with operations (`+`, `*`, `-`, and `H`). Each species transforms the input differently, offering a unique "evolution" path through generations.

## 🛠️ Key Features

- **Species-specific operator logic** for transforming symbolic songs
- **Macro-driven modular architecture** for reusable and safe code
- **Custom memory pool** for dynamic string generation and management
- **Manual parsing and token handling** without standard libraries
- **Robust edge case handling**, including operand sufficiency checks
- **Low-level string manipulation** using custom `strlen`, `strcmp`, and safe merging routines
- **System call abstraction macros** for input/output without libc
- **Clean, formatted output** displaying the state of the song after each operator

## 🔬 What It Demonstrates

- Real-world use of **x86-64 Assembly (GAS)** with `.macro` modularity
- Deep understanding of **stack handling**, **register preservation**, and **system call usage**
- Design of a robust **tokenization and control dispatch system** entirely in assembly
- Application of **defensive programming** practices in a low-level context
- Creative problem-solving for simulating data structures without built-ins
