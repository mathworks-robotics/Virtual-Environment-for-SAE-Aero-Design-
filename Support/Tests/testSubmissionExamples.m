function tests = testSubmissionExamples
%TESTSUBMISSIONEXAMPLES Regular practice data, draft isolation and provenance.
% No simulation, no real team draft writes, and no invented flight evidence.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
root = submissionProjectRoot;
testCase.TestData.Root = root;
testCase.TestData.Before = preservedState;
evalc('example = FlightWorkflowTestSupport.createSubmissionExample(Class="Regular");');
testCase.TestData.Example = example;
testCase.addTeardown(@removeExampleFiles,root,example.GeneratedFiles);
end

function testGeneratorPreservesTeamAndSession(testCase)
verifyEqual(testCase,preservedState,testCase.TestData.Before);
example = testCase.TestData.Example;
info = loadSubmissionInfo(example.DraftFile);
verifyEmpty(testCase,info.Flights);
verifyEqual(testCase,info.Team.Number,"0307");
verifyEqual(testCase,info.Competition.Class,"Regular");
verifyTrue(testCase,contains(info.Team.Name,"SYNTHETIC"));
end

function testRegularPayloadAndActualDesignChecks(testCase)
cfg = loadAircraftConfiguration(testCase.TestData.Example.ConfigurationFile);
verifyEqual(testCase,cfg.Competition.Payload.EmptyBottleMasses_kg,[0.625 0.625]);
verifyEmpty(testCase,cfg.Competition.Payload.FilledBottleMasses_kg);
verifyFalse(testCase,isfield(cfg.Competition.Payload,'DragArticleTypes'));
verifyEqual(testCase,cfg.Aircraft.initial.Mass.Payload,1.25);
verifyEqual(testCase,cfg.Aircraft.initial.Mass.GrossTO,4.25);
verifyEqual(testCase,cfg.Validation.Report.OverallStatus,"Pass");
verifyEmpty(testCase,cfg.Validation.Report.FailedChecks);
verifyEmpty(testCase,cfg.Validation.Report.EvidenceRequired);
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Current");
verifyEqual(testCase,cfg.Aircraft.initial.Inertia,cfg.BaseAircraft.initial.Inertia);
end

function testCanonicalRecordIsNotFlightEvidence(testCase)
record = readSubmissionFlight(testCase.TestData.Example.FlightFile);
verifyTrue(testCase,record.IsSynthetic);
verifyFalse(testCase,record.Configuration.Model.Executed);
verifyEqual(testCase,height(record.FlightData),101);
verifyTrue(testCase,all(ismember(["Time_s","North_m","East_m", ...
    "AltitudeMSL_m","AltitudeAGL_m","GroundSpeed_mps"], ...
    string(record.FlightData.Properties.VariableNames))));
verifyEqual(testCase,record.Analysis.Status,"No takeoff detected");
verifyFalse(testCase,record.Analysis.Scoring.Official.EligibleForScore);
review = readPostFlightResults(record);
verifyFalse(testCase,review.ScoreEligible);
verifyEqual(testCase,review.OriginalRecord,record);
verifyTrue(testCase,contains(submissionFlightOrigin(record),"Synthetic"));
end

function testReadinessNeedsExplicitFlightSelection(testCase)
info = loadSubmissionInfo(testCase.TestData.Example.DraftFile);
check = validateSubmissionInfo(info);
verifyFalse(testCase,check.Ready);
verifyTrue(testCase,any(check.Issues.Field=="Flights"));
info = selectedInfo(testCase);
check = validateSubmissionInfo(info);
verifyFalse(testCase,check.Ready); % One stationary example is not the two missions plus report.
verifyFalse(testCase,any(check.Issues.Field=="Configuration"));
verifyEqual(testCase,check.FlightSummary.FlightStatus,"No takeoff detected");
verifyTrue(testCase,contains(check.FlightSummary.DataOrigin,"Synthetic"));
end

function testIsolatedModelRoundTripAndWizard(testCase)
file = newDraft(testCase);
model = SubmissionWorkflow.Models.SubmissionModel(file);
vm = SubmissionWorkflow.ViewModels.SubmissionViewModel(model);
testCase.addTeardown(@closeModels,vm,model);
for field=["Name","University","Country","Number"]
    vm.setTeam(field,testCase.TestData.Example.Team.(field));
end
vm.setCompetition("SAE Aero Design East","Regular");
vm.next; verifyEqual(testCase,vm.Step,2);
vm.chooseSetup(testCase.TestData.Example.SetupFile);
vm.next; verifyEqual(testCase,vm.Step,3);
verifyFalse(testCase,any(model.Flights.File==testCase.TestData.Example.FlightFile));
verifyError(testCase,@()vm.inspectMission(1,testCase.TestData.Example.FlightFile),'Submission:MissionEnvironment');
vm.next; verifyEqual(testCase,vm.Step,3);
vm.saveDraft;
verifyEqual(testCase,model.SavedFile,file);
verifyTrue(testCase,contains(vm.StatusMessage,file));
verifyEmpty(testCase,loadSubmissionInfo(file).Flights);
vm.reloadDraft;
verifyEqual(testCase,vm.Step,1);
verifyEqual(testCase,vm.displayState().DraftFile,file);
verifyEqual(testCase,model.Info.Team.Number,"0307");
verifyEqual(testCase,preservedState,testCase.TestData.Before);
end

function testConcurrentSaveAndDirtySwitchAreRejected(testCase)
file = newDraft(testCase);
saveSubmissionInfo(selectedInfo(testCase),File=file,Confirm="save",RequireNew=true);
one = SubmissionWorkflow.Models.SubmissionModel(file);
two = SubmissionWorkflow.Models.SubmissionModel(file);
vm = SubmissionWorkflow.ViewModels.SubmissionViewModel(two);
testCase.addTeardown(@delete,one);
testCase.addTeardown(@closeModels,vm,two);
one.setTeam("Name","First editor"); one.saveDraft;
two.setTeam("Name","Second editor");
verifyError(testCase,@()two.saveDraft,'Submission:DraftChanged');
verifyError(testCase,@()vm.openDraft(testCase.TestData.Example.DraftFile),'Submission:UnsavedDraft');
verifyEqual(testCase,two.DraftFile,file);
verifyEqual(testCase,loadSubmissionInfo(file).Team.Name,"First editor");
end

function testNativeAppPreservesControlsAndOpensIsolatedDraft(testCase)
assumeTrue(testCase,WorkflowSupportInternal.LocalRuntime.hasDesktop,'Native app requires MATLAB desktop.');
example = testCase.TestData.Example;
app = prepareSubmission(DraftFile=example.DraftFile);
testCase.addTeardown(@delete,app);
verifyEqual(testCase,string(app.CompetitionDropDown.Items), ...
    ["Select Competition","SAE Aero Design East","SAE Aero Design West"]);
verifyEqual(testCase,string(app.ClassDropDown.Items), ...
    ["Select class","Regular","Advanced","Micro"]);
verifyEqual(testCase,string(app.ClassDropDown.Value),"Regular");
verifyEqual(testCase,app.RootGrid.RowHeight,{70,'1x',80});
verifyEqual(testCase,string(app.TeamNameField.Value),example.Team.Name);
verifyEqual(testCase,string(app.TeamNumberField.Value),"0307");
verifyTrue(testCase,contains(string(app.UIFigure.Name),example.DraftFile));
verifyTrue(testCase,contains(string(app.StatusLabel.Tooltip),example.DraftFile));
verifyEmpty(testCase,loadSubmissionInfo(example.DraftFile).Flights);
verifyEqual(testCase,preservedState,testCase.TestData.Before);
end

function testInvalidDraftAndFailedLoadPreserveSelection(testCase)
model = SubmissionWorkflow.Models.SubmissionModel(testCase.TestData.Example.DraftFile);
testCase.addTeardown(@delete,model);
for file=["Submission/../draft.json","Example/draft.json","Submission/nested/draft.json"]
    verifyError(testCase,@()model.reloadDraft(file),'Submission:InvalidMetadataPath');
end
verifyEqual(testCase,model.DraftFile,testCase.TestData.Example.DraftFile);
verifyError(testCase,@()prepareSubmission(DraftFile="Submission/../draft.json"),'Submission:InvalidMetadataPath');
end

function testReconstructionAndDifferentWorkingDirectory(testCase)
cfg = loadAircraftConfiguration(testCase.TestData.Example.ConfigurationFile);
previous = pwd;
restore = onCleanup(@()cd(previous));
cd(fullfile(testCase.TestData.Root,'SETUP'));
evalc('rebuilt = rebuildAircraftFromSetup(cfg,Trusted=true);');
verifyEqual(testCase,rebuilt.Fingerprint,cfg.Fingerprint);
verifyEqual(testCase,rebuilt.Aircraft.initial.Mass.Payload,1.25);
verifyEqual(testCase,loadSubmissionInfo(testCase.TestData.Example.DraftFile).Team.Number,"0307");
end

function testMismatchedClassOrModelCannotExport(testCase)
info = selectedInfo(testCase);
info.Competition.Class = "Micro";
verifyFalse(testCase,validateSubmissionInfo(info).Ready);
info = selectedInfo(testCase);
cfg = loadAircraftConfiguration(info.Configuration.File);
record = readSubmissionFlight(info.Flights.File);
record.Configuration.Model.UnsavedChanges = true;
verifyEqual(testCase,compareFlightConfiguration(cfg,record).Status,"Mismatch");
cfg.Validation.Fingerprint = "stale";
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Needs revalidation");
end

function testPreviewIncludesOnlySelectedRecordsAndOrigin(testCase)
file = newDraft(testCase);
saveSubmissionInfo(selectedInfo(testCase),File=file,Confirm="save",RequireNew=true);
verifyError(testCase,@()planProjectPackage("submission",SubmissionInfoFile=file), ...
    'ProjectPackage:SubmissionNotReady');
public = planProjectPackage("public");
verifyFalse(testCase,any(startsWith(public.Files.Path,["Submission/","Configurations/","Evaluator/","work/","CAD/","ParkedWork/"])));
end

function testRepeatedGenerationDoesNotOverwrite(testCase)
evalc('another = FlightWorkflowTestSupport.createSubmissionExample(Class="Regular");');
testCase.addTeardown(@removeExampleFiles,testCase.TestData.Root,another.GeneratedFiles);
verifyNotEqual(testCase,another.RunID,testCase.TestData.Example.RunID);
verifyNotEqual(testCase,another.DraftFile,testCase.TestData.Example.DraftFile);
verifyTrue(testCase,isfile(fullfile(testCase.TestData.Root,testCase.TestData.Example.FlightFile)));
verifyEqual(testCase,preservedState,testCase.TestData.Before);
end

function info = selectedInfo(testCase)
example = testCase.TestData.Example;
info = loadSubmissionInfo(example.DraftFile);
info.Flights = struct('RunID',example.RunID,'File',example.FlightFile);
end

function file = newDraft(testCase)
file = "Submission/RegularDraftTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-')+".json";
testCase.addTeardown(@removeExampleFiles,testCase.TestData.Root, ...
    [file;replace(file,".json",".previous.json")]);
end

function state = preservedState
state = struct('Setup',aircraftSetupSession('get'), ...
    'Configuration',aircraftConfigurationSession('get'), ...
    'ModelHash',submissionFileHash("Simulation/FlightSimualtion.slx"), ...
    'ExcelHash',submissionFileHash("SETUP/setupData_Excel_Template.mlx"), ...
    'DraftHash',"",'Runs',{flightRunSession('list')},'Latest',[]);
if isfile(fullfile(submissionProjectRoot,'Submission','submissionInfo.json'))
    state.DraftHash = submissionFileHash("Submission/submissionInfo.json");
end
try
    state.Latest = flightRunSession('get');
catch exception
    if ~strcmp(exception.identifier,'FlightRecord:RunUnavailable'), rethrow(exception); end
end
end

function closeModels(vm,model)
delete(vm); delete(model);
end

function removeExampleFiles(root,files)
for file=files(:).'
    target = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,file))));
    assert(startsWith(lower(target),lower(root+filesep)) && ...
        any(startsWith(file,["Submission/","Configurations/","Results/"])) && ~contains(file,'..'));
    if isfile(target), delete(target); end
end
end
