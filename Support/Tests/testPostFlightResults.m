function tests=testPostFlightResults
% Synthetic results/import regression. No actual flight or compliance evidence.
tests=functiontests(localfunctions);
end

function testCompassHeadingConversion(testCase)
verifyEqual(testCase,wrapFlightHeadingDegrees([-720 -540 -360 -180 0 180 360 540 720]), ...
    [0 180 0 180 0 180 0 180 0]);
verifyEqual(testCase,wrapFlightHeadingDegrees([-1 179 181 359 361]),[359 179 181 359 1]);
verifyEqual(testCase,wrapFlightHeadingDegrees([0;360;720]),zeros(3,1));
verifyEqual(testCase,wrapFlightHeadingDegrees(-eps(1)),0);
end

function testHeadingPlotLimitsSeamAndSourcePreservation(testCase)
review=readPostFlightResults(record);
original=review;
review.FlightData.Yaw_deg=linspace(0,360,height(review.FlightData))';
expected=review;
fig=plotPostFlightResults(review,Visible="off");
testCase.addTeardown(@close,fig);
axesList=findall(fig,'Type','axes');
heading=axesList(arrayfun(@(ax)strcmp(ax.YLabel.String,'Heading (deg)'),axesList));
verifyEqual(testCase,numel(heading),1);
verifyEqual(testCase,heading.YLim,[0 360]);
verifyEqual(testCase,heading.YTick,0:60:360);
line=findobj(heading,'Type','line');
verifyTrue(testCase,any(isnan(line.YData)));
verifyLessThan(testCase,max(line.YData,[],'omitnan'),360);
verifyGreaterThanOrEqual(testCase,min(line.YData,[],'omitnan'),0);
verifyEqual(testCase,review,expected);
verifyEqual(testCase,review.Analysis,original.Analysis);
end

function testRawTelemetryHasNoImplicitClass(testCase)
review=readPostFlightResults(flight);
verifyEmpty(testCase,review.Checks);
verifyFalse(testCase,review.ScoreEligible);
verifyEqual(testCase,item(review,'SAE class / year'),"Not recorded");
verifyEqual(testCase,item(review,'SAE validated flight score'),"Unavailable");
verifyTrue(testCase,any(startsWith(review.MissingInputs.Input,"Recorded runway")));
verifyFalse(testCase,any(startsWith(review.MissingInputs.Input,"Ground elevation")));
end

function testExplicitSceneRunwayDoesNotRelaxClassLimit(testCase)
initial.Xe=[100 200 -43.3];
initial.Unreal.RunwayStart_m=[0 0 0];
heading=deg2rad(-135);
initial.Unreal.NEDToRunway=[cos(heading) sin(heading) 0; ...
    -sin(heading) cos(heading) 0;0 0 -1];
settings=defaultFlightAnalysisOptions(initial);
verifyEqual(testCase,settings.Runway.OriginNorth_m,100);
verifyEqual(testCase,settings.Runway.OriginEast_m,200);
verifyEqual(testCase,settings.Runway.Heading_deg,-135,'AbsTol',1e-10);
verifyEqual(testCase,settings.Runway.StartAlong_m,-7);
verifyEqual(testCase,settings.Runway.Length_m,200);
verifyEqual(testCase,settings.Runway.HalfWidth_m,6);
verifyTrue(testCase,isnan(defaultFlightAnalysisOptions().Runway.OriginNorth_m));
% Use a completed synthetic flight translated so landing is beyond Micro's
% 60.96 m zone but remains on the 200 m pavement. Rules must still fail.
meta=snapshot;
meta.Competition.Class="Micro";
meta.AnalysisOptions.Competition=meta.Competition;
meta.AnalysisOptions.Runway=settings.Runway;
meta.AnalysisOptions.Runway.OriginNorth_m=0;
meta.AnalysisOptions.Runway.OriginEast_m=0;
meta.AnalysisOptions.Runway.Heading_deg=0;
data=flight;
data.North_m=data.North_m+80;
result=analyzeFlightData(data,meta.AnalysisOptions);
verifyTrue(testCase,result.Landing.RunwayContained);
verifyEqual(testCase,result.Status,"Complete");
check=result.FlightValidation.RuleChecks;
verifyEqual(testCase,check.Status(endsWith(check.RuleID,"LANDING-ZONE")),"Fail");
verifyTrue(testCase,contains(check.Limit(endsWith(check.RuleID,"LANDING-ZONE")),"60.96"));
end

function testZeroHeadingRunwayFrame(testCase)
initial.Xe=[0 0 -43.3];
initial.Unreal.RunwayStart_m=[0 0 0];
initial.Unreal.NEDToRunway=diag([1 1 -1]);
settings=defaultFlightAnalysisOptions(initial);
verifyEqual(testCase,settings.Runway.Heading_deg,0);
verifyEqual(testCase,settings.Runway.OriginNorth_m,0);
verifyEqual(testCase,settings.Runway.OriginEast_m,0);
verifyEqual(testCase,settings.Runway.StartAlong_m,-7);
verifyEqual(testCase,settings.Runway.Length_m,200);
verifyEqual(testCase,settings.Runway.HalfWidth_m,6);
unknown=defaultFlightAnalysisOptions;
verifyEqual(testCase,unknown.Runway.Heading_deg,0);
verifyTrue(testCase,isnan(unknown.Runway.OriginNorth_m)); % Default is not evidence.
verifyTrue(testCase,isnan(unknown.Runway.OriginEast_m));
end

function testRunwayPhysicalEdgesAndLegacyOrigin(testCase)
settings=defaultFlightAnalysisOptions;
settings.Runway.OriginNorth_m=0; settings.Runway.OriginEast_m=0;
settings.Runway.Heading_deg=0; settings.Runway.StartAlong_m=-7;
settings.Runway.Length_m=200; settings.Runway.HalfWidth_m=6;
data=flight;
% Keep touchdown and stop on a fixed point to isolate containment geometry.
for location=[-7 193 193.01]
    trial=data;
    trial.North_m(:)=location; trial.East_m(:)=0;
    result=analyzeFlightData(trial,settings);
    verifyEqual(testCase,result.Landing.RunwayContained,location<=193);
    verifyEqual(testCase,result.Landing.RunwayStopMargin_m,193-location,'AbsTol',1e-10);
end
settings.Runway=rmfield(settings.Runway,'StartAlong_m');
trial.North_m(:)=-1;
result=analyzeFlightData(trial,settings);
verifyFalse(testCase,result.Landing.RunwayContained);
end

function testWorkspaceConfigurationNeverLeaksIntoImport(testCase)
names=["initial","competition","flightAnalysisOptions","flightAnalysisScoring"];
old=cell(size(names)); existed=false(size(names));
for index=1:numel(names)
    existed(index)=evalin('base',"exist('"+names(index)+"','var')")~=0;
    if existed(index), old{index}=evalin('base',names(index)); end
end
testCase.addTeardown(@restoreBase,names,old,existed);
expected=readPostFlightResults(flight);
assignin('base','initial',struct('Mass',struct('Empty',999,'Payload',999)));
assignin('base','competition',struct('Name',"SAE AERO DESIGN",'Class',"Micro",'Year',2027));
assignin('base','flightAnalysisOptions',struct('GroundElevation_m',9999));
assignin('base','flightAnalysisScoring',struct('EmptyBottleCount',100));
actual=readPostFlightResults(flight);
verifyEqual(testCase,actual.Summary,expected.Summary);
verifyEqual(testCase,actual.Analysis,expected.Analysis);
end

function testSavedRecordPreserved(testCase)
original=record;
review=readPostFlightResults(original);
verifyEqual(testCase,review.OriginalRecord,original);
verifyEqual(testCase,review.Analysis,original.Analysis);
verifyEqual(testCase,review.ArchivedAnalysis,original.Analysis);
verifyFalse(testCase,review.Reanalyzed);
verifyNotEmpty(testCase,review.Checks);
verifyTrue(testCase,contains(review.Report,"FAIL CHECKS"));
verifyTrue(testCase,contains(review.Report,"PASS CHECKS"));
verifyTrue(testCase,any(contains(review.Checks.Limit,"m (")));
verifyError(testCase,@()readPostFlightResults(original,Snapshot=struct('RunID','other')), ...
    'PostFlight:ImmutableContext');
end

function testReanalysisRetainsArchivedResult(testCase)
original=record;
original.Analysis.Status="Archived status marker";
review=readPostFlightResults(original,Reanalyze=true);
verifyEqual(testCase,review.ArchivedAnalysis.Status,"Archived status marker");
verifyNotEqual(testCase,review.Analysis.Status,"Archived status marker");
verifyEqual(testCase,review.OriginalRecord,original);
verifyTrue(testCase,review.Reanalyzed);
end

function testMissingRunwayNotPassed(testCase)
original=record;
original.Configuration.AnalysisOptions.Runway.OriginNorth_m=NaN;
review=readPostFlightResults(original);
selected=contains(review.Checks.RuleID,"LANDING-ZONE");
verifyEqual(testCase,review.Checks.Status(selected),"NotEvaluated");
verifyTrue(testCase,startsWith(item(review,'Runway containment'),"NotEvaluated"));
verifyFalse(testCase,review.ScoreEligible);
verifyEqual(testCase,review.Analysis,original.Analysis);
end

function testStopOnsetAndConfirmation(testCase)
review=readPostFlightResults(record);
verifyEqual(testCase,review.Events.Time_s(4),8,'AbsTol',1e-12);
verifyEqual(testCase,review.Events.Time_s(5),9,'AbsTol',1e-12);
verifyEqual(testCase,review.Analysis.MissionTime_s,8,'AbsTol',1e-12);
end

function testFailedTakeoffAndUnfinishedLanding(testCase)
data=flight; data.AltitudeAGL_m(:)=0; data.AltitudeMSL_m(:)=0;
review=readPostFlightResults(data,Snapshot=snapshot);
verifyEqual(testCase,item(review,'Flight status'),"No takeoff detected");
data=flight; data.GroundSpeed_mps(:)=2;
review=readPostFlightResults(data,Snapshot=snapshot);
verifyEqual(testCase,item(review,'Flight status'),"Landed but not stopped");
verifyTrue(testCase,isnan(review.Events.Time_s(4)));
end

function testSimulationErrorCannotBeEligible(testCase)
original=record;
original.Termination=struct('Status',"Error",'Errors',"Synthetic stop error");
review=readPostFlightResults(original);
verifyFalse(testCase,review.ScoreEligible);
verifyEqual(testCase,item(review,'SAE validated flight score'),"Unavailable");
verifyTrue(testCase,contains(review.Report,"partial telemetry"));
end

function testAdvancedRemainsDeferred(testCase)
meta=snapshot; meta.Competition.Class="Advanced";
review=readPostFlightResults(flight,Snapshot=meta);
verifyFalse(testCase,review.Analysis.Scoring.Official.Implemented);
verifyFalse(testCase,review.ScoreEligible);
verifyTrue(testCase,any(startsWith(review.MissingInputs.Input,"Advanced")));
end

function testMalformedTimeRejected(testCase)
data=flight; data.Time_s(2)=data.Time_s(1);
verifyError(testCase,@()readPostFlightResults(data),'PostFlight:InvalidTime');
data=flight; data.Time_s(2)=-1;
verifyError(testCase,@()readPostFlightResults(data),'PostFlight:InvalidTime');
end

function testCommandsAndNonfiniteTelemetryRejected(testCase)
data=table((0:0.1:2)',zeros(21,1),'VariableNames',{'Time_s','Throttle'});
verifyError(testCase,@()readPostFlightResults(data),'PostFlight:NoTelemetry');
data=flight; data.North_m(2)=NaN;
verifyError(testCase,@()readPostFlightResults(data),'PostFlight:NoTelemetry');
end

function testAmbiguousMATRequiresSelection(testCase)
folder=tempFixture(testCase);
flightRecord=record; flightData=flight;
file=fullfile(folder,'ambiguous.mat');
save(file,'flightRecord','flightData');
info=inspectPostFlightFile(file);
verifyEqual(testCase,sort(info.Variable),["flightData";"flightRecord"]);
verifyError(testCase,@()readPostFlightResults(file),'PostFlight:AmbiguousSource');
review=readPostFlightResults(file,Variable="flightRecord");
verifyEqual(testCase,review.Analysis,flightRecord.Analysis);
verifyError(testCase,@()readPostFlightResults(file,Variable="bad()"),'PostFlight:UnknownVariable');
end

function testCSVAndMATCanonicalAgreement(testCase)
folder=tempFixture(testCase); flightData=flight;
csv=fullfile(folder,'flight.csv'); mat=fullfile(folder,'flight.mat');
writetable(flightData,csv); save(mat,'flightData');
a=readPostFlightResults(csv,Snapshot=snapshot);
b=readPostFlightResults(mat,Snapshot=snapshot);
verifyEqual(testCase,table2array(a.FlightData),table2array(b.FlightData),'AbsTol',1e-12);
verifyEqual(testCase,a.Summary,b.Summary);
end

function testRelativePathsUseProjectNotWorkingDirectory(testCase)
folder=tempFixture(testCase); flightData=flight;
file=fullfile(folder,'flight.mat'); save(file,'flightData');
root=submissionProjectRoot; relative=erase(string(file),root+filesep);
old=pwd; testCase.addTeardown(@()cd(old)); cd(fullfile(root,'SETUP'));
review=readPostFlightResults(relative);
verifyEqual(testCase,review.Source.File,string(WorkflowSupportInternal.LocalRuntime.canonicalPath(file)));
end

function testImportDoesNotRegisterOrSubmitFlight(testCase)
before=listFlightRuns;
review=readPostFlightResults(flight); %#ok<NASGU>
verifyEqual(testCase,listFlightRuns,before);
end

function testLatestAttemptNeverFallsBack(testCase)
old=[];
try
    old=flightRunSession('get');
catch exception
    if ~strcmp(exception.identifier,'FlightRecord:RunUnavailable'), rethrow(exception); end
end
model="PostFlightTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
first=record; first.RunID="Run_"+model;
testCase.addTeardown(@restoreRegistry,model,first.RunID,old);
flightRunSession('begin',model,first.Configuration);
flightRunSession('finish',model,first);
verifyEqual(testCase,readPostFlightResults().Source.RunID,first.RunID);
flightRunSession('begin',model,first.Configuration);
flightRunSession('abandon',model);
verifyError(testCase,@()readPostFlightResults(),'FlightRecord:RunUnavailable');
verifyEqual(testCase,readPostFlightResults(first.RunID).Source.RunID,first.RunID);
end

function testAnalysisErrorStillHasReadableReport(testCase)
original=record;
original.Analysis=struct('Status',"Analysis error",'ErrorMessage',"Synthetic missing samples");
review=readPostFlightResults(original);
verifyFalse(testCase,review.ScoreEligible);
verifyTrue(testCase,contains(review.Report,"Synthetic missing samples"));
end

function testExistingReportPresentationWithoutDialog(testCase)
before=listFlightRuns;
output=evalc('review=reportPostFlightResults(record,ShowDialog=false);');
verifyTrue(testCase,contains(output,"POST-FLIGHT RESULTS"));
verifyTrue(testCase,contains(output,"NOT DETECTED") || contains(output,"not detected"));
verifyEqual(testCase,review.Analysis,record().Analysis);
verifyEqual(testCase,listFlightRuns,before);
end

function testInvalidProfileNotReclassified(testCase)
meta=snapshot; meta.Competition.Class="Other";
verifyError(testCase,@()readPostFlightResults(flight,Snapshot=meta),'PostFlight:InvalidProfile');
end

function testNonTelemetryMatRejected(testCase)
folder=tempFixture(testCase); MissionCommands=timeseries((0:10)',(0:10)');
file=fullfile(folder,'commands.mat'); save(file,'MissionCommands');
verifyError(testCase,@()inspectPostFlightFile(file),'PostFlight:NoTelemetry');
end

function testCancelledExportWritesNothing(testCase)
root=submissionProjectRoot;
before=string({dir(fullfile(root,'Results','PostFlight_*')).name});
folder=exportPostFlightResults(readPostFlightResults(record),Confirm="cancel");
verifyEqual(testCase,folder,"");
verifyEqual(testCase,string({dir(fullfile(root,'Results','PostFlight_*')).name}),before);
end

function testExportReopenAndNoOverwrite(testCase)
review=readPostFlightResults(record);
first=exportPostFlightResults(review,Confirm="export");
testCase.addTeardown(@removeGeneratedFolder,first,"PostFlight_");
second=exportPostFlightResults(review,Confirm="export");
testCase.addTeardown(@removeGeneratedFolder,second,"PostFlight_");
verifyNotEqual(testCase,first,second);
verifyTrue(testCase,isfile(fullfile(first,'COMPLETE.txt')));
reopened=readPostFlightResults(fullfile(first,'postFlightResults.mat'));
verifyEqual(testCase,reopened.Analysis,review.Analysis);
verifyEqual(testCase,reopened.Summary,review.Summary);
verifyEqual(testCase,reopened.OriginalRecord,review.OriginalRecord);
verifyTrue(testCase,startsWith(first,string(fullfile(submissionProjectRoot,'Results'))));
end

function testTerminalStopShortDwellAndFinalSample(testCase)
for onset=[239.6 240]
    [data,meta,termination]=terminalFixture(onset);
    result=buildFlightRecord(data,meta,termination).Analysis;
    verifyEqual(testCase,result.Status,"Complete");
    verifyTrue(testCase,result.Landing.StopAcceptance.UsedTerminalException);
    verifyEqual(testCase,result.Landing.StopTime_s,onset,'AbsTol',1e-10);
    verifyEqual(testCase,result.Landing.StopAcceptance.Time_s,240);
    verifyEqual(testCase,result.Landing.StopAcceptance.ObservedDwell_s,240-onset,'AbsTol',1e-10);
    verifyTrue(testCase,isnan(result.Landing.StopAcceptance.ConfirmationTime_s));
    checks=result.FlightValidation.RuleChecks;
    verifyEqual(testCase,checks.Status(endsWith(checks.RuleID,"MISSION-TIME")),"Pass");
end
end

function testTerminalFullDwellRemainsConfirmed(testCase)
[data,meta,termination]=terminalFixture(239);
result=buildFlightRecord(data,meta,termination).Analysis;
verifyFalse(testCase,result.Landing.StopAcceptance.UsedTerminalException);
verifyEqual(testCase,result.Landing.StopAcceptance.ConfirmationTime_s,240);
verifyEqual(testCase,result.Landing.StopAcceptance.Reason,"Sustained stop");
end

function testTerminalGroundAndSpeedRequired(testCase)
[data,meta,termination]=terminalFixture(240);
for finalSpeed=[0.05 0.06 NaN Inf -0.01]
    trial=data; trial.GroundSpeed_mps(end)=finalSpeed;
    result=buildFlightRecord(trial,meta,termination).Analysis;
    if isfinite(finalSpeed)
        verifyFalse(testCase,result.Landing.StopDetected);
    else
        verifyEqual(testCase,result.ErrorIdentifier,"FlightAnalysis:NonfiniteData");
    end
end
for finalAltitude=[1 NaN Inf -Inf]
    trial=data; trial.AltitudeAGL_m(end)=finalAltitude;
    result=buildFlightRecord(trial,meta,termination).Analysis;
    if isfinite(finalAltitude)
        verifyFalse(testCase,result.Landing.StopDetected);
    else
        verifyEqual(testCase,result.ErrorIdentifier,"FlightAnalysis:NonfiniteAltitude");
    end
end
data.AltitudeAGL_m(:)=0;
result=buildFlightRecord(data,meta,termination).Analysis;
verifyFalse(testCase,result.MissionComplete);
verifyEqual(testCase,result.Status,"No takeoff detected");
end

function testTerminalTouchdownAndRunwayAreSeparate(testCase)
[data,meta,termination]=terminalFixture(240);
data.AltitudeAGL_m(2:end-1)=2;
result=buildFlightRecord(data,meta,termination).Analysis;
verifyEqual(testCase,result.Landing.TouchdownTime_s,240);
verifyEqual(testCase,result.Status,"Complete");
data.East_m(end)=100;
result=buildFlightRecord(data,meta,termination).Analysis;
verifyTrue(testCase,result.Landing.StopDetected);
verifyFalse(testCase,result.Landing.RunwayContained);
verifyEqual(testCase,result.Status,"Landing outside runway");
end

function testTerminalRequiresNormalCompleteRecording(testCase)
[data,meta,termination]=terminalFixture(239.6);
for status=["Unknown","StoppedByUser","Simulation error"]
    failed=termination; failed.Status=status;
    result=buildFlightRecord(data,meta,failed).Analysis;
    verifyFalse(testCase,result.Landing.StopDetected);
end
failed=termination; failed.Errors="test failure";
result=buildFlightRecord(data,meta,failed).Analysis;
verifyFalse(testCase,result.Landing.StopDetected);
result=buildFlightRecord(data(1:end-1,:),meta,termination).Analysis;
verifyFalse(testCase,result.Landing.StopDetected);
% A short log of a normally completed *shorter* simulation is not mission end.
early=data; early.Time_s=early.Time_s/2;
result=buildFlightRecord(early,meta,termination).Analysis;
verifyFalse(testCase,result.Landing.StopDetected);
result=buildFlightRecord(data(2:end,:),meta,termination).Analysis;
verifyFalse(testCase,result.Landing.StopDetected);
unknown=meta; unknown.Model=rmfield(unknown.Model,'StartTime');
result=buildFlightRecord(data,unknown,termination).Analysis;
verifyFalse(testCase,result.Landing.StopDetected);
review=readPostFlightResults(data,Snapshot=meta);
verifyFalse(testCase,review.Analysis.Landing.StopDetected);
end

function testTerminalNonzeroStartAndLaterStop(testCase)
[data,meta,termination]=terminalFixture(239.6);
data.GroundSpeed_mps(data.Time_s>=230 & data.Time_s<=232)=0;
data.Time_s=data.Time_s+100;
meta.Model.StartTime="100";
result=buildFlightRecord(data,meta,termination).Analysis;
verifyTrue(testCase,result.Landing.StopAcceptance.UsedTerminalException);
verifyEqual(testCase,result.Landing.StopTime_s,339.6,'AbsTol',1e-10);
verifyEqual(testCase,result.MissionTime_s,239.6,'AbsTol',1e-10);
end

function testTerminalLegacySnapshotRemainsUnchanged(testCase)
[data,meta,termination]=terminalFixture(239.6);
meta.AnalysisOptions=rmfield(meta.AnalysisOptions,'TerminalStop');
original=buildFlightRecord(data,meta,termination);
verifyFalse(testCase,original.Analysis.Landing.StopDetected);
review=readPostFlightResults(original,Reanalyze=true);
verifyFalse(testCase,review.Analysis.Landing.StopDetected);
verifyFalse(testCase,review.Configuration.AnalysisOptions.TerminalStop.Enabled);
verifyEqual(testCase,review.OriginalRecord,original);
verifyEqual(testCase,review.ArchivedAnalysis,original.Analysis);
end

function testTerminalReportAndAnnotationsAgree(testCase)
[data,meta,termination]=terminalFixture(239.6);
original=buildFlightRecord(data,meta,termination);
review=readPostFlightResults(original);
verifyTrue(testCase,contains(review.Report,"Accepted at mission end"));
verifyTrue(testCase,contains(formatFlightAnalysisReport(original.Analysis),"full one-second dwell not observed"));
verifyTrue(testCase,isnan(review.Events.Time_s(review.Events.Event=="Stop confirmation")));
[events,regions]=saeFlightAnnotations(review);
verifyTrue(testCase,any(events.EventLabels=="TerminalStopAcceptance"));
verifyFalse(testCase,any(events.EventLabels=="StopConfirmation"));
verifyTrue(testCase,any(regions.EventLabels=="Landing"));
logData=struct('FlightLogSchemaVersion',1,'Events',events,'GroundRoll',regions);
verifyEqual(testCase,saeFlightEventPoints([],logData,[],"TerminalStopAcceptance"),seconds(240));
verifyNotEmpty(testCase,saeGroundRollRegions([],logData,[],"Landing"));
verifyEqual(testCase,review.OriginalRecord,original);
end

function [data,meta,termination]=terminalFixture(onset)
% Synthetic detector fixture only; never saved as a submission flight.
time=(0:0.1:240)';
north=20*ones(size(time)); east=zeros(size(time));
altitude=zeros(size(time)); altitude(time>=2 & time<230)=2;
speed=2*ones(size(time)); speed(time>=onset)=0.04;
data=table(time,north,east,altitude,altitude,speed, ...
    'VariableNames',{'Time_s','North_m','East_m','AltitudeMSL_m','AltitudeAGL_m','GroundSpeed_mps'});
meta=snapshot; meta.Model.StartTime="0"; meta.Model.StopTime="240";
termination=struct('Status',"ReachedStopTime",'Errors',"");
end

function data=flight
time=(0:0.1:10)'; north=2*min(time,8); east=zeros(size(time));
altitude=zeros(size(time)); altitude(time>=2 & time<6)=2;
speed=2*ones(size(time)); speed(time>=8)=0;
data=table(time,north,east,altitude,altitude,speed, ...
    'VariableNames',{'Time_s','North_m','East_m','AltitudeMSL_m','AltitudeAGL_m','GroundSpeed_mps'});
end
function meta=snapshot
settings=defaultFlightAnalysisOptions;
settings.GroundElevation_m=0;
settings.Runway.OriginNorth_m=0; settings.Runway.OriginEast_m=0;
settings.Runway.Heading_deg=0; settings.Runway.Length_m=100; settings.Runway.HalfWidth_m=5;
selection=struct('Name',"SAE AERO DESIGN",'Class',"Regular",'Year',2027, ...
    'Payload',struct('EmptyBottleMasses_kg',0.5,'FilledBottleMasses_kg',[]));
settings.Competition=selection;
meta=struct('RunID',"Run_SyntheticPostFlight",'AnalysisOptions',settings, ...
    'Environment',struct('Name',"Synthetic",'Multiplier',1, ...
    'Location',struct('Elevation_MSL_m',0)), ...
    'Aircraft',struct('initial',struct('Mass',struct('Empty',2,'Payload',0.5))), ...
    'Competition',selection,'DesignValidation',struct('OverallStatus',"Pass"), ...
    'Model',struct('Name',"Synthetic"),'ConfigurationLink',struct('Status',"Synthetic"));
end
function original=record
original=buildFlightRecord(flight,snapshot,struct('Status',"Completed"));
original.IsSynthetic=true;
end
function result=item(review,name)
result=review.Summary.Value(review.Summary.Item==name);
end
function folder=tempFixture(testCase)
folder=fullfile(submissionProjectRoot,'work',"PostFlightTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-'));
mkdir(folder); testCase.addTeardown(@removeGeneratedFolder,folder,"PostFlightTest_");
end
function removeGeneratedFolder(folder,prefix)
root=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(submissionProjectRoot)));
folder=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(folder)));
[~,name]=fileparts(folder);
assert(startsWith(lower(folder),lower(root+filesep)) && startsWith(name,prefix));
% Only these test-created leaf files; never a recursive delete.
files=dir(folder);
for index=1:numel(files)
    if ~files(index).isdir, delete(fullfile(folder,files(index).name)); end
end
if isfolder(folder) && numel(dir(folder))==2, rmdir(folder); end
end
function restoreBase(names,old,existed)
for index=1:numel(names)
    if existed(index), assignin('base',names(index),old{index});
    else, evalin('base',"clear "+names(index)); end
end
end
function restoreRegistry(model,runID,old)
flightRunSession('abandon',model);
flightRunSession('remove',runID);
if ~isempty(old), flightRunSession('finish',model,old); end
end
