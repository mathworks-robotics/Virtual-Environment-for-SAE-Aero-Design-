function record = buildFlightRecord(source, snapshot, termination)
%BUILDFLIGHTRECORD Assemble one flight using only its captured configuration.
% This function does not write to disk or read current workspace settings.
arguments
    source
    snapshot (1,1) struct
    termination (1,1) struct = struct('Status',"Unknown",'Message',"")
end
record.SchemaVersion = 1;
record.RunID = snapshot.RunID;
record.Configuration = snapshot;
% Preserve explicit automated/replay provenance at the existing record boundary.
for field=["IsSynthetic","DataOrigin"]
    if isfield(snapshot,field), record.(field)=snapshot.(field); end
end
if isfield(snapshot,'ControlSource') && isfield(snapshot.ControlSource,'HumanFlown')
    record.HumanFlown=snapshot.ControlSource.HumanFlown;
end
record.EndedUTC = string(datetime('now','TimeZone','UTC'));
record.Termination = termination;
record.Analysis = struct('Status',"Not analyzed");
record.FlightData = table;
record.DataStatus = "Unavailable";
record.Signals = struct('Name',{},'Time_s',{},'Data',{},'Units',{});
options = snapshot.AnalysisOptions;
context = struct('EnvironmentName',snapshot.Environment.Name, ...
    'EnvironmentMultiplier',1,'EmptyMass_kg',NaN,'PayloadMass_kg',NaN);
context.Termination = termination;
context.ModelStartTime_s = NaN;
if isfield(snapshot,'Model') && isfield(snapshot.Model,'StartTime')
    % Read recorded literal timing only; never evaluate workspace expressions.
    context.ModelStartTime_s = str2double(string(snapshot.Model.StartTime));
end
if isfield(snapshot,'DesignValidation') && isfield(snapshot.DesignValidation,'OverallStatus')
    context.DesignValidationPassed = snapshot.DesignValidation.OverallStatus == "Pass";
end
if isfield(snapshot.Environment,'Multiplier')
    context.EnvironmentMultiplier = snapshot.Environment.Multiplier;
end
if isfield(snapshot.Environment,'Location')
    options.GroundElevation_m = snapshot.Environment.Location.Elevation_MSL_m;
end
if isfield(snapshot.Aircraft,'initial') && isfield(snapshot.Aircraft.initial,'Mass')
    mass = snapshot.Aircraft.initial.Mass;
    if isfield(mass,'Empty'), context.EmptyMass_kg = mass.Empty; end
    if isfield(mass,'Payload'), context.PayloadMass_kg = mass.Payload; end
end
if isa(source,'Simulink.sdi.Run')
    % Keep original sampled signals, including controls, independently of SDI.
    for index = 1:source.SignalCount
        signal = source.getSignalByIndex(index);
        values = signal.Values;
        if isa(values,'timeseries') && isnumeric(values.Data)
            record.Signals(end+1) = struct('Name',string(signal.Name), ...
                'Time_s',values.Time,'Data',values.Data, ...
                'Units',string(signal.Units));
        end
    end
else
    record.Signals=postFlightPlotSignals(source);
end
try
    record.FlightData = extractFlightData(source,options.GroundElevation_m);
    record.FlightData = appendRecordedControls(record.FlightData,record.Signals);
    record.DataStatus = "Available";
    record.Analysis = analyzeFlightData(record.FlightData,options,context);
    if isempty(fieldnames(snapshot.Competition)) && ~isfield(record.Analysis,'Mission')
        validation = record.Analysis.FlightValidation;
        validation.Competition = "Not selected";
        validation.CompetitionClass = "";
        validation.OverallStatus = "NotEvaluated";
        validation.ValidationMessage = "Competition/class was not selected for this run.";
        validation.RuleChecks = validation.RuleChecks([],:);
        validation.PassedChecks = validation.PassedChecks([],:);
        validation.FailedChecks = validation.FailedChecks([],:);
        validation.NotEvaluatedChecks = validation.NotEvaluatedChecks([],:);
        record.Analysis.FlightValidation = validation;
        official = record.Analysis.Scoring.Official;
        official.Implemented = false;
        official.InputsAvailable = false;
        official.EligibleForScore = false;
        official.RawFlightScore = NaN;
        official.ValidatedFlightScore = NaN;
        official.PredictionBonusCandidate = NaN;
        official.Message = "Select competition/class before a flight to evaluate its competition score.";
        record.Analysis.Scoring.Official = official;
        if isfield(record.Analysis.Scoring,'RegularClass')
            record.Analysis.Scoring = rmfield(record.Analysis.Scoring,'RegularClass');
        end
    end
    hasErrors = isfield(termination,'Errors') && any(strlength(string(termination.Errors))>0,'all');
    failedStatus = isfield(termination,'Status') && ...
        contains(string(termination.Status),'error','IgnoreCase',true);
    if hasErrors || failedStatus
        record.Analysis.Status = "Simulation error";
        if isfield(record.Analysis,'Mission')
            record.Analysis.Mission.RecordingEligible=false;
            record.Analysis.Scoring.Challenge.RecordingEligible=false;
        else
        record.Analysis.Scoring.Official.EligibleForScore = false;
        record.Analysis.Scoring.Official.ValidatedFlightScore = NaN;
        for className = ["RegularClass","MicroClass","AdvancedClass"]
            if isfield(record.Analysis.Scoring,className)
                record.Analysis.Scoring.(className) = record.Analysis.Scoring.Official;
            end
        end
        end
    end
catch exception
    record.Analysis = struct('Status',"Analysis error", ...
        'ErrorIdentifier',string(exception.identifier), ...
        'ErrorMessage',string(exception.message));
end
record.SavedForSubmission = false;
end

function flight = appendRecordedControls(flight,signals)
% Current ACStates controls are pre-actuator commands. Historical Actual*
% columns remain readable, but their actuation stage is not inferred here.
mapping = [ ...
    "ACStates.ControlCommands.Aileron", "CommandAileron_deg"; ...
    "ACStates.ControlCommands.Elevator", "CommandElevator_deg"; ...
    "ACStates.ControlCommands.Rudder", "CommandRudder_deg"; ...
    "ACStates.ControlCommands.Throttle", "CommandThrottle_pct"; ...
    "PilotCommands(1)", "CommandAileron_deg"; ...
    "PilotCommands(2)", "CommandElevator_deg"; ...
    "PilotCommands(3)", "CommandRudder_deg"; ...
    "PilotCommands(4)", "CommandThrottle_pct"; ...
    "ACStates.Actuator_deflections.Aileron", "ActualAileron_deg"; ...
    "ACStates.Actuator_deflections.Elevator", "ActualElevator_deg"; ...
    "ACStates.Actuator_deflections.Rudder", "ActualRudder_deg"; ...
    "ACStates.Actuator_deflections.Throttle", "ActualThrottle_pct"];
if isempty(signals), return; end
names = string({signals.Name});
for index=1:size(mapping,1)
    match=find(names==mapping(index,1));
    if numel(match)~=1, continue; end
    signal=signals(match);
    if numel(signal.Time_s)<2 || numel(signal.Data)~=numel(signal.Time_s) || ...
            any(diff(signal.Time_s)<=0) || ...
            signal.Time_s(1)>flight.Time_s(1) || signal.Time_s(end)<flight.Time_s(end)
        continue; % Original signal remains available; do not extrapolate.
    end
    flight.(mapping(index,2))=interp1(signal.Time_s,double(signal.Data(:)), ...
        flight.Time_s,'previous');
end
end
