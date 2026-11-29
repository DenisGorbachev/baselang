module

public import Mathlib.Analysis.Complex.ExponentialBounds
public import Mathlib.Analysis.SpecialFunctions.Pow.Real
public import Mathlib.Probability.Distributions.Poisson.Basic

@[expose] public section

open Real Set Filter MeasureTheory ProbabilityTheory
open scoped NNReal Topology Nat

noncomputable section

namespace Aave

abbrev PosReal :=
  {x : ℝ // 0 < x}

abbrev Severity :=
  Ioc (0 : ℝ) 1

abbrev Accrual :=
  Ici (1 : ℝ)

def PosReal.toNNReal (x : PosReal) : ℝ≥0 :=
  ⟨x, x.2.le⟩

@[simp]
theorem PosReal.coe_toNNReal (x : PosReal) : (x.toNNReal : ℝ) = x :=
  rfl

section Poisson

variable (r : ℝ≥0)

theorem integral_pow_poissonMeasure (z : ℝ) : ∫ k, z ^ k ∂Po(r) = exp (r * (z - 1)) := by
  have h := (NormedSpace.expSeries_div_hasSum_exp ((r : ℝ) * z)).mul_left (exp (-r))
  rw [← exp_eq_exp_ℝ, ← exp_add] at h
  rw [integral_poissonMeasure]
  convert h.tsum_eq using 1
  · exact tsum_congr fun k => by rw [smul_eq_mul, mul_pow]; ring
  · ring_nf

theorem integrable_pow_poissonMeasure (z : ℝ) : Integrable (fun k : ℕ => z ^ k) Po(r) :=
  .of_integral_ne_zero ((integral_pow_poissonMeasure r z).trans_ne (exp_pos _).ne')

theorem hasSum_natCast_poissonMeasure :
    HasSum (fun n : ℕ => exp (-r) * r ^ n / n ! * n) r := by
  rw [← hasSum_nat_add_iff' 1]
  convert (hasSum_one_poissonMeasure r).mul_left (r : ℝ) using 1
  · ext k
    rw [Nat.factorial_succ]
    push_cast
    field_simp
    ring
  · simp

theorem integral_natCast_poissonMeasure : ∫ k, (k : ℝ) ∂Po(r) = r :=
  (integral_poissonMeasure r _).trans (hasSum_natCast_poissonMeasure r).tsum_eq

theorem integrable_natCast_poissonMeasure : Integrable (fun k : ℕ => (k : ℝ)) Po(r) :=
  integrable_poissonMeasure_iff.mpr (by simpa using (hasSum_natCast_poissonMeasure r).summable)

end Poisson

section Entropy

def entropyRate (lam x : ℝ) : ℝ :=
  x * log (x / lam) - x + lam

@[simp]
theorem entropyRate_self (lam : ℝ) : entropyRate lam lam = 0 := by
  rcases eq_or_ne lam 0 with rfl | h <;> simp [entropyRate, *]

theorem entropyRate_nonneg (lam : PosReal) (x : ℝ≥0) : 0 ≤ entropyRate lam x := by
  rcases x.coe_nonneg.eq_or_lt with hx | hx
  · rw [entropyRate, ← hx]
    simp [lam.2.le]
  · have hlog := log_le_sub_one_of_pos (div_pos lam.2 hx)
    rw [log_div lam.2.ne' hx.ne', div_sub_one hx.ne', le_div_iff₀ hx] at hlog
    rw [entropyRate, log_div hx.ne' lam.2.ne']
    linarith

end Entropy

structure Market where
  yield : PosReal
  severity : Severity

namespace Market

variable (m : Market)

theorem yield_pos : 0 < (m.yield : ℝ) :=
  m.yield.2

theorem severity_pos : 0 < (m.severity : ℝ) :=
  m.severity.2.1

theorem severity_le_one : (m.severity : ℝ) ≤ 1 :=
  m.severity.2.2

section Growth

structure Admissible (w : ℝ) : Prop where
  nonneg : 0 ≤ w
  le_one : w ≤ 1
  survives : w * m.severity < 1

abbrev Weight :=
  {w : ℝ // m.Admissible w}

def growth (lam w : ℝ) : ℝ :=
  w * m.yield + lam * log (1 - w * m.severity)

def meanGrowth (lam w : ℝ) : ℝ :=
  w * (m.yield - lam * m.severity)

def marginal (lam w : ℝ) : ℝ :=
  m.yield - lam * m.severity / (1 - w * m.severity)

def stationary (lam : ℝ) : ℝ :=
  1 / m.severity - lam / m.yield

def kelly (lam : PosReal) : m.Weight :=
  ⟨max 0 (min 1 (m.stationary lam)), le_max_left _ _, max_le zero_le_one (min_le_left _ _),
    (lt_div_iff₀ m.severity_pos).mp (max_lt (one_div_pos.mpr m.severity_pos)
      (min_lt_of_right_lt (sub_lt_self _ (div_pos lam.2 m.yield_pos))))⟩

def impliedHazard (w : m.Weight) : PosReal :=
  ⟨m.yield * (1 - w * m.severity) / m.severity,
    div_pos (mul_pos m.yield_pos (sub_pos.mpr w.2.survives)) m.severity_pos⟩

theorem coe_kelly (lam : PosReal) : (m.kelly lam : ℝ) = max 0 (min 1 (m.stationary lam)) :=
  rfl

theorem admissible_zero : m.Admissible 0 :=
  ⟨le_rfl, zero_le_one, by simp⟩

@[simp]
theorem growth_zero (lam : ℝ) : m.growth lam 0 = 0 := by
  simp [growth]

theorem hasDerivAt_growth (lam : ℝ) (v : m.Weight) :
    HasDerivAt (m.growth lam) (m.marginal lam v) v := by
  have h := ((((hasDerivAt_id (v : ℝ)).mul_const (m.severity : ℝ)).const_sub 1).log
    (sub_pos.mpr v.2.survives).ne').const_mul lam
  refine (((hasDerivAt_id (v : ℝ)).mul_const (m.yield : ℝ)).add h).congr_deriv ?_
  simp only [marginal, id]
  ring

theorem marginal_eq (lam : ℝ) (v : m.Weight) :
    m.marginal lam v =
      m.yield * m.severity / (1 - v * m.severity) * (m.stationary lam - v) := by
  have hy := m.yield_pos.ne'
  have hs := m.severity_pos.ne'
  have hd := (sub_pos.mpr v.2.survives).ne'
  rw [marginal, stationary, div_mul_eq_mul_div, eq_div_iff hd, sub_mul, div_mul_cancel₀ _ hd]
  field_simp
  ring

theorem growth_lt_tangent (lam : PosReal) {w v : m.Weight} (hne : w ≠ v) :
    m.growth lam w < m.growth lam v + (w - v) * m.marginal lam v := by
  have hw := sub_pos.mpr w.2.survives
  have hv := sub_pos.mpr v.2.survives
  have hratio : ((1 - w * m.severity) / (1 - v * m.severity) : ℝ) ≠ 1 := fun h =>
    hne (Subtype.ext (mul_right_cancel₀ m.severity_pos.ne'
      (by linarith [(div_eq_one_iff_eq hv.ne').mp h])))
  have hlog := log_lt_sub_one_of_pos (div_pos hw hv) hratio
  rw [log_div hw.ne' hv.ne', div_sub_one hv.ne'] at hlog
  have hmul := mul_lt_mul_of_pos_left hlog lam.2
  unfold growth marginal
  linear_combination hmul

theorem sub_kelly_mul_stationary_sub_kelly_nonpos (lam : PosReal) (w : m.Weight) :
    ((w : ℝ) - m.kelly lam) * (m.stationary lam - m.kelly lam) ≤ 0 := by
  rw [coe_kelly]
  rcases le_total (m.stationary lam) 0 with h0 | h0
  · rw [min_eq_right (h0.trans zero_le_one), max_eq_left h0]
    exact mul_nonpos_of_nonneg_of_nonpos (by linarith [w.2.nonneg]) (by linarith)
  · rcases le_total (m.stationary lam) 1 with h1 | h1
    · rw [min_eq_right h1, max_eq_right h0]
      simp
    · rw [min_eq_left h1, max_eq_right zero_le_one]
      exact mul_nonpos_of_nonpos_of_nonneg (by linarith [w.2.le_one]) (by linarith)

theorem growth_lt_growth_kelly (lam : PosReal) {w : m.Weight} (hne : w ≠ m.kelly lam) :
    m.growth lam w < m.growth lam (m.kelly lam) := by
  have hkkt : ((w : ℝ) - m.kelly lam) * m.marginal lam (m.kelly lam) ≤ 0 := by
    rw [marginal_eq, mul_left_comm]
    exact mul_nonpos_of_nonneg_of_nonpos
      (div_pos (mul_pos m.yield_pos m.severity_pos) (sub_pos.mpr (m.kelly lam).2.survives)).le
      (m.sub_kelly_mul_stationary_sub_kelly_nonpos lam w)
  linarith [m.growth_lt_tangent lam hne]

theorem growth_le_growth_kelly (lam : PosReal) (w : m.Weight) :
    m.growth lam w ≤ m.growth lam (m.kelly lam) := by
  rcases eq_or_ne w (m.kelly lam) with h | h
  · rw [← h]
  · exact (m.growth_lt_growth_kelly lam h).le

theorem kelly_pos_iff (lam : PosReal) :
    0 < (m.kelly lam : ℝ) ↔ (lam * m.severity : ℝ) < m.yield := by
  simp only [coe_kelly, stationary, lt_max_iff, lt_irrefl, false_or, lt_min_iff, zero_lt_one,
    true_and, sub_pos, div_lt_div_iff₀ m.yield_pos m.severity_pos, one_mul]

theorem kelly_of_severity_eq_one (lam : PosReal) (h : m.severity = 1) :
    (m.kelly lam : ℝ) = max 0 (1 - lam / m.yield : ℝ) := by
  rw [coe_kelly, stationary, h, Ioc.coe_one, div_one,
    min_eq_right (sub_le_self 1 (div_pos lam.2 m.yield_pos).le)]

theorem exists_growth_pos_iff (lam : PosReal) :
    (∃ w : m.Weight, 0 < m.growth lam w) ↔ (lam * m.severity : ℝ) < m.yield := by
  rw [← m.kelly_pos_iff]
  refine ⟨fun ⟨w, hpos⟩ => ?_, fun h => ⟨m.kelly lam, ?_⟩⟩
  · by_contra h
    have hle := m.growth_le_growth_kelly lam w
    rw [le_antisymm (not_lt.mp h) (m.kelly lam).2.nonneg, growth_zero] at hle
    exact hpos.not_ge hle
  · simpa using m.growth_lt_growth_kelly lam (w := ⟨0, m.admissible_zero⟩)
      fun h0 => h.ne (congrArg Subtype.val h0)

theorem growth_lt_meanGrowth (lam : PosReal) {w : m.Weight} (hne : (w : ℝ) ≠ 0) :
    m.growth lam w < m.meanGrowth lam w := by
  simpa [marginal, meanGrowth] using m.growth_lt_tangent lam (v := ⟨0, m.admissible_zero⟩)
    fun h => hne (congrArg Subtype.val h)

theorem kelly_impliedHazard (w : m.Weight) : m.kelly (m.impliedHazard w) = w := by
  have hy := m.yield_pos.ne'
  have hs := m.severity_pos.ne'
  have h : m.stationary (m.impliedHazard w) = w := by
    simp only [stationary, impliedHazard]
    field_simp
    ring
  exact Subtype.ext (by rw [coe_kelly, h, min_eq_right w.2.le_one, max_eq_right w.2.nonneg])

theorem intervalIntegral_growth_le_intervalIntegral_growth_kelly (M : ℝ → Market)
    (lam : ℝ → PosReal) (w : ∀ t, (M t).Weight) {a b : ℝ} (hab : a ≤ b)
    (hw : IntervalIntegrable (fun t => (M t).growth (lam t) (w t)) volume a b)
    (hk : IntervalIntegrable (fun t => (M t).growth (lam t) ((M t).kelly (lam t))) volume a b) :
    ∫ t in a..b, (M t).growth (lam t) (w t) ≤
      ∫ t in a..b, (M t).growth (lam t) ((M t).kelly (lam t)) :=
  intervalIntegral.integral_mono_on hab hw hk fun t _ =>
    (M t).growth_le_growth_kelly (lam t) (w t)

end Growth

section Rebalance

variable (lam : PosReal) (t : ℝ≥0)

def rebalancedWealth (w t : ℝ) (k : ℕ) : ℝ :=
  exp (w * m.yield * t) * (1 - w * m.severity) ^ k

theorem integral_rebalancedWealth (w : ℝ) :
    ∫ k, m.rebalancedWealth w t k ∂Po(lam.toNNReal * t) = exp (t * m.meanGrowth lam w) := by
  unfold rebalancedWealth meanGrowth
  rw [integral_const_mul, integral_pow_poissonMeasure, ← exp_add, NNReal.coe_mul,
    PosReal.coe_toNNReal]
  ring_nf

theorem integral_log_rebalancedWealth (w : m.Weight) :
    ∫ k, log (m.rebalancedWealth w t k) ∂Po(lam.toNNReal * t) = t * m.growth lam w := by
  have hlog (k : ℕ) : log (m.rebalancedWealth w t k) =
      w * m.yield * t + k * log (1 - w * m.severity) := by
    rw [rebalancedWealth, log_mul (exp_pos _).ne' (pow_pos (sub_pos.mpr w.2.survives) k).ne',
      log_exp, log_pow]
  simp_rw [hlog]
  rw [integral_add (integrable_const _) ((integrable_natCast_poissonMeasure _).mul_const _),
    integral_const, integral_mul_const, integral_natCast_poissonMeasure]
  simp only [probReal_univ, one_smul, NNReal.coe_mul, PosReal.coe_toNNReal, growth]
  ring

end Rebalance

section Ambiguity

variable {Λ : Set ℝ} {lo hi α : ℝ}

def worstGrowth (Λ : Set ℝ) (w : ℝ) : ℝ :=
  sInf ((m.growth · w) '' Λ)

def bestGrowth (Λ : Set ℝ) (w : ℝ) : ℝ :=
  sSup ((m.growth · w) '' Λ)

def hurwicz (α : ℝ) (Λ : Set ℝ) (w : ℝ) : ℝ :=
  α * m.worstGrowth Λ w + (1 - α) * m.bestGrowth Λ w

theorem growth_anti (w : m.Weight) : Antitone (m.growth · w) := fun _ _ h =>
  add_le_add_right (mul_le_mul_of_nonpos_right h (log_nonpos (sub_pos.mpr w.2.survives).le
    (sub_le_self 1 (mul_nonneg w.2.nonneg m.severity_pos.le)))) _

theorem worstGrowth_eq (w : m.Weight) (hhi : IsGreatest Λ hi) :
    m.worstGrowth Λ w = m.growth hi w :=
  (((m.growth_anti w).antitoneOn _).map_isGreatest hhi).csInf_eq

theorem bestGrowth_eq (w : m.Weight) (hlo : IsLeast Λ lo) :
    m.bestGrowth Λ w = m.growth lo w :=
  (((m.growth_anti w).antitoneOn _).map_isLeast hlo).csSup_eq

theorem hurwicz_eq (α : ℝ) (w : m.Weight) (hlo : IsLeast Λ lo) (hhi : IsGreatest Λ hi) :
    m.hurwicz α Λ w = m.growth (α * hi + (1 - α) * lo) w := by
  rw [hurwicz, m.worstGrowth_eq w hhi, m.bestGrowth_eq w hlo]
  unfold growth
  ring

theorem worstGrowth_le_worstGrowth_kelly (hi : PosReal) (hhi : IsGreatest Λ (hi : ℝ))
    (w : m.Weight) : m.worstGrowth Λ w ≤ m.worstGrowth Λ (m.kelly hi) := by
  rw [m.worstGrowth_eq w hhi, m.worstGrowth_eq (m.kelly hi) hhi]
  exact m.growth_le_growth_kelly hi w

theorem hurwicz_le_hurwicz_kelly (lam : PosReal) (hlam : α * hi + (1 - α) * lo = lam)
    (hlo : IsLeast Λ lo) (hhi : IsGreatest Λ hi) (w : m.Weight) :
    m.hurwicz α Λ w ≤ m.hurwicz α Λ (m.kelly lam) := by
  rw [m.hurwicz_eq α w hlo hhi, m.hurwicz_eq α (m.kelly lam) hlo hhi, hlam]
  exact m.growth_le_growth_kelly lam w

theorem exists_unanimous_improvement_iff (hi : PosReal) (hhi : IsGreatest Λ (hi : ℝ)) :
    (∃ w : m.Weight, ∀ lam ∈ Λ, m.growth lam 0 < m.growth lam w) ↔
      (hi * m.severity : ℝ) < m.yield := by
  rw [← m.exists_growth_pos_iff hi]
  simp only [growth_zero]
  exact exists_congr fun w =>
    ⟨fun H => H hi hhi.1, fun h lam hlam => h.trans_le (m.growth_anti w (hhi.2 hlam))⟩

theorem integral_growth (μ : Measure ℝ) [IsProbabilityMeasure μ]
    (hμ : Integrable (fun lam : ℝ => lam) μ) (w : ℝ) :
    ∫ lam, m.growth lam w ∂μ = m.growth (∫ lam, lam ∂μ) w := by
  unfold growth
  rw [integral_add (integrable_const _) (hμ.mul_const _), integral_const, integral_mul_const]
  simp

theorem integral_growth_le_integral_growth_kelly (μ : Measure ℝ) [IsProbabilityMeasure μ]
    (mean : PosReal) (hmean : ∫ lam, lam ∂μ = mean) (w : m.Weight) :
    ∫ lam, m.growth lam w ∂μ ≤ ∫ lam, m.growth lam (m.kelly mean) ∂μ := by
  have hμ : Integrable (fun lam : ℝ => lam) μ := by
    by_contra h
    exact mean.2.ne' (hmean ▸ integral_undef h)
  rw [m.integral_growth μ hμ, m.integral_growth μ hμ, hmean]
  exact m.growth_le_growth_kelly mean w

end Ambiguity

section Robustness

variable (θ lam : PosReal)

def penalizedGrowth (θ lam x w : ℝ) : ℝ :=
  m.growth x w + θ * entropyRate lam x

def worstHazard (w : m.Weight) : PosReal :=
  ⟨lam * (1 - w * m.severity) ^ (-1 / (θ : ℝ)),
    mul_pos lam.2 (rpow_pos_of_pos (sub_pos.mpr w.2.survives) _)⟩

def robustGrowth (w : m.Weight) : ℝ :=
  w * m.yield + θ * (lam - m.worstHazard θ lam w)

theorem coe_worstHazard (w : m.Weight) :
    (m.worstHazard θ lam w : ℝ) = lam * (1 - w * m.severity) ^ (-1 / (θ : ℝ)) :=
  rfl

theorem le_worstHazard (w : m.Weight) : lam ≤ m.worstHazard θ lam w :=
  Subtype.coe_le_coe.mp (le_mul_of_one_le_right lam.2.le (one_le_rpow_of_pos_of_le_one_of_nonpos
    (sub_pos.mpr w.2.survives) (sub_le_self 1 (mul_nonneg w.2.nonneg m.severity_pos.le))
    (div_nonpos_of_nonpos_of_nonneg (by norm_num) θ.2.le)))

theorem log_worstHazard (w : m.Weight) :
    θ * log (m.worstHazard θ lam w) = θ * log lam - log (1 - w * m.severity) := by
  have hθ := θ.2.ne'
  have hpos := sub_pos.mpr w.2.survives
  rw [coe_worstHazard, log_mul lam.2.ne' (rpow_pos_of_pos hpos _).ne', log_rpow hpos]
  field_simp
  ring

theorem penalizedGrowth_eq (x : ℝ≥0) (w : m.Weight) :
    m.penalizedGrowth θ lam x w =
      m.robustGrowth θ lam w + θ * entropyRate (m.worstHazard θ lam w) x := by
  rcases x.coe_nonneg.eq_or_lt with hx | hx
  · simp only [penalizedGrowth, robustGrowth, growth, entropyRate, ← hx]
    ring
  · rw [penalizedGrowth, robustGrowth, growth, entropyRate, entropyRate, log_div hx.ne' lam.2.ne',
      log_div hx.ne' (m.worstHazard θ lam w).2.ne']
    linear_combination (x : ℝ) * m.log_worstHazard θ lam w

theorem penalizedGrowth_worstHazard (w : m.Weight) :
    m.penalizedGrowth θ lam (m.worstHazard θ lam w) w = m.robustGrowth θ lam w := by
  simpa using m.penalizedGrowth_eq θ lam (m.worstHazard θ lam w).toNNReal w

theorem isLeast_penalizedGrowth (w : m.Weight) :
    IsLeast ((m.penalizedGrowth θ lam · w) '' Ici 0) (m.robustGrowth θ lam w) :=
  ⟨⟨_, (m.worstHazard θ lam w).2.le, m.penalizedGrowth_worstHazard θ lam w⟩,
    forall_mem_image.mpr fun x hx =>
      (le_add_of_nonneg_right (mul_nonneg θ.2.le (entropyRate_nonneg _ ⟨x, hx⟩))).trans_eq
        (m.penalizedGrowth_eq θ lam ⟨x, hx⟩ w).symm⟩

theorem robustGrowth_le_growth (w : m.Weight) : m.robustGrowth θ lam w ≤ m.growth lam w := by
  simpa [penalizedGrowth] using (m.isLeast_penalizedGrowth θ lam w).2 ⟨lam, lam.2.le, rfl⟩

theorem robustGrowth_le_robustGrowth_of_kelly_worstHazard_eq {v : m.Weight}
    (hfix : m.kelly (m.worstHazard θ lam v) = v) (w : m.Weight) :
    m.robustGrowth θ lam w ≤ m.robustGrowth θ lam v := by
  have hk := m.growth_le_growth_kelly (m.worstHazard θ lam v) w
  rw [hfix] at hk
  calc m.robustGrowth θ lam w ≤ m.penalizedGrowth θ lam (m.worstHazard θ lam v) w :=
        (m.isLeast_penalizedGrowth θ lam w).2 ⟨_, (m.worstHazard θ lam v).2.le, rfl⟩
    _ ≤ m.penalizedGrowth θ lam (m.worstHazard θ lam v) v := add_le_add_left hk _
    _ = m.robustGrowth θ lam v := m.penalizedGrowth_worstHazard θ lam v

theorem neg_mul_log_integral_rebalancedWealth_rpow (t : ℝ≥0) (w : m.Weight) :
    -θ * log (∫ k, m.rebalancedWealth w t k ^ (-1 / (θ : ℝ)) ∂Po(lam.toNNReal * t)) =
      t * m.robustGrowth θ lam w := by
  have hθ := θ.2.ne'
  have hpos := sub_pos.mpr w.2.survives
  have hrpow (k : ℕ) : m.rebalancedWealth w t k ^ (-1 / (θ : ℝ)) =
      exp ((w : ℝ) * m.yield * t) ^ (-1 / (θ : ℝ)) *
        ((1 - w * m.severity : ℝ) ^ (-1 / (θ : ℝ))) ^ k := by
    rw [rebalancedWealth, mul_rpow (exp_pos _).le (pow_nonneg hpos.le k), ← rpow_natCast,
      ← rpow_natCast, ← rpow_mul hpos.le, ← rpow_mul hpos.le, mul_comm (k : ℝ)]
  simp_rw [hrpow]
  rw [integral_const_mul, integral_pow_poissonMeasure,
    log_mul (rpow_pos_of_pos (exp_pos _) _).ne' (exp_pos _).ne', log_rpow (exp_pos _), log_exp,
    log_exp, robustGrowth, coe_worstHazard, NNReal.coe_mul, PosReal.coe_toNNReal]
  field_simp
  ring

end Robustness

section Diversification

def pool (n : ℕ+) : Market where
  yield := m.yield
  severity := ⟨m.severity / n, div_pos m.severity_pos (Nat.cast_pos.mpr n.pos),
    (div_le_self m.severity_pos.le (Nat.one_le_cast.mpr n.pos)).trans m.severity_le_one⟩

def poolWeight (n : ℕ+) (w : m.Weight) : (m.pool n).Weight :=
  ⟨w, w.2.nonneg, w.2.le_one, (mul_le_mul_of_nonneg_left (div_le_self m.severity_pos.le
    (Nat.one_le_cast.mpr n.pos)) w.2.nonneg).trans_lt w.2.survives⟩

def poolHazard (n : ℕ+) (lam : PosReal) : PosReal :=
  ⟨n * lam, mul_pos (Nat.cast_pos.mpr n.pos) lam.2⟩

theorem growth_le_growth_pool (n : ℕ+) (lam : PosReal) (w : m.Weight) :
    m.growth lam w ≤ (m.pool n).growth (poolHazard n lam) w := by
  have hn : (0 : ℝ) < n := Nat.cast_pos.mpr n.pos
  have hx := mul_nonneg w.2.nonneg m.severity_pos.le
  have hbernoulli := one_add_mul_le_pow (a := -((w : ℝ) * m.severity / n))
    (by linarith [div_le_self hx (Nat.one_le_cast.mpr n.pos), w.2.survives]) n
  rw [mul_neg, mul_div_cancel₀ _ hn.ne', ← sub_eq_add_neg, ← sub_eq_add_neg] at hbernoulli
  have hlog := log_le_log (sub_pos.mpr w.2.survives) hbernoulli
  rw [log_pow] at hlog
  simp only [growth, pool, poolHazard, mul_div_assoc']
  linear_combination mul_le_mul_of_nonneg_left hlog lam.2.le

theorem growth_kelly_le_growth_kelly_pool (n : ℕ+) (lam : PosReal) :
    m.growth lam (m.kelly lam) ≤
      (m.pool n).growth (poolHazard n lam) ((m.pool n).kelly (poolHazard n lam)) :=
  (m.growth_le_growth_pool n lam (m.kelly lam)).trans
    ((m.pool n).growth_le_growth_kelly (poolHazard n lam) (m.poolWeight n (m.kelly lam)))

end Diversification

section Horizon

def accrual (M : ℝ → Market) (T : ℝ≥0) : Accrual :=
  ⟨exp (∫ t in (0 : ℝ)..T, (M t).yield),
    one_le_exp (intervalIntegral.integral_nonneg T.coe_nonneg fun t _ => (M t).yield_pos.le)⟩

def holdWealth (w a : ℝ) (k : ℕ) : ℝ :=
  1 - w + w * a * (1 - m.severity) ^ k

theorem coe_accrual_const (T : ℝ≥0) : (accrual (fun _ => m) T : ℝ) = exp (T * m.yield) := by
  simp [accrual]

theorem holdWealth_mem_Icc (w : unitInterval) (a : Accrual) (k : ℕ) :
    m.holdWealth w a k ∈ Icc (1 - w : ℝ) (1 - w + w * a) := by
  have hstake : (0 : ℝ) ≤ w * a := mul_nonneg w.2.1 (zero_le_one.trans a.2)
  have hpow0 : 0 ≤ (1 - m.severity : ℝ) ^ k := pow_nonneg (sub_nonneg.mpr m.severity_le_one) k
  have hpow1 : (1 - m.severity : ℝ) ^ k ≤ 1 :=
    pow_le_one₀ (sub_nonneg.mpr m.severity_le_one) (sub_le_self 1 m.severity_pos.le)
  exact ⟨le_add_of_nonneg_right (mul_nonneg hstake hpow0),
    add_le_add_right (mul_le_of_le_one_right hstake hpow1) _⟩

theorem integral_holdWealth (lam : PosReal) (t : ℝ≥0) (w a : ℝ) :
    ∫ k, m.holdWealth w a k ∂Po(lam.toNNReal * t) =
      1 - w + w * a * exp (-(lam * m.severity * t)) := by
  unfold holdWealth
  rw [integral_add (integrable_const _) ((integrable_pow_poissonMeasure _ _).const_mul _),
    integral_const, integral_const_mul, integral_pow_poissonMeasure]
  simp only [probReal_univ, one_smul, NNReal.coe_mul, PosReal.coe_toNNReal]
  ring_nf

end Horizon

section Regret

inductive Scenario
  | calm
  | exploit

def payoff (w a : ℝ) : Scenario → ℝ
  | .calm => m.holdWealth w a 0
  | .exploit => m.holdWealth w a 1

def regret (w a : ℝ) (s : Scenario) : ℝ :=
  max (m.payoff 0 a s) (m.payoff 1 a s) - m.payoff w a s

def maxRegret (w a : ℝ) : ℝ :=
  max (m.regret w a .calm) (m.regret w a .exploit)

def minimaxWeight (a : ℝ) : ℝ :=
  (a - 1) / (a * m.severity)

theorem regret_nonneg (w : unitInterval) (a : ℝ) (s : Scenario) : 0 ≤ m.regret w a s := by
  have haffine : m.payoff w a s = (1 - w) * m.payoff 0 a s + w * m.payoff 1 a s := by
    cases s <;> simp only [payoff, holdWealth] <;> ring
  rw [regret, haffine, sub_nonneg]
  nlinarith [mul_nonneg (sub_nonneg.mpr w.2.2) (sub_nonneg.mpr (le_max_left (m.payoff 0 a s)
    (m.payoff 1 a s))), mul_nonneg w.2.1 (sub_nonneg.mpr (le_max_right (m.payoff 0 a s)
    (m.payoff 1 a s)))]

theorem minimaxWeight_mem_Icc (a : Accrual) (h : (a * (1 - m.severity) : ℝ) ≤ 1) :
    m.minimaxWeight a ∈ Icc (0 : ℝ) 1 := by
  have hden : (0 : ℝ) < a * m.severity := mul_pos (zero_lt_one.trans_le a.2) m.severity_pos
  exact ⟨div_nonneg (sub_nonneg.mpr a.2) hden.le, (div_le_one hden).mpr (by linarith)⟩

theorem maxRegret_minimaxWeight_le (a : Accrual) (h : (a * (1 - m.severity) : ℝ) ≤ 1) (w : ℝ) :
    m.maxRegret (m.minimaxWeight a) a ≤ m.maxRegret w a := by
  have ha : (1 : ℝ) ≤ a := a.2
  have ha0 : (a : ℝ) ≠ 0 := (zero_lt_one.trans_le ha).ne'
  have hs := m.severity_pos.ne'
  have hcalm (v : ℝ) : m.regret v a .calm = (1 - v) * (a - 1) := by
    simp only [regret, payoff, holdWealth, pow_zero, mul_one, sub_zero, zero_mul, add_zero,
      sub_self, zero_add, one_mul, max_eq_right ha]
    ring
  have hexploit (v : ℝ) : m.regret v a .exploit = v * (1 - a * (1 - m.severity)) := by
    simp only [regret, payoff, holdWealth, pow_one, sub_zero, zero_mul, add_zero, sub_self,
      zero_add, one_mul, max_eq_left h]
    ring
  have hequal : (1 - m.minimaxWeight a) * (a - 1) =
      m.minimaxWeight a * (1 - a * (1 - m.severity)) := by
    rw [minimaxWeight]
    field_simp
    ring
  rw [maxRegret, maxRegret, hcalm, hexploit, hcalm, hexploit, hequal, max_self, le_max_iff]
  rcases le_total w (m.minimaxWeight a) with hw | hw
  · exact .inl (hequal ▸ mul_le_mul_of_nonneg_right (by linarith) (by linarith))
  · exact .inr (mul_le_mul_of_nonneg_right hw (by linarith))

end Regret

end Market

section Record

variable (lam : PosReal) (t : ℝ≥0) (α : PosReal)

def survival : ℝ :=
  Po(lam.toNNReal * t).real {0}

theorem survival_eq : survival lam t = exp (-(lam * t)) := by
  simp [survival, poissonMeasure_real_singleton]

theorem survival_lt_iff : survival lam t < α ↔ -log α < lam * t := by
  rw [survival_eq, ← lt_log_iff_exp_lt α.2, neg_lt]

theorem forall_survival_lt_iff :
    (∀ lam' : PosReal, lam ≤ lam' → survival lam' t < α) ↔ -log α < lam * t := by
  simp only [survival_lt_iff]
  exact ⟨fun h => h lam le_rfl, fun h lam' hle =>
    h.trans_le (mul_le_mul_of_nonneg_right (Subtype.coe_le_coe.mpr hle) t.coe_nonneg)⟩

theorem log_twenty_lt_three : log 20 < 3 := by
  rw [log_lt_iff_lt_exp (by norm_num)]
  calc (20 : ℝ) < 2.7182818283 ^ 3 := by norm_num
    _ < exp 1 ^ 3 := pow_lt_pow_left₀ exp_one_gt_d9 (by norm_num) (by norm_num)
    _ = exp 3 := by rw [exp_one_pow]; norm_num

theorem survival_lt_of_three_le (h : (3 : ℝ) ≤ lam * t) : survival lam t < 1 / 20 :=
  (survival_lt_iff lam t ⟨1 / 20, by norm_num⟩).mpr
    (by simpa using log_twenty_lt_three.trans_le h)

theorem tendsto_survival : Tendsto (survival lam) atTop (𝓝 0) :=
  (tendsto_exp_neg_atTop_nhds_zero.comp ((NNReal.tendsto_coe_atTop.mpr tendsto_id).const_mul_atTop
    lam.2)).congr fun _ => (survival_eq lam _).symm

end Record

end Aave
