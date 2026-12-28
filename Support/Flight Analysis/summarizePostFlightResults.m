function review = summarizePostFlightResults(review)
%SUMMARIZEPOSTFLIGHTRESULTS Build independent statuses, event and check tables.
% The original analysis/record is never rewritten by these display safeguards.
analysis = review.Analysis;
if isfield(analysis,'Mission')
    review=summarizeChallengeResults(review);
    return
end
review.Summary = table(strings(0,1),strings(0,1), ...
    'VariableNames',{'Item','Value'});
review.Events = table(strings(0,1),zeros(0,1),strings(0,1), ...
    'VariableNames',{'Event','Time_s','Status'});
review.Checks = table;
review.ScoreEligible = false;
summary = review.Summary;
summary(end+1,:) = {"Flight status",string(value(analysis,'Status',"Unavailable"))};
summary(end+1,:) = {"Simulation termination",string(value(review.Termination,'Status',"Unknown"))};
summary(end+1,:) = {"Design validation",string(review.Configuration.DesignValidation.OverallStatus)};
summary(end+1,:) = {"Environment",string(review.Configuration.Environment.Name)};
selection = review.Configuration.Competition;
classText = "Not recorded";
if all(isfield(selection,{'Name','Class','Year'}))
    classText = string(selection.Name)+" / "+string(selection.Class)+" / "+string(selection.Year);
end
summary(end+1,:) = {"SAE class / year",classText};
if ~isfield(analysis,'FlightValidation')
    summary(end+1,:) = {"Analysis details",string(value(analysis,'ErrorMessage',"No completed analysis is available."))};
    review.Summary=summary;
    review.Report = makeReport(review);
    return
end
checks = analysis.FlightValidation.RuleChecks;
missing = review.MissingInputs.Input;
groundMissing = any(startsWith(missing,"Ground elevation"));
runwayMissing = any(startsWith(missing,"Recorded runway"));
if groundMissing && ~isempty(checks)
    checks.Status(:) = "NotEvaluated";
    checks.Message(:) = "Ground-relative altitude reference is missing; detected events are provisional.";
elseif runwayMissing && ~isempty(checks)
    mask = contains(checks.RuleID,"LANDING-ZONE") | contains(checks.RuleID,"CIRCUITS");
    checks.Status(mask) = "NotEvaluated";
    checks.Message(mask) = "Runway geometry was not fully recorded; landing/circuit eligibility is not established.";
end
review.Checks=checks;
passed=0; failed=0; awaited=0;
if ~isempty(checks)
    passed=nnz(checks.Status=="Pass");
    failed=nnz(checks.Status=="Fail");
    awaited=nnz(checks.Status=="NotEvaluated");
end
flightStatus="NotEvaluated";
if failed>0
    flightStatus="Fail";
elseif awaited>0
    flightStatus="Incomplete";
elseif passed>0
    flightStatus="Pass";
end
summary(end+1,:) = {"Flight checks",flightStatus};
summary(end+1,:) = {"Passed / failed / not evaluated",sprintf('%d / %d / %d',passed,failed,awaited)};
summary(end+1,:) = {"Recorded duration",sprintf('%.2f s',analysis.Duration_s)};
summary(end+1,:) = {"Maximum altitude AGL",distance(analysis.MaximumAltitudeAGL_m)};
summary(end+1,:) = {"Maximum ground speed",sprintf('%.2f m/s (%.2f ft/s)', ...
    analysis.MaximumGroundSpeed_mps,analysis.MaximumGroundSpeed_mps/0.3048)};
summary(end+1,:) = {"Takeoff ground roll",distance(analysis.Takeoff.GroundRoll_m)};
summary(end+1,:) = {"Landing ground roll",distance(analysis.Landing.GroundRoll_m)};
summary(end+1,:) = {"Detected laps",string(analysis.Laps.Total)};
if runwayMissing
    runwayStatus="NotEvaluated - recorded runway geometry missing";
elseif ~analysis.Landing.StopDetected
    runwayStatus="NotEvaluated - no completed landing stop";
elseif analysis.Landing.RunwayContained
    runwayStatus="Pass";
else
    runwayStatus="Fail";
end
summary(end+1,:) = {"Runway containment",runwayStatus};
if string(analysis.Status)=="Complete" && (runwayMissing || groundMissing)
    summary.Value(summary.Item=="Flight status")="Detected stop; completion eligibility not established";
end
official=analysis.Scoring.Official;
raw=value(official,'RawFlightScore',NaN);
validated=value(official,'ValidatedFlightScore',NaN);
eligible=value(official,'EligibleForScore',false);
scoreMissing = any(startsWith(missing,["Recorded SAE","Recorded empty", ...
    "Recorded class payload","Passing run-start","Recorded simulation termination"])) || groundMissing || runwayMissing;
errors=string(value(review.Termination,'Errors',""));
simulationError=any(strlength(errors)>0) || ...
    contains(string(value(review.Termination,'Status',"")),"error",IgnoreCase=true);
eligible=eligible && ~scoreMissing && ~simulationError && flightStatus=="Pass";
if scoreMissing || simulationError || ~value(official,'Implemented',false)
    validated=NaN;
end
review.ScoreEligible=eligible;
summary(end+1,:)={"SAE raw payload score",number(raw)};
summary(end+1,:)={"SAE validated flight score",number(validated)};
summary(end+1,:)={"SAE score eligible",string(eligible)};
simulator=analysis.Scoring.SimulatorMissionScore;
if any(startsWith(missing,["Recorded empty","Recorded environment"])) || groundMissing || runwayMissing || simulationError
    simulator=NaN;
end
summary(end+1,:)={"Simulator mission score",number(simulator)};
summary(end+1,:)={"Submission readiness","Not assessed here - use Prepare Submission"};
if strlength(official.Message)>0, review.Notes(end+1,1)=official.Message; end
if scoreMissing, review.Notes(end+1,1)="Missing recorded inputs prevent a verified SAE score; raw payload arithmetic is shown separately."; end
if simulationError
    summary.Value(summary.Item=="Flight status")="Simulation error (partial telemetry)";
    review.Notes(end+1,1)="Simulation ended with an error; partial telemetry is not a successful flight.";
end
eventNames=["Sustained liftoff";"First sustained turn";"Touchdown";"Stop onset";"Stop confirmation"];
eventTimes=[analysis.Takeoff.Time_s;analysis.FirstTurn.Time_s; ...
    analysis.Landing.TouchdownTime_s;analysis.Landing.StopTime_s;NaN];
terminalAccepted=false;
if isfield(analysis.Landing,'StopAcceptance')
    acceptance=analysis.Landing.StopAcceptance;
    summary(end+1,:)={"Stop acceptance",acceptance.Reason};
    summary(end+1,:)={"Observed stopped duration",sprintf('%.2f s',acceptance.ObservedDwell_s)};
    if acceptance.UsedTerminalException
        terminalAccepted=true;
        eventNames(end+1)="Stop accepted at mission end";
        eventTimes(end+1)=acceptance.Time_s;
        review.Notes(end+1,1)="Grounded below the stop-speed threshold at the recorded mission end; the one-second dwell was not observed. Runway compliance is assessed separately.";
    end
end
if ~terminalAccepted && isfinite(eventTimes(4)) && ~isempty(review.FlightData)
    target=eventTimes(4)+review.Configuration.AnalysisOptions.MinimumStoppedDuration_s;
    tolerance=10*eps(max(1,max(abs(review.FlightData.Time_s))));
    index=find(review.FlightData.Time_s >= target-tolerance,1);
    if ~isempty(index)
        flight=review.FlightData;
        interval=flight.Time_s>=eventTimes(4) & flight.Time_s<=flight.Time_s(index);
        settings=review.Configuration.AnalysisOptions;
        if all(flight.GroundSpeed_mps(interval)<settings.StopSpeed_mps & ...
                flight.AltitudeAGL_m(interval)<=settings.TouchdownAltitude_m)
            eventTimes(5)=flight.Time_s(index);
        end
    end
end
eventStatus=repmat("Not detected",numel(eventNames),1);
eventStatus(isfinite(eventTimes))="Detected";
if groundMissing, eventStatus(isfinite(eventTimes))="Provisional - ground reference missing"; end
review.Events=table(eventNames,eventTimes,eventStatus, ...
    'VariableNames',{'Event','Time_s','Status'});
review.Summary=summary;
review.Report=makeReport(review);
end

function report=makeReport(review)
lines=["POST-FLIGHT RESULTS";"Source: "+review.Source.Kind; ...
    "File: "+review.Source.File;"Variable: "+review.Source.Variable; ...
    "Run: "+review.Source.RunID;""];
wind = flightEnvironmentSummary(review.Configuration);
lines=[lines;review.Summary.Item+": "+review.Summary.Value;wind(2:end);"";review.Notes];
if ~isempty(review.Events)
    eventText=compose("%.2f s",review.Events.Time_s);
    eventText(~isfinite(review.Events.Time_s))="not detected";
    lines=[lines;"";"EVENTS";review.Events.Event+": "+eventText+" - "+review.Events.Status];
end
for status=["Pass","Fail","NotEvaluated"]
    lines=[lines;"";upper(status)+" CHECKS"]; %#ok<AGROW>
    if isempty(review.Checks), lines(end+1)="None."; continue; end %#ok<AGROW>
    selected=review.Checks(review.Checks.Status==status,:);
    if isempty(selected), lines(end+1)="None."; end %#ok<AGROW>
    for index=1:height(selected)
        row=selected(index,:);
        lines(end+1,1)=row.RuleID+" | "+row.Check+": "+row.Value+" "+row.Unit+ ...
            " | Limit: "+row.Limit+" | "+row.Message; %#ok<AGROW>
    end
end
lines=[lines;"";"MISSING RECORDED INPUTS";review.MissingInputs.Input+" - "+review.MissingInputs.NeededFor];
lines(ismissing(lines))="Unavailable";
report=strjoin(lines,newline);
end
function result=value(data,name,fallback)
result=fallback;
if isstruct(data) && isfield(data,name), result=data.(name); end
end
function text=number(value)
if isfinite(value), text=string(sprintf('%.4g',value)); else, text="Unavailable"; end
end
function text=distance(value)
if isfinite(value)
    text=string(sprintf('%.2f m (%.2f ft)',value,value/0.3048));
else
    text="Unavailable";
end
end
