# CITATIONS — the evidence behind the coach

Cadence's coaching engine is a deterministic, on-device rule system. **Every insight
and every prescription it produces cites the published work it came from** (strength-
pivot decision **D3**). This file is the curated, human-readable companion to the
in-app reference list (`CitationRegistry` in `CadenceCore/Sources/CadenceCore/Citation.swift`);
the code is the source of truth, this file explains how each reference is *used* and
the standing caveats. Curating it is the **D9** gate that precedes the prescriptive
phase (P5).

Framing is strictly **non-medical coaching** (D6): conservative defaults, change-over-
time over false precision, and lower-confidence labels where the evidence is equivocal.
This is an open, reviewable knowledge base — corrections via PR are welcome.

## References

### `schoenfeld2021` — the load/rep continuum
Schoenfeld, Grgic, Van Every & Plotkin (2021). *Loading Recommendations for Muscle
Strength, Hypertrophy, and Local Endurance: A Re-Examination of the Repetition
Continuum.* **Sports 9(2):32.** <https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7927075/>

- **Used by:** the intensity×goal insight and the **per-goal rep ranges / target RIR**
  the prescriptive engine programs to (`TrainingGoal.repRange` / `targetRIR`).
- **What it supports:** strength favours heavy loads at low reps (~1–5 @ ~80–100% 1RM);
  hypertrophy is similar across a wide load range *when sets are taken near failure*, so
  the engine treats proximity-to-failure (RIR), not load, as the primary hypertrophy
  driver; local-endurance evidence is **equivocal** — endurance prescriptions are
  conservative and flagged lower-confidence.

### `acsmResistanceTraining2002` — goal-aware resistance-program structure
American College of Sports Medicine (2002). *Progression Models in Resistance
Training for Healthy Adults.* **Med Sci Sports Exerc 34(2).**
<https://doi.org/10.1097/00005768-200202000-00027>

- **Used by:** Suggested Workout's The Science page, supporting goal-aware program
  structure while every suggested plan remains editable.
- **Caveat:** not proof of one universal fixed rep prescription.

### `acsmResistanceTraining2026` — current ACSM position stand overview
American College of Sports Medicine (2026). *ACSM Releases New Position Stand on
Resistance Training.* **ACSM Science Spotlight.**
<https://acsm.org/science-spotlight-acsm-releases-new-position-stand-on-resistance-training/>

- **Used by:** Suggested Workout's The Science page as the official current overview.

### `volumeDoseResponse` — weekly volume landmarks
Schoenfeld, Ogborn & Krieger (2017). *Dose-response relationship between weekly
resistance training volume and increases in muscle mass.* **J Sports Sci 35(11).**
<https://pubmed.ncbi.nlm.nih.gov/27433992/>

- **Used by:** the MEV/MAV/MRV volume landmarks (`VolumeLandmarks`), the volume insight,
  and the prescriptive **add-volume** rule (sets to add to reach the minimum effective
  range).
- **Caveat:** the MEV/MAV/MRV bands are practical training heuristics scaled by
  experience, not values read directly from one trial; treated as conservative defaults.

### `iversenTimeEfficient2021` — weekly-set display scale
Iversen, Norum, Schoenfeld & Fimland (2021). *No Time to Lift? Designing
Time-Efficient Training Programs for Strength and Hypertrophy: A Narrative Review.*
**Sports Medicine.** <https://pmc.ncbi.nlm.nih.gov/articles/PMC8449772/>

- **Used by:** Home's shared 4-to-12 weekly-set display for muscle groups and
  individual muscles.
- **What it supports:** presenting weekly resistance-training volume as a practical,
  bounded set range rather than an achieved/not-achieved binary.

### `frequencyMeta` — training frequency
Schoenfeld, Grgic & Krieger (2019). *How many times per week should a muscle be trained
to maximize muscle hypertrophy?* **J Sports Sci 37(11).**
<https://doi.org/10.1080/02640414.2018.1555906>

- **Used by:** the frequency insight (split high weekly volume across ≥2 sessions).

### `oneRMEstimation` — estimated-1RM validity
LeSuer, McCormick, Mayhew, Wasserman & Arnold (1997). *The Accuracy of Prediction
Equations for Estimating 1-RM Performance in the Bench Press, Squat, and Deadlift.*
**J Strength Cond Res 11(4).**
<https://journals.lww.com/nsca-jscr/abstract/1997/11000/the_accuracy_of_prediction_equations_for.1.aspx>

- **Used by:** the strength-assessment insights and the e1RM-based progression targets.
- **Caveat:** estimated 1RM (Epley/Brzycki) drifts at higher rep counts; the engine
  prefers low-rep estimates and emphasises change over time, not absolute precision.

### `rpeAutoregulation` — RIR-based autoregulation _(new in P5)_
Helms, Cronin, Storey & Zourdos (2016). *Application of the Repetitions in Reserve-Based
Rating of Perceived Exertion Scale for Resistance Training.* **Strength Cond J 38(4).**
<https://journals.lww.com/nsca-scj/fulltext/2016/08000/application_of_the_repetitions_in_reserve_based.10.aspx>

- **Used by:** the prescriptive **progression** rule (double progression toward a target
   RIR — add reps to the top of the range, then add load) and the **deload** rule (a
   declining estimated-1RM trend → a lighter, lower-volume week, then re-test).

### `cooperVo2max` — field VO₂max test validity
Cooper (1968). *A means of assessing maximal oxygen intake: Correlation between field
and treadmill testing.* **JAMA 203(3).**
<https://doi.org/10.1001/jama.1968.03140030033008>

- **Used by:** the cardio assessment progress insight for VO₂max (P6).

### `wingateTest` — Wingate anaerobic test
Bar-Or (1987). *The Wingate anaerobic test: An update on methodology, reliability and
validity.* **Sports Medicine 4(6).**
<https://doi.org/10.2165/00007256-198704060-00001>

- **Used by:** the cardio assessment progress insight for the Wingate test, and the
  **SIT prescription** rule (declining Wingate peak power → sprint intervals, P6).
- **Preset:** SIT (Wingate) — the Wingate test is the standard 30 s all-out cycle
  ergometer protocol that anchors sprint-interval training (SIT) prescriptions.
  Cladiron defers to the `slothSIT2013` review for the training rationale on the
  preset info sheet.

### `hiitVo2max` — HIIT and VO₂max improvement
Helgerud, Hoydal, Wang, Karlsen, Berg, Bjerkaas, Simonsen, Helgesen, Hjorth, Bach &
Hoff (2007). *Aerobic high-intensity intervals improve VO₂max more than moderate
training.* **Medicine & Science in Sports & Exercise 39(4).**
<https://doi.org/10.1249/mss.0b013e3180304570>

- **Used by:** the **cardioHIIT prescription** rule (declining VO₂max → Norwegian 4×4
  intervals, P6) and `vo2TrainingPool` — broadens the VO₂-interval prescription evidence
  base alongside `crowleyVO2Intensity2022`, `poonHIIT2024`, and `milanovicHIIT2015`.
- **Preset:** Norwegian 4×4 — Helgerud et al. (2007) is the original trial that
  established the 4 × 4-minute interval protocol for VO₂max improvement.

### `tabata1996` — Tabata protocol _(new in P5)_
Tabata, Nishimura, Kouzaki, Hirai, Ogita, Miyachi & Yamamoto (1996). *Effects of
moderate-intensity endurance and high-intensity intermittent training on anaerobic
capacity and VO₂max.* **Medicine & Science in Sports & Exercise 28(10).**
<https://doi.org/10.1097/00005768-199610000-00018>

- **Used by:** the **Tabata** interval preset.
- **Preset:** Tabata — the canonical 7–8 sets of 20 s all-out work / 10 s rest,
  originally performed 5 days/week by Olympic speed skaters. Demonstrated significant
  improvements in both anaerobic capacity (+28 %) and VO₂max (+14 %). Cladiron uses 8
  rounds and adds warm-up/cooldown for safety.

### `gibala2006` — Gibala protocol _(new in P5)_
Gibala, Little, van Essen, Wilkin, Burgomaster, Safdar, Raha & Tarnopolsky (2006).
*Short-term sprint interval versus traditional endurance training: similar initial
adaptations in human skeletal muscle and exercise performance.* **Journal of Physiology
575(3).**
<https://doi.org/10.1113/jphysiol.2006.112094>

- **Used by:** the **Gibala** interval preset.
- **Preset:** Gibala — 4–6 all-out 30 s Wingate sprints with 4 min recovery, repeated
  3×/week, produced metabolic enzyme adaptations comparable to 90–120 min of moderate
  cycling. Cladiron adapts this to 8 × 60 s hard / 60 s recover (~20 min total), a
  protocol commonly referred to as "Gibala-style" SIT.

### `metcalfeREHIT2012` — REHIT minimal-dose protocol _(new in P5)_
Metcalfe, Babraj, Fawkner & Vollaard (2012). *Towards the minimal amount of exercise
for improving metabolic health: beneficial effects of reduced-exertion high-intensity
interval training.* **European Journal of Applied Physiology 112(7).**
<https://doi.org/10.1007/s00421-011-2254-z>

- **Used by:** the **REHIT** interval preset.
- **Preset:** REHIT (Reduced-Exertion HIIT) — 2 × 20 s all-out sprints in a single
  10-min session (3×/week) improved insulin sensitivity (28 %) and VO₂max (12 %),
  demonstrating that a minimal dose of very intense intermittent exercise can produce
  meaningful health gains.

### `gunnarsson1020302012` — 10-20-30 concept _(new in P5)_
Gunnarsson & Bangsbo (2012). *The 10-20-30 training concept improves performance and
health profile in moderately trained runners.* **Journal of Applied Physiology 113(1).**
<https://doi.org/10.1152/japplphysiol.00334.2012>

- **Used by:** the **10-20-30** interval preset.
- **Preset:** 10-20-30 — alternating 30 s low / 20 s moderate / 10 s sprint cycles
  (5×/set, 2–4 sets) replaced ~50 % of normal running volume, significantly improving
  1 500 m and 5 km performance while reducing systolic blood pressure and total
  cholesterol over 7 weeks.

## Maintenance

- A citation key is only added here once a rule actually points at it; an unused
  reference is removed. `CitationRegistry.all` and this file should list the same set.

### `run1_5mile` — 1.5-mile run test
The 1.5-mile run assessment now cites **`cooperVo2max`** (Cooper 1968), which
validated the original Cooper 12-minute run / 1.5-mile field test against treadmill
VO₂max.

### `rockportWalk` — Rockport 1-mile walk test
Kline et al. (1987). *Estimation of VO₂max from a one-mile track walk, gender, age,
and body weight.* **Med Sci Sports Exerc 19(3).**
<https://doi.org/10.1249/00005768-198706000-00013>

- **Used by:** the Rockport walk VO₂max assessment.
- **What it supports:** submaximal field test that estimates VO₂max from walk time, heart
  rate, age, sex, and body weight.

### `queensCollegeStep` — Queens College step test
McArdle et al. (1972). *Reliability and interrelationships between maximal oxygen
intake, physical work capacity and step-test scores in college women.*
**Med Sci Sports 4(4).** <https://doi.org/10.1249/00005768-197200440-00019>

- **Used by:** the Queens College step-test VO₂max assessment.
- **What it supports:** submaximal step-test protocol for estimating VO₂max from recovery
  heart rate.

### `krieger2010` — single vs multiple sets
Krieger (2010). *Single vs. Multiple Sets of Resistance Exercise for Muscle Hypertrophy:
A Meta-Analysis.* **J Strength Cond Res 24(4).**
<https://doi.org/10.1519/JSC.0b013e3181d4d436>

- **Used by:** routine program citations. Informs the multi-set default for built-in
  programs.
- **What it supports:** multiple sets produce greater hypertrophy than single-set training.

### `rheaPeriodization` — periodized vs non-periodized
Rhea & Alderman (2004). *A Meta-Analysis of Periodized Versus Nonperiodized Strength
and Power Training Programs.* **Res Q Exerc Sport 75(4).**
<https://doi.org/10.1080/02701367.2004.10609174>

- **Used by:** routine program citations. Informs periodized program templates.
- **What it supports:** periodized programs produce greater strength and power gains than
  non-periodized programs.

### `calatayudBodyweight` — bodyweight vs bench press
Calatayud et al. (2015). *Bench Press and Push-Up at Comparable Levels of Muscle
Activity Results in Similar Strength Gains.* **J Strength Cond Res 29(1).**
<https://doi.org/10.1519/JSC.0000000000000589>

- **Used by:** calisthenics routine citations.
- **What it supports:** push-ups and bench press produce similar strength gains when
  matched for effort.

### `channellOlympic` — Olympic lifting
Channell & Barfield (2008). *Effect of Olympic and Traditional Resistance Training on
Vertical Jump Improvement in High School Boys.* **J Strength Cond Res 22(5).**
<https://doi.org/10.1519/JSC.0b013e318181a3d0>

- **Used by:** Olympic lifting routine citations.
- **What it supports:** Olympic-style training improves explosive power (vertical jump).

### `zourdosDUP` — daily undulating periodization
Zourdos et al. (2016). *Modified Daily Undulating Periodization Model Produces Greater
Performance Than a Traditional Configuration in Powerlifters.*
**J Strength Cond Res 30(3).** <https://doi.org/10.1519/JSC.0000000000001165>

- **Used by:** DUP program citations.
- **What it supports:** daily undulating periodization can outperform traditional
  periodization for strength.

### `amirthalingamGVT` — German Volume Training
Amirthalingam et al. (2017). *Effects of a Modified German Volume Training Program on
Muscular Hypertrophy and Strength.* **J Strength Cond Res 31(11).**
<https://doi.org/10.1519/JSC.0000000000001747>

- **Used by:** excessive per-session volume warnings.
- **What it supports:** found no advantage to 10 sets over 5 per exercise per session.
- **App policy:** GVT is not selected automatically by Coach; it is available only as an
  advanced user-chosen template with this caveat.

### `williamsLinearPeriodization` — linear periodization
Williams et al. (2017). *Comparison of Periodized and Non-Periodized Resistance Training
on Maximal Strength: A Meta-Analysis.* **Sports Med 47(10).**
<https://doi.org/10.1007/s40279-017-0734-y>

- **Used by:** linear periodization program citations (5/3/1).
- **What it supports:** periodized resistance training is more effective for maximal
  strength than non-periodized training.

### `tufanoCluster` — cluster sets
Tufano, Brown & Haff (2017). *Theoretical and Practical Aspects of Different Cluster Set
Structures: A Systematic Review.* **J Strength Cond Res 31(3).**
<https://doi.org/10.1519/JSC.0000000000001581>

- **Used by:** cluster-set program citations.
- **What it supports:** cluster sets allow higher-quality repetitions at heavier loads by
  introducing intra-set rest.

## Recovery-aware redesign citations (2026-06-22)

### `leeWeekendWarrior2022` — weekend-warrior activity patterns and mortality
O'Donovan, Lee et al. (2022). *Association of the "Weekend Warrior" and Other
Leisure-time Physical Activity Patterns With All-Cause and Cause-Specific Mortality.*
**JAMA Internal Medicine.**
<https://jamanetwork.com/journals/jamainternalmedicine/fullarticle/2794038>

- **Used by:** onboarding, Coach schedule settings, and This Week, which track weekly
  strength sets and cardio minutes rather than a days-per-week goal.
- **What it supports:** adults reaching the guideline volume had similar mortality
  benefit whether activity was concentrated in one or two days or spread across the
  week, so session frequency is not an independent indicator of training quality.

### `ekelundActivityMortality2016` — physical activity dose-response meta-analysis
Ekelund et al. (2016). *Does physical activity attenuate, or even eliminate, the
detrimental association of sitting time with mortality?* **The Lancet 388(10051).**
<https://doi.org/10.1016/S0140-6736(16)30370-1>

- **Used by:** the 150 min/week moderate-equivalent aerobic target, moderate aerobic
  rule, aerobic session candidates, and the planned-day preview's cardio science
  section.
- **What it supports:** a harmonised meta-analysis of over 1 million adults found a
  graded dose-response between physical activity volume and reduced all-cause mortality;
  ~60–75 min/day of moderate activity eliminated the excess risk of prolonged sitting.

### `mezzani2013AerobicIntensity` — relative aerobic intensity bands
Mezzani et al. (2013). *Aerobic exercise intensity assessment and prescription in cardiac
rehabilitation.* **European Journal of Preventive Cardiology 20(3).**
<https://doi.org/10.1177/2047487312466829>

- **Used by:** the Home Cardio Minutes credit disclosure and the intensity classifier's
  explanation of HRR and maximum-HR bands.
- **What it supports:** relative intensity can be expressed with heart-rate reserve or
  maximum-heart-rate bands; the paper's table places moderate work around 55–69% HRmax
  and 40–59% HRR, with higher bands treated as vigorous.
- **Important distinction:** the 150-minute health target and 2:1 vigorous equivalence
  come from the U.S. Physical Activity Guidelines; this paper supports the heart-rate
  translation, not the target itself.

### `swainLeutholtz1997HRR` — heart-rate reserve is not percent HRmax
Swain & Leutholtz (1997). *Heart rate reserve is equivalent to %VO2 reserve, not to
%VO2max.* **Medicine & Science in Sports & Exercise 29(3):410–414.**
<https://pubmed.ncbi.nlm.nih.gov/9139182/>

- **Used by:** the classifier when resting HR is available.
- **What it supports:** HRR should be interpreted as an oxygen-reserve measure rather
  than treated as a raw percent of maximum HR; Cladiron therefore prefers the 40–<60%
  HRR moderate band when it has a resting-HR baseline.

### `squatCardiorespiratory2024` — strength work has a cardiorespiratory response
Hong et al. *Cardiorespiratory and aerobic demands of squat exercise.* **Scientific Reports (2024).**
<https://doi.org/10.1038/s41598-024-68187-z>

- **Used by:** weekly cardio minutes / zone totals (strength sessions with heart-rate data), strength workout summaries, and Settings → Cardio Science.
- **What it supports:** Squatting itself produces a measurable cardiorespiratory and aerobic demand, so heart-rate-derived minutes during strength work are real aerobic stimulus.

### `resistanceCircuitBodyComp2021` — strength work has a cardiorespiratory response
Ramos-Campo et al. *Effects of Resistance Circuit-Based Training on Body Composition, Strength and Cardiorespiratory Fitness: A Systematic Review and Meta-Analysis.* **Biology (2021).**
<https://doi.org/10.3390/biology10050377>

- **Used by:** weekly cardio minutes / zone totals (strength sessions with heart-rate data), strength workout summaries, and Settings → Cardio Science.
- **What it supports:** Resistance circuit training improves cardiorespiratory fitness alongside strength, supporting counting its heart-rate minutes toward weekly aerobic totals.

### `resistanceCircuitVo2max2017` — strength work has a cardiorespiratory response
Muñoz-Martínez et al. *Effectiveness of Resistance Circuit-Based Training for Maximum Oxygen Uptake and Upper-Body One-Repetition Maximum Improvements: A Systematic Review and Meta-Analysis.* **Sports Medicine (2017).**
<https://doi.org/10.1007/s40279-017-0773-4>

- **Used by:** weekly cardio minutes / zone totals (strength sessions with heart-rate data), strength workout summaries, and Settings → Cardio Science.
- **What it supports:** Resistance circuit training raises VO2max and upper-body strength together, supporting crediting aerobic minutes earned during strength sessions.

### `metabolicResistanceTraining2025` — strength work has a cardiorespiratory response
Yu & Ding *The effectiveness of metabolic resistance training versus traditional cardio on athletic performance: a systematic review and meta-analysis.* **Frontiers in Physiology (2025).**
<https://doi.org/10.3389/fphys.2025.1551645>

- **Used by:** weekly cardio minutes / zone totals (strength sessions with heart-rate data), strength workout summaries, and Settings → Cardio Science.
- **What it supports:** Metabolic resistance training improves sprint and jump performance versus traditional training (VO2max change was not significant), supporting it as a legitimate conditioning stimulus alongside cardio.

### `circuitResistanceCardiac2022` — strength work has a cardiorespiratory response
Wu et al. *Rehabilitation effects of circuit resistance training in coronary heart disease patients: A systematic review and meta-analysis.* **Clinical Cardiology (2022).**
<https://doi.org/10.1002/clc.23855>

- **Used by:** weekly cardio minutes / zone totals (strength sessions with heart-rate data), strength workout summaries, and Settings → Cardio Science.
- **What it supports:** Circuit resistance training improves aerobic capacity in cardiac rehabilitation, further evidence that resistance work carries a genuine cardiorespiratory response.

### `acsmGarber2011AerobicGuidelines` — relative aerobic intensity bands
Garber et al. (2011). *Quantity and Quality of Exercise for Developing and Maintaining
Cardiorespiratory, Musculoskeletal, and Neuromotor Fitness in Apparently Healthy Adults: Guidance for Prescribing Exercise.* **Medicine & Science in Sports & Exercise 43(7).**
<https://pubmed.ncbi.nlm.nih.gov/21694556/>

- **Used by:** the fallback explanation beside Cardio Minutes when resting HR is not
  available.
- **What it supports:** exercise intensity can be prescribed using relative heart-rate
  measures, with moderate and vigorous bands separated by the individual's effort level.
  Cladiron's conservative fallback maps 50–<70% of maximum HR (the displayed Z2 band)
  to moderate guideline credit, then counts vigorous minutes twice.

### `pellandDoseResponse2026` — dose-response meta-regression
Pelland, Remmert, Robinson, Hinson & Zourdos (2026). *The Resistance Training Dose
Response: Meta-Regressions Exploring the Effects of Weekly Volume and Frequency on
Muscle Hypertrophy and Strength Gains.* **Sports Medicine.**
<https://doi.org/10.1007/s40279-025-02344-w>

- **Used by:** `strengthVolumePool` — volume guidance, excessive volume warnings.
- **What it supports:** graded dose-response with diminishing returns; frequency more
  useful for volume distribution than as an independent hypertrophy driver.
- **Metadata corrected (2026-06-25):** authors and title updated to match PMID 41343037.

### `parejaBlancoRecovery2020` — recovery after training to failure
Pareja-Blanco et al. (2020). *Recovery of neuromuscular performance after resistance
training to failure.* **European Journal of Applied Physiology.**
<https://pubmed.ncbi.nlm.nih.gov/30036284/>

- **Used by:** recovery gates, high-fatigue 72h deferral.
- **What it supports:** neuromuscular decrements up to 48h after failure protocols.
- **App policy:** the 48h/72h gates are conservative product policy informed by this
  study; they are not claims that every person recovers in exactly 48h.

### `schumannConcurrent2022` — concurrent training compatibility
Schumann et al. (2022). *Compatibility of concurrent aerobic and strength training.*
**Sports Medicine.** <https://pmc.ncbi.nlm.nih.gov/articles/PMC8891239/>

- **Used by:** lower-body collision gate (hard cardio after strength).
- **What it supports:** concurrent training generally does not compromise strength or
  hypertrophy; explosive-strength may be attenuated when same-session.

### `meeusenOvertraining2013` — overtraining consensus
Meeusen et al. (2013). *Prevention, diagnosis and treatment of the overtraining
syndrome: ECSS/ACSM consensus.* **MSSE.**
<https://pubmed.ncbi.nlm.nih.gov/23247672/>

- **Used by:** pain/illness safety gate, consecutive hard-day warnings, and the
  same-day intense-load insight ("hard work already banked today" — the coach
  notices HIIT/boxing load instead of pushing more easy cardio).
- **What it supports:** overtraining syndrome cannot be diagnosed by simple app markers;
  Coach flags persistent poor recovery and suggests reducing load.
- **App policy:** Coach never labels a user "overtrained." The insight observes;
  it never blocks or downgrades a strength session the user asked for.

### `sawMonitoring2016` — self-report monitoring
Saw, Main & Gastin (2016). *Monitoring the athlete training response: subjective
self-reported measures trump commonly used objective measures: a systematic review.*
**Br J Sports Med 50(5).** <https://pmc.ncbi.nlm.nih.gov/articles/PMC4789708/>

- **Used by:** readiness check-in rationale; `recoveryMonitoringPool` (recovery claims).
- **What it supports:** subjective fatigue, soreness, sleep, stress, and mood are useful
  monitoring inputs and respond more consistently to load than objective markers.
- **Metadata corrected (2026-06-25):** PMID 26423706 is the BJSM systematic review, not
  the earlier "factors influencing implementation" paper previously recorded.

### `crowleyVO2Intensity2022` — exercise intensity and VO₂max
Crowley, Powell, Bottoms & Sykes (2022). *The Effect of Exercise Training Intensity on
VO₂max in Healthy Adults: An Overview of Systematic Reviews and Meta-Analyses.*
**Translational Sports Medicine.** <https://pmc.ncbi.nlm.nih.gov/articles/PMC11022784/>

- **Used by:** `vo2TrainingPool` — VO₂-interval prescription claims.
- **What it supports:** higher-intensity training has a small-to-moderate advantage for
  VO₂max improvement vs moderate continuous training.
- **Metadata corrected (2026-06-25):** journal is *Translational Sports Medicine*; title
  and authors updated to match PMID 38655159.

### `poonHIIT2024` — HIIT umbrella review
Poon, Sheridan, Chung, Wong & Sun (2024). *High-intensity interval training and
cardiorespiratory fitness in adults: An umbrella review of systematic reviews and
meta-analyses.* **Scand J Med Sci Sports 34(5).** <https://doi.org/10.1111/sms.14652>

- **Used by:** `vo2TrainingPool` — VO₂-interval prescription (secondary citation).
- **What it supports:** HIIT and MICT both effective; choice depends on preference,
  recovery, and baseline fitness.
- **Metadata corrected (2026-06-25):** journal is *Scand J Med Sci Sports*; title/authors
  updated to match PMID 38760916.

### `ramosCampoSplit2024` — full-body vs split routines
Ramos-Campo et al. (2024). *Effects of full-body and split routines on strength and
hypertrophy.* **Sports Medicine.** <https://pubmed.ncbi.nlm.nih.gov/38595233/>

- **Used by:** split/full-body template selection and `sessionStructurePool` — backs the
  coach's transparent "why a full-body vs focused session today" explanation surfaced on
  the decision card (`EvidenceClaimCategory.sessionStructure`).
- **What it supports:** full-body and split routines produce similar results when volume
  is equated; schedule and preference can decide the split.

## Coach expert-system rewrite — plan adherence & citation pool refs (2026-06-24)

### `mooreLeisureActivity2012` — leisure-time activity pooled cohort
Moore et al. (2012). *Leisure time physical activity of moderate to vigorous intensity
and mortality: a large pooled cohort analysis.* **PLOS Medicine 9(11).**
<https://journals.plos.org/plosmedicine/article?id=10.1371/journal.pmed.1001335>

- **Used by:** aerobic citation pool — one of several interchangeable references for
  aerobic/moderate-equivalent-minute claims shown in the "Why this today" view.
- **What it supports:** pooled analysis of 6 prospective cohorts (654,827 individuals)
  found a dose-response across the activity continuum; ~150 min/week of moderate activity
  was associated with ~1.8 years of added life expectancy.

### `aremDoseResponse2015` — activity dose-response pooled analysis
Arem et al. (2015). *Leisure time physical activity and mortality: a detailed pooled
analysis of the dose-response relationship.* **JAMA Internal Medicine 175(6).**
<https://jamanetwork.com/journals/jamainternalmedicine/fullarticle/2212267>

- **Used by:** aerobic citation pool — interchangeable with other pool refs.
- **What it supports:** pooled analysis of 661,137 individuals from 6 cohorts confirmed
  a curvilinear dose-response; meeting ~150 min/week of moderate activity was associated
  with 31% lower mortality risk, with diminishing returns beyond ~3× the minimum.

### `saintMauriceSteps2020` — step volume and step intensity
Saint-Maurice et al. (2020). *Association of daily step count and step intensity with
mortality among US adults.* **JAMA 323(12).**
<https://doi.org/10.1001/jama.2020.1382>

- **Used by:** aerobic citation pool — interchangeable with other pool refs.
- **What it supports:** higher daily step counts (up to ~8,000–10,000 steps) were
  associated with lower all-cause mortality; step intensity (cadence) added modest
  independent benefit beyond volume.

### `leeAccelerometer2019` — step volume and intensity in older women
Lee et al. (2019). *Association of step volume and intensity with all-cause mortality in
older women.* **JAMA Internal Medicine 179(8).**
<https://doi.org/10.1001/jamainternmed.2019.0899>

- **Used by:** aerobic citation pool — interchangeable with other pool refs.
- **What it supports:** ~4,400 steps/day was associated with significantly lower mortality
  compared to ~2,700 steps/day; benefit plateaued around 7,500 steps/day.

### `halsonRecovery2014` — monitoring training load and fatigue
Halson (2014). *Monitoring training load to understand fatigue in athletes.*
**Sports Medicine 44(Suppl 2).** <https://doi.org/10.1007/s40279-014-0253-z>

- **Used by:** recovery/load citation pool — interchangeable with other pool refs shown
  in recovery-related coach claims.
- **What it supports:** multiple monitoring tools (RPE, wellness questionnaires, HRV,
  biochemical markers) can detect accumulated fatigue; subjective measures are often more
  sensitive to load changes than objective ones.

### `drewFinchInjury2016` — training load and injury/illness
Drew & Finch (2016). *The relationship between training load and injury, illness and
soreness: a systematic and literature review.* **Sports Medicine 46(6).**
<https://link.springer.com/article/10.1007/s40279-015-0459-8>

- **Used by:** recovery/load citation pool and `recoveryMonitoringPool` — cited on
  consecutive-hard-day warnings and add-on fatigue-safety warnings alongside
  `meeusenOvertraining2013`.
- **What it supports:** rapid increases in training load (spikes) are associated with
  increased injury risk; monitoring load and managing progression reduces risk.

### `dupuyFatigue2018` — evidence-based recovery techniques
Dupuy et al. (2018). *An evidence-based approach for choosing post-exercise recovery
techniques to reduce markers of muscle damage, soreness, fatigue, and inflammation.*
**Frontiers in Physiology 9.** <https://doi.org/10.3389/fphys.2018.00403>

- **Used by:** recovery/load citation pool — interchangeable with other pool refs.
- **What it supports:** massage was most effective for DOMS and perceived fatigue;
  active recovery, compression, and cold-water immersion had modest effects.
  Recovery strategies should be chosen based on context and individual preference.

### Corrected existing entries

- `frequencyMeta`: the 2019 meta-analysis found volume-equated frequency does not
  significantly or meaningfully affect hypertrophy. Frequency is useful for
  distributing volume and fitting schedules, not as an independent hypertrophy dose.

- New prescriptive rules must cite published work before shipping — no un-cited
  prescription is allowed past the engine's tests.

## Coach evidence upgrade — multi-system citations (2026-06-25)

These references were added to cover the systems Coach now reasons about (strength
intensity/periodization, VO₂, threshold, anaerobic opt-in, flexibility/ROM, and
assessment validity) so each claim cites work that actually supports *that* claim.

### `zourdosRIR2016` — RIR-anchored RPE scale validation
Zourdos et al. (2016). *Novel Resistance Training-Specific Rating of Perceived Exertion
Scale Measuring Repetitions in Reserve.* **J Strength Cond Res 30(1).**
<https://doi.org/10.1519/JSC.0000000000001049>

- **Used by:** `strengthIntensityPool` — RIR/RPE autoregulation claims.
- **What it supports:** lifters can map perceived exertion to repetitions-in-reserve;
  validates the scale Coach programs to (distinct from `rpeAutoregulation`, the
  application paper).

### `tanakaMaxHR2001` — age-predicted HRmax
Tanaka, Monahan & Seals (2001). *Age-predicted maximal heart rate revisited.*
**J Am Coll Cardiol 37(1).** <https://doi.org/10.1016/s0735-1097(00)01054-8>

- **Used by:** HR-zone uncertainty labelling when max HR is estimated, not tested.
- **What it supports:** 208 − 0.7·age estimates HRmax at a population level with a large
  individual SD (~±10 bpm) — so HR-zone prescriptions built on it are low-confidence.

### `seilerPolarized2010` — training intensity distribution
Seiler (2010). *What is best practice for training intensity and duration distribution in
endurance athletes?* **Int J Sports Physiol Perform 5(3).**
<https://doi.org/10.1123/ijspp.5.3.276>

- **Used by:** the "Cardio HR zones (this week)" stacked bar on Your Plan (THIS WEEK) —
  the science link explaining how weekly cardio time is read across HR zones — and the
  planned-day preview's cardio prescription (duration + target zone).
- **What it supports:** endurance adaptation is best served by a specific *intensity
  distribution* (a large share of easy/low-zone work plus some high-intensity work),
  which is exactly what the per-zone weekly minutes bar visualizes.

### `frandsenRunningSpikes2025` — how much longer one run may get
Schuster Brandt Frandsen, Hulme, Parner, Møller, Lindman et al. (2025). *How much running is
too much? Identifying high-risk running sessions in a 5200-person cohort study.* **Br J
Sports Med 59(17).** <https://doi.org/10.1136/bjsports-2024-109380>

- **Used by:** race plans (`RacePlanBuilder.longestStep`). No planned run is more than 10%
  longer than the longest run of the last 30 days, and that history counts runs from any
  source, including Garmin watches. With less than 3 km on record, a plan starts at 3 km.
- **What it supports:** overuse injuries rose when a single session went more than 10% past
  the longest run of the previous 30 days.
- **Caveat:** an observational study of running. Race plans apply the same step to rides and
  swims as a cautious default, not because this study tested them.

### `bosquetTaper2007` — the taper
Bosquet, Montpetit, Arvisais & Mujika (2007). *Effects of tapering on performance: a
meta-analysis.* **Med Sci Sports Exerc 39(8).** <https://doi.org/10.1249/mss.0b013e31806010e0>

- **Used by:** the last one or two weeks of a race plan.
- **What it supports:** two weeks with 41–60% less volume, at the same intensity and frequency.

### `wangEnduranceTaper2023` — the taper in endurance athletes
Wang, Wang, Gao & Zhong (2023). *Effects of tapering on performance in endurance athletes: A
systematic review and meta-analysis.* **PLoS One 18(5).**
<https://doi.org/10.1371/journal.pone.0282838>

- **Used by:** the last one or two weeks of a race plan, together with `bosquetTaper2007`.
- **What it supports:** the same cut in volume helps time-trial performance for tapers of up
  to 21 days.

### `dohertyMarathon2020` — what goes with a faster marathon
Doherty, Keogh, Davenport, Lawlor, Smyth & Caulfield (2020). *An evaluation of the training
determinants of marathon performance.* **J Sci Med Sport 23(2).**
<https://doi.org/10.1016/j.jsams.2019.09.013>

- **Used by:** half-marathon and marathon plans, for growing both weekly distance and the long run.
- **Caveat:** a meta-regression across cohorts; it shows association, not cause.

### `knoppMarathonPlans2024` — what published marathon plans contain
Knopp, Appelhans, Schönfelder, Seiler & Wackerhage (2024). *Quantitative Analysis of 92
12-Week Sub-elite Marathon Training Plans.* **Sports Med - Open 10(1).**
<https://doi.org/10.1186/s40798-024-00717-5>

- **Used by:** the marathon plan's longest run (31 km) and its mostly easy distance.
- **Caveat:** describes common practice; it did not test which plan works best.

### `kaufmannThreshold2023` — threshold-method agreement
Kaufmann, Gronwald, Herold & Hoos (2023). *Heart Rate Variability-Derived Thresholds for
Exercise Intensity Prescription in Endurance Sports.* **Sports Med - Open 9(1).**
<https://pmc.ncbi.nlm.nih.gov/articles/PMC10354346/>

- **Used by:** `thresholdTrainingPool` — threshold/lactate prescription + uncertainty.
- **What it supports:** HRV-, ventilatory- and lactate-threshold estimates agree on
  average but with wide individual limits of agreement — so threshold zones are flagged
  lower-confidence unless directly tested.

### `milanovicHIIT2015` — HIIT vs continuous training for VO₂max
Milanović, Sporiš & Weston (2015). *Effectiveness of HIT and Continuous Endurance
Training for VO₂max Improvements.* **Sports Med 45(10).**
<https://doi.org/10.1007/s40279-015-0365-0>

- **Used by:** `vo2TrainingPool` — VO₂-interval prescription.
- **What it supports:** interval training produces meaningful VO₂max gains; supports the
  4×4-style VO₂ session.

### `slothSIT2013` — sprint interval training
Sloth, Sloth, Overgaard & Dalgas (2013). *Effects of sprint interval training on VO₂max
and aerobic exercise performance.* **Scand J Med Sci Sports 23(6).**
<https://doi.org/10.1111/sms.12092>

- **Used by:** `anaerobicTrainingPool` — anaerobic opt-in claims only.
- **Preset:** SIT (Wingate) — the review provides the overarching training rationale that
  backs the sprint-interval training preset (4 × 30 s all-out / 4 min recovery).
- **App policy:** SIT is **never auto-prescribed**; it is an explicit opt-in lane with
  fatigue/safety caveats.

### `gillenSIT2016` — 10-minute sprint intervals vs 50-minute endurance
Gillen, Martin, Gibala et al. (2016). *Twelve Weeks of Sprint Interval Training Improves
Indices of Cardiometabolic Health Similar to Traditional Endurance Training despite a
Five-Fold Lower Exercise Volume and Time Commitment.* **PLOS ONE 11(4).**
<https://doi.org/10.1371/journal.pone.0154075>

- **Used by:** `CardioSuggestionGenerator` — the Suggest Cardio "Norwegian 4×4" pick, shown
  with `hiitVo2max` when the user has had no interval work in 14 days.
- **Also used by:** the **Gillen** preset (`IntervalPlan.gillen()`, 3 × 20 s all-out / 2 min easy,
  stationary bicycle, 10 min total) in the phone and Watch HIIT libraries and Cardio for You.
  Small trial of previously sedentary young men, 3 sessions/week for 12 weeks; SIT matched
  moderate-continuous cycling on VO₂peak and cardiometabolic outcomes. Opt-in only: never
  suggested to beginners, honours excluded protocols; not a post-lifting or universal
  prescription and not interchangeable with REHIT.
- **What it supports:** short interval sessions are a time-efficient route to
  cardiometabolic fitness. The suggestion is always reviewed, never auto-applied.

### `buchheitLaursenHIIT2013` — HIIT programming (Part II)
Buchheit & Laursen (2013). *High-Intensity Interval Training, Solutions to the
Programming Puzzle: Part II.* **Sports Med 43(10).**
<https://doi.org/10.1007/s40279-013-0066-5>

- **Used by:** `anaerobicTrainingPool` — anaerobic energy / neuromuscular load claims.
- **What it supports:** programming variables for short maximal efforts and their high
  neuromuscular cost (basis for the conservative opt-in gates).

### `konradStretchROM2024` — chronic stretching and ROM
Konrad et al. (2024). *Chronic effects of stretching on range of motion.*
**J Sport Health Sci 13(2).** <https://pmc.ncbi.nlm.nih.gov/articles/PMC10980866/>

- **Used by:** `flexibilityROMPool` — flexibility/mobility ROM claims, `recovery.stretch`.
- **What it supports:** regular stretching increases range of motion. Claims are limited
  to ROM/flexibility — **not** broad injury prevention.

### `behmStretching2016` — acute stretching effects
Behm, Blazevich, Kay & McHugh (2016). *Acute effects of muscle stretching on physical
performance, range of motion, and injury incidence.* **Appl Physiol Nutr Metab 41(1).**
<https://doi.org/10.1139/apnm-2015-0235>

- **Used by:** `flexibilityROMPool` — ROM/flexibility and stretch-copy caveats.
- **What it supports:** stretching improves ROM; evidence for static stretching alone
  *preventing injury* is weak — copy must not over-claim.

### `lauersenInjuryPrevention2014` — exercise and injury prevention
Lauersen, Bertelsen & Andersen (2014). *The effectiveness of exercise interventions to
prevent sports injuries.* **Br J Sports Med 48(11).**
<https://doi.org/10.1136/bjsports-2013-092538>

- **Used by:** `injuryPreventionPool` — the Coach About "Safety-first guardrails" copy
  cites this for injury-prevention claims about **strength/proprioceptive warm-up
  programs only**, never to back static stretching alone.
- **What it supports:** strength training and multi-component programs reduce injury risk;
  stretching alone shows no significant protective effect.
- **App policy:** deliberately kept out of every `flexibilityROM` claim (guarded by
  `RecommendationEngineTests`); it never claims any single exercise prevents all injuries.

### `fieldFitnessReliability2022` — field-test reliability
Cuenca-Garcia et al. (2022). *Reliability of Field-Based Fitness Tests in Adults: A
Systematic Review.* **Sports Med 52(8).** <https://doi.org/10.1007/s40279-021-01635-2>

- **Used by:** `fieldTestValidityPool`; fallback for bodyweight benchmark tests
  (`pushupMax`, `pullupMax`, `bodyweightSquatMax`, `hollowHold`, manual `vo2maxField`).
- **What it supports:** general reliability of field-based adult fitness tests. Used only
  as a *reliability* fallback — **not** a population-validity claim for any single test.

### `tongPlank2014` — plank / core-endurance test
Tong, Wu & Nie (2014). *Sport-specific endurance plank test for evaluation of global core
muscle function.* **Phys Ther Sport 15(1).** <https://doi.org/10.1016/j.ptsp.2013.03.003>

- **Used by:** `fieldTestValidityPool`; the `plankHold` assessment.
- **What it supports:** a validated, reliable plank protocol for global core endurance.

### `javaloyesHRVGuided2019` — HRV-guided training prescription
Javaloyes, Sarabia, Lamberts & Moya-Ramon (2019). *Training Prescription Guided by Heart
Rate Variability in Cycling.* **Int J Sports Physiol Perform 14(1).**
<https://pubmed.ncbi.nlm.nih.gov/29809080/>

- **Used by:** `recoveryMonitoringPool`; the passive-readiness signal.
- **What it supports:** prescribing from HRV improves outcomes over a fixed block — but the
  signal is a **rolling mean vs a personal baseline**, never a single day. This is exactly
  why `PassiveReadinessAnalyzer` requires ≥14 days of HRV and compares a 7-day rolling mean.

### `vesterinenHRVGuided2016` — individualized HRV-guided endurance training
Vesterinen, Nummela, Heikura, Laine, Hynynen, Botella & Häkkinen (2016). *Individual
Endurance Training Prescription with Heart Rate Variability.* **Med Sci Sports Exerc 48(7).**
<https://pubmed.ncbi.nlm.nih.gov/26909534/>

- **Used by:** `recoveryMonitoringPool`; the passive-readiness signal.
- **What it supports:** weekly-HRV-guided prescription individualizes load better than a
  predefined plan — grounds the fusion of the passive HRV prior with self-report.

### `buchheitMonitoring2014` — monitoring training status with HR measures
Buchheit (2014). *Monitoring training status with HR measures: do all roads lead to Rome?*
**Front Physiol 5:73.** <https://pmc.ncbi.nlm.nih.gov/articles/PMC3936188/>

- **Used by:** `recoveryMonitoringPool`; the passive-readiness signal.
- **What it supports:** resting HR and HRV are noisy day-to-day and must be read as trends,
  not single points — backs the conservative rolling-mean thresholds and the
  `.insufficientData` default.

### `cravenSleep2022` — acute sleep loss and physical performance
Craven, McCartney, Desbrow, Sabapathy, Bellinger, Roberts & Irwin (2022). *Effects of Acute
Sleep Loss on Physical Performance: A Systematic and Meta-Analytical Review.* **Sports Med 52(11).**
<https://pubmed.ncbi.nlm.nih.gov/35708888/>

- **Used by:** `recoveryMonitoringPool`; the passive-readiness signal.
- **What it supports:** acute sleep loss impairs physical performance — backs the sleep-debt
  (and absolute short-night) contribution to the passive readiness level.

## Claim classes — which citations may back which claims

Coach claims are typed by `EvidenceClaimCategory`; each category resolves to exactly one
citation pool via `CitationRegistry.citationPool(for:)`. A pool curated for one class may
**never** be reused for another (enforced by `CitationIntegrityTests`).

| Claim category | Pool | Citations |
|---|---|---|
| `activityMinutesHealth` | activityMinutesHealthPool | ekelundActivityMortality2016, mooreLeisureActivity2012, aremDoseResponse2015 |
| `stepsHealth` | stepsHealthPool | saintMauriceSteps2020, leeAccelerometer2019 |
| `aerobicBase` | aerobicBasePool | ekelundActivityMortality2016, mooreLeisureActivity2012, aremDoseResponse2015 |
| `strengthFrequency` | strengthFrequencyPool | frequencyMeta |
| `strengthVolume` | strengthVolumePool | volumeDoseResponse, iversenTimeEfficient2021, pellandDoseResponse2026 |
| `strengthIntensity` | strengthIntensityPool | schoenfeld2021, zourdosRIR2016, rpeAutoregulation |
| `periodization` | periodizationPool | williamsLinearPeriodization, rheaPeriodization |
| `vo2Training` | vo2TrainingPool | crowleyVO2Intensity2022, poonHIIT2024, milanovicHIIT2015, hiitVo2max |
| `thresholdTraining` | thresholdTrainingPool | kaufmannThreshold2023 |
| `anaerobicTraining` | anaerobicTrainingPool | wingateTest, slothSIT2013, buchheitLaursenHIIT2013 |
| `flexibilityROM` | flexibilityROMPool | konradStretchROM2024, behmStretching2016 |
| `recoveryMonitoring` | recoveryMonitoringPool | halsonRecovery2014, sawMonitoring2016, dupuyFatigue2018, meeusenOvertraining2013, drewFinchInjury2016 |
| `concurrentTraining` | concurrentTrainingPool | schumannConcurrent2022 |
| `publicHealthGuideline` | publicHealthGuidelinePool | ekelundActivityMortality2016 |
| `sessionStructure` | sessionStructurePool | ramosCampoSplit2024 |
| `schedulePreference` | schedulePreferencePool | frequencyMeta, pellandDoseResponse2026, schumannConcurrent2022, sawMonitoring2016, halsonRecovery2014, murlasitsConcurrentSequence2018 |
| `fieldTestValidity` | fieldTestValidityPool | oneRMEstimation, cooperVo2max, rockportWalk, queensCollegeStep, wingateTest, tongPlank2014, fieldFitnessReliability2022 |

**Rules:**

- Public-health / mortality studies (Ekelund, Moore, Arem, step studies) back only
  health-floor and aerobic-base claims — never performance prescriptions (VO₂, threshold,
  anaerobic, strength).
- Step-count studies back only `stepsHealth`, never the 150-minute threshold.
- `lauersenInjuryPrevention2014` backs injury-prevention claims for strength/warm-up
  programs only; static-stretch copy uses `flexibilityROM` and may not claim broad injury
  prevention.
- SIT/anaerobic citations only appear with the opt-in lane; never an auto-prescription.

## Assessment evidence policy

Every `AssessmentKind` carries an `AssessmentEvidencePolicy`:

- **validated** — published protocol/equation vs a reference standard (`e1RM`, `repMax`,
  `wingate`).
- **fieldEstimate** — field estimate with explicit uncertainty (`cooper12min`,
  `run1_5mile`, `rockportWalk`, `queensCollegeStep`, `plankHold`; manual `vo2maxField` is
  low-confidence).
- **personalBenchmark** — self-tracked, no population-validity claim, with a caveat string
  the UI must show (`pushupMax`, `pullupMax`, `bodyweightSquatMax`, `hollowHold`).

## Where these are surfaced (decision engine → UI)

The typed categories above are consumed end-to-end, so every coach output the user sees
is tappable science:

- **Candidates** (`CoachSession.candidates`) each carry an `evidenceCategory` and cite
  exactly that category's pool: strength → `strengthIntensity`; easy/moderate aerobic →
  `aerobicBase`; threshold tempo → `thresholdTraining`; VO₂ / anaerobic intervals →
  `vo2Training` / `anaerobicTraining` (anaerobic opt-in only); reduced-load strength →
  `recoveryMonitoring`; recovery/mobility → `flexibilityROM`; assessment prompt →
  `fieldTestValidity`.
- **`CoachDecision.scoreBreakdowns[…].reasons`** are typed `EvidenceClaim`s (e.g. a
  stale-system nudge) carrying their own category + selected citation.
- **UI** renders all of the above via `CitationLink`: `CoachInsightsView` rows,
  `CoachDecisionCardView` warnings, `CoachSchedulePreferencesView` guidance, and each
  `CoachAlternativesView` option. No production UI references the legacy
  `aerobicPool` / `recoveryLoadPool` any longer.
- **Bibliography** — `CoachResearchUpdatesView` lists every citation in `CitationRegistry`
  ordered by author (`CitationRegistry.bibliography`), each with its one-line
  `CitationRegistry.usageReasons[id]` and a tappable `CitationDetailView` ("Read the
  paper"). `usageReasons` is a 1:1 map with the registry (enforced by tests) and mirrors
  the "Used by" lines in this file.
- **Session structure** — `CoachDecisionCardView` surfaces a `sessionStructure`
  `ObservedFact` (full-body / upper / lower / focused) built by
  `CoachPlanOptimizer.sessionStructureFact`, cited to `ramosCampoSplit2024`.
- **Safety-first** — `CoachAboutView` "How it decides" cites `injuryPreventionPool`
  (`lauersenInjuryPrevention2014`) for the coach's exercise-based injury-prevention
  philosophy — never for a flexibility/ROM claim.
## Specialized muscle catalog review — 2026-11-16

These references appear under **Exercise catalog references** in the app. They are separate from coaching-prescription studies. Source IDs below match FEDB++ `src/specialized_muscle_review.json`; Cladiron prefixes them with `catalog.`. The app now pins FEDB++ 1.22.0, which includes these exercises, translations, reviewed attribution changes, required-setup equipment data, and localized instructions.

- **`catalog.aaos_ankle_conditioning`** — [Foot and Ankle Conditioning Program](https://www.orthoinfo.org/recovery/foot-and-ankle-conditioning-program/). **Why:** Documents band-resisted dorsiflexion and identifies anterior tibialis; supports exercise selection, not a measured set-credit fraction.
- **`catalog.nhs_toe_raise`** — [Strength and balance exercise programme for falls prevention](https://www.southtees.nhs.uk/resources/strength-and-balance-exercise-programme-for-falls-prevention/). **Why:** Documents lifting the forefoot while retaining heel contact; supports the bodyweight toe-raise movement.
- **`catalog.nhs_seated_toe_raise`** — [Lower limb strengthening activities](https://www.kentcht.nhs.uk/leaflet/lower-limb-strengthening-activities/). **Why:** Documents seated toe lifts with heels down; supports toe-raise terminology and accessible progression.
- **`catalog.nhs_strength_balance_toe_raise`** — [Strength and balance exercises](https://www.nhsinform.scot/healthy-living/preventing-falls/keeping-well/strength-and-balance-exercises). **Why:** Documents toe raises; corroborates bodyweight dorsiflexion as a distinct exercise from calf raises.
- **`catalog.tib_bar_manufacturer`** — [Tib Bar – Tibialis Trainer](https://tib-bar.com/products/tib-bar). **Why:** Documents bilateral and unilateral tib-bar equipment and seated dorsiflexion technique only; commercial injury-prevention claims are not adopted.
- **`catalog.osu_iliopsoas_progression`** — [Gluteus Medius Repair: Appendix A, Psoas Progression](https://medicine.osu.edu/-/media/files/medicine/departments/sports-medicine/medical-professionals/hip/glute-med-repair-2020.pdf?hash=61FBA1E505B6173CD4D4C753FC8E8A8484725F81&la=en). **Why:** Documents supine short-lever, seated, and standing resisted hip flexion; supports distinct positions, not transfer of postoperative dosage to general training.
- **`catalog.cuh_hip_flexion`** — [Hip strengthening exercises](https://www.cuh.nhs.uk/patient-information/hip-strengthening-exercises/). **Why:** Documents supported standing hip flexion with the knee bent and a hold; supports the standing hip-flexion hold.
- **`catalog.uw_seated_hip_flexion`** — [Physical Therapy Before and After Your ACL Surgery: Seated Hip Flexion](https://healthonline.washington.edu/sites/default/files/record_pdfs/Physical-Therapy-Before-After-Your-ACL-Surgery-CH.pdf). **Why:** Documents seated bent-knee hip flexion as distinct from a straight-leg raise; supports exercise identity only.
- **`catalog.nhs_resisted_neck_rotation`** — [Neck pain: Resisted neck exercises](https://www.dynamichealth.nhs.uk/help-and-advice/neck-pain/). **Why:** Documents hand-resisted cervical rotation, flexion and side flexion; rotation is a distinct addition, while existing flexion/side records retain their IDs.
- **`catalog.aaos_rotator_cuff_conditioning`** — [Rotator Cuff and Shoulder Conditioning Program](https://www.orthoinfo.org/bodypart/shoulder/rotator-cuff-and-shoulder-conditioning-program/?webid=24DCE756). **Why:** Documents 90-degree-abducted external rotation, supine rotation and side-lying internal/external rotation. Existing side-lying external rotation is retained with aliases.
- **`catalog.andersson_hip_flexor_emg_1997`** — [Abdominal and hip flexor muscle activation during various training exercises](https://pubmed.ncbi.nlm.nih.gov/9118976/). **Why:** Fine-wire iliacus evidence supports hip-flexor involvement during hip-flexion sit-ups and leg lifts, without extending the claim to every curl-up.
- **`catalog.juker_psoas_emg_1998`** — [Quantitative intramuscular myoelectric activity of lumbar portions of psoas and the abdominal wall during a wide variety of tasks](https://pubmed.ncbi.nlm.nih.gov/9502361/). **Why:** Sit-ups recruited psoas more than curl-ups. Supports exact full-sit-up indirect hip-flexor roles, not a measured 0.5 hypertrophy equivalence or general lifting credit.
- **`catalog.reinold_supraspinatus_emg_2007`** — [Electromyographic analysis of the supraspinatus and deltoid muscles during 3 common rehabilitation exercises](https://pubmed.ncbi.nlm.nih.gov/18174934/). **Why:** Fine-wire EMG supports supraspinatus involvement in full-can scaption and prone horizontal abduction with external rotation. The incline reverse-fly mapping is a medium-confidence extrapolation; 0.5 remains the DB++ accounting convention.
- **`catalog.kim_split_squat_ankle_emg_2017`** — [Comparison of Activities of Tibialis Anterior, Peroneus Longus, and Tibialis Posterior Muscles according to Lunge Squats and Bulgarian Split Squats in a Healthy Population](https://www.jkema.org/archive/view_article?pid=jkema-1-1-26). **Why:** Measures ankle-stability activation during held squat postures; insufficient to assign 0.5 tibialis sets to ordinary squats or lunges.
- **`catalog.neck_shrug_training_1997`** — [Effects of neck muscle training and detraining on neck muscle strength](https://www.jstage.jst.go.jp/article/jspfsm1949/46/2/46_2_201/_article/-char/en). **Why:** Narrow-grip shrug intervention suggests neck-strength transfer in a specific protocol; does not establish an independent neck hypertrophy dose for all shrug variants, so no blanket 0.5 credit is awarded.

The indirect credits are limited to reviewed full sit-ups (hip flexors), dumbbell scaption, and reverse flyes with external rotation (rotator cuff). They use the existing 0.5 accounting convention; EMG does not demonstrate an exact hypertrophy equivalence. No blanket tibialis or neck partial credit is introduced.
## Movement evidence (generated — do not hand-edit)

These references back the DB++ muscle-role attributions, rather than coaching decisions. This block is regenerated from the bundled snapshot.

<!-- BEGIN exercise-evidence -->
- `exdb.aaos_ankle_conditioning` — Foot and Ankle Conditioning Program. **Clinical exercise guide**, , https://www.orthoinfo.org/recovery/foot-and-ankle-conditioning-program/
- `exdb.aaos_rotator_cuff_conditioning` — Rotator Cuff and Shoulder Conditioning Program. **Clinical exercise guide**, , https://www.orthoinfo.org/bodypart/shoulder/rotator-cuff-and-shoulder-conditioning-program/?webid=24DCE756
- `exdb.andersson_hip_flexor_emg_1997` — Abdominal and hip flexor muscle activation during various training exercises. **Experimental study**, 9118976, https://pubmed.ncbi.nlm.nih.gov/9118976/
- `exdb.atlas_stone_2021` — Atlas stone biomechanics. **Experimental study**, 34557349, https://pubmed.ncbi.nlm.nih.gov/34557349/
- `exdb.back_extension_comparison_2021` — Comparison of Muscle Activity in Three Single-Joint, Hip Extension Exercises in Resistance-Trained Women. **Experimental study**, 33948095, https://pubmed.ncbi.nlm.nih.gov/33948095/
- `exdb.back_extension_roman_chair_2014` — Effects of hand and knee positions on muscular activity during trunk extension exercise with the Roman chair. **Experimental study**, 25245250, https://pubmed.ncbi.nlm.nih.gov/25245250/
- `exdb.battle_rope_emg_2015` — Muscle Activity During Unilateral vs. Bilateral Battle Rope Exercises. **Experimental study**, 25853917, https://pubmed.ncbi.nlm.nih.gov/25853917/
- `exdb.battle_rope_wbv_emg_2015` — The addition of synchronous whole-body vibration to battling rope exercise increases skeletal muscle activity. **Experimental study**, 26350942, https://pubmed.ncbi.nlm.nih.gov/26350942/
- `exdb.bench_inclination_2020` — Effect of Five Bench Inclinations on EMG Activity during Bench Press. **Experimental study**, 33049982, https://pubmed.ncbi.nlm.nih.gov/33049982/
- `exdb.bench_systematic_review_2017` — A systematic review of surface electromyography analyses of the bench press movement task. **Systematic review**, 28170449, https://pubmed.ncbi.nlm.nih.gov/28170449/
- `exdb.biceps_curl_emg_2013` — Effect of the shoulder position on the biceps brachii EMG in different dumbbell curls. **Experimental study**, 24150552, https://pubmed.ncbi.nlm.nih.gov/24150552/
- `exdb.bridge_stabilization_emg_2012` — Trunk muscle activation during stabilization exercises with single and double leg support. **Experimental study**, 22436839, https://pubmed.ncbi.nlm.nih.gov/22436839/
- `exdb.bridge_surface_emg_2013` — Abdominal muscle EMG-activity during bridge exercises on stable and unstable surfaces. **Experimental study**, 24268641, https://pubmed.ncbi.nlm.nih.gov/24268641/
- `exdb.calf_raise_emg_2021` — Myoelectric activity of the gastrocnemius during plantar flexion in a standing versus seated position. **Experimental study**, 33992275, https://pubmed.ncbi.nlm.nih.gov/33992275/
- `exdb.calf_raise_hypertrophy_2023` — Triceps surae muscle hypertrophy is greater after standing versus seated calf-raise training. **Training intervention**, 38156065, https://pubmed.ncbi.nlm.nih.gov/38156065/
- `exdb.calf_raise_swelling_2023` — Muscle Swelling of the Triceps Surae in Response to Straight-Leg and Bent-Leg Calf Raise Exercises in Young Women. **Experimental study**, 37015022, https://pubmed.ncbi.nlm.nih.gov/37015022/
- `exdb.crunch_loaded_emg_2009` — EMG activation of abdominal muscles in the crunch exercise performed with different external loads. **Experimental study**, 19376473, https://pubmed.ncbi.nlm.nih.gov/19376473/
- `exdb.cuh_hip_flexion` — Hip strengthening exercises. **Clinical exercise guide**, , https://www.cuh.nhs.uk/patient-information/hip-strengthening-exercises/
- `exdb.curl_variants_emg_2018` — Differences in electromyographic activity of biceps brachii and brachioradialis while performing three variants of curl. **Experimental study**, 30013836, https://pubmed.ncbi.nlm.nih.gov/30013836/
- `exdb.deadlift_systematic_review_2020` — Electromyographic activity in deadlift exercise and its variants. A systematic review. **Systematic review**, 32107499, https://pubmed.ncbi.nlm.nih.gov/32107499/
- `exdb.dorsiflexion_tibialis_emg_2019` — Neuromuscular effects of dorsiflexor training with and without blood flow restriction. **Experimental study**, 31467996, https://pubmed.ncbi.nlm.nih.gov/31467996/
- `exdb.external_rotation_emg_2004` — Electromyographic analysis of the rotator cuff and deltoid musculature during common shoulder external rotation exercises. **Experimental study**, 15296366, https://pubmed.ncbi.nlm.nih.gov/15296366/
- `exdb.external_rotation_roles_2012` — Rotator cuff muscles perform different functional roles during shoulder external rotation exercises. **Experimental study**, 22836526, https://pubmed.ncbi.nlm.nih.gov/22836526/
- `exdb.flexion_rotation_emg_2020` — Electromyographic and Kinematic Analysis of the Flexion-Rotation Trunk Test. **Experimental study**, 28796125, https://pubmed.ncbi.nlm.nih.gov/28796125/
- `exdb.forearm_grip_emg_2019` — The influence of simultaneous handgrip and wrist force on forearm muscle activity. **Experimental study**, 30822679, https://pubmed.ncbi.nlm.nih.gov/30822679/
- `exdb.forearm_pronation_supination_emg_2026` — An Electromyographic Study Comparing Muscle Function During Supination and Pronation of the Forearm. **Experimental study**, 41674760, https://pubmed.ncbi.nlm.nih.gov/41674760/
- `exdb.fractional_sets_meta_regression_2025` — The Resistance Training Dose Response: Meta-Regressions Exploring Weekly Volume and Frequency. **Meta-regression**, 41343037, https://pubmed.ncbi.nlm.nih.gov/41343037/
- `exdb.glute_strength_review_2020` — Gluteus Maximus Activation during Common Strength and Hypertrophy Exercises: A Systematic Review. **Systematic review**, 32132843, https://pubmed.ncbi.nlm.nih.gov/32132843/
- `exdb.hamstring_exercises_2014` — Muscle activation during various hamstring exercises. **Experimental study**, 24149748, https://pubmed.ncbi.nlm.nih.gov/24149748/
- `exdb.hip_abduction_review_2015` — An examination of gluteal muscle activity associated with dynamic hip abduction and hip external rotation exercise: a systematic review. **Systematic review**, 26491608, https://pubmed.ncbi.nlm.nih.gov/26491608/
- `exdb.hip_flexor_systematic_review_2024` — Hip Flexor Muscle Activation During Common Rehabilitation and Strength Exercises. **Systematic review**, 39518756, https://pubmed.ncbi.nlm.nih.gov/39518756/
- `exdb.hip_thrust_systematic_review_2019` — Barbell Hip Thrust, Muscular Activation and Performance: A Systematic Review. **Systematic review**, 31191088, https://pubmed.ncbi.nlm.nih.gov/31191088/
- `exdb.internal_rotation_emg_2003` — Electromyographic analysis of internal rotational motion of the shoulder in various arm positions. **Experimental study**, 14564277, https://pubmed.ncbi.nlm.nih.gov/14564277/
- `exdb.inverted_row_emg_2015` — Activation of Spinal Stabilizers and Shoulder Complex Muscles During an Inverted Row Using a Portable Pull-up Device and Body Weight Resistance. **Experimental study**, 26422610, https://pubmed.ncbi.nlm.nih.gov/26422610/
- `exdb.juker_psoas_emg_1998` — Quantitative intramuscular myoelectric activity of lumbar portions of psoas and the abdominal wall during a wide variety of tasks. **Experimental study**, 9502361, https://pubmed.ncbi.nlm.nih.gov/9502361/
- `exdb.kettlebell_emg_2017` — Kettlebell swing, clean, and snatch muscle activation. **Experimental study**, 28394829, https://pubmed.ncbi.nlm.nih.gov/28394829/
- `exdb.kettlebell_swing_2012` — Kettlebell swing biomechanics and muscle activation. **Experimental study**, 21997449, https://pubmed.ncbi.nlm.nih.gov/21997449/
- `exdb.kim_split_squat_ankle_emg_2017` — Comparison of Activities of Tibialis Anterior, Peroneus Longus, and Tibialis Posterior Muscles according to Lunge Squats and Bulgarian Split Squats in a Healthy Population. **Experimental study**, 10.29273/jkema.2017.1.1.26, https://www.jkema.org/archive/view_article?pid=jkema-1-1-26
- `exdb.lateral_raise_emg_2020` — An Electromyographic Analysis of Lateral Raise Variations and Frontal Raise in Competitive Bodybuilders. **Experimental study**, 32824894, https://pubmed.ncbi.nlm.nih.gov/32824894/
- `exdb.leg_extension_comparison_2026` — Comparison of Muscle Hypertrophy and Strength Adaptations Induced by Back Squat and Leg Extension Resistance Exercises. **Training intervention**, 41379528, https://pubmed.ncbi.nlm.nih.gov/41379528/
- `exdb.leg_extension_hypertrophy_2021` — Drop-Set Training Elicits Differential Increases in Non-Uniform Hypertrophy of the Quadriceps in Leg Extension Exercise. **Training intervention**, 34564324, https://pubmed.ncbi.nlm.nih.gov/34564324/
- `exdb.neck_conditioning_emg_2008` — An electromyographic comparison of neck conditioning exercises in healthy controls. **Experimental study**, 18550959, https://pubmed.ncbi.nlm.nih.gov/18550959/
- `exdb.neck_isometric_emg_2002` — Electromyography of superficial cervical muscles with exertion in the sagittal, coronal and oblique planes. **Experimental study**, 11931061, https://pubmed.ncbi.nlm.nih.gov/11931061/
- `exdb.neck_shrug_training_1997` — Effects of neck muscle training and detraining on neck muscle strength. **Training intervention**, 10.7600/jspfsm1949.46.201, https://www.jstage.jst.go.jp/article/jspfsm1949/46/2/46_2_201/_article/-char/en
- `exdb.nhs_resisted_neck_rotation` — Neck pain: Resisted neck exercises. **Clinical exercise guide**, , https://www.dynamichealth.nhs.uk/help-and-advice/neck-pain/
- `exdb.nhs_seated_toe_raise` — Lower limb strengthening activities. **Clinical exercise guide**, , https://www.kentcht.nhs.uk/leaflet/lower-limb-strengthening-activities/
- `exdb.nhs_strength_balance_toe_raise` — Strength and balance exercises. **Clinical exercise guide**, , https://www.nhsinform.scot/healthy-living/preventing-falls/keeping-well/strength-and-balance-exercises
- `exdb.nhs_toe_raise` — Strength and balance exercise programme for falls prevention. **Clinical exercise guide**, , https://www.southtees.nhs.uk/resources/strength-and-balance-exercise-programme-for-falls-prevention/
- `exdb.olympic_emg_2026` — Olympic weightlifting neuromuscular activation study. **Experimental study**, 41352184, https://pubmed.ncbi.nlm.nih.gov/41352184/
- `exdb.olympic_kinetics_2012` — Olympic lifting phase biomechanics. **Experimental study**, 21975459, https://pubmed.ncbi.nlm.nih.gov/21975459/
- `exdb.olympic_position_2023` — Olympic weightlifting derivatives / position statement evidence. **Review / position statement**, 36952649, https://pubmed.ncbi.nlm.nih.gov/36952649/
- `exdb.osu_iliopsoas_progression` — Gluteus Medius Repair: Appendix A, Psoas Progression. **Clinical exercise guide**, , https://medicine.osu.edu/-/media/files/medicine/departments/sports-medicine/medical-professionals/hip/glute-med-repair-2020.pdf?hash=61FBA1E505B6173CD4D4C753FC8E8A8484725F81&la=en
- `exdb.pallof_press_postural_2025` — Effect of Body Position and Support Surface on the Postural Control Challenge During the Pallof Press Exercise. **Experimental study**, 40005429, https://pubmed.ncbi.nlm.nih.gov/40005429/
- `exdb.power_grip_emg_2015` — Evaluating protocols for normalizing forearm electromyograms during power grip. **Experimental study**, 26589588, https://pubmed.ncbi.nlm.nih.gov/26589588/
- `exdb.prone_barbell_row_emg_2025` — Impact of different ranges of motion in the prone barbell row on muscle excitation. **Experimental study**, 40513198, https://pubmed.ncbi.nlm.nih.gov/40513198/
- `exdb.psoas_aslr_emg_2010` — Is the psoas a hip flexor in the active straight leg raise?. **Experimental study**, 20625774, https://pubmed.ncbi.nlm.nih.gov/20625774/
- `exdb.pullover_emg_2011` — Effects of the pullover exercise on the pectoralis major and latissimus dorsi muscles as evaluated by EMG. **Experimental study**, 21975179, https://pubmed.ncbi.nlm.nih.gov/21975179/
- `exdb.pullup_emg_2017` — Electromyographical Comparison of a Traditional, Suspension Device, and Towel Pull-Up. **Experimental study**, 28828073, https://pubmed.ncbi.nlm.nih.gov/28828073/
- `exdb.reinold_supraspinatus_emg_2007` — Electromyographic analysis of the supraspinatus and deltoid muscles during 3 common rehabilitation exercises. **Experimental study**, 18174934, https://pubmed.ncbi.nlm.nih.gov/18174934/
- `exdb.repetition_continuum_2021` — Loading Recommendations for Muscle Strength, Hypertrophy, and Local Endurance: A Re-Examination of the Repetition Continuum. **narrative_review**, 33671664, https://www.ncbi.nlm.nih.gov/pmc/articles/PMC7927075/
- `exdb.rir_rpe_scale_2016` — Application of the Repetitions in Reserve-Based Rating of Perceived Exertion Scale for Resistance Training. **narrative_review**, 10.1519/SSC.0000000000000218, https://journals.lww.com/nsca-scj/fulltext/2016/08000/application_of_the_repetitions_in_reserve_based.10.aspx
- `exdb.shoulder_press_emg_2013` — Effects of body position and loading modality on muscle activity and strength in shoulder presses. **Experimental study**, 23096062, https://pubmed.ncbi.nlm.nih.gov/23096062/
- `exdb.shoulder_training_emg_2012` — Evaluation of muscle activity during a standardized shoulder resistance training bout in novice individuals. **Experimental study**, 22067242, https://pubmed.ncbi.nlm.nih.gov/22067242/
- `exdb.side_bridge_asymmetry_2022` — Side-To-Side Difference in Electromyographic Activity of Abdominal Muscles during Asymmetric Exercises. **Experimental study**, 36523892, https://pubmed.ncbi.nlm.nih.gov/36523892/
- `exdb.side_bridge_oblique_emg_2020` — Surface Electromyography of the Internal and External Oblique Muscles During Isometric Tasks Targeting the Lateral Trunk. **Experimental study**, 32369764, https://pubmed.ncbi.nlm.nih.gov/32369764/
- `exdb.situp_curlup_emg_2008` — The effects of different sit- and curl-up positions on activation of abdominal and hip flexor musculature. **Experimental study**, 18923563, https://pubmed.ncbi.nlm.nih.gov/18923563/
- `exdb.sled_push_emg_2021` — Electromyography, Stiffness and Kinematics of Resisted Sprint Training Using Different Load Conditions. **Experimental study**, 34833557, https://pubmed.ncbi.nlm.nih.gov/34833557/
- `exdb.strongman_review_2019` — Strongman exercise systematic review. **Systematic review**, 31820223, https://pubmed.ncbi.nlm.nih.gov/31820223/
- `exdb.strongman_trunk_2009` — Strongman trunk loading. **Experimental study**, 19528856, https://pubmed.ncbi.nlm.nih.gov/19528856/
- `exdb.strongman_trunk_events_2009` — Comparison of different strongman events: trunk muscle activation and lumbar spine motion, load, and stiffness. **Experimental study**, 19528856, https://pubmed.ncbi.nlm.nih.gov/19528856/
- `exdb.subscapularis_exercise_2003` — Subscapularis muscle activity during selected rehabilitation exercises. **Experimental study**, 12531769, https://pubmed.ncbi.nlm.nih.gov/12531769/
- `exdb.suspension_row_emg_2020` — Recruitment of Shoulder Complex and Torso Stabilizer Muscles With Rowing Exercises Using a Suspension Strap Training System. **Experimental study**, 32940548, https://pubmed.ncbi.nlm.nih.gov/32940548/
- `exdb.tib_bar_manufacturer` — Tib Bar – Tibialis Trainer. **Equipment demonstration**, , https://tib-bar.com/products/tib-bar
- `exdb.tire_flip_2010` — Tire flip biomechanics. **Experimental study**, 20386131, https://pubmed.ncbi.nlm.nih.gov/20386131/
- `exdb.triceps_extension_emg_2017` — Effect of shoulder position on triceps brachii heads activity in dumbbell elbow extension exercises. **Experimental study**, 28677940, https://pubmed.ncbi.nlm.nih.gov/28677940/
- `exdb.trunk_rotation_rct_2021` — The influence of rotational movement exercise on the abdominal muscle thickness and trunk mobility. **Randomized controlled trial**, 34391272, https://pubmed.ncbi.nlm.nih.gov/34391272/
- `exdb.upright_row_grip_emg_2012` — Effect of grip width on electromyographic activity during the upright row. **Experimental study**, 22362088, https://pubmed.ncbi.nlm.nih.gov/22362088/
- `exdb.uw_seated_hip_flexion` — Physical Therapy Before and After Your ACL Surgery: Seated Hip Flexion. **Clinical exercise guide**, , https://healthonline.washington.edu/sites/default/files/record_pdfs/Physical-Therapy-Before-After-Your-ACL-Surgery-CH.pdf
<!-- END exercise-evidence -->
