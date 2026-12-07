function tests = testProjectPortability
%TESTPROJECTPORTABILITY Project identity, folder-independent IO and path guards.
tests = functiontests(localfunctions);
end

function testProjectIdentity(testCase)
info = virtualEnvironmentProjectInfo;
verifyEqual(testCase,info.RootFolder,submissionProjectRoot);
verifyEqual(testCase,info.ProjectFile,"Virtual_Environment.prj");
verifyEqual(testCase,info.InterfaceVersion,1);
verifyTrue(testCase,isfile(info.ProjectPath));
verifyFalse(testCase,isfile(fullfile(info.RootFolder,'RC_Demo.prj')));
verifyTrue(testCase,ismember(info.ProjectFile,projectPackageAllowlist));
end

function testRejectsRelativeProjectRoots(testCase)
verifyError(testCase,@()virtualEnvironmentProjectInfo('.'),'VirtualEnvironment:AbsoluteRootRequired');
verifyError(testCase,@()virtualEnvironmentProjectInfo(""),'VirtualEnvironment:AbsoluteRootRequired');
end

function testAbsolutePathSeparators(testCase)
root = submissionProjectRoot;
file = fullfile(root,'README.md');
verifyEqual(testCase,submissionRelativePath(file),"README.md");
verifyEqual(testCase,submissionRelativePath(replace(file,'\','/')),"README.md");
verifyError(testCase,@()submissionRelativePath(root+"_another/README.md"),'ProjectPackage:InvalidPath');
verifyError(testCase,@()submissionRelativePath(root+"/../README.md"),'ProjectPackage:InvalidPath');
end

function testDifferentWorkingFolder(testCase)
root = submissionProjectRoot;
previous = pwd;
restore = onCleanup(@()cd(previous));
cd(fullfile(root,'Example'));
verifyEqual(testCase,submissionProjectRoot,root);
verifyEqual(testCase,virtualEnvironmentProjectInfo().RootFolder,root);
verifyEqual(testCase,submissionRelativePath("README.md"),"README.md");
assertSubmissionDependencies;
plan = planProjectPackage("public");
verifyEqual(testCase,plan.RootFolder,root);
verifyTrue(testCase,ismember("Virtual_Environment.prj",plan.Files.Path));
end

function testRejectsShadowedBackendWithoutExecutingIt(testCase)
root = submissionProjectRoot;
model = SubmissionWorkflow.Models.SubmissionModel;
modelCleanup = onCleanup(@()delete(model));
fixture = fullfile(root,'work',"path_guard_"+string(WorkflowSupportInternal.LocalRuntime.uuid));
mkdir(fixture);
previous = pwd;
restore = onCleanup(@()removeFixture(fixture,root,previous));
writelines(["function varargout = saveSubmissionInfo(varargin)"; ...
    "error('Test:ShadowExecuted','Shadow must never execute.');";"end"], ...
    fullfile(fixture,'saveSubmissionInfo.m'));
cd(fixture);
verifyError(testCase,@()assertSubmissionDependencies,'Submission:DependencyShadowed');
verifyError(testCase,@()model.saveDraft,'Submission:DependencyShadowed');
verifyError(testCase,@()prepareSubmission,'Submission:DependencyShadowed');
end

function testEquivalentRecordsUseSaveOrderNotIdentifier(testCase)
root = submissionProjectRoot;
token = erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
setupFile = "Example/setupResolverTest_"+token+".m";
olderID = "Configuration_zz_"+token;
newerID = "Configuration_aa_"+token;
files = [setupFile,"Configurations/"+olderID+".mat","Configurations/"+newerID+".mat"];
setupBefore = aircraftSetupSession('get');
configurationBefore = aircraftConfigurationSession('get');
restore = onCleanup(@()restoreResolverFixture(root,files,token,setupBefore,configurationBefore));
writelines("% Synthetic provenance fixture; never executed.",fullfile(root,setupFile));
[geometry,initial,aeroData,propulsionData]=FlightWorkflowTestSupport.createSubmissionExampleAircraft;
aircraft=struct('geometry',geometry,'initial',initial, ...
    'aeroData',aeroData,'propulsionData',propulsionData);
competition = struct('Name',"SAE AERO DESIGN",'Class',"Advanced",'Year',2027);
recordAircraftSetup("Excel",setupFile,aircraft,SourceFiles="Example/Example_AircraftData.xlsx");
cfg = createAircraftConfiguration(aircraft,competition,"Excel", ...
    SetupFile=setupFile,SourceFiles="Example/Example_AircraftData.xlsx");
cfg.SetupProvenance = rmfield(aircraftSetupSession('get'),'Root');
cfg = validateAircraftConfiguration(cfg);
cfg.ConfigurationID = olderID;
olderFile = saveAircraftConfiguration(cfg,Confirm="save");
WorkflowSupportInternal.LocalRuntime.setModifiedEpoch(olderFile,1000);
cfg.ConfigurationID = newerID;
saveAircraftConfiguration(cfg,Confirm="save");
aircraftConfigurationSession('clear');
resolved = findValidatedAircraftSetup(setupFile,competition);
verifyEqual(testCase,resolved.ConfigurationID,newerID);
% An explicit session selection still takes priority over disk recency.
selectAircraftConfiguration("Configurations/"+olderID+".mat");
resolved = findValidatedAircraftSetup(setupFile,competition);
verifyEqual(testCase,resolved.ConfigurationID,olderID);
end

function restoreResolverFixture(root,files,token,setup,configuration)
aircraftSetupSession('set',setup);
aircraftConfigurationSession('set',configuration);
for file=files
    assert(contains(file,token) && ~contains(file,'..'));
    target = fullfile(root,file);
    if isfile(target), delete(target); end
end
end

function removeFixture(folder,root,previous)
cd(previous);
actual = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(folder)));
expectedParent = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,'work'))));
[parent,name] = fileparts(actual);
assert(strcmpi(parent,expectedParent) && startsWith(name,"path_guard_"));
if isfolder(actual), rmdir(actual,'s'); end
end
