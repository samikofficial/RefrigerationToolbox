#!/usr/bin/env python3
"""
Read-only offline engineering showcase generator for Refrigeration Toolbox.
Reads strictly from `data/verified/` and writes self-contained pure HTML/CSS `docs/demo/index.html`
(zero external CDN/JS links, zero invented numbers, full `AGENTS.md` §2.9 transparency).
"""

import html
import json
import math
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
DATA_VERIFIED = ROOT / "data" / "verified"
OUT_HTML = ROOT / "docs" / "demo" / "index.html"
P_ATM_PA = 101325.0


def interpolate_at_dew_temp(points: list[dict], target_c: float) -> dict:
    target_k = target_c + 273.15
    t_min = points[0]["T_dew_K"]
    t_max = points[-1]["T_dew_K"]
    if target_k < t_min or target_k > t_max:
        raise ValueError(f"Target {target_c} C outside [{t_min - 273.15:.2f}, {t_max - 273.15:.2f}] C")

    upper = 1
    while upper < len(points) - 1 and points[upper]["T_dew_K"] < target_k:
        upper += 1
    a = points[upper - 1]
    b = points[upper]
    t0, t1 = a["T_dew_K"], b["T_dew_K"]
    alpha = (target_k - t0) / (t1 - t0) if t1 > t0 else 0.0

    # Clausius-Clapeyron log-linear interpolation in P
    ln_p = math.log(a["P_abs_Pa"]) + alpha * (math.log(b["P_abs_Pa"]) - math.log(a["P_abs_Pa"]))
    p_abs_pa = math.exp(ln_p)
    t_bub_k = a["T_bubble_K"] + alpha * (b["T_bubble_K"] - a["T_bubble_K"])
    t_dew_k = a["T_dew_K"] + alpha * (b["T_dew_K"] - a["T_dew_K"])
    glide_k = max(0.0, t_dew_k - t_bub_k)

    return {
        "t_bub_c": t_bub_k - 273.15,
        "t_dew_c": t_dew_k - 273.15,
        "glide_k": glide_k,
        "p_abs_bar": p_abs_pa / 1e5,
        "p_gauge_bar": (p_abs_pa - P_ATM_PA) / 1e5,
    }


def main() -> int:
    thermo = json.loads((DATA_VERIFIED / "thermo_saturation_tables_v1.json").read_text(encoding="utf-8"))
    fluids = json.loads((DATA_VERIFIED / "secondary_fluids_coolprop_v1.json").read_text(encoding="utf-8"))
    manifest = json.loads((DATA_VERIFIED / "catalog_manifest_v1.json").read_text(encoding="utf-8"))
    sp131 = json.loads((DATA_VERIFIED / "rf_sp131_climate_stations_v1.json").read_text(encoding="utf-8"))
    foods = json.loads((DATA_VERIFIED / "food_thermal_properties_v1.json").read_text(encoding="utf-8"))
    pue7 = json.loads((DATA_VERIFIED / "rf_pue7_copper_cables_v1.json").read_text(encoding="utf-8"))
    rmrs = json.loads((DATA_VERIFIED / "rmrs_marine_limits_v1.json").read_text(encoding="utf-8"))

    counts = manifest["recordCounts"]
    cat_sha = manifest["file"]["sha256"]

    rows_mt = []
    rows_cond = []
    for entry in thermo["refrigerants"]:
        code = html.escape(entry["refrigerant_code"])
        cp_name = html.escape(entry["coolprop_fluid_name"])
        pt_m10 = interpolate_at_dew_temp(entry["points"], -10.0)
        pt_45 = interpolate_at_dew_temp(entry["points"], 45.0)
        rows_mt.append(
            f"<tr><td><strong>{code}</strong></td><td>{cp_name}</td>"
            f"<td>{pt_m10['t_bub_c']:.2f}</td><td>{pt_m10['t_dew_c']:.2f}</td>"
            f"<td>{pt_m10['glide_k']:.2f}</td><td>{pt_m10['p_abs_bar']:.4f}</td>"
            f"<td>{pt_m10['p_gauge_bar']:.4f}</td></tr>"
        )
        rows_cond.append(
            f"<tr><td><strong>{code}</strong></td><td>{cp_name}</td>"
            f"<td>{pt_45['t_bub_c']:.2f}</td><td>{pt_45['t_dew_c']:.2f}</td>"
            f"<td>{pt_45['glide_k']:.2f}</td><td>{pt_45['p_abs_bar']:.4f}</td>"
            f"<td>{pt_45['p_gauge_bar']:.4f}</td></tr>"
        )

    fluid_rows = []
    for f in fluids["fluids"]:
        fluid_rows.append(
            f"<tr><td>{html.escape(f['coolprop_fluid_string'])}</td>"
            f"<td>{f['concentration_mass_fraction']*100:.0f}%</td>"
            f"<td>{f['t_freeze_K'] - 273.15:.2f} °C</td>"
            f"<td>{f['point_count']}</td></tr>"
        )

    inc = rmrs["inclination_limits_deg"]
    sw = rmrs["seawater_design_temperatures_C"]

    page = f"""<!DOCTYPE html>
<html lang="ru">
<head>
  <meta charset="utf-8"/>
  <meta name="viewport" content="width=device-width, initial-scale=1"/>
  <title>Refrigeration Toolbox — Engineering Demo Hub</title>
  <style>
    :root {{ --bg:#f8fafc; --card:#ffffff; --border:#e2e8f0; --text:#0f172a; --muted:#475569; --accent:#0369a1; --warn:#b45309; --warnbg:#fef3c7; }}
    body {{ font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, sans-serif; background: var(--bg); color: var(--text); margin: 0; padding: 24px; line-height: 1.5; }}
    .wrap {{ max-width: 1100px; margin: 0 auto; }}
    h1 {{ margin: 0 0 6px 0; font-size: 26px; }}
    h2 {{ margin: 28px 0 12px 0; font-size: 18px; color: var(--accent); }}
    .sub {{ color: var(--muted); margin-bottom: 18px; font-size: 14px; }}
    .banner {{ background: var(--warnbg); border: 1px solid #fcd34d; color: var(--warn); padding: 10px 14px; border-radius: 8px; font-size: 13px; margin-bottom: 20px; }}
    .grid {{ display: grid; grid-template-columns: repeat(auto-fit, minmax(180px, 1fr)); gap: 12px; margin-bottom: 20px; }}
    .card {{ background: var(--card); border: 1px solid var(--border); border-radius: 10px; padding: 14px; }}
    .card .val {{ font-size: 22px; font-weight: 700; color: var(--text); }}
    .card .lbl {{ font-size: 12px; color: var(--muted); }}
    .links {{ display: flex; flex-wrap: wrap; gap: 10px; margin: 14px 0 24px 0; }}
    .btn {{ display: inline-block; padding: 9px 14px; background: var(--accent); color: #fff; text-decoration: none; border-radius: 7px; font-size: 13px; font-weight: 600; }}
    .btn.alt {{ background: #334155; }}
    table {{ width: 100%; border-collapse: collapse; background: var(--card); border: 1px solid var(--border); border-radius: 8px; overflow: hidden; font-size: 13px; }}
    th, td {{ padding: 8px 10px; border-bottom: 1px solid var(--border); text-align: left; }}
    th {{ background: #f1f5f9; font-weight: 600; }}
    tr:last-child td {{ border-bottom: none; }}
    /* Pure CSS Tabs */
    .tabs {{ display: flex; flex-wrap: wrap; }}
    .tabs input[type=radio] {{ display: none; }}
    .tabs label {{ padding: 8px 14px; cursor: pointer; background: #e2e8f0; border-radius: 6px 6px 0 0; margin-right: 4px; font-size: 13px; font-weight: 600; }}
    .tabs .panel {{ display: none; width: 100%; order: 1; }}
    .tabs input:checked + label {{ background: var(--accent); color: #fff; }}
    .tabs input#t1:checked ~ #p1, .tabs input#t2:checked ~ #p2 {{ display: block; }}
    code {{ background: #f1f5f9; padding: 2px 5px; border-radius: 4px; font-size: 12px; }}
  </style>
</head>
<body>
<div class="wrap">
  <h1>Refrigeration Toolbox — Engineering Demo Hub</h1>
  <div class="sub">Offline snapshot • CoolProp {html.escape(thermo['coolprop_version'])} HEOS / INCOMP • Catalog v{html.escape(manifest['catalogVersion'])} (<code>{html.escape(manifest['channel'])}</code>) • SHA-256: <code>{html.escape(cat_sha[:16])}…</code></div>

  <div class="banner">
    <strong>AGENTS.md §2.9 Status: CANDIDATE.</strong>
    Вся база проверена перекрёстным AI-аудитом и локальными тестами Swift/Python. Статус <code>APPROVED</code> присваивается только после подключения нативного <code>CoolProp.xcframework</code> на iOS, архивации официальных PDF нормативов (<code>pending_pdf_verification</code>) и сверки Golden-эталонов производителей.
  </div>

  <div class="links">
    <a class="btn" href="demo_r448a_report.html">Открыть демо-отчёт R448A (HTML + lg p-h SVG)</a>
    <a class="btn alt" href="demo_r448a_bom.csv">Спецификация BOM (CSV Excel RU)</a>
    <a class="btn alt" href="demo_r448a_report.json">Canonical JSON отчёт</a>
    <a class="btn" href="demo_scenario_comparison.html">Сравнение R404A vs R448A vs R290 (HTML)</a>
    <a class="btn alt" href="demo_scenario_comparison.csv">Сравнение сценариев (CSV Excel RU)</a>
  </div>

  <div class="grid">
    <div class="card"><div class="val">{counts['ecoline_v1_models']}</div><div class="lbl">BITZER ECOLINE v1</div></div>
    <div class="card"><div class="val">{counts['screw_v1_models']}</div><div class="lbl">BITZER Screw v1</div></div>
    <div class="card"><div class="val">{counts['rating_grid_points']}</div><div class="lbl">Точек R410A KP-101</div></div>
    <div class="card"><div class="val">{fluids['total_fluids']} / {fluids['total_points']}</div><div class="lbl">Вода / MEG / MPG (INCOMP)</div></div>
    <div class="card"><div class="val">{len(sp131['stations'])}</div><div class="lbl">Города РФ (СП 131.13330)</div></div>
    <div class="card"><div class="val">{len(foods['products'])} / {len(pue7['cables'])}</div><div class="lbl">Продукты / Кабели ПУЭ-7</div></div>
  </div>

  <h2>9 закрытых хладагентов v1 (CoolProp {html.escape(thermo['coolprop_version'])} HEOS, Patm = 1.01325 bar(a))</h2>
  <div class="tabs">
    <input type="radio" name="pt" id="t1" checked>
    <label for="t1">Кипение T_dew = −10 °C</label>
    <input type="radio" name="pt" id="t2">
    <label for="t2">Конденсация T_dew = +45 °C</label>

    <div class="panel" id="p1">
      <table>
        <thead><tr><th>Код</th><th>CoolProp</th><th>T_bubble, °C</th><th>T_dew, °C</th><th>Glide, ΔK</th><th>P_abs, bar(a)</th><th>P_gauge, bar(g)</th></tr></thead>
        <tbody>{''.join(rows_mt)}</tbody>
      </table>
    </div>
    <div class="panel" id="p2">
      <table>
        <thead><tr><th>Код</th><th>CoolProp</th><th>T_bubble, °C</th><th>T_dew, °C</th><th>Glide, ΔK</th><th>P_abs, bar(a)</th><th>P_gauge, bar(g)</th></tr></thead>
        <tbody>{''.join(rows_cond)}</tbody>
      </table>
    </div>
  </div>

  <h2>Вторичные хладоносители (CoolProp {html.escape(fluids['coolprop_version'])} INCOMP)</h2>
  <table>
    <thead><tr><th>Хладоноситель</th><th>Концентрация (масс.)</th><th>T замерзания</th><th>Точек сетки</th></tr></thead>
    <tbody>{''.join(fluid_rows)}</tbody>
  </table>

  <h2>Морские нормативы РМРС (<code>{html.escape(rmrs['verification_status'])}</code>)</h2>
  <div class="card" style="font-size:13px;">
    Крен (стат./динам.): <strong>{inc['roll_static_deg']}° / {inc['roll_dynamic_deg']}°</strong> •
    Дифферент (стат./динам.): <strong>{inc['trim_static_deg']}° / {inc['trim_dynamic_deg']}°</strong> •
    Забортная вода (станд./тропич.): <strong>+{sw['standard_unrestricted_service_C']:.0f} °C / +{sw['tropical_service_C']:.0f} °C</strong>
  </div>
</div>
</body>
</html>
"""
    assert "nan" not in page.lower() or "non-nan" in page.lower()
    OUT_HTML.parent.mkdir(parents=True, exist_ok=True)
    OUT_HTML.write_text(page, encoding="utf-8")
    print(f"Wrote {OUT_HTML.relative_to(ROOT)} ({OUT_HTML.stat().st_size} bytes)")
    return 0


if __name__ == "__main__":
    sys.exit(main())
