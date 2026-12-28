function snapshot = captureFlightConfiguration(model)
%CAPTUREFLIGHTCONFIGURATION Read run-start values without changing the model.
arguments
    model {mustBeTextScalar}
end
model = char(model);
project = matlab.project.rootProject;
expectedRoot = fileparts(fileparts(fileparts(mfilename('fullpath'))));
if isempty(project) || ~strcmpi(project.RootFolder,expectedRoot)
    error('FlightRecord:ProjectNotOpen','Open Virtual_Environment.prj before running the model.');
end
snapshot.SchemaVersion = 1;
snapshot.SignalContractVersion = flightSignalContract().Version;
snapshot.RunID = "Run_" + string(datetime('now','TimeZone','UTC', ...
    'Format','yyyyMMdd_HHmmss_SSS')) + "_" + ...
    erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
snapshot.CapturedUTC = string(datetime('now','TimeZone','UTC'));
snapshot.Model.Name = string(model);
snapshot.Model.File = string(erase(get_param(model,'FileName'), ...
    [char(project.RootFolder) filesep]));
snapshot.Model.Version = string(get_param(model,'ModelVersion'));
snapshot.Model.UnsavedChanges = strcmp(get_param(model,'Dirty'),'on');
snapshot.Model.FileSHA256 = hashFile(get_param(model,'FileName'));
snapshot.Model.Solver = string(get_param(model,'Solver'));
snapshot.Model.FixedStep = string(get_param(model,'FixedStep'));
snapshot.Model.StartTime = string(get_param(model,'StartTime'));
snapshot.Model.StopTime = string(get_param(model,'StopTime'));
snapshot.MATLABRelease = string(version('-release'));
snapshot.MissingInputs = strings(0,1);

blocks = find_system(model,'SearchDepth',1,'BlockType','SubSystem');
aircraft = blocks(strcmp(get_param(blocks,'Name'),'Aircraft Dynamics'));
if isempty(aircraft), scope = model; else, scope = aircraft{1}; end
snapshot.Aircraft = struct;
for name = ["geometry","mass","initial","aeroData","propulsionData", ...
        "simulation","actuatorData"]
    try
        value = slResolve(char(name),scope);
        if isa(value,'Simulink.Parameter'), value = value.Value; end
        snapshot.Aircraft.(name) = value;
    catch
        snapshot.MissingInputs(end+1) = name;
    end
end
% Keep the v1 record boundary stable without changing the live model schema.
snapshot.Aircraft = aircraftParameterSchema(snapshot.Aircraft,"legacy");
if isfield(snapshot.Aircraft,'simulation')
    snapshot.Aircraft=rmfield(snapshot.Aircraft,'simulation');
end
snapshot.Competition = readBaseStruct('competition');
% Record the actual command source, independently of whether the run was
% started from the Simulink Run button or a private test helper.
snapshot.ControlSource=WorkflowSupportInternal.ControlSourceTrace.capture(model);
if isfield(snapshot.ControlSource,'HumanFlown') && ~snapshot.ControlSource.HumanFlown
    snapshot.IsSynthetic=true;
    snapshot.DataOrigin="Recorded control-command replay; not a live pilot flight";
elseif snapshot.ControlSource.Mode=="Unknown"
    snapshot.DataOrigin="Pilot-input source unresolved; live-pilot provenance is not established";
    snapshot.MissingInputs(end+1)="pilot input source";
end
snapshot.AnalysisOptions = defaultFlightAnalysisOptions;
if strcmpi(get_param(model,'FileName'), ...
        fullfile(project.RootFolder,'Simulation','FlightSimualtion.slx')) && ...
        isfield(snapshot.Aircraft,'initial')
    snapshot.AnalysisOptions = defaultFlightAnalysisOptions(snapshot.Aircraft.initial);
end
runtime = readBaseStruct('simulation');
overrides = struct;
if isfield(runtime,'Analysis') && isfield(runtime.Analysis,'Options')
    overrides = runtime.Analysis.Options;
end
snapshot.AnalysisOptions = mergeOptions(snapshot.AnalysisOptions,overrides);
if isfield(snapshot.Competition,'Class')
    snapshot.AnalysisOptions.Mission=challengeMissionRules2027(string(snapshot.Competition.Class));
end
if ~isempty(fieldnames(snapshot.Competition))
    snapshot.AnalysisOptions.Competition = mergeOptions( ...
        snapshot.AnalysisOptions.Competition,snapshot.Competition);
else
    snapshot.MissingInputs(end+1) = "competition selection";
end
snapshot.Environment = struct('Name',"Unknown");
snapshot.EnvironmentSelection = "Unknown";
snapshot.SubmissionEnvironment = "";
envBlocks = find_system(model,'SearchDepth',1, ...
    'BlockType','SubSystem','MaskType','SAE Aero Environment');
if isscalar(envBlocks)
    snapshot.Environment = EnvironmentMask.resolveForBlock(envBlocks{1});
    snapshot.EnvironmentSelection = string(get_param(envBlocks{1},'envPreset'));
    preset = find(strcmp(snapshot.EnvironmentSelection,EnvironmentMask.presetOptions),1)-1;
    switch preset
        case 1, snapshot.SubmissionEnvironment = "SeaLevelStandard";
        case 2, snapshot.SubmissionEnvironment = "SAE_West";
        case {3,4}, snapshot.SubmissionEnvironment = "SAE_East";
    end
else
    snapshot.MissingInputs(end+1) = "environment configuration";
end
snapshot.Calibration = struct;
for index = 1:numel(blocks)
    if strcmp(get_param(blocks{index},'Name'),'Calibrated Fixed-Wing Input')
        names = get_param(blocks{index},'MaskNames');
        values = get_param(blocks{index},'MaskValues');
        for p = 1:numel(names)
            snapshot.Calibration.(names{p}) = string(values{p});
        end
        mask = Simulink.Mask.get(blocks{index});
        workspace = mask.getWorkspace;
        channels = ["rollCh","rollDB","uRollMin","uRollMax","dirRoll", ...
            "pitchCh","pitchDB","uPitchMin","uPitchMax","dirPitch", ...
            "yawCh","yawDB","uYawMin","uYawMax","dirYaw", ...
            "throttleCh","throttleDB","uThrottleMin","uThrottleMax","dirThrottle", ...
            "aileronMin","aileronMax","elevatorMin","elevatorMax","rudderMin","rudderMax"];
        for channel = channels
            try
                snapshot.Calibration.Resolved.(channel) = workspace.get(char(channel));
            catch
                snapshot.MissingInputs(end+1) = "calibration."+channel;
            end
        end
    end
end
snapshot.DesignValidation = struct('OverallStatus',"NotEvaluated", ...
    'ValidationMessage',"Required aircraft or competition inputs are missing.");
required = {'geometry','initial','propulsionData','aeroData'};
if all(isfield(snapshot.Aircraft,required)) && ...
        ~isempty(fieldnames(snapshot.Competition))
    try
        evalc(['snapshot.DesignValidation = validateDesign(snapshot.Aircraft.geometry,' ...
            'snapshot.Aircraft.initial,snapshot.Aircraft.propulsionData,snapshot.Aircraft.aeroData,' ...
            'snapshot.Competition);']);
    catch exception
        snapshot.DesignValidation.ValidationMessage = string(exception.message);
    end
end
snapshot.ConfigurationLink = linkFlightConfiguration(snapshot.Aircraft,snapshot.Competition);
if snapshot.ConfigurationLink.Status=="Current"
    selected = aircraftConfigurationSession('get');
    if isfield(selected,'BaseAircraft')
        % Keep the loading and unloaded definition with the run even if the
        % team switches mission before explicitly saving this flight.
        snapshot.BaseAircraft = selected.BaseAircraft;
        snapshot.BaseAircraftFingerprint = selected.BaseAircraftFingerprint;
        snapshot.LoadingProfile = selected.Competition.LoadingProfile;
    end
end
snapshot.SdiIDsAtStart = Simulink.sdi.getAllRunIDs;
snapshot.CurrentSdiID = NaN;
run = Simulink.sdi.getCurrentSimulationRun(model);
if ~isempty(run) && isvalid(run)
    snapshot.CurrentSdiID = double(run.id);
end
end

function data = readBaseStruct(name)
data = struct;
if evalin('base',sprintf('exist(''%s'',''var'')',name))
    candidate = evalin('base',name);
    if isstruct(candidate) && isscalar(candidate), data = candidate; end
end
end

function result = mergeOptions(result,override)
for field = string(fieldnames(override)).'
    if isfield(result,field) && isstruct(result.(field)) && ...
            isstruct(override.(field)) && isscalar(override.(field))
        result.(field) = mergeOptions(result.(field),override.(field));
    else
        result.(field) = override.(field);
    end
end
end

function hash = hashFile(file)
hash = "";
if ~isfile(file), return; end
stream = fopen(file,'rb');
if stream < 0, return; end
cleanup = onCleanup(@() fclose(stream));
bytes = fread(stream,Inf,'*uint8');
digest = WorkflowSupportInternal.Sha256;
digest.update(bytes);
hash = lower(string(reshape(dec2hex(typecast(digest.digest(),'uint8'),2).',1,[])));
end
