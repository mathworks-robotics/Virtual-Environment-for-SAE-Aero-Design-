function review=summarizeChallengeResults(review)
%SUMMARIZECHALLENGERESULTS Review adapter; historical analysis stays immutable.
analysis=review.Analysis; mission=analysis.Mission;
for k=1:numel(mission.MissingInputs)
    if ~any(review.MissingInputs.Input==mission.MissingInputs(k))
        review.MissingInputs(end+1,:)={mission.MissingInputs(k),"Challenge mission measurement / recording eligibility"};
    end
end
review.Checks=mission.Checks;
review.Phases=analysis.Phases;
review.Turns=mission.Turns;
review.ScoreEligible=mission.RecordingEligible && ...
    string(review.Configuration.DesignValidation.OverallStatus)=="Pass";
review.Summary=table(["Flight status";"Mission measurement status";"Design validation";"Environment"; ...
    "Measured stage points";"Recording eligible";"Submission readiness"], ...
    [string(analysis.Status);mission.Status;string(review.Configuration.DesignValidation.OverallStatus); ...
    string(review.Configuration.Environment.Name);mission.MeasuredPoints+" / "+mission.MaximumPoints; ...
    string(mission.RecordingEligible);"Not assessed here - use Prepare Submission"], ...
    'VariableNames',{'Item','Value'});
threshold=mission.Rules.Takeoff.AltitudeAGL_m;
if isfield(analysis.Takeoff,'HeightThreshold_m'), threshold=analysis.Takeoff.HeightThreshold_m; end
review.Summary(end+1,:)={compose("Takeoff distance to %g m AGL",threshold), ...
    compose("%.3f m",analysis.Takeoff.GroundRoll_m)};
names=["Takeoff-roll start";"Takeoff height crossing (scored endpoint)";"Climb complete";"Origin-plane return";"Touchdown";"Stop onset"];
times=[analysis.Takeoff.RollStartTime_s;analysis.Takeoff.Time_s;mission.ClimbCompleteTime_s; ...
    mission.ReturnTime_s;analysis.Landing.TouchdownTime_s;analysis.Landing.StopTime_s];
if isfield(analysis.Takeoff,'EventsSchemaVersion')
    names=[names;"Liftoff > 0 m AGL (informational only)";"Takeoff confirmation complete"];
    times=[times;analysis.Takeoff.Liftoff.Time_s;analysis.Takeoff.ConfirmationTime_s];
end
for k=1:height(mission.Turns)
    names=[names;"Turn "+k+" start";"Turn "+k+" end"]; %#ok<AGROW>
    times=[times;mission.Turns.StartTime_s(k);mission.Turns.EndTime_s(k)]; %#ok<AGROW>
end
acceptance=analysis.Landing.StopAcceptance;
if acceptance.UsedTerminalException
    names(end+1,1)="Stop accepted at mission end"; times(end+1,1)=acceptance.Time_s;
else
    names(end+1,1)="Stop confirmation"; times(end+1,1)=acceptance.ConfirmationTime_s;
end
status=repmat("Not detected",numel(times),1); status(isfinite(times))="Detected";
review.Events=table(names,times,status,'VariableNames',{'Event','Time_s','Status'});
if any(startsWith(review.MissingInputs.Input,"Ground elevation"))
    review.Checks.Status(:)="NotEvaluated";
    review.Events.Status(isfinite(times))="Provisional - ground reference missing";
    review.ScoreEligible=false;
    analysis.Mission.Checks=review.Checks;
    analysis.Mission.RecordingEligible=false;
    analysis.Mission.Status="Incomplete";
    analysis.Mission.MissingInputs(end+1)="Ground elevation for non-provisional measurements";
end
review.Report=formatFlightReport(review);
end
