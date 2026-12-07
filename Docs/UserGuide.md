<a id="overview"></a>

# SAE Aero Design Virtual Environment — User Guide

Open `Virtual_Environment.prj` first, then use the project shortcuts in order.
Choose either Excel or DATCOM setup, validate the aircraft, configure calibrated
pilot input, run the main model, review the flight, and prepare a submission.

<a id="overview-guides"></a>

This is the single student guide. Use the linked sections below for setup,
simulation, reports, submission, and technical reference. The main model is
`Simulation/FlightSimualtion.slx`; the spelling is intentional.

## Contents

The Environment block uses `Images/Environment_Icon.png` and displays the
selected environment as a dynamic caption below the artwork. Changing the
selection retains the existing environment-configuration workflow.
The main diagram labels the calibrated controller block **Pilot Input**;
it remains the linked **Calibrated Fixed-Wing Input** library block described
throughout this guide.

- [Required software and installation checks](#dependencies)
- [Aircraft setup, validation and saved configurations](#aircraft-configuration)
- [Class-specific loading](#mission-loading)
- [Unreal HUD and runtime](#flight-hud)
- [Post-flight review, reports and saving](#post-flight-results)
- [Optional Flight Log Analyzer](#flight-log-analyzer)
- [Submission workflow and file requirements](#submission-workflow)
- [Submission app installation and portability](#submission-app-installation)
- [Core, runtime and submission packaging](#packaging)

<a id="overview-practice-and-reference"></a>

## Practice and technical reference

- [Regular submission preparation](#submission-practice)
- [Micro submission preparation](#micro-submission-practice)
- [Data contracts and workflow implementation](#core-workflow-implementation)

Optional test fixtures under `Support/Tests` are synthetic, not flight evidence.
No saved team configurations, flights, reports or submissions are bundled in
the public project. The workflows create local working folders as needed.

<a id="overview-release-status"></a>

## Release status

The release scope is SAE Aero Design setup/validation, calibrated RC flight,
student analysis, optional Flight Log Analyzer and submission packaging. The
Unreal viewer is a separate, matching Windows runtime; no Unreal Editor or
compiler is needed to use the prebuilt viewer.

The challenge DOCX and its [approved amendment](../Simulation_Duration_Requirement.txt)
define mission requirements. Contract 2027.3 uses 240 seconds as a maximum;
clean manually stopped flights may receive earned partial points. No automatic
landing stop or live scoring has been added. Historical records keep their
original rule version and provenance.

Private evaluation, replay/autopilot demonstrations, advanced delivery/capture
physics and proposed future features are not part of the student release.
Release-owner planning is kept outside the public package. Passing a package
preview or targeted tests is not full release acceptance: complete regression,
manual calibration/flight and clean-machine checks still require review.

<a id="dependencies"></a>

## Dependency setup

Open `Virtual_Environment.prj`. Its existing `Support/startup.m` calls
`checkProjectDependencies(Mode="startup")` before opening Overview. This helper
does not load aircraft data, edit models or add base-workspace variables.

<a id="dependencies-what-is-checked"></a>

### What is checked

Required installed products: MATLAB, Simulink, Aerospace Blockset, Aerospace
Toolbox, UAV Toolbox and Simulink 3D Animation. The Simulation 3D Joystick
Calibrator must also be registered, enabled and expose
`Simulation3DJoystickCalibratorLibrary` on the MATLAB path.

Interactive startup also requires a usable MATLAB Java runtime. The supported
installation route is **MATLAB Support for OpenJDK** (Add-On ID `MLJRE`); an
already available MATLAB Java runtime is reused without installing a second one.
The installed development package was verified as version 26.2.3 on R2026b.
Students should install the version offered for their own MATLAB release.

The Unreal Engine Projects interface support package is reported separately as
optional authoring support. It is not automatically installed for students using
the supplied scene. No Unreal Editor, compiler, external Java installer, agent tooling,
private evaluator or video tooling is installed by this workflow.

An Available result means installed software/path checks passed. It does not
guarantee a license checkout, controller connection, graphics driver/GPU support,
rendering performance, or model compatibility. Those still need runtime checks.
The checker uses `ver` and `matlab.addons.installedAddons`; unavailable Add-On
inventory stays Unknown rather than triggering an installation blindly.

<a id="dependencies-installation-behavior"></a>

### Installation behavior

- On an interactive startup, missing calibrator software is installed using the
  R2026b in-product `mpminstall` service. This is not the standalone OS installer.
- The reviewed File Exchange package is
  `Simulation_3D_Joystick_Calibrator@1.1.1`, ID
  `68474f33-3a03-45a9-ac67-52f83d9dad3a`, from the MathWorks Student Competitions
  Team. A dry run must resolve that exact package from the reviewed MathWorks
  registry before installation. Registry changes require review; none are added.
  Version 1.1.1 is the requested installation pin; startup must not fall back
  to another version if the registry cannot resolve it. Existing installations
  are left unchanged, not automatically upgraded or downgraded to this pin.
- Package installation is user-global, not project-local, and downloads code
  under its own license terms. No unrelated dependencies, forced replacement,
  upgrade or removal are requested. An existing calibrator is left unchanged.
- Licensed MathWorks products cannot be installed with the package API.
  Missing products open the Add-Ons interface for sign-in, license/permission
  prompts, release-compatible selection and installation. Opening that page is
  not reported as installation success; rerun the check after installation.
- Disabled, unregistered or unresolved existing calibrator installations require
  review in Add-Ons. The checker does not overwrite them or add old folders to
  the path. R2025b users install the calibrator through Add-Ons manually.
- Interactive startup first tries `java.lang.String('')`, even when the Add-On
  inventory does not list a runtime. Success avoids an unnecessary installer.
  If the command fails, startup opens the OpenJDK Add-Ons page using `MLJRE`,
  including when a registered/enabled runtime failed to initialize.
- The OpenJDK installation page uses the exact `MLJRE`
  identifier. This is an interactive support-package installation, not an
  unattended `mpminstall` operation: complete any MathWorks sign-in, license,
  download and restart prompts yourself. Startup does not claim installation
  success simply because the page opened. Disabled, unknown or unverified
  installations are reported for review rather than overwritten.
- Interactive startup executes the equivalent of
  `java.lang.String('')` inside a helper, once successfully per MATLAB session.
  It does not leave `ans` or a Java object in the base workspace. If installation
  finishes after startup returns, run `checkProjectDependencies(Mode="install")`
  or reopen the project to initialize it. No polling timer is installed.
- Java initialization errors are reported without preventing project opening.
  No `jenv`, `JAVA_HOME`, `MATLAB_JAVA`, system Java files, or existing Java
  configuration is changed. MATLAB is never restarted automatically. An
  explicitly Java-disabled session may require a manual restart. This warm-up
  is owner-requested; a simulation-pacing improvement has not been benchmarked.
- Automatic startup installation is attempted at most once per MATLAB session.
  Offline/catalog/installation failures do not prevent opening the project.
  Subsequent opens check again and can initialize newly installed Java without
  repeating downloads or installer windows. All `-batch` modes check only:
  no installation, Java warm-up or Overview Live Script. An explicit interactive
  install command retries on request.
- The Add-Ons window launcher is an isolated, release-sensitive internal MATLAB
  UI API because there is no public Explorer launch API. If unavailable, the
  Command Window gives Home > Add-Ons instructions. No system patch is applied.

<a id="dependencies-check-or-retry"></a>

### Check or retry

```matlab
checkProjectDependencies                  % Read-only check
checkProjectDependencies(Mode="install")  % Retry missing software setup
```

An optional explicit output, `status = checkProjectDependencies`, contains
`Ready`, `Release`, `Items` and `Messages`. Each item has a name, kind,
identifier, required flag, status and suggested action. Installation does not
change the aircraft configuration, flight data or submission contents. Add-on
source is obtained separately, not bundled into the public project ZIP.

<a id="aircraft-configuration"></a>

## Aircraft setup, validation and flight association

Open `Virtual_Environment.prj` first. Aircraft setup remains in the native Excel
or DATCOM Live Script. Its final **Complete Aircraft Setup** section records
the setup without opening validation. Use **2. Validate Aircraft Design** for
the SAE class page. Class and loading inputs belong there, not in Geometry.
Team identity belongs to Prepare Submission. This repository supports SAE Aero
Design only; running setup does not save or submit a flight.

<a id="aircraft-configuration-student-workflow"></a>

### Student workflow

1. Edit and save the setup script, pointing to the team's actual input files
   using project-relative paths. Run the whole script, not only its last section.
2. Open **2. Validate Aircraft Design**, then save and run
   `Validation/validateSAEAeroDesign.mlx` with the intended SAE class and its
   additional design/loading inputs.
3. Validation automatically creates/reuses and selects an internal immutable
   record in `Configurations/`. No separate MAT-file save/selection is needed.
4. Open **3. Launch simulation model** and use **Calibrated Fixed-Wing Input**
   to calibrate or load the controller configuration and verify its commands.
   Fly using that same model. Review the run and explicitly
   choose whether to save it for submission. Normal simulation does not save it.
5. In `prepareSubmission`, choose the saved script under **Aircraft Setup and
   Model**. The app resolves the internal validation record, input files and
   existing `Simulation/FlightSimualtion.slx` / `Aircraft Dynamics` reference.

Browsing does not execute setup or change aircraft/model data. If validation is
missing, stale or for a different class, the app asks for setup and validation
again. **Use validated setup** refreshes the association after doing so.

<a id="aircraft-configuration-excel-and-datcom-compatibility"></a>

### Excel and DATCOM compatibility

Both setup paths produce `geometry`, `mass`, `initial`, `aeroData`,
`propulsionData`, `actuatorData` and `simulation`. DATCOM exposes the same
native response edit fields as Excel: surface time constants and rate limits,
throttle time constant, and propulsion thrust-response settings. These values
remain in their owning structures; the DATCOM import helpers are cleared at
the end of setup.

`validateAerodynamicTables` checks numerical compatibility before setup
completion; `importDatcomData` also checks its completed output.
Each swept axis and control-deflection axis needs at least two finite,
strictly increasing points. Required coefficient matrices must be finite and
have control deflections along rows and alpha (elevator/aileron) or beta
(rudder) along columns. The DATCOM template uses `-15:3:15` for its beta sweep.
Errors identify the offending field; data is not automatically sorted,
reshaped or repaired.

This check is separate from competition validation. `Example/astdatcom.out`
illustrates importing a full-size aircraft and is not an RC aircraft design
or passing competition example. Teams must supply consistent aircraft data.
After switching setup sources, rerun the complete setup and select the matching
class/loading on the SAE validation page. For example, zero payload in setup
cannot be reused as the same loading as a nonzero payload on that page.

<a id="aircraft-configuration-what-is-recorded-automatically"></a>

### What is recorded automatically?

`recordAircraftSetup` records the selected competition, actual script path, workflow, input paths,
source hashes and resolved aircraft-data fingerprint in memory. A new setup
clears the previous selection before starting, so failed setup cannot silently
reuse an older aircraft. This automatic reset appears before Geometry and
requires no team input. The completed setup is recorded in **Complete Aircraft
Setup**. The DATCOM script explicitly selects both its DATCOM
output and propulsion workbook.

The final `prepareAircraftSetup` call (which records provenance through
`recordAircraftSetup`) identifies each template with its saved
project-relative `.mlx` path. It does not use `mfilename`, which can name a
temporary helper when the Live Editor Run button is used. If you deliberately
copy or rename a setup script, update that explicit path to the new saved file
before running it; retain project-relative paths for portable submissions.

The setup pages supply one canonical aircraft structure to this function;
`mass` owns mass and inertia. Temporary file selections are held in `setupInputs`
and cleared on completion. Rerunning the final section obtains source paths
from the matching setup receipt, not from cleared workspace variables. Changed
sources require Save and Run All. The old `completeAircraftSetup` positional
signature remains a compatibility adapter, not a second preparation engine.

The validation page uses `requireAircraftSetup` and one temporary
`validationInputs` structure. `validatePreparedAircraft` explicitly completes
validation/persistence, then calls the display-only `showAircraftValidation`.
The final report remains in `simulation.Validation`.

`completeAircraftValidation` checks the competition and those sources/values, validates the aircraft
and retains an internal `aircraftConfiguration` MAT record. Repeating unchanged
validation in the same session reuses that record. Different aircraft/class/
source values create a new immutable record. This is not a saved flight and
does not create a submission draft.

New mission-loading records retain the selected page inputs as immutable data,
not as a dependency on the page's current class/loading selection. Their source
manifest contains the base setup and its data sources. Legacy records retain
their original validation-page dependency. See [Mission loading](#mission-loading).
Use `Validation/validateSAEAeroDesign.mlx` through **2. Validate Aircraft Design**.
The redundant compatibility launcher has been removed; the SAE page remains
the single student-facing validation entry point.

Submission metadata schema 3 holds an explicit `AircraftSetup` declaration,
the automatic record reference and the East/West submission event. Schema 1/2
drafts remain readable but need an explicit event choice before export. Changing
only this destination event does not invalidate aircraft class validation.
The existing schema 1 configuration MAT format
is retained for compatibility; older manual snapshots remain readable, but
setup-first selection requires the new setup provenance. Existing low-level
configuration APIs remain available for diagnostics and legacy tooling.

<a id="aircraft-configuration-freshness-and-flight-association"></a>

### Freshness and flight association

Changing geometry, mass, inertia, aerodynamics, propulsion, control/contact
settings, competition, class, payload, executable setup code, input
data or validation implementation requires preparation/revalidation. Validation
page changes require a new preparation for the next flight but do not alter
historical loading records. Save changed code and
control values before running. Refreshed Live Script outputs and rich-text
layout do not invalidate validation. Blank lines are ignored only when MATLAB's
parser confirms they do not change the code's syntax; other code edits remain
conservatively significant. An unsaved code/value change is still rejected.
Validation never automatically saves or discards source documents.
Changing only team identity does not invalidate validation. Environment-dependent
initial pose fields remain separate from aircraft identity.

New records retain both `SourceIdentity` (MATLAB code or input-file content)
and `SourceFiles` (exact bytes at capture). Packaging independently hashes and
verifies the exact current files it copies and still requires saved documents.
Older records without a code identity remain byte-strict: rerun setup and
validation once to create a new record. They are not silently upgraded from
potentially changed sources.

At flight start, the recorder captures actual model-resolved values and checks
them against the selected record. Shadowing by stale model-workspace data is a
mismatch, not a pass. Browsing/selecting a setup does not overwrite model data.
The new explicit loading preparation assigns the resolved flight inputs, and
initialization stages those inputs into the model workspace without saving the
model file. A configuration-linked submission requires matching data and
the same saved model used by its flight. Even a subsequently saved model layout
change requires a new recording under the conservative whole-file identity check.

Older unlinked flight recordings remain usable for analysis; they cannot be
silently reassigned to a new setup. `Fail`, `Incomplete` and `NotEvaluated`
outcomes may be packaged consistently, but remain nonpassing outcomes.

<a id="aircraft-configuration-recreating-aircraft-data-from-setup"></a>

### Recreating aircraft data from setup

For trusted local code only:

```matlab
cfg = findValidatedAircraftSetup("SETUP/setupData_Excel_Template.mlx",competition);
rebuilt = rebuildAircraftFromSetup(cfg,Trusted=true);
```

This explicitly executes the saved setup in a fresh function workspace,
compares regenerated base values and source identities, reapplies the retained
mission loading when present, and reruns design validation.
It refuses to proceed by default. Review the script and all executable
dependencies before opting in: a MATLAB function workspace is **not a security
sandbox**. Do not execute untrusted team submissions on an evaluator workstation.

The returned aircraft data and model reference can be consumed by a controlled
evaluation adapter. This helper does not copy a subsystem, run an evaluator
mission, change evaluation environment/scoring, or certify interface compliance.
Evaluator aircraft-staging integration remains a separate private task.

Public packages exclude team drafts, internal validation records and saved
flights. Submission packages include only the selected records and their
declared sources. Advanced flight-event physics and scoring remain deferred.

<a id="mission-loading"></a>

## One aircraft, separate flight loadings

Open `Virtual_Environment.prj` first. Excel/DATCOM setup owns a complete,
usable reference flight configuration. Competition validation can apply a
different loading without rewriting that setup. One simulation is one flight;
no flight is saved to Submission automatically.

<a id="mission-loading-team-workflow"></a>

### Team workflow

1. In setup, enter empty mass, the payload carried in this setup flight, and
   the CG/inertia of that complete aircraft. Inertia is about that CG. Empty
   mass includes permanently fitted hardware, the installed battery and
   permanent deployment equipment, but excludes the declared payload.
2. Save and **Run All** through **Complete Aircraft Setup**, then open
   **2. Validate Aircraft Design** (`Validation/validateSAEAeroDesign.mlx`).
   Setup no longer opens this page automatically.
3. Select Regular, Advanced or Micro and complete its additional inputs.
   Other class sections are inactive.
4. Select a loading method in the active section:
   - **Use setup (same loading)** explicitly confirms the same payload and
     placement as setup. Its total mass must agree with the competition
     declaration; existing CG/inertia are reused without re-entry.
   - **Team supplied** activates fields for the complete-aircraft CG and
     inertia of the revised loading. The setup reference is displayed for
     comparison. Equal payload masses do not imply equal CG or inertia.
5. Save the page and **Run All**. Physical loading errors prevent application.
   Competition failures remain visible, but do not prevent physically valid
   design-development simulations. Passing numerical checks is not flight
   evidence or a physical inspection certificate.
6. Open **3. Launch simulation model** and calibrate or load the controller
   configuration in **Calibrated Fixed-Wing Input**. Verify directions and
   ranges there; no separate calibration model is needed. Fly, review, and
   explicitly save a chosen run. To change class loading, use
   the validation page. To restore setup values, save and **Run All** in setup,
   then prepare and validate the desired class loading again. Running only the
   final setup section after an override offers restoration; Cancel keeps the
   prior configuration. Changed setup sources require Run All.

A started but failed setup remains marked incomplete. Simulation cannot fall
back to a previously saved model loading; correct the error and rerun setup.

<a id="mission-loading-loaded-properties"></a>

#### Loaded properties

- CG: JSON vector `[X,Y,Z]`, metres, with the same datum/signs as setup:
  X aft from the nose, Y lateral, Z down from the fuselage reference.
- Inertia: JSON matrix `[[Ixx,Ixy,Ixz],[Ixy,Iyy,Iyz],[Ixz,Iyz,Izz]]`, kg*m^2,
  about the **loaded CG**, using the model's tensor convention (not raw CAD
  products of inertia with the opposite sign).
- `null` is an intentionally missing input, not zero. Inertia must be real,
  finite, symmetric, positive definite and satisfy principal-moment triangle
  inequalities. No team mass properties are invented by this workflow.
- CG percent MAC is derived from the setup reference CG and fixed MAC
  reference. Propulsion arms are recomputed. The aerodynamic reference point
  and imported aerodynamic coefficients are not moved or regenerated.

Payload drag/aerodynamic changes are not inferred from mass. Teams must supply
appropriate aerodynamic data if the physical configuration changes. In-flight
mass release/capture and time-varying inertia are not added.

<a id="mission-loading-flight-physics-verification-boundary"></a>

#### Flight-physics verification boundary

Preparation checks and model-workspace staging verify the applied data, not
the complete flight dynamics. Inspection found that the existing model's
active body-moment path does not translate imported aerodynamic moments from
the fixed reference point to a changed CG. The library block's moment output
is unused, so changing its CP input alone would not correct this. That existing
force/moment implementation is unchanged pending a separately reviewed physics
correction. Do not treat changed-CG flights as verified performance evidence.

<a id="mission-loading-payload-convention"></a>

### Payload convention

| Selection | Generated mission payload |
| --- | --- |
| SAE Regular | Sum of empty- and filled-bottle masses |
| SAE Micro | Internal payload + sum of external drag-article masses |
| SAE Advanced | Declared total static payload; event physics/scoring deferred |

`initial.Mass.Payload` remains a scalar model input and `GrossTO = Empty +
Payload`. Competition preparation replaces the setup payload; it never adds
the new payload to an already loaded gross mass. The competition total is
calculated from its component inputs, not entered a second time.

Legacy `Unloaded` records remain supported only with a confirmed unloaded,
zero-payload baseline. An old `Unconfirmed` reference is never accepted silently.

<a id="mission-loading-records-simulation-and-evaluator-reconstruction"></a>

### Records, simulation and evaluator reconstruction

`resolveMissionLoading` translates competition inputs, while
`resolveAircraftLoading` performs competition-independent loading calculations
and `checkAircraftLoading` checks numerical physical consistency. These are
pure functions shared by preparation and evaluator reconstruction. Rule
functions do not alter model or workspace data.

New configuration records retain `BaseAircraft`, `BaseAircraftFingerprint`,
the selected `Competition.LoadingProfile`, the resolved `Aircraft`, and its
full flight `Fingerprint`. The base fingerprint covers physical design inputs;
control/contact/protection settings also participate in the full flight hash.
The native page assigns prepared inputs explicitly; initialization stages them
into the model workspace without saving the model file. Run-start capture still
reads actual model-resolved values and checks the full fingerprint.

`BaseAircraft` means the saved setup reference and may include payload; it does
not mean unloaded. Control, contact, flight-protection
and aerodynamic settings are not altered to meet a competition rule.

The setup and its input files remain freshness-checked reconstruction sources.
The editable validation page is now an input UI: its selected data is retained
inside each immutable record instead of rerunning today's page for an old
flight. Page changes require preparation before the **next** simulation, but
do not rewrite/invalidate historical loading snapshots. Rule implementation
changes and changes to the base setup/data still require revalidation.

Submission accepts different loadings of the same base aircraft/setup and
SAE class. Each flight must match its own run-start
configuration ID, values, validation and saved model. The package includes
every selected flight's configuration record and declared setup sources.
Changing a loading cannot rewrite an earlier flight's payload or validation.

`rebuildAircraftFromSetup(cfg,Trusted=true)` executes the reviewed setup,
checks the base identity, reapplies the recorded loading, reads model-owned
control/contact settings, and verifies the full resolved fingerprint. MATLAB
execution is not a sandbox; review and trust executable submissions first.

Legacy records without loading profiles remain supported by their original
strict configuration matching. They are not silently migrated or relabeled.

<a id="mission-loading-synthetic-checks"></a>

### Synthetic checks

`Support/Tests/Fixtures/setupMissionLoadingExample.m` supplies a synthetic unloaded
aircraft for tests. `Support/Tests/testMissionLoading.m` covers mass totals, CG/inertia,
invalid/missing properties, loading switching, immutable flight associations,
reconstruction and model-workspace staging. These are not flight evidence.

<a id="flight-hud"></a>

## Packaged flight HUD

Open `Virtual_Environment.prj`, complete aircraft setup/validation, and open
`Simulation/FlightSimualtion.slx`. In **Visualizations**, select **Unreal Engine**
with **Indra_Falcons**. Press **Run** in Simulink.
The packaged viewer starts automatically; do not open Unreal Editor or press Play.
Pilot inputs still come from the source selected in the main model. The HUD
does not select recorded inputs, fly the aircraft, or change mission rules.

<a id="flight-hud-information-layout-and-environment-data"></a>

### Information layout and Environment data

The compact flight panel uses two rows and four columns:

| Column 1 | Column 2 | Column 3 | Column 4 |
| --- | --- | --- | --- |
| Wind speed (m/s) | Groundspeed (m/s) | Heading (deg) | From start (m) |
| AGL (m) | Roll (deg) | Vertical speed (m/s; positive climbing) | DLZ distance (m) |

The bottom strip shows pre-actuator throttle, elevator, aileron and rudder
commands, with the compact attitude indicator above it. Panels retain their
semi-transparent background, fixed-width values and text shadow.

The active **Environment** name and live/simulation-time status are below these
rows in the same flight panel. The Airfield Map has no telemetry-value footer;
it retains geometric range labels, START/DLZ and the aircraft marker. There is
no bearing readout. These are navigation aids, not scoring logic.

The map's small arrows point downwind in a sparse 3-by-3 grid at 35% opacity.
They are drawn beneath navigation artwork; arrows near the aircraft marker
are omitted for readability. Every arrow repeats the same instantaneous wind
sample at the aircraft, not a separately sampled spatial wind field. Grid
spacing, count, opacity and marker clearance are in `FlightHudConfig.h`.
The Environment Wind Shear Model
uses a meteorological FROM direction (clockwise from North), forming the
inertial vector with negative wind magnitude and cosine/sine components before
transforming it to body axes. The display reads the existing total body wind
from `Environment_Bus.Vwind.uvw_wind` and the existing `DCM_EarthToBody` from
ACStates: `windRunway = NEDToRunway * DCM_EarthToBody' * windBody`.
The arrow uses the same world-to-map transform as the aircraft marker. Wind
from West therefore blows toward East (right on the current map), independent
of aircraft heading/bank. Shear, turbulence and body-axis gusts are included.
Below 0.05 m/s horizontal wind, the display shows CALM instead of an arbitrary
arrow; invalid/missing wind shows WIND --. This configurable display threshold
does not change environment physics or any mission criteria.

Wind speed is the magnitude of the Environment subsystem's existing total
body-frame wind vector (`Vwind.uvw_wind`), including shear, turbulence and gusts.
It can differ from the environment's reference wind setting. A zero wind value
is valid; it is not the aircraft's airspeed. Airspeed remains unchanged in
aircraft physics, logging, flight analysis and the legacy core telemetry packet.

The Environment Bus retains its original fields and adds `WindSpeed_mps`
(double scalar) and `EnvironmentNameBytes` (1-by-128 uint8 UTF-8 buffer).
The latter is produced from `environmentName` in the Environment mask workspace,
which is resolved from the selected preset or custom environment. No HUD preset
name or weather value is hardcoded. Names must fit in 128 UTF-8 bytes; an invalid
or longer name gives an explicit configuration error, not silent truncation.

The bus is passed through Visualizations and its trajectory-view interface.
The Unreal branch selects those fields plus the existing body wind; the 3D Animation branch terminates
the unused input. The bus is virtual, so its definition is maintained by the
Environment Bus Creator and named signals, not a duplicate bus-object script.

`FlightHudEnvironmentPacketEncoder` sends Environment-map protocol v3: the
existing 46 map/attitude values, wind speed, then 128 name bytes represented as
doubles (175 doubles total), on `SAEFlightHUD_Environment_v3`. Core protocol v1
and legacy map receivers remain compatible; absent Environment telemetry is
shown as unavailable rather than substituted with airspeed or an old name.
With `IncludeWindVector=true`, the encoder sends version 4 on
`SAEFlightHUD_Environment_v4`: the 175 v3 values followed by three downwind
runway-frame components in m/s (178 doubles). It additionally takes the body
wind and Earth-to-body DCM as explicit inputs. The default remains v3 for old
models. The new receiver accepts all previous versions, but never fabricates
an arrow for them. Initialization requires version 4 for the updated model.

Display colours, opacity, spacing and font sizes are centralized in the Unreal
authoring project's `FlightHudConfig.h`. Protocol field counts are fixed data
contracts rather than user-adjustable display settings.
The header uses 156-unit columns and 52-unit rows (previously 132 and 46),
with the existing viewport scaling and text fitting. This adds separation
between readouts without moving the map or changing the control panel.

The packaged executable includes the static airfield, runway, DLZ and
decorations. The student model has no MAT-scene actor or loose scenery texture
dependency. Aircraft motion and HUD telemetry still come from Simulink, and
`Support/Visualization/Scene` supplies the shared layout/navigation metadata. Unreal uses
**Unreal Executable** only; Editor/default-scene authoring modes give a clear
configuration error. Off and 3D Animation remain available independently.
No physics, mission or scoring logic is baked.

<a id="flight-hud-airfield-layout-and-navigation"></a>

### Airfield layout and navigation

The scene uses metres in a local Z-up frame. START and the range-ring centre
are at `[0,0,0]`, and the runway follows local +X. It is 200 m by 12 m, spanning
X = -7 to 193 m. The shared layout definition supplies this same runway geometry
to the HUD map and flight analysis.

The DLZ is 2.4384 m square and centred at `[450,300]` m, clear of the runway.
It is a visual navigation aid; delivery/capture mechanics and scoring remain
separate. Range rings at 200, 500, 1000, 1500 and 2000 m and the 120 m visual
ceiling are orientation aids, not additional scoring boundaries.

The initial camera follows the aircraft. In the stock viewer's vehicle-view
mode, **2** selects the rear view, **0** overhead, **Tab** cycles views, the
scroll wheel changes distance, **F** toggles free camera and **I** displays
keyboard help. Detached scene-navigation mode uses different controls.

`Support/Visualization/UEVisualization` contains the EXE and its required `AutoVrtlEnv/` and `Engine/`
folders. Process helpers are in `Support/Visualization/Scene`:
`challenge2027Layout.m` supplies geometry,
`setupChallenge2027.m` publishes `simulation.Scene`, and
`challenge2027RuntimeFiles.m` enumerates core metadata dependencies. No README,
MAT scene or loose texture files are required for simulation.

<a id="flight-hud-distribution-and-dependencies"></a>

### Distribution and dependencies

The Windows runtime ZIP is a required student release asset for Unreal
visualization, not a team submission package or scene-development project.
The separate versioned Windows runtime ZIP includes
`Support/Visualization/UEVisualization` with the executable and all supporting
files. Keep the entire folder intact. Large binaries are excluded from Git;
a source-only checkout needs this folder from the matching release before using
the packaged viewer. GitHub's source-code-only archive is not this runtime
asset. Download the core and matching runtime from the release assets and
extract that runtime ZIP into the core project root. No Git LFS client is needed
for this download workflow. Core updates
can reuse the runtime when the recorded version and baked scene contract match.
The runtime is intentionally not repeated in team submission
ZIPs; the evaluation project supplies its matching runtime.

Students need the project's MATLAB R2026b products/support packages, supported
Windows graphics hardware/drivers and Unreal runtime prerequisites. They do not
need Unreal Editor or a C++ compiler to use this prebuilt scene. This does not
replace MATLAB or make the simulation standalone. No helper silently installs
software, changes PATH, downloads files or bypasses licensing. The bundled
`Engine/Extras/Redist/en-us/UEPrereqSetup_x64.exe` is a manual prerequisite
installer; run it only if required and approved on the student's computer.

The current runtime is the tested UE 5.4.4 Development build without debug
symbols; a clean machine without development tools still needs acceptance testing.
Native Unreal and third-party components retain their respective licenses.

<a id="flight-hud-portable-startup-and-integrity"></a>

### Portable startup and integrity

`configureFlightHudRuntime` is called by the existing model initialization
workflow. For Unreal Executable mode only, it derives the executable path from
the installed project folder and selects the packaged HUD level. It checks the
explicit manifest's files and sizes. Missing or mismatched files give a clear
error; the model never silently falls back to a private Editor project.
Off and 3D Animation do not require the executable. Developer Editor/Default
Scenes selections are rejected when Unreal visualization is active; they are
not silently replaced or used as a fallback.

Run `flightHudRuntimeInfo(VerifyHashes=true)` to verify every SHA-256 hash.
Public packaging verifies and includes that exact payload; no recursive include
rule can accidentally add developer output, crash logs or recordings.
Layout contract 2 verifies the shared `challenge2027Layout.m` hash on every
launch. The scene MAT and original/generated artwork are archived and are no
longer checked at student startup. Runtime payload hashes are unchanged.
Changing the layout requires a reviewed matching executable; a mismatch stops
startup rather than displaying a map inconsistent with the world.

The separate MATLAB Airfield Map and Sky Hogg renderer have been retired. The
HUD map remains active. Internal `CustomAircraft` actor names and the shared
pose-packing library block are retained for compatibility; they are not an
additional aircraft or a second renderer.

<a id="flight-hud-signal-contract"></a>

### Signal contract

The read-only HUD adapter receives time, guarded model airspeed, NED Euler angles,
pre-actuator throttle/elevator/aileron/rudder commands, altitude-up position and
NED velocity. No new aircraft measurements are calculated, and nothing feeds
back to physics.

Flight Parameters is also carried as the nested `ACStates.FlightParameters`
bus. Unreal's existing state selector reads
`FlightParameters.AirspeedGuarded_mps` directly from that bus; there is no
separate scalar airspeed input through the visualization hierarchy. This is
the existing guarded air-relative speed in m/s, not ground speed or a new
sensor calculation. The separate `FlightParameters` workspace log is retained
for compatibility; the ACStates log additionally contains the same parameters.

- Core message: 12 binary64 values, protocol version 1, tag `SAEFlightHUD_v1`.
  Fields: version, session, sequence, time, validity, airspeed, heading, roll,
  throttle, elevator, aileron, rudder.
- Extended map message: 46 binary64 values, protocol version 2, tag
  `SAEFlightHUD_Map_v2`. Existing map geometry/state fields followed by pitch
  in degrees and vertical speed `-V_down` in m/s (positive climbing).
- Units: m, m/s, degrees and throttle percent. Heading wraps 0–360.
  Commands are not actuator-feedback measurements or raw transmitter sticks.
- Display transport follows model-local `aircraftVisualData.Scene.SampleTime_s`
  (0.02 s / 50 Hz). Physics remains ode4, 0.02 s, with a 240-second maximum.
- HUD session/sequence numbers are transport metadata, not submission run IDs.
  Invalid samples are marked invalid rather than displayed as fresh measurements.

The HUD includes flight values, control values, attitude indicator and airfield
map/distance information. Stall-speed colouring and live mission phase/progress
remain deferred. HUD thresholds/layout are in the retained
Unreal source configuration; changing the compiled UI requires rebuilding it.
Admin replay, synthetic test packets and video helpers are not shipped.

<a id="post-flight-results"></a>

## Post-flight results

Heading displays use 0 to 360 degrees, with 360 equivalent to 0. Numeric
readouts use [0,360); the performance plot has fixed limits [0,360] and breaks
its line at wrap crossings. The Unreal HUD map uses the same convention; the separate MATLAB map is retired.
Recorded attitude and unwrapped internal
turn calculations are unchanged; wrapping is for presentation only.

Open `Virtual_Environment.prj` first. One review represents one flight. Importing
or reviewing does not run setup, alter aircraft data, save a submission or upload
anything. Core graphical review uses direct MATLAB figures; the built-in UAV
Toolbox Flight Log Analyzer remains optional. No new app is required. See the
[viewer and annotation workflow](#flight-log-analyzer).
The **Flight Analysis Report** shortcut also offers mapped MAT-file export
for selected runs, and reopening those exports in Flight Log Analyzer using
its supported workspace-import confirmation. Exports live in
`Results/FlightLogs`, not in Submission. They do not replace flight recordings.
To regenerate an older analyzer export with missing plots/channels, choose
**Review / export run**, select the original full flight recording and export
under a new filename. **Open exported log** restores only the saved export;
it cannot recover omitted channels. After workspace import, custom XY/XYZ
plots require **Add Signal**, axis assignments and **Update**; see the
[plotting instructions](#flight-log-analyzer-import-and-plot).
The Command Window report and simulation-completion dialog use
this results layer. When workspace result assignment is enabled, the detailed
review is available as `simulation.Results`. The legacy
`runPostFlightAnalysis` wrapper still accepts an explicit result-variable
override, but no standalone result/data aliases are created by default.

New run-start snapshots include the explicit MathWorks challenge mission
contract. Reports show every detected turn, primary-turn radial/heading checks,
numeric limit margins, phase summaries and runway landing diagnostics.
Archived records keep their own analysis and settings. See the
[data contracts and precise event criteria](#core-workflow-implementation).

```matlab
simulation.Results = readPostFlightResults;
plotPostFlightResults(simulation.Results);  % No UAV Toolbox required
disp(simulation.Results.Report)
```

<a id="post-flight-results-after-each-simulation"></a>

### After each simulation

The text/Command Window report, Flight Performance Review figure and Flight
Results window show the saved run's environment name, configured wind speed
at 6 m (m/s), and meteorological FROM direction (degrees clockwise from North).
For example, FROM 270 degrees means west-to-east. Values use one decimal place;
zero reference speed is calm, with no applicable direction. Missing or invalid
metadata is shown as unavailable, never replaced by today's environment.
These are reference settings, not a measured wind history: local shear,
turbulence and gusts can make the instantaneous HUD wind different. Reviewing
an old flight does not rewrite its recording, original report file or score.

The Command Window shows **post-processing elapsed wall-clock time** and the
current stage, with a best-effort update every second. Timing starts when the
StopFcn identifies the recorded run, includes the recorder-finalization wait,
and ends after the requested plots/results window have passed through `drawnow`.
Explicit reviews start timing when `reportPostFlightResults` is called.
The results window omits elapsed time; diagnostics remain in the Command Window
and the recorded post-processing breakdown.

The per-stage breakdown is printed and retained in
`simulation.Results.PostProcessing` when normal workspace assignment is enabled:

```matlab
simulation.Results.PostProcessing.TotalElapsed_s
simulation.Results.PostProcessing.Stages
```

Direct callers receive the same information in the returned review. It contains
the original Run ID, start timestamp, processing status, total seconds and a
table of stage durations/cumulative elapsed seconds. This is presentation
metadata, not simulation time, score or a change to the immutable flight record.
It remains in the session unless the review is explicitly exported; the normal
flight-report TXT and candidate MAT formats are unchanged.

If MATLAB's UI thread or timer scheduler is blocked, the visible counter can
pause. The monotonic stopwatch still includes that delay when MATLAB resumes.
`drawnow` timing measures requested UI processing, not the instant a window is
physically painted on screen. The counter diagnoses delays; it does not by
itself fix scheduling stalls. Its timer is removed when processing exits.

SDI extraction builds a local signal-name index once per review instead of
rescanning every logged signal for each position, velocity and attitude
component. It preserves original signal names, samples and duplicate-selection
behavior. The index is not retained between calls, so later SDI edits are read
afresh. This optimization does not change mission checks or saved run identities.

For each attempt with a captured flight record, the completion callback prints
the full report and publishes a UTF-8 copy as `Results/Reports/<RunID>.txt`.
The completion dialog shows the recorded environment, start time, duration,
flight/design outcomes, termination, measured score and check totals. Failed or
incomplete runs retain their actual status; measured points do not certify
submission eligibility. An attempt that fails before any flight log is produced
has no flight record or score; the Command Window explains this.

1. Select **Open text report (.txt)** to inspect the detailed report.
2. Edit the proposed candidate MAT filename, such as `Lakeland_Attempt02.mat`.
3. Choose **Save candidate** to save that flight under `Results/`, or **Close
   without saving** to retain only the automatic text report and session data.
4. When ready, open **4. Prepare your submission** and explicitly select the
   saved candidate for its matching mission.

Candidate names use 1-96 letters, numbers, underscores or hyphens, starting with
a letter or number, with an optional `.mat` extension. Paths, spaces and Windows
reserved device names are rejected. Existing files are never overwritten.
The friendly filename changes neither the embedded Run ID nor any recorded
aircraft, environment, telemetry, provenance or score. Each dialog remains tied
to its displayed run, even if a later simulation finishes while it is open.
Save locks only that dialog until the atomic file publication completes.

New runs show the dialog by default. For automated/headless work, set
`simulation.Analysis.Options.ShowDialog=false` before simulation. This suppresses
only the popup; reports still print and save when analysis is enabled. Explicit
`ShowPlots=false` separately suppresses figures. No new workspace aliases or
app handles are created. All simulation-duration requirements remain unchanged.

`reportPostFlightResults(record,WriteReport=true)` explicitly requests text
publication outside the callback; its default is `WriteReport=false`, preserving
non-writing callers. It returns `review.TextReport.File` and
`review.TextReport.Error`; these are presentation metadata, not additions to the
immutable `flightRecord`. File errors warn without discarding the flight; the
Command Window report remains available. Identical existing text is reused,
while different text is published with a unique suffix rather than overwritten.
Figures failing to open do not prevent report creation or the completion dialog.

<a id="post-flight-results-flight-analysis-report-shortcut"></a>

### Flight Analysis Report shortcut

**Flight Analysis Report (optional)**, in the last shortcut group,
targets `Analysis/AnalyzeFlightResults.mlx`; run Section 1 or Run All. This is an optional review
tool, not a required step for submitting flights.
There is no intermediate file-opening function or second Run click. Choose
**Review / export run**, then one or more **Session runs** or **Saved files**,
or choose **Open exported log** for an earlier analyzer export. You can also
run this same file in the editor at any time. Session choices show environment,
flight status and original Run ID.
The selected runs are reviewed individually, using their recorded configuration.
Before showing the selector, the shortcut recovers pending stopped-run
finalizers in the current project. Recovery may publish their normal text
reports, plots, completion dialogs and `simulation.Results`, using captured
analysis options. Canceling the selector creates no candidate or analysis
export files; it does not undo a recovered report. This does not rerun setup or fly.

Challenge reports follow the supplied text format: result and stage points,
checks in flight order, all turns, diagnostic geometry, flight phases, landing,
notes, missing inputs and each check's basis. Numeric distances use `m / ft`.
The report is generated from measured values; the example numbers are not copied.
Legacy logs keep their existing report. Original records are never rewritten.

The last selected review is kept in `simulation.Results`. Reports print to the
Command Window. Set `Export=true` in the workflow call for a confirmed export
containing `report.txt`, tables and `flightPerformance.png`. This is an analysis
export, not a submission. To preserve a session recording separately, use
`listFlightRuns` and `saveFlightForAnalysis("Run_<ID>")`. A review of a saved file
already has its source on disk; do not confuse it with the latest session run.

Direct calls are also supported:

```matlab
reviewSelectedFlights(["Run_<first_ID>","Run_<second_ID>"]);
reviewSelectedFlights("Results/Run_<ID>.mat",ShowPlots=true);
```

<a id="post-flight-results-review-the-latest-flight"></a>

### Review the latest flight

After simulation, `Finalizing recorded flight` can appear briefly while the
recorder finishes its termination metadata. The existing report and completion
dialog open afterward; there is no additional student step. This background
finalization does not stop or extend the simulation. It retries at 0.1-second
intervals, for at most 300 attempts, then retains unknown termination if the
recorder still has not supplied it. Elapsed time alone never establishes normal
termination. This is an attempt limit, not a wall-clock guarantee: a stalled
MATLAB timer may execute no attempts at all.

For scripted/MCP runs, explicitly finalize after `sim` returns:

```matlab
out = sim("FlightSimualtion");
finalizePendingFlightRuns("FlightSimualtion");
```

For a manual Run whose report did not appear, open **Flight Analysis Report
(optional)** or run `finalizePendingFlightRuns`. No timer callback is needed
for this recovery. Pending jobs retain their exact SDI run ID and run-start
snapshot independently of the timer. One metadata check is made per matching
job; missing metadata remains pending until the existing poll limit is reached,
then termination remains unknown, never inferred as normal. Active models are
skipped. Jobs from other projects are not processed. Repeated recovery calls
do not duplicate finalized records or reports. `Completed` in the recovery
summary means finalization completed, not mission pass or submission eligibility.

This is a same-session fallback for runs captured by the updated workflow; it
does not reconstruct missing snapshots after restarting MATLAB or recover old
jobs created before this change. It does not repair MATLAB's timer scheduler.
Automatic manual-Run reporting continues to use the existing timer path.

Each finalizer is bound to its original SDI run and captured configuration.
Duplicate callbacks cannot rewrite a retained record. A late older flight is
still available by its Run ID but cannot replace a newer attempt as latest or
overwrite that attempt's `simulation.Results`. Switching projects before
finalization cancels report publication with a warning; it does not write the
old flight into the newly opened project.

New recordings trace the connected command source upstream from the actuator
input, including direct recorded inputs and the selected manual-switch branch.
Disconnected replay blocks are not evidence of replay. Recorded or mixed
recorded commands retain `HumanFlown=false`; unsupported/unresolved routing is
recorded as unknown, never assumed to be live pilot input. Recording-completeness
eligibility and live-pilot submission provenance remain different concepts.

```matlab
review = readPostFlightResults;
disp(review.Report)
disp(review.Checks)          % Every passed, failed and unevaluated flight check
disp(review.Events)          % Liftoff, turn, touchdown, stop onset/acceptance
disp(review.MissingInputs)   % Missing recorded inputs and why they matter
```

This selects the latest completed record from the session registry, never an
unrelated base-workspace `out` variable. If a new attempt produces no record,
the latest selection remains unavailable; it does not fall back to an older
successful flight. Select an older run explicitly using `listFlightRuns`:

```matlab
review = readPostFlightResults("Run_<ID>");
```

<a id="post-flight-results-import-saved-data"></a>

### Import saved data

```matlab
review = readPostFlightResults("Results/Run_<ID>.mat");
candidates = inspectPostFlightFile("Results/myFlight.mat");
review = readPostFlightResults("Results/myFlight.mat", ...
    Variable="simulationOutput");
review = readPostFlightResults("Results/myFlight.csv");
```

Relative paths are resolved against the open project, not MATLAB's current
folder. Absolute paths are also accepted. Only open trusted local MAT files:
MATLAB can instantiate saved objects while loading them. No selected script is
executed. A file with multiple recognized flight sources requires an explicit
`Variable` selection; the importer does not guess from the filename.

Recognized MAT variables are `flightRecord`, `postFlightResults`,
`simulationOutput`, `out`, `ACStates` and `flightData`. Explicit in-memory
`Simulink.SimulationOutput`, `Simulink.sdi.Run`, aircraft-state structs and
canonical tables are supported too:

```matlab
review = readPostFlightResults(out); % Explicit selection, not an implicit fallback
run = Simulink.sdi.getRun(selectedRunID);
review = readPostFlightResults(run);
```

CSV telemetry needs numeric, strictly increasing `Time_s`, `North_m`, `East_m`,
and `AltitudeAGL_m` or `AltitudeMSL_m`. `GroundSpeed_mps` is recommended; when
absent the existing engine derives horizontal speed from position. Supported
legacy column aliases are those recognized by `extractFlightData`.
Time is in seconds, horizontal positions and altitude in metres, speed in m/s.
Position/state altitude follows this project's positive-up logging convention.
Command-only CSVs are not aircraft telemetry. Invalid or duplicated timestamps
are rejected; the importer does not silently reorder or discard those samples.

<a id="post-flight-results-recorded-context-and-missing-inputs"></a>

### Recorded context and missing inputs

Saved flight records retain their own aircraft, payload, SAE class/year,
environment, validation and analysis settings. Opening a record preserves its
original analysis, even if today's setup has changed. Explicit reanalysis uses
the recorded settings and keeps both versions:

```matlab
review = readPostFlightResults("Results/Run_<ID>.mat",Reanalyze=true);
originalAnalysis = review.ArchivedAnalysis;
```

For raw legacy telemetry only, `Snapshot=recordedSnapshot` supplies known
run-specific metadata in the format captured by `captureFlightConfiguration`.
Do not supply today's aircraft configuration as historical metadata. Metadata
variables elsewhere in a MAT file are not automatically merged. Missing class,
payload, masses, runway geometry, ground reference, design validation and
termination information remain listed in `MissingInputs`. Explicit snapshots
for raw imports are user-provided context, not verified run-start provenance.

Flight completion, termination, design validation, flight checks, raw payload
arithmetic, score eligibility and submission readiness are separate results.
Missing runway geometry does not become a runway pass. Unknown ground reference
makes altitude-based events provisional. Ground speed is not airspeed; a course
derived from position is not measured aircraft heading. The existing backend
does not provide Advanced delivery/capture/autonomy scoring.

`review.Analysis` is the original or explicitly recomputed engine report;
`review.Checks`, `review.Summary` and `review.Report` include review safeguards
for missing metadata. These safeguards do not rewrite the original record.
Flight-line timing assumes the log starts at the call to the line, and ground
contact is inferred from altitude. They are not new measured signals.

Stop onset is the start of the continuously stopped interval. Stop confirmation
is the first recorded sample after its required duration while still grounded
and below the recorded speed threshold. Normally this requires below **0.05 m/s
for 1 second**. For new challenge runs, after takeoff a grounded aircraft below
0.05 m/s at the 240-second mission endpoint is accepted even if the final stopped
interval is shorter than one second. This is reported as **Accepted at mission
end**, never as an observed one-second confirmation. A full start-to-end recording,
recorded model start time and normal `ReachedStopTime` termination without errors
are required; early, truncated and unknown-termination imports cannot use it.
Historical settings without `TerminalStop` retain the full dwell requirement.
Runway and landing-distance compliance remain separate. Ground contact still
uses the existing altitude-based estimate. Reviewing a flight does not change
the original recording or its termination status.

<a id="post-flight-results-maximum-duration-and-early-manual-stops"></a>

### Maximum duration and early manual stops

For new rule contract **2027.3**, keep the model Stop Time at **240 seconds**
but use Simulink **Stop** whenever the team wishes to finish. A clean early
stop is eligible for evaluation even if the mission is incomplete or takeoff
failed. Only earned stages receive points; a zero/partial score does not by
itself block submission packaging. Missing evidence and execution errors remain
visible and do not become a successful flight. Recording eligibility, design
validation, mission success and package readiness are separate results.

Early landing requires the full one-second grounded stopped interval. The
shorter-dwell exception remains exclusive to normal completion at 240 seconds.
There is no landing-triggered automatic stop. Do not trim or pad recordings.
The report shows actual elapsed recording time and the maximum separately from
landing-stop onset. Historical contracts retain their full-duration policy.
See the [single rule amendment register](../Simulation_Duration_Requirement.txt)
for approved wording to incorporate into the DOCX later.

<a id="post-flight-results-export-an-analysis-bundle"></a>

### Export an analysis bundle

```matlab
folder = exportPostFlightResults(review); % Explicit confirmation dialog
% Noninteractive, explicit consent:
folder = exportPostFlightResults(review,Confirm="export");
```

A new `Results/PostFlight_<unique ID>/` folder contains:

- `postFlightResults.mat`: review, recorded context and preserved original record
- `flightData.csv`, `summary.csv`, `events.csv`, `missingInputs.csv`
- `flightChecks.csv` when checks exist, and `report.txt`
- `phases.csv` and `turns.csv` for challenge records
- `flightPerformance.png` (disable with `IncludeFigures=false`)
- `COMPLETE.txt`, written last after successful export

Exports never overwrite earlier files. Interrupted exports retain partial files
without a completion marker. `Confirm="cancel"` writes nothing. Results and
historical test logs are excluded from public packages. For an actual submission
use the existing explicit flight-saving and Prepare Submission workflow; a CSV
or analysis export alone is not a submission recording.

<a id="post-flight-results-main-model-runway-and-class-limits"></a>

### Main-model runway and class limits

New `FlightSimualtion` runs capture the common scene runway at simulation start:
200 m long and 12 m wide, spanning scene-local X = -7 to 193 m. Coordinates use
the resolved initial position and scene transform, so East, West and sea-level
runs retain their own explicit geometry. The START marker remains the zero
station for radial turn checks. For new challenge-contract records, the landing
limit is measured along the runway from touchdown to stop, not from START.
Containment is checked throughout rollout, including stop confirmation.

`Flight status: Complete` and `Runway containment: Pass` mean the recorded
aircraft landed and stopped on that physical runway. They do not imply SAE
compliance. Micro still requires the applicable 15.24 m takeoff limit and
60.96 m landing zone, and `DesignStatus` retains the run-start design checks.
Imported and older records without explicit geometry are not silently assigned
the current scene; their missing inputs remain visible.

<a id="flight-log-analyzer"></a>

## Flight Log Analyzer

Open `Virtual_Environment.prj` first. UAV Toolbox is required for the viewer.
Run `openFlightLogAnalyzer` after reviewing a simulation, or select a flight
explicitly. Analysis tools remain available by command, without extra project
menu shortcuts. **Flight Analysis Report (optional)** is in the final
**5. Optional Analysis** shortcut group and offers this workflow:

1. Use **Flight Analysis Report (optional)** to access `Analysis/AnalyzeFlightResults.mlx`.
   Run Section 1 or Run All, then choose **Review / export run**. Run All stops
   after this main workflow; run later sections individually for explicit tasks.
2. Select session runs or saved flight recordings and read their reports.
3. Choose **Export MAT** or **Export + open** and save a new file under
   `Results/FlightLogs`. Existing files are never overwritten.
4. In the app, select **Import > From Workspace**, select the mapping
   **saeFlightMapping** and log **saeFlightLog**, then **Import**.
5. Later, run the same shortcut and choose **Open exported log** to select
   the MAT file, reload its saved mapping/data, and reopen the app.

R2025b has no documented command for importing custom data directly into the
app: step 4 is still required. The exported MAT is **custom log data, not an
Open Session file**. After importing, use **Save Session** in the app to create
its native session MAT file; that file can be reopened directly with **Open
Session**. No unsupported app internals or simulated autopilot logs are used.

Commands are also available:

```matlab
openFlightLogAnalyzer                         % Latest retained session flight
openFlightLogAnalyzer("Run_<ID>")              % Explicit earlier session flight
openFlightLogAnalyzer("Results/Run_<ID>.mat")  % Saved flight
openFlightLogAnalyzer("Results/flight.mat",Variable="simulationOutput")
exportFlightLog("Results/flight.mat")          % Export dialog; never overwrites
openFlightLogAnalyzer(SelectFile=true)         % Pick exported or original data
% Noninteractive export, followed by loading with no workspace side effects:
file = exportFlightLog("Run_<ID>",Confirm="export");
[logData, mapper, metadata] = loadFlightLog(file);
```

If no flight was retained, the launcher reports that instead of opening stale
workspace data. Use `listFlightRuns` to find earlier session IDs or supply a
saved file. Imports with multiple supported MAT variables require `Variable`.
Paths resolve against the project, not the current working directory.

<a id="flight-log-analyzer-import-and-plot"></a>

### Import and plot

1. In Flight Log Analyzer select **Import > From Workspace**.
2. Select log data **saeFlightLog** and signal mapping **saeFlightMapping**.
3. Click **Import**, then **Add Figure**.
4. Add **Trajectory**, **Height**, **Attitude** or **Velocity** from the gallery
   when their required signals are present.
5. For ground speed, true airspeed or controls, add a custom **Timeseries** plot,
   click **Add Signal**, double-click its Y-Axis field, select the desired
   group/field in the Signal Browser, and click **Update**.
6. A custom **XY** or **XYZ** plot starts with an empty Signals table. Click
   **Add Signal**, assign **each axis** in the Signal Browser, then **Update**.
   For a local XYZ trajectory use `LocalENU.X` (East), `LocalENU.Y` (North),
   and `LocalENU.Z` (AGL height). For XY use the first two. Merely selecting
   the plot type does not assign signals or draw a trajectory.

R2025b's app gallery uses `LocalENU` for **Height** and **Trajectory**, while
the command-line mapping viewer can also plot `LocalNED`. New exports include
both coordinate representations. `logData.AvailablePlots` lists command-line
`show` plots, not the app gallery; custom names such as **RecordedControls**
are accessed in the app through **Timeseries** and the Signal Browser.

<a id="flight-log-analyzer-older-exports-with-missing-plots"></a>

#### Older exports with missing plots

Exports made before the duplicate-channel/gallery fix may contain only position
and ground speed even when the original recording contains attitude, velocity
and commands. Choose **Flight Analysis Report (optional) > Review / export run**, select the **original
full flight recording**, then **Export + open** with a **new filename**. Import
the new workspace log/mapping in FLA. **Open exported log** reloads exactly what
was saved; it cannot recover channels omitted from that export. Original files
and old exports are not overwritten. If the full recording is unavailable,
only the channels already present in the export can be viewed.

The default GPS/indicated-airspeed plots are not populated using synthetic
sensor values. Use `GroundSpeed.Speed` and `TrueAirspeed.Speed` for the actual
available quantities. Missing signals are listed in
`saeFlightLog.UnavailableSignals`, not replaced with zeros or another quantity.

Only the two reserved import variables `saeFlightLog` and `saeFlightMapping`
are exposed for the app. The review lives in `simulation.Results`. Setup,
aircraft data, original flight recordings and existing analysis are unchanged.
Loading an analyzer export does not replace `simulation.Results`: it restores
only its saved log and mapping, not a new or reanalyzed review.
The documented app launcher does not take a log argument; workspace import is
an explicit step. No unsupported app internals are used for automatic import.

For programmatic preparation without opening the app or assigning workspace
variables:

```matlab
[logData, mapper, review] = prepareFlightLog("Results/Run_<ID>.mat");
disp(review.Report)
disp(logData.UnavailableSignals)
plots = show(mapper,logData,PlotsToShow=["Trajectory","Height","Speeds"]);
```

Choose available names from `logData.AvailablePlots`; not every imported
recording contains the same channels. `show` opens the mapper's supported
MATLAB figures; it does not import a session into the app.

<a id="flight-log-analyzer-signal-contract"></a>

### Signal contract

The main model uses signal-contract version 2 names; `flightSignalContract`
lists every mapping and physical meaning. Legacy aliases below are accepted
only by readers. Historical recordings are not rewritten.

| Recorded quantity | Analyzer signal | Convention |
| --- | --- | --- |
| `ACStates.PositionNEAltitude_m` (old `Xe`) | `LocalNED.X/Y/Z` | metres; Z = negative AGL height |
| Same recorded position (display conversion) | `LocalENU.X/Y/Z` | metres; East, North, positive-up AGL height; app Height/Trajectory gallery |
| `ACStates.VelocityNED_mps` (old `Ve`) | `LocalNEDVel.VX/VY/VZ` | m/s; already north/east/down |
| `ACStates.AttitudeEuler_rad` (old `Euler_angles`) | `AttitudeEuler.Roll/Pitch/Yaw` | radians; degrees in tables are converted |
| `ACStates.AngularRateBody_radps` (old `wb`) | `AttitudeRate.BodyRotationRateX/Y/Z` | rad/s |
| `ACStates.VelocityBody_mps` (old `Vb`) | `BodyVelocity.U/V/W` | m/s; body velocity, not automatically airspeed |
| Recorded horizontal speed | `GroundSpeed.Speed` | m/s; canonical position-derived fallback is noted in review |
| Legacy `FlightParameters.TAS` / explicit `TrueAirspeed_mps` | `TrueAirspeed.Speed` | v1 compatibility mapping; historical TAS naming alone does not establish an unguarded sensor measurement |
| `FlightParameters.AirspeedGuarded_mps` | `GuardedAirspeed.Speed` | model's numerically guarded value, not an airspeed sensor |
| Historical `Actuator_deflections` / `Actual*` columns | `LegacyRecordedControls` | surface degrees; throttle percent; actuation stage not established by these names |
| `ACStates.ControlCommands`, `Pilot_Inputs`, `PilotCommands` / named command columns | `CommandControls` | calibrated pre-actuator surface degrees; throttle percent |
| Named altitude / heading commands | `CommandAltitude` / `CommandHeading` | metres / radians |
| Recorded yaw / optional heading command (display copies only) | `Heading.Degrees` / `CommandHeadingDisplay.Degrees` | degrees in [0,360); 360 = 0; Euler attitude remains unchanged |

<a id="flight-log-analyzer-analyzer-export-contract"></a>

### Analyzer export contract

`exportFlightLog` saves three variables in a versioned MAT file:
`saeFlightLog` (schema 1 data, RunID, source, signals and measurement tables),
`saeFlightMapping` (validated `flightLogSignalMapping`), and `flightLogExport`
(export schema 1, creation time, MATLAB release and analysis-only purpose).
`loadFlightLog` validates schema, finite values, increasing duration timestamps
and mapping compatibility before exposing data. Both export and reload require
UAV Toolbox, preserve signal sample times and units, and perform no resampling
or score recalculation. Only load trusted MAT files (they contain MATLAB objects
and mapping function handles). Exported mapping handles carry only their signal
names, not a captured review or an absolute repository path.

The custom **Heading** plot uses degrees in [0,360); native Euler signals keep
their recorded radians. The direct performance plot breaks lines at the wrap
seam. The app's standard time-series renderer may connect across 0/360; that is
a display seam, not an instantaneous physical rotation.

Optional table columns use the explicit names in `prepareFlightLog`. Native
vector and component-wise SDI signals are supported. Native optional channel
timestamps are retained; components with inconsistent timestamps are not
silently resampled. Invalid samples and conflicting units are reported.
Repeated copies of a native channel (including canonical/legacy aliases and
whole-vector/component representations) are accepted only when the requested
component values, native timestamps and declared units match **exactly**.
The comparison uses no tolerance, interpolation or unit-conversion equivalence.
Invalid or conflicting copies remain unavailable; canonical table values do
not hide that conflict. The original record retains all of its entries.
Position and ground speed use the canonical table already used by the analyzer.
`ACStates.AttitudeQuaternion` (old `q`) is not pitch rate.

Without a recorded ground reference or explicit AGL data, `LocalNED` and `LocalENU` are omitted
and `PositionMSL` is exposed instead. No GPS, heading-from-ground-track, or
indicated-airspeed measurements are invented. Existing records and exported
reviews continue to use their own configuration; today's setup is never used
as historical context. See [raw import metadata](#post-flight-results).

<a id="flight-log-analyzer-takeoff-landing-and-ground-roll-annotations"></a>

### Takeoff, landing and ground-roll annotations

The existing `readPostFlightResults` / `analyzeFlightData` engine supplies all
event times and roll distances. `saeFlightAnnotations` only adapts those results
into event tables; it does not introduce another event detector or score engine.
New challenge records include `RollStart`, `ClimbComplete`, `Return` and every
`TurnNStart`/`TurnNEnd`. `FirstTurn` remains an alias for `Turn1Start`.
Phase intervals and measurements are in `logData.Phases` and
`logData.PhaseMeasurements`. Ground-roll annotations use detected acceleration
onset for new challenge records, not log start. Legacy results retain their
original recorded assumptions.

In **Annotate > Add Function**, register:

| Function name | Label type | Optional additional argument |
| --- | --- | --- |
| `saeFlightEventPoints` | Point | `"All"`, `"Liftoff"`, `"FirstTurn"`, `"Touchdown"`, `"StopOnset"`, `"StopConfirmation"`, `"TerminalStopAcceptance"` |
| `saeGroundRollRegions` | ROI | `"Both"`, `"Takeoff"`, `"Landing"` |

Click the function in the Annotate gallery, leave selected signals empty, enter
the optional argument if wanted, and click **Run**. Select the resulting
annotations for the desired plot. Separate calls let you give each event a
clear label using **Rename Label**. The callbacks consume only the imported
log, so loading another flight does not reuse the previous flight's events.

- Takeoff is the existing sustained-liftoff detection, not a brief bounce.
- New challenge takeoff ground roll runs from **detected acceleration onset to
  liftoff**. Only legacy records use log start as an assumed roll origin.
  No taxi phase or brake-release sensor is modeled.
- Landing ground roll runs from inferred touchdown to **stop onset**.
- **Stop confirmation** is separate: by default below 0.05 m/s continuously for
  one second while grounded. The recorded analysis settings determine it.
- **TerminalStopAcceptance** identifies the approved grounded, below-0.05 m/s
  exception at the normally completed 240-second mission endpoint. It is not a
  one-second confirmation. Legacy snapshots do not silently acquire this policy.
- No detected liftoff means no takeoff region; no confirmed or terminally
  accepted stop means no completed landing-roll region. Zero-duration rolls
  have event points only, not a fabricated nonzero interval.
- Provisional events with unknown ground reference stay in the report and
  event tables but are not emitted as confirmed app annotations.
- Annotation presence is not a competition pass. Runway geometry, class,
  payload, termination and design validation remain independent checks.

Inspect the same results in MATLAB:

```matlab
saeFlightLog.Events
saeFlightLog.GroundRoll       % Distance_m, Status, and Assumption
simulation.Results.Checks
simulation.Results.MissingInputs
```

The app's **Save Session** explicitly saves a viewer session; it is not a
submission recording. Existing explicit analysis/submission save workflows
remain unchanged. No auto-stop, private evaluation, physics, live-script formatting,
Advanced delivery/capture dynamics or visualization-scene changes are made.

<a id="flight-log-analyzer-documentation"></a>

### Documentation

- [Flight Log Analyzer (R2025b)](https://www.mathworks.com/help/releases/R2025b/uav/ref/flightloganalyzer-app.html)
- [Custom log mapping](https://www.mathworks.com/help/releases/R2025b/uav/ug/visualize-custom-flight-log.html)
- [Custom annotation functions](https://www.mathworks.com/help/releases/R2025b/uav/ug/add-custom-functions-in-flight-log-analyzer-app-to-detect-regions-or-point-of-interest-for-analysis.html)

<a id="submission-workflow"></a>

## Prepare a submission

Open `Virtual_Environment.prj` first. Use **4. Prepare your submission** or `prepareSubmission`.
Aircraft setup, preflight validation, simulation, and submission remain separate
responsibilities within that same project.

Normal launches start with blank team fields, **Select Competition**, **Select
class**, no selected setup and no selected flights. Existing recordings remain
available to choose; neither a previous draft nor workspace values are filled in.
To resume saved work explicitly, run
`prepareSubmission(DraftFile="Submission/submissionInfo.json")`, substituting
the actual saved draft path if different.

To reopen your saved draft, use
`prepareSubmission(DraftFile="Submission/<your-draft>.json")` with its actual
saved path. The active
draft appears in the window title and review summary; save/reload/export all
use that file. A new blank submission uses `Submission/submissionInfo.json` if
unused; otherwise it gets an unused `Submission/submissionInfo_<ID>.json` path.
Opening or closing an unchanged blank app creates no draft file. Only **Save
draft** (or accepting Save on close) writes it. Reload restores the active draft,
not a different previously saved submission.
See [Regular submission preparation](#submission-practice) or
[Micro submission preparation](#micro-submission-practice).
Calling `prepareSubmission(DraftFile="...");` without requesting an output
opens the app without adding an app handle to the base workspace.

<a id="submission-workflow-before-flying"></a>

### Before flying

1. Save and run the complete Excel or DATCOM setup with the team's real inputs.
2. Use **2. Validate Aircraft Design** to open `Validation/validateSAEAeroDesign.mlx`.
   Choose Regular,
   Advanced or Micro and enter only that section's inputs. Regular requests
   empty/filled bottles; Micro requests internal payload and external article
   type/mass. Advanced static validation remains available; mission events are
   deferred. Confirm matching setup loading or supply revised CG and inertia.
3. Save the setup and validation scripts before running them. Setup records
   its actual source files; validation automatically retains/selects an internal
   immutable record. No manual configuration MAT-file selection is required.
   Class selection runs its selection section, not the final validation
   or submission. Save and Run All to retain a complete validation result.
4. Complete the original calibration workflow and run the simulation. The
   recorder compares the actual model-resolved aircraft values with validation.
   Selecting a setup in Submission does not apply data to the model.

Changing aircraft data, payload, competition/class, source files or rules
requires revalidation and a new configuration. Changing only team identity
does not. Each simulation is a single flight.

For challenge contract 2027.3, 240 seconds is a maximum. Teams may stop early
and submit an incomplete flight with its earned partial or zero points.
Keep the model Stop Time at 240 seconds and use Simulink Stop; do not trim or
pad saved files. A manual stop is not mission success. The selection summary
shows recording eligibility and measured points separately from design/flight
outcomes. Package readiness continues to check assets and provenance, not a
full-score requirement. Error/unknown recordings are not silently certified.
See the [approved rule amendment register](../Simulation_Duration_Requirement.txt).

<a id="submission-workflow-four-submission-steps"></a>

### Four submission steps

| Step | Input and action |
| --- | --- |
| Team | Team name, university, country, team number, competition event and SAE class. Choose **SAE Aero Design East** or **SAE Aero Design West**; **Select Competition** is an unselected placeholder. Leading zeroes in team numbers are retained. |
| Aircraft Setup and Model | Select the saved Excel or DATCOM setup script. Review the automatically resolved input files, `Simulation/FlightSimualtion.slx` / `Aircraft Dynamics`, payload, freshness and individual rule results. **Use validated setup** picks up a newly completed validation. No code runs merely from selecting a file. |
| Submission files | **Select Mission 01 - Sea Level Standard**, **Select Mission 02 - Competition Environment**, then select the engineering report PDF. Review the recorded facts and confirm each copy. |
| Review/export | Save the metadata draft, inspect the package preview and then confirm local export. The exact selected files and their checksums are retained in a manifest. |

Only the chosen flights are included. Running a simulation creates a text report,
but neither it nor opening the app saves a candidate or submits a flight.
No video-link fields, duplicate project or
per-flight model copies are created.

East/West identifies the submission destination, not the aircraft rule set or
flight environment. Both events use the same SAE class validation. Changing
the event alone does not require aircraft revalidation or relabel saved runs.
Each package requires exactly two independent flights: Sea Level Standard and
the selected competition site. East accepts **Lakeland, Florida only**; West
accepts **Van Nuys, California only**. Fort Worth and custom presets are not
accepted for these mission slots. Changing the event requires selecting the
matching site recording and a report with the updated event filename.

<a id="submission-workflow-local-files"></a>

### Local files

Teams prepare their own saved Excel/DATCOM setup script and input datasets,
class/loading declaration, team draft, engineering-report PDF and two recorded
missions. The application resolves the retained validation/configuration records
and the saved model identity; teams do not need the ready-made example setup or
submission generator scripts as inputs to this workflow. Required synthetic
fixtures are isolated under `Support/Tests`, outside the normal project path.

The public project ZIP includes empty, registered `Calibration`, `Configurations`,
`Results`, `Work` and `Submission` directories. Submission contains its empty
`Flight Data`, `Engineering Report` and `Packages` subdirectories. Your local
contents are never copied into these public directories. Actual submission ZIPs
still include only the explicitly selected mission/report assets and their
required setup/configuration dependencies.

```text
Virtual_Environment.prj
Configurations/Configuration_<ID>.mat       automatic internal validation record
Submission/submissionInfo.json              team and selected references
Results/<candidate_name>.mat                explicitly saved candidates / analysis runs
Results/Reports/<RunID>.txt                 automatic post-flight text reports
Submission/
  Flight Data/
    Mission01_SeaLevel.mat
    Mission02_Competition.mat
  Engineering Report/
    East_Micro_101_TeamAlpha.pdf             example identity only
  Packages/
    East_Micro_101_TeamAlpha_Oct15.zip       final artifact to submit
```

After simulation, use the completion dialog to review the run and score, open
the linked text report, enter a descriptive filename and **Save candidate**.
**Close without saving** creates no candidate MAT file. Alternatively use
`saveFlightForAnalysis` (or the compatible `saveFlightForSubmission` command);
both retain candidates under `Results/`. The optional `CandidateName` argument
sets a friendly filename; without it, commands keep the original Run ID filename.
No run is copied to a mission slot automatically. The app's file pickers may
select trusted recordings elsewhere, including legacy environment folders or
outside the project. Automatic discovery intentionally reads only
`Submission/Flight Data/`; it does not scan practice/history folders.

Each confirmed import copies the entire MAT file byte-for-byte. The original
Run ID, environment, configuration, signals, analysis and origin remain intact;
only the destination filename changes. A record originally saved for analysis
keeps that original flag. The draft's explicit mission selection is the approval
to include it. Source files are never moved, deleted or rewritten.

There is one active mission/report asset set per project. Replacing a selected
file requires confirmation and invalidates older draft receipts. Keep other
candidate runs in `Results/` or another folder, not in `Flight Data/`.

`Flight Data/` must contain exactly the two filenames above (case-sensitive),
with no extra files or nested folders. `Engineering Report/` must contain exactly
one file named `Competition_Class_TeamNumber_TeamName.pdf`, where Competition
is `East` or `West`. The app reports the exact expected name for the entered
identity. No report text, pages, figures or engineering contents are parsed,
scored or evaluated. Count, existence, filename and selected-file identity are
the only report checks. Generated assets are excluded from the public package.

<a id="submission-workflow-how-to-identify-a-flight"></a>

#### How to identify a flight

A Run ID is generated at simulation start from a UTC timestamp with milliseconds
and a random UUID suffix. It is an internal traceability key, not a compliance
rule imposed by the SAE rulebook. Do not edit the embedded ID. The app shows the
recorded environment, local recording-start time (with timezone), duration,
flight outcome, design outcome and provenance before you confirm a candidate.
An outcome of `Complete` does not imply passing every flight or design check.
Use the post-flight results to decide whether that is the run you want to submit.
Candidate filenames can be descriptive (for example `SeaLevel_Attempt03.mat`);
the app validates their embedded metadata, not the descriptive filename. Only
the two destination filenames in `Submission/Flight Data/` are fixed. Generated
text reports are analysis aids, not substitutes for the engineering-report PDF
or flight MAT files, and are not copied into the submission automatically.

Drafts may be incomplete. Save explicitly; closing or reloading a changed
draft offers Save, Discard, or Cancel. Saving retains one previous JSON draft
as `<draft-name>.previous.json`. External changes are detected so one open
app does not silently replace another app's draft. Restore a previous draft
manually only after closing the app and preserving the current draft.

<a id="submission-workflow-command-line-alternative"></a>

### Command-line alternative

```matlab
info = newSubmissionInfo;                 % creates no files
info.Team = struct('Name',"Team name",'University',"University", ...
    'Country',"Country",'Number',"007");
info.Competition = struct('Name',"SAE AERO DESIGN",'Year',2027, ...
    'Class',"Regular",'Event',"East");
cfg = findValidatedAircraftSetup("SETUP/setupData_Excel_Template.mlx",info.Competition);
info.Configuration = struct('File',cfg.SavedFile,'ID',cfg.ConfigurationID);
info.AircraftSetup = aircraftSetupReference(cfg);
[~,preview] = importSubmissionMission(info,1,"Results/Run_SeaLevel.mat");
disp(preview.Summary)
% After reviewing the candidate, explicitly confirm the copy:
info = importSubmissionMission(info,1,"Results/Run_SeaLevel.mat", ...
    Confirm="copy",ExpectedSourceSHA256=preview.SHA256);
[~,preview] = importSubmissionMission(info,2,"Results/Run_Lakeland.mat");
disp(preview.Summary)
info = importSubmissionMission(info,2,"Results/Run_Lakeland.mat", ...
    Confirm="copy",ExpectedSourceSHA256=preview.SHA256);
% Name the PDF using submissionIdentityName(info)+".pdf" before selecting it.
info = importSubmissionReport(info,"path/to/your/correctly_named_report.pdf",Confirm="copy");
readiness = validateSubmissionInfo(info);
disp(readiness.Issues)
saveSubmissionInfo(info);                 % explicit confirmation
plan = planProjectPackage("submission", ...
    SubmissionInfoFile="Submission/submissionInfo.json");
disp(plan.Files)
package = buildProjectPackage("submission", ...
    SubmissionInfoFile="Submission/submissionInfo.json",Confirm="build");
```

Replace the sample IDs and identity with the actual selected data. Use only
trusted local flight/configuration MAT files.

Metadata schema 4 adds asset receipts (SHA-256 hashes and source filenames).
Schemas 1-3 migrate in memory without changing saved files. Legacy drafts need
explicit mission and report selection before export; choosing the first mission
replaces legacy flight references, not their source files. Schemas 1/2 also need
an explicit event, and schema 1 needs setup selection. This is not revalidation.

For DATCOM, select the propulsion workbook explicitly in the setup script;
it does not inherit the workbook from an earlier Excel session. The supplied
default is `Example/Example_AircraftData.xlsx` for both setup methods.

<a id="submission-workflow-export-checks"></a>

### Export checks

Export requires complete metadata, current setup/rule identities, declared
source attachments, matching flight/configuration IDs and values, and the
same saved model used for the flight. Unsaved model changes, missing files,
duplicate selections, or unlinked legacy recordings block export.

`Fail`, `Incomplete`, and `NotEvaluated` design/flight outcomes are allowed in
a consistent package and retain their original status. A successful ZIP build
is not a passing rule result. No inspection or competition-history checks
are introduced.

Save source files (including native App Designer apps) before export. The
project briefly closes while the allowlisted files are copied, then reopens.
Cancellation is checked between copying/compression stages; it does not
interrupt an individual compression call. The final ZIP appears only after
verification. Nothing is uploaded.

Submission ZIPs are named `Event_Class_TeamNumber_TeamName_MMMdd.zip`, for example
`East_Micro_301_TeamAlpha_Oct15.zip`. Preview shows the proposed filename; export
uses the local date when that build starts, with English month abbreviations.
Filename tokens retain ASCII letters, digits and hyphens; spaces and other
characters are removed. Team-number/name tokens are limited to 16/64 characters
in the filename only; the full entered identity is preserved in the draft.
At least one ASCII letter or digit is required in each token.
The final ZIP is directly under `Submission/Packages/`. Same-name exports require
explicit replacement confirmation; cancelled or failed builds do not replace it.
Transient staging is removed after export. Existing archives are not renamed.
Public-source ZIPs remain separate under `work/packages/`.

<a id="submission-workflow-mission-specific-flight-configurations"></a>

### Mission-specific flight configurations

New loading-enabled setups share one base aircraft across flights. Select the
saved setup as before; the app resolves each selected flight's own immutable
loading/validation record. All selected flights must belong to the same SAE
class, but may have different explicitly prepared payload loadings.
Every flight must match its original configuration ID, resolved inputs and
saved model. The package includes all referenced configurations, not only the
one currently displayed in the app. See [Mission loading](#mission-loading).

<a id="packaging"></a>

## Local project packaging

Open `Virtual_Environment.prj` first. Packaging does not run setup or a flight, change
aircraft data, certify compliance, or upload anything.

Generated results, team submissions and configuration snapshots remain local;
team submission ZIPs must not be included in the public release. This exclusion
does not apply to the student distribution: its core project and required
prebuilt Unreal runtime are supplied as separate release assets.

Release ZIPs and large runtime binaries stay out of normal Git history. Publish
the reviewed core/runtime ZIPs as release assets, not as files inside the source
repository. Students do not need Git LFS, Unreal Editor or a compiler to use them.
Creating these local assets does not itself upload them or authorize a push.

<a id="packaging-preview-before-building"></a>

### Preview before building

```matlab
plan = planProjectPackage("public");
disp(plan.Files)
package = buildProjectPackage("public",Confirm="build");
runtime = buildProjectPackage("runtime",Confirm="build");
```

`buildProjectPackage` also defaults to preview-only. `Confirm="cancel"`
returns without writing. Building requires saved source documents, stopped
and saved models, saved App Designer apps, and saved data dictionaries. The project is briefly closed
during copying and automatically reopened afterward. Save source edits yourself;
the packager never saves or discards them on your behalf.

The public-source ZIP is placed in a unique directory under `Work/Packages/`. Its temporary
staging copy is removed after successful verification, so it does not create
an unreferenced nested MATLAB project. Submission ZIPs go directly into
`Submission/Packages/`; replacing a same-name ZIP requires explicit confirmation.
Open `Virtual_Environment.prj` in
the extracted ZIP before using its shortcuts. No extra project is created for
an individual flight.

Submission filenames use the explicitly selected East/West event, SAE class,
team number, team name and packaging date: `East_Micro_301_TeamAlpha_Oct15.zip`.
The date is the packaging machine's local build-start date, with English month
abbreviations. Preview returns `ArchiveName`; the manifest also records that
name, `PackagingDateLocal` and `SubmissionCompetition`. Full team details remain
in the selected draft. See [submission naming and migration](#submission-workflow).
Public source packages retain `Virtual_Environment_public.zip`.

The complete Unreal-enabled student distribution consists of two downloads:
the small core project ZIP and the matching, versioned `runtime`
ZIP contains only the hash-pinned Windows HUD payload (about 612.2 MiB uncompressed
for runtime `2026b-20261103-hud-spacing-v4`)
and `runtimePackageManifest.json`. Both must be offered together for Unreal
visualization. Extract the core first, then extract the
matching runtime ZIP into that same project root, preserving its
`Support/Visualization/UEVisualization` tree. Distribution layout 3 places the launcher at
`Support/Visualization/UEVisualization/AutoVrtlEnv.exe` with the `AutoVrtlEnv/` and `Engine/` folders
beside it; the runtime ZIP filename includes `_Layout3`. Older runtime ZIPs
that install under Challenge2027 or the earlier runtime location are not the layout-3 asset. The runtime has no
second project, and the executable binary version has not changed.
Reuse it across core updates only when `RuntimeVersion` matches the core manifest;
startup also validates the baked scene contract. No automatic download/install
occurs. The core can use 3D Animation or Off without the runtime.

For an optional single-download format, explicitly pass `IncludeRuntime=true` to
`planProjectPackage("public",...)` or `buildProjectPackage("public",...)`.
Submission ZIPs still exclude the runtime. Separate downloads reduce repeated
transfer, not total installed size. See [Flight HUD](#flight-hud).

<a id="packaging-explicitly-selected-submission-flights"></a>

### Explicitly selected submission flights

Normal simulations never populate `Submission/`. First review the flight and
explicitly save it with `saveFlightForAnalysis` or `saveFlightForSubmission`
(both retain candidates under `Results/`). Use `prepareSubmission` to enter team
information, select the saved aircraft setup, choose the two mission files and
provide the correctly named engineering report PDF.
Then export the saved draft:

Use the actual draft path shown in the app. A normal launch starts blank and
chooses a new filename if `Submission/submissionInfo.json` already exists;
the commands below must name the draft you just saved, not an older submission.

```matlab
plan = planProjectPackage("submission", ...
    SubmissionInfoFile="Submission/submissionInfo.json");
disp(plan.FlightSummary)
package = buildProjectPackage("submission", ...
    SubmissionInfoFile="Submission/submissionInfo.json",Confirm="build");
```

Exactly two independent flights are required in `Submission/Flight Data/`:
`Mission01_SeaLevel.mat` and `Mission02_Competition.mat`. Mission 02 must be
Lakeland for East, or Van Nuys for West. No extra files or subfolders are allowed.
Saved analysis recordings are eligible when explicitly selected and validated;
the import preserves their original bytes, IDs and metadata. Failed or incomplete flights retain
their recorded status; packaging does not turn them into passing flights.

The [submission app](#submission-workflow) keeps identity separate from
preflight validation. It does not request video links. A final archive includes
the automatic validation record, saved setup script and declared input files, checks
freshness, and requires matching linked flights. File-only `FlightFiles` and
`ConfigurationFile` previews remain available, but have `ExportReady=false`:
they cannot be used to bypass final metadata checks. Explicit options supplied
alongside a draft must match its selections. See
[Aircraft configuration](#aircraft-configuration).
Use only trusted locally generated flight MAT files.

<a id="packaging-file-policy"></a>

### File policy

`Support/Packaging/projectPackageAllowlist.m` lists individual reviewed public files.
Unlisted files cannot enter through a folder wildcard. An unreviewed registered
project member blocks packaging until its release status is resolved.
The reviewed Unreal files are registered with the `Distribution` / `Runtime`
label so they appear in Project Files. Their binary directories are not MATLAB
search-path entries. The runtime manifest, not the label alone, controls which
files may ship. They remain Git-ignored and ship in the separate runtime ZIP.
MATLAB's built-in "All project files are under source control" check therefore
flags these runtime files in the development checkout. This is an intentional
distribution exception, not a missing-file or hash failure. Do not force the
binaries into Git to clear it; verify the runtime manifest and release ZIP.

When runtime members are omitted from a core or submission ZIP, MATLAB's
supported filtered export/extraction generates native project definitions
without those members. Preview remains read-only and shows the selected payload;
`plan.ProjectMetadata` identifies this mode and preserves source-metadata hashes.
The final build manifest adds the generated project-definition files and their
actual hashes. All-in-one public builds retain the full project definitions.
Neither mode edits source project XML manually or changes runtime bytes.

The shared `challenge2027RuntimeFiles` list includes only the layout/setup
metadata helpers. The static scene and textures are baked into the separately
shipped executable; no scene MAT or loose panel PNGs are required by the student
model. Layout contract 2 binds the metadata to the reviewed runtime. Scene-
authoring tools, fallback assets, previews and original artwork are excluded. Student
verification tests and required setup examples remain available; they do not
rebuild the scene during simulation.

Neither package kind includes `Evaluator/`, `CAD/`, `Results/`, `Results_1/`, Git history,
`work/`, `Work_MW/`, `ParkedWork/`, `Parking lot/`, `Publication/`, caches, autosaves, backups, diagnostic screenshots, or admin
recordings/replays. CAD is retained locally for future integration. Parked source snapshots are
also denied as setup attachments and are never MATLAB project members.
Public packages include no `Submission/` data. Submission packages include
only the saved metadata draft, two selected mission recordings and one selected
PDF from `Submission/Engineering Report/`. The PDF must be named
`Event_Class_TeamNumber_TeamName.pdf`; report contents are not assessed.
Previous draft backups, old packages and unselected recordings are excluded.

Building uses a temporary ZIP and publishes the final archive only after
verification. Cancellation at a checkpoint or a failed copy removes this
operation's staging files and reopens the project. Cancel is checked between
files and before publishing, not during an individual ZIP compression call.

`packageManifest.json` records relative paths, byte sizes, SHA-256 hashes and
selected-flight statuses. The packager checks copied file hashes and the final
ZIP entry list. A manifest provides traceability, not a digital signature or
tamper-proof certification. Always review the candidate files before release;
an allowlist does not sanitize personal information embedded in an allowed file.

<a id="packaging-before-publishing-through-git"></a>

### Before publishing through Git

The public ZIP allowlist is not a Git publishing filter. Git commits the index,
not the ZIP preview. In particular, `.gitignore` does not remove already tracked
files. Review the staged file list and `git ls-files -ci --exclude-standard`
before committing. Private archives, agent/session notes, recordings, recovery
files and personal drafts must not remain tracked or be newly staged.

Preserve local private material when removing it from tracking. Do not use a
recursive clean/reset to prepare a release, and do not rewrite historical flight
metadata to make demo recordings pass current validation. Review public source
documents and example data independently of package-membership checks.

The student default must work from a fresh checkout using the documented setup
and calibrated controller workflow, without local replay commands or archived
work. Complete a clean-workspace setup, simulation, report and submission check
before release. A successful ZIP preview alone does not establish this.

<a id="submission-practice"></a>
<a id="submission-practice-exercise-the-app"></a>

## Prepare a Regular-class submission

Use your own aircraft-kit geometry, mass properties, propulsion and aerodynamic
data with shortcut **1a** (Excel) or **1b** (DATCOM). Save the setup and its input
files, then use **2. Validate Aircraft Design** with Regular class and your
actual payload/loading declaration. Validation saves its receipt automatically.

Use **3. Launch simulation model**, fly and review both required environments,
and explicitly save the runs you want to submit. Use **4. Prepare your submission**
to enter team details, select the saved setup script and choose the two mission
recordings. Do not edit embedded run IDs, environment metadata or hashes.

The [submission workflow](#submission-workflow) explains the strict folder and
filename checks. Mission 01 is Sea Level Standard; Mission 02 is Lakeland for
East or Van Nuys for West. Add your PDF engineering report. Review and export
after resolving missing assets and configuration mismatches. Export success
does not mean the recorded design or flight outcomes passed.

Ready-made setup/submission generators are not student preparation steps.
Optional regression fixtures live under `Support/Tests`; see
[student verification checks](../Support/Tests/README.md). They exercise success
and rejection paths with explicitly synthetic data and cannot replace flown
mission recordings.

<a id="micro-submission-practice"></a>
<a id="micro-submission-practice-what-this-exercise-proves"></a>
<a id="micro-submission-practice-files-to-use"></a>
<a id="micro-submission-practice-generate-a-practice-draft"></a>
<a id="micro-submission-practice-four-step-app-walkthrough"></a>
<a id="micro-submission-practice-1-team"></a>
<a id="micro-submission-practice-2-aircraft-setup-and-model"></a>
<a id="micro-submission-practice-3-submission-files"></a>
<a id="micro-submission-practice-4-review-and-export"></a>
<a id="micro-submission-practice-verify-the-exported-zip"></a>
<a id="micro-submission-practice-stress-test-checklist"></a>
<a id="micro-submission-practice-generate-fresh-files-without-workspace-clutter"></a>

## Prepare a Micro-class submission

Follow the same [submission workflow](#submission-workflow), selecting Micro
and declaring your own article types, masses and loaded aircraft properties
on the validation page. Do not substitute fixed example values for measured
aircraft-kit data. A current design-validation receipt is not a passing flight.

Retained reference assets in `Example` are `astdatcom.out`,
`Example_AircraftData.xlsx` and `Joystick_Calibration_Example.mat`. They illustrate
input formats; they are not a certified Micro aircraft or submission package.
Calibrate your controller and validate the data you actually intend to simulate.

Choose one reviewed recorded flight per mission using the app's file selectors.
The final assets must be exactly:

- `Submission/Flight Data/Mission01_SeaLevel.mat`
- `Submission/Flight Data/Mission02_Competition.mat`
- `Submission/Engineering Report/East_Micro_TeamNumber_TeamName.pdf` (or `West`)

The app checks the PDF's existence and filename, not its contents. It preserves
recorded IDs and metadata while checking mission environment, configuration
identity and report naming. Save your draft, review validation messages, then
export to `Submission/Packages`. Missing files, extra files and stale or
mismatched configurations must be corrected rather than bypassed.

The shipped Micro regression tests exercise these guards, reconstruction,
workspace isolation and explicit selection. Their synthetic stationary records
remain ineligible as mission evidence; they are optional verification tools,
not an alternative submission workflow.

<a id="submission-app-installation"></a>

## Submission app installation architecture

Installation is not enabled by this change. Opening `Virtual_Environment.prj` continues to
configure the project without silently installing or updating user-level apps.

<a id="submission-app-installation-recommended-design"></a>

### Recommended design

Keep one project and one set of validation/packaging code. Package a small Apps
tab launcher as a `.mlappinstall` file rather than embedding a second copy of
the simulation, Unreal scene, rules and packaging backend inside an installed app.

The launcher should:

1. Resolve the active compatible `Virtual_Environment.prj`, or ask the user to select it.
2. Show the selected project root and release/schema version. Never silently
   switch projects or close unsaved work.
3. Open the project only after confirmation, then launch its `prepareSubmission`.
4. Keep drafts, selected setup, validation receipts and flight files under that
   project. Installed-app directories must not become data storage locations.
5. Retain explicit review/export, allowlisting, source hashes, stale-validation
   checks and the rule that selecting setup files does not execute team code.

This makes the app independently launchable from MATLAB's Apps tab, but not
independent of the selected repository and MATLAB. Installing an app does not
remove product/license dependencies or turn Simulink into a standalone runtime.

<a id="submission-app-installation-installation-and-startup"></a>

### Installation and startup

A future explicit **Install submission launcher** project shortcut can call
`matlab.apputil.install` on the reviewed, locally shipped `.mlappinstall`. The
package and app ID/version must be verified before installing or updating it.
Use MATLAB's normal Apps management for uninstalling it.

Project startup could perform a lightweight, read-only installed-version check.
Offer installation/update only with user consent; remember dismissal. Do not
install on every project open, download code automatically, alter security
settings, or replace other apps. Keep installation separate from validation and
submission readiness, and skip UI installation in automated tests/headless runs.

<a id="submission-app-installation-implemented-project-portability-safeguards"></a>

### Implemented project portability safeguards

The project entry file is now `Virtual_Environment.prj`; its display name is
**SAE Aero Design Virtual Environment**. `resources/virtualEnvironment.json` records the project
identity, submission interface version and project entry filename. Packaging
uses this identity for its archive name and for reopening the project.

The project root is derived from the active project and the backend's actual
location, never from `pwd`. Startup opens the overview using the project root.
Submission paths accept native Windows separators or forward slashes while
retaining project-relative references and rejecting traversal/outside files.

The submission app stays bound to the project from which it was opened. File
operations stop if another project becomes active. Conflicting backend files
on the MATLAB path are reported explicitly instead of using another copy.

The installed MATLAB R2025b marks `matlab.apputil.create` as not recommended
and directs new app packaging to the toolbox workflow. A small `.mltbx` with
an Apps-gallery launcher is therefore the recommended new distribution format.
This choice does not mean packaging the entire repository as a toolbox.
Installer creation and startup installation remain pending approval; no add-on
has been installed by these portability changes.

<a id="submission-app-installation-challenges-and-useful-follow-ups"></a>

### Challenges and useful follow-ups

- Multiple repository copies/releases: bind each app instance to an explicit
  root and compatible backend version. Refuse root changes during an export.
- Dependency discovery: avoid bundling private Evaluator/CAD/admin files or
  duplicate rule functions through automatic dependency collection.
- Independent trials: adding **Open draft / Save draft as** would let teams use
  the generated example draft directly without touching their main draft.
- SAE class belongs to the team selection; each flight retains its own
  validated payload/loading record. Do not infer a class from stored mass.
- Revalidation: install/update should not automatically bless old validation
  or flight records. The existing fingerprints continue to determine freshness.

Package/upload policy and any signed official release distribution remain
separate decisions. No MATLAB Compiler deployment or web upload is introduced.

<a id="core-workflow-implementation"></a>

## Core workflow implementation

Internal design validation is implemented in
`Support/+WorkflowSupportInternal/validateSAE2027Design.m`, called through
`Core/Validation/validateDesign.m`. Students edit setup and validation inputs,
not internal helpers. Namespace/folder placement is not access control.
`Images/Aircraft.png` is reused by the Aircraft Dynamics icon and aircraft
documentation; it is artwork, not an aircraft-parameter dataset.

The challenge mission authority is `Rules_161027_MathWorks SAE Aero Design Simulation Challenge 2027.docx`, including the owner's October 17 clarifications and the October 27 amendment in `Simulation_Duration_Requirement.txt` (contract 2027.3; DOCX update pending). Physical SAE aircraft-design rules remain a separate validation contract. Native Live Script controls/formatting and model diagram layout are preserved.

<a id="core-workflow-implementation-contracts-and-compatibility"></a>

### Contracts and compatibility

<a id="core-workflow-implementation-takeoff-reporting-clarification---5-november-2026"></a>

#### Takeoff reporting clarification - 5 November 2026

Scoring is unchanged: takeoff requires altitude at or above 0.5 m AGL for
0.5 seconds. The scored distance ends at the FIRST crossing in that qualifying
interval, not at the later completion of the dwell. Reports label it "Takeoff
distance to 0.5 m AGL"; the existing `Takeoff.GroundRoll_m` field is retained as
a compatibility alias, not renamed or reinterpreted numerically.

New analyses add `Takeoff.EventsSchemaVersion=1`, `DistanceToHeight_m`,
`HeightThreshold_m`, `HeightCrossingTime_s`, `ConfirmationDuration_s`, and
`ConfirmationTime_s`. `Takeoff.Liftoff` is a separate, informational first upward
crossing of zero AGL, with time, altitude and distance from log start. It is
strictly `altitude > 0`, with no invented tolerance or contact-force dependency.
Tiny ground motion or an early hop can therefore trigger this informational
event. It is not wheel-contact evidence and never changes scoring, turn
selection, phase detection, eligibility or the confirmed takeoff timestamp.

If a log starts above zero without a crossing, the informational event is not
observed. Old analyses without the new fields display that their liftoff and
confirmation timestamps were not stored; they are not silently recalculated.
No new model signals, base-workspace variables or rule version are introduced.
The Flight Log Analyzer adapter retains its historical `Liftoff` annotation at
the scored height crossing for compatibility. It adds distinct
`InformationalLiftoff` and `TakeoffConfirmation` labels for the new timestamps.
`TakeoffReportEventsTest` covers the endpoint/dwell distinction, zero versus
positive height, early hops, tiny ground motion and historical compatibility.

<a id="core-workflow-implementation-aerodynamic-consistency-update--4-november-2026"></a>

#### Aerodynamic consistency update — 4 November 2026

The Excel example again uses the supplied AeroSandbox pipeline reference
geometry: area 0.185 m^2, span 0.95 m and MAC 0.195 m. Its aileron limits are
[-25,20] degrees, matching the table; elevator/rudder limits are [-25,25].
The 2.92 kg loading and its inertia are unchanged. DATCOM retains its separate
aerodynamic import and now names the existing Example_AircraftData.xlsx for
the propulsion input. Setup comments state positive elevator = trailing edge
down/nose-down, positive rudder = trailing edge right/nose-right, and positive
thrust incidence = upward thrust (negative body Z). The legacy geometry.CP
fields describe a fixed aerodynamic moment reference, not a variable center
of pressure. This update does not implement a changed-CG moment transfer.

`validateAerodynamicTables(aeroData,geometry)` now checks that all three
configured surface-deflection ranges are within their data domains and that
the tables bracket neutral. Setup and the student design-validation entry
point supply geometry. The one-argument form remains available for numerical
table checks and historical callers; it cannot assess unspecified limits.
Coverage failure requires corrected limits or source data, never extrapolated
samples generated to make the check pass.

New `extractAeroSummary` results distinguish `CD_atAlpha0` and
`CD_atZeroLift`; `CD0` aliases zero-lift drag for newly prepared data. Zero-lift
drag is linearly interpolated at the unique CL=0 crossing on the sampled
pre-peak branch. Missing or ambiguous crossings produce NaN and an explicit
status, not extrapolation. `CLalpha_perDeg` is a local secant using the nearest
samples around alpha=0 (one-sided when zero is a boundary), not an average
through stall. `aeroData.Summary` records the slope interval/method and
zero-lift angle/status. This is a local sampled estimate, not certification of
an entire linear lift range. `stallCaptured` requires an interior sampled peak.

For the current workbook, local CLalpha is 0.090008/deg over [-1,1] degrees,
CD(alpha=0) is 0.090889 and CD(CL=0) is 0.063565 at alpha=-10.2731 degrees.
Old saved recordings/summaries are not rewritten. The current dimensional
force scale is half the previous 0.370 m^2 setup at equal dynamic pressure and
coefficients. Any commands developed for the doubled-area aircraft need new
verification; past mission scores do not certify the restored configuration.

The normal setup → validation → model initialization workflow owns eight base-workspace structures:

| Structure | Responsibility |
| --- | --- |
| `geometry` | Existing dimensions, references and geometric limits |
| `mass` | Empty/payload/gross masses and complete-aircraft inertia |
| `initial` | Initial states and `Actuators` initial conditions |
| `aeroData` | Aerodynamic tables and import provenance |
| `propulsionData` | Hardware, thrust tables and `Dynamics` |
| `actuatorData` | Surface/throttle command-response parameters |
| `competition` | SAE class and prepared loading declaration |
| `simulation` | `Contact`, `Protection`, `Scene`, `Analysis.Options`, `Validation`, `Results` |

`out` is the usual Simulink output when produced. User-owned unrelated variables are not cleared. UI/results do not enter aircraft identity. Runway-dependent defaults resolve at run start, not while loading aircraft data.

`aircraftParameterSchema` and `aircraftWorkspaceValues` adapt explicit data without defaults or workspace writes. Legacy aliases exist at read/API boundaries only; conflicting old/new values are rejected. `readAircraftSetup(values)` allows helper-local/native execution without reading base; the no-argument compatibility form reads base.

Existing configuration and flight-record envelopes remain schema 1. Historical record hashes, RunIDs, parameter snapshots and archived analyses are not rewritten. New captures add `SignalContractVersion=2` and explicit `AnalysisOptions.Mission`. Old snapshots without that contract retain the legacy analysis branch, including their original stop policy.

<a id="core-workflow-implementation-aerosandbox-coefficient-and-rudder-table-convention"></a>

### AeroSandbox coefficient and rudder-table convention

The owner confirmed that `Example/Example_AircraftData.xlsx` contains direct
AeroSandbox outputs: `CL`, `CD`, `CY` are wind-axis force coefficients;
`Cl`, `Cm`, `Cn` are body-axis moments about the declared CG at x = 0.205 m.
The main model's `Wind_CY_to_Cc` adapter converts `[CD,CY,CL]` to
`[CD,-CY,CL]` immediately before the Aerospace Blockset Wind-axes input.
Its `Cc` convention is opposite AeroSandbox's wind-axis `CY`. Thus the actual
wind-frame force is `qS*[-CD,+CY,-CL]`, rotated to body axes by the existing
block. Source tables, signed `CY` sums and the separate body-moment path are
not negated or rotated twice. No new force-offset/CG moment correction is added.

Body-axis moment derivatives retain their existing treatment. The supplied
`Cxu`, `Cxa`, `Czu`, `Cmu` are stability-axis quantities; this change does not
activate previously unused derivatives or silently reinterpret them as wind
coefficients. Other datasets must be converted to the model's declared
convention before use. DATCOM setup/table-shape compatibility is tested, but
does not certify every possible DATCOM source-axis convention.

Excel Rudder sheets now retain the full Cartesian grid as
`[ControlDeflections x Beta x Alpha]`. Duplicate triples and incomplete grids
are rejected. All six active coefficients and their neutral-rudder references
use the same current alpha and beta in the model's 3-D lookups. Neutral
subtraction is retained, so static stability terms are not added twice.
The supplied workbook imports as 11 x 7 x 21, not a 25-degree slice mislabeled
as zero. Rudder effectiveness summaries interpolate at alpha zero when it is
bracketed (otherwise use the nearest endpoint), and report that reference.

Legacy single-alpha rudder tables remain 2-D in their source structures.
`rudderLookupData` exposes two identical alpha pages over the existing valid
alpha range for the model, preserving their prior alpha-independent behavior
without rewriting historical recordings. It is a parameter-time adapter, not
a per-step workspace lookup. Setup/validation must be rerun after this change.

Previously tuned recorded pilot commands may no longer complete the circuit
after the corrected force convention. Simulation completion is not evidence
of mission success or physical lateral-stability calibration.

<a id="core-workflow-implementation-model-and-parameter-integration"></a>

### Model and parameter integration

Main affected components: `Simulation/FlightSimualtion.slx`; the Excel/DATCOM setup and SAE validation `.mlx` files; `Core/Initialization/Initialization.m` and `initializeFlightWorkflow.m`; `Support/AircraftSetup/readAircraftSetup.m`, `aircraftWorkspaceValues.m`, `rebuildAircraftFromSetup.m`, `missionAircraftInputs.m` and `stageMissionConfiguration.m`; `Support/Visualization/Scene/setupChallenge2027.m`; the `analysis/` capture, extraction, measurements, report, export and optional-viewer functions. New public helpers/tests and the challenge DOCX are registered in the project and explicit package allowlist. Maintenance scripts and recovery copies remain private/excluded.

The saved main model uses canonical mass/contact/protection/actuator references, with a function-based initialization callback. Both native setup methods publish structured values. The validation page publishes its report under `simulation.Validation` and clears only workflow-owned intermediates.

Surface dynamics retain 0.05 s lags and +/-300 deg/s limits. Throttle command is percent, bounded to [0,100], with the same first-order State-Space representation as the surfaces: A=-1/tau, B=1/tau, C=1, D=0. Its initial state is zero. Zero throttle now decays through the configured lag rather than resetting its state. Physical thrust still decays through the separate 0.2 s motor/propeller lag and existing slew model. No unverified percent/s throttle rate limit is added. These are configurable RC modeling assumptions, not measured hardware or competition limits. Defaults are in `defaultActuatorData` and `defaultPropulsionDynamics`; `validateActuatorParameters` validates them before staging.

The Excel setup exposes native numeric edit fields for each surface's time constant and positive/negative angular-rate limits beside the control-surface deflection limits. Its propulsion section exposes the throttle-command time constant and the separate thrust time constant/full-scale rise and fall times. Fields write directly to `actuatorData` and `propulsionData.Dynamics`; explicit response values are never overwritten during preparation. Throttle input/output saturation is fixed at 0 and 100 percent in the model. New datasets do not require or produce `Throttle.Limits_pct` or `ImmediateZeroCommand`. Historical `[0 100]` limits and logical cutoff metadata remain readable without rewriting saved records; cutoff metadata no longer controls the current model. The Excel file needs no `defaultActuatorData` initializer. Missing response parameters still fail validation. The unused draft `propulsionData.actuator` fields are not used. The 4 November throttle-consistency change removes the reset-specific topology, not the lag or downstream propulsion dynamics. It changes zero-command behavior; regenerate and verify demonstration inputs against the changed model rather than rewriting earlier flight identities.

The edit-field follow-up passed all four native-setup tests and six parameter-schema tests on R2025b. Checks include the 13 numeric control bindings/reset values and locally edited response values surviving initialization. Both real setup loaders ran; no full-flight simulation was needed for this UI-only change.

CG sources, force/moment reference points and aerodynamic corrections have not been changed.

<a id="core-workflow-implementation-ground-contact-subsystem-organization"></a>

#### Ground-contact subsystem organization

Under `Aircraft Dynamics > Forces & Moments > Ground Contact Forces & Moments`,
the contact implementation separates `Ground_Contact_Forces` from
`Ground_Contact_Moments`. The force branch contains `Contact_Reaction_Forces`
with `Normal_Load_Calculation`, `Normal_Force`, `Rolling_Friction` and
`Lateral_Friction`. The moment branch contains `Contact_Activation` and separate
`Roll_Restoring_Moment`, `Pitch_Restoring_Moment` and `Yaw_Restoring_Moment`
subsystems. Ports identify units and frames explicitly.

Parameters remain in `simulation.Contact`; mass/inertia come from `mass`,
and surface friction coefficients come from the Environment Bus. No extra
workspace structures or logged signals are needed.

The contact correction adds `Ground_Tangent_Velocity` and
`Ground_Tangent_ForceToBody`. Friction uses horizontal NED velocity resolved
along aircraft heading and across that heading. Vertical velocity is excluded
from slip. The resulting friction has zero NED Down component and is transformed
to body axes once. Its normal load uses the actual gravity-force magnitude,
consistent with the normal-force branch. The force branch supplies a shared
normal-support weight, clipped to [0,1], to all three restoring moments; those
moments vanish when normal support is zero. The redundant penetration-only
moment activation calculation is removed.

This remains a flat-ground, lumped contact approximation, not individual
landing-gear geometry or a validated crash model. High-load friction near zero
slip remains numerically stiff: solver-step convergence and real-time cost must
be considered separately. Contact-model signals remain separate from the
student analyzer's altitude-based landing detection. Changing contact physics
can change takeoff/landing trajectories; historical recordings are not rewritten.

Initialization now takes its starting pitch from
`simulation.Contact.GroundPitch_rad`, the same resting angle used by the ground
pitch spring. Initial body angular rates are zero. This avoids an artificial
startup relaxation caused by the old independent 7.4656-degree initial pitch
and small nonzero pitch/yaw rates. The currently configured ground-rest angle
is 3 degrees; it is a model assumption, not a measured landing-gear angle.
Aerodynamic, propulsion and contact moments remain active once inputs or wind
produce them. Historical recordings retain their original initial states.

<a id="core-workflow-implementation-airfield-elevation-and-initial-altitude"></a>

#### Airfield elevation and initial altitude

`Initialization.m` resolves the active Environment mask through
`EnvironmentMask.resolveForBlock` and assigns
`initial.Altitude_MSL = activeEnvironment.Location.Elevation_MSL_m`.
Presets come from `Core/Environment/environmentData.sldd`; a custom environment
uses its entered site elevation. The initialization callback updates both the
base and model workspace copies before simulation. Selecting a different
dropdown item alone need not immediately change the workspace; initialization
at model update/run applies it.

This value is a fixed airfield datum for that run, not the changing aircraft
altitude. The initial NED Z is its negative, while logged
`PositionNEAltitude_m(:,3)` is altitude-up. Aircraft AGL is logged altitude minus
the airfield datum. Ground contact and flight analysis use this relationship;
the visualization removes the datum so the same local airfield scene can be
used at different site elevations. Atmosphere/gravity use the resulting
absolute-altitude/location inputs through their existing Environment paths.
Changing only Unreal artwork, camera or scene assets does not select a physical
environment or change `initial.Altitude_MSL`.

<a id="core-workflow-implementation-recorded-signal-contract"></a>

### Recorded-signal contract

`flightSignalContract` is the authoritative name/unit/meaning table. Existing buses and nested selectors use descriptive names; no logged channels were added.

| Previous ACStates field | Current field |
| --- | --- |
| `Xe` | `PositionNEAltitude_m` — north/east/MSL-up |
| `Ve` | `VelocityNED_mps` |
| `Euler_angles` | `AttitudeEuler_rad` |
| `q` | `AttitudeQuaternion` — scalar-first, not pitch rate |
| `DCM_be` | `DCM_EarthToBody` |
| `Vb` | `VelocityBody_mps` |
| `wb` | `AngularRateBody_radps` |

`FlightParameters` now distinguishes guarded air velocity/airspeed, angle of attack, sideslip, body-plus-wind angular rates and gated dynamic pressure. Guarded airspeed is not presented as an unmodified sensor measurement.

`ControlCommands` is calibrated **pre-actuator** data. Historical `Actual*` columns remain readable but are not evidence of actual actuator feedback. Original optional signal values, names, units and timestamps remain in `record.Signals`.

<a id="core-workflow-implementation-student-measurement-inputoutput-contract"></a>

### Student measurement input/output contract

`analyzeFlightData(flight, options, context)` is the pure computation boundary.

- Required table columns: `Time_s`, `North_m`, `East_m`, `AltitudeAGL_m`, `GroundSpeed_mps`. Seconds/metres/m/s; strictly increasing time.
- Recorded aircraft `Yaw_deg` is required for heading compliance. Ground-track estimates are diagnostic only when yaw is missing.
- `options.Mission` contains the explicit versioned challenge contract. `options.Runway` contains recorded origin, heading and physical bounds. No current workspace is used to fill historical metadata.
- `context.ModelStartTime_s` and `context.Termination` establish recording eligibility. Contract 2027.3 accepts `ReachedStopTime` or `StopCommand`, an error-free recording beginning at model start, and elapsed duration no greater than 240 seconds, independently of mission success. Historical contracts still require the full duration.
- `result.Mission.Recording` (2027.3) reports elapsed/max duration, early finish, time/termination acceptance and whether all stages passed. No new base-workspace variables or logged signals are introduced.
- Primary position timestamps own the canonical table. Convenience channels can be aligned without extrapolation; yaw is unwrapped before interpolation. Native signals remain separately available.
- `result.Mission.Checks`: ID, measurement, numeric value/unit/limit/operator/margin, status and evidence.
- `result.Mission.Turns`: every onset/end, signed heading change, completion, position, radius, distance margin, heading error/tolerance, status and primary/additional role.
- `result.Mission.TurnGeometry`: radial difference, angular opposition, separation and reference separation. Unspecified tolerances are NaN and diagnostic only.
- `result.Phases`: measured roll/climb/circuit/approach/landing intervals, durations, time-weighted ground speed and altitude range; no taxi phase.
- `result.Landing.Diagnostics`: touchdown speed, maximum rollout cross-track, touchdown-relative along-runway distance, duration and distance margin.
- `result.Mission.Stages` and `Scoring.Challenge`: public 25-point stage measurements, separate from recording/design/submission eligibility. No private evaluator is invoked.

Missing metadata never silently earns compliance. Numeric margin is positive inside the limit, negative outside; a zero margin on a strict `<` boundary still fails.

<a id="core-workflow-implementation-mission-events-and-criteria"></a>

### Mission events and criteria

- First sustained acceleration from rest marks takeoff-roll start: causal 0.1 s median, stationary <=0.15 m/s, moving >=0.3 m/s and >=0.2 m/s increase, 0.3 s dwell.
- Liftoff: >=0.5 m AGL for 0.5 s.
- Every turn: heading-rate entry 2 deg/s, exit 1 deg/s, 0.4 s dwell, >=10 deg excursion, >=2 m/s. Detector thresholds are modeling choices, not quoted rule values.
- Primary turns must each change heading 180 +/-10 deg, meet their class radial minimum at onset, and be on opposing runway sides in the same turn direction. The first two detected turns are the first attempt; later turns cannot replace failures.
- Return: forward crossing of the runway-start origin plane after both turns, on runway heading +/-10 deg.
- Cruise: first reach 30 m, then remain within 25–35 m until return/final descent. Earlier completed valid stages retain their points if a later step fails.
- Landing: continuous runway containment through stop acceptance; distance is the absolute along-runway station difference from touchdown to stop, not radius from origin.
- Stop: grounded below 0.05 m/s for one second. Exception: after takeoff, a grounded final sample below that speed at 240 s is accepted without a full dwell only for a complete, normally ended, error-free recording.
- Stop onset, dwell confirmation and terminal acceptance remain separate timestamps. This does not stop the simulation automatically.
- Contact remains the existing finite AGL <=0.3 m estimate; no tyre-contact sensor is logged. The rule's landing altitude <0.5 m is a separate check.

Regular limits: takeoff <30.48 m, turn radius >=121.92 m, landing <121.92 m. Micro: <15.24 m, >=106.68 m, <60.96 m. Advanced: no upper takeoff/landing distance limit, turn radius >=121.92 m. Every class uses a 240 s maximum and at most 25 points per mission under contract 2027.3; no environment multiplier. All report distances use SI first, English units in parentheses.

<a id="core-workflow-implementation-presentation"></a>

### Presentation

`readPostFlightResults` returns an immutable review. `reportPostFlightResults` shows the report and direct trajectory/runway, altitude, speed and continuous-heading figures. `plotPostFlightResults` needs MATLAB, not UAV Toolbox. Normal completion stores the review under `simulation.Results`.

`exportPostFlightResults` explicitly writes tables, report, original/context-preserving MAT review and a figure to a unique Results directory. It never selects or saves submission flights.

Optional `prepareFlightLog` returns compatible log/mapping objects without workspace assignments. The supported app launcher only opens Flight Log Analyzer; its workspace importer needs the two reserved top-level variables `saeFlightLog` and `saeFlightMapping`. This is an explicit optional viewer exception to the eight-structure workflow. Review state stays in `simulation.Results`. Event and phase annotations reuse the same measurements, not another detector.

<a id="core-workflow-implementation-regression-and-documentation"></a>

### Regression and documentation

Targeted tests: `testStudentMissionMeasurements`, `testFlightSignalContract`, `testAircraftParameterSchema`, `testNativeActuatorSetup`, plus existing post-flight, analyzer, configuration and packaging regressions.

Tests cover class/direction cases, delayed rollout/noise, insufficient liftoff dwell, radial and heading boundaries, reversing/extra turns, altitude-band failure, wrong-side return, continuous runway rollout, touchdown-relative distance, terminal-stop/error/truncation handling, alias/unit conflicts, native timing, figures and immutable historical results. Synthetic unit fixtures are not flight or submission evidence.

Verification on MATLAB R2025b:

- 247 tests passed, zero failed in the final 252-test core/regression selection. Five submission integration tests were skipped: two require empty disposable submission folders; three require all project documents saved. Existing team assets and unrelated editor state were preserved. There are 21 targeted signal/mission test functions in the two new suites.
- One pre-existing legacy Advanced-example test was excluded after confirming its default generator is incompatible with the newer strict two-mission/report folders. That separate example is not claimed release-ready.
- Both native loaders and the actual Excel setup → SAE validation → main-model compilation succeeded. All 543 block layouts and 11 logged ports match the pre-migration recovery model; no extra logging was added.
- Native formatting/control markup and all non-code container entries in both setup files and the validation page were verified unchanged.
- A retained sea-level flight (12,001 samples) opened with the direct figures; original file hash and archived analysis were unchanged. No new full-flight simulation was performed.
- The existing Micro configuration still fails five propulsion design checks: two motors, two propellers, 4S, 14.8 V and 2200 mAh. Those aircraft inputs were preserved; these are design results, not failing software tests.
- The preceding throttle increment passed six isolated bounded actuator simulations. A newer-release verification still requires that installed MATLAB release.

These are historical R2025b results, not the current release's acceptance status. Run the current shipped tests in an appropriate clean project copy; do not treat old exclusions or targeted passes as complete release certification.

<a id="core-workflow-implementation-deferred-and-excluded"></a>

### Deferred and excluded

CG/physics review; Advanced delivery/capture; environment comparison; performance-envelope estimates; endurance/power; private evaluator (final release). The selected-run report workflow is described in [Post-flight results](#post-flight-results). Landing auto-stop remains excluded: teams may stop manually with 240 seconds as the maximum under contract 2027.3. Physical inspection and competition-history checks are outside the simulation workflow. Admin replay/video work stays private and excluded from student packages.
