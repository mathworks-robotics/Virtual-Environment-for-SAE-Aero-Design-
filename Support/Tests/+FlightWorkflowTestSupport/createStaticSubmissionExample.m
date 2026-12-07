function example = createStaticSubmissionExample(className,variant)
% Create one explicitly requested practice run, preserving the user's session.
arguments
    className (1,1) string {mustBeMember(className,["Regular","Advanced","Micro"])}
    variant (1,1) string {mustBeMember(variant,["Practice","CurrentInputs"])} = "Practice"
end
root = submissionProjectRoot;
previousSetup = aircraftSetupSession('get');
previousConfiguration = aircraftConfigurationSession('get');
wasLoaded = bdIsLoaded('FlightSimualtion');
restore = onCleanup(@()restoreSetup(previousSetup,previousConfiguration,wasLoaded));
if className=="Advanced"
    setupFile = "Support/Tests/Fixtures/setupSubmissionExample.m";
    inputs = struct('TotalMass_kg',1.25); % Same static payload as this example setup.
    loading = struct('Mode',"Use setup (same loading)");
elseif className=="Regular"
    setupFile = "Support/Tests/Fixtures/setupSubmissionRegularExample.m";
    inputs = FlightWorkflowTestSupport.regularSubmissionInputs;
    loading = struct('Mode',"Use setup (same loading)");
elseif variant=="CurrentInputs"
    setupFile = "Support/Tests/Fixtures/setupSubmissionMicroCurrent.m";
    inputs = struct; loading = struct;
else
    setupFile = "Support/Tests/Fixtures/setupSubmissionMicroExample.m";
    [inputs,loading] = FlightWorkflowTestSupport.microSubmissionInputs;
end
aircraft = sampleAircraft(root,setupFile);
competition = buildCompetitionValidationInput( ...
    struct('Competition',"SAE AERO DESIGN",'Class',className),inputs);
% The unchanged-input case has no class payload declaration. Omit the field
% rather than storing generic missing objects or inventing zero article mass.
if isempty(fieldnames(inputs)), competition = rmfield(competition,'Payload'); end
if ~isempty(fieldnames(loading)), competition.LoadingProfile = loading; end
configuration = completeAircraftValidation(aircraft,competition);
competition = configuration.Competition;
runID = "Run_SYNTHETIC_"+className+"_"+variant+"_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-');
origin = "Synthetic "+className+" "+variant+" submission exercise; no simulation was run";
settings = defaultFlightAnalysisOptions;
settings.ShowDialog = false;
settings.AssignToBaseWorkspace = false;
settings.GroundElevation_m = 0;
settings.Competition = competition;
if className=="Regular"
    settings.Competition.EmptyBottleCount = inputs.EmptyBottleCount;
    settings.Competition.FilledBottleCount = inputs.FilledBottleCount;
end
% The synthetic data does not establish runway geometry or flight events.
snapshot = struct('SchemaVersion',1,'RunID',runID, ...
    'CapturedUTC',string(datetime('now','TimeZone','UTC')), ...
    'Aircraft',configuration.Aircraft,'Competition',competition, ...
    'ConfigurationLink',linkFlightConfiguration(configuration.Aircraft,competition), ...
    'DesignValidation',configuration.Validation.Report,'AnalysisOptions',settings, ...
    'Environment',struct('Name',"Synthetic example - sea level standard", ...
    'Multiplier',1,'Location',struct('Elevation_MSL_m',0)), ...
    'SubmissionEnvironment',"SyntheticExample",'IsSynthetic',true,'DataOrigin',origin, ...
    'Model',struct('Name',"FlightSimualtion",'File',"Simulation/FlightSimualtion.slx", ...
    'FileSHA256',submissionFileHash("Simulation/FlightSimualtion.slx"), ...
    'UnsavedChanges',false,'Executed',false,'IdentityRole',"Referenced template only"));
if isfield(configuration,'BaseAircraft')
    snapshot.BaseAircraft = configuration.BaseAircraft;
    snapshot.BaseAircraftFingerprint = configuration.BaseAircraftFingerprint;
    snapshot.LoadingProfile = competition.LoadingProfile;
end
time = (0:0.1:10).';
zero = zeros(size(time));
telemetry = table(time,zero,zero,zero,zero,zero, ...
    'VariableNames',{'Time_s','North_m','East_m','AltitudeMSL_m','AltitudeAGL_m','GroundSpeed_mps'});
record = buildFlightRecord(telemetry,snapshot, ...
    struct('Status',"Synthetic",'Message',origin));
record.IsSynthetic = true;
record.DataOrigin = origin;
assert(record.DataStatus=="Available" && record.Analysis.Status=="No takeoff detected", ...
    'SubmissionExample:UnexpectedAnalysis','Synthetic data did not produce the expected no-takeoff result.');
% Exercise the normal explicit-save API, without retaining this synthetic run
% as the latest real simulation in the in-memory registry.
previousLatest = [];
try
    previousLatest = flightRunSession('get');
catch exception
    if ~strcmp(exception.identifier,'FlightRecord:RunUnavailable'), rethrow(exception); end
end
restoreRun = onCleanup(@()restoreRegistry(runID,previousLatest));
flightRunSession('finish',runID,record);
flightFile = submissionRelativePath(saveFlightForSubmission(runID,Confirm="save"));
clear restoreRun
info = newSubmissionInfo;
info.Team = struct('Name',className+" Example - SYNTHETIC", ...
    'University',"Example University",'Country',"India",'Number',"0307");
info.Competition = struct('Name',"SAE AERO DESIGN",'Year',2027,'Class',className,'Event',"East");
info.Configuration = struct('File',configuration.SavedFile,'ID',configuration.ConfigurationID);
info.AircraftSetup = aircraftSetupReference(configuration);
% Selection in the wizard is deliberate; merely creating examples is not selection.
draftFile = "Submission/Example_"+extractAfter(runID,"Run_SYNTHETIC_")+".json";
saveSubmissionInfo(info,File=draftFile,Confirm="save",RequireNew=true);
example = struct('SetupFile',info.AircraftSetup.File,'FlightFile',flightFile, ...
    'RunID',runID,'DraftFile',draftFile,'ConfigurationFile',configuration.SavedFile, ...
    'Team',info.Team,'Competition',info.Competition,'ClassInputs',inputs, ...
    'Variant',variant,'PayloadMass_kg',configuration.Aircraft.initial.Mass.Payload, ...
    'DesignStatus',string(configuration.Validation.Report.OverallStatus), ...
    'FlightStatus',string(record.Analysis.Status), ...
    'GeneratedFiles',[configuration.SavedFile;flightFile;draftFile]);
disp(example)
disp("Open prepareSubmission(DraftFile=example.DraftFile) to review the setup and design checks.")
disp("This stationary synthetic fixture is not a mission submission. Export requires two site-specific recordings and your report PDF.")
disp("Synthetic practice data only. The main draft, aircraft, and latest simulation were not replaced.")
end

function aircraft = sampleAircraft(root,setupFile)
run(fullfile(root,setupFile));
aircraft = setupAircraft;
end

function restoreRegistry(runID,previousLatest)
flightRunSession('remove',runID);
if ~isempty(previousLatest), flightRunSession('finish',runID,previousLatest); end
end

function restoreSetup(setup,configuration,wasLoaded)
aircraftSetupSession('set',setup);
aircraftConfigurationSession('set',configuration);
if ~wasLoaded && bdIsLoaded('FlightSimualtion') && ...
        strcmp(get_param('FlightSimualtion','Dirty'),'off') && ...
        strcmp(get_param('FlightSimualtion','SimulationStatus'),'stopped')
    close_system('FlightSimualtion',0);
end
end
