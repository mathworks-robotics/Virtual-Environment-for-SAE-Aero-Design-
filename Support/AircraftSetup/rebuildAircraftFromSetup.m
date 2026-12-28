function result = rebuildAircraftFromSetup(configuration, options)
%REBUILDAIRCRAFTFROMSETUP Recreate aircraft data from a reviewed saved setup.
% Explicit opt-in only: Trusted=true means the caller reviewed and trusts ALL
% executable setup/dependency code. A function workspace is NOT a sandbox.
% Does not modify the simulation model, evaluate flights or stage an aircraft.
arguments
    configuration (1,1) struct
    options.Trusted (1,1) {mustBeA(options.Trusted,'logical')} = false
end
if ~options.Trusted
    error('AircraftSetup:TrustRequired', ...
        'Review and trust the setup and its executable dependencies before using Trusted=true. MATLAB code is not sandboxed.');
end
root=submissionProjectRoot;
status=aircraftConfigurationStatus(configuration);
if status.Status~="Current"
    error('AircraftSetup:SourcesChanged','The validation record is stale. %s',strjoin(status.Reasons,' '));
end
ref=aircraftSetupReference(configuration);
if ~isfield(configuration,'SetupProvenance')
    error('AircraftSetup:MissingProvenance','Run the saved setup and class validation to create a reproducible record.');
end
previousSetup=aircraftSetupSession('get');
previousConfiguration=aircraftConfigurationSession('get');
cleanup=onCleanup(@()restoreSession(previousSetup,previousConfiguration));
aircraft=executeSetup(fullfile(root,ref.File));
provenance=aircraftSetupSession('get');
if isempty(fieldnames(provenance)) || provenance.File~=ref.File || ...
        provenance.Workflow~=ref.Workflow || ...
        ~isequal(provenance.InputFiles(:),ref.InputFiles(:))
    error('AircraftSetup:ProvenanceMismatch','Executed setup did not reproduce its declared input paths.');
end
requireCompetitionSetup(configuration.Competition.Name);
if isfield(configuration,'BaseAircraft')
    if configurationFingerprint(aircraft,struct,"design")~=configuration.BaseAircraftFingerprint
        error('AircraftSetup:RebuildMismatch','The saved setup did not reproduce the base aircraft.');
    end
    aircraft = missionAircraftInputs(aircraft);
    [aircraft,resolvedCompetition] = resolveMissionLoading(aircraft,configuration.Competition);
    if ~isequaln(resolvedCompetition,configuration.Competition)
        error('AircraftSetup:RebuildMismatch','The recorded loading profile is inconsistent.');
    end
end
if configurationFingerprint(aircraft,configuration.Competition)~=configuration.Fingerprint
    error('AircraftSetup:RebuildMismatch', ...
        'The saved setup did not reproduce the recorded aircraft values. Check manual workspace-only edits and undeclared inputs.');
end
% Check again after executing reviewed code: a source edit must not go unnoticed.
if aircraftConfigurationStatus(configuration).Status~="Current"
    error('AircraftSetup:SourcesChanged','Source files changed during setup reconstruction.');
end
report=validateDesign(aircraft.geometry,aircraft.initial, ...
    aircraft.propulsionData,aircraft.aeroData,configuration.Competition);
result=struct('SchemaVersion',1,'Aircraft',aircraft, ...
    'Competition',configuration.Competition,'Setup',ref, ...
    'Validation',report,'Fingerprint',configuration.Fingerprint, ...
    'ModelSHA256',submissionFileHash(ref.ModelFile));
end

function aircraft=executeSetup(file)
% No nested functions: run needs a dynamic workspace. Predeclare initial to
% avoid resolving the identically named Control System Toolbox function.
geometry=struct; initial=struct; propulsionData=struct; aeroData=struct;
run(file);
aircraft=struct('geometry',geometry,'initial',initial, ...
    'propulsionData',propulsionData,'aeroData',aeroData);
for name=["mass","simulation","actuatorInitial","contactParams","flightProtection","actuatorData"]
    if exist(char(name),'var'), aircraft.(name)=eval(char(name)); end
end
aircraft=aircraftParameterSchema(aircraft,"legacy");
end

function restoreSession(setup,configuration)
aircraftSetupSession('set',setup);
aircraftConfigurationSession('set',configuration);
end
