# Metric registry

Phase 1 catalog. Text is descriptive only. Clinical reference range is not set on every metric. No personal samples are in this file. SYNTHETIC fixtures are separate and are not real health data.

Apple documentation URLs below were read from Apple's documentation and are marked confirmed in the app. ResMed URLs are marked unconfirmed: those pages could not be read when checked.

The Swift source is `PersonalHealthLab/Metrics/MetricRegistry.swift`. Ids below match that file.

## heartRate

- Display name: Heart rate
- Category: heart
- Unit: count/min
- Sources: Apple Health
- Formula: none
- Definition: Heart beats per minute reported by the source for one sample.
- Interpretation: The series shows how the reported rate changes over time for this person. No cutoff is applied in this phase.
- Limitations: Motion, fit, and the source's sample timing can change the reported number. This app stores the number and does not classify it.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartrate

## restingHeartRate

- Display name: Resting heart rate
- Category: heart
- Unit: count/min
- Sources: Apple Health
- Formula: none
- Definition: Daily resting heart rate reported by Apple Health, using the source's own definition of resting.
- Interpretation: Compare one day with the same person's other days. No cutoff is applied in this phase.
- Limitations: The source decides which samples count as resting. This app does not replace that rule or add one of its own.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/restingheartrate

## heartRateVariabilitySDNN

- Display name: Heart rate variability (SDNN)
- Category: heart
- Unit: ms
- Sources: Apple Health
- Formula: SDNN reported by the source for the source's own window. Phase 1 does not recompute it.
- Definition: Standard deviation of inter-beat intervals, in milliseconds, as reported by Apple Health.
- Interpretation: Use the series to see how the reported SDNN changes for this person. No cutoff is applied in this phase.
- Limitations: SDNN depends on the window the source used. A single value is not a stress or illness label.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/heartratevariabilitysdnn

## respiratoryRate

- Display name: Respiratory rate
- Category: respiratory
- Unit: count/min
- Sources: Apple Health
- Formula: none
- Definition: Breaths per minute reported by the source for a sample, often taken during sleep.
- Interpretation: The series shows the reported rate over time for this person. No cutoff is applied in this phase.
- Limitations: The source chooses the window and the sensor path. This app does not relabel the sample.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/respiratoryrate

## oxygenSaturation

- Display name: Oxygen saturation
- Category: oxygen
- Unit: %
- Sources: Apple Health
- Formula: none
- Definition: Oxygen saturation percentage reported by the source pulse oximeter.
- Interpretation: Read the reported percentage against the same person's other samples. No cutoff is applied in this phase.
- Limitations: A wrist reading can differ from a fingertip medical oximeter. This app stores the reported percentage only.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/oxygensaturation

## sleepAnalysis

- Display name: Sleep analysis
- Category: sleep
- Unit: h
- Sources: Apple Health
- Formula: none
- Definition: Apple Health sleep samples, including the source's stage category and the duration of each sample. Duration is stored in hours.
- Interpretation: Durations and stage labels are shown as reported. No cutoff is applied in this phase.
- Limitations: Stage names belong to the source. This app does not score sleep quality.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkcategorytypeidentifier/sleepanalysis

## vo2Max

- Display name: VO₂ max
- Category: fitness
- Unit: mL/min·kg
- Sources: Apple Health
- Formula: none
- Definition: Cardio fitness estimate reported by Apple Health as VO₂ max.
- Interpretation: The estimate is the source's number for this person. No cutoff is applied in this phase.
- Limitations: This is not a laboratory cardiopulmonary test. The export may contain only a few samples.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/vo2max

## appleSleepingBreathingDisturbances

- Display name: Sleeping breathing disturbances
- Category: respiratory
- Unit: count
- Sources: Apple Health
- Formula: none
- Definition: The sleeping breathing disturbances quantity Apple Health records for a night. The export's unit label for this identifier is count.
- Interpretation: The value is kept as reported. No cutoff is applied in this phase.
- Limitations: This app does not apply Apple's classification of the quantity. The canonical unit is count.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/applesleepingbreathingdisturbances

## appleSleepingWristTemperature

- Display name: Sleeping wrist temperature
- Category: sleep
- Unit: degC
- Sources: Apple Health
- Formula: none
- Definition: Absolute wrist temperature aggregated over a night by a supported Apple Watch, in degrees Celsius. Apple Health may also show a difference from the person's own baseline.
- Interpretation: There is nothing to plot until an export contains this identifier. No cutoff is applied in this phase.
- Limitations: The exports reviewed in Phase 0 did not include this identifier, so the entry is marked unavailable. A later import can still recognize it.
- Validation: unavailableInCurrentExports
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/applesleepingwristtemperature

## bodyMass

- Display name: Body mass
- Category: body
- Unit: kg
- Sources: Apple Health
- Formula: none
- Definition: Body mass recorded in Apple Health by a scale, an app, or manual entry.
- Interpretation: Compare one reading with the same person's other readings. No cutoff is applied in this phase.
- Limitations: Scales, clothing, and time of day change the recorded number. This app keeps the unit as written.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference (unconfirmed): https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/bodymass

## bloodPressureSystolic

- Display name: Systolic blood pressure
- Category: heart
- Unit: mmHg
- Sources: Apple Health
- Formula: none
- Definition: The systolic number of a blood pressure reading recorded in Apple Health.
- Interpretation: The value is kept as reported. No cutoff is applied in this phase.
- Limitations: Cuff, posture, and timing change the reading. This app does not classify blood pressure.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference (unconfirmed): https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/bloodpressuresystolic

## bloodPressureDiastolic

- Display name: Diastolic blood pressure
- Category: heart
- Unit: mmHg
- Sources: Apple Health
- Formula: none
- Definition: The diastolic number of a blood pressure reading recorded in Apple Health.
- Interpretation: The value is kept as reported. No cutoff is applied in this phase.
- Limitations: Cuff, posture, and timing change the reading. This app does not classify blood pressure.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference (unconfirmed): https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/bloodpressurediastolic

## appleExerciseTime

- Display name: Exercise time
- Category: fitness
- Unit: min
- Sources: Apple Health
- Formula: none
- Definition: Minutes Apple Health counts as exercise. Daily views add the samples for a day.
- Interpretation: Compare one day with the same person's other days. No cutoff is applied in this phase.
- Limitations: The source decides which movement counts as exercise.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference (unconfirmed): https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/appleexercisetime

## runningPower

- Display name: Running power
- Category: fitness
- Unit: W
- Sources: Apple Health
- Formula: none
- Definition: Running power estimated by the source during a run, in watts.
- Interpretation: The value is kept as reported. No cutoff is applied in this phase.
- Limitations: This is an estimate from the device, not a measured force.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference (unconfirmed): https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/runningpower

## usage

- Display name: Therapy usage
- Category: therapy
- Unit: min
- Sources: ResMed AirMini
- Formula: none
- Definition: Minutes of therapy use shown for one night in the AirMini app. An empty field means it was not measured. Zero is stored only when the entry says use was zero.
- Interpretation: Compare reported minutes with the same person's other nights. No cutoff is applied in this phase.
- Limitations: A missing night is not stored as zero. Manual entry and later OCR can both be wrong until the user marks the night verified.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- References: https://www.resmed.com/en-us/products/cpap/machines/airmini/ and https://ap.resmed.com/knowledge/how-does-the-airmini-app-calculate-the-therapy-score

## maskSeal

- Display name: Mask seal
- Category: therapy
- Unit: score
- Sources: ResMed AirMini
- Formula: none
- Definition: Mask-seal figure shown for the night in the AirMini app. The figure uses the app's own scale.
- Interpretation: The figure is the device app's number for that night. No cutoff is applied in this phase.
- Limitations: The app's seal component is not a clinical reference range. This app does not convert it into a leak judgment.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- References: https://www.resmed.com/en-us/products/cpap/machines/airmini/ and https://ap.resmed.com/knowledge/how-does-the-airmini-app-calculate-the-therapy-score

## eventsPerHour

- Display name: Events per hour
- Category: therapy
- Unit: count/h
- Sources: ResMed AirMini
- Formula: none
- Definition: Device-reported residual events per hour from the AirMini night summary. This is not a clinical diagnostic AHI.
- Interpretation: The number is the device's residual-event figure for that night. No cutoff is applied in this phase.
- Limitations: Firmware, mask leak, and the device's event rules affect the figure. It is not a sleep-study AHI, and this app does not treat it as one.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- References: https://www.resmed.com/en-us/products/cpap/machines/airmini/ and https://ap.resmed.com/knowledge/how-does-the-airmini-app-calculate-the-therapy-score

## maskOnOff

- Display name: Mask on/off count
- Category: therapy
- Unit: count
- Sources: ResMed AirMini
- Formula: none
- Definition: Count of mask on/off events shown for the night in the AirMini app.
- Interpretation: The count is the device app's tally for that night. No cutoff is applied in this phase.
- Limitations: The tally follows the device's own rule for an on/off event. An empty field means the tally was not entered.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- References: https://www.resmed.com/en-us/products/cpap/machines/airmini/ and https://ap.resmed.com/knowledge/how-does-the-airmini-app-calculate-the-therapy-score

## pressure

- Display name: Therapy pressure
- Category: therapy
- Unit: cmH2O
- Sources: ResMed AirMini
- Formula: none
- Definition: Therapy pressure shown for the night by the AirMini, in centimetres of water.
- Interpretation: The value is the pressure figure displayed for that night. No cutoff is applied in this phase.
- Limitations: The field is whatever the night summary shows. This app does not recommend a pressure.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- Reference: https://www.resmed.com/en-us/products/cpap/machines/airmini/

## myAirScore

- Display name: Therapy score
- Category: therapy
- Unit: score
- Sources: ResMed AirMini
- Formula: none
- Definition: Night score stored under the registry id myAirScore, which is the plan's field name. The score is the number shown on the night summary. Which ResMed app or service produces it has not been confirmed. This app stores the displayed score and does not grade it.
- Interpretation: The score is the number shown for that night. No cutoff is applied in this phase.
- Limitations: How the score is produced has not been confirmed. It is not a clinical scale.
- Validation: descriptiveOnly
- Personal baseline only: yes
- Clinical reference range: not set
- References (unconfirmed): https://www.resmed.com/en-us/products/cpap/machines/airmini/ and https://ap.resmed.com/knowledge/how-does-the-airmini-app-calculate-the-therapy-score
