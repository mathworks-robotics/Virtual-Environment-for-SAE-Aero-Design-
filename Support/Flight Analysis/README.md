# Flight analysis support

Implementation backing the student Live Script in `Analysis/AnalyzeFlightResults.mlx`.
Public function names remain unchanged for callbacks, commands and saved workflows.
The project adds this folder to the MATLAB path; its `private` folder is not
added separately.

| Responsibility | Main functions |
| --- | --- |
| Recording and run provenance | beginFlightRun, captureFlightConfiguration, buildFlightRecord, completeFlightRun, flightRunSession, finalizePendingFlightRuns |
| Measurements and rules | extractFlightData, analyzeFlightData, measureChallengeMission, validateFlightRules, computeFlightScore |
| Review and presentation | readPostFlightResults, reviewSelectedFlights, summarizePostFlightResults, formatFlightReport, reportPostFlightResults, plotPostFlightResults |
| Explicit persistence | saveFlightForAnalysis, saveFlightForSubmission, saveFlightRun, exportPostFlightResults |
| Flight Log Analyzer | prepareFlightLog, exportFlightLog, loadFlightLog, openFlightLogAnalyzer, saeFlightAnnotations |
| Contracts and compatibility | flightSignalContract, legacyAircraftStates, legacyFlightSignalName, defaultFlightAnalysisOptions |

Helpers stay together to preserve MATLAB private-function resolution. Existing
callers do not need new wrappers or duplicate implementations. Model callbacks
continue to use the same entry functions. Old recorded provenance is not rewritten.
