function tests=testStudentMissionMeasurements
% Synthetic detector fixtures only; never saved as submission flight evidence.
tests=functiontests(localfunctions);
end

function testNominalBothDirectionsAndClasses(testCase)
for className=["Regular","Micro","Advanced"]
    for direction=[-1 1]
        [data,settings,context]=fixture(className);
        data.Yaw_deg=direction*data.Yaw_deg; data.East_m=direction*data.East_m;
        result=analyzeFlightData(data,settings,context);
        verifyEqual(testCase,result.Mission.MeasuredPoints,25);
        verifyEqual(testCase,height(result.Mission.Turns),2);
        verifyTrue(testCase,result.Mission.RecordingEligible);
        verifyEqual(testCase,result.Laps.Total,1);
        verifyEqual(testCase,height(result.Laps.Events),1);
        verifyLessThan(testCase,result.Landing.GroundRoll_m,21);
        verifyEqual(testCase,result.Mission.Turns.HeadingChange_deg,180*direction*ones(2,1),'AbsTol',1e-9);
    end
end
end

function testDelayedRollAndRejectedNoise(testCase)
[data,settings,context]=fixture;
data.GroundSpeed_mps(data.Time_s<2)=0.04*sin(data.Time_s(data.Time_s<2)*20).^2;
result=analyzeFlightData(data,settings,context);
verifyGreaterThanOrEqual(testCase,result.Takeoff.RollStartTime_s,2);
verifyLessThan(testCase,result.Takeoff.RollStartTime_s,2.4);
verifyLessThan(testCase,result.Takeoff.GroundRoll_m,9);
end

function testInsufficientLiftoffDwellAndNoTakeoff(testCase)
[data,settings,context]=fixture;
data.AltitudeAGL_m(:)=0;
data.AltitudeAGL_m(data.Time_s>=4 & data.Time_s<=4.2)=0.6;
result=analyzeFlightData(data,settings,context);
verifyFalse(testCase,result.Takeoff.Detected);
verifyFalse(testCase,result.Landing.StopDetected);
verifyEqual(testCase,result.Mission.MeasuredPoints,0);
verifyEmpty(testCase,result.Mission.Turns);
end

function testRadialBoundaryAndWrongSecondSide(testCase)
[data,settings,context]=fixture;
reference=analyzeFlightData(data,settings,context);
for delta=[-0.001 0 0.001]
    trial=data; onset=trial.Time_s==reference.Mission.Turns.StartTime_s(1);
    trial.North_m(onset)=settings.Mission.Circuit.TurnDistanceMin_m+delta;
    trial.East_m(onset)=0;
    result=analyzeFlightData(trial,settings,context);
    verifyEqual(testCase,result.Mission.Turns.DistanceStatus(1)=="Pass",delta>=0);
end
data.North_m(data.Time_s>=60 & data.Time_s<=70)=abs(data.North_m(data.Time_s>=60 & data.Time_s<=70));
result=analyzeFlightData(data,settings,context);
verifyEqual(testCase,check(result,"TURN-SIDES"),"Fail");
verifyEqual(testCase,result.Mission.Stages.Points(2:4),[5;0;0]);
end

function testHeadingToleranceAndMissingYaw(testCase)
[data,settings,context]=fixture;
for turnAngle=[170 190 169 191]
    trial=data; trial.Yaw_deg=trial.Yaw_deg*turnAngle/180;
    result=analyzeFlightData(trial,settings,context);
    verifyEqual(testCase,result.Mission.Turns.HeadingStatus(1)=="Pass",ismember(turnAngle,[170 190]));
end
data.Yaw_deg=[];
result=analyzeFlightData(data,settings,context);
verifyEqual(testCase,check(result,"TURN1-HEADING"),"NotEvaluated");
verifyFalse(testCase,result.Mission.RecordingEligible);
end

function testIncompleteLaterStagePreservesFirstTurn(testCase)
[data,settings,context]=fixture;
data=data(data.Time_s<=50,:);
context.Termination.Status="StopCommand";
result=analyzeFlightData(data,settings,context);
verifyEqual(testCase,result.Mission.Stages.Points(2:4),[5;0;0]);
verifyTrue(testCase,result.Mission.RecordingEligible);
% Historical snapshots do not acquire the new duration policy.
settings.Mission.Version="2027.2";
settings.Mission=rmfield(settings.Mission,{'Recording','AmendmentSource'});
result=analyzeFlightData(data,settings,context);
verifyFalse(testCase,result.Mission.RecordingEligible);
end

function testAltitudeBandAppliesThroughEachStage(testCase)
[data,settings,context]=fixture;
data.AltitudeAGL_m(data.Time_s>=40 & data.Time_s<=41)=36;
result=analyzeFlightData(data,settings,context);
verifyEqual(testCase,result.Mission.Stages.Points(2:4),[5;0;0]);
verifyEqual(testCase,check(result,"CIRCUIT-MAX-ALT"),"Fail");
end

function testAllTurnsAndNoReplacementAttempt(testCase)
[data,settings,context]=fixture;
% Additional reversing 20-degree maneuver before the planned circuit.
data.Yaw_deg=data.Yaw_deg+interp1([0 10 12 14 16 240],[0 0 20 20 0 0],data.Time_s);
result=analyzeFlightData(data,settings,context);
verifyEqual(testCase,height(result.Mission.Turns),4);
verifyEqual(testCase,result.Mission.Stages.Points(2:4),[0;0;0]);
verifyTrue(testCase,all(result.Mission.Turns.Role(3:4)=="Additional turn (not scored)"));
end

function testImmediateReversingTurnNotLost(testCase)
[data,settings,context]=fixture;
data.Yaw_deg=interp1([0 20 30 40 240],[0 0 180 0 0],data.Time_s);
result=analyzeFlightData(data,settings,context);
verifyEqual(testCase,height(result.Mission.Turns),2);
verifyEqual(testCase,sign(result.Mission.Turns.HeadingChange_deg),[1;-1]);
verifyLessThan(testCase,result.Mission.Turns.StartTime_s(2),30.2);
verifyEqual(testCase,check(result,"TURN-DIRECTION"),"Fail");
end

function testRunwayExitNotHiddenByValidEndpoints(testCase)
[data,settings,context]=fixture;
data.East_m(data.Time_s>91 & data.Time_s<92)=settings.Runway.HalfWidth_m+1;
result=analyzeFlightData(data,settings,context);
verifyTrue(testCase,result.Landing.TouchdownOnRunway);
verifyTrue(testCase,result.Landing.StopOnRunway);
verifyFalse(testCase,result.Landing.RunwayContained);
verifyEqual(testCase,result.Mission.Checks.Margin(result.Mission.Checks.ID=="LANDING-LATERAL-CLEARANCE"),-1,'AbsTol',1e-12);
verifyEqual(testCase,result.Mission.Stages.Points(5),0);
end

function testLandingRelativeDistanceAndStrictLimit(testCase)
[data,settings,context]=fixture("Micro");
% Shift landing only far down the physical runway: touchdown station itself
% is not the distance limit, whereas touchdown-to-stop displacement is.
data.North_m(data.Time_s>=89)=data.North_m(data.Time_s>=89)+70;
reference=analyzeFlightData(data,settings,context);
verifyGreaterThan(testCase,reference.Landing.TouchdownAlongRunway_m,60.96);
verifyEqual(testCase,check(reference,"LANDING-DISTANCE"),"Pass");
for delta=[-0.001 0 0.001]
    trial=data;
    trial.North_m(trial.Time_s>=reference.Landing.StopTime_s)= ...
        reference.Landing.TouchdownAlongRunway_m+settings.Mission.Landing.DistanceLimit_m+delta;
    result=analyzeFlightData(trial,settings,context);
    verifyEqual(testCase,check(result,"LANDING-DISTANCE")=="Pass",delta<0);
end
end

function testTerminalStopAndErrorEligibility(testCase)
[data,settings,context]=fixture;
data.GroundSpeed_mps(data.Time_s>=95)=0.1;
data.GroundSpeed_mps(end)=0.04;
result=analyzeFlightData(data,settings,context);
verifyTrue(testCase,result.Landing.StopAcceptance.UsedTerminalException);
verifyEqual(testCase,result.Mission.Stages.Points(5),5);
for kind=["Error","Truncated","Unknown"]
    trial=data; trialContext=context;
    if kind=="Error", trialContext.Termination.Errors="simulation failed"; end
    if kind=="Unknown", trialContext.Termination.Status="Unknown"; end
    if kind=="Truncated", trial=trial(2:end,:); end
    result=analyzeFlightData(trial,settings,trialContext);
    verifyFalse(testCase,result.Landing.StopDetected);
    verifyFalse(testCase,result.Mission.RecordingEligible);
end
end

function testUnspecifiedGeometryTolerancesStayDiagnostic(testCase)
[data,settings,context]=fixture;
result=analyzeFlightData(data,settings,context);
verifyTrue(testCase,isnan(result.Mission.TurnGeometry.OppositionTolerance_deg));
verifyTrue(testCase,isnan(result.Mission.TurnGeometry.EqualRadiusTolerance_m));
verifyGreaterThan(testCase,result.Mission.TurnGeometry.Separation_m,250);
verifyTrue(testCase,contains(result.Mission.TurnGeometry.Status,"Diagnostic"));
end

function testMissingRunwayIsNotReportedAsOutside(testCase)
[data,settings,context]=fixture;
settings.Runway.OriginNorth_m=NaN;
result=analyzeFlightData(data,settings,context);
verifyEqual(testCase,result.Status,"Landed; runway geometry unavailable");
verifyEqual(testCase,check(result,"LANDING-RUNWAY"),"NotEvaluated");
verifyFalse(testCase,result.Mission.RecordingEligible);
end

function testReportAndSnapshotCompatibility(testCase)
[data,settings,context]=fixture;
meta=struct('RunID',"UnitFixture",'AnalysisOptions',settings, ...
    'Model',struct('StartTime',"0"),'Aircraft',struct,'Competition',settings.Competition, ...
    'Environment',struct('Name',"Unit fixture",'Multiplier',1,'Location',struct('Elevation_MSL_m',0)), ...
    'DesignValidation',struct('OverallStatus',"Pass"));
record=buildFlightRecord(data,meta,context.Termination);
verifyNotEqual(testCase,record.Analysis.Status,"Analysis error");
review=readPostFlightResults(record);
verifyEqual(testCase,review.OriginalRecord,record);
verifyTrue(testCase,contains(review.Report,"Margin"));
verifyTrue(testCase,contains(review.Report,"LANDING  Touchdown"));
verifyTrue(testCase,startsWith(review.Report,"FLIGHT REPORT | Rules"));
verifyTrue(testCase,contains(review.Report,"CHECKS (flight order)"));
verifyTrue(testCase,contains(review.Report,"CHECK BASIS"));
verifyTrue(testCase,contains(review.Report,"m / ft"));
verifyTrue(testCase,contains(review.Report,"Unit fixture"));
verifyFalse(testCase,contains(review.Report,"616.68")); % Template example is not data.
before=listFlightRuns;
output=evalc('selected=reviewSelectedFlights(record,AssignToBaseWorkspace=false);');
verifyEqual(testCase,selected{1}.OriginalRecord,record);
verifyTrue(testCase,contains(output,"FLIGHT REPORT"));
verifyEqual(testCase,listFlightRuns,before);
verifyEqual(testCase,height(review.Turns),2);
[events,regions]=saeFlightAnnotations(review);
verifyTrue(testCase,all(ismember(["RollStart","Turn1Start","Turn2Start","Return"],events.EventLabels)));
verifyGreaterThanOrEqual(testCase,seconds(regions.Properties.RowTimes(regions.EventLabels=="Takeoff")),2);
figureHandle=plotPostFlightResults(review,Visible="off");
testCase.addTeardown(@()close(figureHandle));
verifyEqual(testCase,numel(findall(figureHandle,'Type','axes')),4);
report=formatFlightAnalysisReport(record.Analysis);
verifyTrue(testCase,contains(report,"25 / 25"));
legacy=rmfield(settings,'Mission');
legacyResult=analyzeFlightData(data,legacy,context);
verifyFalse(testCase,isfield(legacyResult,'Mission'));
end

function testReportKeepsFailuresAndMissingEvidence(testCase)
[data,settings,context]=fixture("Micro");
data.Yaw_deg=[];
meta=struct('RunID',"UnitMissingYaw",'AnalysisOptions',settings, ...
    'Model',struct('StartTime',"0"),'Aircraft',struct,'Competition',settings.Competition, ...
    'Environment',struct('Name',"Missing-yaw fixture",'Multiplier',1,'Location',struct('Elevation_MSL_m',0)), ...
    'DesignValidation',struct('OverallStatus',"Fail"));
record=buildFlightRecord(data,meta,context.Termination);
review=readPostFlightResults(record);
verifyTrue(testCase,contains(review.Report,"Design validation FAIL"));
verifyTrue(testCase,contains(review.Report,"Recording eligible: no"));
verifyTrue(testCase,contains(review.Report,"MISSING INPUTS"));
verifyTrue(testCase,contains(review.Report,"n/e"));
verifyTrue(testCase,contains(review.Report,"Recorded aircraft yaw"));
verifyEqual(testCase,review.OriginalRecord,record);
end

function testRunwayHeadingRotationPreservesMissionMeasurements(testCase)
% Relabeling a recorded circuit's horizontal frame cannot change its rules.
[data,settings,context]=fixture("Micro");
reference=analyzeFlightData(data,settings,context);
angle=-135;
rotation=[cosd(angle) -sind(angle); sind(angle) cosd(angle)];
position=rotation*[data.North_m.';data.East_m.'];
data.North_m=position(1,:).';
data.East_m=position(2,:).';
data.Yaw_deg=data.Yaw_deg+angle;
settings.Runway.Heading_deg=angle;
rotated=analyzeFlightData(data,settings,context);
verifyEqual(testCase,rotated.Mission.Checks.ID,reference.Mission.Checks.ID);
verifyEqual(testCase,rotated.Mission.Checks.Status,reference.Mission.Checks.Status);
verifyEqual(testCase,rotated.Mission.MeasuredPoints,reference.Mission.MeasuredPoints);
verifyEqual(testCase,rotated.Mission.Turns.RadialDistance_m, ...
    reference.Mission.Turns.RadialDistance_m,'AbsTol',1e-8);
verifyEqual(testCase,rotated.Landing.RunwayContained,reference.Landing.RunwayContained);
verifyEqual(testCase,rotated.Mission.Checks.Value,reference.Mission.Checks.Value,'AbsTol',1e-8);
end

function status=check(result,id)
status=result.Mission.Checks.Status(result.Mission.Checks.ID==id);
end

function [data,settings,context]=fixture(className)
if nargin==0, className="Regular"; end
t=(0:0.05:240)';
north=interp1([0 2 4 8 20 30 60 70 85 90 95 240], ...
    [0 0 8 30 140 140 -140 -140 10 30 50 50],t);
east=zeros(size(t)); yaw=zeros(size(t));
first=t>=20 & t<=30; theta=pi*(t(first)-20)/10;
north(first)=140+20*sin(theta); east(first)=20-20*cos(theta);
yaw(first)=rad2deg(theta);
middle=t>30 & t<60; east(middle)=40; yaw(middle)=180;
second=t>=60 & t<=70; theta=pi*(t(second)-60)/10;
north(second)=-140-20*sin(theta); east(second)=20+20*cos(theta);
yaw(second)=180+rad2deg(theta); yaw(t>70)=360;
altitude=interp1([0 3.95 4 8 85 90 240],[0 0 0.5 30 30 0 0],t);
speed=hypot(gradient(north,t),gradient(east,t));
data=table(t,north,east,altitude,speed,yaw,'VariableNames', ...
    {'Time_s','North_m','East_m','AltitudeAGL_m','GroundSpeed_mps','Yaw_deg'});
settings=defaultFlightAnalysisOptions;
settings.Mission=challengeMissionRules2027(className);
settings.Competition=struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',className);
settings.GroundElevation_m=0;
settings.Runway.OriginNorth_m=0; settings.Runway.OriginEast_m=0;
settings.Runway.Heading_deg=0; settings.Runway.StartAlong_m=-7;
settings.Runway.Length_m=200; settings.Runway.HalfWidth_m=6;
context=struct('ModelStartTime_s',0,'Termination',struct('Status',"ReachedStopTime",'Errors',""));
end
