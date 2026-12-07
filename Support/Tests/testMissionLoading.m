function tests = testMissionLoading
% Synthetic loading/configuration tests; no team files or flights modified.
tests = functiontests(localfunctions);
end

function setup(testCase)
testCase.TestData.Setup = aircraftSetupSession('get');
testCase.TestData.Configuration = aircraftConfigurationSession('get');
testCase.TestData.Created = strings(0,1);
end
function teardown(testCase)
root=submissionProjectRoot;
for file=testCase.TestData.Created'
    assert(~contains(file,'..') && startsWith(file,"Configurations/Configuration_"));
    if isfile(fullfile(root,file)), delete(fullfile(root,file)); end
end
aircraftSetupSession('set',testCase.TestData.Setup);
aircraftConfigurationSession('set',testCase.TestData.Configuration);
end

function testSAELoadingsAndStableBase(testCase)
base=fixture;
original=base;
expected=[0 2.4 0.5];
for index=1:3
    selection=sae(expected(index));
    [aircraft,selection]=resolveMissionLoading(base,selection);
    verifyEqual(testCase,aircraft.initial.Mass.Payload,expected(index),'AbsTol',1e-12);
    verifyEqual(testCase,aircraft.initial.Mass.GrossTO,1.67+expected(index),'AbsTol',1e-12);
    verifyEqual(testCase,selection.LoadingProfile.PayloadMass_kg,expected(index),'AbsTol',1e-12);
end
verifyEqual(testCase,base,original);
end

function testCGInertiaAndDerivedArms(testCase)
base=fixture;
selection=sae(2.4);
[aircraft,selection]=resolveMissionLoading(base,selection);
verifyEqual(testCase,aircraft.geometry.CGBody.X,0.21);
verifyEqual(testCase,aircraft.geometry.CG_percentMAC,28+100*(0.21-0.205)/0.195,'AbsTol',1e-12);
verifyEqual(testCase,aircraft.geometry.PropArmX,-0.21);
verifyEqual(testCase,aircraft.geometry.CP,base.geometry.CP);
verifyEqual(testCase,aircraft.initial.Inertia,selection.LoadingProfile.Inertia_kgm2);
verifyEqual(testCase,aircraft.aeroData,base.aeroData);
end

function testMissingAndInvalidProperties(testCase)
base=fixture; selection=sae(2.4);
selection.LoadingProfile=struct('Mode',"Unloaded");
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:LoadedPropertiesRequired');
selection.LoadingProfile=struct('Mode',"Team supplied");
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:MissingProperties');
selection=sae(2.4); selection.LoadingProfile.Inertia_kgm2=diag([1 1 10]);
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:InvalidInertia');
selection.LoadingProfile.Inertia_kgm2=[1 0.1 0;0 1 0;0 0 1];
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:InvalidInertia');
selection.LoadingProfile.Inertia_kgm2=eye(3); selection.LoadingProfile.CGBody_m=[NaN 0 0];
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:MissingProperties');
end

function testLegacyMassReferenceIsNotReinterpreted(testCase)
base=fixture; base.initial.MassPropertiesReference="Unconfirmed";
verifyError(testCase,@()resolveMissionLoading(base,sae(0)),'MissionLoading:UnconfirmedReference');
base.initial.MassPropertiesReference="Unloaded"; base.initial.Mass.Payload=1;
verifyError(testCase,@()resolveMissionLoading(base,sae(0)),'MissionLoading:InvalidMass');
end

function testMissingPayloadCannotBecomeZero(testCase)
base=fixture; selection=sae(2.4);
selection.Payload=rmfield(selection.Payload,'TotalMass_kg');
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:PayloadInputs');
selection=sae(0.5); selection.Payload.TotalMass_kg=-1;
verifyError(testCase,@()resolveMissionLoading(base,selection),'MissionLoading:PayloadInputs');
end

function testSAEPayloads(testCase)
base=fixture;
selection=struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',"Regular", ...
    'Payload',struct('EmptyBottleMasses_kg',[0.5 0.5],'FilledBottleMasses_kg',1.9), ...
    'LoadingProfile',properties);
[aircraft,~]=resolveMissionLoading(base,selection);
verifyEqual(testCase,aircraft.initial.Mass.Payload,2.9,'AbsTol',1e-12);
selection.Class="Micro";
selection.Payload=struct('InternalPayloadMass_kg',0.7,'DragArticleMasses_kg',[0.5 0.25]);
[aircraft,~]=resolveMissionLoading(base,selection);
verifyEqual(testCase,aircraft.initial.Mass.Payload,1.45,'AbsTol',1e-12);
selection.Class="Advanced"; selection.Payload=struct('TotalMass_kg',0.9);
[aircraft,~]=resolveMissionLoading(base,selection);
verifyEqual(testCase,aircraft.initial.Mass.Payload,0.9);
end

function testSwitchingMissionsPreservesFlightsAndRebuild(testCase)
base=fixture;
cfg1=prepare(testCase,base,sae(0));
record.Configuration=struct('Aircraft',cfg1.Aircraft,'Competition',cfg1.Competition, ...
    'ConfigurationLink',linkFlightConfiguration(cfg1.Aircraft,cfg1.Competition));
cfg2=prepare(testCase,cfg1.Aircraft,sae(2.4));
verifyEqual(testCase,cfg1.BaseAircraftFingerprint,cfg2.BaseAircraftFingerprint);
verifyNotEqual(testCase,cfg1.Fingerprint,cfg2.Fingerprint);
verifyEqual(testCase,aircraftConfigurationStatus(cfg1).Status,"Current");
verifyEqual(testCase,compareFlightConfiguration(cfg2,record).Status,"Match");
verifyEqual(testCase,record.Configuration.Aircraft.initial.Mass.Payload,0);
rebuilt=rebuildAircraftFromSetup(cfg2,Trusted=true);
verifyEqual(testCase,rebuilt.Fingerprint,cfg2.Fingerprint);
verifyEqual(testCase,rebuilt.Aircraft.initial.Mass.Payload,2.4,'AbsTol',1e-12);
verifyFalse(testCase,ismember("Validation/validateSAEAeroDesign.mlx",cfg1.SourceFiles.Path));
verifyEqual(testCase,cfg1.ValidationPage,"Validation/validateSAEAeroDesign.mlx");
verifyEqual(testCase,cfg1.Validation.Report.OverallStatus,"Pass");
verifyEqual(testCase,cfg2.Validation.Report.OverallStatus,"Pass");
end

function testChangedAircraftAndTamperingRejected(testCase)
base=fixture; cfg=prepare(testCase,base,sae(0));
changed=cfg.Aircraft; changed.geometry.Area=0.5;
verifyError(testCase,@()completeAircraftValidation(changed,sae(2.4)),'AircraftSetup:ValuesChanged');
changed=cfg; changed.Competition.LoadingProfile.PayloadMass_kg=100;
verifyEqual(testCase,aircraftConfigurationStatus(changed).Status,"Needs revalidation");
changed=cfg; changed.BaseAircraft.initial.Mass.Empty=10;
verifyEqual(testCase,aircraftConfigurationStatus(changed).Status,"Needs revalidation");
end

function testNativePagesAndExplicitMissingInputs(testCase)
base=fixture;
code=matlab.internal.livecode.FileModel.fromFile(fullfile(submissionProjectRoot,'Validation','validateSAEAeroDesign.mlx')).Code;
code=regexprep(code,'validationInputs.Selection.Class\s*=\s*"[^"]*";','validationInputs.Selection.Class = "Advanced";');
cfg=executePage(fillProperties(code),base);
testCase.TestData.Created(end+1,1)=cfg.SavedFile;
verifyEqual(testCase,cfg.Competition.Class,"Advanced");
verifyEqual(testCase,cfg.Validation.Report.OverallStatus,"Pass");
end

function testModelResolvedInputsMatchPreparedFlight(testCase)
base=fixture;
cfg=prepare(testCase,base,sae(2.4));
canonical=aircraftParameterSchema(cfg.Aircraft,"structured");
names=["geometry","mass","initial","aeroData","propulsionData","simulation","actuatorInitial","contactParams","flightProtection","actuatorData","competition"];
saved=struct; existed=false(size(names));
for k=1:numel(names)
    existed(k)=evalin('base',sprintf('exist(''%s'',''var'')',names(k)));
    if existed(k), saved.(names(k))=evalin('base',char(names(k))); end
end
cleanup=onCleanup(@()restoreBase(names,saved,existed));
for name=string(fieldnames(canonical)).', assignin('base',char(name),canonical.(name)); end
assignin('base','competition',cfg.Competition);
workspace=get_param('FlightSimualtion','ModelWorkspace');
old=struct;
for name=string(fieldnames(canonical)).'
    if workspace.hasVariable(char(name)), old.(name)=workspace.getVariable(char(name)); end
end
dirty=get_param('FlightSimualtion','Dirty');
restore=onCleanup(@()restoreModel(workspace,canonical,old,dirty));
before=submissionFileHash('Simulation/FlightSimualtion.slx');
stageMissionConfiguration('FlightSimualtion');
actual=struct;
for name=string(fieldnames(canonical)).'
    actual.(name)=slResolve(char(name),'FlightSimualtion/Aircraft Dynamics');
end
verifyEqual(testCase,configurationFingerprint(actual,cfg.Competition),cfg.Fingerprint);
verifyEqual(testCase,submissionFileHash('Simulation/FlightSimualtion.slx'),before);
wrong=canonical.mass; wrong.Payload=100;
assignin('base','mass',wrong);
verifyError(testCase,@()stageMissionConfiguration('FlightSimualtion'),'MissionLoading:PrepareAgain');
assignin('base','mass',canonical.mass);
changed=cfg; changed.PreparationPageIdentity.SHA256(1)="changed page";
aircraftConfigurationSession('set',changed);
verifyEqual(testCase,aircraftConfigurationStatus(changed).Status,"Current"); % historical snapshot unchanged
verifyError(testCase,@()stageMissionConfiguration('FlightSimualtion'),'MissionLoading:PrepareAgain');
end

function base=fixture
evalc('run(fullfile(submissionProjectRoot,''Support'',''Tests'',''Fixtures'',''setupMissionLoadingExample.m''));');
base=setupAircraft;
end
function cfg=prepare(testCase,base,selection)
cfg=completeAircraftValidation(base,selection);
testCase.TestData.Created(end+1,1)=cfg.SavedFile;
end
function selection=sae(payload)
selection=struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',"Advanced", ...
    'Payload',struct('TotalMass_kg',payload),'LoadingProfile',properties);
if payload==0, selection.LoadingProfile=struct('Mode',"Unloaded"); end
end

function profile=properties
profile=struct('Mode',"Team supplied",'CGBody_m',[0.21 0 0.006], ...
    'Inertia_kgm2',[0.04 0 0.0007;0 0.085 0;0.0007 0 0.11]);
end
function code=fillProperties(code)
code=strrep(code,'"Select loading method"','"Team supplied"');
code=strrep(code,'"[null,null,null]"','"[0.21,0,0.006]"');
code=strrep(code,'"[[null,0,0],[0,null,0],[0,0,null]]"','"[[0.04,0,0.0007],[0,0.085,0],[0.0007,0,0.11]]"');
end
function cfg=executePage(code,base)
[geometry,mass,initial,aeroData,propulsionData,actuatorData,simulation]=aircraftWorkspaceValues(base); %#ok<ASGLU>
evalc(code);
cfg=aircraftConfigurationSession('get');
end
function restoreBase(names,saved,existed)
for k=1:numel(names)
    if existed(k), assignin('base',char(names(k)),saved.(names(k)));
    else, evalin('base','clear '+names(k)); end
end
end
function restoreModel(workspace,aircraft,old,dirty)
for name=string(fieldnames(aircraft)).'
    if isfield(old,name), workspace.assignin(char(name),old.(name));
    else, workspace.clear(char(name)); end
end
set_param('FlightSimualtion','Dirty',dirty);
end
