function tests=testSAEFocus
% SAE-only boundaries and loading safeguards. Synthetic data, no flight runs.
tests=functiontests(localfunctions);
end
function setup(testCase)
testCase.TestData.Setup=aircraftSetupSession('get');
testCase.TestData.Configuration=aircraftConfigurationSession('get');
end
function teardown(testCase)
aircraftSetupSession('set',testCase.TestData.Setup);
aircraftConfigurationSession('set',testCase.TestData.Configuration);
end

function testOnlySAECanBePreparedOrScored(testCase)
base=fixture(0.5);
for name=["AIAA DBF","No competition","Other"]
    selection=sae(0.5); selection.Name=name;
    verifyError(testCase,@()competitionValidationFile(name),'AircraftSetup:UnsupportedCompetition');
    verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:UnsupportedSelection');
    verifyError(testCase,@()computeFlightScore(selection),'FlightAnalysis:InvalidCompetition');
    info=newSubmissionInfo; info.Competition=rmfield(selection,{'Payload','LoadingProfile'});
    info.Competition.Event="";
    readiness=validateSubmissionInfo(info,CheckFiles=false);
    verifyTrue(testCase,ismember("Competition",readiness.Issues.Field));
end
end

function testMatchingLoadingNeedsNoRepeatedProperties(testCase)
base=fixture(0.5); selection=sae(0.5);
selection.LoadingProfile=struct('Mode',"Use setup (same loading)");
[actual,~]=resolveMissionLoading(base,selection);
verifyEqual(testCase,actual,base);
selection.Payload.TotalMass_kg=0.6;
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:SetupPayloadMismatch');
end

function testChangedLoadingReplacesPayloadAndPreservesPhysics(testCase)
base=fixture(0.7); selection=sae(0.5);
[actual,~]=resolveMissionLoading(base,selection);
verifyEqual(testCase,actual.initial.Mass.Payload,0.5);
verifyEqual(testCase,actual.initial.Mass.GrossTO,base.initial.Mass.Empty+0.5,'AbsTol',1e-12);
verifyEqual(testCase,actual.geometry.PropArmX,base.geometry.Prop.X-0.21);
for field=["aeroData","propulsionData","actuatorInitial","contactParams","flightProtection"]
    verifyEqual(testCase,actual.(field),base.(field));
end
verifyEqual(testCase,actual.geometry.CP,base.geometry.CP);
verifyEqual(testCase,base.initial.Mass.Payload,0.7);
end

function testZeroPayloadDoesNotInferUnloadedProperties(testCase)
base=fixture(0.7); selection=sae(0);
selection.LoadingProfile=struct('Mode',"Use setup (same loading)");
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:SetupPayloadMismatch');
selection.LoadingProfile=struct('Mode',"Select loading method");
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:MissingProperties');
[actual,~]=resolveMissionLoading(base,sae(0));
verifyEqual(testCase,actual.initial.Mass.GrossTO,base.initial.Mass.Empty);
verifyEqual(testCase,actual.geometry.CGBody.X,0.21);
end

function testEqualMassDifferentPlacementChangesIdentity(testCase)
base=fixture(0.5);
[actual,~]=resolveMissionLoading(base,sae(0.5));
verifyEqual(testCase,actual.initial.Mass,base.initial.Mass);
verifyNotEqual(testCase,configurationFingerprint(actual,struct),configurationFingerprint(base,struct));
end

function testPhysicalInputsRejectInvalidValues(testCase)
base=fixture(0.5); mode=struct('Mode',"Use setup (same loading)");
verifyError(testCase,@()resolveAircraftLoading(base,'A',mode),'MATLAB:validators:mustBeNumeric');
verifyError(testCase,@()resolveAircraftLoading(base,0.5+1i,mode),'MATLAB:validators:mustBeReal');
selection=sae(0.5);
for tensor={diag([1 1 10]),zeros(3),[1 0.1 0;0 1 0;0 0 1]}
    selection.LoadingProfile.Inertia_kgm2=tensor{1};
    verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:InvalidInertia');
end
verifyTrue(testCase,isnan(parseValidationNumericInput('system("unsafe")')));
verifyTrue(testCase,isnan(parseValidationNumericInput('null')));
verifyEqual(testCase,parseValidationNumericInput('[1,2,3]'),[1;2;3]);
end

function testFailedOrMissingSetupCannotUseOldModel(testCase)
aircraftSetupSession('clear');
verifyError(testCase,@()stageMissionConfiguration('FlightSimualtion'),'MissionLoading:PrepareAgain');
aircraftSetupSession('begin');
verifyError(testCase,@()stageMissionConfiguration('FlightSimualtion'),'MissionLoading:SetupIncomplete');
verifyError(testCase,@()requireCompetitionSetup("SAE AERO DESIGN"),'AircraftSetup:RunSetupFirst');
end

function testSAEAppHasEventSelectionAndAllClasses(testCase)
app=SubmissionWorkflow.Views.SubmissionProcess;
cleanup=onCleanup(@()delete(app)); %#ok<NASGU>
verifyEqual(testCase,app.CompetitionDropDown.Items, ...
    {'Select Competition','SAE Aero Design East','SAE Aero Design West'});
verifyEqual(testCase,string(app.CompetitionDropDown.Enable),"on");
verifyEqual(testCase,app.ClassDropDown.Items,{'Select class','Regular','Advanced','Micro'});
end

function testPublicBoundaryAndProjectPaths(testCase)
project=currentProject;
verifyFalse(testCase,any(contains(string({project.Files.Path}),["ParkedWork","validateAIAADBF"])));
verifyFalse(testCase,any(contains(string({project.ProjectPath.File}),"ParkedWork")));
files=projectPackageAllowlist;
verifyFalse(testCase,any(contains(lower(files),["dbf","optionalcompetition","parkedwork"])));
verifyTrue(testCase,all(ismember(["Core/Validation/validationNumeric.m"; ...
    "Core/Validation/parseValidationNumericInput.m"],files)));
verifyError(testCase,@()planProjectPackage("submission",FlightFiles="ParkedWork/nonexistent.mat"), ...
    'ProjectPackage:ExcludedPath');
end

function base=fixture(payload)
run(fullfile(submissionProjectRoot,'Support','Tests','Fixtures','setupMissionLoadingExample.m'));
base=setupAircraft;
base.initial.Mass.Payload=payload;
base.initial.Mass.GrossTO=base.initial.Mass.Empty+payload;
base.initial.MassPropertiesReference="Current setup";
base=missionAircraftInputs(base);
end
function selection=sae(payload)
selection=struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',"Advanced", ...
    'Payload',struct('TotalMass_kg',payload), ...
    'LoadingProfile',struct('Mode',"Team supplied",'CGBody_m',[0.21 0 0.006], ...
    'Inertia_kgm2',[0.04 0 0.0007;0 0.085 0;0.0007 0 0.11]));
end
