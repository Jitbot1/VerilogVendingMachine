"""
vending_gui.py
"""

from __future__ import annotations

import os
import sys
os.environ.setdefault("TK_SILENCE_DEPRECATION", "1")

import tkinter as tk
from tkinter import ttk
from typing import Dict

from simulator_interface import (
    ActionResult,
    PRODUCT_NAMES,
    STATE_NAMES,
    VerilogVendingSimulator,
)


class SevenSegmentWidget(tk.Canvas):
    """Renders a single 7-segment display directly from Verilog `seg[6:0]` bits."""

    # Bit positions in seg[6:0] = {a, b, c, d, e, f, g}
    SEG_COORDS = {
        0: (14, 8, 46, 14),   # a (top)
        1: (46, 14, 52, 42),  # b (top-right)
        2: (46, 48, 52, 76),  # c (bottom-right)
        3: (14, 76, 46, 82),  # d (bottom)
        4: (8, 48, 14, 76),   # e (bottom-left)
        5: (8, 14, 14, 42),   # f (top-left)
        6: (14, 42, 46, 48),  # g (middle)
    }

    def __init__(self, master: tk.Widget, **kwargs) -> None:
        super().__init__(
            master,
            width=60,
            height=90,
            bg="#0f172a",
            highlightthickness=1,
            highlightbackground="#334155",
            **kwargs,
        )
        self.items: Dict[int, int] = {}
        for idx, coords in self.SEG_COORDS.items():
            self.items[idx] = self.create_rectangle(
                *coords, fill="#1e293b", outline=""
            )

    def set_pattern(self, pattern: str) -> None:
        clean = pattern.strip()
        if len(clean) != 7:
            clean = "0000000"
        for idx, bit in enumerate(clean):
            color = "#22c55e" if bit == "1" else "#1e293b"
            self.itemconfig(self.items[idx], fill=color)


class VendingMachineGUI:
    """Main Tkinter controller driving the Verilog simulation bridge."""

    STATUS_COLORS = {
        "info": ("#e0f2fe", "#0369a1"),
        "success": ("#dcfce7", "#15803d"),
        "warning": ("#fef3c7", "#b45309"),
        "error": ("#fee2e2", "#b91c1c"),
    }

    def __init__(self, root: tk.Tk) -> None:
        self.root = root
        if sys.platform == "darwin" and tk.TkVersion < 8.6:
            print(
                f"WARNING: Detected macOS system Tk {tk.TkVersion}. "
                "Apple's built-in Tk 8.5 can freeze or fail to accept clicks on modern macOS. "
                "Install Homebrew Python + Tk ('brew install python python-tk') and run with Homebrew python3.",
                file=sys.stderr,
            )

        self.root.title("Verilog Vending Machine")
        self.root.geometry("940x640")
        self.root.minsize(880, 600)
        self.root.configure(bg="#f8fafc")

        self.sim = VerilogVendingSimulator()
        self._build_ui()
        self._update_from_result(self.sim.reset(), log_trace=True)

        self.root.update_idletasks()
        self.root.lift()
        self.root.focus_force()
        self.root.attributes("-topmost", True)
        self.root.after(150, lambda: self.root.attributes("-topmost", False))

    def _build_ui(self) -> None:
        style = ttk.Style()
        style.theme_use("clam")

        header = tk.Frame(self.root, bg="#0f172a", padx=18, pady=12)
        header.pack(fill="x")
        tk.Label(
            header,
            text="Digital Vending Machine",
            font=("Segoe UI", 14, "bold"),
            fg="#f8fafc",
            bg="#0f172a",
        ).pack(anchor="w")
        tk.Label(
            header,
            text="Order Before It Runs Out",
            font=("Segoe UI", 9),
            fg="#94a3b8",
            bg="#0f172a",
        ).pack(anchor="w")

        # Status Banner
        self.status_frame = tk.Frame(self.root, bg="#e0f2fe", padx=14, pady=8)
        self.status_frame.pack(fill="x", padx=16, pady=(12, 6))
        self.status_label = tk.Label(
            self.status_frame,
            text="Initializing Verilog simulation...",
            font=("Segoe UI", 10, "bold"),
            bg="#e0f2fe",
            fg="#0369a1",
            anchor="w",
        )
        self.status_label.pack(fill="x")

        # Main 2-column content
        body = tk.Frame(self.root, bg="#f8fafc")
        body.pack(fill="both", expand=True, padx=16, pady=8)
        body.columnconfigure(0, weight=1)
        body.columnconfigure(1, weight=1)
        body.rowconfigure(0, weight=1)

        left = tk.Frame(body, bg="#f8fafc")
        left.grid(row=0, column=0, sticky="nsew", padx=(0, 8))

        right = tk.Frame(body, bg="#f8fafc")
        right.grid(row=0, column=1, sticky="nsew", padx=(8, 0))

        self._build_controls(left)
        self._build_telemetry(right)

    def _build_controls(self, parent: tk.Frame) -> None:
        # 1. Product Selector
        prod_box = tk.LabelFrame(
            parent,
            text=" 1. Product Selection (2-bit MUX) ",
            font=("Segoe UI", 10, "bold"),
            bg="#ffffff",
            fg="#0f172a",
            padx=12,
            pady=10,
        )
        prod_box.pack(fill="x", pady=(0, 10))

        self.product_buttons: Dict[int, tk.Button] = {}
        for idx, (code, label) in enumerate(PRODUCT_NAMES.items()):
            btn = tk.Button(
                prod_box,
                text=f"[{code:02b}] {label}",
                font=("Consolas", 10, "bold"),
                bg="#e2e8f0",
                fg="#0f172a",
                activebackground="#cbd5e1",
                relief="flat",
                pady=8,
                command=lambda c=code: self._on_select(c),
            )
            btn.grid(row=idx // 2, column=idx % 2, sticky="ew", padx=4, pady=4)
            self.product_buttons[code] = btn
        prod_box.columnconfigure(0, weight=1)
        prod_box.columnconfigure(1, weight=1)

        # 2. Virtual Coin Insertion
        coin_box = tk.LabelFrame(
            parent,
            text=" 2. Virtual Coin Insertion (Max Balance: $31) ",
            font=("Segoe UI", 10, "bold"),
            bg="#ffffff",
            fg="#0f172a",
            padx=12,
            pady=10,
        )
        coin_box.pack(fill="x", pady=(0, 10))

        for idx, val in enumerate((1, 5, 10)):
            tk.Button(
                coin_box,
                text=f"Insert ${val}",
                font=("Segoe UI", 10, "bold"),
                bg="#2563eb",
                fg="#ffffff",
                activebackground="#1d4ed8",
                relief="flat",
                pady=9,
                command=lambda v=val: self._on_coin(v),
            ).grid(row=0, column=idx, sticky="ew", padx=4, pady=4)
            coin_box.columnconfigure(idx, weight=1)

        tk.Button(
            coin_box,
            text="Test Invalid Coin ($2)",
            font=("Segoe UI", 9),
            bg="#f1f5f9",
            fg="#475569",
            relief="flat",
            pady=5,
            command=lambda: self._on_coin(2),
        ).grid(row=1, column=0, columnspan=3, sticky="ew", padx=4, pady=(4, 0))

        # 3. Transaction Controls
        act_box = tk.LabelFrame(
            parent,
            text=" 3. Transaction Controls ",
            font=("Segoe UI", 10, "bold"),
            bg="#ffffff",
            fg="#0f172a",
            padx=12,
            pady=10,
        )
        act_box.pack(fill="x", pady=(0, 10))

        tk.Button(
            act_box,
            text="Purchase Product (BUY)",
            font=("Segoe UI", 10, "bold"),
            bg="#16a34a",
            fg="#ffffff",
            activebackground="#15803d",
            relief="flat",
            pady=10,
            command=self._on_buy,
        ).pack(fill="x", pady=(0, 6))

        sub_row = tk.Frame(act_box, bg="#ffffff")
        sub_row.pack(fill="x")
        sub_row.columnconfigure(0, weight=1)
        sub_row.columnconfigure(1, weight=1)

        tk.Button(
            sub_row,
            text="Cancel & Refund",
            font=("Segoe UI", 10, "bold"),
            bg="#d97706",
            fg="#ffffff",
            activebackground="#b45309",
            relief="flat",
            pady=8,
            command=self._on_cancel,
        ).grid(row=0, column=0, sticky="ew", padx=(0, 4))

        tk.Button(
            sub_row,
            text="Hardware Reset (RST)",
            font=("Segoe UI", 10, "bold"),
            bg="#dc2626",
            fg="#ffffff",
            activebackground="#b91c1c",
            relief="flat",
            pady=8,
            command=self._on_reset,
        ).grid(row=0, column=1, sticky="ew", padx=(4, 0))

        # 4. FSM State Strip
        fsm_box = tk.LabelFrame(
            parent,
            text=" 4. Verilog FSM State (3-bit Encoding) ",
            font=("Segoe UI", 10, "bold"),
            bg="#ffffff",
            fg="#0f172a",
            padx=10,
            pady=10,
        )
        fsm_box.pack(fill="both", expand=True)

        self.state_badges: Dict[int, tk.Label] = {}
        for code, name in STATE_NAMES.items():
            lbl = tk.Label(
                fsm_box,
                text=f"{code:03b}: {name}",
                font=("Consolas", 9, "bold"),
                bg="#e2e8f0",
                fg="#475569",
                pady=6,
            )
            lbl.grid(row=code // 2, column=code % 2, sticky="ew", padx=3, pady=3)
            self.state_badges[code] = lbl
        fsm_box.columnconfigure(0, weight=1)
        fsm_box.columnconfigure(1, weight=1)

    def _build_telemetry(self, parent: tk.Frame) -> None:
        # Top Readout + 7-Segment Display
        disp_box = tk.LabelFrame(
            parent,
            text=" Verilog Hardware Readout & 7-Segment Balance ",
            font=("Segoe UI", 10, "bold"),
            bg="#ffffff",
            fg="#0f172a",
            padx=12,
            pady=10,
        )
        disp_box.pack(fill="x", pady=(0, 10))

        top_row = tk.Frame(disp_box, bg="#ffffff")
        top_row.pack(fill="x")

        seg_panel = tk.Frame(top_row, bg="#0f172a", padx=10, pady=8)
        seg_panel.pack(side="left", padx=(0, 14))
        tk.Label(
            seg_panel,
            text="BALANCE ($)",
            font=("Consolas", 8, "bold"),
            fg="#94a3b8",
            bg="#0f172a",
        ).pack()
        seg_digits = tk.Frame(seg_panel, bg="#0f172a")
        seg_digits.pack(pady=(4, 0))
        self.seg_tens = SevenSegmentWidget(seg_digits)
        self.seg_tens.pack(side="left", padx=3)
        self.seg_ones = SevenSegmentWidget(seg_digits)
        self.seg_ones.pack(side="left", padx=3)

        metrics = tk.Frame(top_row, bg="#ffffff")
        metrics.pack(side="left", fill="both", expand=True)

        self.metric_vars: Dict[str, tk.StringVar] = {
            "state": tk.StringVar(value="IDLE (000)"),
            "product": tk.StringVar(value="Chips ($2)"),
            "balance": tk.StringVar(value="$0"),
            "change": tk.StringVar(value="$0"),
            "refund": tk.StringVar(value="$0"),
            "tx_count": tk.StringVar(value="0"),
        }

        rows = [
            ("FSM State:", "state"),
            ("Selected Item:", "product"),
            ("Balance:", "balance"),
            ("Change Returned:", "change"),
            ("Refund Returned:", "refund"),
            ("Purchases Count:", "tx_count"),
        ]
        for r, (label_text, key) in enumerate(rows):
            tk.Label(
                metrics,
                text=label_text,
                font=("Segoe UI", 9, "bold"),
                bg="#ffffff",
                fg="#475569",
                anchor="w",
            ).grid(row=r, column=0, sticky="w", pady=2)
            tk.Label(
                metrics,
                textvariable=self.metric_vars[key],
                font=("Consolas", 10, "bold"),
                bg="#ffffff",
                fg="#0f172a",
                anchor="e",
            ).grid(row=r, column=1, sticky="e", padx=(10, 0), pady=2)
        metrics.columnconfigure(1, weight=1)

        # Bottom Verilog Signal Trace Log
        log_box = tk.LabelFrame(
            parent,
            text=" Verilog VVP Simulation Trace ",
            font=("Segoe UI", 10, "bold"),
            bg="#ffffff",
            fg="#0f172a",
            padx=10,
            pady=10,
        )
        log_box.pack(fill="both", expand=True)

        self.trace_text = tk.Text(
            log_box,
            font=("Consolas", 8),
            bg="#0f172a",
            fg="#e2e8f0",
            relief="flat",
            state="disabled",
            wrap="none",
        )
        scroll_y = ttk.Scrollbar(log_box, orient="vertical", command=self.trace_text.yview)
        self.trace_text.configure(yscrollcommand=scroll_y.set)
        self.trace_text.pack(side="left", fill="both", expand=True)
        scroll_y.pack(side="right", fill="y")

    def _update_from_result(self, res: ActionResult, log_trace: bool = True) -> None:
        snap = res.latest

        bg, fg = self.STATUS_COLORS.get(res.event_status, self.STATUS_COLORS["info"])
        self.status_frame.configure(bg=bg)
        self.status_label.configure(text=res.event_message, bg=bg, fg=fg)

        self.seg_tens.set_pattern(snap.seg_tens)
        self.seg_ones.set_pattern(snap.seg_ones)

        self.metric_vars["state"].set(f"{snap.state_name} ({snap.state_code:03b})")
        self.metric_vars["product"].set(snap.product_name)
        self.metric_vars["balance"].set(f"${snap.balance}")
        self.metric_vars["change"].set(
            f"${snap.change_out}" if snap.change_valid else "$0"
        )
        self.metric_vars["refund"].set(
            f"${snap.refund_out}" if snap.refund_valid else "$0"
        )
        self.metric_vars["tx_count"].set(str(snap.tx_count))

        for code, btn in self.product_buttons.items():
            if code == snap.active_product:
                btn.configure(bg="#0284c7", fg="#ffffff")
            else:
                btn.configure(bg="#e2e8f0", fg="#0f172a")

        for code, lbl in self.state_badges.items():
            if code == snap.state_code:
                lbl.configure(bg="#16a34a", fg="#ffffff")
            else:
                lbl.configure(bg="#e2e8f0", fg="#475569")

        if log_trace:
            self.trace_text.configure(state="normal")
            for s in res.step_trace:
                line = (
                    f"C{s.cycle:03d} | {s.state_name:<8} | PROD={s.active_product:02b}(${s.price}) "
                    f"| BAL=${s.balance:<2} | DISP={int(s.dispense)} "
                    f"| CHG=${s.change_out:<2} | REF=${s.refund_out:<2} "
                    f"| TX={s.tx_count}\n"
                )
                self.trace_text.insert("end", line)
            self.trace_text.see("end")
            self.trace_text.configure(state="disabled")

    def _on_select(self, code: int) -> None:
        self._update_from_result(self.sim.select_product(code))

    def _on_coin(self, value: int) -> None:
        self._update_from_result(self.sim.insert_coin(value))

    def _on_buy(self) -> None:
        self._update_from_result(self.sim.buy())

    def _on_cancel(self) -> None:
        self._update_from_result(self.sim.cancel())

    def _on_reset(self) -> None:
        self.trace_text.configure(state="normal")
        self.trace_text.delete("1.0", "end")
        self.trace_text.configure(state="disabled")
        self._update_from_result(self.sim.reset())


def main() -> None:
    root = tk.Tk()
    VendingMachineGUI(root)
    root.mainloop()


if __name__ == "__main__":
    main()
