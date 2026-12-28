function [aircraft, competition, validationFile] = prepareAircraftSetup(workflow, setupFile, aircraft, options)
% PREPAREAIRCRAFTSETUP Finish setup and open SAE Aero Design class validation.
% Run All reapplies the saved setup. Running just the final section after a
% competition override offers restoration, never records that override as setup.
% OpenValidation=false completes setup without opening the validation page.
arguments
    workflow {mustBeTextScalar,mustBeMember(workflow,["Excel","DATCOM"])}
    setupFile {mustBeTextScalar}
    aircraft (1,1) struct
    options.SourceFiles {mustBeText} = strings(0,1)
    options.Competition {mustBeTextScalar} = "SAE AERO DESIGN"
    options.Restore {mustBeTextScalar,mustBeMember(options.Restore,["ask","restore","cancel"])} = "ask"
    options.OpenValidation (1,1) {mustBeA(options.OpenValidation,'logical')} = true
end
[validationFile,name] = competitionValidationFile(options.Competition);
% Match the historical recordAircraftSetup extensionless-script convention.
setupFile=string(setupFile);
if ~isfile(setupFile) && isfile(setupFile+".mlx"), setupFile=setupFile+".mlx"; end
if ~isfile(setupFile) && isfile(setupFile+".m"), setupFile=setupFile+".m"; end
% Keep one conversion boundary. Existing legacy callers retain legacy output;
% structured callers can pass the same returned dataset on subsequent calls.
structuredInput=isfield(aircraft,'mass');
aircraft=aircraftParameterSchema(aircraft,"legacy");
% Reject incompatible tables before recording a receipt or opening validation.
geometryForCoverage=struct;
if isfield(aircraft,'geometry'), geometryForCoverage=aircraft.geometry; end
validateAerodynamicTables(aircraft.aeroData,geometryForCoverage);
% Defaults are introduced only when preparing a NEW setup, never when
% reading/reanalyzing a saved flight. Explicit team settings are retained.
if ~isfield(aircraft,'actuatorData'), aircraft.actuatorData=defaultActuatorData; end
% Do not insert obsolete cutoff-policy metadata or fill missing response
% parameters in a partially supplied actuator dataset.
if ~isfield(aircraft.propulsionData,'Dynamics')
    aircraft.propulsionData.Dynamics=defaultPropulsionDynamics;
end
validateActuatorParameters(aircraft.actuatorData,aircraft.propulsionData);
% Drop retired metadata only from this newly prepared dataset. Previously
% saved configurations/flight records are never normalized or rewritten here.
if isfield(aircraft.actuatorData.Throttle,'ImmediateZeroCommand')
    aircraft.actuatorData.Throttle=rmfield(aircraft.actuatorData.Throttle,'ImmediateZeroCommand');
end
previous = aircraftConfigurationSession('get');
receipt = aircraftSetupSession('get');
if isfield(receipt,'File') && receipt.File==submissionRelativePath(setupFile) && ...
        ~WorkflowSupportInternal.configurationSourcesMatch(submissionProjectRoot,receipt)
    error('AircraftSetup:SourcesChanged','Setup or input files changed. Save and Run All before completing setup again.');
end
if isfield(previous,'BaseAircraft') && isfield(receipt,'BaseAircraft') && ...
        configurationFingerprint(aircraft,struct,"design")==configurationFingerprint(previous.Aircraft,struct,"design") && ...
        configurationFingerprint(aircraft,struct,"design")~=receipt.AircraftFingerprint
    if ~WorkflowSupportInternal.configurationSourcesMatch(submissionProjectRoot,receipt)
        error('AircraftSetup:SourcesChanged','Setup changed. Save and Run All to restore its loading before class validation.');
    end
    choice = string(options.Restore);
    if choice=="ask"
        choice = string(questdlg( ...
            'A competition loading is active. Restore the setup payload, CG and inertia before continuing?', ...
            'Restore setup loading','Restore setup','Cancel','Cancel'));
        if choice=="Restore setup", choice="restore"; end
    end
    if choice~="restore"
        error('AircraftSetup:RestoreCancelled','Setup loading was not restored. The previous flight configuration remains active.');
    end
    aircraft = receipt.BaseAircraft;
end
checkAircraftLoading(aircraft);
% Retain explicitly supplied control/contact settings, otherwise read the
% existing model values. This does not change those settings or save the SLX.
aircraft = missionAircraftInputs(aircraft);
recordAircraftSetup(workflow,setupFile,aircraft, ...
    SourceFiles=options.SourceFiles,Competition=name);
competition = struct('Name',name);
aircraftConfigurationSession('clear');
if structuredInput
    aircraft=aircraftParameterSchema(aircraft,"structured");
end
if options.OpenValidation
    openCompetitionValidation(name);
end
end
