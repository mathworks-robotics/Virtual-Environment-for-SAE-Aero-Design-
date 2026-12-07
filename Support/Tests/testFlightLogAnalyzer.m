function tests = testFlightLogAnalyzer
% Synthetic viewer tests; no aircraft, competition or flight evidence.
tests = functiontests(localfunctions);
end

function testTableMappingAndSeparateControls(testCase)
[logData,mapper,review] = prepareFlightLog(telemetry,Snapshot=snapshot);
verifyTrue(testCase,all(ismember(["LocalNED","AttitudeEuler","AttitudeRate", ...
    "GroundSpeed","TrueAirspeed","LegacyRecordedControls","CommandControls"],mapper.MappedSignals)));
verifyEqual(testCase,logData.Signals.LocalNED.Z,-telemetry().AltitudeAGL_m);
verifyEqual(testCase,logData.Signals.LocalNEDVel.VZ,telemetry().VelocityEarthZ_mps);
verifyEqual(testCase,logData.Signals.AttitudeEuler.Roll,deg2rad(telemetry().Roll_deg),'AbsTol',1e-12);
verifyEqual(testCase,logData.Signals.LegacyRecordedControls.Elevator,telemetry().ActualElevator_deg);
verifyFalse(testCase,isfield(logData.Signals,'ActualControls'));
verifyEqual(testCase,logData.Signals.CommandControls.Elevator,telemetry().CommandElevator_deg);
verifyNotEqual(testCase,logData.Signals.GroundSpeed.Speed,logData.Signals.TrueAirspeed.Speed);
verifyEqual(testCase,review.Analysis,readPostFlightResults(telemetry,Snapshot=snapshot).Analysis);
[~,errors] = checkSignal(mapper,logData);
verifyEmpty(testCase,errors);
end

function testCurrentCommandsNotCalledActual(testCase)
raw=states;
raw.ControlCommands=raw.Actuator_deflections;
raw=rmfield(raw,'Actuator_deflections');
flight=extractFlightData(raw,0);
verifyTrue(testCase,ismember('CommandElevator_deg',flight.Properties.VariableNames));
verifyFalse(testCase,ismember('ActualElevator_deg',flight.Properties.VariableNames));
[logData,mapper]=prepareFlightLog(raw,Snapshot=snapshot);
verifyTrue(testCase,any(mapper.MappedSignals=="CommandControls"));
verifyFalse(testCase,isfield(logData.Signals,'LegacyRecordedControls'));
verifyEqual(testCase,logData.Signals.CommandControls.Elevator,raw.ControlCommands.Elevator.Data);
verifyEqual(testCase,seconds(logData.Signals.CommandControls.Time),raw.ControlCommands.Elevator.Time,'AbsTol',1e-12);
end

function testRawStatesPreserveNativeTimes(testCase)
raw = states;
raw.wb = timeseries(ones(51,3), (0:0.2:10)');
[logData,~,review] = prepareFlightLog(raw,Snapshot=snapshot);
verifyEqual(testCase,seconds(logData.Signals.AttitudeRate.Time),raw.wb.Time,'AbsTol',1e-12);
verifyEqual(testCase,logData.Signals.AttitudeRate.BodyRotationRateY,raw.wb.Data(:,2));
verifyEqual(testCase,logData.Signals.AttitudeEuler.Pitch,raw.Euler_angles.Data(:,2));
verifyEqual(testCase,review.Signals(1).Name,"ACStates.Xe");
verifyTrue(testCase,any(contains(logData.UnavailableSignals.Signal,"TrueAirspeed")));
end

function testSimulationOutputWithAirspeedAndCommands(testCase)
raw = states; data=telemetry;
output = Simulink.SimulationOutput;
output.ACStates = raw;
output.FlightParameters = struct('TAS',timeseries(data.TrueAirspeed_mps,data.Time_s));
commands = [data.CommandAileron_deg,data.CommandElevator_deg,data.CommandRudder_deg,data.CommandThrottle_pct];
output.PilotCommands = timeseries(commands,data.Time_s);
[logData,mapper] = prepareFlightLog(output,Snapshot=snapshot);
verifyTrue(testCase,all(ismember(["TrueAirspeed","CommandControls"],mapper.MappedSignals)));
verifyEqual(testCase,logData.Signals.CommandControls.Throttle,data.CommandThrottle_pct);
end

function testSavedSdiComponentNamesAndUnits(testCase)
original = record;
for index=1:3
    original.Signals(index)=struct('Name',"ACStates.Euler_angles("+index+")", ...
        'Time_s',original.FlightData.Time_s,'Data',ones(height(original.FlightData),1)*index, ...
        'Units',"deg");
end
[logData,~,review]=prepareFlightLog(original);
verifyEqual(testCase,logData.Signals.AttitudeEuler.Yaw, ...
    deg2rad(3*ones(height(original.FlightData),1)),'AbsTol',1e-12);
verifyEqual(testCase,review.OriginalRecord,original);
verifyEqual(testCase,review.Analysis,original.Analysis);
end

function testMissingMetadataCannotBecomeConfirmedEvents(testCase)
data = telemetry; data.AltitudeAGL_m=[];
[logData,mapper] = prepareFlightLog(data);
verifyFalse(testCase,any(mapper.MappedSignals=="LocalNED"));
verifyTrue(testCase,any(mapper.MappedSignals=="PositionMSL"));
verifyTrue(testCase,all(startsWith(logData.Events.Status,"Provisional")));
verifyEmpty(testCase,saeFlightEventPoints(mapper,logData,{}));
verifyEmpty(testCase,saeGroundRollRegions(mapper,logData,{}));
end

function testEventsMatchExistingAnalysis(testCase)
[logData,mapper,review]=prepareFlightLog(record);
verifyEqual(testCase,seconds(saeFlightEventPoints(mapper,logData,{},"Liftoff")), ...
    review.Analysis.Takeoff.Time_s);
verifyEqual(testCase,seconds(saeFlightEventPoints(mapper,logData,{},"StopOnset")),8,'AbsTol',1e-12);
verifyEqual(testCase,seconds(saeFlightEventPoints(mapper,logData,{},"StopConfirmation")),9,'AbsTol',1e-12);
verifyEqual(testCase,seconds(saeGroundRollRegions(mapper,logData,{},"Takeoff")),[0 2],'AbsTol',1e-12);
verifyEqual(testCase,seconds(saeGroundRollRegions(mapper,logData,{},"Landing")),[6 8],'AbsTol',1e-12);
verifyEqual(testCase,logData.GroundRoll.Distance_m, ...
    [review.Analysis.Takeoff.GroundRoll_m;review.Analysis.Landing.GroundRoll_m]);
verifyTrue(testCase,contains(logData.GroundRoll.Assumption(1),"brake release was not recorded"));
end

function testTimeOffsetNotLost(testCase)
data=telemetry; data.Time_s=data.Time_s+100;
[logData,mapper]=prepareFlightLog(data,Snapshot=snapshot);
verifyEqual(testCase,seconds(saeFlightEventPoints(mapper,logData,{},"StopConfirmation")),109,'AbsTol',1e-12);
verifyEqual(testCase,seconds(saeGroundRollRegions(mapper,logData,{},"Takeoff")),[100 102],'AbsTol',1e-12);
end

function testArchivedOnsetWithoutConfirmationDoesNotCreateRegion(testCase)
original=record;
original.FlightData.GroundSpeed_mps(:)=2;
original.FlightData.GroundSpeed_mps(original.FlightData.Time_s>=9.5)=0;
original.Analysis.Landing.StopTime_s=9.5;
[logData,mapper,review]=prepareFlightLog(original);
verifyEqual(testCase,review.Analysis,original.Analysis);
verifyNotEmpty(testCase,saeFlightEventPoints(mapper,logData,{},"StopOnset"));
verifyEmpty(testCase,saeFlightEventPoints(mapper,logData,{},"StopConfirmation"));
verifyEmpty(testCase,saeGroundRollRegions(mapper,logData,{},"Landing"));
end

function testShortBounceIsNotTakeoff(testCase)
data=telemetry; data.AltitudeAGL_m(:)=0; data.AltitudeMSL_m(:)=0;
data.AltitudeAGL_m(data.Time_s>=2 & data.Time_s<=2.2)=1;
data.AltitudeMSL_m=data.AltitudeAGL_m;
[logData,mapper,review]=prepareFlightLog(data,Snapshot=snapshot);
verifyFalse(testCase,review.Analysis.Takeoff.Detected);
verifyEmpty(testCase,saeFlightEventPoints(mapper,logData,{}));
verifyEmpty(testCase,saeGroundRollRegions(mapper,logData,{}));
end

function testUnconfirmedStopHasNoCompletedLandingRegion(testCase)
data=telemetry; data.GroundSpeed_mps(:)=2;
data.GroundSpeed_mps(data.Time_s>=9.5)=0;
[logData,mapper]=prepareFlightLog(data,Snapshot=snapshot);
verifyEmpty(testCase,saeFlightEventPoints(mapper,logData,{},"StopConfirmation"));
verifyEmpty(testCase,saeGroundRollRegions(mapper,logData,{},"Landing"));
verifyNotEmpty(testCase,saeFlightEventPoints(mapper,logData,{},"Touchdown"));
end

function testMissingChannelsNotFabricated(testCase)
data=telemetry; data=data(:,1:6);
[logData,mapper]=prepareFlightLog(data,Snapshot=snapshot);
verifyEqual(testCase,mapper.MappedSignals,["LocalNED","LocalENU","GroundSpeed"]);
verifyGreaterThan(testCase,height(logData.UnavailableSignals),10);
verifyFalse(testCase,any(startsWith(mapper.MappedSignals,["GPS","Airspeed","Battery"])));
end

function testPartialPredefinedGroupIsNotMapped(testCase)
data=telemetry; data.Pitch_deg=[];
[logData,mapper]=prepareFlightLog(data,Snapshot=snapshot);
verifyFalse(testCase,any(mapper.MappedSignals=="AttitudeEuler"));
verifyTrue(testCase,any(logData.UnavailableSignals.Signal=="AttitudeEuler"));
end

function testNonfiniteOptionalChannelIsReported(testCase)
data=telemetry; data.TrueAirspeed_mps(3)=NaN;
[logData,mapper]=prepareFlightLog(data,Snapshot=snapshot);
verifyFalse(testCase,any(mapper.MappedSignals=="TrueAirspeed"));
verifyTrue(testCase,any(contains(logData.UnavailableSignals.Reason,"finite")));
verifyEqual(testCase,height(logData.Signals.GroundSpeed),height(data));
end

function testUnitMetadataConflictIsNotIgnored(testCase)
data=telemetry;
data.Properties.VariableUnits=repmat({''},1,width(data));
data.Properties.VariableUnits{strcmp(data.Properties.VariableNames,'Roll_deg')}='rad';
[logData,mapper]=prepareFlightLog(data,Snapshot=snapshot);
verifyFalse(testCase,any(mapper.MappedSignals=="AttitudeEuler"));
verifyTrue(testCase,any(contains(logData.UnavailableSignals.Reason,"conflict")));
end

function testInvalidOptionalTimesAreNotRepaired(testCase)
raw=states; raw.wb.Time(3)=raw.wb.Time(2);
[logData,mapper]=prepareFlightLog(raw,Snapshot=snapshot);
verifyFalse(testCase,any(mapper.MappedSignals=="AttitudeRate"));
verifyTrue(testCase,any(contains(logData.UnavailableSignals.Reason,"invalid")));
end

function testInconsistentSdiComponentsNotResampled(testCase)
original=record;
for index=1:3
    time=original.FlightData.Time_s;
    if index==2, time=time(1:2:end); end
    original.Signals(index)=struct('Name',"ACStates.Ve("+index+")", ...
        'Time_s',time,'Data',ones(size(time)),'Units',"m/s");
end
[logData,mapper]=prepareFlightLog(original);
verifyFalse(testCase,any(mapper.MappedSignals=="LocalNEDVel"));
verifyTrue(testCase,any(contains(logData.UnavailableSignals.Reason,"sample times differ")));
end

function testAnalysisErrorCanStillShowTelemetry(testCase)
original=record; original.Analysis=struct('Status',"Analysis error",'ErrorMessage',"Synthetic");
[logData,mapper]=prepareFlightLog(original);
verifyNotEmpty(testCase,mapper.MappedSignals);
verifyEmpty(testCase,logData.Events);
verifyEmpty(testCase,logData.GroundRoll);
end

function testPreparationDoesNotAssignOrRegister(testCase)
before=listFlightRuns;
names=evalin('base','who');
prepareFlightLog(telemetry,Snapshot=snapshot);
verifyEqual(testCase,listFlightRuns,before);
verifyEqual(testCase,evalin('base','who'),names);
end

function testReopenedReviewKeepsOwnSignalsAndAnalysis(testCase)
first=readPostFlightResults(states,Snapshot=snapshot);
[logData,~,second]=prepareFlightLog(first);
verifyEqual(testCase,second.Analysis,first.Analysis);
verifyEqual(testCase,second.Signals,first.Signals);
verifyEqual(testCase,logData.Signals.AttitudeEuler.Roll,states().Euler_angles.Data(:,1));
end

function testWrongAnnotationInputRejected(testCase)
verifyError(testCase,@()saeFlightEventPoints([],struct,{}),'FlightLog:InvalidLog');
verifyError(testCase,@()saeGroundRollRegions([],struct,{}),'FlightLog:InvalidLog');
end

function testDisplayHeadingKeepsEulerAndNativeTimes(testCase)
raw=states;
raw.Euler_angles.Data(:,3)=linspace(-2*pi,4*pi,numel(raw.Euler_angles.Time))';
[logData,mapper]=prepareFlightLog(raw,Snapshot=snapshot);
verifyEqual(testCase,logData.Signals.AttitudeEuler.Yaw,raw.Euler_angles.Data(:,3));
verifyEqual(testCase,logData.Signals.Heading.Degrees, ...
    wrapFlightHeadingDegrees(rad2deg(raw.Euler_angles.Data(:,3))),'AbsTol',1e-12);
verifyEqual(testCase,seconds(logData.Signals.Heading.Time),raw.Euler_angles.Time);
verifyEqual(testCase,logData.Signals.Heading.Properties.VariableUnits,{'deg'});
verifyTrue(testCase,any(mapper.MappedSignals=="Heading"));
end

function testCommandHeadingDisplay(testCase)
data=telemetry;
data.CommandHeading_rad=linspace(-pi,pi,height(data))';
[logData,~]=prepareFlightLog(data,Snapshot=snapshot);
verifyEqual(testCase,logData.Signals.CommandHeading.Yaw,data.CommandHeading_rad);
verifyEqual(testCase,logData.Signals.CommandHeadingDisplay.Degrees, ...
    wrapFlightHeadingDegrees(rad2deg(data.CommandHeading_rad)));
end

function testExportRoundTripPreservesDataAndRegistry(testCase)
folder=exportTestFolder(testCase);
original=record;
[expected,~,review]=prepareFlightLog(original);
names=evalin('base','who'); registry=listFlightRuns;
file=exportFlightLog(review,File=fullfile(folder,'flightLog.mat'),Confirm="export");
[actual,mapper,metadata]=loadFlightLog(file);
verifyEqual(testCase,actual.RunID,original.RunID);
verifyEqual(testCase,actual.Signals,expected.Signals);
verifyEqual(testCase,actual.Events,expected.Events);
verifyEqual(testCase,actual.Summary,expected.Summary);
verifyEqual(testCase,actual.TimeRange_s,expected.TimeRange_s);
verifyEqual(testCase,actual.Source,expected.Source);
verifyEqual(testCase,metadata.ExportSchemaVersion,1);
verifyEqual(testCase,string({whos('-file',file).name})', ...
    ["flightLogExport";"saeFlightLog";"saeFlightMapping"]);
[~,errors]=checkSignal(mapper,actual);
verifyEmpty(testCase,errors);
verifyEqual(testCase,evalin('base','who'),names);
verifyEqual(testCase,listFlightRuns,registry);
verifyEqual(testCase,review.Analysis,original.Analysis);
end

function testExportCannotOverwriteRecordingOrExistingExport(testCase)
folder=exportTestFolder(testCase);
flightRecord=record;
source=fullfile(folder,'record.mat'); save(source,'flightRecord');
hash=submissionFileHash(source);
verifyError(testCase,@()exportFlightLog(source,File=source,Confirm="export"),'FlightLog:FileExists');
verifyEqual(testCase,submissionFileHash(source),hash);
target=exportFlightLog(source,File=fullfile(folder,'export.mat'),Confirm="export");
hash=submissionFileHash(target);
verifyError(testCase,@()exportFlightLog(source,File=target,Confirm="export"),'FlightLog:FileExists');
verifyEqual(testCase,submissionFileHash(target),hash);
end

function testCancelledExportHasNoSideEffects(testCase)
names=evalin('base','who'); registry=listFlightRuns;
before=dir(fullfile(submissionProjectRoot,'Results'));
verifyEqual(testCase,exportFlightLog(struct,Confirm="cancel"),"");
verifyEqual(testCase,dir(fullfile(submissionProjectRoot,'Results')),before);
verifyEqual(testCase,listFlightRuns,registry);
verifyEqual(testCase,evalin('base','who'),names);
end

function testExportRejectsWrongLocationOrExtension(testCase)
folder=exportTestFolder(testCase);
verifyError(testCase,@()exportFlightLog(record,File=fullfile(folder,'log.csv'),Confirm="export"), ...
    'FlightLog:FileExtension');
verifyError(testCase,@()exportFlightLog(record,File="Submission/FlightLog.mat",Confirm="export"), ...
    'FlightLog:OutsideResults');
verifyError(testCase,@()loadFlightLog(fullfile(folder,'missing.mat')),'FlightLog:FileNotFound');
end

function testReloadRejectsInvalidSchemaAndSamples(testCase)
folder=exportTestFolder(testCase);
file=exportFlightLog(record,File=fullfile(folder,'export.mat'),Confirm="export");
data=load(file);
invalid=fullfile(folder,'invalid.mat');
data.flightLogExport.ExportSchemaVersion=999;
save(invalid,'-struct','data');
verifyError(testCase,@()loadFlightLog(invalid),'FlightLog:InvalidExport');
data.flightLogExport.ExportSchemaVersion=1;
data.saeFlightLog.Signals.Heading.Degrees(1)=NaN;
save(invalid,'-struct','data');
verifyError(testCase,@()loadFlightLog(invalid),'FlightLog:InvalidExport');
flightRecord=record; save(invalid,'flightRecord');
verifyError(testCase,@()loadFlightLog(invalid),'FlightLog:InvalidExport');
end

function testReopenExportStagesOnlyAppImports(testCase)
folder=exportTestFolder(testCase);
file=exportFlightLog(record,File=fullfile(folder,'export.mat'),Confirm="export");
for name=["saeFlightLog","saeFlightMapping","simulation"]
    present=evalin('base',"exist('"+name+"','var')");
    if present
        saved=evalin('base',name);
        testCase.addTeardown(@assignin,'base',char(name),saved);
    else
        testCase.addTeardown(@evalin,'base',char("clear "+name));
    end
end
sentinel=struct('Results',struct('Sentinel',"Do not replace existing review"));
assignin('base','simulation',sentinel);
review=openFlightLogAnalyzer(file,Launch=false);
verifyEmpty(testCase,review);
verifyEqual(testCase,evalin('base','saeFlightLog.RunID'),record().RunID);
verifyClass(testCase,evalin('base','saeFlightMapping'),'flightLogSignalMapping');
verifyEqual(testCase,evalin('base','simulation'),sentinel);
verifyError(testCase,@()openFlightLogAnalyzer(file,Launch=false,Reanalyze=true), ...
    'FlightLog:ExportImmutable');
end

function folder=exportTestFolder(testCase)
folder=fullfile(submissionProjectRoot,'Results',"FlightLogTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-'));
mkdir(folder);
testCase.addTeardown(@removeExportTestFolder,folder);
end

function removeExportTestFolder(folder)
parent=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(fullfile(submissionProjectRoot,'Results')));
resolved=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(folder)));
assert(startsWith(resolved,parent+filesep+"FlightLogTest_"));
if isfolder(resolved), rmdir(resolved,'s'); end
end

function data=telemetry
t=(0:0.1:10)'; n=2*min(t,8); e=zeros(size(t));
h=zeros(size(t)); h(t>=2 & t<6)=2; speed=2*ones(size(t)); speed(t>=8)=0;
data=table(t,n,e,h,h,speed,'VariableNames', ...
    {'Time_s','North_m','East_m','AltitudeMSL_m','AltitudeAGL_m','GroundSpeed_mps'});
data.VelocityEarthX_mps=speed; data.VelocityEarthY_mps=e; data.VelocityEarthZ_mps=-gradient(h,t);
data.Roll_deg=ones(size(t))*10; data.Pitch_deg=ones(size(t))*5; data.Yaw_deg=ones(size(t))*30;
data.BodyRateP_radps=e; data.BodyRateQ_radps=e; data.BodyRateR_radps=e;
data.TrueAirspeed_mps=speed+1;
data.ActualAileron_deg=e; data.ActualElevator_deg=ones(size(t))*2;
data.ActualRudder_deg=e; data.ActualThrottle_pct=ones(size(t))*30;
data.CommandAileron_deg=e; data.CommandElevator_deg=ones(size(t))*3;
data.CommandRudder_deg=e; data.CommandThrottle_pct=ones(size(t))*40;
end

function raw=states
d=telemetry; t=d.Time_s;
raw.Xe=timeseries([d.North_m,d.East_m,d.AltitudeMSL_m],t);
raw.Ve=timeseries([d.VelocityEarthX_mps,d.VelocityEarthY_mps,d.VelocityEarthZ_mps],t);
raw.Euler_angles=timeseries(deg2rad([d.Roll_deg,d.Pitch_deg,d.Yaw_deg]),t);
raw.wb=timeseries([d.BodyRateP_radps,d.BodyRateQ_radps,d.BodyRateR_radps],t);
for name=["Aileron","Elevator","Rudder"]
    raw.Actuator_deflections.(name)=timeseries(d.("Actual"+name+"_deg"),t);
end
raw.Actuator_deflections.Throttle=timeseries(d.ActualThrottle_pct,t);
end

function meta=snapshot
settings=defaultFlightAnalysisOptions;
settings.GroundElevation_m=0;
settings.Runway=struct('Enabled',true,'OriginNorth_m',0,'OriginEast_m',0, ...
    'Heading_deg',0,'Length_m',100,'HalfWidth_m',5);
selection=struct('Name',"SAE AERO DESIGN",'Class',"Regular",'Year',2027, ...
    'Payload',struct('EmptyBottleMasses_kg',0.5,'FilledBottleMasses_kg',[]));
settings.Competition=selection;
meta=struct('RunID',"Run_SyntheticFlightLog",'AnalysisOptions',settings, ...
    'Environment',struct('Name',"Synthetic",'Multiplier',1,'Location',struct('Elevation_MSL_m',0)), ...
    'Aircraft',struct('initial',struct('Mass',struct('Empty',2,'Payload',0.5))), ...
    'Competition',selection,'DesignValidation',struct('OverallStatus',"Pass"), ...
    'Model',struct('Name',"Synthetic"),'ConfigurationLink',struct('Status',"Synthetic"));
end

function original=record
original=buildFlightRecord(telemetry,snapshot,struct('Status',"Completed"));
end
