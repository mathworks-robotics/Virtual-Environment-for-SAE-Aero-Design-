function provenance = recordAircraftSetup(workflow, setupFile, aircraft, options)

% RECORDAIRCRAFTSETUP Record inputs after a saved setup script completes.
% No script execution, model changes, or disk writes. Called by setup scripts.

arguments
    workflow {mustBeTextScalar,mustBeMember(workflow,["Excel","DATCOM"])}
    setupFile {mustBeTextScalar}
    aircraft (1,1) struct
    options.SourceFiles {mustBeText} = strings(0,1)
    options.Competition {mustBeTextScalar} = "SAE AERO DESIGN"
end

root = submissionProjectRoot;
required=["geometry","initial","propulsionData","aeroData"];
missing=required(~isfield(aircraft,cellstr(required)));
if ~isempty(missing)
    error('AircraftConfiguration:MissingSetup','Run aircraft setup first. Missing: %s',strjoin(missing,', '));
end
[~,competition] = competitionValidationFile(options.Competition);

setupFile = string(setupFile);

% Ordinary .m callers can pass extensionless filenames. Live Editor callers
% must pass the saved .mlx path explicitly: mfilename may identify a temporary
% LiveEditorEvaluationHelper instead of the source document.
if ~isfile(setupFile) && isfile(setupFile+".mlx"), setupFile=setupFile+".mlx"; end
if ~isfile(setupFile) && isfile(setupFile+".m"), setupFile=setupFile+".m"; end

setupFile = submissionRelativePath(setupFile);
sources = string(options.SourceFiles); sources=sources(:);

if isempty(sources)
    error('AircraftSetup:MissingInputs','Declare the actual aerodynamic and propulsion input files.');
end

for k=1:numel(sources), sources(k)=submissionRelativePath(sources(k)); end

source = WorkflowSupportInternal.captureSetupSources(string(workflow),setupFile,sources);

provenance = struct('SchemaVersion',2,'Workflow',string(workflow), ...
    'Competition',competition, ...
    'File',setupFile,'InputFiles',sources,'SourceFiles',source.SourceFiles, ...
    'SourceIdentity',source.SourceIdentity, ...
    'AircraftFingerprint',configurationFingerprint(aircraft,struct,"design"), ...
    'BaseAircraft',aircraft, ...
    'Root',root);

aircraftSetupSession('set',provenance);

end
