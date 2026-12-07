function tests=testCompetitionWorkflow
%TESTCOMPETITIONWORKFLOW Native-page routing and isolated submission examples.
tests=functiontests(localfunctions);
end

function testCompetitionRoutes(testCase)
verifyEqual(testCase,competitionValidationFile("sae aero design"),"Validation/validateSAEAeroDesign.mlx");
verifyError(testCase,@()competitionValidationFile("AIAA DBF"),'AircraftSetup:UnsupportedCompetition');
verifyError(testCase,@()competitionValidationFile("Other"),'AircraftSetup:UnsupportedCompetition');
end

function testSetupSelectorsAndNoPopupPath(testCase)
for file=["SETUP/setupData_Excel_Template.mlx","SETUP/setupData_DATCOM.mlx"]
    code=readCode(file);
    verifyFalse(testCase,contains(code,'competitionName ='));
    verifyTrue(testCase,contains(code,'prepareAircraftSetup('));
    verifyFalse(testCase,contains(code,"mfilename('fullpath')"));
    verifyTrue(testCase,contains(code,",'"+file+"',"));
    verifyLessThan(testCase,strfind(code,"aircraftSetupSession('begin');"),strfind(code,'geometry.Span'));
end
for file="Validation/validateSAEAeroDesign.mlx"
    code=readCode(file);
    verifyFalse(testCase,contains(code,'collectDBFValidationInputs'));
    verifyFalse(testCase,contains(code,'inputdlg')||contains(code,'listdlg'));
    verifyTrue(testCase,contains(code,'validatePreparedAircraft'));
end
verifyFalse(testCase,isfile(fullfile(submissionProjectRoot,'SETUP','validateAircraftDesign.mlx')));
verifyFalse(testCase,ismember("SETUP/validateAircraftDesign.mlx",projectPackageAllowlist));
end

function testDedicatedValidationShortcuts(testCase)
project=matlab.project.currentProject;
shortcuts=project.Shortcuts;
group=shortcuts(strcmp(string({shortcuts.Group}),"2. Design Validation"));
verifyEqual(testCase,numel(group),1);
verifyEqual(testCase,string(group.Name),"2. Validate Aircraft Design");
verifyTrue(testCase,endsWith(string(group.File),"Validation"+filesep+"validateSAEAeroDesign.mlx"));
verifyEqual(testCase,numel(shortcuts),6);
verifyFalse(testCase,any(endsWith(string({shortcuts.File}),"validateAircraftDesign.mlx")));
end

function testMissingAndMismatchedSetup(testCase)
restore=preserveSession; %#ok<NASGU>
aircraftSetupSession('clear');
verifyError(testCase,@()openCompetitionValidation,'AircraftSetup:RunSetupFirst');
verifyError(testCase,@()requireCompetitionSetup("SAE AERO DESIGN"),'AircraftSetup:RunSetupFirst');
[aircraft,~]=sample;
recordAircraftSetup("Excel","Support/Tests/Fixtures/setupSubmissionExample.m",aircraft, ...
    SourceFiles="Example/Example_AircraftData.xlsx",Competition="SAE AERO DESIGN");
verifyError(testCase,@()requireCompetitionSetup("AIAA DBF"),'AircraftSetup:UnsupportedCompetition');
verifyError(testCase,@()completeAircraftValidation(aircraft, ...
    struct('Name',"AIAA DBF",'Mission',"M1",'Year',2027)), ...
    'AircraftSetup:UnsupportedCompetition');
end

function testNativeSAEClasses(testCase)
restore=preserveSession; %#ok<NASGU>
code=readCode("Validation/validateSAEAeroDesign.mlx");
for className=["Regular","Advanced","Micro"]
    [aircraft,~]=sample;
    recordAircraftSetup("Excel","Support/Tests/Fixtures/setupSubmissionExample.m",aircraft, ...
        SourceFiles="Example/Example_AircraftData.xlsx",Competition="SAE AERO DESIGN");
    selected=regexprep(code,'validationInputs.Selection.Class\s*=\s*"[^"]*";', ...
        'validationInputs.Selection.Class = "'+className+'";');
    cfg=executePage(selected,aircraft);
    cleanup=onCleanup(@()removeFile(cfg.SavedFile));
    verifyEqual(testCase,string(cfg.Competition.Class),className);
    verifyEqual(testCase,cfg.ValidationPage,"Validation/validateSAEAeroDesign.mlx");
    verifyFalse(testCase,ismember("Validation/validateSAEAeroDesign.mlx",cfg.SourceFiles.Path));
    verifyFalse(testCase,ismember("SETUP/validateAIAADBF.mlx",cfg.SourceFiles.Path));
    verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Current");
    if className=="Advanced", verifyEqual(testCase,cfg.Competition.Payload.TotalMass_kg,0); end
    if className=="Regular"
        verifyFalse(testCase,isfield(cfg.Competition.Payload,'DragArticleTypes'));
    end
    clear cleanup
end
end



function testSavedSetupsPrepareForSeparateValidation(testCase)
restore=preserveSession; %#ok<NASGU>
for file=["SETUP/setupData_Excel_Template.mlx","SETUP/setupData_DATCOM.mlx"]
    receipt=executeSetupCode(readCode(file));
    verifyEqual(testCase,receipt.File,file);
    verifyEqual(testCase,receipt.Competition,"SAE AERO DESIGN");
    verifyEqual(testCase,receipt.BaseAircraft.initial.Mass.GrossTO, ...
        receipt.BaseAircraft.initial.Mass.Empty+receipt.BaseAircraft.initial.Mass.Payload,'AbsTol',1e-10);
    verifyEmpty(testCase,fieldnames(aircraftConfigurationSession('get')));
    verifyError(testCase,@()stageMissionConfiguration('FlightSimualtion'),'MissionLoading:PrepareAgain');
end
end

function testSetupFromHelperExecutionContext(testCase)
% Live Editor's Run button can execute in a temporary helper, unlike run(file).
% The recorded source must be explicit, never inferred from that helper name.
restore=preserveSession; %#ok<NASGU>
for file=["SETUP/setupData_Excel_Template.mlx","SETUP/setupData_DATCOM.mlx"]
    code=readCode(file);
    receipt=executeSetupCode(code);
    verifyEqual(testCase,receipt.File,file);
    verifyTrue(testCase,ismember(file,receipt.SourceFiles.Path));
    verifyFalse(testCase,any(contains(receipt.SourceFiles.Path,'LiveEditorEvaluationHelper')));
end
end

function testSyntheticExampleAndAppSteps(testCase)
restore=preserveSession; %#ok<NASGU>
root=submissionProjectRoot;
mainDraft="Submission/submissionInfo.json";
before="";
if isfile(fullfile(root,mainDraft)), before=submissionFileHash(mainDraft); end
setupBefore=aircraftSetupSession('get'); cfgBefore=aircraftConfigurationSession('get');
example=FlightWorkflowTestSupport.createSubmissionExample;
cleanup=onCleanup(@()removeExample(example));
verifyEqual(testCase,aircraftSetupSession('get'),setupBefore);
verifyEqual(testCase,aircraftConfigurationSession('get'),cfgBefore);
if strlength(before)>0, verifyEqual(testCase,submissionFileHash(mainDraft),before);
else, verifyFalse(testCase,isfile(fullfile(root,mainDraft))); end
info=loadSubmissionInfo(example.DraftFile);
verifyFalse(testCase,validateSubmissionInfo(info).Ready);
verifyEmpty(testCase,info.Flights);
verifyTrue(testCase,startsWith(example.FlightFile,"Results/"));
flight=readSubmissionFlight(example.FlightFile);
verifyTrue(testCase,flight.IsSynthetic);
verifyEqual(testCase,flight.Analysis.Status,"No takeoff detected");
verifyFalse(testCase,flight.Analysis.Scoring.Official.EligibleForScore);
verifyEqual(testCase,flight.Configuration.Environment.Name,"Synthetic example - sea level standard");
cfg=loadAircraftConfiguration(example.ConfigurationFile);
rebuilt=rebuildAircraftFromSetup(cfg,Trusted=true);
verifyEqual(testCase,rebuilt.Fingerprint,cfg.Fingerprint);
model=SubmissionWorkflow.Models.SubmissionModel;
vm=SubmissionWorkflow.ViewModels.SubmissionViewModel(model);
closer=onCleanup(@()closeModels(vm,model));
for field=["Name","University","Country","Number"]
    vm.setTeam(field,info.Team.(field));
end
vm.setCompetition("SAE Aero Design East","Advanced");
vm.next; verifyEqual(testCase,vm.Step,2);
vm.chooseSetup(example.SetupFile);
vm.next; verifyEqual(testCase,vm.Step,3);
verifyFalse(testCase,any(model.Flights.File==example.FlightFile));
verifyError(testCase,@()vm.inspectMission(1,example.FlightFile),'Submission:MissionEnvironment');
verifyFalse(testCase,vm.displayState().CanExport);
verifyError(testCase,@()planProjectPackage("submission",SubmissionInfoFile=example.DraftFile), ...
    'ProjectPackage:SubmissionNotReady');
public=planProjectPackage("public");
verifyFalse(testCase,any(startsWith(public.Files.Path,"Submission/")));
end

function code=readCode(file)
absolute=fullfile(submissionProjectRoot,file);
documents=matlab.desktop.editor.getAll;
alreadyOpen=any(strcmp(string({documents.Filename}),absolute));
doc=matlab.desktop.editor.openDocument(absolute);
assert(~doc.Modified,'Save the page before running native workflow tests.');
code=doc.Text;
if ~alreadyOpen, doc.close; end
end

function configuration=executePage(code,aircraft)
% Execute reviewed project source only, without changing the saved page or base workspace.
[geometry,mass,initial,aeroData,propulsionData,actuatorData,simulation]=aircraftWorkspaceValues(aircraft); %#ok<ASGLU>
% Synthetic loaded properties, never written into team Live Scripts.
code=strrep(code,'"Select loading method"','"Team supplied"');
code=regexprep(code,'(validationInputs\.\w+\.Mode\s*=\s*)"Use setup \(same loading\)";','$1"Team supplied";');
code=strrep(code,'"[null,null,null]"','"[0.21,0,0.006]"');
code=strrep(code,'"[[null,0,0],[0,null,0],[0,0,null]]"','"[[0.04,0,0.0007],[0,0.085,0],[0.0007,0,0.11]]"');
evalc(code);
configuration=aircraftConfigurationSession('get');
end

function receipt=executeSetupCode(code)
geometry=struct; initial=struct; aeroData=struct; propulsionData=struct;
evalc(code);
receipt=aircraftSetupSession('get');
end

function [aircraft,receipt]=sample
run(fullfile(submissionProjectRoot,'Support','Tests','Fixtures','setupSubmissionExample.m'));
aircraft=setupAircraft;
aircraft.initial.Mass.Payload=0;
aircraft.initial.Mass.GrossTO=aircraft.initial.Mass.Empty;
aircraft.initial.MassPropertiesReference="Unloaded";
receipt=aircraftSetupSession('get');
end

function cleanup=preserveSession
setup=aircraftSetupSession('get'); cfg=aircraftConfigurationSession('get');
cleanup=onCleanup(@()restoreSession(setup,cfg));
end
function restoreSession(setup,cfg)
aircraftSetupSession('set',setup); aircraftConfigurationSession('set',cfg);
end
function removeExample(example)
for file=[example.FlightFile,example.DraftFile,example.ConfigurationFile]
    removeFile(file);
end
end
function removeFile(file)
root=submissionProjectRoot;
target=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,file))));
assert(startsWith(lower(target),lower(root+filesep)));
if isfile(target), delete(target); end
end
function closeModels(vm,model)
delete(vm); delete(model);
end
