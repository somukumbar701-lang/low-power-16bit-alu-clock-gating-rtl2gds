#!/usr/bin/env python3
"""Render an annotated, easy-to-explain digital waveform PNG from a VCD file."""
import sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
import matplotlib.patches as mpatches

OP_NAMES = {
    0: "ADD", 1: "SUB", 2: "AND", 3: "OR",
    4: "XOR", 5: "NOT", 6: "NAND", 7: "NOR",
    8: "SLL", 9: "SRL", 10: "SRA", 11: "INC",
    12: "DEC", 13: "PASS", 14: "SLT", 15: "SLTU",
}


def parse_vcd(path):
    codes = {}
    sigs = {}
    scope = []
    t = 0
    in_defs = True
    with open(path) as f:
        for raw in f:
            line = raw.strip()
            if not line:
                continue
            if in_defs:
                if line.startswith("$scope"):
                    scope.append(line.split()[2])
                elif line.startswith("$upscope"):
                    if scope:
                        scope.pop()
                elif line.startswith("$var"):
                    parts = line.split()
                    width = int(parts[2])
                    code = parts[3]
                    name = parts[4]
                    full = ".".join(scope + [name])
                    codes.setdefault(code, []).append((full, width))
                    sigs[full] = {"width": width, "events": []}
                elif line.startswith("$enddefinitions"):
                    in_defs = False
                continue

            if line.startswith("#"):
                t = int(line[1:])
            elif line.startswith("$"):
                continue
            elif line[0] in ("b", "B"):
                val_str, code = line[1:].split()
                for full, _ in codes.get(code, []):
                    sigs[full]["events"].append((t, val_str))
            elif line[0] in ("0", "1", "x", "X", "z", "Z"):
                val_str, code = line[0], line[1:]
                for full, _ in codes.get(code, []):
                    sigs[full]["events"].append((t, val_str))
    return sigs, t


def find_signal(sigs, suffix_list):
    for cand in suffix_list:
        for k in sigs:
            if k == cand or k.endswith("." + cand):
                return k, sigs[k]
    return None, None


def fmt_bus(val_str, name):
    if any(c in val_str.lower() for c in ("x", "z")):
        return "X"
    v = int(val_str, 2)
    if name == "op":
        return OP_NAMES.get(v, f"{v}")
    return f"{v:04X}"


def main():
    vcd_path = sys.argv[1] if len(sys.argv) > 1 else "build/alu16_wave.vcd"
    out_path = sys.argv[2] if len(sys.argv) > 2 else "build/alu16_wave.png"
    sigs, t_end = parse_vcd(vcd_path)
    t_end_ns = t_end / 1000.0

    wanted = [
        ("clk", ["clk"], "bit"),
        ("rst_n", ["rst_n"], "bit"),
        ("en", ["en"], "bit"),
        ("gclk", ["gclk"], "bit"),
        ("op", ["op[3:0]", "op[2:0]", "op"], "bus"),
        ("a[15:0]", ["a[15:0]", "a"], "bus"),
        ("b[15:0]", ["b[15:0]", "b"], "bus"),
        ("y[15:0]", ["y[15:0]", "y"], "bus"),
        ("flag_z", ["flag_z", "zero"], "bit"),
        ("flag_c", ["flag_c", "carry"], "bit"),
    ]

    rows = []
    for label, cands, kind in wanted:
        k, s = find_signal(sigs, cands)
        if s is not None:
            rows.append((label, kind, s["events"]))

    fig, axes = plt.subplots(
        len(rows), 1, figsize=(15, 1.05 * len(rows) + 1.5), sharex=True
    )
    if len(rows) == 1:
        axes = [axes]

    fig.suptitle(
        "Low-Power 16-Bit Clock-Gated ALU Waveform (Sky130 ICG: dlclkp_1)",
        fontsize=13, fontweight="bold", y=0.985
    )

    for idx_row, (ax, (label, kind, events)) in enumerate(zip(axes, rows)):
        # Highlight key functional phases aligned exactly to en & rst_n transitions
        ax.axvspan(0, 20, color="#e2e8f0", alpha=0.55)          # Async Reset
        ax.axvspan(20, 100, color="#dcfce7", alpha=0.55)        # Active ALU ops (en=1)
        ax.axvspan(100, 140, color="#fee2e2", alpha=0.55)       # Clock gated (en=0)
        ax.axvspan(140, t_end_ns, color="#dbeafe", alpha=0.55)  # Re-enabled (en=1)

        ax.set_ylabel(label, rotation=0, ha="right", va="center", fontsize=10, fontweight="bold")
        ax.set_yticks([])
        ax.set_xlim(0, t_end_ns)
        ax.grid(True, axis="x", linestyle="--", alpha=0.35)

        if not events:
            continue

        if kind == "bit":
            xs, ys = [], []
            for t_ps, val in events:
                t_ns = t_ps / 1000.0
                y_val = 1.0 if val == "1" else 0.0
                if xs:
                    xs.append(t_ns)
                    ys.append(ys[-1])
                xs.append(t_ns)
                ys.append(y_val)
            xs.append(t_end_ns)
            ys.append(ys[-1])
            color = "#dc2626" if label == "gclk" else ("#16a34a" if label == "en" else "#1e293b")
            ax.plot(xs, ys, color=color, linewidth=1.7)
            ax.set_ylim(-0.2, 1.65 if idx_row == 0 else 1.3)
        else:
            segs = []
            for idx, (t_ps, val) in enumerate(events):
                t0 = t_ps / 1000.0
                t1 = (events[idx + 1][0] / 1000.0) if idx + 1 < len(events) else t_end_ns
                if t1 > t0:
                    segs.append((t0, t1, fmt_bus(val, label)))
            merged = []
            for t0, t1, txt in segs:
                if merged and merged[-1][2] == txt and abs(merged[-1][1] - t0) < 1e-6:
                    merged[-1] = (merged[-1][0], t1, txt)
                else:
                    merged.append((t0, t1, txt))
            for t0, t1, txt in merged:
                rect = mpatches.FancyBboxPatch(
                    (t0 + 0.2, 0.12), max(t1 - t0 - 0.4, 0.2), 0.76,
                    boxstyle="round,pad=0.02,rounding_size=0.3",
                    facecolor="#ffffff", edgecolor="#334155", linewidth=1.1
                )
                ax.add_patch(rect)
                if t1 - t0 >= 4.0:
                    ax.text(
                        (t0 + t1) / 2.0, 0.5, txt,
                        ha="center", va="center", fontsize=8.5, fontweight="bold", color="#0f172a"
                    )
            ax.set_ylim(0, 1)

    # Phase labels cleanly placed above clk waveform
    axes[0].text(10, 1.28, "1. Reset", ha="center", fontsize=9, fontweight="bold", color="#334155")
    axes[0].text(60, 1.28, "2. Active ALU Ops (en=1, gclk pulses)", ha="center", fontsize=9, fontweight="bold", color="#166534")
    axes[0].text(120, 1.28, "3. Clock Gated (en=0, gclk=0, Hold + Glitch Rejected)", ha="center", fontsize=9, fontweight="bold", color="#991b1b")
    axes[0].text(154.5, 1.28, "4. Re-enabled", ha="center", fontsize=9, fontweight="bold", color="#1e40af")

    axes[-1].set_xlabel("Simulation Time (ns)", fontsize=10, fontweight="bold")
    plt.tight_layout(rect=[0, 0, 1, 0.96])
    plt.savefig(out_path, dpi=180)
    print(f"Saved waveform PNG: {out_path}")


if __name__ == "__main__":
    main()
