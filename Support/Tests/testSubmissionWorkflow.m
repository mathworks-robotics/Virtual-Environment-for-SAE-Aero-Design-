function tests = testSubmissionWorkflow
%TESTSUBMISSIONWORKFLOW Synthetic records only; no simulation or team draft edits.
tests = functiontests(localfunctions);
end

function testExplicitFlightOriginIsNotReportedMissing(testCase)
detail="Main-model dynamics simulation using recorded automated command replay; not human flown";
verifyEqual(testCase,submissionFlightOrigin(struct('IsSynthetic',false,'DataOrigin',detail)),detail);
verifyEqual(testCase,submissionFlightOrigin(struct),"Origin not recorded");
verifyTrue(testCase,startsWith(submissionFlightOrigin( ...
    struct('IsSynthetic',true,'DataOrigin',detail)),"Synthetic"));
end

function testEmptyDraftAndCancelAreReadOnly(testCase)
root = submissionProjectRoot;
before = submissionSnapshot(root);
info = newSubmissionInfo;
verifyEmpty(testCase,info.Flights);
verifyEqual(testCase,info.Competition.Event,"");
verifyFalse(testCase,isfield(info,'Video'));
verifyEqual(testCase,saveSubmissionInfo(info,Confirm="cancel"),"");
result = validateSubmissionInfo(info,CheckFiles=false);
verifyFalse(testCase,result.Ready);
verifyTrue(testCase,ismember("Team.Name",result.Issues.Field));
verifyEqual(testCase,submissionSnapshot(root),before);
end

function testDefaultModelStartsBlankWithoutWriting(testCase)
root=submissionProjectRoot;
before=submissionSnapshot(root);
workspace=evalin('base','who');
model=SubmissionWorkflow.Models.SubmissionModel;
testCase.addTeardown(@delete,model);
verifyEqual(testCase,model.Info,newSubmissionInfo);
verifyEqual(testCase,model.SavedFile,"");
verifyEqual(testCase,model.DraftSHA256,"");
verifyFalse(testCase,model.Dirty);
verifyEmpty(testCase,fieldnames(model.Configuration));
verifyEmpty(testCase,model.RuleChecks);
verifyFalse(testCase,any(model.Flights.Selected));
verifyFalse(testCase,isfile(fullfile(root,model.DraftFile)));
model.reloadDraft;
verifyEqual(testCase,model.Info,newSubmissionInfo);
verifyEqual(testCase,submissionSnapshot(root),before);
verifyEqual(testCase,evalin('base','who'),workspace);
end

function testFreshDraftSavePreservesPreviousSubmission(testCase)
root=submissionProjectRoot;
before=submissionSnapshot(root);
model=SubmissionWorkflow.Models.SubmissionModel;
testCase.addTeardown(@delete,model);
file=model.DraftFile;
assertFalse(testCase,isfile(fullfile(root,file)));
cleanup=onCleanup(@()removeFiles(root,[file;replace(file,'.json','.previous.json')]));
model.setTeam("Name","Fresh entry");
model.setTeam("Number","0307");
model.setCompetition("SAE Aero Design East","Micro");
model.saveDraft;
verifyEqual(testCase,model.SavedFile,file);
verifyFalse(testCase,model.Dirty);
expected=model.Info;
reopened=SubmissionWorkflow.Models.SubmissionModel(file);
testCase.addTeardown(@delete,reopened);
verifyEqual(testCase,reopened.Info,expected);
fresh=SubmissionWorkflow.Models.SubmissionModel;
testCase.addTeardown(@delete,fresh);
verifyEqual(testCase,fresh.Info,newSubmissionInfo);
verifyNotEqual(testCase,fresh.DraftFile,file);
verifyFalse(testCase,isfile(fullfile(root,fresh.DraftFile)));
clear cleanup
verifyEqual(testCase,submissionSnapshot(root),before);
end

function testFreshDraftConcurrentCreationIsProtected(testCase)
root=submissionProjectRoot;
model=SubmissionWorkflow.Models.SubmissionModel;
testCase.addTeardown(@delete,model);
file=model.DraftFile;
assertFalse(testCase,isfile(fullfile(root,file)));
testCase.addTeardown(@removeFiles,root,file);
other=newSubmissionInfo;
other.Team.Name="Another editor";
saveSubmissionInfo(other,File=file,Confirm="save",RequireNew=true);
hash=submissionFileHash(file);
model.setTeam("Name","Do not overwrite");
verifyError(testCase,@()model.saveDraft,'Submission:DraftChanged');
verifyEqual(testCase,submissionFileHash(file),hash);
end

function testNativeLaunchStartsBlankAndExplicitDraftRestores(testCase)
root=submissionProjectRoot;
before=submissionSnapshot(root);
workspace=evalin('base','who');
app=prepareSubmission;
testCase.addTeardown(@closeCleanApp,app);
for name=["TeamNameField","UniversityField","TeamNumberField"]
    verifyEqual(testCase,string(app.(name).Value),"");
end
verifyEqual(testCase,string(app.CompetitionDropDown.Value),"Select Competition");
verifyEqual(testCase,string(app.ClassDropDown.Value),"Select class");
verifyEqual(testCase,string(app.ClassDropDown.Enable),"off");
verifyFalse(testCase,any(app.FlightTable.Data.Selected));
verifyEmpty(testCase,app.RuleTable.Data);
verifyEmpty(testCase,app.PackageTable.Data);
verifyEqual(testCase,app.RootGrid.RowHeight,{70,'1x',80});
verifyTrue(testCase,startsWith(string(app.StepLabel.Text),"Step 1"));
closeCleanApp(app);
verifyEqual(testCase,submissionSnapshot(root),before);
% Exercise the formerly special-cased default path without editing it.
file="Submission/submissionInfo.json";
if isfile(fullfile(root,file))
    expected=loadSubmissionInfo(file);
    app=prepareSubmission(DraftFile=file);
    testCase.addTeardown(@closeCleanApp,app);
    verifyEqual(testCase,string(app.TeamNameField.Value),expected.Team.Name);
    verifyEqual(testCase,string(app.TeamNumberField.Value),expected.Team.Number);
    verifyEqual(testCase,sum(app.FlightTable.Data.Selected),numel(expected.Flights));
    verifyTrue(testCase,contains(string(app.UIFigure.Name),file));
    closeCleanApp(app);
end
verifyEqual(testCase,submissionSnapshot(root),before);
verifyEqual(testCase,evalin('base','who'),workspace);
end

function closeCleanApp(app)
if isvalid(app), close(app.UIFigure); end
end

function snapshot=submissionSnapshot(root)
% Windows may publish delayed directory timestamps from an earlier test.
% Compare paths and file contents, not unrelated directory timestamp changes.
entries=dir(fullfile(root,'Submission','**','*'));
paths=strings(numel(entries),1); hashes=paths;
for k=1:numel(entries)
    paths(k)=string(fullfile(entries(k).folder,entries(k).name));
    if ~entries(k).isdir, hashes(k)=submissionFileHash(paths(k)); end
end
snapshot=table(paths,[entries.isdir].',hashes,'VariableNames',{'Path','IsFolder','SHA256'});
end

function testSchemaAndMetadataPaths(testCase)
info = newSubmissionInfo;
info.SchemaVersion=99;
verifyError(testCase,@()validateSubmissionInfo(info),'Submission:UnsupportedSchema');
info = newSubmissionInfo; info.Team.Number=12;
verifyError(testCase,@()validateSubmissionInfo(info),'Submission:InvalidMetadata');
info=newSubmissionInfo; info.UnreviewedAttachment="private-file";
verifyError(testCase,@()validateSubmissionInfo(info),'Submission:InvalidMetadata');
verifyError(testCase,@()saveSubmissionInfo(newSubmissionInfo,Confirm="save", ...
    File="Submission/../draft.json"),'Submission:InvalidMetadataPath');
end

function testLegacyDraftMigrationDoesNotGuessEvent(testCase)
root=submissionProjectRoot;
before=submissionSnapshot(root);
for schema=[1,2]
    legacy=newSubmissionInfo;
    legacy=rmfield(legacy,'Assets');
    legacy.SchemaVersion=schema;
    legacy.Competition=rmfield(legacy.Competition,'Event');
    legacy.Team.Name="Keep my name";
    if schema==1, legacy=rmfield(legacy,'AircraftSetup'); end
    result=validateSubmissionInfo(legacy,CheckFiles=false);
    verifyTrue(testCase,ismember("Competition.Event",result.Issues.Field));
    verifyEqual(testCase,legacy.Team.Name,"Keep my name");
    verifyFalse(testCase,isfield(legacy.Competition,'Event'));
end
verifyEqual(testCase,submissionSnapshot(root),before);
older=newSubmissionInfo; older.Team.Country="India"; % Saved before Country was removed.
older=WorkflowSupportInternal.normalizeSubmissionInfo(older);
verifyFalse(testCase,isfield(older.Team,'Country'));
current=newSubmissionInfo;
current.Competition=rmfield(current.Competition,'Event');
verifyError(testCase,@()validateSubmissionInfo(current,CheckFiles=false),'Submission:InvalidMetadata');
end

function testArchiveNamesAndSafeTokens(testCase)
info=newSubmissionInfo;
info.Competition.Class="Micro";
info.Competition.Event="East";
info.Team.Name="TeamAlpha";
info.Team.Number="301";
original=info;
verifyEqual(testCase,submissionArchiveName(info,datetime(2026,10,15)), ...
    "East_Micro_301_TeamAlpha_Oct15.zip");
verifyEqual(testCase,info,original);
info.Competition.Event="West";
info.Team.Name="../Team Alpha:<>/\\?*";
info.Team.Number="0301";
verifyEqual(testCase,submissionArchiveName(info,datetime(2026,1,5)), ...
    "West_Micro_0301_TeamAlpha_Jan05.zip");
info.Competition.Event="";
verifyError(testCase,@()submissionArchiveName(info),'Submission:EventRequired');
info.Competition.Event="West";
info.Competition.Class="Select class";
verifyError(testCase,@()submissionArchiveName(info),'Submission:ClassRequired');
info.Competition.Class="Micro";
info.Team.Name="../?*";
verifyError(testCase,@()submissionArchiveName(info),'Submission:InvalidPackageIdentity');
info.Team.Name="Alpha";
verifyError(testCase,@()submissionArchiveName(info,NaT),'Submission:InvalidPackagingDate');
end

function testWizardGatesAndSAESelection(testCase)
model = SubmissionWorkflow.Models.SubmissionModel;
vm = SubmissionWorkflow.ViewModels.SubmissionViewModel(model);
cleanup = onCleanup(@()deleteModels(vm,model));
for field=["Name","University","Number"], vm.setTeam(field,""); end
vm.next;
verifyEqual(testCase,vm.Step,1);
for field=["Name","University","Number"], vm.setTeam(field,"Test"); end
vm.setCompetition("Select Competition","Micro");
vm.next;
verifyEqual(testCase,vm.Step,1);
verifyTrue(testCase,ismember("Competition.Event",vm.Issues.Field));
vm.setCompetition("SAE Aero Design East","Micro");
verifyEqual(testCase,model.Info.Competition.Class,"Micro");
verifyEqual(testCase,model.Info.Competition.Name,"SAE AERO DESIGN");
verifyEqual(testCase,model.Info.Competition.Event,"East");
vm.next;
verifyEqual(testCase,vm.Step,2);
verifyTrue(testCase,model.Dirty);
verifyFalse(testCase,vm.displayState().CanExport);
verifyError(testCase,@()vm.preview(),'Submission:SaveDraftFirst');
verifyFalse(testCase,vm.Busy);
vm.back;
verifyEqual(testCase,vm.Step,1);
end

function testDraftRoundTripAndConcurrentSave(testCase)
root = submissionProjectRoot;
name = "DraftTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
file = "Submission/"+name+".json";
cleanup = onCleanup(@()removeFiles(root,[file;"Submission/"+name+".previous.json"]));
info = newSubmissionInfo; info.Team.Number="007"; info.Competition.Event="West";
[saved,expected] = saveSubmissionInfo(info,File=file,Confirm="save",RequireNew=true);
verifyEqual(testCase,saved,file);
verifyEqual(testCase,loadSubmissionInfo(file),expected);
hash = submissionFileHash(file);
verifyError(testCase,@()saveSubmissionInfo(info,File=file,Confirm="save",RequireNew=true), ...
    'Submission:DraftChanged');
info.Team.Name="New name";
saveSubmissionInfo(info,File=file,Confirm="save",ExpectedSHA256=hash);
verifyError(testCase,@()saveSubmissionInfo(info,File=file,Confirm="save",ExpectedSHA256=hash), ...
    'Submission:DraftChanged');
verifyTrue(testCase,isfile(fullfile(root,"Submission/"+name+".previous.json")));
verifyEqual(testCase,loadSubmissionInfo(file).Team.Number,"007");
verifyEqual(testCase,loadSubmissionInfo(file).Competition.Event,"West");
end

function testEventDropdownPersistsAndPlaceholderBlocksNext(testCase)
root=submissionProjectRoot;
draft="Submission/EventUITest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-')+".json";
testCase.addTeardown(@removeFiles,root,[draft;replace(draft,'.json','.previous.json')]);
app=SubmissionWorkflow.Views.SubmissionProcess;
testCase.addTeardown(@deleteIfValid,app);
app.openDraft(draft);
verifyEqual(testCase,app.CompetitionDropDown.Value,'Select Competition');
verifyEqual(testCase,string(app.CompetitionDropDown.Enable),"on");
verifyEqual(testCase,string(app.ClassDropDown.Enable),"off");
app.CompetitionDropDown.Value='SAE Aero Design West';
feval(app.CompetitionDropDown.ValueChangedFcn,app.CompetitionDropDown,[]);
app.ClassDropDown.Value='Micro';
feval(app.ClassDropDown.ValueChangedFcn,app.ClassDropDown,[]);
verifyEqual(testCase,app.CompetitionDropDown.Value,'SAE Aero Design West');
feval(app.SaveDraftButton.ButtonPushedFcn,app.SaveDraftButton,[]);
saved=loadSubmissionInfo(draft);
verifyEqual(testCase,saved.Competition.Event,"West");
verifyEqual(testCase,saved.Competition.Name,"SAE AERO DESIGN");
verifyEqual(testCase,saved.Competition.Class,"Micro");
delete(app);
app=SubmissionWorkflow.Views.SubmissionProcess;
testCase.addTeardown(@deleteIfValid,app);
app.openDraft(draft);
verifyEqual(testCase,app.CompetitionDropDown.Value,'SAE Aero Design West');
verifyEqual(testCase,app.ClassDropDown.Value,'Micro');
app.CompetitionDropDown.Value='Select Competition';
feval(app.CompetitionDropDown.ValueChangedFcn,app.CompetitionDropDown,[]);
feval(app.NextButton.ButtonPushedFcn,app.NextButton,[]);
verifyTrue(testCase,startsWith(string(app.StepLabel.Text),"Step 1"));
end

function deleteIfValid(object)
if isvalid(object), delete(object); end
end

function testNonpassingMissionReadinessWithoutExport(testCase)
testCase.addTeardown(@verifyStorageFolders,testCase,submissionProjectRoot);
[info,~,cleanup]=missionFixture(testCase); %#ok<ASGLU>
result=validateSubmissionInfo(info);
verifyTrue(testCase,result.Ready,strjoin(result.Issues.Message));
verifyEqual(testCase,result.ConfigurationSummary.DesignStatus,"Incomplete");
verifyEqual(testCase,string({result.FlightSummary.FlightStatus}),["Incomplete","Incomplete"]);
cfg=loadAircraftConfiguration(info.Configuration.File);
verifyFalse(testCase,isempty(cfg.Validation.Report.EvidenceRequired));
end

function testLinkedNonpassingFlightCanBePackaged(testCase)
[info,record,cleanup] = missionFixture(testCase); %#ok<ASGLU>
result = validateSubmissionInfo(info);
verifyTrue(testCase,result.Ready,strjoin(result.Issues.Message));
verifyEqual(testCase,result.ConfigurationSummary.DesignStatus,"Incomplete");
verifyEqual(testCase,string({result.FlightSummary.FlightStatus}),["Incomplete","Incomplete"]);
file = "Submission/"+record.RunID+".json";
saveSubmissionInfo(info,File=file,Confirm="save",RequireNew=true);
plan = planProjectPackage("submission",SubmissionInfoFile=file);
verifyTrue(testCase,plan.ExportReady);
verifyEqual(testCase,readSubmissionFlight(info.Flights(1).File).Configuration.Model.FileSHA256,"earlier-model-save");
verifyTrue(testCase,ismember(file,plan.Files.Path));
verifyEqual(testCase,string({plan.FlightSummary.FlightStatus}),["Incomplete","Incomplete"]);
verifyEqual(testCase,plan.SubmissionCompetition.Event,"East");
verifyTrue(testCase,startsWith(plan.ArchiveName,"East_Advanced_007_Synthetictest_"));
west=info; west.Competition.Event="West";
verifyFalse(testCase,validateSubmissionInfo(west).Ready); % East flight/report cannot be relabeled West.
verifyError(testCase,@()planProjectPackage("submission",SubmissionInfoFile=file, ...
    FlightFiles="Submission/Other/Run_Other.mat"),'ProjectPackage:SelectionMismatch');
end

function testReviewPageButtonsAndResumedSession(testCase)
[info,record,cleanup]=missionFixture(testCase); %#ok<ASGLU>
draft="Submission/"+record.RunID+".json";
saveSubmissionInfo(info,File=draft,Confirm="save",RequireNew=true);
app=prepareSubmission(DraftFile=draft);
testCase.addTeardown(@deleteIfValid,app);
verifyEqual(testCase,app.SaveDraftButton.Parent,app.FooterGrid);
for step=1:3, feval(app.NextButton.ButtonPushedFcn,app.NextButton,[]); end
verifyTrue(testCase,startsWith(string(app.StepLabel.Text),"Step 4"));
verifyEqual(testCase,app.SaveDraftButton.Parent,app.ReviewToolbar);
verifyEqual(testCase,[app.SaveDraftButton.Layout.Column,app.PreviewButton.Layout.Column, ...
    app.ExportButton.Layout.Column],1:3);
feval(app.BackButton.ButtonPushedFcn,app.BackButton,[]);
verifyEqual(testCase,app.SaveDraftButton.Parent,app.FooterGrid);
% Exporting closes the project and its apps; the session continues in a new one.
model=SubmissionWorkflow.Models.SubmissionModel(draft);
session=SubmissionWorkflow.ViewModels.SubmissionViewModel(model);
for step=1:3, session.next; end
app.resume(session);
verifyTrue(testCase,startsWith(string(app.StepLabel.Text),"Step 4"));
verifyEqual(testCase,string(app.TeamNameField.Value),info.Team.Name);
delete(app);
verifyWarningFree(testCase,@()session.back()); % A closed view is ignored.
delete(session); delete(model);
end

function testMetadataAndFlightMismatchBlockExport(testCase)
[info,~,cleanup] = fixture; %#ok<ASGLU>
other=info; other.Configuration.ID="Configuration_Wrong";
verifyFalse(testCase,validateSubmissionInfo(other).Ready);
other=info; other.Competition.Name="SAE AERO DESIGN"; other.Competition.Class="Micro";
verifyFalse(testCase,validateSubmissionInfo(other).Ready);
other=info; other.Flights(2)=other.Flights(1);
verifyFalse(testCase,validateSubmissionInfo(other).Ready);
end

function testNamedArchiveRoundTripAndRepeatBuild(testCase)
requireSavedProject(testCase);
[info,record,cleanup]=missionFixture(testCase); %#ok<ASGLU>
root=submissionProjectRoot;
draft="Submission/"+record.RunID+".json";
saveSubmissionInfo(info,File=draft,Confirm="save",RequireNew=true);
first=buildProjectPackage("submission",SubmissionInfoFile=draft,Confirm="build");
testCase.addTeardown(@removeTestPackage,root,first.Archive);
verifyEqual(testCase,string(WorkflowSupportInternal.LocalRuntime.basename(char(first.Archive))),first.ArchiveName);
verifyTrue(testCase,startsWith(first.ArchiveName,"East_Advanced_007_Synthetictest_"));
before=submissionFileHash(first.Archive);
verifyError(testCase,@()buildProjectPackage("submission",SubmissionInfoFile=draft,Confirm="build"), ...
    'ProjectPackage:DestinationExists');
verifyEqual(testCase,submissionFileHash(first.Archive),before);
verifyError(testCase,@()buildProjectPackage("submission",SubmissionInfoFile=draft,Confirm="build", ...
    Replace=true,ExpectedArchiveSHA256="stale"),'ProjectPackage:ArchiveChanged');
second=buildProjectPackage("submission",SubmissionInfoFile=draft,Confirm="build", ...
    Replace=true,ExpectedArchiveSHA256=before);
testCase.addTeardown(@removeTestPackage,root,second.Archive);
verifyEqual(testCase,first.Archive,second.Archive);
verifyEqual(testCase,string(fileparts(second.Archive)),fullfile(root,'Submission','Packages'));
manifest=jsondecode(WorkflowSupportInternal.LocalRuntime.archiveText(second.Archive,'packageManifest.json'));
verifyEqual(testCase,string(manifest.ArchiveName),second.ArchiveName);
verifyEqual(testCase,string(manifest.SubmissionCompetition.Event),"East");
verifyTrue(testCase,all(string({manifest.FlightSummary.DesignStatus})=="Incomplete"));
verifyEqual(testCase,string({manifest.FlightSummary.RecordedModelSaveState}), ...
    ["No unsaved changes","Unsaved changes"]);
verifyEqual(testCase,submissionProjectRoot,root);
verifyFalse(testCase,isappdata(groot,'VirtualEnvironmentPackaging')); % Normal startup is restored.
end

function removeTestPackage(root,archive)
folder=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fileparts(archive))));
packageRoot=fullfile(root,'Submission','Packages');
assert(strcmpi(folder,packageRoot));
[~,name,extension]=fileparts(archive);
assert(startsWith(name,"East_Advanced_007_Synthetictest_") && extension==".zip");
if isfile(archive), delete(archive); end
end

function test2027UnsavedModelAcceptedAndUnlinkedFlightRejected(testCase)
[info,~,cleanup] = missionFixture(testCase); %#ok<ASGLU>
result=validateSubmissionInfo(info);
verifyTrue(testCase,result.Ready,strjoin(result.Issues.Message));
verifyEqual(testCase,string({result.FlightSummary.RecordedModelSaveState}), ...
    ["No unsaved changes","Unsaved changes"]);
record=readSubmissionFlight(info.Flights(2).File);
verifyTrue(testCase,record.Configuration.Model.UnsavedChanges);
verifyTrue(testCase,any(contains(submissionFlightSummary(record),"had unsaved changes")));
verifyError(testCase,@()inspectSubmissionMission(info,1,info.Flights(2).File),'Submission:MissionEnvironment');
verifyEqual(testCase,recordedModelSaveState(rmfield(record.Configuration,'Model')),"Not recorded");
cfg=loadAircraftConfiguration(info.Configuration.File);
record.Configuration=rmfield(record.Configuration,'ConfigurationLink');
verifyEqual(testCase,compareFlightConfiguration(cfg,record).Status,"Unlinked recording");
source=string(tempname)+".mat";
testCase.addTeardown(@removeExternalFixture,source);
flightRecord=record; %#ok<NASGU>
save(source,'flightRecord','-v7.3');
verifyError(testCase,@()inspectSubmissionMission(info,2,source),'Submission:FlightConfigurationMismatch');
end

function testFlightSelectionAndRefreshPreserveDraft(testCase)
[info,~,cleanup] = fixture; %#ok<ASGLU>
model = SubmissionWorkflow.Models.SubmissionModel;
vm = SubmissionWorkflow.ViewModels.SubmissionViewModel(model);
closer = onCleanup(@()deleteModels(vm,model));
vm.chooseConfiguration(info.Configuration.File);
verifyFalse(testCase,any(model.Flights.File==info.Flights.File)); % No auto-discovery of legacy candidates.
before=model.Info;
vm.refresh;
verifyEqual(testCase,model.Info,before);
verifyTrue(testCase,isfile(fullfile(submissionProjectRoot,info.Flights.File)));
end

function [info,record,cleanup]=missionFixture(testCase)
% Transaction tests require a clean checkout. Never replace team assets.
root=submissionProjectRoot; paths=submissionAssetPaths;
for folder=[paths.FlightFolder,paths.ReportFolder]
    entries=dir(fullfile(root,folder));
    entries=entries(~ismember({entries.name},{'.','..'}));
    assumeEmpty(testCase,entries,'Run asset-writing integration tests in a clean project copy.');
end
[info,record,cleanup]=fixture;
original=info.Flights.File;
testCase.addTeardown(@removeFiles,root,paths.MissionFiles);
for mission=1:2
    candidate=record;
    candidate.RunID=record.RunID+"_"+mission;
    % The pilot switched to the competition preset before the second run.
    candidate.Configuration.Model.UnsavedChanges=(mission==2);
    % Saving that switch changes the model file; Mission 01 must stay accepted.
    if mission==1, candidate.Configuration.Model.FileSHA256="earlier-model-save"; end
    candidate.Configuration.EnvironmentSelection=submissionMissionEnvironment(mission,"East");
    candidate.Configuration.SubmissionEnvironment="SeaLevelStandard";
    if mission==2, candidate.Configuration.SubmissionEnvironment="SAE_East"; end
    candidate.Configuration.Environment=struct('Name',candidate.Configuration.EnvironmentSelection);
    candidate.SavePurpose="analysis"; candidate.SavedForSubmission=false;
    flightRecord=candidate; %#ok<NASGU>
    save(fullfile(root,original),'flightRecord','-v7.3');
    before=submissionFileHash(original);
    info=importSubmissionMission(info,mission,original,Confirm="copy");
    verifyEqual(testCase,submissionFileHash(paths.MissionFiles(mission)),before);
    verifyEqual(testCase,readSubmissionFlight(paths.MissionFiles(mission)).RunID,candidate.RunID);
end
report=paths.ReportFolder+"/"+submissionIdentityName(info)+".pdf";
testCase.addTeardown(@removeFiles,root,report);
if ~isfolder(fullfile(root,paths.ReportFolder)), mkdir(fullfile(root,paths.ReportFolder)); end
fid=fopen(fullfile(root,report),'w'); fprintf(fid,'Filename-only test fixture, not a report.'); fclose(fid);
info=importSubmissionReport(info,fullfile(root,report),Confirm="copy");
end

function testMissionImportReplacementAndExternalSource(testCase)
testCase.addTeardown(@verifyStorageFolders,testCase,submissionProjectRoot);
[info,~,cleanup]=missionFixture(testCase); %#ok<ASGLU>
workspace=evalin('base','who');
file=string(tempname)+".mat";
testCase.addTeardown(@removeExternalFixture,file);
flightRecord=readSubmissionFlight(info.Flights(1).File);
flightRecord.RunID=flightRecord.RunID+"_new";
save(file,'flightRecord','-v7.3');
original=info; before=submissionFileHash(info.Flights(1).File);
[unchanged,preview]=importSubmissionMission(info,1,file);
verifyEqual(testCase,unchanged,info);
verifyEqual(testCase,submissionFileHash(info.Flights(1).File),before);
verifyError(testCase,@()importSubmissionMission(info,1,file,Confirm="copy"), ...
    'Submission:DestinationExists');
verifyError(testCase,@()importSubmissionMission(info,1,file,Confirm="copy",Replace=true, ...
    ExpectedDestinationSHA256="stale"),'Submission:AssetChanged');
verifyError(testCase,@()importSubmissionMission(info,1,file,Confirm="copy",Replace=true, ...
    ExpectedSourceSHA256="stale",ExpectedDestinationSHA256=before),'Submission:SourceChanged');
info=importSubmissionMission(info,1,file,Confirm="copy",Replace=true, ...
    ExpectedSourceSHA256=preview.SHA256,ExpectedDestinationSHA256=before);
verifyEqual(testCase,submissionFileHash(submissionAssetPaths().MissionFiles(1)),preview.SHA256);
verifyEqual(testCase,readSubmissionCandidate(file).RunID,flightRecord.RunID);
verifyTrue(testCase,validateSubmissionInfo(info).Ready);
verifyFalse(testCase,validateSubmissionInfo(original).Ready);
verifyEqual(testCase,evalin('base','who'),workspace);
end

function removeExternalFixture(file)
assert(startsWith(lower(file),lower(string(tempdir))) && endsWith(file,".mat"));
if isfile(file), delete(file); end
end

function testPackageEarlyCancellationLeavesNoArtifacts(testCase)
root=submissionProjectRoot;
before=dir(fullfile(root,'Work','Packages','**','*'));
verifyError(testCase,@()buildProjectPackage("public",Confirm="build",CancelFcn=@()true), ...
    'ProjectPackage:Cancelled');
verifyEqual(testCase,dir(fullfile(root,'Work','Packages','**','*')),before);
verifyEqual(testCase,submissionProjectRoot,root);
end

function testFileOnlyPreviewCannotExport(testCase)
[info,~,cleanup] = fixture; %#ok<ASGLU>
plan=planProjectPackage("submission",ConfigurationFile=info.Configuration.File, ...
    FlightFiles=info.Flights.File);
verifyFalse(testCase,plan.ExportReady);
verifyError(testCase,@()buildProjectPackage("submission", ...
    ConfigurationFile=info.Configuration.File,FlightFiles=info.Flights.File,Confirm="build"), ...
    'ProjectPackage:SubmissionMetadataRequired');
end

function testMidCopyCancellationRestoresProject(testCase)
requireSavedProject(testCase);
root=submissionProjectRoot;
before=dir(fullfile(root,'Work','Packages','**','Virtual_Environment_*.zip'));
reachedCopy=false;
verifyError(testCase,@()buildProjectPackage("public",Confirm="build", ...
    ProgressFcn=@observe,CancelFcn=@shouldCancel),'ProjectPackage:Cancelled');
verifyEqual(testCase,submissionProjectRoot,root);
verifyEqual(testCase,dir(fullfile(root,'Work','Packages','**','Virtual_Environment_*.zip')),before);
verifyEmpty(testCase,dir(fullfile(root,'Work','Packages','**','package.partial.zip')));
    function observe(fraction,~)
        if fraction>0, reachedCopy=true; end
    end
    function tf=shouldCancel
        tf=reachedCopy;
    end
end

function testCopyFailureRestoresProject(testCase)
requireSavedProject(testCase);
root=submissionProjectRoot;
before=dir(fullfile(root,'Work','Packages','**','Virtual_Environment_*.zip'));
verifyError(testCase,@()buildProjectPackage("public",Confirm="build", ...
    ProgressFcn=@failDuringCopy),'SubmissionTest:CopyFailure');
verifyEqual(testCase,submissionProjectRoot,root);
verifyEqual(testCase,dir(fullfile(root,'Work','Packages','**','Virtual_Environment_*.zip')),before);
verifyEmpty(testCase,dir(fullfile(root,'Work','Packages','**','package.partial.zip')));
end

function failDuringCopy(fraction,~)
if fraction>0, error('SubmissionTest:CopyFailure','Synthetic package-copy failure.'); end
end

function requireSavedProject(testCase)
checks=runChecks(currentProject);
unsaved=checks(strcmp(string({checks.ID}),"Project:Checks:UnsavedProjectFiles"));
assumeTrue(testCase,all([unsaved.Passed]), ...
    'Save modified project documents, including App Designer apps, to exercise package transactions.');
end

function [info,record,cleanup] = fixture
root=submissionProjectRoot;
previous=aircraftConfigurationSession('get');
[geometry,initial,aeroData,propulsionData]=FlightWorkflowTestSupport.createSubmissionExampleAircraft;
% This suite deliberately exercises a current but incomplete design receipt.
% Do not rely on retired inspection/history checks to make it incomplete.
propulsionData=rmfield(propulsionData,'batteryCapacity_mAh');
aircraft=struct('geometry',geometry,'initial',initial, ...
    'aeroData',aeroData,'propulsionData',propulsionData);
competition=struct('Name',"SAE AERO DESIGN",'Class',"Advanced",'Year',2027);
cfg=createAircraftConfiguration(aircraft,competition,"Excel", ...
    SourceFiles="Example/Example_AircraftData.xlsx");
evalc('cfg=validateAircraftConfiguration(cfg);');
runID="Run_Test_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
folder="Submission/WorkflowTest_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
cfgFile="Configurations/"+cfg.ConfigurationID+".mat";
flightFile=folder+"/"+runID+".mat";
cleanup=onCleanup(@()cleanupFixture(root,[cfgFile;flightFile;"Submission/"+runID+".json"],previous));
saveAircraftConfiguration(cfg,Confirm="save");
cfg=loadAircraftConfiguration(cfgFile);
mkdir(fullfile(root,folder));
snapshot=struct('Aircraft',aircraft,'Competition',competition, ...
    'ConfigurationLink',linkFlightConfiguration(aircraft,competition), ...
    'DesignValidation',cfg.Validation.Report,'Model', ...
    struct('FileSHA256',submissionFileHash("Simulation/FlightSimualtion.slx"),'UnsavedChanges',false));
record=struct('SchemaVersion',1,'RunID',runID,'SavedForSubmission',true, ...
    'SavePurpose',"submission",'SubmissionDirectory',folder,'DataStatus',"Available", ...
    'FlightData',table([0;1],VariableNames={'Time_s'}), ...
    'Analysis',struct('Status',"Incomplete"),'Configuration',snapshot);
info=newSubmissionInfo;
info.Team=struct('Name',"Synthetic test",'University',"Test",'Number',"007");
info.Competition=struct('Name',"SAE AERO DESIGN",'Class',"Advanced",'Year',2027,'Event',"East");
info.Configuration=struct('File',cfgFile,'ID',cfg.ConfigurationID);
info.AircraftSetup=aircraftSetupReference(cfg);
info.Flights=struct('RunID',runID,'File',flightFile);
writeRecord(info,record);
end

function writeRecord(info,flightRecord)
save(fullfile(submissionProjectRoot,info.Flights(1).File),'flightRecord','-v7.3');
end

function deleteModels(vm,model)
delete(vm); delete(model);
end

function cleanupFixture(root,files,previous)
aircraftConfigurationSession('set',previous);
removeFiles(root,files);
end

function removeFiles(root,files)
for file=files(:).'
    target=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,file))));
    assert(startsWith(lower(target),lower(root+filesep)));
    if isfile(target), delete(target); end
    folder=fileparts(target);
    relativeFolder=replace(extractAfter(folder,strlength(root)+1),'\','/');
    if ~ismember(relativeFolder,projectWorkspaceFolders) && ...
            isfolder(folder) && numel(dir(folder))==2
        rmdir(folder);
    end
end
end

function verifyStorageFolders(testCase,root)
verifyTrue(testCase,all(isfolder(fullfile(root,projectWorkspaceFolders))), ...
    'Test cleanup must preserve the designated student workspace folders.');
end
