function [logData, mapper, review] = prepareFlightLog(source, options)
%PREPAREFLIGHTLOG Map one reviewed flight for UAV Toolbox Flight Log Analyzer.
% [logData,mapper,review] = prepareFlightLog() selects the latest retained run.
% Sources and Variable/Snapshot/Reanalyze options match readPostFlightResults.
% No model signals are renamed, no current setup is read, and nothing is
% saved, submitted or assigned to the base workspace. Original sample times
% are retained for optional channels; unavailable groups are reported.
arguments
    source = []
    options.Variable {mustBeTextScalar} = ""
    options.Snapshot (1,1) struct = struct
    options.Reanalyze (1,1) logical = false
end
if exist('flightLogSignalMapping','file') == 0
    error('FlightLog:ToolboxUnavailable', ...
        'Flight Log Analyzer requires UAV Toolbox. Use readPostFlightResults for the text report.');
end
args = namedargs2cell(options);
review = readPostFlightResults(source,args{:});
flight = review.FlightData;
if isempty(flight)
    error('FlightLog:NoTelemetry','The selected review has no flight telemetry.');
end
time = flight.Time_s;
if ~isnumeric(time) || ~isreal(time) || ~iscolumn(time) || ...
        any(~isfinite(time)) || any(diff(time)<=0)
    error('FlightLog:InvalidTime','Recorded flight times must increase strictly in seconds.');
end
logData = struct('FlightLogSchemaVersion',1,'RunID',review.Source.RunID, ...
    'Source',review.Source,'TimeRange_s',time([1,end])', ...
    'Signals',struct,'Summary',review.Summary,'MissingInputs',review.MissingInputs, ...
    'Notes',review.Notes);
logData.UnavailableSignals = table(strings(0,1),strings(0,1), ...
    'VariableNames',{'Signal','Reason'});
[logData.Events,logData.GroundRoll] = saeFlightAnnotations(review);
if isfield(review.Analysis,'Phases')
    phases=review.Analysis.Phases;
    valid=isfinite(phases.StartTime_s) & isfinite(phases.EndTime_s) & phases.EndTime_s>phases.StartTime_s;
    logData.Phases=eventtable(seconds(phases.StartTime_s(valid)),EventLabels=phases.Phase(valid), ...
        EventEnds=seconds(phases.EndTime_s(valid)));
    logData.PhaseMeasurements=phases;
    logData.Turns=review.Analysis.Mission.Turns;
end
mapper = flightLogSignalMapping;
groundKnown = ~any(startsWith(review.MissingInputs.Input,"Ground elevation"));
if groundKnown
    put("LocalNED",time,[flight.North_m,flight.East_m,-flight.AltitudeAGL_m], ...
        ["X","Y","Z"],["m","m","m"],true);
    % R2025b's app gallery uses ENU for Height and Trajectory. Keep NED for
    % existing consumers; this is only an axis/sign conversion for display.
    put("LocalENU",time,[flight.East_m,flight.North_m,flight.AltitudeAGL_m], ...
        ["X","Y","Z"],["m","m","m"],true);
else
    unavailable("LocalNED","Ground reference missing; estimated AGL is not mapped as established height.");
    unavailable("LocalENU","Ground reference missing; estimated AGL is not mapped as established height.");
    put("PositionMSL",time,[flight.North_m,flight.East_m,flight.AltitudeMSL_m], ...
        ["North","East","Altitude"],["m","m","m"],false);
end
put("GroundSpeed",time,flight.GroundSpeed_mps,"Speed","m/s",false);

% Name-based contract at the viewer boundary. Raw buses stay unchanged.
% Columns: group, field, table column, table unit, raw signal, component, raw unit.
spec = [
 "LocalNEDVel","VX","VelocityEarthX_mps","m/s","ACStates.Ve","1","m/s"
 "LocalNEDVel","VY","VelocityEarthY_mps","m/s","ACStates.Ve","2","m/s"
 "LocalNEDVel","VZ","VelocityEarthZ_mps","m/s","ACStates.Ve","3","m/s"
 "AttitudeEuler","Roll","Roll_deg","deg","ACStates.Euler_angles","1","rad"
 "AttitudeEuler","Pitch","Pitch_deg","deg","ACStates.Euler_angles","2","rad"
 "AttitudeEuler","Yaw","Yaw_deg","deg","ACStates.Euler_angles","3","rad"
 "AttitudeRate","BodyRotationRateX","BodyRateP_radps","rad/s","ACStates.wb","1","rad/s"
 "AttitudeRate","BodyRotationRateY","BodyRateQ_radps","rad/s","ACStates.wb","2","rad/s"
 "AttitudeRate","BodyRotationRateZ","BodyRateR_radps","rad/s","ACStates.wb","3","rad/s"
 "BodyVelocity","U","BodyVelocityU_mps","m/s","ACStates.Vb","1","m/s"
 "BodyVelocity","V","BodyVelocityV_mps","m/s","ACStates.Vb","2","m/s"
 "BodyVelocity","W","BodyVelocityW_mps","m/s","ACStates.Vb","3","m/s"
 "TrueAirspeed","Speed","TrueAirspeed_mps","m/s","FlightParameters.TAS","1","m/s"
 "LegacyRecordedControls","Aileron","ActualAileron_deg","deg","ACStates.Actuator_deflections.Aileron","1","deg"
 "LegacyRecordedControls","Elevator","ActualElevator_deg","deg","ACStates.Actuator_deflections.Elevator","1","deg"
 "LegacyRecordedControls","Rudder","ActualRudder_deg","deg","ACStates.Actuator_deflections.Rudder","1","deg"
 "LegacyRecordedControls","Throttle","ActualThrottle_pct","%","ACStates.Actuator_deflections.Throttle","1","%"
 "CommandControls","Aileron","CommandAileron_deg","deg","ACStates.ControlCommands.Aileron","1","deg"
 "CommandControls","Elevator","CommandElevator_deg","deg","ACStates.ControlCommands.Elevator","1","deg"
 "CommandControls","Rudder","CommandRudder_deg","deg","ACStates.ControlCommands.Rudder","1","deg"
 "CommandControls","Throttle","CommandThrottle_pct","%","ACStates.ControlCommands.Throttle","1","%"
 "CommandAltitude","Height","CommandAltitude_m","m","","1","m"
 "CommandHeading","Yaw","CommandHeading_rad","rad","","1","rad"
];
if ~isempty(review.Signals) && any(startsWith(string({review.Signals.Name}),"FlightParameters.AirspeedGuarded_mps"))
    row=spec(:,1)=="TrueAirspeed";
    spec(row,1)="GuardedAirspeed";
    spec(row,3)="AirspeedGuarded_mps";
end
for group = unique(spec(:,1),'stable')'
    rows = spec(spec(:,1)==group,:);
    values = []; groupTime = []; fields = strings(1,0); units = strings(1,0);
    conflict = false;
    for index = 1:size(rows,1)
        row = rows(index,:);
        [sampleTime,data,unit,reason] = channel(review,row);
        if strlength(reason)>0
            unavailable(group+"."+row(2),reason);
            continue
        end
        if isempty(groupTime), groupTime = sampleTime; end
        if ~isequal(groupTime,sampleTime)
            unavailable(group,"Component sample times differ; no resampling was performed.");
            conflict = true; break
        end
        values(:,end+1) = data; %#ok<AGROW>
        fields(end+1) = row(2); %#ok<AGROW>
        units(end+1) = unit; %#ok<AGROW>
    end
    predefined = any(group==["LocalNEDVel","AttitudeEuler","AttitudeRate"]);
    if conflict || isempty(values), continue; end
    if predefined && numel(fields)~=3
        unavailable(group,"All three recorded components are required for this predefined signal.");
        continue
    end
    put(group,groupTime,values,fields,units,predefined);
end
% Presentation-only headings. Keep the predefined Euler attitude unchanged
% for orientation plots and preserve every original timestamp.
for group=["AttitudeEuler","CommandHeading"]
    if isfield(logData.Signals,group) && ...
            ismember('Yaw',logData.Signals.(group).Properties.VariableNames)
        raw=logData.Signals.(group);
        displayName="Heading";
        if group=="CommandHeading", displayName="CommandHeadingDisplay"; end
        put(displayName,seconds(raw.Time),wrapFlightHeadingDegrees(rad2deg(raw.Yaw)), ...
            "Degrees","deg",false);
    end
end
addPlot("Speeds",["GroundSpeed.Speed","TrueAirspeed.Speed","GuardedAirspeed.Speed"]);
addPlot("BodyVelocities",["BodyVelocity.U","BodyVelocity.V","BodyVelocity.W"]);
addPlot("RecordedControls",["LegacyRecordedControls.Aileron","CommandControls.Aileron", ...
    "LegacyRecordedControls.Elevator","CommandControls.Elevator", ...
    "LegacyRecordedControls.Rudder","CommandControls.Rudder"]);
addPlot("Throttle",["LegacyRecordedControls.Throttle","CommandControls.Throttle"]);
addPlot("Heading",["Heading.Degrees","CommandHeadingDisplay.Degrees"]);
addPlot("CommandedAltitude","CommandAltitude.Height");
if ~groundKnown, addPlot("AltitudeMSL","PositionMSL.Altitude"); end
% Validate using the supported API without flooding normal command output.
signalChecks = []; mappingErrors = [];
evalc('[signalChecks,mappingErrors] = checkSignal(mapper,logData);');
if ~isempty(mappingErrors)
    error('FlightLog:MappingFailed','Flight Log Analyzer rejected the prepared signal mapping.');
end
logData.SignalChecks = signalChecks;
logData.AvailablePlots = info(mapper,'Plot');
logData.Notes(end+1,1) = "Position height is positive up in the model; LocalNED Z is down. Ve already uses NED velocity.";
logData.Notes(end+1,1) = "LocalENU is [East, North, AGL height] for the app gallery; it does not change recorded position or analysis.";
logData.Notes(end+1,1) = "Duplicate native channels are accepted only when timestamps, component values and declared units match exactly. Conflicting copies remain unavailable.";
logData.Notes(end+1,1) = "No GPS, indicated airspeed or sensor measurements are synthesized. Ground speed and true airspeed are distinct.";
logData.Notes(end+1,1) = "ControlCommands are calibrated pre-actuator commands. LegacyRecordedControls retain historical names; post-actuator measurement is not established by those names.";
logData.Notes(end+1,1) = "Heading display copies use degrees in [0,360), where 360 equals 0. Recorded Euler attitude remains in its original radians.";

    function put(name,t,data,fields,units,predefined)
        if ~validSamples(t,data)
            unavailable(name,"Samples must be finite, real and time-ordered; no samples were repaired.");
            return
        end
        tt = array2timetable(double(data),RowTimes=seconds(t),VariableNames=cellstr(fields));
        tt.Properties.DimensionNames{1} = 'Time';
        tt.Properties.VariableUnits = cellstr(units);
        logData.Signals.(name) = tt;
        timeAccess = @(d) d.Signals.(name).Time;
        valueAccess = @(d) d.Signals.(name){:,:};
        if predefined
            mapSignal(mapper,name,timeAccess,valueAccess);
        else
            mapSignal(mapper,name,timeAccess,valueAccess,fields,units);
        end
    end
    function unavailable(name,reason)
        logData.UnavailableSignals(end+1,:) = {name,reason};
    end
    function addPlot(name,candidates)
        selected = strings(1,0);
        for candidate = candidates
            parts = split(candidate,'.');
            if isfield(logData.Signals,parts(1)) && ...
                    ismember(parts(2),logData.Signals.(parts(1)).Properties.VariableNames)
                selected(end+1) = candidate; %#ok<AGROW>
            end
        end
        if ~isempty(selected), updatePlot(mapper,name,'Timeseries',selected); end
    end
end

function [time,data,unit,reason] = channel(review,spec)
time = []; data = []; unit = spec(7); reason = "Channel was not recorded.";
% An explicitly imported table is authoritative. Otherwise prefer retained
% native signals over canonical control columns resampled by older records.
plotSource = table;
if isfield(review,'PlotSource'), plotSource=review.PlotSource; end
if istable(plotSource) && ismember(spec(3),plotSource.Properties.VariableNames)
    [time,data,unit,reason] = tableChannel(plotSource,spec);
    return
end
signals = review.Signals;
if spec(1)=="CommandControls" && ~isempty(signals)
    % Prefer the current named bus, then known historical pre-actuator bus
    % and vector recordings. Preserve native timing for each representation.
    names=string({signals.Name});
    if ~any(names==spec(5) | names==spec(5)+"(1)")
        legacy="ACStates.Pilot_Inputs."+spec(2);
        if any(names==legacy | names==legacy+"(1)")
            spec(5)=legacy;
        else
            spec(5)="PilotCommands";
            spec(6)=string(find(["Aileron","Elevator","Rudder","Throttle"]==spec(2),1));
        end
    end
end
if ~isempty(signals) && strlength(spec(5))>0
    signalNames = legacyFlightSignalName(string({signals.Name}));
    component = str2double(spec(6));
    whole = find(signalNames==spec(5));
    splitMatch = find(signalNames==spec(5)+"("+spec(6)+")");
    if ~isempty(whole) || ~isempty(splitMatch)
        [time,data,declared,reason] = nativeComponent(signals,whole,splitMatch,component);
        if strlength(reason)==0
            [data,reason]=convertUnits(data,declared,spec(7));
        end
        return
    end
end
if ismember(spec(3),review.FlightData.Properties.VariableNames)
    [time,data,unit,reason] = tableChannel(review.FlightData,spec);
end
end

function [time,data,declared,reason] = nativeComponent(signals,whole,splitMatch,component)
% Compare every candidate before choosing one. Never repair/resample or hide
% a disagreement by falling back to a canonical/resampled table column.
time=[]; data=[]; declared=""; reason="";
matches=[whole(:);splitMatch(:)];
components=[repmat(component,numel(whole),1);ones(numel(splitMatch),1)];
for index=1:numel(matches)
    signal=signals(matches(index));
    rows=signalRows(signal.Data,numel(signal.Time_s));
    if isempty(rows) || size(rows,2)<components(index)
        reason="Recorded dimensions do not match the requested component."; return
    end
    candidate=rows(:,components(index));
    if ~validSamples(signal.Time_s,candidate)
        reason="Recorded samples are invalid; no samples were dropped or filled."; return
    end
    units=string(signal.Units);
    if index==1
        time=signal.Time_s; data=candidate; declared=units;
    elseif ~isequal(time,signal.Time_s) || ~isequal(data,candidate) || ~isequal(declared,units)
        reason="Conflicting duplicate recorded signals: timestamps, component values or declared units differ.";
        return
    end
end
end

function [time,data,unit,reason] = tableChannel(source,spec)
time=[]; data=[]; unit=spec(7); reason="Table time column is missing.";
timeNames=intersect(["Time_s","time","Time"],string(source.Properties.VariableNames),'stable');
if isempty(timeNames), return; end
time=source.(timeNames(1)); data=source.(spec(3));
declared="";
column=find(strcmp(source.Properties.VariableNames,spec(3)),1);
if numel(source.Properties.VariableUnits)>=column
    declared=string(source.Properties.VariableUnits{column});
end
if strlength(declared)==0, declared=spec(4); end
% Units encoded in these column names must agree with explicit metadata.
if declared ~= spec(4)
    reason="Column-name units conflict with its recorded unit metadata."; return
end
[data,reason]=convertUnits(data,declared,unit);
if strlength(reason)==0 && (~iscolumn(data) || ~validSamples(time,data))
    reason="Table channel is not a finite real numeric column with increasing time.";
end
end

function [data,reason] = convertUnits(data,actual,expected)
reason="";
if ~isnumeric(data) || ~isreal(data)
    reason="Recorded values must be real numeric data."; return
end
if actual=="" || actual==expected
    return % Unspecified raw units follow the documented project bus contract.
elseif actual=="deg" && expected=="rad"
    data=deg2rad(data);
elseif actual=="rad" && expected=="deg"
    data=rad2deg(data);
else
    reason="Unsupported recorded units: "+actual+" (expected "+expected+").";
end
end

function rows = signalRows(data,count)
rows=[];
if ~isnumeric(data) || ~isreal(data), return; end
if size(data,1)==count
    rows=reshape(data,count,[]);
elseif size(data,ndims(data))==count
    rows=reshape(permute(data,[ndims(data),1:ndims(data)-1]),count,[]);
end
end

function valid = validSamples(time,data)
valid = isnumeric(time) && isreal(time) && iscolumn(time) && numel(time)>=2 && ...
    all(isfinite(time)) && all(diff(time)>0) && isnumeric(data) && ...
    isreal(data) && ismatrix(data) && size(data,1)==numel(time) && all(isfinite(data),'all');
end
