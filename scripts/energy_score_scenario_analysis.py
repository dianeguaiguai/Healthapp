#!/usr/bin/env python3
"""
Energy Score Scenario Analysis
===============================
Compares the CURRENT app algorithm vs PROPOSED recalibration side-by-side.

Both models preserve the same multiplicative interference equation:
  finalScore = ((drive - netPressure × scaling) × fuel - tax) × hydration × luteal × dopamine

The proposed model changes parameter calibration and display normalization,
not the underlying scientific structure.

Usage:
  python3 energy_score_scenario_analysis.py            # run all scenarios
  python3 energy_score_scenario_analysis.py --daily     # 24-hour curve comparison
  python3 energy_score_scenario_analysis.py --tune      # interactive parameter tuning
"""

import math
import argparse
from dataclasses import dataclass, field
from typing import Optional, List, Tuple


# ════════════════════════════════════════════════════════════════════════════
# TUNABLE PARAMETERS — edit these to experiment
# ════════════════════════════════════════════════════════════════════════════

@dataclass
class CurrentParams:
    """Parameters matching the current app implementation."""
    # Pressure
    pressure_scaling: float = 1.8
    sleep_debt_factor_per_hour: float = 0.08  # linear

    # Homeostatic pressure
    tau_sleep: float = 4.5
    s_start: float = 0.90
    rate_constant: float = 0.055

    # TCM curve
    tcm_clamp_min: float = 0.5
    tcm_clamp_max: float = 5.5
    process_s_coefficient: float = 1.5   # -1.5*S in the TCM curve
    car_beta: float = 1.40
    car_tau: float = 2.0
    c_amplitude_1: float = 1.40
    c_amplitude_2: float = 0.22
    tcm_offset: float = 3.27

    # Metabolic
    no_meal_fuel: float = 0.95
    fasting_fuel_10h: float = 0.88
    hungry_fuel_6h: float = 0.93
    nutrient_dense_multiplier: float = 1.10
    ultra_processed_multiplier: float = 0.85
    fuel_cap: float = 1.0

    # Hydration
    no_hydration_default: float = 1.0
    hydration_floor: float = 0.85
    hydration_target_ml: float = 500.0  # per 4h window

    # Dopamine
    dopamine_baseline: float = 1.0
    dopamine_cap: float = 1.5
    exercise_vigorous_boost: float = 0.80
    exercise_moderate_boost: float = 0.40
    exercise_light_boost: float = 0.20
    caffeine_neural_boost: float = 0.25
    dopamine_half_life_min: float = 30.0

    # Caffeine blockade (Michaelis-Menten)
    caffeine_per_cup_mg: float = 100.0
    caffeine_bmax: float = 0.80
    caffeine_km: float = 300.0
    caffeine_half_life_h: float = 5.0

    # Display
    display_denominator: float = 6.0
    display_floor: float = 0.0  # score / 6.0 * 100, floor at 0%

    # Light amplification
    light_max_boost: float = 0.20
    light_full_minutes: float = 30.0


@dataclass
class ProposedParams:
    """Proposed recalibrated parameters — tweak these to experiment.

    DESIGN GOAL: Widen the gap between good-day and bad-day scores
    while keeping the overall range feeling reasonable.
    Current observed range: ~60%-94% → Target: ~45%-98%
    Focus: make logging activities visibly move the score,
    and make sleep quality differences clearly visible.
    """
    # Pressure — moderate increase to make hours-awake + debt more visible
    pressure_scaling: float = 2.0      # was 1.8 — moderate bump, not extreme
    sleep_debt_mild_rate: float = 0.10    # per hour, debt <= 1h (was 0.08)
    sleep_debt_moderate_rate: float = 0.13  # per hour, 1-3h
    sleep_debt_severe_rate: float = 0.18   # per hour, >3h

    # Homeostatic pressure (unchanged — the science is correct)
    tau_sleep: float = 4.5
    s_start: float = 0.90
    rate_constant: float = 0.055

    # TCM curve (unchanged)
    tcm_clamp_min: float = 0.5
    tcm_clamp_max: float = 5.5
    process_s_coefficient: float = 1.5
    car_beta: float = 1.40
    car_tau: float = 2.0
    c_amplitude_1: float = 1.40
    c_amplitude_2: float = 0.22
    tcm_offset: float = 3.27

    # Metabolic — moderately wider ranges
    no_meal_fuel: float = 0.90           # was 0.95 — mild uncertainty, not punishing
    fasting_fuel_10h: float = 0.80       # was 0.88 — noticeable but not extreme
    hungry_fuel_6h: float = 0.88         # was 0.93 — gentle nudge
    nutrient_dense_multiplier: float = 1.10
    ultra_processed_multiplier: float = 0.82  # was 0.85 — slightly wider gap
    fuel_cap: float = 1.05              # was 1.0 — small nutrient-dense bonus

    # Hydration — mild uncertainty when not logged
    no_hydration_default: float = 0.96   # was 1.0 — very gentle nudge to log
    hydration_floor: float = 0.82        # was 0.85 — slightly wider penalty range
    hydration_target_ml: float = 500.0

    # Dopamine — allow mild sub-baseline drift
    dopamine_baseline: float = 1.0
    dopamine_monotony_floor: float = 0.93  # gentle drift when inactive (not punishing)
    dopamine_monotony_onset_h: float = 4.0  # hours without activity before drift starts
    dopamine_cap: float = 1.5
    exercise_vigorous_boost: float = 0.80
    exercise_moderate_boost: float = 0.40
    exercise_light_boost: float = 0.20
    caffeine_neural_boost: float = 0.25
    dopamine_half_life_min: float = 30.0

    # Caffeine blockade (unchanged)
    caffeine_per_cup_mg: float = 100.0
    caffeine_bmax: float = 0.80
    caffeine_km: float = 300.0
    caffeine_half_life_h: float = 5.0

    # Display — keep same denominator, use mild floor lift
    # Using score/6.0 like current, but with a floor shift so the bottom
    # of the waking range doesn't waste percentage space
    display_range_min: float = 0.5   # mild floor (was 1.0 — too aggressive)
    display_range_max: float = 6.0   # same ceiling

    # Logbook daily average normalization
    # The "perfect day" average raw score across 6AM-10PM.
    # Setting this so that a perfect day = 100% in the logbook.
    # Computed by running a perfect-day simulation.
    logbook_perfect_day_avg: float = 3.90  # raw score average for best possible day

    # Light amplification (unchanged)
    light_max_boost: float = 0.20
    light_full_minutes: float = 30.0


# ════════════════════════════════════════════════════════════════════════════
# SCENARIO DEFINITIONS
# ════════════════════════════════════════════════════════════════════════════

@dataclass
class Scenario:
    """A single scenario to evaluate."""
    name: str
    wake_hour: int = 7
    target_hour: int = 9          # hour of day to evaluate
    sleep_hours: float = 7.0      # last night's sleep duration
    sleep_debt_hours: float = 1.0
    deep_sleep_pct: float = 0.15  # fraction
    rem_sleep_pct: float = 0.20
    sleep_efficiency: float = 0.85
    morning_light_min: int = 0
    coffees: List[float] = field(default_factory=list)  # hours ago each coffee was consumed
    last_meal_hours_ago: Optional[float] = None  # None = no meal logged
    meal_quality: str = "minimally_processed"  # nutrient_dense, whole_foods, minimally_processed, processed, ultra_processed
    meal_size: str = "medium"  # small, medium, large
    hydration_ml_4h: int = 0   # ml consumed in last 4 hours, 0 = not logged
    exercise_type: Optional[str] = None  # vigorous, moderate, light
    exercise_hours_ago: Optional[float] = None
    focus_blocks_completed: int = 0
    hours_since_last_activity: float = 8.0  # for monotony trough calculation
    is_luteal: bool = False
    description: str = ""


# ════════════════════════════════════════════════════════════════════════════
# CORE CALCULATIONS
# ════════════════════════════════════════════════════════════════════════════

def compute_sqi(deep_pct: float, rem_pct: float, efficiency: float) -> float:
    """Sleep Quality Index — identical in both models."""
    f_deep = min(1.0, max(0.3, deep_pct / 0.15))
    f_rem = min(1.0, max(0.5, rem_pct / 0.20))
    architecture = 0.6 * f_deep + 0.4 * f_rem
    continuity = min(1.0, max(0.70, efficiency))
    return architecture * math.sqrt(continuity)


def compute_tcm_base(hour: int, wake_hour: int, params) -> float:
    """Two-process alertness model (Borbély + Jewett-Czeisler)."""
    h = hour - wake_hour
    if h < 0:
        h += 24
    t = wake_hour + h
    omega = 2.0 * math.pi / 24.0

    phi1 = 16.0  # intermediate chronotype
    phi2 = float(wake_hour)
    C = params.c_amplitude_1 * math.cos(omega * (t - phi1)) + \
        params.c_amplitude_2 * math.cos(2.0 * omega * (t - phi2))

    CAR = params.car_beta * h * math.exp(1.0 - h / params.car_tau) if h > 0 else 0.0

    S = 1.0 - math.exp(-h / 18.0)

    alertness = C + CAR - params.process_s_coefficient * S + params.tcm_offset
    return min(params.tcm_clamp_max, max(params.tcm_clamp_min, alertness))


def compute_homeostatic_pressure(hours_awake: float, sleep_debt: float,
                                  actual_sleep_h: float, sqi: float,
                                  params) -> float:
    """Borbély Process S with sleep dissipation."""
    s_wake = params.s_start * math.exp(-(max(0, actual_sleep_h) * sqi) / params.tau_sleep)
    acute = s_wake + (1.0 - s_wake) * (1.0 - math.exp(-params.rate_constant * max(0, hours_awake)))
    return acute, s_wake


def compute_sleep_debt_factor_current(sleep_debt: float, params: CurrentParams) -> float:
    return 1.0 + max(0, sleep_debt) * params.sleep_debt_factor_per_hour


def compute_sleep_debt_factor_proposed(sleep_debt: float, params: ProposedParams) -> float:
    if sleep_debt <= 0:
        return 1.0
    if sleep_debt <= 1.0:
        return 1.0 + sleep_debt * params.sleep_debt_mild_rate
    elif sleep_debt <= 3.0:
        base = 1.0 + 1.0 * params.sleep_debt_mild_rate
        return base + (sleep_debt - 1.0) * params.sleep_debt_moderate_rate
    else:
        base = 1.0 + 1.0 * params.sleep_debt_mild_rate + 2.0 * params.sleep_debt_moderate_rate
        return base + (sleep_debt - 3.0) * params.sleep_debt_severe_rate


def compute_caffeine_blockade(coffees_hours_ago: List[float], params) -> float:
    """Michaelis-Menten receptor occupancy."""
    total_mg = 0.0
    for hours_ago in coffees_hours_ago:
        if hours_ago <= 0 or hours_ago > 10:
            continue
        absorption = min(1.0, hours_ago / 0.75)
        elimination = 0.5 ** (hours_ago / params.caffeine_half_life_h)
        total_mg += params.caffeine_per_cup_mg * absorption * elimination
    if total_mg <= 0:
        return 0.0
    return (params.caffeine_bmax * total_mg) / (params.caffeine_km + total_mg)


def exponential_decay(initial: float, minutes_since: float, half_life_min: float = 30.0) -> float:
    if minutes_since < 0:
        return 0.0
    return initial * (0.5 ** (minutes_since / half_life_min))


def compute_metabolic_current(scenario: Scenario, params: CurrentParams) -> Tuple[float, float]:
    """Returns (fuel, tax) using current app logic."""
    if scenario.last_meal_hours_ago is None:
        return (params.no_meal_fuel, 0.0)

    h = scenario.last_meal_hours_ago
    fuel = 1.0
    if h > 10.0:
        fuel = params.fasting_fuel_10h
    elif h > 6.0:
        fuel = params.hungry_fuel_6h

    quality_mult = {
        "nutrient_dense": params.nutrient_dense_multiplier,
        "whole_foods": params.nutrient_dense_multiplier,
        "minimally_processed": 1.0,
        "processed": 0.95,
        "ultra_processed": params.ultra_processed_multiplier,
    }.get(scenario.meal_quality, 1.0)
    fuel *= quality_mult
    fuel = min(params.fuel_cap, fuel)

    tax = 0.0
    if h < 2.0:
        intensity = {"small": 0.10, "medium": 0.15, "large": 0.25}.get(scenario.meal_size, 0.15)
        peak_curve = 1.0 - abs(h - 1.0)
        if peak_curve > 0:
            tax = intensity * peak_curve
            q_reduction = {
                "nutrient_dense": 0.7, "whole_foods": 0.7,
                "minimally_processed": 0.85, "processed": 0.95, "ultra_processed": 1.0,
            }.get(scenario.meal_quality, 0.85)
            tax *= q_reduction

    return (fuel, tax)


def compute_metabolic_proposed(scenario: Scenario, params: ProposedParams) -> Tuple[float, float]:
    """Returns (fuel, tax) using proposed recalibrated logic."""
    if scenario.last_meal_hours_ago is None:
        return (params.no_meal_fuel, 0.0)

    h = scenario.last_meal_hours_ago
    fuel = 1.0
    if h > 10.0:
        fuel = params.fasting_fuel_10h
    elif h > 6.0:
        fuel = params.hungry_fuel_6h

    quality_mult = {
        "nutrient_dense": params.nutrient_dense_multiplier,
        "whole_foods": params.nutrient_dense_multiplier,
        "minimally_processed": 1.0,
        "processed": 0.95,
        "ultra_processed": params.ultra_processed_multiplier,
    }.get(scenario.meal_quality, 1.0)
    fuel *= quality_mult
    fuel = min(params.fuel_cap, fuel)

    tax = 0.0
    if h < 2.0:
        intensity = {"small": 0.10, "medium": 0.15, "large": 0.25}.get(scenario.meal_size, 0.15)
        peak_curve = 1.0 - abs(h - 1.0)
        if peak_curve > 0:
            tax = intensity * peak_curve
            q_reduction = {
                "nutrient_dense": 0.7, "whole_foods": 0.7,
                "minimally_processed": 0.85, "processed": 0.95, "ultra_processed": 1.0,
            }.get(scenario.meal_quality, 0.85)
            tax *= q_reduction

    return (fuel, tax)


def compute_hydration_current(scenario: Scenario, params: CurrentParams) -> float:
    if scenario.hydration_ml_4h <= 0:
        return params.no_hydration_default
    status = min(1.0, scenario.hydration_ml_4h / params.hydration_target_ml)
    return params.hydration_floor + (1.0 - params.hydration_floor) * status


def compute_hydration_proposed(scenario: Scenario, params: ProposedParams) -> float:
    if scenario.hydration_ml_4h <= 0:
        return params.no_hydration_default
    status = min(1.0, scenario.hydration_ml_4h / params.hydration_target_ml)
    return params.hydration_floor + (1.0 - params.hydration_floor) * status


def compute_dopamine_current(scenario: Scenario, params: CurrentParams) -> float:
    multiplier = params.dopamine_baseline

    if scenario.exercise_type and scenario.exercise_hours_ago is not None:
        boost_map = {
            "vigorous": params.exercise_vigorous_boost,
            "moderate": params.exercise_moderate_boost,
            "light": params.exercise_light_boost,
        }
        initial = boost_map.get(scenario.exercise_type, 0.0)
        mins = scenario.exercise_hours_ago * 60.0
        multiplier += exponential_decay(initial, mins, params.dopamine_half_life_min)

    for hours_ago in scenario.coffees:
        if 0 < hours_ago <= 4:
            mins = hours_ago * 60.0
            multiplier += exponential_decay(params.caffeine_neural_boost, mins, params.dopamine_half_life_min)

    if scenario.focus_blocks_completed > 0:
        for i in range(scenario.focus_blocks_completed):
            multiplier += exponential_decay(0.20, (i + 1) * 60.0, params.dopamine_half_life_min)

    return min(params.dopamine_cap, multiplier)


def compute_dopamine_proposed(scenario: Scenario, params: ProposedParams) -> float:
    multiplier = params.dopamine_baseline

    # Monotony trough: drift below baseline when no recent activity
    has_recent_activity = (
        (scenario.exercise_type is not None and scenario.exercise_hours_ago is not None and scenario.exercise_hours_ago < 4) or
        scenario.focus_blocks_completed > 0 or
        any(0 < h <= 2 for h in scenario.coffees)
    )
    if not has_recent_activity and scenario.hours_since_last_activity > params.dopamine_monotony_onset_h:
        excess_hours = scenario.hours_since_last_activity - params.dopamine_monotony_onset_h
        drift = min(1.0 - params.dopamine_monotony_floor, excess_hours * 0.02)
        multiplier -= drift

    if scenario.exercise_type and scenario.exercise_hours_ago is not None:
        boost_map = {
            "vigorous": params.exercise_vigorous_boost,
            "moderate": params.exercise_moderate_boost,
            "light": params.exercise_light_boost,
        }
        initial = boost_map.get(scenario.exercise_type, 0.0)
        mins = scenario.exercise_hours_ago * 60.0
        multiplier += exponential_decay(initial, mins, params.dopamine_half_life_min)

    for hours_ago in scenario.coffees:
        if 0 < hours_ago <= 4:
            mins = hours_ago * 60.0
            multiplier += exponential_decay(params.caffeine_neural_boost, mins, params.dopamine_half_life_min)

    if scenario.focus_blocks_completed > 0:
        for i in range(scenario.focus_blocks_completed):
            multiplier += exponential_decay(0.20, (i + 1) * 60.0, params.dopamine_half_life_min)

    return min(params.dopamine_cap, max(params.dopamine_monotony_floor, multiplier))


# ════════════════════════════════════════════════════════════════════════════
# FULL SCORE CALCULATION
# ════════════════════════════════════════════════════════════════════════════

@dataclass
class ScoreBreakdown:
    """Detailed breakdown of a score calculation."""
    drive: float = 0.0
    light_amp: float = 1.0
    hours_awake: float = 0.0
    sqi: float = 0.0
    s_wake: float = 0.0
    raw_pressure: float = 0.0
    debt_factor: float = 1.0
    blockade: float = 0.0
    net_pressure: float = 0.0
    fuel: float = 1.0
    tax: float = 0.0
    hydration: float = 1.0
    dopamine: float = 1.0
    luteal: float = 1.0
    physical_energy: float = 0.0
    raw_score: float = 0.0
    percentage: int = 0


def calculate_current(scenario: Scenario, params: CurrentParams) -> ScoreBreakdown:
    b = ScoreBreakdown()

    # TCM base
    b.drive = compute_tcm_base(scenario.target_hour, scenario.wake_hour, params)

    # Light amplification
    hour = scenario.target_hour
    if 6 <= hour <= 10 and scenario.morning_light_min > 0:
        ratio = min(1.0, scenario.morning_light_min / params.light_full_minutes)
        b.light_amp = 1.0 + params.light_max_boost * ratio
        b.drive *= b.light_amp

    # Hours awake
    b.hours_awake = scenario.target_hour - scenario.wake_hour
    if b.hours_awake < 0:
        b.hours_awake += 24

    # SQI & pressure
    b.sqi = compute_sqi(scenario.deep_sleep_pct, scenario.rem_sleep_pct, scenario.sleep_efficiency)
    acute, b.s_wake = compute_homeostatic_pressure(
        b.hours_awake, scenario.sleep_debt_hours,
        scenario.sleep_hours, b.sqi, params
    )
    b.debt_factor = compute_sleep_debt_factor_current(scenario.sleep_debt_hours, params)
    b.raw_pressure = acute * b.debt_factor

    # Caffeine blockade
    b.blockade = compute_caffeine_blockade(scenario.coffees, params)
    b.net_pressure = b.raw_pressure * (1.0 - b.blockade)

    # Metabolic
    b.fuel, b.tax = compute_metabolic_current(scenario, params)
    b.hydration = compute_hydration_current(scenario, params)
    b.dopamine = compute_dopamine_current(scenario, params)
    b.luteal = 0.9 if scenario.is_luteal else 1.0

    # The equation
    physical = b.drive - (b.net_pressure * params.pressure_scaling)
    physical = physical * b.fuel - b.tax
    physical *= b.hydration
    physical *= b.luteal
    b.physical_energy = physical
    b.raw_score = physical * b.dopamine

    # Display
    pct = (b.raw_score / params.display_denominator) * 100.0
    b.percentage = int(max(0, min(100, pct)))

    return b


def calculate_proposed(scenario: Scenario, params: ProposedParams) -> ScoreBreakdown:
    b = ScoreBreakdown()

    # TCM base (same curve)
    b.drive = compute_tcm_base(scenario.target_hour, scenario.wake_hour, params)

    # Light amplification
    hour = scenario.target_hour
    if 6 <= hour <= 10 and scenario.morning_light_min > 0:
        ratio = min(1.0, scenario.morning_light_min / params.light_full_minutes)
        b.light_amp = 1.0 + params.light_max_boost * ratio
        b.drive *= b.light_amp

    # Hours awake
    b.hours_awake = scenario.target_hour - scenario.wake_hour
    if b.hours_awake < 0:
        b.hours_awake += 24

    # SQI & pressure
    b.sqi = compute_sqi(scenario.deep_sleep_pct, scenario.rem_sleep_pct, scenario.sleep_efficiency)
    acute, b.s_wake = compute_homeostatic_pressure(
        b.hours_awake, scenario.sleep_debt_hours,
        scenario.sleep_hours, b.sqi, params
    )
    b.debt_factor = compute_sleep_debt_factor_proposed(scenario.sleep_debt_hours, params)
    b.raw_pressure = acute * b.debt_factor

    # Caffeine blockade
    b.blockade = compute_caffeine_blockade(scenario.coffees, params)
    b.net_pressure = b.raw_pressure * (1.0 - b.blockade)

    # Metabolic
    b.fuel, b.tax = compute_metabolic_proposed(scenario, params)
    b.hydration = compute_hydration_proposed(scenario, params)
    b.dopamine = compute_dopamine_proposed(scenario, params)
    b.luteal = 0.9 if scenario.is_luteal else 1.0

    # The equation (identical structure)
    physical = b.drive - (b.net_pressure * params.pressure_scaling)
    physical = physical * b.fuel - b.tax
    physical *= b.hydration
    physical *= b.luteal
    b.physical_energy = physical
    b.raw_score = physical * b.dopamine

    # Display — normalized to realistic waking range
    normalized = (b.raw_score - params.display_range_min) / (params.display_range_max - params.display_range_min) * 100.0
    b.percentage = int(max(0, min(100, normalized)))

    return b


# ════════════════════════════════════════════════════════════════════════════
# SCENARIO LIBRARY
# ════════════════════════════════════════════════════════════════════════════

def get_scenarios() -> List[Scenario]:
    return [
        # ── THEORETICAL MAX ──
        Scenario(
            name="★ BEST POSSIBLE (9AM, everything perfect)",
            target_hour=9, sleep_hours=8.5, sleep_debt_hours=0.0,
            deep_sleep_pct=0.25, rem_sleep_pct=0.25, sleep_efficiency=0.95,
            morning_light_min=30,
            coffees=[0.5],
            last_meal_hours_ago=2.5, meal_quality="nutrient_dense", meal_size="medium",
            hydration_ml_4h=600,
            exercise_type="vigorous", exercise_hours_ago=1.0,
            focus_blocks_completed=1,
            hours_since_last_activity=0.5,
            description="Perfect sleep, 30m light, coffee, vigorous exercise, nutrient-dense meal, hydrated, focus block done.",
        ),
        Scenario(
            name="★ REALISTIC BEST (9AM, typical good)",
            target_hour=9, sleep_hours=7.5, sleep_debt_hours=0.0,
            deep_sleep_pct=0.18, rem_sleep_pct=0.22, sleep_efficiency=0.88,
            morning_light_min=15,
            coffees=[0.5],
            hydration_ml_4h=400,
            exercise_type="moderate", exercise_hours_ago=1.5,
            hours_since_last_activity=1.5,
            description="Good (not perfect) sleep, some light, coffee, moderate exercise, hydrated. No meal yet.",
        ),
        Scenario(
            name="★ REALISTIC BEST (3PM, afternoon)",
            target_hour=15, sleep_hours=7.5, sleep_debt_hours=0.0,
            deep_sleep_pct=0.18, rem_sleep_pct=0.22, sleep_efficiency=0.88,
            coffees=[6.0, 3.0],
            last_meal_hours_ago=2.5, meal_quality="nutrient_dense", meal_size="medium",
            hydration_ml_4h=500,
            exercise_type="moderate", exercise_hours_ago=5.0,
            focus_blocks_completed=2,
            hours_since_last_activity=1.0,
            description="Good sleep, 2 coffees, good lunch 2.5h ago, exercise earlier, 2 focus blocks.",
        ),

        # ── NO LOGS (baseline behavior) ──
        Scenario(
            name="No logs — morning peak (9AM)",
            target_hour=9, sleep_hours=7, sleep_debt_hours=1.0,
            deep_sleep_pct=0.15, rem_sleep_pct=0.20, sleep_efficiency=0.85,
            description="Nothing logged. Decent sleep from HealthKit.",
        ),
        Scenario(
            name="No logs — midday (12PM)",
            target_hour=12, sleep_hours=7, sleep_debt_hours=1.0,
            deep_sleep_pct=0.15, rem_sleep_pct=0.20, sleep_efficiency=0.85,
            description="Nothing logged, 5 hours awake.",
        ),
        Scenario(
            name="No logs — afternoon (3PM)",
            target_hour=15, sleep_hours=7, sleep_debt_hours=1.0,
            deep_sleep_pct=0.15, rem_sleep_pct=0.20, sleep_efficiency=0.85,
            description="Nothing logged, 8 hours awake. Afternoon dip.",
        ),
        Scenario(
            name="No logs — evening (9PM)",
            target_hour=21, sleep_hours=7, sleep_debt_hours=1.0,
            deep_sleep_pct=0.15, rem_sleep_pct=0.20, sleep_efficiency=0.85,
            description="Nothing logged, 14 hours awake. Winding down.",
        ),

        # ── GOOD DAY (everything logged well) ──
        Scenario(
            name="Good day — morning (9AM)",
            target_hour=9, sleep_hours=8, sleep_debt_hours=0.0,
            deep_sleep_pct=0.20, rem_sleep_pct=0.22, sleep_efficiency=0.90,
            morning_light_min=20, coffees=[0.5],
            last_meal_hours_ago=None, hydration_ml_4h=400,
            exercise_type="moderate", exercise_hours_ago=1.5,
            description="Good sleep, coffee, morning exercise, hydrated.",
        ),
        Scenario(
            name="Good day — midday (12PM)",
            target_hour=12, sleep_hours=8, sleep_debt_hours=0.0,
            deep_sleep_pct=0.20, rem_sleep_pct=0.22, sleep_efficiency=0.90,
            coffees=[3.0, 0.5],
            last_meal_hours_ago=2.5, meal_quality="nutrient_dense", meal_size="medium",
            hydration_ml_4h=600,
            exercise_type="moderate", exercise_hours_ago=4.0,
            focus_blocks_completed=1,
            hours_since_last_activity=0.5,
            description="Good sleep, 2 coffees, nutrient-dense meal, exercise earlier, focus block done.",
        ),
        Scenario(
            name="Good day — afternoon (3PM)",
            target_hour=15, sleep_hours=8, sleep_debt_hours=0.0,
            deep_sleep_pct=0.20, rem_sleep_pct=0.22, sleep_efficiency=0.90,
            coffees=[6.0, 3.0],
            last_meal_hours_ago=2.0, meal_quality="whole_foods", meal_size="medium",
            hydration_ml_4h=500,
            focus_blocks_completed=2,
            hours_since_last_activity=1.0,
            description="Good sleep, lunch eaten, focus blocks completed.",
        ),

        # ── BAD DAY ──
        Scenario(
            name="Bad day — morning (9AM, poor sleep)",
            target_hour=9, sleep_hours=5, sleep_debt_hours=3.0,
            deep_sleep_pct=0.08, rem_sleep_pct=0.12, sleep_efficiency=0.70,
            description="Terrible sleep, nothing logged.",
        ),
        Scenario(
            name="Bad day — afternoon (3PM, poor sleep)",
            target_hour=15, sleep_hours=5, sleep_debt_hours=3.0,
            deep_sleep_pct=0.08, rem_sleep_pct=0.12, sleep_efficiency=0.70,
            description="Terrible sleep, 8h awake, nothing logged.",
        ),
        Scenario(
            name="Bad day — evening (9PM, poor sleep)",
            target_hour=21, sleep_hours=5, sleep_debt_hours=3.0,
            deep_sleep_pct=0.08, rem_sleep_pct=0.12, sleep_efficiency=0.70,
            description="Terrible sleep, 14h awake, nothing logged. Worst case.",
        ),

        # ── TARGETED COMPARISONS ──
        Scenario(
            name="Coffee effect — before coffee (9AM)",
            target_hour=9, sleep_hours=7, sleep_debt_hours=1.0,
            description="Morning, no coffee yet.",
        ),
        Scenario(
            name="Coffee effect — after 1 coffee (9AM)",
            target_hour=9, sleep_hours=7, sleep_debt_hours=1.0,
            coffees=[0.5],
            description="Morning, 1 coffee 30 min ago.",
        ),
        Scenario(
            name="Coffee effect — after 3 coffees (2PM)",
            target_hour=14, sleep_hours=7, sleep_debt_hours=1.0,
            coffees=[5.0, 3.0, 0.5],
            description="Afternoon, 3 coffees throughout day.",
        ),

        Scenario(
            name="Exercise effect — no exercise (12PM)",
            target_hour=12, sleep_hours=7, sleep_debt_hours=1.0,
            last_meal_hours_ago=3.0, hydration_ml_4h=400,
            description="Midday, meal + water but no exercise.",
        ),
        Scenario(
            name="Exercise effect — vigorous (12PM)",
            target_hour=12, sleep_hours=7, sleep_debt_hours=1.0,
            last_meal_hours_ago=3.0, hydration_ml_4h=400,
            exercise_type="vigorous", exercise_hours_ago=1.0,
            hours_since_last_activity=1.0,
            description="Midday, same as above + vigorous exercise 1h ago.",
        ),

        Scenario(
            name="Meal quality — ultra-processed (12PM)",
            target_hour=12, sleep_hours=7, sleep_debt_hours=1.0,
            last_meal_hours_ago=1.0, meal_quality="ultra_processed", meal_size="large",
            hydration_ml_4h=400,
            description="Just ate a large ultra-processed meal.",
        ),
        Scenario(
            name="Meal quality — nutrient-dense (12PM)",
            target_hour=12, sleep_hours=7, sleep_debt_hours=1.0,
            last_meal_hours_ago=1.0, meal_quality="nutrient_dense", meal_size="medium",
            hydration_ml_4h=400,
            description="Just ate a medium nutrient-dense meal.",
        ),

        Scenario(
            name="Sleep debt — 0h debt, morning",
            target_hour=9, sleep_hours=8, sleep_debt_hours=0.0,
            deep_sleep_pct=0.18, rem_sleep_pct=0.22, sleep_efficiency=0.90,
            description="Perfect sleep, no debt.",
        ),
        Scenario(
            name="Sleep debt — 2h debt, morning",
            target_hour=9, sleep_hours=6, sleep_debt_hours=2.0,
            deep_sleep_pct=0.12, rem_sleep_pct=0.18, sleep_efficiency=0.80,
            description="6h sleep, 2h debt.",
        ),
        Scenario(
            name="Sleep debt — 4h debt, morning",
            target_hour=9, sleep_hours=4, sleep_debt_hours=4.0,
            deep_sleep_pct=0.08, rem_sleep_pct=0.10, sleep_efficiency=0.70,
            description="4h sleep, severe debt.",
        ),
    ]


# ════════════════════════════════════════════════════════════════════════════
# OUTPUT FORMATTING
# ════════════════════════════════════════════════════════════════════════════

def print_comparison_table(scenarios: List[Scenario], current_params: CurrentParams, proposed_params: ProposedParams):
    """Print a side-by-side comparison table."""
    print("\n" + "=" * 100)
    print("ENERGY SCORE SCENARIO ANALYSIS — CURRENT vs PROPOSED")
    print("=" * 100)

    header = f"{'Scenario':<45} {'Current':>8} {'Proposed':>8} {'Delta':>7}  {'Direction'}"
    print(f"\n{header}")
    print("-" * 90)

    prev_category = ""
    for s in scenarios:
        category = s.name.split("—")[0].strip() if "—" in s.name else ""
        if category != prev_category and prev_category != "":
            print("-" * 90)
        prev_category = category

        curr = calculate_current(s, current_params)
        prop = calculate_proposed(s, proposed_params)
        delta = prop.percentage - curr.percentage

        direction = ""
        if abs(delta) <= 2:
            direction = "  ~"
        elif delta > 0:
            direction = f"  ↑ +{delta}"
        else:
            direction = f"  ↓ {delta}"

        bar_curr = "█" * (curr.percentage // 5) + "░" * (20 - curr.percentage // 5)
        bar_prop = "█" * (prop.percentage // 5) + "░" * (20 - prop.percentage // 5)

        print(f"  {s.name:<43} {curr.percentage:>6}%  {prop.percentage:>6}%  {delta:>+5}  {direction}")

    # Summary stats
    all_current = [calculate_current(s, current_params).percentage for s in scenarios]
    all_proposed = [calculate_proposed(s, proposed_params).percentage for s in scenarios]

    print("-" * 90)
    print(f"\n  {'RANGE ANALYSIS':<43} {'Current':>8} {'Proposed':>8}")
    print(f"  {'Minimum score':<43} {min(all_current):>6}%  {min(all_proposed):>6}%")
    print(f"  {'Maximum score':<43} {max(all_current):>6}%  {max(all_proposed):>6}%")
    print(f"  {'Effective range':<43} {max(all_current)-min(all_current):>6}pp  {max(all_proposed)-min(all_proposed):>6}pp")
    print(f"  {'Standard deviation':<43} {stdev(all_current):>6.1f}   {stdev(all_proposed):>6.1f}")
    print()


def stdev(values):
    n = len(values)
    mean = sum(values) / n
    return math.sqrt(sum((x - mean) ** 2 for x in values) / n)


def print_detailed_breakdown(scenario: Scenario, current_params: CurrentParams, proposed_params: ProposedParams):
    """Print detailed breakdown for a single scenario."""
    curr = calculate_current(scenario, current_params)
    prop = calculate_proposed(scenario, proposed_params)

    print(f"\n{'─' * 80}")
    print(f"  DETAILED: {scenario.name}")
    if scenario.description:
        print(f"  {scenario.description}")
    print(f"{'─' * 80}")

    rows = [
        ("TCM Drive (circadian base)", f"{curr.drive:.2f}", f"{prop.drive:.2f}"),
        ("Light Amplification", f"{curr.light_amp:.2f}x", f"{prop.light_amp:.2f}x"),
        ("Hours Awake", f"{curr.hours_awake:.1f}h", f"{prop.hours_awake:.1f}h"),
        ("Sleep Quality (SQI)", f"{curr.sqi:.3f}", f"{prop.sqi:.3f}"),
        ("Residual Pressure (sWake)", f"{curr.s_wake:.3f}", f"{prop.s_wake:.3f}"),
        ("Sleep Debt Factor", f"{curr.debt_factor:.3f}", f"{prop.debt_factor:.3f}"),
        ("Raw Pressure", f"{curr.raw_pressure:.3f}", f"{prop.raw_pressure:.3f}"),
        ("Caffeine Blockade", f"{curr.blockade:.3f}", f"{prop.blockade:.3f}"),
        ("Net Pressure", f"{curr.net_pressure:.3f}", f"{prop.net_pressure:.3f}"),
        ("─ Pressure Cost (net×scaling)", f"{curr.net_pressure * current_params.pressure_scaling:.3f}", f"{prop.net_pressure * proposed_params.pressure_scaling:.3f}"),
        ("Fuel", f"{curr.fuel:.3f}", f"{prop.fuel:.3f}"),
        ("Digestion Tax", f"{curr.tax:.3f}", f"{prop.tax:.3f}"),
        ("Hydration", f"{curr.hydration:.3f}", f"{prop.hydration:.3f}"),
        ("Dopamine", f"{curr.dopamine:.3f}", f"{prop.dopamine:.3f}"),
        ("Luteal", f"{curr.luteal:.2f}", f"{prop.luteal:.2f}"),
        ("", "", ""),
        ("Physical Energy", f"{curr.physical_energy:.3f}", f"{prop.physical_energy:.3f}"),
        ("Raw Score (×dopamine)", f"{curr.raw_score:.3f}", f"{prop.raw_score:.3f}"),
        ("PERCENTAGE", f"{curr.percentage}%", f"{prop.percentage}%"),
    ]

    print(f"  {'Component':<35} {'Current':>12} {'Proposed':>12}")
    print(f"  {'─' * 59}")
    for label, c, p in rows:
        if label == "":
            print(f"  {'─' * 59}")
        elif label == "PERCENTAGE":
            print(f"  {'─' * 59}")
            print(f"  {label:<35} {c:>12} {p:>12}   delta: {prop.percentage - curr.percentage:+d}")
        else:
            print(f"  {label:<35} {c:>12} {p:>12}")


def print_daily_curve(current_params: CurrentParams, proposed_params: ProposedParams):
    """Print 24-hour energy curve for two scenario types."""
    print("\n" + "=" * 100)
    print("24-HOUR ENERGY CURVES")
    print("=" * 100)

    for label, sleep_h, debt, deep, rem, eff, coffees_fn, meal_fn, hydration, exercise_fn in [
        (
            "NO LOGS DAY (7h sleep, 1h debt)",
            7, 1.0, 0.15, 0.20, 0.85,
            lambda h: [],
            lambda h: (None, "minimally_processed", "medium"),
            0,
            lambda h: (None, None),
        ),
        (
            "GOOD DAY (8h sleep, 0 debt, logs activities)",
            8, 0.0, 0.20, 0.22, 0.90,
            lambda h: [h - 8] if 8 <= h <= 14 and h >= 9 else [],  # coffee at 8:30AM
            lambda h: (h - 12, "nutrient_dense", "medium") if h >= 13 else (None, "minimally_processed", "medium"),
            500,
            lambda h: ("moderate", h - 7.5) if 8 <= h <= 18 and h >= 8 else (None, None),
        ),
    ]:
        print(f"\n  {label}")
        print(f"  {'Hour':<6} {'Current':>8} {'Proposed':>8}   {'Current bar':<22} {'Proposed bar':<22}")
        print(f"  {'─' * 72}")

        for hour in range(6, 24):  # 6AM to 11PM
            coffees = coffees_fn(hour)
            coffees = [c for c in coffees if c > 0]
            meal_h_ago, meal_q, meal_s = meal_fn(hour)
            ex_type, ex_h_ago = exercise_fn(hour)

            s = Scenario(
                name="",
                target_hour=hour,
                sleep_hours=sleep_h,
                sleep_debt_hours=debt,
                deep_sleep_pct=deep, rem_sleep_pct=rem, sleep_efficiency=eff,
                morning_light_min=20 if label.startswith("GOOD") else 0,
                coffees=coffees,
                last_meal_hours_ago=meal_h_ago if meal_h_ago and meal_h_ago > 0 else None,
                meal_quality=meal_q, meal_size=meal_s,
                hydration_ml_4h=hydration,
                exercise_type=ex_type,
                exercise_hours_ago=ex_h_ago if ex_h_ago and ex_h_ago > 0 else None,
                hours_since_last_activity=max(1, hour - 7) if ex_type is None else (ex_h_ago if ex_h_ago else 8),
            )

            curr = calculate_current(s, current_params)
            prop = calculate_proposed(s, proposed_params)

            bar_c = "█" * (curr.percentage // 5) + "░" * (20 - curr.percentage // 5)
            bar_p = "█" * (prop.percentage // 5) + "░" * (20 - prop.percentage // 5)
            time_str = f"{hour:02d}:00"
            print(f"  {time_str:<6} {curr.percentage:>6}%  {prop.percentage:>6}%   {bar_c}  {bar_p}")

        print()


def compute_daily_avg(label, sleep_h, debt, deep, rem, eff, coffees_fn, meal_fn, hydration, exercise_fn, params, calc_fn, is_proposed=False):
    """Compute the logbook daily average (6AM-10PM, 16 waking hours).

    For the proposed model: normalizes using the raw score average against
    the "perfect day" ceiling, so a perfect day = 100%.

    For the current model: uses the app's existing formula (avg of hourly percentages).
    """
    total_pct = 0.0
    total_raw = 0.0
    count = 0
    for hour in range(6, 22):  # 6AM to 9PM (inclusive) = activeHours in app
        coffees = coffees_fn(hour)
        coffees = [c for c in coffees if c > 0]
        meal_h_ago, meal_q, meal_s = meal_fn(hour)
        ex_type, ex_h_ago = exercise_fn(hour)

        s = Scenario(
            name="",
            target_hour=hour,
            sleep_hours=sleep_h,
            sleep_debt_hours=debt,
            deep_sleep_pct=deep, rem_sleep_pct=rem, sleep_efficiency=eff,
            morning_light_min=20 if "GOOD" in label or "BEST" in label else 0,
            coffees=coffees,
            last_meal_hours_ago=meal_h_ago if meal_h_ago and meal_h_ago > 0 else None,
            meal_quality=meal_q, meal_size=meal_s,
            hydration_ml_4h=hydration,
            exercise_type=ex_type,
            exercise_hours_ago=ex_h_ago if ex_h_ago and ex_h_ago > 0 else None,
            hours_since_last_activity=max(1, hour - 7) if ex_type is None else (ex_h_ago if ex_h_ago else 8),
        )
        result = calc_fn(s, params)
        total_pct += result.percentage
        total_raw += result.raw_score
        count += 1

    if count == 0:
        return 0.0

    if is_proposed and hasattr(params, 'logbook_perfect_day_avg'):
        avg_raw = total_raw / count
        return max(0, min(100, (avg_raw / params.logbook_perfect_day_avg) * 100.0))
    else:
        return total_pct / count


def print_logbook_averages(current_params: CurrentParams, proposed_params: ProposedParams):
    """Print the LOGBOOK DAILY AVERAGE scores — this is what the user actually sees."""
    print("\n" + "=" * 100)
    print("LOGBOOK DAILY AVERAGE SCORES (avg of 6AM–10PM hourly scores)")
    print("This is the score shown in the Logbook for each day.")
    print("=" * 100)

    day_configs = [
        ("NO LOGS (7h sleep, 1h debt)",
         7, 1.0, 0.15, 0.20, 0.85,
         lambda h: [],
         lambda h: (None, "minimally_processed", "medium"),
         0,
         lambda h: (None, None)),

        ("NO LOGS (8h sleep, 0 debt)",
         8, 0.0, 0.18, 0.22, 0.88,
         lambda h: [],
         lambda h: (None, "minimally_processed", "medium"),
         0,
         lambda h: (None, None)),

        ("SOME LOGS (7h sleep, 1h debt, coffee+meal)",
         7, 1.0, 0.15, 0.20, 0.85,
         lambda h: [h - 8] if 9 <= h <= 14 else [],
         lambda h: (h - 12, "minimally_processed", "medium") if h >= 13 else (None, "minimally_processed", "medium"),
         300,
         lambda h: (None, None)),

        ("GOOD DAY (8h sleep, 0 debt, active)",
         8, 0.0, 0.20, 0.22, 0.90,
         lambda h: [h - 8] if 9 <= h <= 14 else [],
         lambda h: (h - 12, "nutrient_dense", "medium") if h >= 13 else (None, "minimally_processed", "medium"),
         500,
         lambda h: ("moderate", h - 7.5) if 8 <= h <= 18 else (None, None)),

        ("BEST DAY (8.5h sleep, 0 debt, everything)",
         8.5, 0.0, 0.22, 0.24, 0.92,
         lambda h: [h - 8] if 9 <= h <= 14 else [],
         lambda h: (h - 12, "nutrient_dense", "medium") if h >= 13 else (h - 7, "nutrient_dense", "small") if h >= 9 else (None, "minimally_processed", "medium"),
         600,
         lambda h: ("vigorous", h - 7.5) if 8 <= h <= 18 else (None, None)),

        ("BAD DAY (5h sleep, 3h debt, no logs)",
         5, 3.0, 0.08, 0.12, 0.70,
         lambda h: [],
         lambda h: (None, "minimally_processed", "medium"),
         0,
         lambda h: (None, None)),

        ("TERRIBLE DAY (4h sleep, 4h debt, no logs)",
         4, 4.0, 0.06, 0.08, 0.65,
         lambda h: [],
         lambda h: (None, "minimally_processed", "medium"),
         0,
         lambda h: (None, None)),
    ]

    print(f"\n  {'Day Type':<50} {'Current':>8} {'Proposed':>8} {'Delta':>7}")
    print(f"  {'─' * 75}")

    for label, *config in day_configs:
        curr_avg = compute_daily_avg(label, *config, current_params, calculate_current)
        prop_avg = compute_daily_avg(label, *config, proposed_params, calculate_proposed, is_proposed=True)
        delta = prop_avg - curr_avg

        bar_c = "█" * (int(curr_avg) // 5) + "░" * (20 - int(curr_avg) // 5)
        bar_p = "█" * (int(prop_avg) // 5) + "░" * (20 - int(prop_avg) // 5)

        print(f"  {label:<50} {curr_avg:>6.1f}%  {prop_avg:>6.1f}%  {delta:>+5.1f}")
        print(f"    Current: {bar_c}")
        print(f"    Proposed: {bar_p}")
        print()

    # Summary
    all_curr = [compute_daily_avg(l, *c, current_params, calculate_current) for l, *c in day_configs]
    all_prop = [compute_daily_avg(l, *c, proposed_params, calculate_proposed, is_proposed=True) for l, *c in day_configs]

    print(f"  {'─' * 75}")
    print(f"  {'LOGBOOK RANGE':<50} {'Current':>8} {'Proposed':>8}")
    print(f"  {'Minimum daily avg':<50} {min(all_curr):>6.1f}%  {min(all_prop):>6.1f}%")
    print(f"  {'Maximum daily avg':<50} {max(all_curr):>6.1f}%  {max(all_prop):>6.1f}%")
    print(f"  {'Effective range':<50} {max(all_curr)-min(all_curr):>5.1f}pp  {max(all_prop)-min(all_prop):>5.1f}pp")
    print(f"  {'Gap: No logs vs Good day':<50} {all_curr[3]-all_curr[0]:>5.1f}pp  {all_prop[3]-all_prop[0]:>5.1f}pp")
    print(f"  {'Gap: Bad day vs Best day':<50} {all_curr[4]-all_curr[5]:>5.1f}pp  {all_prop[4]-all_prop[5]:>5.1f}pp")
    print()


def interactive_tune():
    """Interactive parameter tuning mode."""
    proposed = ProposedParams()
    current = CurrentParams()
    scenarios = get_scenarios()

    tunable = {
        "pressure_scaling": ("Pressure scaling (drive - pressure×THIS)", 1.0, 4.0),
        "no_meal_fuel": ("No-meal fuel default", 0.70, 1.0),
        "no_hydration_default": ("No-hydration default", 0.80, 1.0),
        "dopamine_monotony_floor": ("Dopamine monotony floor", 0.80, 1.0),
        "sleep_debt_mild_rate": ("Sleep debt rate (mild, ≤1h)", 0.05, 0.25),
        "sleep_debt_moderate_rate": ("Sleep debt rate (moderate, 1-3h)", 0.05, 0.30),
        "display_range_min": ("Display normalization floor", 0.0, 2.0),
        "fasting_fuel_10h": ("Fasting fuel (>10h no food)", 0.60, 0.95),
        "hungry_fuel_6h": ("Hungry fuel (>6h no food)", 0.70, 0.95),
        "hydration_floor": ("Hydration penalty floor", 0.70, 0.95),
    }

    print("\n" + "=" * 80)
    print("INTERACTIVE PARAMETER TUNING")
    print("=" * 80)
    print("\nAdjust proposed parameters and see immediate impact.")
    print("Commands: <param> <value> | 'show' | 'compare' | 'daily' | 'reset' | 'quit'\n")

    print("Tunable parameters:")
    for key, (desc, lo, hi) in tunable.items():
        val = getattr(proposed, key)
        print(f"  {key:<30} = {val:.2f}  (range: {lo}–{hi})  {desc}")

    while True:
        try:
            cmd = input("\n> ").strip()
        except (EOFError, KeyboardInterrupt):
            break

        if not cmd:
            continue
        if cmd == "quit":
            break
        if cmd == "reset":
            proposed = ProposedParams()
            print("Reset to defaults.")
            continue
        if cmd == "show":
            for key, (desc, lo, hi) in tunable.items():
                val = getattr(proposed, key)
                print(f"  {key:<30} = {val:.2f}")
            continue
        if cmd == "compare":
            print_comparison_table(scenarios, current, proposed)
            continue
        if cmd == "daily":
            print_daily_curve(current, proposed)
            continue

        parts = cmd.split()
        if len(parts) == 2 and parts[0] in tunable:
            try:
                val = float(parts[1])
                lo, hi = tunable[parts[0]][1], tunable[parts[0]][2]
                if lo <= val <= hi:
                    setattr(proposed, parts[0], val)
                    print(f"  Set {parts[0]} = {val:.2f}")
                    # Show quick impact
                    key_scenarios = [s for s in scenarios if "No logs" in s.name or "Good day" in s.name or "Bad day" in s.name]
                    print(f"\n  {'Scenario':<45} {'Curr':>5} {'Prop':>5} {'Δ':>4}")
                    print(f"  {'─' * 62}")
                    for s in key_scenarios:
                        c = calculate_current(s, current)
                        p = calculate_proposed(s, proposed)
                        print(f"  {s.name:<45} {c.percentage:>4}% {p.percentage:>4}% {p.percentage-c.percentage:>+4}")
                else:
                    print(f"  Value out of range ({lo}–{hi})")
            except ValueError:
                print("  Invalid number")
        else:
            print("  Unknown command. Try: <param> <value>, show, compare, daily, reset, quit")


# ════════════════════════════════════════════════════════════════════════════
# MAIN
# ════════════════════════════════════════════════════════════════════════════

def main():
    parser = argparse.ArgumentParser(description="Energy Score Scenario Analysis")
    parser.add_argument("--daily", action="store_true", help="Show 24-hour curve comparison")
    parser.add_argument("--logbook", action="store_true", help="Show logbook daily average comparison")
    parser.add_argument("--tune", action="store_true", help="Interactive parameter tuning mode")
    parser.add_argument("--detailed", action="store_true", help="Show detailed breakdowns for all scenarios")
    args = parser.parse_args()

    current_params = CurrentParams()
    proposed_params = ProposedParams()
    scenarios = get_scenarios()

    if args.tune:
        interactive_tune()
        return

    # Always show the comparison table
    print_comparison_table(scenarios, current_params, proposed_params)

    if args.detailed:
        print("\n" + "=" * 100)
        print("DETAILED BREAKDOWNS")
        print("=" * 100)
        for s in scenarios:
            print_detailed_breakdown(s, current_params, proposed_params)

    if args.logbook:
        print_logbook_averages(current_params, proposed_params)

    if args.daily:
        print_daily_curve(current_params, proposed_params)

    if not args.daily and not args.detailed and not args.logbook:
        # Show a few key detailed breakdowns by default
        key_names = [
            "No logs — morning peak (9AM)",
            "Good day — morning (9AM)",
            "Bad day — afternoon (3PM, poor sleep)",
            "Sleep debt — 4h debt, morning",
        ]
        print("\n" + "=" * 100)
        print("KEY DETAILED BREAKDOWNS")
        print("=" * 100)
        for s in scenarios:
            if s.name in key_names:
                print_detailed_breakdown(s, current_params, proposed_params)

        print("\n" + "─" * 80)
        print("  Run with --daily for 24-hour curves, --detailed for all breakdowns,")
        print("  or --tune for interactive parameter tuning.")
        print("─" * 80)


if __name__ == "__main__":
    main()
