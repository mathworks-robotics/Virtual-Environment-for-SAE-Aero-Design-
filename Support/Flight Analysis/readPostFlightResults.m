function review = readPostFlightResults(source, options)
%READPOSTFLIGHTRESULTS Read one flight without using current workspace settings.
% review = readPostFlightResults() reviews the latest retained session flight.
% review = readPostFlightResults(file,Variable="simulationOutput") selects a
% specific variable in a trusted local MAT file. CSV and explicit SDI Run,
% SimulationOutput, ACStates and canonical table inputs are also supported.
% Snapshot supplies explicit run-specific metadata for raw telemetry only.
% Reanalyze=true recalculates a saved flight using its own recorded settings,
% preserving the original analysis in ArchivedAnalysis and OriginalRecord.
% Nothing is saved, submitted, or assigned to the base workspace.
arguments
    source = []
    options.Variable {mustBeTextScalar} = ""
    options.Snapshot (1,1) struct = struct
    options.Reanalyze (1,1) logical = false
end
origin = struct('Kind',string(class(source)),'File',"",'Variable',"",'RunID',"");
if isempty(source)
    source = flightRunSession('get');
    origin.Kind = "Session flight";
elseif ischar(source) || (isstring(source) && isscalar(source))
    textSource = string(source);
    if ~isempty(regexp(textSource,'^Run_[A-Za-z0-9_-]+$','once'))
        source = flightRunSession('get',textSource);
        origin.Kind = "Session flight";
    else
        textSource = postFlightSourceFile(textSource);
        candidates = inspectPostFlightFile(textSource);
        variable = string(options.Variable);
        if variable == ""
            if height(candidates) ~= 1
                error('PostFlight:AmbiguousSource', ...
                    'Select Variable explicitly. Available flight sources: %s.', ...
                    strjoin(candidates.Variable,', '));
            end
            variable = candidates.Variable(1);
        end
        if ~any(candidates.Variable == variable)
            error('PostFlight:UnknownVariable','Select one of: %s.', ...
                strjoin(candidates.Variable,', '));
        end
        origin.File = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(textSource)));
        origin.Variable = variable;
        [~,~,ext] = fileparts(textSource);
        if strcmpi(ext,'.csv')
            source = readtable(textSource,TextType="string",VariableNamingRule="preserve");
            origin.Kind = "CSV telemetry";
        else
            loaded = load(textSource,char(variable));
            source = loaded.(variable);
            origin.Kind = "MAT file";
        end
    end
end
% Reopening an exported analysis restores its immutable review, not today's setup.
if isstruct(source) && isscalar(source) && isfield(source,'ReviewSchemaVersion')
    if ~isequal(source.ReviewSchemaVersion,1) || ...
            ~all(isfield(source,{'Analysis','FlightData','OriginalRecord','MissingInputs'}))
        error('PostFlight:InvalidReview','Unsupported post-flight review format.');
    end
    if options.Reanalyze || ~isempty(fieldnames(options.Snapshot))
        error('PostFlight:ReviewImmutable','Reanalyze the original flight record, not an exported review.');
    end
    review = source;
    review.ReopenedFrom = origin;
    return
end

original = struct;
archived = struct;
isRecord = isstruct(source) && isscalar(source) && isfield(source,'RunID') && ...
    all(isfield(source,{'Configuration','FlightData','Analysis'}));
if isRecord
    if ~isfield(source,'SchemaVersion') || ~isequal(source.SchemaVersion,1) || ...
            ~istable(source.FlightData) || ~isstruct(source.Configuration) || ...
            ~isscalar(source.Configuration) || ~isstruct(source.Analysis) || ~isscalar(source.Analysis)
        error('PostFlight:InvalidRecord','Unsupported saved flight record.');
    end
    if ~isempty(fieldnames(options.Snapshot))
        error('PostFlight:ImmutableContext','A saved flight uses its own configuration; do not replace its snapshot.');
    end
    original = source;
    archived = source.Analysis;
    snapshot = source.Configuration;
    origin.RunID = string(source.RunID);
    termination = fieldValue(source,'Termination',struct('Status',"Unknown"));
    telemetry = source.FlightData;
else
    snapshot = options.Snapshot;
    telemetry = source;
    termination = struct('Status',"Unknown",'Message',"Termination was not recorded.");
    if isa(source,'Simulink.sdi.Run')
        origin.RunID = "SDI_" + string(source.id);
        termination = struct('Status',string(source.Status), ...
            'Message',string(source.StopEventDescription),'Errors',string(source.ExecutionErrors));
    elseif isa(source,'Simulink.SimulationOutput')
        % Native output already records why execution stopped. Preserve that
        % evidence for early-stop analysis; do not infer it from log length.
        metadata=source.SimulationMetadata;
        if ~isempty(metadata) && isprop(metadata,'ExecutionInfo')
            execution=metadata.ExecutionInfo;
            if isstruct(execution) && isfield(execution,'StopEvent') && ...
                    strlength(string(execution.StopEvent))>0
                termination.Status=string(execution.StopEvent);
                termination.Message=string(execution.StopEventDescription);
            end
        end
        termination.Errors = string(source.ErrorMessage);
        if strlength(termination.Errors)>0, termination.Status="Simulation error"; end
    end
end
[snapshot,missing,notes] = resolveSnapshot(snapshot);
if ~isRecord && istable(telemetry) && ismember('AltitudeAGL_m',telemetry.Properties.VariableNames)
    missing(startsWith(missing.Input,"Ground elevation"),:) = [];
end
if string(fieldValue(termination,'Status',"Unknown")) == "Unknown"
    missing(end+1,:) = {"Recorded simulation termination status","Distinguishing successful simulation from an interrupted/error run"};
end
record = original;
if ~isRecord || options.Reanalyze
    validateSourceTime(telemetry);
    if ~isRecord
        snapshot.RunID = "Imported_" + erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
    end
    record = buildFlightRecord(telemetry,snapshot,termination);
    if record.DataStatus ~= "Available"
        error('PostFlight:NoTelemetry','Cannot analyze this source: %s', ...
            fieldValue(record.Analysis,'ErrorMessage',"No aircraft telemetry was found."));
    end
    notes(end+1,1) = "Analysis computed with the current engine and this source's explicit metadata only.";
else
    notes(end+1,1) = "Saved analysis shown without recalculation. Original flight record is unchanged.";
end
if origin.RunID == "", origin.RunID = string(record.RunID); end
if istable(telemetry) && ~any(strcmpi(telemetry.Properties.VariableNames,'GroundSpeed_mps'))
    notes(end+1,1) = "Ground speed was derived from horizontal position, not independently logged.";
end

review.ReviewSchemaVersion = 1;
review.CreatedUTC = string(datetime('now','TimeZone','UTC'));
review.Source = origin;
review.OriginalRecord = original;
review.ArchivedAnalysis = archived;
review.Reanalyzed = options.Reanalyze;
review.Configuration = snapshot;
review.Termination = termination;
review.Analysis = record.Analysis;
review.FlightData = record.FlightData;
if istable(telemetry) && ~isRecord
    % Retain explicitly named optional channels for plots without resampling
    % or changing the canonical data used by the existing analysis engine.
    review.PlotSource = telemetry;
else
    review.PlotSource = table;
end
review.Signals = fieldValue(record,'Signals',struct([]));
if ~isRecord && isempty(review.Signals)
    review.Signals = postFlightPlotSignals(telemetry);
end
review.MissingInputs = missing;
review.Notes = notes;
review = summarizePostFlightResults(review);
end

function validateSourceTime(source)
% Do not silently sort/drop malformed import samples in extractFlightData.
time=[];
if istable(source)
    names=string(source.Properties.VariableNames);
    match=find(ismember(lower(names),["time_s","time"]),1);
    if ~isempty(match), time=source.(match); end
elseif isa(source,'Simulink.SimulationOutput')
    if any(string(who(source))=="ACStates"), validateSourceTime(source.get('ACStates')); end
    return
elseif isa(source,'Simulink.sdi.Run')
    for index=1:source.SignalCount
        signal=source.getSignalByIndex(index);
        if startsWith(legacyFlightSignalName(signal.Name),'ACStates.Xe') && isa(signal.Values,'timeseries')
            values=signal.Values;
            validateSourceTime(struct('Xe',values));
        end
    end
    return
elseif isstruct(source) && isscalar(source)
    if isfield(source,'ACStates'), validateSourceTime(source.ACStates); return; end
    source=legacyAircraftStates(source);
    if isfield(source,'Xe') && isa(source.Xe,'timeseries')
        time=source.Xe.Time;
    elseif isfield(source,'time')
        time=source.time;
    end
end
if ~isempty(time) && (~isnumeric(time) || ~isreal(time) || ~iscolumn(time) || ...
        any(~isfinite(time)) || any(diff(time)<=0))
    error('PostFlight:InvalidTime','Flight time must be a finite, strictly increasing numeric column in seconds. No samples were reordered or removed.');
end
end

function [snapshot,missing,notes] = resolveSnapshot(input)
% Defaults are detection settings, not proof that missing run metadata existed.
missing = table(strings(0,1),strings(0,1),'VariableNames',{'Input','NeededFor'});
notes = strings(0,1);
snapshot = input;
defaults = defaultFlightAnalysisOptions;
for name=["AnalysisOptions","Environment","Aircraft","Competition","DesignValidation"]
    if isfield(input,name) && (~isstruct(input.(name)) || ~isscalar(input.(name)))
        error('PostFlight:InvalidMetadata','Recorded %s must be a scalar struct.',name);
    end
end
provided = fieldValue(input,'AnalysisOptions',struct);
challenge=isfield(provided,'Mission');
snapshot.AnalysisOptions = mergeOptions(defaults,provided);
if ~isfield(provided,'TerminalStop')
    % Old snapshots and metadata-free imports must not acquire new policy.
    snapshot.AnalysisOptions.TerminalStop.Enabled = false;
end
snapshot.AnalysisOptions.ShowDialog = false;
snapshot.AnalysisOptions.AssignToBaseWorkspace = false;
snapshot.Environment = fieldValue(input,'Environment',struct('Name',"Unknown"));
snapshot.Environment.Name = fieldValue(snapshot.Environment,'Name',"Unknown");
snapshot.Aircraft = fieldValue(input,'Aircraft',struct);
snapshot.Competition = fieldValue(input,'Competition',struct);
snapshot.DesignValidation = fieldValue(input,'DesignValidation', ...
    struct('OverallStatus',"NotEvaluated"));
snapshot.DesignValidation.OverallStatus = fieldValue(snapshot.DesignValidation,'OverallStatus',"NotEvaluated");
snapshot.RunID = fieldValue(input,'RunID',"");
if ~all(isfield(snapshot.Competition,{'Name','Class','Year'}))
    snapshot.Competition = struct;
    missing(end+1,:) = {"Recorded SAE class and rule year","Class-specific flight checks and SAE scoring"};
else
    if ~isequal(upper(strtrim(string(snapshot.Competition.Name))),"SAE AERO DESIGN") || ...
            ~isscalar(string(snapshot.Competition.Class)) || ...
            ~any(strcmpi(snapshot.Competition.Class,["Regular","Micro","Advanced"])) || ...
            ~finiteScalar(snapshot.Competition.Year)
        error('PostFlight:InvalidProfile','Recorded selection must identify an SAE Aero Design class and numeric rule year.');
    end
    snapshot.AnalysisOptions.Competition = mergeOptions(defaults.Competition,snapshot.Competition);
end
mass = nestedValue(snapshot.Aircraft,{'initial','Mass'},struct);
if ~challenge && (~all(isfield(mass,{'Empty','Payload'})) || ...
        ~finiteScalar(fieldValue(mass,'Empty',NaN)) || ...
        ~finiteScalar(fieldValue(mass,'Payload',NaN)))
    missing(end+1,:) = {"Recorded empty and payload masses (kg)","Simulator score and payload consistency"};
end
if ~challenge && ~finiteScalar(fieldValue(snapshot.Environment,'Multiplier',NaN))
    missing(end+1,:) = {"Recorded environment multiplier","Simulator mission score"};
end
ground = nestedValue(snapshot.Environment,{'Location','Elevation_MSL_m'},NaN);
if ~finiteScalar(ground)
    ground = fieldValue(provided,'GroundElevation_m',NaN);
end
if finiteScalar(ground)
    snapshot.AnalysisOptions.GroundElevation_m = ground;
else
    missing(end+1,:) = {"Ground elevation MSL (m) or explicit altitude AGL","Ground-relative flight events; initial altitude may only be an estimate"};
end
if isfield(snapshot.Environment,'Location')
    location=fieldValue(snapshot.Environment,'Location',struct);
    if ~isstruct(location) || ~isscalar(location), location=struct; end
    location.Elevation_MSL_m=ground;
    snapshot.Environment.Location=location;
end
runway = fieldValue(provided,'Runway',struct);
fields = {'OriginNorth_m','OriginEast_m','Heading_deg','Length_m','HalfWidth_m'};
known = all(isfield(runway,fields));
if known
    for index=1:numel(fields)
        known = known && finiteScalar(runway.(fields{index}));
    end
end
if ~known || ~logical(fieldValue(runway,'Enabled',true))
    snapshot.AnalysisOptions.Runway.Enabled = false;
    missing(end+1,:) = {"Recorded runway origin, heading, length and width","Runway containment and landing-zone checks"};
end
if ~challenge && ~isfield(snapshot.Competition,'Payload')
    missing(end+1,:) = {"Recorded class payload inventory","SAE payload score"};
end
if string(snapshot.DesignValidation.OverallStatus) ~= "Pass"
    missing(end+1,:) = {"Passing run-start aircraft design validation","Design eligibility; flight checks remain separate"};
end
if ~isfield(input,'ConfigurationLink') || ~isfield(input,'Model')
    missing(end+1,:) = {"Run-start configuration link and model identity","Reproducible submission association"};
end
if isfield(input,'MissingInputs')
    for item=string(input.MissingInputs(:))'
        missing(end+1,:) = {item,"Missing in the recorded configuration"}; %#ok<AGROW>
    end
end
if challenge
    notes(end+1,1)="Timing uses recorded model start; takeoff roll begins at sustained acceleration from rest. No taxi phase.";
else
    notes(end+1,1) = "Legacy flight-line timing assumes the log begins when the team is called; it is not a separately recorded event.";
end
notes(end+1,1) = "Landing contact is inferred from altitude; visualization offsets are not contact evidence.";
if ~challenge && isfield(snapshot.Competition,'Class') && strcmpi(snapshot.Competition.Class,'Advanced')
    missing(end+1,:) = {"Advanced delivery/capture/autonomy events","Advanced mission scoring remains deferred"};
end
end

function value = fieldValue(data,name,fallback)
value = fallback;
if isstruct(data) && isscalar(data) && isfield(data,name), value=data.(name); end
end
function value = nestedValue(data,names,fallback)
value = data;
for index=1:numel(names)
    if ~isstruct(value) || ~isfield(value,names{index}), value=fallback; return; end
    value=value.(names{index});
end
end
function tf = finiteScalar(value)
tf=isnumeric(value) && isreal(value) && isscalar(value) && isfinite(value);
end
function result = mergeOptions(base,override)
result=base;
for name=string(fieldnames(override))'
    if isfield(result,name) && isstruct(result.(name)) && isstruct(override.(name))
        result.(name)=mergeOptions(result.(name),override.(name));
    else
        result.(name)=override.(name);
    end
end
end
