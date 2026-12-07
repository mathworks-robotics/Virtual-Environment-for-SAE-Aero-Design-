function result=measureChallengeMission(result,flight,options,context)
%MEASURECHALLENGEMISSION Student measurements from an explicit recorded contract.
% No workspace reads, file writes, added signals, private evaluation or physics.
% Turn locations use onset samples, not apex positions. Unspecified equal-radius
% and angular-opposition tolerances remain NaN and diagnostic, never invented.
arguments
    result (1,1) struct
    flight table
    options (1,1) struct
    context (1,1) struct = struct
end
rules=options.Mission;
assert(rules.SchemaVersion==1 && any(rules.Version==["2027.1","2027.2","2027.3"]), ...
    'ChallengeAnalysis:RulesVersion','Unsupported recorded challenge contract.');
t=flight.Time_s; speed=flight.GroundSpeed_mps; altitude=flight.AltitudeAGL_m;
north=flight.North_m; east=flight.East_m;
runway=options.Runway;
geometryKnown=runway.Enabled && all(isfinite([runway.OriginNorth_m runway.OriginEast_m runway.Heading_deg]));
coreKnown=all(isfinite(flight{:,{'North_m','East_m','AltitudeAGL_m','GroundSpeed_mps'}}),'all');
relative=[north-runway.OriginNorth_m east-runway.OriginEast_m];
along=relative*[cosd(runway.Heading_deg);sind(runway.Heading_deg)];
cross=relative*[-sind(runway.Heading_deg);cosd(runway.Heading_deg)];
radius=hypot(relative(:,1),relative(:,2));
path=[0;cumsum(hypot(diff(north),diff(east)))];
liftoff=indexAt(result.Takeoff.Time_s,t);
touchdown=indexAt(result.Landing.TouchdownTime_s,t);
stop=indexAt(result.Landing.StopTime_s,t);
deadline=t(1)+rules.Duration_s;
if isfield(context,'ModelStartTime_s') && isfinite(context.ModelStartTime_s)
    deadline=context.ModelStartTime_s+rules.Duration_s;
end
missionStart=deadline-rules.Duration_s;
if result.MissionComplete, result.MissionTime_s=result.Landing.StopTime_s-missionStart; end
roll=rules.Detection.Roll;
filtered=smoothdata(speed,'movmedian',[roll.MedianWindow_s 0],'SamplePoints',t);
baseline=median(speed(t<=t(1)+roll.MedianWindow_s));
moving=filtered>=roll.MovingSpeed_mps & filtered-baseline>=roll.MinimumIncrease_mps;
[starts,~]=runs(moving,t,roll.Sustain_s);
rollStart=[];
if baseline<=roll.StationarySpeed_mps && ~isempty(starts)
    if ~isempty(liftoff), starts=starts(starts<=liftoff); end
    if ~isempty(starts), rollStart=starts(1); end
end
takeoffDistance=NaN;
if ~isempty(rollStart) && ~isempty(liftoff)
    takeoffDistance=path(liftoff)-path(rollStart);
end
result.Takeoff.RollStartTime_s=at(t,rollStart);
result.Takeoff.GroundRoll_m=takeoffDistance;
result.Takeoff.ClassLimit_m=rules.Takeoff.DistanceLimit_m;
result.Takeoff.WithinClassLimit=isfinite(takeoffDistance) && takeoffDistance<rules.Takeoff.DistanceLimit_m;
result.Takeoff.RegularClassLimit_m=result.Takeoff.ClassLimit_m;
result.Takeoff.WithinRegularClassLimit=result.Takeoff.WithinClassLimit;
% Add reporting-only events. Neither event changes the scored endpoint above.
result.Takeoff.EventsSchemaVersion=1;
result.Takeoff.DistanceToHeight_m=takeoffDistance;
result.Takeoff.HeightThreshold_m=options.TakeoffAltitude_m;
result.Takeoff.HeightCrossingTime_s=at(t,liftoff);
result.Takeoff.ConfirmationDuration_s=options.MinimumAirborneDuration_s;
confirmation=[];
if ~isempty(liftoff)
    confirmation=find(t>=t(liftoff)+options.MinimumAirborneDuration_s- ...
        10*eps(max(1,max(abs(t)))),1);
end
result.Takeoff.ConfirmationTime_s=at(t,confirmation);
zeroCrossing=find(altitude(1:end-1)<=0 & altitude(2:end)>0,1)+1;
result.Takeoff.Liftoff=struct('Detected',~isempty(zeroCrossing), ...
    'Time_s',at(t,zeroCrossing),'AltitudeAGL_m',at(altitude,zeroCrossing), ...
    'DistanceFromLogStart_m',at(path,zeroCrossing),'ThresholdAGL_m',0, ...
    'InformationalOnly',true, ...
    'Method',"First upward crossing of 0 m AGL; not physical wheel-contact evidence");

headingKnown=ismember('Yaw_deg',flight.Properties.VariableNames) && all(isfinite(flight.Yaw_deg));
if headingKnown
    heading=rad2deg(unwrap(deg2rad(flight.Yaw_deg)));
    headingSource="Recorded aircraft yaw";
else
    heading=rad2deg(unwrap(atan2(gradient(east,t),gradient(north,t))));
    headingSource="Ground-track estimate; aircraft yaw missing";
end
turns=detectTurns(t,heading,speed,altitude,liftoff,touchdown,deadline,rules);
turns.RadialDistance_m=nan(height(turns),1);
turns.AlongRunway_m=nan(height(turns),1);
turns.North_m=nan(height(turns),1); turns.East_m=nan(height(turns),1);
turns.DistanceMargin_m=nan(height(turns),1);
turns.HeadingError_deg=abs(abs(turns.HeadingChange_deg)-rules.Circuit.TurnAngle_deg);
turns.HeadingTolerance_deg=repmat(rules.Circuit.HeadingTolerance_deg,height(turns),1);
turns.Role=repmat("Additional turn (not scored)",height(turns),1);
turns.DistanceStatus=repmat("NotEvaluated",height(turns),1);
turns.HeadingStatus=repmat("NotEvaluated",height(turns),1);
for k=1:height(turns)
    index=indexAt(turns.StartTime_s(k),t);
    turns.RadialDistance_m(k)=at(radius,index);
    turns.AlongRunway_m(k)=at(along,index);
    turns.North_m(k)=at(north,index); turns.East_m(k)=at(east,index);
    turns.DistanceMargin_m(k)=turns.RadialDistance_m(k)-rules.Circuit.TurnDistanceMin_m;
    if geometryKnown, turns.DistanceStatus(k)=passFail(turns.DistanceMargin_m(k)>=0); end
    if headingKnown, turns.HeadingStatus(k)=passFail(turns.Complete(k) && turns.HeadingError_deg(k)<=rules.Circuit.HeadingTolerance_deg); end
    if k<=2, turns.Role(k)="Primary turn "+k; end
end
result.FirstTurn.Detected=~isempty(turns);
result.FirstTurn.Time_s=NaN; result.FirstTurn.DistanceFromStart_m=NaN;
result.FirstTurn.HeadingChange_deg=NaN;
if ~isempty(turns)
    result.FirstTurn.Time_s=turns.StartTime_s(1);
    result.FirstTurn.DistanceFromStart_m=turns.RadialDistance_m(1);
    result.FirstTurn.HeadingChange_deg=turns.HeadingChange_deg(1);
end
result.FirstTurn.DetectionThreshold_deg=rules.Detection.Turn.MinimumChange_deg;
climb=[];
if ~isempty(liftoff)
    climb=find(t>=t(liftoff) & altitude>=rules.Circuit.CruiseAltitudeAGL_m & t<=deadline,1);
end
returnIndex=[];
sameDirection=false; oppositeSides=false;
pair=struct('RadialDifference_m',NaN,'AngularOpposition_deg',NaN, ...
    'Separation_m',NaN,'ReferenceSeparation_m',2*rules.Circuit.TurnDistanceMin_m, ...
    'EqualRadiusTolerance_m',NaN,'OppositionTolerance_deg',NaN, ...
    'SeparationTolerance_m',NaN,'Status',"Diagnostic only - no rule tolerance specified");
if height(turns)>=2
    sameDirection=sign(turns.HeadingChange_deg(1))==sign(turns.HeadingChange_deg(2));
    oppositeSides=turns.AlongRunway_m(1)>0 && turns.AlongRunway_m(2)<0;
    pair.RadialDifference_m=abs(diff(turns.RadialDistance_m(1:2)));
    vectors=[turns.North_m(1:2)-runway.OriginNorth_m turns.East_m(1:2)-runway.OriginEast_m];
    pair.AngularOpposition_deg=abs(atan2d(det(vectors),dot(vectors(1,:),vectors(2,:))));
    pair.Separation_m=hypot(diff(turns.North_m(1:2)),diff(turns.East_m(1:2)));
    after=turns.EndTime_s(2);
    crossing=[false;along(1:end-1)<0 & along(2:end)>=0];
    aligned=abs(wrap(heading-runway.Heading_deg))<=rules.Circuit.HeadingTolerance_deg;
    returnIndex=find(crossing & aligned & t>=after & t<=deadline & altitude>=options.TakeoffAltitude_m,1);
end
bandKnown=~isempty(climb) && coreKnown;
bandOK=false; bandMin=NaN; bandMax=NaN;
if bandKnown
    bandEnd=returnIndex;
    if isempty(bandEnd)
        bandEnd=find(t<=deadline,1,'last');
        if ~isempty(touchdown), bandEnd=min(bandEnd,touchdown); end
    end
    interval=climb:bandEnd;
    if isempty(interval)
        % A touchdown followed by a later climb has no pre-touchdown circuit
        % interval. Preserve unavailable measurements instead of indexing []
        % into a scalar condition or awarding credit for an empty interval.
        bandKnown=false;
    else
        bandMin=min(altitude(interval)); bandMax=max(altitude(interval));
        bandOK=bandMin>=rules.Circuit.CruiseBandAGL_m(1) && bandMax<=rules.Circuit.CruiseBandAGL_m(2);
    end
end

rolloutContained=false; landingDistance=NaN; landingHeightOK=false;
touchdownSpeed=at(speed,touchdown); rolloutTime=NaN; crossMax=NaN; endClearance=NaN;
if ~isempty(touchdown) && ~isempty(stop) && stop>=touchdown
    stationStart=0;
    if isfield(runway,'StartAlong_m'), stationStart=runway.StartAlong_m; end
    acceptance=indexAt(result.Landing.StopAcceptance.Time_s,t);
    if isempty(acceptance), acceptance=stop; end
    checkInterval=touchdown:acceptance;
    rolloutContained=geometryKnown && all(along(checkInterval)>=stationStart & ...
        along(checkInterval)<=stationStart+runway.Length_m & abs(cross(checkInterval))<=runway.HalfWidth_m);
    landingDistance=abs(along(stop)-along(touchdown));
    landingHeightOK=all(altitude(checkInterval)<rules.Landing.AltitudeAGLMax_m);
    rolloutTime=t(stop)-t(touchdown); crossMax=max(abs(cross(checkInterval)));
    endClearance=min([along(checkInterval)-stationStart;stationStart+runway.Length_m-along(checkInterval)]);
    result.Landing.HorizontalPathLength_m=path(stop)-path(touchdown);
    result.Landing.GroundRoll_m=landingDistance;
end
result.Landing.RunwayContained=rolloutContained;
result.Landing.Diagnostics=struct('TouchdownSpeed_mps',touchdownSpeed, ...
    'MaximumCrossTrack_m',crossMax,'RolloutTime_s',rolloutTime, ...
    'AlongRunwayDistance_m',landingDistance,'DistanceMargin_m',rules.Landing.DistanceLimit_m-landingDistance, ...
    'ContactSource',"Altitude-inferred contact; not a logged tyre-contact signal");
if result.Landing.StopDetected && geometryKnown && ~rolloutContained
    result.Status="Landing outside runway";
elseif result.Landing.StopDetected && ~geometryKnown
    result.Status="Landed; runway geometry unavailable";
    result.Landing.RunwayStopMargin_m=NaN;
end

checks=table(strings(0,1),strings(0,1),zeros(0,1),strings(0,1),zeros(0,1), ...
    strings(0,1),zeros(0,1),strings(0,1),strings(0,1), ...
    'VariableNames',{'ID','Measurement','Value','Unit','Limit','Operator','Margin','Status','Evidence'});
addCheck("TAKEOFF",compose("Takeoff distance to %g m AGL",options.TakeoffAltitude_m), ...
    takeoffDistance,"m",rules.Takeoff.DistanceLimit_m,"<", ...
    ~isempty(liftoff) && ~isempty(rollStart), ...
    "Roll start to first qualifying height crossing; confirmation dwell is not added to distance");
for k=1:2
    distance=NaN; errorAngle=NaN; completed=false;
    if height(turns)>=k
        distance=turns.RadialDistance_m(k); errorAngle=turns.HeadingError_deg(k); completed=turns.Complete(k);
    end
    addCheck("TURN"+k+"-RADIUS","Turn "+k+" radial distance",distance,"m",rules.Circuit.TurnDistanceMin_m,">=",geometryKnown,"Runway-start origin to turn-onset sample");
    addCheck("TURN"+k+"-HEADING","Turn "+k+" heading error",errorAngle,"deg",rules.Circuit.HeadingTolerance_deg,"<=",headingKnown && completed,headingSource);
end
addCheck("CIRCUIT-MIN-ALT","Circuit minimum altitude",bandMin,"m",rules.Circuit.CruiseBandAGL_m(1),">=",bandKnown,"From first reaching cruise altitude through origin-plane return");
addCheck("CIRCUIT-MAX-ALT","Circuit maximum altitude",bandMax,"m",rules.Circuit.CruiseBandAGL_m(2),"<=",bandKnown,"From first reaching cruise altitude through origin-plane return");
addCheck("LANDING-DISTANCE","Touchdown-to-stop distance along runway",landingDistance,"m",rules.Landing.DistanceLimit_m,"<",geometryKnown,"Absolute along-runway station difference, not distance from origin");
addCheck("LANDING-RUNWAY","Continuous runway containment",double(rolloutContained),"logical",1,"==",geometryKnown && ~isempty(stop),"All samples from touchdown through stop acceptance");
addCheck("LANDING-LATERAL-CLEARANCE","Minimum rollout side-edge clearance",runway.HalfWidth_m-crossMax,"m",0,">=",geometryKnown,"Half-width minus maximum absolute cross-track during rollout");
addCheck("LANDING-END-CLEARANCE","Minimum rollout runway-end clearance",endClearance,"m",0,">=",geometryKnown,"Smallest distance to either runway end throughout rollout");
addCheck("LANDING-HEIGHT","Grounded rollout below landing altitude limit",double(landingHeightOK),"logical",1,"==",coreKnown && ~isempty(stop),"All rollout samples below 0.5 m AGL; contact remains altitude-inferred");
addCheck("TURN-DIRECTION","Two turns in the same direction",double(sameDirection),"logical",1,"==",headingKnown && height(turns)>=2,"Sign of unwrapped aircraft heading change");
addCheck("TURN-SIDES","First outbound; second on opposite runway side",double(oppositeSides),"logical",1,"==",geometryKnown && height(turns)>=2,"Signed along-runway coordinate of both turn onsets");
addCheck("RETURN","Aligned forward crossing of origin plane",double(~isempty(returnIndex)),"logical",1,"==",geometryKnown && headingKnown,"After second turn, takeoff direction, runway heading +/-10 deg");
addCheck("MISSION-TIME","Stop onset elapsed time",result.MissionTime_s,"s",rules.Duration_s,"<=",result.MissionComplete,"Stop onset differs from dwell confirmation / terminal acceptance");

takeoffPass=coreKnown && checkPass("TAKEOFF") && result.Takeoff.Time_s+rules.Takeoff.Sustain_s<=deadline;
firstValid=false; secondValid=false;
if height(turns)>=1
    firstValid=checkPass("TURN1-RADIUS") && checkPass("TURN1-HEADING") && turns.AlongRunway_m(1)>0 && ...
        ~isempty(climb) && t(climb)<=turns.StartTime_s(1);
end
if height(turns)>=2
    secondValid=firstValid && checkPass("TURN2-RADIUS") && checkPass("TURN2-HEADING") && sameDirection && oppositeSides;
end
% A later attempt never substitutes for the first two detected turns.
% Assess altitude through each completed stage. A later failed/incomplete step
% must not erase points already earned by an earlier valid circuit stage.
firstPass=firstValid && bandThrough(turns.EndTime_s(1));
secondPass=secondValid && firstPass && bandThrough(turns.EndTime_s(2));
returnPass=secondPass && ~isempty(returnIndex) && headingKnown && bandOK;
landingPass=coreKnown && result.MissionComplete && checkPass("LANDING-DISTANCE") && rolloutContained && ...
    landingHeightOK && checkPass("MISSION-TIME") && result.Landing.StopAcceptance.Time_s<=deadline;
stagePass=[takeoffPass;firstPass;secondPass;returnPass;landingPass];
stages=table(["Takeoff";"First turn";"Second turn";"Return";"Landing"], ...
    [rules.Points.Takeoff;rules.Points.FirstTurn;rules.Points.SecondTurn;rules.Points.Return;rules.Points.Landing].*double(stagePass), ...
    [rules.Points.Takeoff;rules.Points.FirstTurn;rules.Points.SecondTurn;rules.Points.Return;rules.Points.Landing],stagePass, ...
    'VariableNames',{'Stage','Points','Maximum','Passed'});
missing=strings(0,1);
if ~geometryKnown, missing(end+1)="Recorded runway origin, heading and bounds"; end
if ~headingKnown, missing(end+1)="Recorded aircraft yaw for heading compliance"; end
if ~coreKnown, missing(end+1)="Finite recorded position, ground speed and altitude samples"; end
terminationKnown=isfield(context,'Termination') && isfield(context.Termination,'Status') && ...
    string(context.Termination.Status)=="ReachedStopTime";
terminationError=isfield(context,'Termination') && isfield(context.Termination,'Errors') && ...
    any(ismissing(string(context.Termination.Errors)) | strlength(string(context.Termination.Errors))>0,'all');
timingKnown=isfield(context,'ModelStartTime_s') && isfinite(context.ModelStartTime_s);
fullDuration=timingKnown && all(abs([t(1)-missionStart,t(end)-deadline])<=10*eps(max(1,max(abs(t)))));
if rules.Version=="2027.3"
    % Eligibility is independent of completed stages. Never infer a clean
    % manual stop from an unknown/error status or from flight duration alone.
    assert(isfield(rules,'Recording') && rules.Recording.DurationMode=="Maximum" && ...
        rules.Recording.AllowIncompleteMission, ...
        'ChallengeAnalysis:RecordingPolicy','Missing or unsupported recording policy.');
    terminationKnown=isfield(context,'Termination') && isfield(context.Termination,'Status') && ...
        isscalar(string(context.Termination.Status)) && ...
        any(string(context.Termination.Status)==rules.Recording.AcceptedTerminationStatuses);
    tolerance=10*eps(max([1;abs(t);abs(missionStart)]));
    timeAccepted=timingKnown && abs(t(1)-missionStart)<=tolerance && ...
        t(end)>missionStart && t(end)<=deadline+tolerance;
    if ~terminationKnown, missing(end+1)="Recorded normal completion or explicit manual Stop command"; end
    if ~timeAccepted, missing(end+1)="Recording from model start within the 240-second maximum"; end
else
    % Historical contracts retain their original full-duration requirement.
    if ~terminationKnown, missing(end+1)="Recorded normal simulation termination"; end
    if ~fullDuration, missing(end+1)="Complete 240-second mission recording"; end
end
if terminationError, missing(end+1)="Error-free simulation termination"; end
eligible=isempty(missing) && ~terminationError;
measurementStatus="Pass";
if any(checks.Status=="Fail") || any(~stagePass), measurementStatus="Fail"; end
if ~isempty(missing), measurementStatus="Incomplete"; end
result.Mission=struct('SchemaVersion',1,'Rules',rules,'HeadingSource',headingSource, ...
    'Turns',turns,'TurnGeometry',pair,'Checks',checks,'Stages',stages, ...
    'MeasuredPoints',sum(stages.Points),'MaximumPoints',rules.Points.Maximum, ...
    'RecordingEligible',eligible,'MissingInputs',missing,'Status',measurementStatus, ...
    'ReturnTime_s',at(t,returnIndex),'ClimbCompleteTime_s',at(t,climb));
if rules.Version=="2027.3"
    result.Mission.Recording=struct('Elapsed_s',t(end)-missionStart, ...
        'MaximumDuration_s',rules.Duration_s,'EndedEarly',t(end)<deadline-tolerance, ...
        'TimeAccepted',timeAccepted,'TerminationAccepted',terminationKnown && ~terminationError, ...
        'FullMissionPassed',all(stagePass));
end
result.FlightValidation=struct('OverallStatus',measurementStatus,'RuleChecks',checks);
result.Scoring=struct('Challenge',struct('MeasuredPoints',sum(stages.Points), ...
    'MaximumPoints',rules.Points.Maximum,'RecordingEligible',eligible));
result.Phases=phaseSummary(flight, [at(t,rollStart),at(t,liftoff),at(t,climb), ...
    at(t,returnIndex),at(t,touchdown),at(t,stop)]);
result.Laps.Total=double(returnPass); result.Laps.Airborne=double(returnPass && ~landingPass);
result.Laps.Landing=double(returnPass && landingPass);
result.Laps.Events=result.Laps.Events([],:);
if ~isempty(returnIndex)
    result.Laps.Events(1,:)={1,"Challenge circuit",at(t,liftoff),at(t,returnIndex),at(t,returnIndex),returnPass};
end

    function yes=bandThrough(endTime)
        yes=false;
        if isempty(climb) || ~isfinite(endTime) || t(climb)>endTime, return; end
        interval=t>=t(climb) & t<=endTime;
        yes=coreKnown && all(altitude(interval)>=rules.Circuit.CruiseBandAGL_m(1) & ...
            altitude(interval)<=rules.Circuit.CruiseBandAGL_m(2));
    end
    function addCheck(id,label,value,unit,limit,operator,known,evidence)
        margin=NaN; state="NotEvaluated";
        if known && isfinite(value)
            switch operator
                case "<", margin=limit-value; passed=value<limit;
                case "<=", margin=limit-value; passed=value<=limit;
                case ">=", margin=value-limit; passed=value>=limit;
                otherwise, passed=value==limit; % Logical conditions have no numerical clearance.
            end
            state=passFail(passed);
        end
        checks(end+1,:)={id,label,value,unit,limit,operator,margin,state,evidence};
    end
    function yes=checkPass(id)
        yes=any(checks.ID==id & checks.Status=="Pass");
    end
end

function turns=detectTurns(t,heading,speed,altitude,liftoff,touchdown,deadline,rules)
turns=table(zeros(0,1),zeros(0,1),zeros(0,1),false(0,1), ...
    'VariableNames',{'StartTime_s','EndTime_s','HeadingChange_deg','Complete'});
if isempty(liftoff), return; end
settings=rules.Detection.Turn; rate=gradient(heading,t);
last=find(t<=deadline,1,'last');
if ~isempty(touchdown), last=min(last,touchdown-1); end
active=false; onset=0; direction=0; exitStart=0; candidate=0;
k=liftoff;
while k<=last
    valid=speed(k)>=settings.MinimumSpeed_mps && altitude(k)>=rules.Takeoff.AltitudeAGL_m;
    if ~active
        if valid && abs(rate(k))>=settings.EntryRate_degps
            if candidate==0 || sign(rate(k))~=direction, candidate=k; direction=sign(rate(k)); end
            if t(k)-t(candidate)>=settings.Sustain_s-10*eps(max(1,t(k)))
                onset=candidate; active=true; exitStart=0;
            end
        else, candidate=0;
        end
    else
        exiting=~valid || direction*rate(k)<=settings.ExitRate_degps;
        if exiting
            if exitStart==0, exitStart=k; end
            if t(k)-t(exitStart)>=settings.Sustain_s-10*eps(max(1,t(k)))
                addTurn(onset,exitStart,true); active=false; candidate=0;
                % Reprocess the exit interval so an immediate reversing turn
                % is not lost while the previous turn's exit dwell confirms.
                k=exitStart;
                continue
            end
        else, exitStart=0;
        end
    end
    k=k+1;
end
if active, addTurn(onset,last,false); end
    function addTurn(first,final,complete)
        change=heading(final)-heading(first);
        if abs(change)>=settings.MinimumChange_deg
            turns(end+1,:)={t(first),t(final),change,complete};
        end
    end
end
function phases=phaseSummary(flight,events)
labels=["Takeoff to height";"Climb";"Circuit";"Approach";"Landing roll"];
phases=table(labels,events(1:5)',events(2:6)',nan(5,1),nan(5,1),nan(5,1),nan(5,1), ...
    'VariableNames',{'Phase','StartTime_s','EndTime_s','Duration_s','MeanGroundSpeed_mps','MinAltitudeAGL_m','MaxAltitudeAGL_m'});
for k=1:5
    if ~all(isfinite(events(k:k+1))) || events(k+1)<events(k), continue; end
    interval=flight.Time_s>=events(k) & flight.Time_s<=events(k+1);
    phases.Duration_s(k)=events(k+1)-events(k);
    if phases.Duration_s(k)>0
        phases.MeanGroundSpeed_mps(k)=trapz(flight.Time_s(interval),flight.GroundSpeed_mps(interval))/phases.Duration_s(k);
    end
    phases.MinAltitudeAGL_m(k)=min(flight.AltitudeAGL_m(interval));
    phases.MaxAltitudeAGL_m(k)=max(flight.AltitudeAGL_m(interval));
end
end
function [starts,ends]=runs(condition,time,dwell)
edges=diff([false;condition(:);false]); starts=find(edges==1); ends=find(edges==-1)-1;
keep=time(ends)-time(starts)>=dwell-10*eps(max(1,max(abs(time)))); starts=starts(keep); ends=ends(keep);
end
function index=indexAt(value,time)
index=find(time==value,1);
end
function value=at(data,index)
value=NaN; if ~isempty(index), value=data(index); end
end
function value=wrap(value)
value=mod(value+180,360)-180;
end
function value=passFail(yes)
value="Fail"; if yes, value="Pass"; end
end
