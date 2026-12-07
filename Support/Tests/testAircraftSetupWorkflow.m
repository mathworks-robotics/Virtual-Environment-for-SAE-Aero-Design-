function tests=testAircraftSetupWorkflow
%TESTAIRCRAFTSETUPWORKFLOW Provenance and submission association regressions.
tests=functiontests(localfunctions);
end

function testLegacyDraftMigrationPreservesReferences(testCase)
info=newSubmissionInfo; info.Team.Number="0307";
info.Configuration=struct('File',"Configurations/Configuration_old.mat",'ID',"Configuration_old");
info.Flights=struct('File',"Submission/SeaLevelStandard/Run_old.mat",'RunID',"Run_old");
info=rmfield(info,{'AircraftSetup','Assets'}); info.SchemaVersion=1;
info.Competition=rmfield(info.Competition,'Event');
result=validateSubmissionInfo(info,CheckFiles=false);
verifyTrue(testCase,ismember("AircraftSetup.File",result.Issues.Field));
% Legacy drafts load without pretending their setup has been selected.
root=submissionProjectRoot;
file="Submission/SetupMigration_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-')+".json";
cleanup=onCleanup(@()removeFile(root,file));
saveSubmissionInfo(info,File=file,Confirm="save",RequireNew=true);
loaded=loadSubmissionInfo(file);
verifyEqual(testCase,loaded.SchemaVersion,4);
verifyEqual(testCase,loaded.Competition.Event,"");
verifyEqual(testCase,loaded.Team.Number,"0307");
verifyEqual(testCase,loaded.Configuration,info.Configuration);
verifyEqual(testCase,loaded.Flights,info.Flights);
end

function testAutomaticValidationAndReuse(testCase)
[aircraft,competition,restore]=fixture; %#ok<ASGLU>
before=dir(fullfile(submissionProjectRoot,'Submission','**','*'));
before=before(~[before.isdir]);
cfg=completeAircraftValidation(aircraft,competition);
cleanup=onCleanup(@()removeFile(submissionProjectRoot,cfg.SavedFile));
again=completeAircraftValidation(aircraft,competition);
verifyEqual(testCase,again.ConfigurationID,cfg.ConfigurationID);
verifyEqual(testCase,cfg.SetupFile,"SETUP/setupData_Excel_Template.mlx");
verifyEqual(testCase,aircraftConfigurationStatus(cfg).Status,"Current");
after=dir(fullfile(submissionProjectRoot,'Submission','**','*'));
verifyEqual(testCase,after(~[after.isdir]),before);
found=findValidatedAircraftSetup(cfg.SetupFile,competition);
verifyEqual(testCase,found.ConfigurationID,cfg.ConfigurationID);
verifyError(testCase,@()rebuildAircraftFromSetup(cfg),'AircraftSetup:TrustRequired');
end

function testChangedValuesAndFailedSetupCannotValidate(testCase)
[aircraft,competition,restore]=fixture; %#ok<ASGLU>
aircraft.geometry.Area=aircraft.geometry.Area*2;
verifyError(testCase,@()completeAircraftValidation(aircraft,competition),'AircraftSetup:ValuesChanged');
aircraftSetupSession('clear');
verifyEmpty(testCase,fieldnames(aircraftConfigurationSession('get')));
verifyError(testCase,@()completeAircraftValidation(aircraft,competition),'AircraftSetup:RunSetupFirst');
end

function testChangedSourceReceiptCannotValidate(testCase)
[aircraft,competition,restore]=fixture; %#ok<ASGLU>
receipt=aircraftSetupSession('get'); receipt.SourceIdentity.SHA256(1)="changed";
aircraftSetupSession('set',receipt);
verifyError(testCase,@()completeAircraftValidation(aircraft,competition),'AircraftSetup:SourcesChanged');
end

function testReferenceIncludesExplicitInputsAndModel(testCase)
[aircraft,competition,restore]=fixture; %#ok<ASGLU>
cfg=createAircraftConfiguration(aircraft,competition,"DATCOM", ...
    SourceFiles=["Example/astdatcom.out";"Example/Example_AircraftData.xlsx"]);
ref=aircraftSetupReference(cfg);
verifyEqual(testCase,ref.Workflow,"DATCOM");
verifyEqual(testCase,ref.File,"SETUP/setupData_DATCOM.mlx");
verifyEqual(testCase,numel(ref.InputFiles),2);
verifyEqual(testCase,ref.ModelFile,"Simulation/FlightSimualtion.slx");
verifyEqual(testCase,ref.Subsystem,"Aircraft Dynamics");
end

function testVITIdentityAndSetupSelection(testCase)
[aircraft,competition,restore]=fixture; %#ok<ASGLU>
competition=struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',"Advanced");
cfg=completeAircraftValidation(aircraft,competition);
cleanup=onCleanup(@()removeFile(submissionProjectRoot,cfg.SavedFile));
model=SubmissionWorkflow.Models.SubmissionModel;
vm=SubmissionWorkflow.ViewModels.SubmissionViewModel(model);
closer=onCleanup(@()closeModels(vm,model));
vm.setTeam("Name","VIT Falcons");
vm.setTeam("University","Vellore institute of Technology");
vm.setTeam("Country","India"); vm.setTeam("Number","307");
vm.setCompetition("SAE Aero Design East","Advanced"); vm.next;
verifyEqual(testCase,vm.Step,2);
vm.chooseSetup(cfg.SetupFile);
verifyEqual(testCase,model.Info.AircraftSetup.File,cfg.SetupFile);
verifyEqual(testCase,model.Info.Configuration.ID,cfg.ConfigurationID);
vm.next; verifyEqual(testCase,vm.Step,3);
vm.back; vm.back;
verifyEqual(testCase,model.Info.Team.Name,"VIT Falcons");
verifyEqual(testCase,model.Info.Team.Number,"307");
verifyFalse(testCase,vm.displayState().CanExport);
end

function [aircraft,competition,restore]=fixture
previousSetup=aircraftSetupSession('get'); previous=aircraftConfigurationSession('get');
restore=onCleanup(@()restoreSession(previousSetup,previous));
[geometry,initial,aeroData,propulsionData]=FlightWorkflowTestSupport.createSubmissionExampleAircraft;
aircraft=struct('geometry',geometry,'initial',initial, ...
    'aeroData',aeroData,'propulsionData',propulsionData);
competition=struct('Name',"SAE AERO DESIGN",'Class',"Advanced",'Year',2027);
recordAircraftSetup("Excel","SETUP/setupData_Excel_Template.mlx",aircraft, ...
    SourceFiles="Example/Example_AircraftData.xlsx");
end

function restoreSession(setup,configuration)
aircraftSetupSession('set',setup); aircraftConfigurationSession('set',configuration);
end
function closeModels(vm,model)
delete(vm); delete(model);
end
function removeFile(root,file)
target=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,file))));
assert(startsWith(lower(target),lower(root+filesep)));
if isfile(target), delete(target); end
end
