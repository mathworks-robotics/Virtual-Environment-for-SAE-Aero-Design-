function flightData = extractFlightData(source, groundElevation_m)
%EXTRACTFLIGHTDATA Convert simulation results into a canonical flight table.

if nargin < 2
    groundElevation_m = NaN;
end

tableSource = [];
stateSource = [];
pilotCommands = [];
if istable(source)
    tableSource = source;
    [time, north, east, altitudeMSL, altitudeAGL, groundSpeed] = ...
        fromTable(source, groundElevation_m);
elseif isa(source, 'Simulink.sdi.Run')
    % Resolve handles/names once for this extraction, not once per component.
    % Keep this index local: later calls must see edits to the SDI run.
    signalIndex = indexSdiSignals(source);
    [time, north, east, altitudeMSL, groundSpeed] = fromSdiRun(signalIndex);
    altitudeAGL = [];
elseif isa(source, 'Simulink.SimulationOutput')
    states = simulationOutputValue(source, 'ACStates');
    stateSource = states;
    pilotCommands = optionalSimulationOutputValue(source, 'PilotCommands');
    [time, north, east, altitudeMSL, groundSpeed] = fromStates(states);
    altitudeAGL = [];
elseif isstruct(source)
    if isfield(source, 'ACStates')
        stateSource = source.ACStates;
        if isfield(source, 'PilotCommands')
            pilotCommands = source.PilotCommands;
        end
        [time, north, east, altitudeMSL, groundSpeed] = ...
            fromStates(source.ACStates);
        altitudeAGL = [];
    elseif (isfield(source, 'Xe') && isfield(source, 'Ve')) || ...
            all(isfield(source,{'PositionNEAltitude_m','VelocityNED_mps'}))
        stateSource = source;
        [time, north, east, altitudeMSL, groundSpeed] = ...
            fromStates(source);
        altitudeAGL = [];
    elseif all(isfield(source, {'time', 'pos_N', 'pos_E', 'alt'}))
        time = double(source.time(:));
        north = double(source.pos_N(:));
        east = double(source.pos_E(:));
        altitudeAGL = double(source.alt(:));
        altitudeMSL = altitudeAGL;
        groundSpeed = speedFromPosition(time, north, east);
    else
        error('FlightAnalysis:UnsupportedStruct', ...
            'The input struct does not contain ACStates or legacy flight fields.');
    end
else
    error('FlightAnalysis:UnsupportedInput', ...
        'Unsupported flight-data source: %s.', class(source));
end

[time, order] = sort(double(time(:)));
north = double(north(order));
east = double(east(order));
altitudeMSL = double(altitudeMSL(order));
groundSpeed = double(groundSpeed(order));
if ~isempty(altitudeAGL)
    altitudeAGL = double(altitudeAGL(order));
end

[time, uniqueRows] = unique(time, 'stable');
north = north(uniqueRows);
east = east(uniqueRows);
altitudeMSL = altitudeMSL(uniqueRows);
groundSpeed = groundSpeed(uniqueRows);
if ~isempty(altitudeAGL)
    altitudeAGL = altitudeAGL(uniqueRows);
end

values = [time, north, east, altitudeMSL, groundSpeed];
if any(~isfinite(values), 'all')
    error('FlightAnalysis:NonfiniteData', ...
        'Flight time, position, altitude, and ground speed must be finite.');
end
if numel(time) < 2 || any(diff(time) <= 0)
    error('FlightAnalysis:InvalidTime', ...
        'Flight data must contain at least two increasing time samples.');
end

if isempty(altitudeAGL)
    if ~(isnumeric(groundElevation_m) && isscalar(groundElevation_m) && ...
            isfinite(groundElevation_m))
        initialWindow = time <= time(1) + min(1, time(end) - time(1));
        groundElevation_m = median(altitudeMSL(initialWindow), ...
            'omitmissing');
    end
    altitudeAGL = altitudeMSL - groundElevation_m;
else
    if any(~isfinite(altitudeAGL))
        error('FlightAnalysis:NonfiniteAltitude', ...
            'Altitude AGL must be finite.');
    end
    if ~(isnumeric(groundElevation_m) && isscalar(groundElevation_m) && ...
            isfinite(groundElevation_m))
        groundElevation_m = median(altitudeMSL - altitudeAGL, ...
            'omitmissing');
    end
end

flightData = table(time, north, east, altitudeMSL, altitudeAGL, ...
    groundSpeed, 'VariableNames', ...
    {'Time_s', 'North_m', 'East_m', 'AltitudeMSL_m', ...
    'AltitudeAGL_m', 'GroundSpeed_mps'});
flightData.Properties.VariableUnits = ...
    {'s', 'm', 'm', 'm', 'm', 'm/s'};
flightData.Properties.Description = ...
    sprintf('Canonical flight data; ground elevation %.3f m MSL.', ...
    groundElevation_m);
flightData.PositionX_m = flightData.North_m;
flightData.PositionY_m = flightData.East_m;
flightData.AltitudeUp_m = flightData.AltitudeAGL_m;
if ~isempty(stateSource)
    flightData = appendRecordedControls(flightData, stateSource);
    flightData = appendStateMeasurements(flightData,legacyAircraftStates(stateSource));
end
if ~isempty(tableSource)
    flightData = appendSubmittedColumns(flightData, tableSource);
end
if ~isempty(pilotCommands)
    flightData = appendPilotCommands(flightData, pilotCommands);
end
if isa(source,'Simulink.sdi.Run')
    for axis=1:3
        try
            [sampleTime,values]=sdiSignal(signalIndex,"ACStates.Euler_angles("+axis+")");
        catch exception
            if strcmp(exception.identifier,'FlightAnalysis:MissingLoggedSignal'), continue; end
            rethrow(exception)
        end
        names=["Roll_deg","Pitch_deg","Yaw_deg"];
        flightData.(names(axis))=rad2deg(alignSignal(sampleTime,unwrap(values),flightData.Time_s));
    end
end
end

function [time, north, east, altitudeMSL, altitudeAGL, groundSpeed] = ...
        fromTable(input, groundElevation_m)
time = tableValue(input, {'Time_s', 'time', 'Time'});
north = tableValue(input, ...
    {'North_m', 'PositionX_m', 'pos_N', 'North'});
east = tableValue(input, ...
    {'East_m', 'PositionY_m', 'pos_E', 'East'});

altitudeMSL = optionalTableValue(input, ...
    {'AltitudeMSL_m', 'AltitudeUp_m', 'alt'});
altitudeAGL = optionalTableValue(input, {'AltitudeAGL_m'});
if isempty(altitudeMSL) && isempty(altitudeAGL)
    error('FlightAnalysis:MissingAltitude', ...
        'The flight table does not contain an altitude variable.');
elseif isempty(altitudeMSL)
    if isfinite(groundElevation_m)
        altitudeMSL = altitudeAGL + groundElevation_m;
    else
        altitudeMSL = altitudeAGL;
    end
end

groundSpeed = optionalTableValue(input, {'GroundSpeed_mps'});
if isempty(groundSpeed)
    groundSpeed = speedFromPosition(time, north, east);
end
end

function value = tableValue(input, candidates)
value = optionalTableValue(input, candidates);
if isempty(value)
    error('FlightAnalysis:MissingTableVariable', ...
        'Required table variable is missing. Accepted names: %s.', ...
        strjoin(candidates, ', '));
end
end

function value = optionalTableValue(input, candidates)
names = string(input.Properties.VariableNames);
value = [];
for candidate = string(candidates)
    match = find(strcmpi(names, candidate), 1);
    if ~isempty(match)
        value = input.(match);
        value = double(value(:));
        return;
    end
end
end

function [time, north, east, altitudeMSL, groundSpeed] = ...
        fromStates(states)
states=legacyAircraftStates(states);
required = {'Xe', 'Ve'};
if ~all(isfield(states, required))
    error('FlightAnalysis:MissingAircraftStates', ...
        'ACStates must contain Xe and Ve timeseries.');
end

time = double(states.Xe.Time(:));
position = sampleToRows(states.Xe, time);
velocity = sampleToRows(states.Ve, time);
if size(position, 2) < 3 || size(velocity, 2) < 2
    error('FlightAnalysis:InvalidAircraftStates', ...
        'Xe must have three components and Ve must have at least two.');
end

north = position(:, 1);
east = position(:, 2);
altitudeMSL = position(:, 3);
groundSpeed = hypot(velocity(:, 1), velocity(:, 2));
end

function index = indexSdiSignals(run)
count = run.SignalCount;
index.Signals = cell(count,1);
names = strings(count,1);
for k = 1:count
    signal = run.getSignalByIndex(k);
    index.Signals{k} = signal;
    names(k) = string(signal.Name);
end
% The alias helper accepts arrays. Build its contract once, while retaining
% original SDI names/values and order (including duplicate aliases).
index.Names = legacyFlightSignalName(names);
end

function [time, north, east, altitudeMSL, groundSpeed] = fromSdiRun(run)
[time, north] = sdiSignal(run, 'ACStates.Xe(1)');
[eastTime, east] = sdiSignal(run, 'ACStates.Xe(2)');
[altitudeTime, altitudeMSL] = sdiSignal(run, 'ACStates.Xe(3)');
[velocityNorthTime, velocityNorth] = ...
    sdiSignal(run, 'ACStates.Ve(1)');
[velocityEastTime, velocityEast] = ...
    sdiSignal(run, 'ACStates.Ve(2)');

east = alignSignal(eastTime, east, time);
altitudeMSL = alignSignal(altitudeTime, altitudeMSL, time);
velocityNorth = alignSignal(velocityNorthTime, velocityNorth, time);
velocityEast = alignSignal(velocityEastTime, velocityEast, time);
groundSpeed = hypot(velocityNorth, velocityEast);
end

function [time, data] = sdiSignal(index, signalName)
bestSampleCount = -1;
time = [];
data = [];
for signalIndex = find(index.Names == string(signalName))'
    signal = index.Signals{signalIndex};

    [candidateTime, candidateData] = valueTimeData(signal.Values);
    candidateData = reshape(double(candidateData), numel(candidateTime), []);
    if size(candidateData, 2) ~= 1
        continue;
    end
    if numel(candidateTime) > bestSampleCount
        time = double(candidateTime(:));
        data = candidateData(:, 1);
        bestSampleCount = numel(candidateTime);
    end
end

if isempty(time)
    error('FlightAnalysis:MissingLoggedSignal', ...
        'The SDI run does not contain logged signal "%s".', signalName);
end
end

function [time, data] = valueTimeData(values)
if isa(values, 'timeseries')
    time = values.Time;
    data = values.Data;
elseif istimetable(values)
    rowTimes = values.Properties.RowTimes;
    if isduration(rowTimes)
        time = seconds(rowTimes);
    elseif isdatetime(rowTimes)
        time = seconds(rowTimes - rowTimes(1));
    else
        time = double(rowTimes);
    end
    data = table2array(timetable2table(values, ...
        'ConvertRowTimes', false));
else
    error('FlightAnalysis:UnsupportedLoggedSignal', ...
        'Unsupported SDI signal value type: %s.', class(values));
end
end

function aligned = alignSignal(signalTime, signalData, queryTime)
if isequal(signalTime, queryTime)
    aligned = signalData;
else
    aligned = interp1(signalTime, signalData, queryTime, 'linear');
end
end

function rows = sampleToRows(signal, queryTime)
signalTime = double(signal.Time(:));
data = double(signal.Data);
sampleCount = numel(signalTime);
if size(data, 1) == sampleCount
    rows = reshape(data, sampleCount, []);
elseif size(data, ndims(data)) == sampleCount
    order = [ndims(data), 1:(ndims(data) - 1)];
    rows = reshape(permute(data, order), sampleCount, []);
else
    error('FlightAnalysis:UnexpectedSignalShape', ...
        'Signal dimensions do not match its time vector.');
end
if ~isequal(signalTime, queryTime)
    rows = interp1(signalTime, rows, queryTime, 'linear');
end
end

function value = simulationOutputValue(output, variableName)
available = string(who(output));
if ~any(available == variableName)
    error('FlightAnalysis:MissingSimulationOutput', ...
        'SimulationOutput does not contain "%s".', variableName);
end
value = output.get(variableName);
end

function value = optionalSimulationOutputValue(output, variableName)
available = string(who(output));
if any(available == variableName)
    value = output.get(variableName);
else
    value = [];
end
end

function flightData = appendRecordedControls(flightData, states)
if ~isstruct(states), return; end
if isfield(states,'ControlCommands')
    actuator=states.ControlCommands;
    prefix='Command';
elseif isfield(states,'Pilot_Inputs')
    actuator=states.Pilot_Inputs;
    prefix='Command';
elseif isfield(states,'Actuator_deflections')
    % Historical column names are retained for file/API compatibility only.
    % Their name is not evidence of a post-actuator measurement.
    actuator=states.Actuator_deflections;
    prefix='Actual';
else
    return
end
names = {'Aileron', 'Elevator', 'Rudder', 'Throttle'};
outputNames = strcat(prefix,{'Aileron_deg','Elevator_deg','Rudder_deg','Throttle_pct'});
if ~all(isfield(actuator, names))
    return;
end
for index = 1:numel(names)
    flightData.(outputNames{index}) = resampleTimeseries( ...
        actuator.(names{index}), flightData.Time_s, 'linear');
end
end

function flightData = appendSubmittedColumns(flightData, source)
names = [ ...
    "ActualAileron_deg", "ActualElevator_deg", ...
    "ActualRudder_deg", "ActualThrottle_pct", ...
    "CommandAileron_deg", "CommandElevator_deg", ...
    "CommandRudder_deg", "CommandThrottle_pct", ...
    "ThrustLineAngle_deg","Roll_deg","Pitch_deg","Yaw_deg", ...
    "BodyRateP_radps","BodyRateQ_radps","BodyRateR_radps", ...
    "BodyVelocityU_mps","BodyVelocityV_mps","BodyVelocityW_mps"];
sourceNames = string(source.Properties.VariableNames);
sourceTime = tableValue(source, {'Time_s', 'time', 'Time'});
for name = names
    if any(sourceNames == name)
        values = double(source.(name)(:));
        flightData.(name) = interp1( ...
            sourceTime, values, flightData.Time_s, 'previous');
    end
end
end

function flight=appendStateMeasurements(flight,states)
groups={"Euler_angles",["Roll_deg","Pitch_deg","Yaw_deg"],180/pi; ...
    "wb",["BodyRateP_radps","BodyRateQ_radps","BodyRateR_radps"],1; ...
    "Vb",["BodyVelocityU_mps","BodyVelocityV_mps","BodyVelocityW_mps"],1};
for k=1:size(groups,1)
    if ~isfield(states,groups{k,1}), continue; end
    signal=states.(groups{k,1});
    if ~isa(signal,'timeseries') || numel(signal.Time)<2 || ...
            any(~isfinite(signal.Time)) || any(diff(signal.Time)<=0)
        continue % Optional malformed channels remain visible in raw Signals.
    end
    values=sampleToRows(signal,signal.Time);
    if any(~isfinite(values),'all'), continue; end
    if groups{k,1}=="Euler_angles", values=unwrap(values,[],1); end
    values=alignSignal(signal.Time,values,flight.Time_s)*groups{k,3};
    if size(values,2)~=3, continue; end
    for axis=1:3, flight.(groups{k,2}(axis))=values(:,axis); end
end
end

function flightData = appendPilotCommands(flightData, commands)
if ~isa(commands, 'timeseries')
    error('FlightAnalysis:InvalidPilotCommands', ...
        'PilotCommands must be a timeseries.');
end
commandTime = double(commands.Time(:));
commandData = sampleToRows(commands, commandTime);
if size(commandData, 2) ~= 4 || any(~isfinite(commandData), 'all') || ...
        numel(commandTime) < 2 || any(diff(commandTime) <= 0)
    error('FlightAnalysis:InvalidPilotCommands', ...
        'PilotCommands must contain four finite, time-ordered channels.');
end

% Position owns the canonical time base. Keep commands on their native clock
% in Signals; align convenience columns without extending the flight record.
aligned=interp1(commandTime,commandData,flightData.Time_s,'previous');
flightData.CommandAileron_deg = aligned(:, 1);
flightData.CommandElevator_deg = aligned(:, 2);
flightData.CommandRudder_deg = aligned(:, 3);
flightData.CommandThrottle_pct = aligned(:, 4);
end

function values = resampleTimeseries(signal, queryTime, method)
if ~isa(signal, 'timeseries')
    error('FlightAnalysis:InvalidActuatorSignal', ...
        'Actuator channels must be timeseries values.');
end
signalTime = double(signal.Time(:));
signalData = sampleToRows(signal, signalTime);
values = interp1( ...
    signalTime, signalData(:, 1), queryTime, method);
end

function speed = speedFromPosition(time, north, east)
time = double(time(:));
north = double(north(:));
east = double(east(:));
if numel(time) < 2
    speed = zeros(size(time));
    return;
end
velocityNorth = gradient(north, time);
velocityEast = gradient(east, time);
speed = hypot(velocityNorth, velocityEast);
end
