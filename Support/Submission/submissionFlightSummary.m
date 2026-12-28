function text = submissionFlightSummary(record,file)
%SUBMISSIONFLIGHTSUMMARY Human-readable recorded facts; never predicts success.
arguments
    record (1,1) struct
    file (1,1) string = ""
end
time="Unavailable";
try
    captured=datetime(record.Configuration.CapturedUTC,'TimeZone','UTC');
    captured.TimeZone='local';
    time=string(captured,'yyyy-MM-dd HH:mm:ss.SSS Z');
catch
    % A missing recorded timestamp is not replaced with file-modification time.
end
duration="Unavailable";
if ismember('Time_s',record.FlightData.Properties.VariableNames)
    values=record.FlightData.Time_s;
    if isnumeric(values) && all(isfinite(values)), duration=compose('%.2f s',values(end)-values(1)); end
end
text=["Environment: "+string(record.Configuration.Environment.Name); ...
    "Recorded start (local): "+time; "Duration: "+duration; ...
    "Flight outcome: "+string(record.Analysis.Status); ...
    "Design outcome: "+string(record.Configuration.DesignValidation.OverallStatus); ...
    "Completion does not imply passing every competition check."; ...
    "Source: "+file; "Run ID: "+string(record.RunID); submissionFlightOrigin(record)];
if recordedModelSaveState(record.Configuration)=="Unsaved changes"
    text(end+1,1)="The model had unsaved changes when this flight started.";
end
if isfield(record.Analysis,'FlightValidation') && ...
        isfield(record.Analysis.FlightValidation,'OverallStatus')
    text=[text(1:4);"Flight rule result: "+string(record.Analysis.FlightValidation.OverallStatus);text(5:end)];
end
if isfield(record.Analysis,'Mission') && isfield(record.Analysis.Mission,'Recording')
    mission=record.Analysis.Mission;
    text=[text;"Measured points: "+mission.MeasuredPoints+" / "+mission.MaximumPoints; ...
        "Recording eligible for evaluation: "+string(mission.RecordingEligible); ...
        "Rules: "+mission.Rules.Version+"; 240 s maximum, early/incomplete flights permitted."; ...
        "Package readiness does not require a completed mission or full points."];
end
end
