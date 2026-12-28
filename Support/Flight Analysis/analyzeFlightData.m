function result = analyzeFlightData(flightData, options, context)
%ANALYZEFLIGHTDATA Measure ground rolls, completed laps, and score estimates.

if nargin < 2 || isempty(options)
    options = defaultFlightAnalysisOptions;
end
if nargin < 3 || isempty(context)
    context = struct;
end

validateFlightData(flightData, options);

time = flightData.Time_s;
north = flightData.North_m;
east = flightData.East_m;
altitudeAGL = flightData.AltitudeAGL_m;
groundSpeed = flightData.GroundSpeed_mps;

segmentDistance = hypot(diff(north), diff(east));
cumulativeDistance = [0; cumsum(segmentDistance)];

airborne = altitudeAGL >= options.TakeoffAltitude_m;
[airborneStarts, ~] = sustainedRuns( ...
    airborne, time, options.MinimumAirborneDuration_s);
if isempty(airborneStarts)
    takeoffIndex = [];
else
    takeoffIndex = airborneStarts(1);
end

touchdownIndex = [];
stopIndex = [];
stopAcceptance = struct('Reason',"Not detected",'Time_s',NaN, ...
    'ConfirmationTime_s',NaN,'ObservedDwell_s',NaN,'UsedTerminalException',false);
if ~isempty(takeoffIndex)
    onGround = isfinite(altitudeAGL) & altitudeAGL <= options.TouchdownAltitude_m;
    stopped = onGround & isfinite(groundSpeed) & ...
        groundSpeed >= 0 & groundSpeed < options.StopSpeed_mps;

    [stopStarts, stopEnds] = sustainedRuns( ...
        stopped, time, options.MinimumStoppedDuration_s);
    afterTakeoff = stopStarts > takeoffIndex;
    stopStarts = stopStarts(afterTakeoff);
    stopEnds = stopEnds(afterTakeoff);
    if ~isempty(stopStarts)
        stopIndex = stopStarts(end);
        stopAcceptance.Reason = "Sustained stop";
        tolerance = 10 * eps(max(1,max(abs(time))));
        confirmation = find(time >= time(stopIndex) + ...
            options.MinimumStoppedDuration_s - tolerance,1);
        stopAcceptance.Time_s = time(confirmation);
        stopAcceptance.ConfirmationTime_s = time(confirmation);
        stopAcceptance.ObservedDwell_s = time(stopEnds(end))-time(stopIndex);
    end

    if stopped(end) && terminalStopEligible(time,options,context)
        [terminalStarts, ~] = sustainedRuns(stopped,time,0);
        candidate = terminalStarts(end);
        % A later short terminal stop takes precedence over an earlier stop.
        if candidate > takeoffIndex && (isempty(stopIndex) || candidate > stopIndex)
            stopIndex = candidate;
            stopAcceptance.Reason = "Accepted at mission end";
            stopAcceptance.Time_s = time(end);
            stopAcceptance.ConfirmationTime_s = NaN;
            stopAcceptance.ObservedDwell_s = time(end)-time(candidate);
            stopAcceptance.UsedTerminalException = true;
        end
    end

    groundDuration = options.MinimumGroundDuration_s;
    if stopAcceptance.UsedTerminalException
        % The approved exception also permits a final-sample touchdown.
        groundDuration = 0;
    end
    [groundStarts, groundEnds] = sustainedRuns( ...
        onGround, time, groundDuration);
    validGroundRuns = groundStarts > takeoffIndex;
    groundStarts = groundStarts(validGroundRuns);
    groundEnds = groundEnds(validGroundRuns);

    if ~isempty(stopIndex)
        containingStop = find( ...
            groundStarts <= stopIndex & groundEnds >= stopIndex, 1, 'last');
        if ~isempty(containingStop)
            touchdownIndex = groundStarts(containingStop);
        end
    elseif ~isempty(groundStarts)
        touchdownIndex = groundStarts(end);
    end
end

takeoffDetected = ~isempty(takeoffIndex);
touchdownDetected = ~isempty(touchdownIndex);
stopDetected = ~isempty(stopIndex);

[runwayAlongTrack, runwayCrossTrack] = runwayCoordinates( ...
    north, east, options.Runway);
touchdownOnRunway = pointOnRunway( ...
    runwayAlongTrack, runwayCrossTrack, touchdownIndex, options.Runway);
stopOnRunway = pointOnRunway( ...
    runwayAlongTrack, runwayCrossTrack, stopIndex, options.Runway);
if options.Runway.Enabled
    runwayContained = touchdownOnRunway && stopOnRunway;
else
    runwayContained = true;
end

result.Status = flightStatus( ...
    takeoffDetected, touchdownDetected, stopDetected, runwayContained);
result.EnvironmentName = string(contextValue( ...
    context, 'EnvironmentName', 'Unknown'));
result.Duration_s = time(end) - time(1);
result.MaximumAltitudeAGL_m = max(altitudeAGL, [], 'omitmissing');
result.MaximumGroundSpeed_mps = max(groundSpeed, [], 'omitmissing');
result.TotalHorizontalDistance_m = cumulativeDistance(end);

result.Takeoff.Detected = takeoffDetected;
result.Takeoff.EventCount = numel(airborneStarts);
result.Takeoff.Time_s = indexedValue(time, takeoffIndex);
result.Takeoff.TimeFromLogStart_s = ...
    result.Takeoff.Time_s - time(1);
result.Takeoff.GroundRoll_m = ...
    indexedValue(cumulativeDistance, takeoffIndex);
result.Takeoff.ClassLimit_m = takeoffDistanceLimit( ...
    options.Competition);
result.Takeoff.WithinClassLimit = takeoffDetected && ...
    ~isnan(result.Takeoff.ClassLimit_m) && ...
    result.Takeoff.GroundRoll_m <= result.Takeoff.ClassLimit_m;
% Backward-compatible aliases retained for existing analysis consumers.
result.Takeoff.RegularClassLimit_m = result.Takeoff.ClassLimit_m;
result.Takeoff.WithinRegularClassLimit = ...
    result.Takeoff.WithinClassLimit;

result.Landing.TouchdownDetected = touchdownDetected;
result.Landing.TouchdownTime_s = indexedValue(time, touchdownIndex);
result.Landing.StopDetected = stopDetected;
result.Landing.StopTime_s = indexedValue(time, stopIndex);
result.Landing.StopAcceptance = stopAcceptance;
result.Landing.StopSpeedThreshold_mps = options.StopSpeed_mps;
result.Landing.RunwayCheckEnabled = logical(options.Runway.Enabled);
result.Landing.TouchdownOnRunway = touchdownOnRunway;
result.Landing.StopOnRunway = stopOnRunway;
result.Landing.RunwayContained = runwayContained;
result.Landing.TouchdownAlongRunway_m = ...
    indexedValue(runwayAlongTrack, touchdownIndex);
result.Landing.TouchdownCrossRunway_m = ...
    indexedValue(runwayCrossTrack, touchdownIndex);
result.Landing.StopAlongRunway_m = ...
    indexedValue(runwayAlongTrack, stopIndex);
result.Landing.StopCrossRunway_m = ...
    indexedValue(runwayCrossTrack, stopIndex);
result.Landing.RunwayStopMargin_m = ...
    runwayStartAlong(options.Runway) + options.Runway.Length_m - ...
    result.Landing.StopAlongRunway_m;
if touchdownDetected && stopDetected && stopIndex >= touchdownIndex
    result.Landing.GroundRoll_m = ...
        cumulativeDistance(stopIndex) - cumulativeDistance(touchdownIndex);
    result.Landing.TimeFromTouchdownToStop_s = ...
        time(stopIndex) - time(touchdownIndex);
else
    result.Landing.GroundRoll_m = NaN;
    result.Landing.TimeFromTouchdownToStop_s = NaN;
end
if touchdownDetected
    result.Landing.TouchdownDistanceFromStart_m = hypot( ...
        north(touchdownIndex) - north(1), ...
        east(touchdownIndex) - east(1));
else
    result.Landing.TouchdownDistanceFromStart_m = NaN;
end

[firstTurnIndex, headingChange] = detectFirstTurn( ...
    time, north, east, groundSpeed, takeoffIndex, touchdownIndex, options);
result.FirstTurn.Detected = ~isempty(firstTurnIndex);
result.FirstTurn.Time_s = indexedValue(time, firstTurnIndex);
result.FirstTurn.DistanceFromStart_m = indexedValue( ...
    hypot(north - north(1), east - east(1)), firstTurnIndex);
result.FirstTurn.HeadingChange_deg = headingChange;
result.FirstTurn.DetectionThreshold_deg = ...
    options.FirstTurn.HeadingChangeThreshold_deg;

[lapEvents, airborneLaps, landingLaps] = detectLaps( ...
    time, north, east, takeoffIndex, touchdownIndex, stopIndex, ...
    runwayContained, options);
result.Laps.Airborne = airborneLaps;
result.Laps.Landing = landingLaps;
result.Laps.Total = airborneLaps + landingLaps;
result.Laps.Events = lapEvents;

if takeoffDetected && touchdownDetected
    result.AirborneTime_s = time(touchdownIndex) - time(takeoffIndex);
else
    result.AirborneTime_s = NaN;
end

if stopDetected
    result.MissionTime_s = result.Landing.StopTime_s - time(1);
    result.MissionComplete = true;
else
    result.MissionTime_s = result.Duration_s;
    result.MissionComplete = false;
end

if isfield(options,'Mission')
    result=measureChallengeMission(result,flightData,options,context);
else
    result.FlightValidation = validateFlightRules(result, flightData, options);
    result.Scoring = calculateScores(result, options, context);
end
result.FlightData = flightData;
end

function validateFlightData(flightData, options)
required = {'Time_s', 'North_m', 'East_m', 'AltitudeAGL_m', ...
    'GroundSpeed_mps'};
if ~istable(flightData) || ~all(ismember(required, ...
        flightData.Properties.VariableNames))
    error('FlightAnalysis:InvalidFlightTable', ...
        'Flight data must be a canonical table from extractFlightData.');
end
if height(flightData) < options.MinimumSamples
    error('FlightAnalysis:InsufficientData', ...
        'At least %d flight samples are required.', options.MinimumSamples);
end
if any(~isfinite(flightData.Time_s)) || any(diff(flightData.Time_s) <= 0)
    error('FlightAnalysis:InvalidTime', ...
        'Flight time samples must be strictly increasing.');
end

validateattributes(options.TakeoffAltitude_m, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'nonnegative'});
validateattributes(options.TouchdownAltitude_m, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'nonnegative'});
validateattributes(options.StopSpeed_mps, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'nonnegative'});
validateattributes(options.FirstTurn.MinimumOutboundDistance_m, ...
    {'numeric'}, {'real', 'finite', 'scalar', 'positive'});
validateattributes(options.FirstTurn.HeadingChangeThreshold_deg, ...
    {'numeric'}, {'real', 'finite', 'scalar', '>', 0, '<=', 180});
validateattributes(options.FirstTurn.MinimumSustainedDuration_s, ...
    {'numeric'}, {'real', 'finite', 'scalar', 'nonnegative'});
validateattributes(options.FirstTurn.MinimumGroundSpeed_mps, ...
    {'numeric'}, {'real', 'finite', 'scalar', 'nonnegative'});
validateattributes(options.LapGateRadius_m, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'positive'});
validateattributes(options.LapExcursionRadius_m, {'numeric'}, ...
    {'real', 'finite', 'scalar', '>', options.LapGateRadius_m});
validateattributes(options.Runway.Enabled, {'logical', 'numeric'}, ...
    {'real', 'finite', 'scalar'});
validateattributes(options.Runway.Heading_deg, {'numeric'}, ...
    {'real', 'finite', 'scalar'});
validateattributes(options.Runway.Length_m, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'positive'});
validateattributes(options.Runway.HalfWidth_m, {'numeric'}, ...
    {'real', 'finite', 'scalar', 'positive'});
validateattributes(runwayStartAlong(options.Runway), {'numeric'}, ...
    {'real', 'finite', 'scalar'});
end

function eligible = terminalStopEligible(time,options,context)
% Only explicitly recorded new policy and normal mission-end evidence qualify.
% Grounded is still the existing altitude inference, not a contact sensor.
eligible = false;
if ~isfield(options,'TerminalStop') || ~options.TerminalStop.Enabled
    return
end
duration = options.TerminalStop.MissionDuration_s;
validateattributes(duration,{'numeric'},{'real','finite','scalar','positive'});
startTime = contextValue(context,'ModelStartTime_s',NaN);
termination = contextValue(context,'Termination',struct);
if ~isnumeric(startTime) || ~isscalar(startTime) || ~isfinite(startTime) || ...
        ~isequal(string(contextValue(termination,'Status',"Unknown")),"ReachedStopTime")
    return
end
errors = string(contextValue(termination,'Errors',""));
if any(ismissing(errors) | strlength(errors)>0,'all'), return; end
tolerance = 10 * eps(max([1;abs(time);abs(startTime)]));
eligible = abs(time(1)-startTime)<=tolerance && ...
    abs(time(end)-(startTime+duration))<=tolerance;
end

function [turnIndex, headingChangeAtTurn] = detectFirstTurn( ...
        time, north, east, groundSpeed, takeoffIndex, touchdownIndex, options)
turnIndex = [];
headingChangeAtTurn = NaN;
if isempty(takeoffIndex)
    return;
end

if isempty(touchdownIndex)
    analysisEnd = numel(time);
else
    analysisEnd = max(takeoffIndex, touchdownIndex - 1);
end

distanceFromTakeoff = hypot( ...
    north - north(takeoffIndex), east - east(takeoffIndex));
referenceOffset = find( ...
    distanceFromTakeoff(takeoffIndex:analysisEnd) >= ...
    options.FirstTurn.MinimumOutboundDistance_m, 1);
if isempty(referenceOffset)
    return;
end
referenceIndex = referenceOffset + takeoffIndex - 1;
initialDirection = [ ...
    north(referenceIndex) - north(takeoffIndex), ...
    east(referenceIndex) - east(takeoffIndex)];
initialDirection = initialDirection / norm(initialDirection);

velocity = [gradient(north, time), gradient(east, time)];
dotProduct = velocity * initialDirection.';
crossProduct = velocity(:, 1) * initialDirection(2) - ...
    velocity(:, 2) * initialDirection(1);
headingChange = abs(atan2d(crossProduct, dotProduct));

turnCandidate = false(size(time));
candidateRange = referenceIndex:analysisEnd;
turnCandidate(candidateRange) = ...
    groundSpeed(candidateRange) >= ...
    options.FirstTurn.MinimumGroundSpeed_mps & ...
    headingChange(candidateRange) >= ...
    options.FirstTurn.HeadingChangeThreshold_deg;
[turnStarts, ~] = sustainedRuns( ...
    turnCandidate, time, options.FirstTurn.MinimumSustainedDuration_s);
if isempty(turnStarts)
    return;
end

turnIndex = turnStarts(1);
headingChangeAtTurn = headingChange(turnIndex);
end

function [events, airborneCount, landingCount] = detectLaps( ...
        time, north, east, takeoffIndex, touchdownIndex, stopIndex, ...
        runwayContained, options)
events = emptyLapTable;
airborneCount = 0;
landingCount = 0;
if isempty(takeoffIndex)
    return;
end

distanceFromStart = hypot(north - north(1), east - east(1));
if isempty(touchdownIndex)
    analysisEnd = numel(time);
else
    analysisEnd = touchdownIndex;
end

firstExcursion = find(distanceFromStart(takeoffIndex:analysisEnd) >= ...
    options.LapExcursionRadius_m, 1);
if isempty(firstExcursion)
    return;
end
firstExcursion = firstExcursion + takeoffIndex - 1;
direction = [north(firstExcursion) - north(1), ...
    east(firstExcursion) - east(1)];
direction = direction / norm(direction);
crossDirection = [-direction(2), direction(1)];
relativePosition = [north - north(1), east - east(1)];
alongTrack = relativePosition * direction.';
crossTrack = relativePosition * crossDirection.';

departureIndices = zeros(0, 1);
returnIndices = zeros(0, 1);
armed = false;
currentDeparture = NaN;
lastCompletionTime = time(takeoffIndex);

for sampleIndex = max(takeoffIndex + 1, 2):analysisEnd
    if ~armed
        if distanceFromStart(sampleIndex) >= ...
                options.LapExcursionRadius_m
            armed = true;
            currentDeparture = sampleIndex;
        end
    elseif alongTrack(sampleIndex - 1) < 0 && ...
            alongTrack(sampleIndex) >= 0 && ...
            abs(crossTrack(sampleIndex)) <= options.LapGateRadius_m && ...
            time(sampleIndex) - lastCompletionTime >= ...
            options.MinimumLapDuration_s
        departureIndices(end + 1, 1) = currentDeparture; %#ok<AGROW>
        returnIndices(end + 1, 1) = sampleIndex; %#ok<AGROW>
        armed = false;
        currentDeparture = NaN;
        lastCompletionTime = time(sampleIndex);
    end
end

eventCount = numel(returnIndices);
if eventCount > 0
    events = table((1:eventCount).', ...
        repmat("Airborne", eventCount, 1), ...
        time(departureIndices), time(returnIndices), ...
        time(returnIndices), true(eventCount, 1), ...
        'VariableNames', {'Lap', 'Type', 'DepartureTime_s', ...
        'ReturnTime_s', 'CompletionTime_s', 'Counted'});
end

if ~isempty(touchdownIndex)
    touchdownNearStart = ...
        distanceFromStart(touchdownIndex) <= options.LandingLapRadius_m;
    successfulLanding = ...
        ~isempty(stopIndex) && touchdownNearStart && runwayContained;

    if armed
        newLap = height(events) + 1;
        completionTime = NaN;
        if successfulLanding
            completionTime = time(stopIndex);
        end
        pendingEvent = table(newLap, "Landing", ...
            time(currentDeparture), time(touchdownIndex), ...
            completionTime, successfulLanding, ...
            'VariableNames', events.Properties.VariableNames);
        events = [events; pendingEvent];
    elseif ~isempty(returnIndices)
        events.Type(end) = "Landing";
        events.Counted(end) = successfulLanding;
        if successfulLanding
            events.CompletionTime_s(end) = time(stopIndex);
        else
            events.CompletionTime_s(end) = NaN;
        end
    end
end

if ~isempty(events)
    airborneCount = nnz(events.Counted & events.Type == "Airborne");
    landingCount = nnz(events.Counted & events.Type == "Landing");
end
end

function events = emptyLapTable()
events = table(zeros(0, 1), strings(0, 1), zeros(0, 1), ...
    zeros(0, 1), zeros(0, 1), false(0, 1), ...
    'VariableNames', {'Lap', 'Type', 'DepartureTime_s', ...
    'ReturnTime_s', 'CompletionTime_s', 'Counted'});
end

function scoring = calculateScores(result, options, context)
emptyMass = contextValue(context, 'EmptyMass_kg', NaN);
payloadMass = contextValue(context, 'PayloadMass_kg', NaN);
environmentMultiplier = contextValue( ...
    context, 'EnvironmentMultiplier', 1);

scoring.EnvironmentMultiplier = environmentMultiplier;
if isfinite(emptyMass) && emptyMass > 0 && ...
        isfinite(payloadMass) && payloadMass >= 0
    scoring.PayloadRatio = payloadMass / emptyMass;
    scoring.SimulatorMissionScore = result.Laps.Total * ...
        scoring.PayloadRatio * environmentMultiplier;
else
    scoring.PayloadRatio = NaN;
    scoring.SimulatorMissionScore = NaN;
end

flightCriteriaPassed = ...
    result.FlightValidation.OverallStatus == "Pass";
official = computeFlightScore( ...
    options.Competition, flightCriteriaPassed, context);
scoring.Official = official;
switch official.CompetitionClass
    case "Regular"
        scoring.RegularClass = official;
    case "Micro"
        scoring.MicroClass = official;
    case "Advanced"
        scoring.AdvancedClass = official;
end
end

function [starts, ends] = sustainedRuns(condition, time, minimumDuration)
condition = logical(condition(:));
edges = diff([false; condition; false]);
starts = find(edges == 1);
ends = find(edges == -1) - 1;
if isempty(starts)
    return;
end
durations = time(ends) - time(starts);
keep = durations >= minimumDuration - ...
    10 * eps(max(1, max(abs(time))));
starts = starts(keep);
ends = ends(keep);
end

function value = indexedValue(values, index)
if isempty(index)
    value = NaN;
else
    value = values(index);
end
end

function value = contextValue(context, fieldName, fallback)
if isstruct(context) && isfield(context, fieldName)
    value = context.(fieldName);
else
    value = fallback;
end
end

function limit = takeoffDistanceLimit(competition)
limit = NaN;
if ~isstruct(competition) || ~isscalar(competition) || ...
        ~all(isfield(competition, {'Name', 'Year', 'Class'}))
    return;
end
allRules = aeroRules2027();
competitionName = upper(strtrim(string(competition.Name)));
className = string(competition.Class);
classIndex = find(strcmpi(strtrim(className), allRules.Classes), 1);
if competitionName ~= allRules.Competition || ...
        ~isscalar(competition.Year) || competition.Year ~= 2027 || ...
        isempty(classIndex)
    return;
end
rules = allRules.(char(allRules.Classes(classIndex)));
limit = rules.TakeoffDistanceMax_ft * allRules.Conversion.FtToM;
end

function [alongTrack, crossTrack] = runwayCoordinates( ...
        north, east, runway)
if ~runway.Enabled
    alongTrack = nan(size(north));
    crossTrack = nan(size(north));
    return;
end

originNorth = runway.OriginNorth_m;
originEast = runway.OriginEast_m;
if ~isfinite(originNorth)
    originNorth = north(1);
end
if ~isfinite(originEast)
    originEast = east(1);
end

heading = deg2rad(runway.Heading_deg);
relativePosition = [north - originNorth, east - originEast];
alongTrack = relativePosition * [cos(heading); sin(heading)];
crossTrack = relativePosition * [-sin(heading); cos(heading)];
end

function onRunway = pointOnRunway( ...
        alongTrack, crossTrack, index, runway)
if ~runway.Enabled
    onRunway = true;
elseif isempty(index)
    onRunway = false;
else
    onRunway = alongTrack(index) >= runwayStartAlong(runway) && ...
        alongTrack(index) <= runwayStartAlong(runway) + runway.Length_m && ...
        abs(crossTrack(index)) <= runway.HalfWidth_m;
end
end

function value = runwayStartAlong(runway)
% Old snapshots use a threshold origin, with pavement starting at zero.
value = 0;
if isfield(runway,'StartAlong_m'), value = runway.StartAlong_m; end
end

function status = flightStatus( ...
        takeoffDetected, touchdownDetected, stopDetected, runwayContained)
if ~takeoffDetected
    status = "No takeoff detected";
elseif ~touchdownDetected
    status = "Airborne at simulation end";
elseif ~stopDetected
    status = "Landed but not stopped";
elseif ~runwayContained
    status = "Landing outside runway";
else
    status = "Complete";
end
end
