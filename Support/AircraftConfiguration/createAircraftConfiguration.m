function configuration = createAircraftConfiguration(aircraft, competition, workflow, options)
%CREATEAIRCRAFTCONFIGURATION Assemble a local configuration; no writes/validation.
% Use setup-owned values. Selecting files records provenance; it does not run them.
arguments
    aircraft (1,1) struct
    competition (1,1) struct
    workflow {mustBeTextScalar,mustBeMember(workflow,["Excel","DATCOM"])}
    options.SourceFiles {mustBeText} = strings(0,1)
    options.SetupFile {mustBeTextScalar} = ""
end
WorkflowSupportInternal.packageProjectRoot;
required=["geometry","initial","propulsionData","aeroData"];
missing=required(~isfield(aircraft,cellstr(required)));
if ~isempty(missing)
    error('AircraftConfiguration:MissingSetup','Run aircraft setup first. Missing: %s',strjoin(missing,', '));
end
workflow=string(workflow);
source=WorkflowSupportInternal.captureSetupSources(workflow,options.SetupFile,options.SourceFiles);
configuration=struct('SchemaVersion',1, ...
    'ConfigurationID',"Configuration_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-'), ...
    'CreatedUTC',string(datetime('now','TimeZone','UTC')), ...
    'SetupWorkflow',workflow,'SetupFile',source.SetupFile,'Aircraft',aircraft,'Competition',competition, ...
    'SourceFiles',source.SourceFiles,'SourceIdentity',source.SourceIdentity,'SavedFile',"", ...
    'Validation',struct('Status',"NotValidated"));
if isfield(configuration.Competition,'Team')
    configuration.Competition=rmfield(configuration.Competition,'Team');
end
configuration.Fingerprint=configurationFingerprint(aircraft,competition);
end
