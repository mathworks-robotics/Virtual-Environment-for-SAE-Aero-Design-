function [events, regions] = saeFlightAnnotations(review)
%SAEFLIGHTANNOTATIONS Adapt existing post-flight events; do not redetect them.
% [events,regions] = saeFlightAnnotations(review) returns eventtables using
% absolute elapsed seconds from this recording. Status and distance values
% come from readPostFlightResults. Provisional events remain labelled.
arguments
    review (1,1) struct
end
if ~isfield(review,'ReviewSchemaVersion') || review.ReviewSchemaVersion ~= 1
    error('FlightLog:InvalidReview','Use readPostFlightResults first.');
end
names = ["Sustained liftoff","First sustained turn","Touchdown", ...
    "Stop onset","Stop confirmation","Stop accepted at mission end"];
labels = ["Liftoff","FirstTurn","Touchdown","StopOnset","StopConfirmation","TerminalStopAcceptance"];
challenge=isfield(review.Analysis,'Mission');
if challenge
    if any(review.Events.Event=="Takeoff height crossing (scored endpoint)")
        names(1)="Takeoff height crossing (scored endpoint)";
    end
    % Retain the historical FLA "Liftoff" alias at the scored height crossing.
    % The zero-height information and completed dwell get distinct labels.
    names=[names,"Liftoff > 0 m AGL (informational only)","Takeoff confirmation complete"];
    labels=[labels,"InformationalLiftoff","TakeoffConfirmation"];
    names=[names,"Takeoff-roll start","Climb complete","Origin-plane return"];
    labels=[labels,"RollStart","ClimbComplete","Return"];
    for k=1:height(review.Analysis.Mission.Turns)
        names=[names,"Turn "+k+" start","Turn "+k+" end"]; %#ok<AGROW>
        labels=[labels,"Turn"+k+"Start","Turn"+k+"End"]; %#ok<AGROW>
    end
end
eventTimes = zeros(0,1); eventLabels = strings(0,1); status = strings(0,1);
flight = review.FlightData;
if ~isempty(flight)
    for index = 1:numel(names)
        row = find(review.Events.Event == names(index));
        if numel(row) ~= 1, continue; end
        time = review.Events.Time_s(row);
        if isfinite(time) && time >= flight.Time_s(1) && time <= flight.Time_s(end)
            eventTimes(end+1,1) = time; %#ok<AGROW>
            eventLabels(end+1,1) = labels(index); %#ok<AGROW>
            status(end+1,1) = review.Events.Status(row); %#ok<AGROW>
        end
    end
end
events = eventtable(seconds(eventTimes),EventLabels=eventLabels);
events.Status = status;
events = sortrows(events);

starts = zeros(0,1); ends = zeros(0,1); phases = strings(0,1);
distances = zeros(0,1); assumptions = strings(0,1); states = strings(0,1);
if ~isempty(flight) && isfield(review.Analysis,'Takeoff')
    takeoff = review.Analysis.Takeoff;
    landing = review.Analysis.Landing;
    if challenge
        appendRegion("Takeoff",takeoff.RollStartTime_s,takeoff.Time_s, ...
            takeoff.GroundRoll_m,"Liftoff", ...
            "Roll start to qualifying takeoff height crossing, excluding confirmation dwell; legacy Liftoff label retained.");
    else
        appendRegion("Takeoff",flight.Time_s(1),takeoff.Time_s, ...
            takeoff.GroundRoll_m,"Liftoff", ...
            "Log start is the assumed roll origin; brake release was not recorded.");
    end
    if any(ismember(events.EventLabels,["StopConfirmation","TerminalStopAcceptance"]))
        assumption = "Touchdown is altitude-inferred; roll ends at stop onset, not confirmation.";
        if any(events.EventLabels == "TerminalStopAcceptance")
            assumption = "Touchdown is altitude-inferred; stop accepted at mission end without a full one-second dwell. Roll ends at stop onset.";
        end
        appendRegion("Landing",landing.TouchdownTime_s,landing.StopTime_s, ...
            landing.GroundRoll_m,"StopOnset", ...
            assumption);
    end
end
regions = eventtable(seconds(starts),EventLabels=phases,EventEnds=seconds(ends));
regions.Distance_m = distances;
regions.Status = states;
regions.Assumption = assumptions;
regions = sortrows(regions);

    function appendRegion(phase,startTime,endTime,distance,eventLabel,assumption)
        eventIndex = find(events.EventLabels == eventLabel);
        if numel(eventIndex) ~= 1 || ~isfinite(startTime) || ~isfinite(endTime) || ...
                ~isfinite(distance) || startTime < flight.Time_s(1) || ...
                endTime > flight.Time_s(end) || endTime <= startTime
            return
        end
        starts(end+1,1) = startTime;
        ends(end+1,1) = endTime;
        phases(end+1,1) = phase;
        distances(end+1,1) = distance;
        states(end+1,1) = events.Status(eventIndex);
        assumptions(end+1,1) = assumption;
    end
end
