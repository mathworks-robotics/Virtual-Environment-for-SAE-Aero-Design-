# Workflow support

Open `Virtual_Environment.prj` before running setup or simulation. The project
adds the workflow folders to the MATLAB path; function names do not depend on
the current working directory. Do not use `addpath(genpath(...))` on the repository:
that would also expose private evaluator and parked development content.

| Folder | Responsibility |
| --- | --- |
| `AircraftSetup` | Excel/DATCOM imports, aerodynamic table checks, setup receipts and parameter structures. |
| `AircraftConfiguration` | Saved aircraft configurations, fingerprints, freshness checks and flight/configuration links. |
| `CompetitionValidation` | SAE class selection, payload/loading preparation and design-validation orchestration. Rule definitions remain in `Core/Validation`. |
| `ControllerInput` | Calibrated pilot input and controller mask support. |
| `Visualization` | Indra_Falcons appearance, Unreal HUD/map, passive mesh assembly and visual clearance. `Scene` holds layout/initialization/dependency helpers. No flight physics. |
| `Submission` | Team information, mission/report selection, file validation and submission examples. |
| `+SubmissionWorkflow` | Existing namespaced submission app, view model and model; native app format is unchanged. |
| `Packaging` | Allowlisted exports, project-relative paths, file hashes and dependency/shadowing checks. |
| `Flight Analysis` | Recording, measurements, reports, plots, analyzer integration and legacy scoring helpers. Student entry files remain in `Analysis`. |
| `+WorkflowSupportInternal` | Shared implementation helpers with explicit qualified calls. Not student-facing APIs; do not add this package folder itself to the MATLAB path. |
| `Tests` | Shipped verification checks that students can run explicitly; see `Tests/README.md`. Not executed during normal simulation. |

`startup.m`, `prepareSubmission.m` and `virtualEnvironmentProjectInfo.m` remain
at the Support root as stable project/app entry points. No duplicate forwarding
implementations are needed. Existing public function names remain unchanged.

`WorkflowSupportInternal.validateSAE2027Design` is the internal design-check
implementation called by `Core/Validation/validateDesign.m`. Rule definitions
remain in `Core/Validation`. Students should edit the setup/validation inputs,
not this supporting implementation. Folder placement is not an access-control
mechanism; the source remains editable.

## Student-script helpers

The native setup and validation Live Scripts retain their editable inputs,
controls and section-based workflow. Their implementation helpers are:

| Helper | Responsibility |
| --- | --- |
| `prepareAircraftSetup` | Complete one explicit aircraft dataset and record its sources. Current setup pages use canonical mass data and disable automatic page opening. |
| `completeAircraftSetup` | Compatibility adapter for older setup scripts with separate positional inputs and eight outputs. |
| `requireAircraftSetup` | Require a completed setup receipt; optionally require a specific setup file for final-section reruns. |
| `importDatcomAerodynamics` | Map DATCOM effectiveness inputs and established geometry-limit sweeps to the existing importer and summary extractor. |
| `showSetupLoading` | Display the existing reference loading and class selection without leaving display temporaries in the workspace. |
| `buildAircraftLoadingProfile` | Parse team-supplied CG/inertia only when selected; physical checks remain in the loading workflow. |
| `validatePreparedAircraft` | Delegate setup-completeness checks and existing class validation, returning the report and prepared aircraft explicitly. |
| `showAircraftValidation` | Display an already validated configuration without validating, saving or selecting it. |
| `requireFlightReview` | Require the selected supported review; never silently select a different flight. |
| `Tests/+FlightWorkflowTestSupport` | Isolated synthetic helpers for optional regression tests; not student setup or submission evidence. |

Excel's four named `importAeroData` calls remain visible intentionally. These
teach the required Elevator, Rudder, Aileron and StabilityDerivatives sheets.
Setup completion no longer opens validation automatically. Use shortcut
**2. Validate Aircraft Design** after 1a or 1b, then **3. Launch simulation
model** and **4. Prepare your submission**. Optional analysis stays last.
`prepareAircraftSetup` retains its default opening behavior for compatibility;
student scripts explicitly pass `OpenValidation=false`.
Aircraft values, units, dynamics and rule definitions are unchanged. Setup
helpers use explicit return values and work in both the base workspace and the
function workspace used for trusted reconstruction. The actual setup file is
passed explicitly, never inferred from a helper's filename.

Each setup page uses a temporary `setupInputs` structure, and the validation
page uses `validationInputs`. These are explicitly cleared after completion;
processing intermediates stay in functions. Final-section setup reruns use a
matching completed receipt for source paths. Changed sources require Run All;
competition-loading restoration still requires confirmation. Canonical and
legacy model-input fields are reconciled before reading any missing defaults.

`recordAircraftSetup` and `createAircraftConfiguration` share source capture
through `WorkflowSupportInternal.captureSetupSources`. Recording setup does not
create a disposable configuration ID. Validation persistence remains explicit
in `completeAircraftValidation`; `reportCompetitionValidation` is retained as
the historical combined validate/save/report entry point.

Controller calibration is performed in the main model's linked **Calibrated
Fixed-Wing Input** block. The old standalone calibration models are retired
from the student package. Existing local calibration MAT files are retained.

Implementation helpers that affect preparation participate in
`configurationRulesIdentity`; example input attachments remain workbook/input
files under the existing attachment policy. Refactoring can require fresh setup
and validation. Historical recordings and their provenance are not rewritten.

`checkProjectDependencies` checks required software at startup, installs the
reviewed missing joystick calibrator on R2026b, and opens Add-Ons for missing
licensed products or MATLAB Support for OpenJDK. Interactive startup warms up
the installed/selected Java runtime once per session, without changing Java
settings. Its inventory and guarded installer live in
`+WorkflowSupportInternal/ProjectDependencies.m`. No aircraft/workspace state is
created, and batch startup is check-only. See the [software requirements](../README.md#requirements).
Run `checkProjectDependencies(Mode="install")` to retry setup explicitly.

## Local runtime services

On Windows, `+WorkflowSupportInternal/LocalRuntime.m` and `Sha256.m` use the
existing Windows .NET runtime instead of Java for workflow paths, byte hashes,
UUIDs, archive reads and non-overwriting file publication. No Java installation,
compiler or generated binary is required for these repository helpers. Hash
encoding and existing recording identities are unchanged; UUID creation does
not change MATLAB's simulation random-number state. Native Live Script, app and
model formats are unchanged. Other platforms retain the prior Java backend;
Java-free compatibility outside Windows has not been verified.

Path checks reject Windows reparse points (including junctions) in every
existing ancestor, including for not-yet-created destinations. Asset publishing
uses an exclusive lock file at `Submission/Packages/.asset-write-lock`; only its
owner removes it. An abandoned lock must be reviewed before removal, never
automatically bypassed. The exporter temporarily retains the Support path while
the project is closed and returns path ownership to the reopened project.

R2026b testing is incomplete. The earlier broad regression had 331 passing
and five failing checks. After correcting the shortcut expectations and legacy
Advanced example, a 117-test targeted run with desktop reruns has 115 passing
and two failing checks, both caused by a saved validation-page typo. The suite
now discovers 369 tests, including 13 passing offline dependency checks; a full
rerun is still required. Public export and submission ZIP transaction checks passed
without a JVM. Run-specific delayed report finalization and connected-source
replay labeling are now implemented: 103 targeted checks passed, and a new
240-second recorded-command flight automatically reported normal termination,
25/25 measured points and explicit replay provenance. Controller hardware, renderers
and interactive analyzer import still require verification. These results do
not certify full R2026b release readiness.

Moving support files changes dependency paths and implementation hashes. Existing
saved configurations can therefore require revalidation under the existing
freshness policy. Historical runs remain unchanged; do not rewrite their identity
metadata or bypass validation to make them appear newly validated.

Retain `Support/tests` in the shipped project. It exercises these workflows without
being a required step for students. Keep the explicit package allowlist synchronized
with new runtime files; newly created folders are not automatically released.

## Reorganization verification (21 October 2026)

64 targeted checks passed across setup, configuration, submission file rules,
packaging, signal contracts and path-shadowing protection. The dependency audit
found 99 local runtime files, all allowlisted. The analysis shortcut's existing
`flightAnalysisActions.m` helper is now explicitly included in public packages.

The pre-change baseline also exposed two existing competition/example test
failures; those workflows were not changed or removed to hide the failures.
Full release verification still requires saved project documents and resolution
of the project's source-control membership check. No final ZIP was built here.
