function tests = testMicroSubmissionExample
% Synthetic workflow tests only; never simulate or replace the team's draft.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
testCase.TestData.Root = submissionProjectRoot;
testCase.TestData.Before = sessionState;
evalc('practice = FlightWorkflowTestSupport.createSubmissionExample(Class="Micro");');
testCase.TestData.Practice = practice;
testCase.addTeardown(@removeFiles,practice.GeneratedFiles);
evalc('current = FlightWorkflowTestSupport.createSubmissionExample(Class="Micro",Variant="CurrentInputs");');
testCase.TestData.Current = current;
testCase.addTeardown(@removeFiles,current.GeneratedFiles);
end

function testOriginalInputsRemainTruthful(testCase)
cfg=loadAircraftConfiguration(testCase.TestData.Current.ConfigurationFile);
verifyEqual(testCase,cfg.Aircraft.geometry.Span,0.95);
verifyEqual(testCase,cfg.Aircraft.geometry.Area,0.185);
verifyEqual(testCase,cfg.Aircraft.initial.Mass.Payload,0);
verifyEqual(testCase,cfg.Aircraft.propulsionData.motorCount,2);
verifyEqual(testCase,cfg.Aircraft.propulsionData.batteryCells,4);
verifyEqual(testCase,cfg.Aircraft.propulsionData.NominalVoltage,14.8);
verifyEqual(testCase,cfg.Aircraft.propulsionData.batteryCapacity_mAh,2200);
verifyFalse(testCase,isempty(cfg.Validation.Report.FailedChecks));
verifyFalse(testCase,isempty(cfg.Validation.Report.EvidenceRequired));
verifyNotEqual(testCase,cfg.Validation.Report.OverallStatus,"Pass");
end

function testPracticeUsesMicroInputsAndExplicitLoading(testCase)
cfg=loadAircraftConfiguration(testCase.TestData.Practice.ConfigurationFile);
verifyEqual(testCase,cfg.Validation.Report.OverallStatus,"Pass");
verifyEqual(testCase,cfg.BaseAircraft.initial.Mass.Payload,0);
verifyEqual(testCase,cfg.Aircraft.initial.Mass.Payload,1.25);
verifyEqual(testCase,cfg.Aircraft.initial.Mass.GrossTO,2.92,'AbsTol',1e-12);
verifyEqual(testCase,cfg.Competition.Payload.DragArticleTypes,"Waffle");
verifyEqual(testCase,cfg.Competition.Payload.DragArticleMasses_kg,0.25);
verifyEqual(testCase,cfg.Competition.LoadingProfile.Mode,"Team supplied");
verifyFalse(testCase,isfield(cfg.Competition.Payload,'EmptyBottleMasses_kg'));
verifyEqual(testCase,cfg.Aircraft.propulsionData.motorCount,1);
verifyEqual(testCase,cfg.Aircraft.propulsionData.batteryCells,3);
verifyEqual(testCase,cfg.Aircraft.propulsionData.batteryCapacity_mAh,1000);
verifyNotEqual(testCase,cfg.Aircraft.initial.Inertia,cfg.BaseAircraft.initial.Inertia);
end

function testBothRecordsRemainSyntheticAndUnselected(testCase)
for example=[testCase.TestData.Practice,testCase.TestData.Current]
    record=readSubmissionFlight(example.FlightFile);
    verifyTrue(testCase,record.IsSynthetic);
    verifyFalse(testCase,record.Configuration.Model.Executed);
    verifyEqual(testCase,record.Analysis.Status,"No takeoff detected");
    verifyFalse(testCase,record.Analysis.Scoring.Official.EligibleForScore);
    info=loadSubmissionInfo(example.DraftFile);
    verifyEmpty(testCase,info.Flights);
    verifyFalse(testCase,validateSubmissionInfo(info).Ready);
    info.Flights=struct('RunID',example.RunID,'File',example.FlightFile);
    result=validateSubmissionInfo(info);
    verifyFalse(testCase,result.Ready); % Two recorded site missions and a report are required.
    verifyFalse(testCase,any(result.Issues.Field=="Configuration"));
end
verifyEqual(testCase,sessionState,testCase.TestData.Before);
end

function testBothSetupsReconstruct(testCase)
for example=[testCase.TestData.Practice,testCase.TestData.Current]
    cfg=loadAircraftConfiguration(example.ConfigurationFile);
    evalc('rebuilt=rebuildAircraftFromSetup(cfg,Trusted=true);');
    verifyEqual(testCase,rebuilt.Fingerprint,cfg.Fingerprint);
end
end

function testClassAndRecordMismatchBlocksExport(testCase)
info=loadSubmissionInfo(testCase.TestData.Practice.DraftFile);
wrong=testCase.TestData.Current;
info.Flights=struct('RunID',wrong.RunID,'File',wrong.FlightFile);
verifyFalse(testCase,validateSubmissionInfo(info).Ready);
right=testCase.TestData.Practice;
info.Flights=struct('RunID',right.RunID,'File',right.FlightFile);
info.Competition.Class="Regular";
verifyFalse(testCase,validateSubmissionInfo(info).Ready);
verifyError(testCase,@()FlightWorkflowTestSupport.createSubmissionExample(Class="Regular",Variant="CurrentInputs"), ...
    'SubmissionExample:InvalidVariant');
end

function testNoOutputGeneratorLeavesBaseWorkspaceUnchanged(testCase)
before=string(evalin('base','who'));
filesBefore=generatedFiles;
cleanup=onCleanup(@()removeFiles(setdiff(generatedFiles,filesBefore)));
evalc('evalin(''base'',''FlightWorkflowTestSupport.createSubmissionExample(Class="Micro");'');');
verifyEqual(testCase,string(evalin('base','who')),before);
verifyEqual(testCase,sessionState,testCase.TestData.Before);
end

function testNativeNoOutputLaunchKeepsWorkspaceClean(testCase)
assumeTrue(testCase,WorkflowSupportInternal.LocalRuntime.hasDesktop,'Native app requires MATLAB desktop.');
before=string(evalin('base','who'));
figures=findall(groot,'Type','figure');
cleanup=onCleanup(@()delete(setdiff(findall(groot,'Type','figure'),figures)));
command="prepareSubmission(DraftFile="""+testCase.TestData.Practice.DraftFile+""");";
evalin('base',command);
drawnow;
verifyEqual(testCase,string(evalin('base','who')),before);
created=setdiff(findall(groot,'Type','figure'),figures);
verifyEqual(testCase,numel(created),1);
verifyTrue(testCase,contains(string(created.Name),testCase.TestData.Practice.DraftFile));
end

function testMenuHasOnlyRequestedShortcuts(testCase)
shortcuts=currentProject().Shortcuts;
verifyEqual(testCase,numel(shortcuts),6);
verifyEqual(testCase,sort(string({shortcuts.Name})),sort([ ...
    "1a. Data Setup: Excel template based import","1b. Data Setup: DATCOM import", ...
    "2. Validate Aircraft Design","3. Launch simulation model", ...
    "4. Prepare your submission","Flight Analysis Report (optional)"]));
end

function testPublicPreviewExcludesGeneratedData(testCase)
plan=planProjectPackage("public");
verifyTrue(testCase,all(ismember(["Support/Tests/+FlightWorkflowTestSupport/microSubmissionInputs.m"; ...
    "Support/Tests/Fixtures/setupSubmissionMicroExample.m";"README.md"],plan.Files.Path)));
verifyFalse(testCase,any(startsWith(plan.Files.Path,["Submission/","Configurations/","work/","Docs/"])));
end

function value=sessionState
value=struct('Setup',aircraftSetupSession('get'), ...
    'Configuration',aircraftConfigurationSession('get'), ...
    'ModelHash',submissionFileHash("Simulation/FlightSimualtion.slx"), ...
    'SetupHash',submissionFileHash("SETUP/setupData_Excel_Template.mlx"), ...
    'Runs',{flightRunSession('list')});
end

function files=generatedFiles
root=submissionProjectRoot;
items=[dir(fullfile(root,'Configurations','Configuration_*.mat')); ...
    dir(fullfile(root,'Submission','Example_Micro_*.json')); ...
    dir(fullfile(root,'Results','Run_SYNTHETIC_Micro_*.mat'))];
files=strings(numel(items),1);
for index=1:numel(items)
    files(index)=submissionRelativePath(fullfile(items(index).folder,items(index).name));
end
end

function removeFiles(files)
root=submissionProjectRoot;
for file=files(:).'
    assert(~contains(file,'..') && any(startsWith(file,["Configurations/","Submission/","Results/"])));
    absolute=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,file))));
    assert(startsWith(lower(absolute),lower(root+filesep)));
    if isfile(absolute), delete(absolute); end
end
end
