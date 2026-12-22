#!/usr/bin/env python3
"""Generate official CoolProp INCOMP secondary fluid property tables (Water, MEG, MPG).

Outputs:
  * data/verified/secondary_fluids_coolprop_v1.json

Rules (AGENTS.md §2.1, §2.6):
  * Never touch sources/originals/ or data/golden/.
  * Zero invented, extrapolated, or interpolated values.
  * Every fluid property must be strictly positive and finite (zero NaN/Inf).
  * Validate monotonic freeze-point decrease with increasing glycol concentration.
"""
from __future__ import annotations

import json
import math
import pathlib
from typing import Any

import CoolProp
import CoolProp.CoolProp as CP

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_PATH = ROOT / "data" / "verified" / "secondary_fluids_coolprop_v1.json"

P_REF_PA = 101_325.0
T_UPPER_CAP_K = 313.15  # 40.0 °C
STEP_K = 5.0

FLUID_SPECS: list[tuple[str, str, float]] = [
    ("water", "Water", 0.0),
    ("meg", "INCOMP::MEG[0.20]", 0.20),
    ("meg", "INCOMP::MEG[0.30]", 0.30),
    ("meg", "INCOMP::MEG[0.40]", 0.40),
    ("meg", "INCOMP::MEG[0.50]", 0.50),
    ("mpg", "INCOMP::MPG[0.20]", 0.20),
    ("mpg", "INCOMP::MPG[0.30]", 0.30),
    ("mpg", "INCOMP::MPG[0.40]", 0.40),
    ("mpg", "INCOMP::MPG[0.50]", 0.50),
]


def require_pos_finite(v: float, label: str) -> float:
    f = float(v)
    if not math.isfinite(f) or f <= 0.0:
        raise RuntimeError(f"Non-positive or non-finite value for {label}: {v}")
    return f


def build_fluid(kind: str, fluid_str: str, conc: float) -> dict[str, Any]:
    if kind == "water":
        t_freeze = 273.15  # Standard freezing point of pure water at 101325 Pa
        t_min_valid = float(CP.PropsSI("Tmin", fluid_str))
        t_max_valid = float(CP.PropsSI("Tmax", fluid_str))
        # Ensure we use the freezing point of water as lower bound (Ttriple ~ 273.16 K)
        t_freeze = max(t_freeze, t_min_valid)
    else:
        t_freeze = float(CP.PropsSI("T_freeze", "P", P_REF_PA, "Q", 0, fluid_str))
        t_min_valid = float(CP.PropsSI("Tmin", fluid_str))
        t_max_valid = float(CP.PropsSI("Tmax", fluid_str))

    if not (math.isfinite(t_freeze) and math.isfinite(t_min_valid) and math.isfinite(t_max_valid)):
        raise RuntimeError(f"Non-finite bounds for {fluid_str}: Tfreeze={t_freeze}, Tmin={t_min_valid}, Tmax={t_max_valid}")

    t_start = max(t_freeze + 2.0, t_min_valid)
    t_end = min(T_UPPER_CAP_K, t_max_valid)
    if t_end <= t_start:
        raise RuntimeError(f"Invalid temperature range for {fluid_str}: {t_start}..{t_end}")

    points: list[dict[str, float]] = []
    t = t_start
    while t <= t_end + 1e-9:
        t_cur = min(t, t_end)
        rho = require_pos_finite(CP.PropsSI("D", "T", t_cur, "P", P_REF_PA, fluid_str), f"{fluid_str}@{t_cur}.D")
        cp = require_pos_finite(CP.PropsSI("C", "T", t_cur, "P", P_REF_PA, fluid_str), f"{fluid_str}@{t_cur}.C")
        mu = require_pos_finite(CP.PropsSI("V", "T", t_cur, "P", P_REF_PA, fluid_str), f"{fluid_str}@{t_cur}.V")
        k = require_pos_finite(CP.PropsSI("L", "T", t_cur, "P", P_REF_PA, fluid_str), f"{fluid_str}@{t_cur}.L")

        points.append({
            "T_K": round(t_cur, 6),
            "density_kg_m3": rho,
            "cp_J_kgK": cp,
            "viscosity_Pa_s": mu,
            "conductivity_W_mK": k,
        })
        t += STEP_K

    if len(points) < 5:
        raise RuntimeError(f"Too few grid points ({len(points)}) for {fluid_str}")

    return {
        "fluid_kind": kind,
        "coolprop_fluid_string": fluid_str,
        "concentration_mass_fraction": conc,
        "reference_pressure_Pa": P_REF_PA,
        "t_freeze_K": t_freeze,
        "t_min_valid_K": t_min_valid,
        "t_max_valid_K": t_max_valid,
        "grid_step_K": STEP_K,
        "point_count": len(points),
        "points": points,
    }


def main() -> None:
    cp_ver = str(CP.get_global_param_string("version"))
    fluids: list[dict[str, Any]] = []
    for kind, fstr, conc in FLUID_SPECS:
        fluids.append(build_fluid(kind, fstr, conc))

    # Strict validation: monotonic freeze-point decrease with increasing concentration
    water_tf = next(f["t_freeze_K"] for f in fluids if f["fluid_kind"] == "water")
    for gkind in ("meg", "mpg"):
        group = sorted(
            [f for f in fluids if f["fluid_kind"] == gkind],
            key=lambda x: x["concentration_mass_fraction"],
        )
        prev_tf = water_tf
        for f in group:
            tf = f["t_freeze_K"]
            if tf >= prev_tf:
                raise RuntimeError(
                    f"Non-monotonic freeze point for {f['coolprop_fluid_string']}: {tf} K >= {prev_tf} K"
                )
            prev_tf = tf

    payload: dict[str, Any] = {
        "schemaVersion": "1.0",
        "status": "verified_coolprop_reference",
        "coolprop_version": cp_ver,
        "backend": "INCOMP",
        "reference_pressure_Pa": P_REF_PA,
        "units": {
            "T_K": "K",
            "density_kg_m3": "kg/m3",
            "cp_J_kgK": "J/(kg*K)",
            "viscosity_Pa_s": "Pa*s",
            "conductivity_W_mK": "W/(m*K)",
        },
        "total_fluids": len(fluids),
        "total_points": sum(f["point_count"] for f in fluids),
        "fluids": fluids,
    }

    OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
    OUT_PATH.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(
        f"CoolProp {cp_ver} INCOMP OK: {payload['total_fluids']} fluids, "
        f"{payload['total_points']} points -> {OUT_PATH}"
    )


if __name__ == "__main__":
    main()
