function configuration = findValidatedAircraftSetup(setupFile, competition)
%FINDVALIDATEDAIRCRAFTSETUP Resolve an internal record without executing setup.
% Prefers the session selection. Disk records are accepted only when current
% and matching the setup/competition; ambiguous records require revalidation.
% For equivalent records, use the newest saved validation, not UUID ordering.
arguments
    setupFile {mustBeTextScalar}
    competition (1,1) struct
end
root=submissionProjectRoot;
setupFile=submissionRelativePath(setupFile);
WorkflowSupportInternal.configurationSourceFile(root,setupFile);
[~,~,extension]=fileparts(setupFile);
if ~ismember(lower(extension),[".mlx",".m"])
    error('AircraftSetup:NotScript','Select the saved aircraft setup script, not its workbook or a MAT record.');
end
configuration=aircraftConfigurationSession('get');
if matches(configuration), return; end
configuration=struct;
files=dir(fullfile(root,'Configurations','Configuration_*.mat'));
[~,order]=sort([files.datenum]);
files=files(order);
for k=1:numel(files)
    try
        candidate=loadAircraftConfiguration("Configurations/"+string(files(k).name));
        if matches(candidate)
            sameBase = isfield(configuration,'BaseAircraftFingerprint') && ...
                isfield(candidate,'BaseAircraftFingerprint') && ...
                configuration.BaseAircraftFingerprint==candidate.BaseAircraftFingerprint;
            if ~isempty(fieldnames(configuration)) && configuration.Fingerprint~=candidate.Fingerprint && ~sameBase
                error('AircraftSetup:Ambiguous','Multiple validated aircraft values refer to this setup. Rerun setup and validation.');
            end
            configuration=candidate;
        end
    catch exception
        if strcmp(exception.identifier,'AircraftSetup:Ambiguous'), rethrow(exception); end
        % An unrelated, unreadable local record does not select this setup.
    end
end
if isempty(fieldnames(configuration))
    error('AircraftSetup:NotValidated', ...
        'No current validation for this setup and competition/class. Save and run setup, then Competition Design Validation.');
end
    function tf=matches(cfg)
        tf=false;
        if ~isfield(cfg,'SetupProvenance') || ~isfield(cfg,'SavedFile') || ...
                strlength(cfg.SavedFile)==0 || ~isfile(fullfile(root,cfg.SavedFile)), return; end
        ref=aircraftSetupReference(cfg);
        selected=cfg.Competition;
        if ref.File~=setupFile || ~strcmpi(selected.Name,competition.Name), return; end
        if strcmpi(competition.Name,'SAE AERO DESIGN') && ...
                (~isfield(selected,'Class') || ~strcmpi(selected.Class,competition.Class) || ...
                ~isfield(selected,'Year') || selected.Year~=competition.Year)
            return
        end
        tf=aircraftConfigurationStatus(cfg).Status=="Current";
    end
end
