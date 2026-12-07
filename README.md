# Virtual Environment for SAE Aero Design

<!-- [![View <File Exchange Title> on File Exchange](https://www.mathworks.com/matlabcentral/images/matlab-file-exchange.svg)]()  --> 


[![View Aircraft Performance Analyzer (APA) Live Task on File Exchange](https://www.mathworks.com/matlabcentral/images/matlab-file-exchange.svg)](https://www.mathworks.com/matlabcentral/fileexchange/184242-virtual-environment-for-sae-aero-design)

[![Open in MATLAB Online](https://www.mathworks.com/images/responsive/global/open-in-matlab-online.svg)](https://matlab.mathworks.com/open/fileexchange/v1?id=184242) 


## Overview

This MATLAB and Simulink project provides a pilot-in-the-loop, six-degree-of-freedom aircraft simulation for SAE Aero Design teams. It combines aircraft geometry, mass and inertia, aerodynamic coefficients, propulsion data, environment physics, visualization, and simulation logging.

Teams can fly against eight predefined operating environments or define a complete custom environment for a local airfield, expected competition weather, or a targeted wind, turbulence, and gust case.

| Simulink model | Visualization |
| :------------: | :-----------: |
| <img src="Images/SimulinkModel.png" width="450" height="300"/> | <img src="Images/3D_Animation.png" width="235" height="400"/> |

## Key Features

Release 3.0 is feature-frozen, with acceptance testing still pending. See the
[student documentation and release status](Docs/UserGuide.md#overview-release-status).

- Excel-template and DIGITAL DATCOM aerodynamic-data workflows
- Calibrated RC controller, joystick, and flying-stick input
- A masked Environment Variant Subsystem with custom and preset sources
- Eight versioned presets stored in `Core/Environment/environmentData.sldd`
- Custom location, atmosphere, wind, Dryden turbulence, and discrete gust parameters
- Altitude-dependent preset density and direct user-specified custom air density
- Simulink 3D Animation and Unreal Engine visualization options
- Packaged Windows Unreal flight HUD (separate versioned runtime ZIP; no Unreal Editor needed)
- Automatic flight-parameter scopes and simulation logging
- Student post-flight measurements, rule margins, turn/landing diagnostics and direct figures
- Class-aware aircraft-design validation for SAE Aero Design 2027

## Repository Layout

| Path | Public repository content |
| --- | --- |
| `Simulation/` | Main pilot-in-the-loop Simulink model |
| `Core/` | Environment definitions, initialization, and design validation |
| `SETUP/` | Excel and DIGITAL DATCOM aircraft-data workflows |
| `Support/` | Import, calibration, scoring, and project startup utilities |
| `Analysis/` | Student flight-analysis Live Script and legacy command entry |
| `Support/Visualization/UEVisualization/` | Prebuilt Unreal executable, scene data and supporting runtime libraries; not team aircraft inputs |
| `Support/Tests/` | Shipped, optional checks students can run for setup, validation, analysis and submission |
| `Example/`, `Template/`, `Images/` | Example inputs, templates, and documentation assets |

## Getting Started

1. Open MATLAB R2026b (the current development target; release verification is in progress).
2. Navigate to the repository root.
3. Open `Virtual_Environment.prj`.
4. Use the project shortcuts in order.

For **Unreal Engine visualization**, obtain both release assets: the core project
and the matching `Virtual_Environment_Unreal_Windows_<RuntimeVersion>_Layout3.zip`.
Extract the runtime into the same project root, keeping its complete
`Support/Visualization/UEVisualization` folder. Its `AutoVrtlEnv.exe`, `AutoVrtlEnv/` and `Engine/`
entries must stay together; the EXE alone is not sufficient.
The reviewed runtime files are registered with a Runtime label for Project Files,
but are not MATLAB search-path entries or Git source. Packaging filters their
membership from the small core and team submission ZIPs.
A Git clone or GitHub's source-code-only download does not contain these large
binaries. No Unreal Editor, compiler or Git LFS installation is needed when
using the supplied release assets. See [runtime setup](Docs/UserGuide.md#flight-hud).

The menu contains **1a. Data Setup: Excel template based import**,
**1b. Data Setup: DATCOM import**, **2. Validate Aircraft Design**,
**3. Launch simulation model**, **4. Prepare your submission**, and
**Flight Analysis Report (optional)**.
The groups are ordered Data Setup, Design Validation, Simulation, Submission,
then Optional Analysis.
Both setup Live Scripts are in `SETUP/`; shortcuts 1a and 1b open those files.
Choose either 1a or 1b, then open shortcut 2 for validation. Optional analysis is not
a required submission step. The analysis shortcut
targets `Analysis/AnalyzeFlightResults.mlx`. Use Section 1 or Run All to review session
flights or saved MAT files, export mapped Flight Log Analyzer data, or reopen
an analyzer export. Run All stops after the main review workflow; later
sections are individual, explicit report/export/save tasks. See
[analyzer export and import steps](Docs/UserGuide.md#flight-log-analyzer).
Controller calibration is integrated into the main model's
**Calibrated Fixed-Wing Input** block.

Use your own aircraft-kit data and follow the
[Micro submission guide](Docs/UserGuide.md#micro-submission-practice).
The three assets in `Example` illustrate import and calibration formats, not a
ready-made submission. Run design validation on the data you intend to simulate.

The project entry file is `Virtual_Environment.prj` (previously `RC_Demo.prj`).
The main model is `Simulation/FlightSimualtion.slx`. Use the launch shortcut
after setup and validation. Historical recordings retain their original model
identity; renaming the model does not rewrite or certify older recordings.
Keep the repository's folder structure intact; the containing directory can be
renamed or moved. Open the project from its new location so MATLAB establishes
its paths. Submission paths are resolved against the project, not the current
working folder. The app reports conflicting project copies instead of mixing
their files. See [app installation and portability](Docs/UserGuide.md#submission-app-installation).

### 1. Configure Aircraft Data

Open one of these project shortcuts:

- **(1a) Excel template-based setup** for manually prepared or experimentally derived aircraft data.
- **(1b) DIGITAL DATCOM import** for DIGITAL DATCOM aerodynamic coefficients and Excel propulsion data.

Keep units, reference axes, and sign conventions consistent across all inputs.
The setup workflows define a complete flight configuration. In **Mass and
Inertia**, enter empty mass and the payload carried in this setup flight.
The geometry CG and inertia must describe that complete loading; keep installed
hardware and the flight battery in empty mass.
**Section 5: Complete Aircraft Setup** finalizes the parameter structures and
records their source without opening validation or asking for class inputs.
Save and run the entire setup, then use **2. Validate Aircraft Design**.
The automatic session reset is before Geometry; it is not an aircraft input.

The setup also loads `actuatorData` (surface and throttle response) and
`propulsionData.Dynamics` (motor/propeller thrust response). Dynamics remain in
Simulink. The configurable RC defaults use 0.05 s command lags and the existing
0.2 s thrust response; they are not competition limits or measured hardware data.
The normal workflow keeps eight structures: `geometry`, `mass`, `initial`,
`aeroData`, `propulsionData`, `actuatorData`, `competition`, and `simulation`.
Validation/report state lives under `simulation`; `out` is the usual simulation
output. See the [core workflow and data contracts](Docs/UserGuide.md#core-workflow-implementation).

### 2. Validate the Aircraft Design

Validation uses the aircraft already loaded by setup.

Open **2. Validate Aircraft Design**, which opens
`Validation/validateSAEAeroDesign.mlx`. Select **Regular**,
**Advanced**, or **Micro**; only that class section supplies inputs.

- Regular asks for empty- and filled-bottle counts and per-bottle masses.
- Micro asks for internal payload mass and a type/mass pair for each external
  drag article. Drag articles apply only to Micro.
- Advanced asks for total static payload; delivery/capture physics and
  mission-event scoring remain deferred.

Select **Use setup (same loading)** only when both payload and placement match
the setup. Otherwise choose **Team supplied** and enter revised complete-aircraft
CG and inertia. JSON fields accept vectors such as `[0.21,0,0.006]` and matrices
such as `[[0.04,0,0],[0,0.08,0],[0,0,0.1]]` (illustrative, not team values).
`null` means missing data. Save and **Run All** on validation.

Class payload replaces the setup payload; it is not added twice. CG percent MAC
and propulsion arms are derived from the fixed setup reference. Physical errors
block preparation; failed competition checks remain visible during design
development. Each saved flight keeps its own loading and validation record.
See [flight loading](Docs/UserGuide.md#mission-loading), including its current physics
verification boundary.

Team identity is entered separately in **Prepare Submission**. Use
`Validation/validateSAEAeroDesign.mlx` directly through **2. Validate Aircraft Design**;
there is no separate validation launcher.

The workflow reports every passed, failed, and missing check and finishes with
`Pass`, `Fail`, `Incomplete`, or `NotEvaluated`. Physical inspection and
competition-history checks are outside this repository's scope. Converted rule
limits are displayed with SI units first and source English units in
parentheses. The report is available as `simulation.Validation`.
Challenge mission measurements use the repository's MathWorks challenge DOCX,
not the physical-competition payload scoring formula.

Save changed code and input controls before running the setup and validation
Live Scripts. Output-only updates and parser-verified harmless blank lines do
not require revalidation. Packaging still checks exact saved file bytes.
Completed setup
records the actual source files; class validation automatically retains and
selects an internal validation record. Teams do not need to save or choose a
configuration MAT file. In **Prepare Submission**, select the saved setup script
under **Aircraft Setup and Model**. Aircraft or class changes require revalidation.
See [Aircraft configuration and flight association](Docs/UserGuide.md#aircraft-configuration)
for the Excel/DATCOM commands and explicit submission packaging.

Follow [Regular submission preparation](Docs/UserGuide.md#submission-practice)
using your saved setup, validated aircraft, two selected mission recordings and
engineering report. Optional synthetic regression fixtures are isolated under
`Support/Tests` and are not submission evidence. App installation options are described in
[Submission app installation architecture](Docs/UserGuide.md#submission-app-installation);
project startup does not install or update apps automatically.

### Before Flight: Calibrate the Pilot Input Device

1. Connect the pilot input device.
2. Use **3. Launch simulation model** and open **Calibrated Fixed-Wing Input**.
3. Use the integrated block's calibration controls to select the device and
   calibrate or load its calibration configuration.
4. Verify channel mapping, command directions, neutral positions and ranges
   before flying. A separate calibration or controller-test model is not needed.

### 3. Launch the Simulation

Open **3. Launch simulation model**, then configure:

- **Calibrated Fixed-Wing Input:** configure the connected controller and its calibration within the main model.
- **Environment:** select `Custom environment` or one of the eight predefined environments.
- **Visualization:** choose the visualizer and enable **Plot Flight Parameters** when the Position and Attitude and Velocities, Rates and Controls scopes are required. Navigation is displayed inside the Unreal HUD; the separate MATLAB Airfield Map has been retired.

The scopes open automatically when **Plot Flight Parameters** is enabled and close when it is disabled.

The Unreal HUD includes the airfield map, runway, DLZ and live aircraft marker.
It is read-only and does not affect aircraft physics or scoring.
Its two-row, four-column flight panel shows wind speed, groundspeed, heading,
AGL, roll, vertical speed and start/DLZ distances, with environment name and
simulation status beneath. Wind and the active preset/custom environment name
come from the Environment Bus. The map has a downwind arrow and no telemetry
footer or bearing readout.

### Challenge 2027 Visualization

The Unreal Engine option in `Simulation/FlightSimualtion.slx` loads the passive
Challenge 2027 scene. Its runway, range rings, and 120 m ceiling help the pilot
judge position in the virtual environment. These markings are visualization
aids only; they do not define SAE Aero Design validation or scoring limits.

The scene setup does not replace team aircraft data or environment physics.
In the Visualizations mask, **Unreal Engine** uses **Indra_Falcons**, the fixed
student RC aircraft artwork. Sky Hogg is no longer a selectable appearance.
The existing mesh scale, ground clearance and chase camera are preserved.
This artwork does not change team aircraft parameters or the 3D Animation
viewer. See [aircraft visualization](Support/Visualization/README.md).

<img src="Images/Aircraft.png" alt="Indra_Falcons aircraft visualization" width="650"/>

Aircraft geometry, mass, inertia, aerodynamics, propulsion, controls, gravity,
atmosphere, wind, turbulence, and gusts continue to come from the normal setup
and Environment workflows.

## Environment Selection

`Custom environment` is the first Environment-mask option. Selecting it reveals all custom fields; selecting a preset hides those fields and reads the released values from `environmentData.sldd`. Switching modes does not overwrite custom entries.

Custom mode provides:

| Group | Parameters |
| --- | --- |
| General | Environment name, description, score multiplier, competition-site flag |
| Location | Location name, city, country or region, latitude, longitude, MSL elevation |
| Atmosphere | Temperature, pressure, and flight air density |
| Wind | Speed at 6 m, meteorological direction, power-law shear exponent |
| Turbulence | Enable state, speed, direction, intensity, scale length, repeatable noise seeds |
| Gust | U/V/W enables, amplitudes, lengths, start time, start altitude AGL |

Wind directions use the meteorological convention: degrees clockwise from north and indicating the direction the wind comes from. The body-axis gust amplitudes model headwind or tailwind (`U`), crosswind (`V`), and vertical gust (`W`) effects.

Preset environments use the released altitude-dependent COESA atmosphere and
ISA temperature correction. Custom environments use the entered air density
directly for aircraft flight physics; their temperature and pressure values are
retained as condition data. Both choices use the same gravity, wind,
turbulence, and gust physics.

## Run and Review

Run the model from Simulink and fly with the calibrated input device. Results are written to the `out` variable in the MATLAB workspace and are available in Simulation Data Inspector for comparison and analysis.

Keep Stop Time at **240 seconds maximum**. Teams may press Simulink **Stop**
earlier, including during an incomplete mission. Under rules 2027.3, clean
early-stop recordings are evaluated for earned partial points and may be
submitted; stopping does not imply mission success. Landing still requires
the full one-second stopped dwell before an early finish. No automatic stop
is added. See the [rule amendment register](Simulation_Duration_Requirement.txt)
for the approved changes awaiting incorporation into the DOCX. Historical
recordings retain their original rules.

New flights start at **0 degrees heading**, aligned with the runway along
simulation North (+X). Initial yaw, ground-contact runway alignment, flight
analysis, Unreal and its HUD map share this initialization. The scene
layout is unchanged. Saved flights retain their recorded coordinate frame;
they are not rotated or rewritten. Geographic wind directions are unchanged,
so replayed inputs in wind can respond differently from older -135-degree runs.

After each simulation with a retained flight log, the post-flight analyzer:

- measures takeoff ground roll from sustained acceleration out of rest to liftoff
- detects touchdown and landing ground roll; landing is complete only after
  ground speed remains strictly below `0.05 m/s` for one second, or meets
  the grounded final-sample exception at the normal 240-second mission end
- checks runway containment throughout landing rollout
- detects every turn and assesses the first circuit's two primary turns and return
- reports rule values, margins, missing evidence, flight phases and landing diagnostics
- shows direct MATLAB figures and a completion dialog with run details, score and save options
- prints the full report in the Command Window and saves a linked `.txt` copy under `Results/Reports/`
- stores the detailed review in `simulation.Results`

Takeoff reports distinguish informational liftoff (`altitude > 0 m AGL`) from
successful takeoff (at least 0.5 m AGL for 0.5 seconds). The scored **takeoff
distance to 0.5 m AGL** ends at the first crossing of that qualifying interval,
not after its confirmation dwell. A strict zero-height crossing can include
ground motion or a hop; it is not physical wheel-contact evidence and has no
scoring effect. Historical saved analyses are not silently recalculated.

If the automatic report is delayed, open **Flight Analysis Report (optional)**
or run `finalizePendingFlightRuns`. Scripted runs can call
`finalizePendingFlightRuns("FlightSimualtion")` after `sim` returns. This
recovers captured stopped runs without relying on timer callbacks; it does not
rerun flights or save submission candidates. See [post-flight recovery](Docs/UserGuide.md#post-flight-results-review-the-latest-flight).

### Save a Reviewed Flight

To inspect the latest retained flight or import a saved recording without
changing current setup data, use the new results backend:

```matlab
review = readPostFlightResults;
disp(review.Report)
% Or: review = readPostFlightResults("Results/Run_<ID>.mat");
```

It exposes the full checks, event times, separate score statuses and actionable
missing inputs. The completion dialog uses this report too, and keeps
the detailed review in `simulation.Results` when result assignment is enabled.
`exportPostFlightResults(review)` explicitly saves an
analysis-only bundle. See [Post-flight results](Docs/UserGuide.md#post-flight-results) for
MAT/CSV/SDI imports and preservation of recorded configuration.

For direct graphical review, run `plotPostFlightResults(review)`. Optionally,
for deeper review in UAV Toolbox, run:

```matlab
openFlightLogAnalyzer             % Latest retained flight
% Or: openFlightLogAnalyzer("Results/Run_<ID>.mat");
```

In the built-in UAV Toolbox app, select **Import > From Workspace** and choose
`saeFlightLog` and `saeFlightMapping`. The adapter provides meaningful signal
names, including the model's pre-actuator `ACStates.ControlCommands` bus. Add `saeFlightEventPoints`
(Point) and `saeGroundRollRegions` (ROI) through **Annotate > Add Function** for
the same analysis events. New challenge records use detected acceleration onset;
legacy records retain their original assumptions. No new app is installed.
See [Flight Log Analyzer workflow](Docs/UserGuide.md#flight-log-analyzer).

Open `Virtual_Environment.prj` and follow the setup, validation, calibration, and simulation
shortcuts above. Its configuration is captured at simulation start, and the flight
record is retained in memory for this MATLAB session. Completion automatically
saves only the text report under `Results/Reports/`; no candidate MAT file or
`Submission/` asset is created automatically.

In the completion dialog, review the environment, recording time, run status,
design status and measured score. **Open text report (.txt)** opens the detailed
checks. Edit the candidate filename (for example `SeaLevel_Attempt03.mat`) and
choose **Save candidate**, or choose **Close without saving**. The file is saved
under `Results/`; its original Run ID and recorded data do not change. Use letters,
numbers, underscores or hyphens, not spaces or paths. Existing files are never
overwritten. Closing keeps the text report and in-memory run, but no candidate.

The existing command-line alternatives remain available:

```matlab
listFlightRuns             % Show run IDs, environments, and flight status
saveFlightForAnalysis      % Confirm saving the latest run to Results/
saveFlightForSubmission    % Save a candidate to Results/; choose its mission in the app
```

To select an earlier run, pass its ID from `listFlightRuns`:

```matlab
saveFlightForSubmission("Run_<ID>")
% Optional descriptive filename, without changing the Run ID:
saveFlightForAnalysis("Run_<ID>",CandidateName="SeaLevel_Attempt03.mat")
```

The confirmation shows the selected run, environment, competition/class, design
validation and flight status. Cancelling the save writes no candidate file.
For a noninteractive explicit save, use `Confirm="save"`. Existing saved runs
are never overwritten.

Saved candidates remain in `Results/` until the team explicitly selects them
in the submission app. It copies two files unchanged into `Submission/Flight Data/`:

- `Mission01_SeaLevel.mat`: Sea Level Standard.
- `Mission02_Competition.mat`: **Lakeland only for East**, Van Nuys for West.

The app can select saved recordings from other folders too; automatic discovery
is intentionally restricted to the designated Flight Data folder. Original
Run IDs and recorded environments are preserved. Each MAT file contains one
`flightRecord`: flight data, original SDI signals, run-start aircraft/environment
and calibration settings, model identity, analysis, and termination information.
It does not contain a second MATLAB project. Missing configuration data remains
listed in `flightRecord.Configuration.MissingInputs`.

Saving a candidate does not select a mission or certify compliance,
build the final project archive, or upload anything. Failed/incomplete flights
retain their status. Configuration changes after a flight do not rewrite its
saved snapshot. In-memory records are not permanent: explicitly save important
analysis flights before closing MATLAB or clearing functions.

New recordings use the MathWorks challenge DOCX through
`Core/Validation/challengeMissionRules2027.m`: each mission has five
5-point stages (takeoff, first turn, second turn, return, landing), for at most
25 points. Sea-level and competition-site missions have equal weight; no
payload-ratio or environment multiplier is applied.

Each simulation represents one flight. The validation page collects
class-specific payload inventory. `mass.Payload` is its total mass and
`mass.GrossTO` is empty mass plus payload; payload is not counted twice.
Regular bottle inventory and Micro internal/external drag-article inventory
remain aircraft-design/loading inputs, not the challenge mission-score formula.

Regular limits are takeoff <30.48 m (100 ft), both turn radii >=121.92 m
(400 ft), and landing rollout <121.92 m (400 ft). Micro uses <15.24 m (50 ft),
>=106.68 m (350 ft), and <60.96 m (200 ft). Advanced has no upper takeoff or
landing-distance limit and uses >=121.92 m (400 ft) for both turns.
Landing distance is measured along the runway from touchdown to stop.
Each primary turn changes heading 180 +/-10 degrees; the second is on the
opposite runway side, in the same turn direction. Equal-radius, turn-location
opposition and separation values are reported diagnostically because their
numerical tolerances are unspecified. Contract 2027.3 treats the challenge's
240 seconds as a maximum under the approved amendment register.

Aircraft-design validation remains in `Core/Validation/aeroRules2027.m`.
Historical records retain their original analysis and rule settings; they are
not silently rescored. Physical inspection/history, Advanced payload mechanics
and private evaluation are outside this student workflow. See
[measurement contracts and detector settings](Docs/UserGuide.md#core-workflow-implementation).

## Prepare a Submission

Open **4. Prepare your submission** or run `prepareSubmission` with `Virtual_Environment.prj`
open. Each normal launch starts blank: enter team details, select competition
and class, then choose setup and flights. To resume a saved draft explicitly,
use `prepareSubmission(DraftFile="Submission/submissionInfo.json")` with its
actual path. The native MATLAB app guides teams through four steps:

1. **Team:** name, university, country, team number, SAE class, and **SAE Aero Design East** or **SAE Aero Design West**. **Select Competition** must be replaced with an explicit event choice.
2. **Aircraft Setup and Model:** select the saved Excel/DATCOM setup script,
   review its input files and automatic validation record, or open preflight
   validation. The existing project aircraft model is referenced automatically.
3. **Submission files:** choose one file for each mission and one engineering
   report PDF. The app previews environment, time, duration and outcomes before
   copying. Flight Data must contain exactly the two prescribed MAT filenames;
   Engineering Report must contain exactly `Event_Class_TeamNumber_TeamName.pdf`.
   No report contents are evaluated. No simulation is submitted automatically.
4. **Review/export:** save the draft, preview the exact file list, and explicitly
   create a local ZIP. Nothing is uploaded.

One explicitly saved draft under `Submission/` references the saved aircraft setup,
internal validation record and selected individual flights. No video links are requested. Current matching
data is required for export; `Fail`, `Incomplete`, and `NotEvaluated` outcomes
remain visible and are not converted into passes. See
[Submission workflow](Docs/UserGuide.md#submission-workflow) for commands and recovery.

## Package the Project Locally

With `Virtual_Environment.prj` open, preview the reviewed public file list:

```matlab
plan = planProjectPackage("public");
disp(plan.Files)
package = buildProjectPackage("public",Confirm="build");
```

The scene and all fourteen textures are included automatically. Private
evaluator files, parked work, CAD, local results, admin recordings, caches and autosaves
are excluded. CAD remains in your local checkout. Submission packages require
saved team metadata, a validated aircraft setup, and explicit flight selection;
see [Packaging](Docs/UserGuide.md#packaging).
Submission ZIPs are saved directly in `Submission/Packages/`; this ZIP is the
artifact to submit. Public-source ZIPs remain under `work/packages/`. Nothing is uploaded.
Submission ZIPs use `Event_Class_TeamNumber_TeamName_MMMdd.zip`, for example
`East_Micro_301_TeamAlpha_Oct15.zip`. The date is the local packaging date, and
same-name replacement requires confirmation. Event selection does not change the
recorded flight environments or the shared SAE class-validation rules.

## Environment Data

The released `Core/Environment/environmentData.sldd` dictionary is ready to
use and contains all eight supported preset environments.

## Requirements

- MATLAB R2026b (current development target; full release regression pending)
- Simulink
- Aerospace Blockset
- Aerospace Toolbox
- UAV Toolbox
- Simulink 3D Animation
- [Simulation 3D Joystick Calibrator](https://www.mathworks.com/matlabcentral/fileexchange/185031-simulation-3d-joystick-calibrator)
- MATLAB Support for OpenJDK (through Add-Ons), or an already usable MATLAB Java runtime

Project startup checks these dependencies. On R2026b it attempts to install the
missing, identified joystick calibrator package (version 1.0.3) through MATLAB's
in-product package manager. Missing licensed products open MATLAB Add-Ons;
complete sign-in, license acceptance and installation there. Already installed
software is not upgraded, replaced or uninstalled. Batch startup checks only.
Missing OpenJDK also opens its Add-Ons installation page. Once installed,
interactive startup initializes Java with `java.lang.String('')` internally;
no command or extra workspace variable is needed. If installation completes
after startup, run the explicit setup retry below. Java settings are not changed.
Run `checkProjectDependencies` to check again, or
`checkProjectDependencies(Mode="install")` to retry setup. See
[dependency setup and limitations](Docs/UserGuide.md#dependencies).

## License

See [`license.txt`](license.txt).

## Support

Send questions, bug reports, and feature requests to [roboticsarena@mathworks.com](mailto:roboticsarena@mathworks.com).

Copyright 2026 The MathWorks, Inc.
