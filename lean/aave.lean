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

abbrev Weight :=
  Ico (0 : ℝ) 1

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

variable (θ lam : PosReal) (w : Weight)

def worstHazard : PosReal :=
  ⟨lam * (1 - w) ^ (-1 / (θ : ℝ)), mul_pos lam.2 (rpow_pos_of_pos (sub_pos.mpr w.2.2) _)⟩

theorem coe_worstHazard : (worstHazard θ lam w : ℝ) = lam * (1 - w) ^ (-1 / (θ : ℝ)) :=
  rfl

theorem le_worstHazard : lam ≤ worstHazard θ lam w :=
  Subtype.coe_le_coe.mp (le_mul_of_one_le_right lam.2.le (one_le_rpow_of_pos_of_le_one_of_nonpos
    (sub_pos.mpr w.2.2) (sub_le_self 1 w.2.1)
    (div_nonpos_of_nonpos_of_nonneg (by norm_num) θ.2.le)))

theorem log_worstHazard :
    θ * log (worstHazard θ lam w) = θ * log lam - log (1 - w) := by
  have hθ := θ.2.ne'
  have hpos := sub_pos.mpr w.2.2
  rw [coe_worstHazard, log_mul lam.2.ne' (rpow_pos_of_pos hpos _).ne', log_rpow hpos]
  field_simp
  ring

end Entropy

structure Market where
  yield : PosReal

namespace Market

variable (m : Market)

theorem yield_pos : 0 < (m.yield : ℝ) :=
  m.yield.2

section Growth

def growth (lam w : ℝ) : ℝ :=
  w * m.yield + lam * log (1 - w)

def meanGrowth (lam w : ℝ) : ℝ :=
  w * (m.yield - lam)

def marginal (lam w : ℝ) : ℝ :=
  m.yield - lam / (1 - w)

def stationary (lam : ℝ) : ℝ :=
  1 - lam / m.yield

def kelly (lam : PosReal) : Weight :=
  ⟨max 0 (m.stationary lam), le_max_left _ _,
    max_lt one_pos (sub_lt_self 1 (div_pos lam.2 m.yield_pos))⟩

def impliedHazard (w : Weight) : PosReal :=
  ⟨m.yield * (1 - w), mul_pos m.yield_pos (sub_pos.mpr w.2.2)⟩

theorem coe_kelly (lam : PosReal) : (m.kelly lam : ℝ) = max 0 (m.stationary lam) :=
  rfl

@[simp]
theorem growth_zero (lam : ℝ) : m.growth lam 0 = 0 := by
  simp [growth]

theorem hasDerivAt_growth (lam : ℝ) (v : Weight) :
    HasDerivAt (m.growth lam) (m.marginal lam v) v := by
  have h := (((hasDerivAt_id (v : ℝ)).const_sub 1).log (sub_pos.mpr v.2.2).ne').const_mul lam
  refine (((hasDerivAt_id (v : ℝ)).mul_const (m.yield : ℝ)).add h).congr_deriv ?_
  simp only [marginal, id]
  ring

theorem marginal_eq (lam : ℝ) (v : Weight) :
    m.marginal lam v = m.yield / (1 - v) * (m.stationary lam - v) := by
  have hy := m.yield_pos.ne'
  have hd := (sub_pos.mpr v.2.2).ne'
  rw [marginal, stationary, div_mul_eq_mul_div, eq_div_iff hd, sub_mul, div_mul_cancel₀ _ hd]
  field_simp
  ring

theorem growth_lt_tangent (lam : PosReal) {w v : Weight} (hne : w ≠ v) :
    m.growth lam w < m.growth lam v + (w - v) * m.marginal lam v := by
  have hw := sub_pos.mpr w.2.2
  have hv := sub_pos.mpr v.2.2
  have hratio : ((1 - w) / (1 - v) : ℝ) ≠ 1 := fun h =>
    hne (Subtype.ext (by linarith [(div_eq_one_iff_eq hv.ne').mp h]))
  have hlog := log_lt_sub_one_of_pos (div_pos hw hv) hratio
  rw [log_div hw.ne' hv.ne', div_sub_one hv.ne'] at hlog
  have hmul := mul_lt_mul_of_pos_left hlog lam.2
  unfold growth marginal
  linear_combination hmul

theorem sub_kelly_mul_stationary_sub_kelly_nonpos (lam : PosReal) (w : Weight) :
    ((w : ℝ) - m.kelly lam) * (m.stationary lam - m.kelly lam) ≤ 0 := by
  rw [coe_kelly]
  rcases le_total (m.stationary lam) 0 with h | h
  · rw [max_eq_left h]
    exact mul_nonpos_of_nonneg_of_nonpos (by linarith [w.2.1]) (by linarith)
  · rw [max_eq_right h]
    simp

theorem growth_lt_growth_kelly (lam : PosReal) {w : Weight} (hne : w ≠ m.kelly lam) :
    m.growth lam w < m.growth lam (m.kelly lam) := by
  have hkkt : ((w : ℝ) - m.kelly lam) * m.marginal lam (m.kelly lam) ≤ 0 := by
    rw [marginal_eq, mul_left_comm]
    exact mul_nonpos_of_nonneg_of_nonpos
      (div_pos m.yield_pos (sub_pos.mpr (m.kelly lam).2.2)).le
      (m.sub_kelly_mul_stationary_sub_kelly_nonpos lam w)
  linarith [m.growth_lt_tangent lam hne]

theorem growth_le_growth_kelly (lam : PosReal) (w : Weight) :
    m.growth lam w ≤ m.growth lam (m.kelly lam) := by
  rcases eq_or_ne w (m.kelly lam) with h | h
  · rw [← h]
  · exact (m.growth_lt_growth_kelly lam h).le

theorem kelly_pos_iff (lam : PosReal) : 0 < (m.kelly lam : ℝ) ↔ (lam : ℝ) < m.yield := by
  simp only [coe_kelly, stationary, lt_max_iff, lt_irrefl, false_or, sub_pos,
    div_lt_one m.yield_pos]

theorem exists_growth_pos_iff (lam : PosReal) :
    (∃ w : Weight, 0 < m.growth lam w) ↔ (lam : ℝ) < m.yield := by
  rw [← m.kelly_pos_iff]
  refine ⟨fun ⟨w, hpos⟩ => ?_, fun h => ⟨m.kelly lam, ?_⟩⟩
  · by_contra h
    have hle := m.growth_le_growth_kelly lam w
    rw [le_antisymm (not_lt.mp h) (m.kelly lam).2.1, growth_zero] at hle
    exact hpos.not_ge hle
  · simpa using m.growth_lt_growth_kelly lam (w := 0) fun h0 => h.ne (congrArg Subtype.val h0)

theorem growth_lt_meanGrowth (lam : PosReal) {w : Weight} (hne : w ≠ 0) :
    m.growth lam w < m.meanGrowth lam w := by
  simpa [marginal, meanGrowth] using m.growth_lt_tangent lam hne

theorem kelly_impliedHazard (w : Weight) : m.kelly (m.impliedHazard w) = w := by
  have hy := m.yield_pos.ne'
  have h : m.stationary (m.impliedHazard w) = w := by
    simp only [stationary, impliedHazard]
    field_simp
    ring
  exact Subtype.ext (by rw [coe_kelly, h, max_eq_right w.2.1])

theorem intervalIntegral_growth_le_intervalIntegral_growth_kelly (M : ℝ → Market)
    (lam : ℝ → PosReal) (w : ℝ → Weight) {a b : ℝ} (hab : a ≤ b)
    (hw : IntervalIntegrable (fun t => (M t).growth (lam t) (w t)) volume a b)
    (hk : IntervalIntegrable (fun t => (M t).growth (lam t) ((M t).kelly (lam t))) volume a b) :
    ∫ t in a..b, (M t).growth (lam t) (w t) ≤
      ∫ t in a..b, (M t).growth (lam t) ((M t).kelly (lam t)) :=
  intervalIntegral.integral_mono_on hab hw hk fun t _ =>
    (M t).growth_le_growth_kelly (lam t) (w t)

end Growth

section Rebalance

variable (lam : PosReal) (t : ℝ≥0)

def rebalancedWealth (w t : ℝ) (L : ℕ → ℝ) (k : ℕ) : ℝ :=
  exp (w * m.yield * t) * ∏ i ∈ Finset.range k, (1 - w * L i)

theorem rebalancedWealth_one (w t : ℝ) (k : ℕ) :
    m.rebalancedWealth w t 1 k = exp (w * m.yield * t) * (1 - w) ^ k := by
  simp [rebalancedWealth]

theorem rebalancedWealth_one_le (w : Weight) (t : ℝ) (L : ℕ → unitInterval) (k : ℕ) :
    m.rebalancedWealth w t 1 k ≤ m.rebalancedWealth w t (fun i => L i) k :=
  mul_le_mul_of_nonneg_left (Finset.prod_le_prod₀ (fun _ _ => by simpa using w.2.2.le)
    fun i _ => by simpa using sub_le_sub_left (mul_le_of_le_one_right w.2.1 (L i).2.2) 1)
    (exp_pos _).le

theorem integral_rebalancedWealth (w : ℝ) :
    ∫ k, m.rebalancedWealth w t 1 k ∂Po(lam.toNNReal * t) = exp (t * m.meanGrowth lam w) := by
  simp_rw [rebalancedWealth_one]
  rw [integral_const_mul, integral_pow_poissonMeasure, ← exp_add, NNReal.coe_mul,
    PosReal.coe_toNNReal, meanGrowth]
  ring_nf

theorem log_rebalancedWealth_one (w : Weight) (t : ℝ) (k : ℕ) :
    log (m.rebalancedWealth w t 1 k) = w * m.yield * t + k * log (1 - w) := by
  rw [rebalancedWealth_one, log_mul (exp_pos _).ne' (pow_pos (sub_pos.mpr w.2.2) k).ne', log_exp,
    log_pow]

theorem integral_log_rebalancedWealth (w : Weight) :
    ∫ k, log (m.rebalancedWealth w t 1 k) ∂Po(lam.toNNReal * t) = t * m.growth lam w := by
  simp_rw [log_rebalancedWealth_one]
  rw [integral_add (integrable_const _) ((integrable_natCast_poissonMeasure _).mul_const _),
    integral_const, integral_mul_const, integral_natCast_poissonMeasure]
  simp only [probReal_univ, one_smul, NNReal.coe_mul, PosReal.coe_toNNReal, growth]
  ring

theorem mul_growth_le_integral_log_rebalancedWealth (w : Weight) (L : ℕ → unitInterval) :
    t * m.growth lam w ≤
      ∫ k, log (m.rebalancedWealth w t (fun i => L i) k) ∂Po(lam.toNNReal * t) := by
  have hfloor : Integrable (fun k : ℕ => log (m.rebalancedWealth w t 1 k))
      Po(lam.toNNReal * t) := by
    simp_rw [log_rebalancedWealth_one]
    exact (integrable_const _).add ((integrable_natCast_poissonMeasure _).mul_const _)
  have hpos (k : ℕ) : 0 < m.rebalancedWealth w t 1 k := by
    rw [rebalancedWealth_one]
    exact mul_pos (exp_pos _) (pow_pos (sub_pos.mpr w.2.2) k)
  have hle (k : ℕ) : log (m.rebalancedWealth w t 1 k) ≤
      log (m.rebalancedWealth w t (fun i => L i) k) :=
    log_le_log (hpos k) (m.rebalancedWealth_one_le w t L k)
  have hceil (k : ℕ) : log (m.rebalancedWealth w t (fun i => L i) k) ≤ w * m.yield * t := by
    rw [← log_exp ((w : ℝ) * m.yield * t)]
    exact log_le_log ((hpos k).trans_le (m.rebalancedWealth_one_le w t L k))
      (mul_le_of_le_one_right (exp_pos _).le (Finset.prod_le_one₀
        (fun i _ => sub_nonneg.mpr ((mul_le_of_le_one_right w.2.1 (L i).2.2).trans w.2.2.le))
        fun i _ => sub_le_self 1 (mul_nonneg w.2.1 (L i).2.1)))
  rw [← m.integral_log_rebalancedWealth lam t w]
  refine integral_mono hfloor ?_ hle
  refine (hfloor.norm.add (integrable_const |(w : ℝ) * m.yield * t|)).mono'
    (Measurable.of_discrete.aestronglyMeasurable) (ae_of_all _ fun k => ?_)
  have hfloorAbs := neg_abs_le (log (m.rebalancedWealth w t 1 k))
  have hceilAbs := le_abs_self ((w : ℝ) * m.yield * t)
  simp only [Pi.add_apply, norm_eq_abs, abs_le]
  constructor <;> linarith [hle k, hceil k, abs_nonneg ((w : ℝ) * m.yield * t),
    abs_nonneg (log (m.rebalancedWealth w t 1 k))]

end Rebalance

section Ambiguity

variable {Λ : Set ℝ} {lo hi α : ℝ}

def worstGrowth (Λ : Set ℝ) (w : ℝ) : ℝ :=
  sInf ((m.growth · w) '' Λ)

def bestGrowth (Λ : Set ℝ) (w : ℝ) : ℝ :=
  sSup ((m.growth · w) '' Λ)

def hurwicz (α : ℝ) (Λ : Set ℝ) (w : ℝ) : ℝ :=
  α * m.worstGrowth Λ w + (1 - α) * m.bestGrowth Λ w

theorem growth_anti (w : Weight) : Antitone (m.growth · w) := fun _ _ h =>
  add_le_add_right (mul_le_mul_of_nonpos_right h
    (log_nonpos (sub_pos.mpr w.2.2).le (sub_le_self 1 w.2.1))) _

theorem worstGrowth_eq (w : Weight) (hhi : IsGreatest Λ hi) :
    m.worstGrowth Λ w = m.growth hi w :=
  (((m.growth_anti w).antitoneOn _).map_isGreatest hhi).csInf_eq

theorem bestGrowth_eq (w : Weight) (hlo : IsLeast Λ lo) :
    m.bestGrowth Λ w = m.growth lo w :=
  (((m.growth_anti w).antitoneOn _).map_isLeast hlo).csSup_eq

theorem hurwicz_eq (α : ℝ) (w : Weight) (hlo : IsLeast Λ lo) (hhi : IsGreatest Λ hi) :
    m.hurwicz α Λ w = m.growth (α * hi + (1 - α) * lo) w := by
  rw [hurwicz, m.worstGrowth_eq w hhi, m.bestGrowth_eq w hlo]
  unfold growth
  ring

theorem worstGrowth_le_worstGrowth_kelly (hi : PosReal) (hhi : IsGreatest Λ (hi : ℝ))
    (w : Weight) : m.worstGrowth Λ w ≤ m.worstGrowth Λ (m.kelly hi) := by
  rw [m.worstGrowth_eq w hhi, m.worstGrowth_eq (m.kelly hi) hhi]
  exact m.growth_le_growth_kelly hi w

theorem hurwicz_le_hurwicz_kelly (lam : PosReal) (hlam : α * hi + (1 - α) * lo = lam)
    (hlo : IsLeast Λ lo) (hhi : IsGreatest Λ hi) (w : Weight) :
    m.hurwicz α Λ w ≤ m.hurwicz α Λ (m.kelly lam) := by
  rw [m.hurwicz_eq α w hlo hhi, m.hurwicz_eq α (m.kelly lam) hlo hhi, hlam]
  exact m.growth_le_growth_kelly lam w

theorem exists_unanimous_improvement_iff (hi : PosReal) (hhi : IsGreatest Λ (hi : ℝ)) :
    (∃ w : Weight, ∀ lam ∈ Λ, m.growth lam 0 < m.growth lam w) ↔ (hi : ℝ) < m.yield := by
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
    (mean : PosReal) (hmean : ∫ lam, lam ∂μ = mean) (w : Weight) :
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

def robustGrowth (w : Weight) : ℝ :=
  w * m.yield + θ * (lam - worstHazard θ lam w)

theorem penalizedGrowth_eq (x : ℝ≥0) (w : Weight) :
    m.penalizedGrowth θ lam x w =
      m.robustGrowth θ lam w + θ * entropyRate (worstHazard θ lam w) x := by
  rcases x.coe_nonneg.eq_or_lt with hx | hx
  · simp only [penalizedGrowth, robustGrowth, growth, entropyRate, ← hx]
    ring
  · rw [penalizedGrowth, robustGrowth, growth, entropyRate, entropyRate, log_div hx.ne' lam.2.ne',
      log_div hx.ne' (worstHazard θ lam w).2.ne']
    linear_combination (x : ℝ) * log_worstHazard θ lam w

theorem penalizedGrowth_worstHazard (w : Weight) :
    m.penalizedGrowth θ lam (worstHazard θ lam w) w = m.robustGrowth θ lam w := by
  simpa using m.penalizedGrowth_eq θ lam (worstHazard θ lam w).toNNReal w

theorem isLeast_penalizedGrowth (w : Weight) :
    IsLeast ((m.penalizedGrowth θ lam · w) '' Ici 0) (m.robustGrowth θ lam w) :=
  ⟨⟨_, (worstHazard θ lam w).2.le, m.penalizedGrowth_worstHazard θ lam w⟩,
    forall_mem_image.mpr fun x hx =>
      (le_add_of_nonneg_right (mul_nonneg θ.2.le (entropyRate_nonneg _ ⟨x, hx⟩))).trans_eq
        (m.penalizedGrowth_eq θ lam ⟨x, hx⟩ w).symm⟩

theorem robustGrowth_le_growth (w : Weight) : m.robustGrowth θ lam w ≤ m.growth lam w := by
  simpa [penalizedGrowth] using (m.isLeast_penalizedGrowth θ lam w).2 ⟨lam, lam.2.le, rfl⟩

theorem robustGrowth_le_robustGrowth_of_kelly_worstHazard_eq {v : Weight}
    (hfix : m.kelly (worstHazard θ lam v) = v) (w : Weight) :
    m.robustGrowth θ lam w ≤ m.robustGrowth θ lam v := by
  have hk := m.growth_le_growth_kelly (worstHazard θ lam v) w
  rw [hfix] at hk
  calc m.robustGrowth θ lam w ≤ m.penalizedGrowth θ lam (worstHazard θ lam v) w :=
        (m.isLeast_penalizedGrowth θ lam w).2 ⟨_, (worstHazard θ lam v).2.le, rfl⟩
    _ ≤ m.penalizedGrowth θ lam (worstHazard θ lam v) v := add_le_add_left hk _
    _ = m.robustGrowth θ lam v := m.penalizedGrowth_worstHazard θ lam v

theorem neg_mul_log_integral_rebalancedWealth_rpow (t : ℝ≥0) (w : Weight) :
    -θ * log (∫ k, m.rebalancedWealth w t 1 k ^ (-1 / (θ : ℝ)) ∂Po(lam.toNNReal * t)) =
      t * m.robustGrowth θ lam w := by
  have hθ := θ.2.ne'
  have hpos := sub_pos.mpr w.2.2
  have hrpow (k : ℕ) : m.rebalancedWealth w t 1 k ^ (-1 / (θ : ℝ)) =
      exp ((w : ℝ) * m.yield * t) ^ (-1 / (θ : ℝ)) * ((1 - w : ℝ) ^ (-1 / (θ : ℝ))) ^ k := by
    rw [rebalancedWealth_one, mul_rpow (exp_pos _).le (pow_nonneg hpos.le k), ← rpow_natCast,
      ← rpow_natCast, ← rpow_mul hpos.le, ← rpow_mul hpos.le, mul_comm (k : ℝ)]
  simp_rw [hrpow]
  rw [integral_const_mul, integral_pow_poissonMeasure,
    log_mul (rpow_pos_of_pos (exp_pos _) _).ne' (exp_pos _).ne', log_rpow (exp_pos _), log_exp,
    log_exp, robustGrowth, coe_worstHazard, NNReal.coe_mul, PosReal.coe_toNNReal]
  field_simp
  ring

end Robustness

section Diversification

def pooledGrowth (n : ℕ+) (lam w : ℝ) : ℝ :=
  w * m.yield + n * lam * log (1 - w / n)

theorem growth_le_pooledGrowth (n : ℕ+) (lam : PosReal) (w : Weight) :
    m.growth lam w ≤ m.pooledGrowth n lam w := by
  have hn : (0 : ℝ) < n := Nat.cast_pos.mpr n.pos
  have hbernoulli := one_add_mul_le_pow (a := -((w : ℝ) / n))
    (by linarith [div_le_self w.2.1 (Nat.one_le_cast.mpr n.pos), w.2.2]) n
  rw [mul_neg, mul_div_cancel₀ _ hn.ne', ← sub_eq_add_neg, ← sub_eq_add_neg] at hbernoulli
  have hlog := log_le_log (sub_pos.mpr w.2.2) hbernoulli
  rw [log_pow] at hlog
  unfold growth pooledGrowth
  linear_combination mul_le_mul_of_nonneg_left hlog lam.2.le

end Diversification

section Accrual

def accrual (M : ℝ → Market) (T : ℝ≥0) : Accrual :=
  ⟨exp (∫ t in (0 : ℝ)..T, (M t).yield),
    one_le_exp (intervalIntegral.integral_nonneg T.coe_nonneg fun t _ => (M t).yield_pos.le)⟩

theorem coe_accrual_const (T : ℝ≥0) : (accrual (fun _ => m) T : ℝ) = exp (T * m.yield) := by
  simp [accrual]

end Accrual

end Market

section Horizon

def holdWealth (w a s : ℝ) : ℝ :=
  1 - w + w * a * s

def regret (w a s : ℝ) : ℝ :=
  max (holdWealth 0 a s) (holdWealth 1 a s) - holdWealth w a s

def maxRegret (w a : ℝ) : ℝ :=
  max (regret w a 0) (regret w a 1)

def minimaxWeight (a : Accrual) : Weight :=
  ⟨(a - 1) / a, div_nonneg (sub_nonneg.mpr a.2) (zero_le_one.trans a.2),
    (div_lt_one (zero_lt_one.trans_le a.2)).mpr (sub_one_lt _)⟩

theorem coe_minimaxWeight (a : Accrual) : (minimaxWeight a : ℝ) = (a - 1) / a :=
  rfl

theorem holdWealth_mem_Icc (w s : unitInterval) (a : Accrual) :
    holdWealth w a s ∈ Icc (1 - w : ℝ) (1 - w + w * a) :=
  have hstake : (0 : ℝ) ≤ w * a := mul_nonneg w.2.1 (zero_le_one.trans a.2)
  ⟨le_add_of_nonneg_right (mul_nonneg hstake s.2.1),
    add_le_add_right (mul_le_of_le_one_right hstake s.2.2) _⟩

theorem integral_holdWealth (lam : PosReal) (t : ℝ≥0) (w a : ℝ) :
    ∫ k, holdWealth w a (0 ^ k) ∂Po(lam.toNNReal * t) = 1 - w + w * a * exp (-(lam * t)) := by
  unfold holdWealth
  rw [integral_add (integrable_const _) ((integrable_pow_poissonMeasure _ _).const_mul _),
    integral_const, integral_const_mul, integral_pow_poissonMeasure]
  simp

theorem regret_zero (w a : ℝ) : regret w a 0 = w := by
  simp [regret, holdWealth]

theorem regret_one (w : ℝ) (a : Accrual) : regret w a 1 = (1 - w) * (a - 1) := by
  simp only [regret, holdWealth, mul_one, sub_zero, zero_mul, add_zero, sub_self, zero_add, one_mul,
    max_eq_right a.2]
  ring

theorem regret_le_maxRegret (w s : unitInterval) {a cap : Accrual} (hcap : a ≤ cap) :
    regret w a s ≤ maxRegret w cap := by
  have ha : (0 : ℝ) ≤ a := zero_le_one.trans a.2
  have hstake : (a : ℝ) * s ≤ cap := (mul_le_of_le_one_right ha s.2.2).trans hcap
  rw [maxRegret, regret_zero, regret_one, le_max_iff]
  simp only [regret, holdWealth, sub_zero, zero_mul, add_zero, sub_self, zero_add, one_mul]
  rcases le_total ((a : ℝ) * s) 1 with h | h
  · rw [max_eq_left h]
    refine .inl ?_
    nlinarith [mul_nonneg w.2.1 (mul_nonneg ha s.2.1)]
  · rw [max_eq_right h]
    refine .inr ?_
    nlinarith [mul_nonneg (sub_nonneg.mpr w.2.2) (sub_nonneg.mpr hstake)]

theorem maxRegret_minimaxWeight_le (a : Accrual) (w : ℝ) :
    maxRegret (minimaxWeight a) a ≤ maxRegret w a := by
  have ha : (1 : ℝ) ≤ a := a.2
  have ha0 : (a : ℝ) ≠ 0 := (zero_lt_one.trans_le ha).ne'
  have hequal : (1 - (minimaxWeight a : ℝ)) * (a - 1) = minimaxWeight a := by
    rw [coe_minimaxWeight]
    field_simp
    ring
  rw [maxRegret, maxRegret, regret_zero, regret_one, regret_zero, regret_one, hequal, max_self,
    le_max_iff]
  rcases le_total w (minimaxWeight a) with hw | hw
  · exact .inr (hequal ▸ mul_le_mul_of_nonneg_right (by linarith) (by linarith))
  · exact .inl hw

end Horizon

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
