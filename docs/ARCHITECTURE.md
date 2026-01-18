# SeaBird 16-bit Core Architecture
## Clownfish Mode Implementation

### Design Goals
**Target: Exceed 65C816 Performance**

The 65C816 achieved approximately:
- 3.58 MHz max clock speed (1985 technology)
- ~1.5-2 cycles per instruction average
- ~2.4-4.8 MIPS peak performance

**Our SeaBird-16 Targets (130nm, ~100 MHz):**
- 4-stage pipeline with forwarding
- ~1.2 cycles per instruction (CPI) average
- ~80-90 MIPS effective performance
- 20-30x performance advantage over 65C816

### Microarchitecture Overview

#### Pipeline Stages

```
Stage 1: FETCH (IF)
- Instruction fetch from memory/cache
- PC increment/update
- Branch prediction (static: backwards = taken)

Stage 2: DECODE (ID)
- Instruction decode
- CISC → micro-op decomposition
- Register file read
- Immediate extraction
- Addressing mode decode

Stage 3: EXECUTE (EX)
- ALU operations
- Effective address calculation
- Branch condition evaluation
- Micro-op sequencing

Stage 4: MEMORY/WRITEBACK (MEM/WB)
- Memory read/write
- Register writeback
- Flag updates
```

#### Performance Features

1. **Forwarding Paths**
   - EX → EX forwarding (ALU to ALU)
   - MEM → EX forwarding (load-use with 1 cycle stall)
   - Eliminates most data hazards

2. **Branch Prediction**
   - Static prediction: backward branches taken (loops)
   - Forward branches not-taken (if-statements)
   - Reduces average branch penalty from 3 to 1.5 cycles

3. **Micro-op Caching**
   - Cache frequently decoded instructions
   - Eliminates decode latency for hot paths
   - 32-entry fully associative µop cache

4. **Parallel Execution Units**
   - Integer ALU (1 cycle: ADD, SUB, AND, OR, XOR, shifts)
   - Multiplier (2 cycles: MUL, MULH)
   - Divider (8 cycles: DIV, MOD - pipelined)
   - Address calculation unit (1 cycle)

### Register File
- 16 registers (R0-R15) = (AX, BX, CX, DX, SI, DI, BP, SP, R8-R15)
- 16-bit width (Clownfish mode)
- Dual-port read, single-port write
- Zero-cycle read latency

### ALU Operations
**Single-cycle ops:**
- ADD, ADDI, SUB, SUBI
- AND, OR, XOR, NOT
- SHL, SHR, SAR, ROL, ROR (by immediate)
- CMP, CMPI, TST
- MOV, MOVI

**Multi-cycle ops:**
- MUL, MULI: 2 cycles
- DIV, DIVI: 8 cycles (pipelined, initiation interval = 8)
- MOD, MODI: 8 cycles

### Memory Interface
- 16-bit address bus (64 KB address space)
- 16-bit data bus
- Single-cycle access (assumes 1-cycle SRAM)
- Byte and word addressing
- Addressing modes:
  - Register indirect: [Rbase]
  - Base + offset: [Rbase + imm8]
  - Base + index: [Rbase + Ridx]
  - Base + index*scale: [Rbase + Ridx*{1,2,4}]
  - Base + index*scale + disp: [Rbase + Ridx*scale + imm8]

### Instruction Encoding (16-bit subset)
```
Simple format (16-bit):
[15:12] - Opcode (4 bits = 16 major opcodes)
[11:8]  - Destination register (4 bits = 16 regs)
[7:4]   - Source register 1 (4 bits)
[3:0]   - Source register 2 / mode (4 bits)

Immediate format (32-bit):
[15:12] - Opcode
[11:8]  - Destination register
[7:0]   - Immediate high
[31:16] - Immediate low (8-bit or 16-bit)

Memory format (32-bit):
[15:12] - Opcode
[11:8]  - Register
[7:6]   - Addressing mode
[5:4]   - Scale factor
[3:0]   - Base/index register
[31:16] - Displacement
```

### Performance Comparison

| Metric | 65C816 | SeaBird-16 | Ratio |
|--------|---------|------------|-------|
| Clock Speed | 3.58 MHz | 100 MHz | 28x |
| CPI | 1.5-2.0 | 1.2 | 1.4x |
| IPC | 0.5-0.67 | 0.83 | 1.4x |
| MIPS | 2.4-4.8 | 83 | 20-30x |
| Pipeline | Mostly single-cycle | 4-stage | - |
| Registers | 3 (A,X,Y) + SP | 16 GPRs | 5x |
| Max Memory | 16 MB (banked) | 64 KB (pure 16-bit) | - |

### Key Advantages over 65C816

1. **More registers**: 16 vs 3, reduces memory traffic
2. **Pipelining**: 4-stage pipeline with forwarding
3. **Branch prediction**: Reduces branch penalties
4. **Modern ALU**: Parallel execution units
5. **Better encoding**: Orthogonal instruction set
6. **Micro-op architecture**: Enables complex instructions while maintaining performance

### Area Estimate (130nm)
- Register file: ~5,000 gates
- ALU: ~8,000 gates
- Decoder: ~10,000 gates
- Control unit: ~6,000 gates
- Pipeline registers: ~3,000 gates
- **Total: ~32,000 gates = ~0.15 mm² @ 130nm**

### Power Estimate
- Dynamic power @ 100 MHz: ~15-20 mW
- Leakage power: ~2-3 mW
- **Total: ~18-23 mW**

### Clock Target
- Target: 100 MHz @ 130nm
- Critical path: ALU + register writeback = ~8-10 ns
- Margin: ~2 ns (20%)
