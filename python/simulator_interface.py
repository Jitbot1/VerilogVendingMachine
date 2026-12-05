
from __future__ import annotations

from dataclasses import dataclass
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
from typing import Dict, List, Optional


STATE_NAMES: Dict[int, str] = {
    0: "IDLE",
    1: "SELECT",
    2: "PAYMENT",
    3: "VERIFY",
    4: "DISPENSE",
    5: "CHANGE",
    6: "REFUND",
    7: "COMPLETE",
}

PRODUCT_NAMES: Dict[int, str] = {
    0: "Chips ($2)",
    1: "Soda ($3)",
    2: "Candy ($1)",
    3: "Cookies ($4)",
}


@dataclass
class HardwareSnapshot:
    cycle: int
    state_code: int
    state_name: str
    active_product: int
    product_name: str
    price: int
    balance: int
    sufficient_funds: bool
    dispense: bool
    change_out: int
    change_valid: bool
    refund_out: int
    refund_valid: bool
    insufficient_err: bool
    overflow_err: bool
    invalid_coin: bool
    tx_complete: bool
    tx_success: bool
    tx_cancelled: bool
    tx_count: int
    seg_tens: str
    seg_ones: str


@dataclass
class ActionResult:
    latest: HardwareSnapshot
    step_trace: List[HardwareSnapshot]
    visited_states: List[str]
    event_message: str
    event_status: str  # "info" | "success" | "error" | "warning"


class VerilogVendingSimulator:
    """Manages compilation and execution of the Verilog vending machine DUT."""

    _LINE_RE = re.compile(
        r"CYCLE=(\d+)\s+"
        r"STATE=(\d+)\s+"
        r"PRODUCT=(\d+)\s+"
        r"PRICE=(\d+)\s+"
        r"BALANCE=(\d+)\s+"
        r"SUFF=(\d+)\s+"
        r"DISPENSE=(\d+)\s+"
        r"CHANGE=(\d+)\s+"
        r"CHANGE_VALID=(\d+)\s+"
        r"REFUND=(\d+)\s+"
        r"REFUND_VALID=(\d+)\s+"
        r"INSUFF_ERR=(\d+)\s+"
        r"OVERFLOW_ERR=(\d+)\s+"
        r"INVALID_COIN=(\d+)\s+"
        r"TX_COMPLETE=(\d+)\s+"
        r"TX_SUCCESS=(\d+)\s+"
        r"TX_CANCELLED=(\d+)\s+"
        r"TX_COUNT=(\d+)\s+"
        r"SEG_TENS=([01xzXZ]{7})\s+"
        r"SEG_ONES=([01xzXZ]{7})"
    )

    def __init__(self, project_root: Optional[Path] = None) -> None:
        self.project_root = (
            Path(project_root).resolve()
            if project_root
            else Path(__file__).resolve().parent.parent
        )
        self.rtl_dir = self.project_root / "rtl"
        self.tb_dir = self.project_root / "testbench"
        self.sim_dir = self.project_root / "simulation"
        self.sim_dir.mkdir(parents=True, exist_ok=True)
        self.vvp_path = self.sim_dir / "vending_cli.vvp"

        self.rtl_files = [
            self.rtl_dir / "product_selector.v",
            self.rtl_dir / "coin_register.v",
            self.rtl_dir / "price_comparator.v",
            self.rtl_dir / "change_calculator.v",
            self.rtl_dir / "seven_segment_decoder.v",
            self.rtl_dir / "vending_fsm.v",
            self.rtl_dir / "vending_machine_top.v",
            self.tb_dir / "vending_cli_runner.v",
        ]

        self._vectors: List[tuple[int, int, int, int, int, int, int]] = []
        self.compile_simulation()
        self.reset()

    def compile_simulation(self, force: bool = False) -> None:
        """Compile Verilog RTL + CLI runner into a VVP executable via iverilog."""
        if not shutil.which("iverilog") or not shutil.which("vvp"):
            raise RuntimeError(
                "Icarus Verilog (iverilog / vvp) was not found on PATH. "
                "Please install iverilog before running the simulator."
            )

        for src in self.rtl_files:
            if not src.exists():
                raise FileNotFoundError(f"Missing Verilog source file: {src}")

        needs_compile = force or not self.vvp_path.exists()
        if not needs_compile:
            vvp_mtime = self.vvp_path.stat().st_mtime
            needs_compile = any(src.stat().st_mtime > vvp_mtime for src in self.rtl_files)

        if needs_compile:
            cmd = [
                "iverilog",
                "-Wall",
                "-g2005",
                "-o",
                str(self.vvp_path),
                *[str(p) for p in self.rtl_files],
            ]
            proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
            if proc.returncode != 0:
                raise RuntimeError(
                    f"Verilog compilation failed:\n{proc.stderr or proc.stdout}"
                )

    def _run_vectors(self) -> List[HardwareSnapshot]:
        """Write stimulus vector log to a temp file and execute `vvp`."""
        with tempfile.NamedTemporaryFile(
            mode="w", suffix=".stim", delete=False, encoding="utf-8"
        ) as tmp:
            stim_file = Path(tmp.name)
            for vec in self._vectors:
                tmp.write(f"{vec[0]} {vec[1]} {vec[2]} {vec[3]} {vec[4]} {vec[5]} {vec[6]}\n")

        try:
            cmd = ["vvp", str(self.vvp_path), f"+STIM_FILE={stim_file}"]
            proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
            if proc.returncode != 0:
                self.compile_simulation(force=True)
                proc = subprocess.run(cmd, capture_output=True, text=True, check=False)
            if proc.returncode != 0:
                raise RuntimeError(
                    f"VVP simulation error:\n{proc.stderr or proc.stdout}"
                )
        finally:
            stim_file.unlink(missing_ok=True)

        snapshots: List[HardwareSnapshot] = []
        for line in proc.stdout.splitlines():
            match = self._LINE_RE.search(line.strip())
            if not match:
                continue
            state_code = int(match.group(2))
            prod_code = int(match.group(3))
            snapshots.append(
                HardwareSnapshot(
                    cycle=int(match.group(1)),
                    state_code=state_code,
                    state_name=STATE_NAMES.get(state_code, f"UNKNOWN({state_code})"),
                    active_product=prod_code,
                    product_name=PRODUCT_NAMES.get(prod_code, f"Product {prod_code}"),
                    price=int(match.group(4)),
                    balance=int(match.group(5)),
                    sufficient_funds=bool(int(match.group(6))),
                    dispense=bool(int(match.group(7))),
                    change_out=int(match.group(8)),
                    change_valid=bool(int(match.group(9))),
                    refund_out=int(match.group(10)),
                    refund_valid=bool(int(match.group(11))),
                    insufficient_err=bool(int(match.group(12))),
                    overflow_err=bool(int(match.group(13))),
                    invalid_coin=bool(int(match.group(14))),
                    tx_complete=bool(int(match.group(15))),
                    tx_success=bool(int(match.group(16))),
                    tx_cancelled=bool(int(match.group(17))),
                    tx_count=int(match.group(18)),
                    seg_tens=match.group(19),
                    seg_ones=match.group(20),
                )
            )

        if not snapshots:
            raise RuntimeError(
                f"No hardware output parsed from vvp. Raw output:\n{proc.stdout}"
            )
        return snapshots

    def _apply_steps(self, new_vectors: List[tuple[int, int, int, int, int, int, int]]) -> List[HardwareSnapshot]:
        self._vectors.extend(new_vectors)
        all_snaps = self._run_vectors()
        return all_snaps[-len(new_vectors) :]

    def reset(self) -> ActionResult:
        """Reset stimulus history and assert synchronous rst=1 then rst=0 in Verilog."""
        self._vectors = [
            (1, 0, 0, 0, 0, 0, 0),
            (0, 0, 0, 0, 0, 0, 0),
        ]
        snaps = self._run_vectors()
        latest = snaps[-1]
        return ActionResult(
            latest=latest,
            step_trace=snaps,
            visited_states=[s.state_name for s in snaps],
            event_message="Hardware reset complete. FSM is in IDLE.",
            event_status="info",
        )

    def select_product(self, product_code: int) -> ActionResult:
        """Pulse select_btn=1 with product_sel=product_code for 1 clock cycle."""
        trace = self._apply_steps([(0, 1, product_code, 0, 0, 0, 0)])
        latest = trace[-1]
        return ActionResult(
            latest=latest,
            step_trace=trace,
            visited_states=[s.state_name for s in trace],
            event_message=(
                f"Selected {latest.product_name} (Price: ${latest.price}) in Verilog."
            ),
            event_status="info",
        )

    def insert_coin(self, coin_value: int) -> ActionResult:
        """Pulse coin_insert=1 with coin_value for 1 clock cycle."""
        trace = self._apply_steps([(0, 0, 0, 1, coin_value, 0, 0)])
        latest = trace[-1]

        if latest.invalid_coin:
            msg = f"Hardware rejected invalid coin (${coin_value}). Balance remains ${latest.balance}."
            status = "error"
        elif latest.overflow_err:
            msg = f"Hardware overflow guard blocked +${coin_value} (max $31). Balance remains ${latest.balance}."
            status = "warning"
        else:
            msg = f"Inserted ${coin_value}. Accumulated balance: ${latest.balance}."
            status = "info"

        return ActionResult(
            latest=latest,
            step_trace=trace,
            visited_states=[s.state_name for s in trace],
            event_message=msg,
            event_status=status,
        )

    def buy(self) -> ActionResult:
        """
        Pulse buy_btn=1 and advance 4 clock cycles so Verilog completes
        VERIFY -> DISPENSE -> CHANGE -> COMPLETE -> IDLE (or VERIFY -> PAYMENT).
        """
        trace = self._apply_steps(
            [
                (0, 0, 0, 0, 0, 1, 0),
                (0, 0, 0, 0, 0, 0, 0),
                (0, 0, 0, 0, 0, 0, 0),
                (0, 0, 0, 0, 0, 0, 0),
                (0, 0, 0, 0, 0, 0, 0),
            ]
        )
        latest = trace[-1]
        visited = [s.state_name for s in trace]

        dispensed = any(s.dispense for s in trace)
        insuff = any(s.insufficient_err for s in trace)

        if dispensed:
            msg = (
                f"Purchase authorized! Dispensed {latest.product_name}. "
                f"Change returned: ${latest.change_out}."
            )
            status = "success"
        elif insuff:
            msg = (
                f"Purchase rejected (insufficient funds: ${latest.balance} < ${latest.price}). "
                "Insert more coins or cancel."
            )
            status = "error"
        else:
            msg = f"Purchase processed. Current state: {latest.state_name}."
            status = "info"

        return ActionResult(
            latest=latest,
            step_trace=trace,
            visited_states=visited,
            event_message=msg,
            event_status=status,
        )

    def cancel(self) -> ActionResult:
        """
        Pulse cancel_btn=1 and advance 2 clock cycles so Verilog completes
        REFUND -> COMPLETE -> IDLE.
        """
        trace = self._apply_steps(
            [
                (0, 0, 0, 0, 0, 0, 1),
                (0, 0, 0, 0, 0, 0, 0),
                (0, 0, 0, 0, 0, 0, 0),
            ]
        )
        latest = trace[-1]
        visited = [s.state_name for s in trace]

        if any(s.refund_valid for s in trace):
            msg = f"Transaction cancelled. Refunded ${latest.refund_out}."
            status = "warning"
        else:
            msg = "Machine is IDLE (no active balance to refund)."
            status = "info"

        return ActionResult(
            latest=latest,
            step_trace=trace,
            visited_states=visited,
            event_message=msg,
            event_status=status,
        )
