# Optional student verification checks

This `Support/Tests` folder is included in the public project package so students
can run checks on their own MATLAB installation. These checks verify aircraft setup,
competition measurements, logging/analyzer compatibility, navigation, submission
validation and packaging. They are not student setup steps, aircraft inputs or
private competition evaluation. Deleting them also breaks the current explicit
public-package allowlist.

Open `Virtual_Environment.prj`, then run a selected test file, for example:

```matlab
results = runtests(fullfile(currentProject().RootFolder, ...
    'Support','Tests','DatcomSetupCompatibilityTest.m'));
table(results)
```

To discover and run all unit tests after saving your work:

```matlab
results = runtests(fullfile(currentProject().RootFolder,'Support','Tests'));
table(results)
```

Tests run only on request; opening the project or running a simulation does not
run them automatically. They are included in the reviewed package allowlist.

The `Fixtures` setup scripts and `+FlightWorkflowTestSupport` helper package are
test-only. `runtests` temporarily makes the test folder available; neither folder
belongs on the normal project path. The fixtures use the retained example
workbook and create clearly marked synthetic records, never flight evidence.
Tests restore their session state and remove their generated files. Teams must
use their own aircraft data and real recorded missions for submission.

| Coverage | Representative files |
| --- | --- |
| Dependency startup | `ProjectDependenciesTest`: offline inventory, missing/disabled/unresolved packages, installation/UI failure handling, repeat calls and workspace cleanliness; never installs software. |
| Aircraft data and setup | `DatcomSetupCompatibilityTest`, `AerodynamicTablesTest`, `testAircraftParameterSchema`, `testAircraftSetupWorkflow` |
| Configuration and class validation | `testAircraftConfiguration`, `testSourceFreshness`, `testCompetitionWorkflow`, `testMissionLoading` |
| Mission measurements and signal contracts | `testStudentMissionMeasurements`, `testChallengeMissionRules`, `testFlightSignalContract` |
| Takeoff report events | `TakeoffReportEventsTest`: informational zero-height crossing, unchanged scored height-crossing distance, confirmation dwell and historical-report compatibility. |
| Reports and analyzer | `testPostFlightResults`, `testPostFlightDialog`, `testFlightLogAnalyzer`, `FlightLogMappingCompatibilityTest` |
| Recorder finalization and provenance | `FlightRunFinalizerTest` checks delayed/unknown/error metadata, duplicate and out-of-order completion, and timer cleanup. `ControlSourceTraceTest` checks connected-source routing and conservative replay labeling. Its saved-model check requires the main model to be open. |
| Scene | `testChallenge2027Scene`; separate-map tests are retired with that feature. |
| Submission and release | `testSubmissionWorkflow`, `testSubmissionMissionAssets`, `testSubmissionExamples`, `testProjectPackaging`, `testProjectPortability` |

Save your work before model-facing or full-suite checks. Some checks open models
or figures, exercise apps, or temporarily create synthetic fixtures, then clean
them up. `verifyThrottleActuator.m` is a dedicated verification function rather
than a unit-test suite; inspect its usage before running it. Do not run all tests
against a model with unsaved edits. Retain compatibility checks unless the
corresponding supported interface has explicitly been retired.

## Visualization coordinate regression

`AnimationCoordinateContractTest` checks the 3D Animation altitude-up to NED
adapter, unchanged NED quaternion connection, and display-only/no-new-logging
wiring. Run it after opening the project and saving the corrected main model.
## Student-workflow helper checks

`SetupContractsTest.m` checks final-section reruns for both native setup paths,
canonical/legacy precedence and conflicts, source/receipt mismatch rejection,
loading restoration and cancellation, display-only reporting, and exclusion
of retired standalone calibration models. These are setup-contract tests,
not evidence of a flown mission.

Run `runtests('Support/Tests/StudentWorkflowHelpersTest.m')` with the project
open to check explicit review selection, loading-input parsing, missing-data
errors, the four visible Excel imports, and example-loader workspace isolation.
These tests do not run a flight. Existing native setup, DATCOM, mission-loading,
source-freshness, submission-example and analysis suites cover the integrated
workflows and reconstruction behavior.

