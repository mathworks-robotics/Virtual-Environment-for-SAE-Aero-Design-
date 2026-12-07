function result = runPostFlightAnalysis(source, optionOverrides)
%RUNPOSTFLIGHTANALYSIS Analyze the current SDI run and display final results.
%
% This function is safe to call from a Simulink StopFcn callback. It also
% accepts a Simulink.SimulationOutput, Simulink.sdi.Run, ACStates struct,
% legacy flight struct, or canonical flight table for manual analysis.

result = struct;
if ~analysisGuard("acquire")
    return;
end
cleanup = onCleanup(@() analysisGuard("release"));
callbackInvocation = false;

try
    options = resolvedOptions;
    if nargin >= 2 && ~isempty(optionOverrides)
        options = mergeStruct(options, optionOverrides);
    end
    if ~options.Enabled
        return;
    end

    if nargin < 1 || isempty(source)
        source = bdroot;
    end

    modelName = "";
    if ischar(source) || (isstring(source) && isscalar(source))
        callbackInvocation = true;
        modelName = string(source);
        run = Simulink.sdi.getCurrentSimulationRun(char(modelName));
        if isempty(run) || ~isvalid(run)
            fprintf('\nPost-flight analysis skipped: no SDI run is available.\n');
            return;
        end
        if contains(string(run.Status), "Error", 'IgnoreCase', true) || ...
                strlength(string(run.ExecutionErrors)) > 0
            fprintf(['\nPost-flight analysis skipped because the simulation ' ...
                'ended with an error.\n']);
            return;
        end
        if run.SignalCount == 0
            fprintf(['\nPost-flight analysis skipped because no completed ' ...
                'flight log is available.\n']);
            return;
        end
        source = run;
        hasStates = evalin('base', 'exist(''ACStates'', ''var'')') == 1;
        hasCommands = ...
            evalin('base', 'exist(''PilotCommands'', ''var'')') == 1;
        if hasStates && hasCommands
            source = struct( ...
                'ACStates', evalin('base', 'ACStates'), ...
                'PilotCommands', evalin('base', 'PilotCommands'));
        end
    end

    context = resolveContext(modelName);
    context = mergeStruct(context, options.Context);
    if ~isfinite(options.GroundElevation_m)
        options.GroundElevation_m = contextValue( ...
            context, 'GroundElevation_m', NaN);
    end

    flightData = extractFlightData(source, options.GroundElevation_m);
    result = analyzeFlightData(flightData, options, context);
    [report, lines] = formatFlightAnalysisReport(result);

    fprintf('\n%s\n\n', report);
    if options.AssignToBaseWorkspace
        simulation=struct;
        if evalin('base','exist(''simulation'',''var'')'), simulation=evalin('base','simulation'); end
        simulation.Results=result;
        assignin('base','simulation',simulation);
        if strlength(string(options.ResultVariable))>0
            assignin('base', options.ResultVariable, result); % Explicit legacy API request.
        end
    end
    if options.ShowDialog && WorkflowSupportInternal.LocalRuntime.hasDesktop
        msgbox(cellstr(lines), 'Post-Flight Analysis', 'help', 'replace');
    end
catch exception
    result.Status = "Analysis error";
    result.ErrorIdentifier = string(exception.identifier);
    result.ErrorMessage = string(exception.message);
    incompleteLog = ismember(string(exception.identifier), [ ...
        "FlightAnalysis:MissingLoggedSignal", ...
        "FlightAnalysis:InsufficientData", ...
        "FlightAnalysis:InvalidTime"]);
    if callbackInvocation && incompleteLog
        fprintf(['\nPost-flight analysis skipped because the simulation ' ...
            'did not produce a complete flight log.\n']);
    else
        warning('FlightAnalysis:PostProcessingFailed', ...
            'Post-flight analysis failed: %s', exception.message);
    end
end

clear cleanup
end

function options = resolvedOptions()
options = defaultFlightAnalysisOptions;
if evalin('base','exist(''simulation'',''var'')')
    simulation=evalin('base','simulation');
    if isfield(simulation,'Analysis') && isfield(simulation.Analysis,'Options')
        options=mergeStruct(options,simulation.Analysis.Options);
    end
end
if evalin('base', 'exist(''flightAnalysisOptions'', ''var'')')
    override = evalin('base', 'flightAnalysisOptions');
    if isstruct(override)
        options = mergeStruct(options, override);
    end
end
if evalin('base', 'exist(''competition'', ''var'')')
    competition = evalin('base', 'competition');
    if isstruct(competition) && isscalar(competition)
        options.Competition = mergeStruct( ...
            options.Competition, competition);
    end
end
if evalin('base', 'exist(''flightAnalysisScoring'', ''var'')')
    scoring = evalin('base', 'flightAnalysisScoring');
    if isstruct(scoring)
        options.Competition = mergeStruct( ...
            options.Competition, scoring);
    end
end
if exist('simulation','var') && isfield(simulation,'Analysis') && isfield(simulation.Analysis,'LegacyScoring')
    options.Competition=mergeStruct(options.Competition,simulation.Analysis.LegacyScoring);
end
end

function context = resolveContext(modelName)
context = struct;
context.EnvironmentName = 'Unknown';
context.EnvironmentMultiplier = 1;
context.EmptyMass_kg = NaN;
context.PayloadMass_kg = NaN;
context.GroundElevation_m = NaN;

if strlength(modelName) > 0 && bdIsLoaded(modelName)
    environmentBlocks = find_system(char(modelName), ...
        'SearchDepth', 1, ...
        'MatchFilter', @Simulink.match.allVariants, ...
        'BlockType', 'SubSystem', ...
        'MaskType', 'SAE Aero Environment');
    if isscalar(environmentBlocks)
        environment = EnvironmentMask.resolveForBlock( ...
            environmentBlocks{1});
        context.EnvironmentName = environment.Name;
        context.EnvironmentMultiplier = environment.Multiplier;
        context.GroundElevation_m = ...
            environment.Location.Elevation_MSL_m;
    end

    aircraftBlock = char(modelName + "/Aircraft Dynamics");
    if getSimulinkBlockHandle(aircraftBlock) > 0
        try
            modelInitial = slResolve('initial', aircraftBlock);
            context = applyInitialContext(context, modelInitial);
        catch exception
            warning('FlightAnalysis:InitialStateResolution', ...
                'Could not resolve model initial state: %s', ...
                exception.message);
        end
    end
end

if evalin('base', 'exist(''initial'', ''var'')')
    initial = evalin('base', 'initial');
    context = applyInitialContext(context, initial, true);
end
if evalin('base','exist(''mass'',''var'')')
    mass=evalin('base','mass');
    if isfield(mass,'Empty'), context.EmptyMass_kg=mass.Empty; end
    if isfield(mass,'Payload'), context.PayloadMass_kg=mass.Payload; end
end
end

function context = applyInitialContext(context, initial, fallbackOnly)
if nargin < 3
    fallbackOnly = false;
end
if ~isstruct(initial)
    return;
end
if isfield(initial, 'Mass')
    if isfield(initial.Mass, 'Empty') && ...
            (~fallbackOnly || ~isfinite(context.EmptyMass_kg))
        context.EmptyMass_kg = initial.Mass.Empty;
    end
    if isfield(initial.Mass, 'Payload') && ...
            (~fallbackOnly || ~isfinite(context.PayloadMass_kg))
        context.PayloadMass_kg = initial.Mass.Payload;
    end
end
if isfield(initial, 'Altitude_MSL') && ...
        (~fallbackOnly || ~isfinite(context.GroundElevation_m))
    context.GroundElevation_m = initial.Altitude_MSL;
elseif isfield(initial, 'Xe') && numel(initial.Xe) >= 3 && ...
        (~fallbackOnly || ~isfinite(context.GroundElevation_m))
    context.GroundElevation_m = -initial.Xe(3);
end
end

function merged = mergeStruct(base, override)
merged = base;
if isempty(override)
    return;
end
if ~isstruct(override) || ~isscalar(override)
    error('FlightAnalysis:InvalidOptions', ...
        'Flight-analysis options must be a scalar struct.');
end

fields = fieldnames(override);
for fieldIndex = 1:numel(fields)
    name = fields{fieldIndex};
    if isfield(merged, name) && isstruct(merged.(name)) && ...
            isstruct(override.(name)) && isscalar(merged.(name)) && ...
            isscalar(override.(name))
        merged.(name) = mergeStruct(merged.(name), override.(name));
    else
        merged.(name) = override.(name);
    end
end
end

function value = contextValue(context, fieldName, fallback)
if isfield(context, fieldName)
    value = context.(fieldName);
else
    value = fallback;
end
end

function acquired = analysisGuard(action)
persistent analysisInProgress
if isempty(analysisInProgress)
    analysisInProgress = false;
end

if action == "acquire"
    acquired = ~analysisInProgress;
    if acquired
        analysisInProgress = true;
    end
else
    analysisInProgress = false;
    acquired = true;
end
end
