#!/usr/bin/env python3
"""Generate official CoolProp HEOS saturation tables and cycle reference cases for all 9 v1 refrigerants.

Outputs:
  * data/verified/thermo_saturation_tables_v1.json
  * data/verified/thermo_cycle_reference_cases.json
"""
from __future__ import annotations

import json
import math
import pathlib
from typing import Any

import CoolProp
import CoolProp.CoolProp as CP

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT_DIR = ROOT / "data" / "verified"

REFRIGERANTS_V1: list[tuple[str, str, bool]] = [
    ("R404A", "R404A.mix", False),
    ("R134a", "R134a", True),
    ("R507", "R507A", False),
    ("R448A", "R448A.mix", False),
    ("R449A", "R449A.mix", False),
    ("R32", "R32", True),
    ("R410A", "R410A", False),
    ("R290", "R290", True),
    ("R717", "R717", True),
]


def finite_or_none(fn) -> float | None:
    try:
        v = float(fn())
        return v if math.isfinite(v) else None
    except Exception:
        return None


def require_finite(v: float, label: str) -> float:
    f = float(v)
    if not math.isfinite(f):
        raise RuntimeError(f"Non-finite value for {label}: {v}")
    return f


def update_bubble_at_temperature(
    st: CoolProp.AbstractState, t_cur: float, p_low_hint: float, p_crit: float
) -> None:
    # Try exact t_cur first; if CoolProp's HEOS solver_rho_Tp hits a local singular guess,
    # try +/-0.05 K (actual converged st.T() is always recorded, never faked).
    for dt in (0.0, 0.05, -0.05):
        try:
            st.update(CoolProp.QT_INPUTS, 0.0, t_cur + dt)
            return
        except ValueError:
            pass
    # Fallback: bisect on PQ_INPUTS(P, 0.0)
    lo = max(100.0, p_low_hint * 0.99)
    hi = p_crit * 0.9999
    for _ in range(60):
        mid = 0.5 * (lo + hi)
        try:
            st.update(CoolProp.PQ_INPUTS, mid, 0.0)
        except ValueError:
            lo = mid * 1.001
            continue
        t_val = st.T()
        if abs(t_val - t_cur) <= 1e-6:
            return
        if t_val < t_cur:
            lo = mid
        else:
            hi = mid
    st.update(CoolProp.PQ_INPUTS, 0.5 * (lo + hi), 0.0)
    if abs(st.T() - t_cur) > 0.1:
        raise ValueError(f"PQ bisection failed to converge near T={t_cur} K (got {st.T()} K)")


def build_saturation_tables() -> dict[str, Any]:
    cp_ver = str(CP.get_global_param_string("version"))
    fluids_out: list[dict[str, Any]] = []

    for code, cp_name, is_pure in REFRIGERANTS_V1:
        st = CoolProp.AbstractState("HEOS", cp_name)
        t_triple = require_finite(st.Ttriple(), f"{code}.Ttriple")
        t_crit = require_finite(st.T_critical(), f"{code}.Tcrit")
        p_crit = require_finite(st.p_critical(), f"{code}.Pcrit")
        molar_mass = require_finite(st.molar_mass(), f"{code}.molar_mass")

        t_start = max(t_triple + 2.0, 213.15)  # max(T_triple + 2K, -60°C)
        t_end = t_crit - 2.0
        if t_end <= t_start:
            raise RuntimeError(f"Invalid saturation range for {code}: {t_start}..{t_end}")

        rows: list[dict[str, Any]] = []
        skipped_t: list[float] = []
        prev_p = 0.0
        t = t_start
        while t <= t_end + 1e-9:
            t_cur = min(t, t_end)
            try:
                # Saturated liquid (bubble) at T = t_cur
                update_bubble_at_temperature(st, t_cur, prev_p if prev_p > 0 else 1000.0, p_crit)
                p_abs = require_finite(st.p(), f"{code}@{t_cur}.p")
                t_bub = require_finite(st.T(), f"{code}@{t_cur}.T_bub")
                h_liq = require_finite(st.hmass(), f"{code}@{t_cur}.h_liq")
                s_liq = require_finite(st.smass(), f"{code}@{t_cur}.s_liq")
                rho_liq = require_finite(st.rhomass(), f"{code}@{t_cur}.rho_liq")
                cp_liq = finite_or_none(st.cpmass)
                mu_liq = finite_or_none(st.viscosity)
                k_liq = finite_or_none(st.conductivity)

                # Saturated vapor (dew) at the same P_abs
                st.update(CoolProp.PQ_INPUTS, p_abs, 1.0)
                t_dew = require_finite(st.T(), f"{code}@{t_cur}.T_dew")
                h_vap = require_finite(st.hmass(), f"{code}@{t_cur}.h_vap")
                s_vap = require_finite(st.smass(), f"{code}@{t_cur}.s_vap")
                rho_vap = require_finite(st.rhomass(), f"{code}@{t_cur}.rho_vap")
                cp_vap = finite_or_none(st.cpmass)
                mu_vap = finite_or_none(st.viscosity)
                k_vap = finite_or_none(st.conductivity)
            except ValueError:
                skipped_t.append(t_cur)
                t += 2.0
                continue

            if p_abs <= prev_p:
                raise RuntimeError(f"Non-monotonic P(T) for {code} at T={t_cur}: {p_abs} <= {prev_p}")
            prev_p = p_abs

            glide = 0.0 if is_pure else (t_dew - t_bub)
            if glide < -1e-6:
                raise RuntimeError(f"Negative glide for {code} at T={t_cur}: {glide}")
            if glide < 0.0:
                glide = 0.0

            rows.append({
                "P_abs_Pa": p_abs,
                "T_bubble_K": t_bub,
                "T_dew_K": t_bub if is_pure else t_dew,
                "glide_K": glide,
                "h_liq": h_liq,
                "h_vap": h_vap,
                "s_liq": s_liq,
                "s_vap": s_vap,
                "rho_liq": rho_liq,
                "rho_vap": rho_vap,
                "cp_liq": cp_liq,
                "cp_vap": cp_vap,
                "mu_liq": mu_liq,
                "mu_vap": mu_vap,
                "k_liq": k_liq,
                "k_vap": k_vap,
            })
            t += 2.0

        # Validate pure vs zeotropic glide expectations
        if is_pure and any(r["glide_K"] != 0.0 for r in rows):
            raise RuntimeError(f"Pure fluid {code} had non-zero glide")
        if code in {"R448A", "R449A"} and not all(r["glide_K"] > 0.0 for r in rows):
            raise RuntimeError(f"Zeotropic {code} had zero glide")

        if len(rows) < 40:
            raise RuntimeError(f"Too few converged points ({len(rows)}) for {code}")

        fluids_out.append({
            "refrigerant_code": code,
            "coolprop_fluid_name": cp_name,
            "backend": "HEOS",
            "is_pure": is_pure,
            "T_triple_K": t_triple,
            "T_crit_K": t_crit,
            "P_crit_Pa": p_crit,
            "molar_mass_kg_mol": molar_mass,
            "grid_step_K": 2.0,
            "skipped_near_critical_T_K": skipped_t,
            "point_count": len(rows),
            "points": rows,
        })

    return {
        "schemaVersion": "1.0",
        "status": "verified_coolprop_reference",
        "coolprop_version": cp_ver,
        "backend": "HEOS",
        "units": {
            "P_abs_Pa": "Pa",
            "T_K": "K",
            "h": "J/kg",
            "s": "J/(kg*K)",
            "rho": "kg/m3",
            "cp": "J/(kg*K)",
            "mu": "Pa*s",
            "k": "W/(m*K)",
            "molar_mass": "kg/mol",
        },
        "refrigerants": fluids_out,
    }


def eval_cycle_case(
    code: str,
    cp_name: str,
    case_id: str,
    ref_type: str,
    t0_c: float,
    tc_c: float,
    sh_k: float,
    sc_k: float,
) -> dict[str, Any]:
    def fresh_state() -> CoolProp.AbstractState:
        return CoolProp.AbstractState("HEOS", cp_name)

    q_ref = 1.0 if ref_type == "dew" else 0.0
    t0_k = t0_c + 273.15
    tc_k = tc_c + 273.15

    # Evaporating saturation
    st = fresh_state()
    st.update(CoolProp.QT_INPUTS, q_ref, t0_k)
    p_evap = require_finite(st.p(), f"{code}.{case_id}.p_evap")
    st = fresh_state()
    st.update(CoolProp.PQ_INPUTS, p_evap, 0.0)
    t_evap_bub = require_finite(st.T(), f"{code}.{case_id}.t_evap_bub")
    st = fresh_state()
    st.update(CoolProp.PQ_INPUTS, p_evap, 1.0)
    t_evap_dew = require_finite(st.T(), f"{code}.{case_id}.t_evap_dew")

    # Condensing saturation
    st = fresh_state()
    st.update(CoolProp.QT_INPUTS, q_ref, tc_k)
    p_cond = require_finite(st.p(), f"{code}.{case_id}.p_cond")
    st = fresh_state()
    st.update(CoolProp.PQ_INPUTS, p_cond, 0.0)
    t_cond_bub = require_finite(st.T(), f"{code}.{case_id}.t_cond_bub")
    st = fresh_state()
    st.update(CoolProp.PQ_INPUTS, p_cond, 1.0)
    t_cond_dew = require_finite(st.T(), f"{code}.{case_id}.t_cond_dew")

    # State 1: compressor suction (T1 = T_evap_dew + SH)
    st = fresh_state()
    t1 = t_evap_dew + sh_k
    if sh_k > 0.0:
        st.update(CoolProp.PT_INPUTS, p_evap, t1)
    else:
        st.update(CoolProp.PQ_INPUTS, p_evap, 1.0)
    h1 = require_finite(st.hmass(), f"{code}.{case_id}.h1")
    s1 = require_finite(st.smass(), f"{code}.{case_id}.s1")
    rho1 = require_finite(st.rhomass(), f"{code}.{case_id}.rho1")

    # State 2s: isentropic discharge
    st = fresh_state()
    st.update(CoolProp.PSmass_INPUTS, p_cond, s1)
    t2s = require_finite(st.T(), f"{code}.{case_id}.t2s")
    h2s = require_finite(st.hmass(), f"{code}.{case_id}.h2s")
    s2s = require_finite(st.smass(), f"{code}.{case_id}.s2s")
    rho2s = require_finite(st.rhomass(), f"{code}.{case_id}.rho2s")

    # State 3: condenser outlet (T3 = T_cond_bubble - SC)
    st = fresh_state()
    t3 = t_cond_bub - sc_k
    if sc_k > 0.0:
        st.update(CoolProp.PT_INPUTS, p_cond, t3)
    else:
        st.update(CoolProp.PQ_INPUTS, p_cond, 0.0)
    h3 = require_finite(st.hmass(), f"{code}.{case_id}.h3")
    s3 = require_finite(st.smass(), f"{code}.{case_id}.s3")
    rho3 = require_finite(st.rhomass(), f"{code}.{case_id}.rho3")

    # State 4: evaporator inlet (isenthalpic expansion h4 = h3)
    st = fresh_state()
    h4 = h3
    st.update(CoolProp.HmassP_INPUTS, h4, p_evap)
    t4 = require_finite(st.T(), f"{code}.{case_id}.t4")
    s4 = require_finite(st.smass(), f"{code}.{case_id}.s4")
    q4 = require_finite(st.Q(), f"{code}.{case_id}.q4")

    q0 = h1 - h4
    ls = h2s - h1
    qk = h2s - h3
    if q0 <= 0.0 or ls <= 0.0 or qk <= 0.0:
        raise RuntimeError(f"Non-positive cycle energetics for {code}.{case_id}: q0={q0}, ls={ls}, qk={qk}")

    return {
        "case_id": case_id,
        "refrigerant_code": code,
        "coolprop_fluid_name": cp_name,
        "reference_type": ref_type,
        "inputs": {
            "T0_C": t0_c,
            "Tc_C": tc_c,
            "SH_K": sh_k,
            "SC_K": sc_k,
        },
        "P_evap_Pa": p_evap,
        "P_cond_Pa": p_cond,
        "T_evap_bubble_K": t_evap_bub,
        "T_evap_dew_K": t_evap_dew,
        "T_cond_bubble_K": t_cond_bub,
        "T_cond_dew_K": t_cond_dew,
        "evap_glide_K": max(0.0, t_evap_dew - t_evap_bub),
        "cond_glide_K": max(0.0, t_cond_dew - t_cond_bub),
        "state_1": {"P_Pa": p_evap, "T_K": t1, "h_J_kg": h1, "s_J_kgK": s1, "rho_kg_m3": rho1},
        "state_2s": {"P_Pa": p_cond, "T_K": t2s, "h_J_kg": h2s, "s_J_kgK": s2s, "rho_kg_m3": rho2s},
        "state_3": {"P_Pa": p_cond, "T_K": t3, "h_J_kg": h3, "s_J_kgK": s3, "rho_kg_m3": rho3},
        "state_4": {"P_Pa": p_evap, "T_K": t4, "h_J_kg": h4, "s_J_kgK": s4, "Q": q4},
        "q0_J_kg": q0,
        "ls_J_kg": ls,
        "qk_J_kg": qk,
        "COP_theo": q0 / ls,
    }


def build_cycle_reference_cases() -> dict[str, Any]:
    cp_ver = str(CP.get_global_param_string("version"))
    cases: list[dict[str, Any]] = []

    for code, cp_name, _ in REFRIGERANTS_V1:
        cases.append(eval_cycle_case(code, cp_name, "Case_A_EN12900_MT", "dew", -10.0, 45.0, 10.0, 0.0))
        cases.append(eval_cycle_case(code, cp_name, "Case_B_LT", "dew", -30.0, 40.0, 10.0, 5.0))
        if code in {"R448A", "R449A", "R404A"}:
            cases.append(eval_cycle_case(code, cp_name, "Case_C_BubbleRef", "bubble", -10.0, 45.0, 10.0, 3.0))

    return {
        "schemaVersion": "1.0",
        "status": "verified_coolprop_reference",
        "coolprop_version": cp_ver,
        "backend": "HEOS",
        "total_cases": len(cases),
        "cases": cases,
    }


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sat = build_saturation_tables()
    (OUT_DIR / "thermo_saturation_tables_v1.json").write_text(
        json.dumps(sat, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    cyc = build_cycle_reference_cases()
    (OUT_DIR / "thermo_cycle_reference_cases.json").write_text(
        json.dumps(cyc, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(
        f"CoolProp {sat['coolprop_version']} HEOS OK: "
        f"{len(sat['refrigerants'])} saturation tables, {cyc['total_cases']} cycle cases."
    )


if __name__ == "__main__":
    main()
