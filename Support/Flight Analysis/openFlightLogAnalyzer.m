function review = openFlightLogAnalyzer(source, options)
%OPENFLIGHTLOGANALYZER Prepare one flight and launch the built-in UAV app.
% Open Virtual_Environment.prj first. With no input, use the latest retained
% run. A saved MAT/CSV, RunID, review or explicit simulation output also works.
% Also accepts exportFlightLog MAT files; SelectFile=true opens a file picker.
% An exported log is loaded as saved (review=[]); no historical reanalysis.
% In the app select Import > From Workspace: saeFlightLog + saeFlightMapping.
% The app's workspace importer requires two top-level variables (log + mapping).
% Review state is kept in simulation.Results, not a third standalone variable.
% It never saves or submits a flight and does not install another app.
arguments
    source = []
    options.Variable {mustBeTextScalar} = ""
    options.Snapshot (1,1) struct = struct
    options.Reanalyze (1,1) logical = false
    options.SelectFile (1,1) logical = false
    options.Launch (1,1) logical = true
end
root=submissionProjectRoot; % Require the intended project and its managed paths.
review=[];
if options.SelectFile
    assert(isempty(source),'FlightLog:ConflictingSelection','Provide a source or select a file, not both.');
    [name,folder]=uigetfile('*.mat','Select exported analyzer data or a recorded flight', ...
        fullfile(root,'Results',filesep));
    if isequal(name,0), return; end
    source=fullfile(string(folder),string(name));
end
isExport=false;
if (ischar(source) || (isstring(source) && isscalar(source))) && endsWith(lower(string(source)),'.mat')
    file=postFlightSourceFile(source);
    assert(isfile(file),'FlightLog:FileNotFound','Flight file not found: %s',file);
    variables=string({whos('-file',file).name});
    isExport=any(ismember(["flightLogExport","saeFlightLog","saeFlightMapping"],variables));
end
if isExport
    assert(~options.Reanalyze && isempty(fieldnames(options.Snapshot)) && string(options.Variable)=="", ...
        'FlightLog:ExportImmutable','Exported logs load as saved. Reanalyze the original flight instead.');
    [logData,mapper]=loadFlightLog(file);
    olderAmbiguity=isfield(logData,'UnavailableSignals') && ...
        any(contains(logData.UnavailableSignals.Reason,"Ambiguous duplicate"));
    if ~any(mapper.MappedSignals=="LocalENU") || olderAmbiguity
        fprintf(['\nThis export may predate the app-gallery mapping fix. To recover omitted channels,\n' ...
            'use Flight Analysis Report (optional) > Review / export run, select the ORIGINAL full flight recording,\n' ...
            'and export to a NEW filename. Reopening this export cannot restore omitted data.\n' ...
            'Local position plots also require an established ground reference.\n']);
    end
else
    [logData,mapper,review]=prepareFlightLog(source,Variable=options.Variable, ...
        Snapshot=options.Snapshot,Reanalyze=options.Reanalyze);
end
assignin('base','saeFlightLog',logData);
assignin('base','saeFlightMapping',mapper);
if ~isempty(review)
    simulation=struct;
    if evalin('base','exist(''simulation'',''var'')'), simulation=evalin('base','simulation'); end
    simulation.Results=review;
    assignin('base','simulation',simulation);
end
if options.Launch, flightLogAnalyzer; end
fprintf(['\nFlight Log Analyzer data ready: %s\n' ...
    'In the app: Import > From Workspace; select saeFlightMapping, then saeFlightLog, then Import.\n' ...
    'R2025b requires this Import confirmation; launching the app alone does not import the data.\n' ...
    'Then Add Figure and choose an available gallery plot (for example Height or Trajectory).\n' ...
    'Custom XY/XYZ plots start empty: Add Signal, assign each axis, then Update.\n' ...
    'For XYZ use LocalENU.X (East), LocalENU.Y (North), LocalENU.Z (height).\n' ...
    'For controls/speed use Timeseries, Add Signal, choose a Y-Axis channel, then Update.\n' ...
    'After import, Save Session creates an app-native file for Open Session next time.\n' ...
    'For event markers: Annotate > Add Function > saeFlightEventPoints (Point).\n' ...
    'For ground-roll windows: add saeGroundRollRegions (ROI).\n' ...
    'New challenge records use detected roll start; legacy records retain their original assumptions.\n' ...
    'Summary: saeFlightLog.Summary; unavailable channels: saeFlightLog.UnavailableSignals.\n' ...
    'No submission or results files were created.\n'],logData.RunID);
end
