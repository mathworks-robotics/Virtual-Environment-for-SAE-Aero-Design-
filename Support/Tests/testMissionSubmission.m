function tests=testMissionSubmission
% Synthetic SAE loading package checks; no simulation or video evidence.
tests=functiontests(localfunctions);
end

function testSAELoadingPackageIncludesBothConfigurations(testCase)
root=submissionProjectRoot;
oldSetup=aircraftSetupSession('get'); oldCfg=aircraftConfigurationSession('get');
files=strings(0,1);
testCase.addTeardown(@restoreSession,oldSetup,oldCfg);
base=sample;
selection=struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',"Advanced", ...
    'Payload',struct('TotalMass_kg',0), ...
    'LoadingProfile',struct('Mode',"Unloaded"));
cfg1=prepare(base,selection);
files(end+1,1)=cfg1.SavedFile;
testCase.addTeardown(@removeFixtureFile,root,cfg1.SavedFile);
record1=record(cfg1);
selection.Payload.TotalMass_kg=0.5;
selection.LoadingProfile=struct('Mode',"Team supplied",'CGBody_m',[0.21 0 0.006], ...
    'Inertia_kgm2',[0.04 0 0;0 0.085 0;0 0 0.11]);
cfg3=prepare(cfg1.Aircraft,selection);
files(end+1,1)=cfg3.SavedFile;
testCase.addTeardown(@removeFixtureFile,root,cfg3.SavedFile);
record3=record(cfg3);
folder="Submission/LoadingTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
mkdir(fullfile(root,folder));
testCase.addTeardown(@removeEmptyFixtureFolder,root,folder);
for flightRecord=[record1,record3]
    flightRecord.SubmissionDirectory=folder;
    file=folder+"/"+flightRecord.RunID+".mat";
    files(end+1,1)=file; %#ok<AGROW> Two explicitly selected synthetic flights.
    testCase.addTeardown(@removeFixtureFile,root,file);
    save(fullfile(root,file),'flightRecord','-v7.3');
end
info=newSubmissionInfo;
info.Team=struct('Name',"Synthetic loading test",'University',"Test",'Country',"Test",'Number',"307");
info.Competition=struct('Name',"SAE AERO DESIGN",'Class',"Advanced",'Year',2027,'Event',"East");
info.Configuration=struct('File',cfg3.SavedFile,'ID',cfg3.ConfigurationID);
info.AircraftSetup=aircraftSetupReference(cfg3);
info.Flights=struct('RunID',{record1.RunID,record3.RunID},'File',cellstr(files(3:4))');
verifyFalse(testCase,validateSubmissionInfo(info).Ready); % Legacy fixtures have no mission receipts/report.
verifyEqual(testCase,compareFlightConfiguration(cfg3,record1).Status,"Match");
verifyEqual(testCase,compareFlightConfiguration(cfg3,record3).Status,"Match");
draft="Submission/LoadingTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-')+".json";
files(end+1,1)=draft;
testCase.addTeardown(@removeFixtureFile,root,draft);
saveSubmissionInfo(info,File=draft,Confirm="save",RequireNew=true);
plan=planProjectPackage("submission",ConfigurationFile=cfg3.SavedFile,FlightFiles=files(3:4));
verifyFalse(testCase,plan.ExportReady); % A file-only preview cannot bypass required submission assets.
verifyTrue(testCase,all(ismember([cfg1.SavedFile;cfg3.SavedFile;files(3:4)],plan.Files.Path)));
verifyEqual(testCase,readSubmissionFlight(files(3)).Configuration.Aircraft.initial.Mass.Payload,0);
verifyEqual(testCase,readSubmissionFlight(files(4)).Configuration.Aircraft.initial.Mass.Payload,0.5);
listing=listSubmissionFlights(cfg3);
verifyFalse(testCase,any(ismember(files(3:4),listing.File))); % Legacy candidates are not auto-discovered.
aircraftConfigurationSession('clear');
found=findValidatedAircraftSetup(cfg3.SetupFile,info.Competition);
verifyEqual(testCase,found.BaseAircraftFingerprint,cfg1.BaseAircraftFingerprint);
public=planProjectPackage("public");
verifyFalse(testCase,any(ismember(files,public.Files.Path)));
end

function flight=record(cfg)
snapshot=struct('Aircraft',cfg.Aircraft,'Competition',cfg.Competition, ...
    'LoadingProfile',cfg.Competition.LoadingProfile, ...
    'Environment',struct('Name',"Synthetic loading test"), ...
    'ConfigurationLink',linkFlightConfiguration(cfg.Aircraft,cfg.Competition), ...
    'DesignValidation',cfg.Validation.Report,'Model', ...
    struct('FileSHA256',submissionFileHash("Simulation/FlightSimualtion.slx"),'UnsavedChanges',false));
flight=struct('SchemaVersion',1,'RunID',"Run_Test_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-'), ...
    'IsSynthetic',true,'SavedForSubmission',true,'SavePurpose',"submission", ...
    'SubmissionDirectory',"",'DataStatus',"Available", ...
    'FlightData',table([0;1],VariableNames={'Time_s'}), ...
    'Analysis',struct('Status',"Incomplete"),'Configuration',snapshot);
end
function base=sample
evalc('run(fullfile(submissionProjectRoot,''Support'',''Tests'',''Fixtures'',''setupMissionLoadingExample.m''));');
base=setupAircraft;
end
function cfg=prepare(base,selection)
cfg=completeAircraftValidation(base,selection);
end
function restoreSession(setup,cfg)
aircraftSetupSession('set',setup); aircraftConfigurationSession('set',cfg);
end
function removeFixtureFile(root,file)
absolute=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,file))));
assert(startsWith(lower(absolute),lower(root+filesep)) && ~contains(file,'..'));
if isfile(absolute), delete(absolute); end
end
function removeEmptyFixtureFolder(root,folder)
assert(startsWith(folder,"Submission/LoadingTest_") && ~contains(folder,'..'));
absolute=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,folder))));
assert(startsWith(lower(absolute),lower(root+filesep)));
if isfolder(absolute) && numel(dir(absolute))==2, rmdir(absolute); end
end
