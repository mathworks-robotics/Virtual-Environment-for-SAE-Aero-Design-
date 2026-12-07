function configuration = completeAircraftValidation(aircraft, competition)
%COMPLETEAIRCRAFTVALIDATION Automatically retain the validated setup record.
% Called after class inputs are resolved. This never saves a flight or a draft.
% Rerun the saved setup if aircraft values or input files changed.
arguments
    aircraft (1,1) struct
    competition (1,1) struct
end
root = submissionProjectRoot;
aircraft=aircraftParameterSchema(aircraft,"legacy");
provenance = requireCompetitionSetup(competition.Name);
validationFile = competitionValidationFile(competition.Name);
previous = aircraftConfigurationSession('get');
hasLoading = isfield(competition,'LoadingProfile');
if hasLoading && ~isfield(provenance,'BaseAircraft')
    error('AircraftSetup:RunSetupFirst','Rerun the saved setup to record its reference loading before preparing a flight.');
end
matchesBase = configurationFingerprint(aircraft,struct,"design")==provenance.AircraftFingerprint;
matchesPrepared = hasLoading && isfield(previous,'BaseAircraftFingerprint') && ...
    previous.BaseAircraftFingerprint==configurationFingerprint(provenance.BaseAircraft,struct,"design") && ...
    configurationFingerprint(aircraft,struct,"design")==configurationFingerprint(previous.Aircraft,struct,"design");
if ~matchesBase && ~matchesPrepared
    error('AircraftSetup:ValuesChanged','Aircraft values changed after setup. Save and rerun the setup before validation.');
end
if ~WorkflowSupportInternal.configurationSourcesMatch(root,provenance)
    error('AircraftSetup:SourcesChanged','Setup or input files changed. Save and rerun the setup before validation.');
end
sources = [provenance.InputFiles;validationFile];
sources = sources(strlength(sources)>0);
if hasLoading
    baseAircraft = provenance.BaseAircraft;
    for name=["actuatorInitial","contactParams","flightProtection","actuatorData"]
        if isfield(aircraft,name), baseAircraft.(name)=aircraft.(name); end
    end
    baseAircraft = missionAircraftInputs(baseAircraft);
    [aircraft,competition] = resolveMissionLoading(baseAircraft,competition);
    % Selected inputs are immutable data in Competition.LoadingProfile. The
    % editable page is an input UI, not a replay source. Switching missions
    % must not invalidate a previously captured flight of the same aircraft.
    sources = provenance.InputFiles;
end
configuration = createAircraftConfiguration(aircraft,competition,provenance.Workflow, ...
    SetupFile=provenance.File, ...
    SourceFiles=sources);
if hasLoading
    configuration.BaseAircraft = baseAircraft;
    configuration.BaseAircraftFingerprint = configurationFingerprint(baseAircraft,struct,"design");
    configuration.ValidationPage = validationFile;
    if strlength(validationFile)>0
        configuration.PreparationPageIdentity = WorkflowSupportInternal.configurationSourceIdentity(root,validationFile);
    else
        configuration.PreparationPageIdentity = table;
    end
end
configuration.SetupProvenance = provenance;
configuration.SetupProvenance = rmfield(configuration.SetupProvenance,'Root');
configuration = validateAircraftConfiguration(configuration);
if ~isempty(fieldnames(previous)) && isfield(previous,'SetupProvenance') && ...
        previous.Fingerprint==configuration.Fingerprint && ...
        isfield(previous,'SourceIdentity') && ...
        isequal(previous.SourceIdentity,configuration.SourceIdentity) && ...
        (~hasLoading || (isfield(previous,'PreparationPageIdentity') && ...
        isequal(previous.PreparationPageIdentity,configuration.PreparationPageIdentity))) && ...
        isfield(previous,'SavedFile') && strlength(previous.SavedFile)>0 && ...
        isfile(fullfile(root,previous.SavedFile)) && ...
        aircraftConfigurationStatus(previous).Status=="Current"
    configuration=previous;
else
    saveAircraftConfiguration(configuration,Confirm="save");
    configuration=aircraftConfigurationSession('get');
end
fprintf('Flight configuration ready: %s (%s).\n', ...
    provenance.File,configuration.Validation.Report.OverallStatus);
end
