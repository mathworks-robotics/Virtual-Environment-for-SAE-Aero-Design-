function reviews = reviewSelectedFlights(source,options)
%REVIEWSELECTEDFLIGHTS Select retained runs or saved MAT files for analysis.
% reviewSelectedFlights("Run_<ID>") or reviewSelectedFlights([file1,file2]).
% With no source, offer standard dialogs; Cancel leaves workspace/files alone.
% Aircraft setup and original records are never modified. No automatic save.
arguments
    source = []
    options.Export (1,1) logical = false
    options.ShowPlots (1,1) logical = false
    options.AssignToBaseWorkspace (1,1) logical = true
    options.FlightLog (1,1) string {mustBeMember(options.FlightLog, ...
        ["none","ask","export","export-and-open"])} = "none"
end
root=submissionProjectRoot;
reviews=cell(0,1);
if isempty(source)
    assert(WorkflowSupportInternal.LocalRuntime.hasDesktop,'FlightReport:SelectionRequired', ...
        'Provide explicit run IDs or MAT filenames without a MATLAB desktop.');
    kind=questdlg('Select flights retained in this session or previously saved flight MAT files.', ...
        'Flight Analysis Report','Session runs','Saved files','Cancel','Session runs');
    if strcmp(kind,'Session runs')
        runs=listFlightRuns;
        runs=runs(runs.DataStatus=="Available",:);
        if isempty(runs)
            fprintf('No usable session flights. Run a simulation or choose Saved files.\n');
            return
        end
        labels=runs.Environment+" | "+runs.FlightStatus+" | "+runs.RunID;
        [selected,ok]=listdlg('PromptString','Select flight(s) to review:', ...
            'ListString',cellstr(labels),'SelectionMode','multiple', ...
            'ListSize',[850 280],'Name','Flight Analysis Report');
        if ~ok, return; end
        source=runs.RunID(selected);
    elseif strcmp(kind,'Saved files')
        [files,folder]=uigetfile('*.mat','Select saved flight recordings', ...
            fullfile(root,'Results',filesep),'MultiSelect','on');
        if isequal(files,0), return; end
        source=fullfile(string(folder),string(files));
    else
        return
    end
end
if isstruct(source) || isa(source,'Simulink.SimulationOutput')
    sources={source};
else
    sources=cellstr(string(source(:)));
end
for k=1:numel(sources)
    review=readPostFlightResults(sources{k});
    % Reformat an exported review, but never recompute its archived analysis.
    if isfield(review.Analysis,'Mission'), review.Report=formatFlightReport(review); end
    fprintf('\n%s\n',review.Report);
    if options.ShowPlots, plotPostFlightResults(review); end
    if options.Export, exportPostFlightResults(review); end
    action=options.FlightLog;
    if action=="ask"
        answer=questdlg(sprintf('Flight: %s\nExport mapped data for Flight Log Analyzer?',review.Source.RunID), ...
            'Flight Log Analyzer','Export MAT','Export + open','Skip','Skip');
        action="none";
        if strcmp(answer,'Export MAT'), action="export"; end
        if strcmp(answer,'Export + open'), action="export-and-open"; end
    end
    if any(action==["export","export-and-open"])
        confirm="export";
        if options.FlightLog=="ask", confirm="ask"; end
        file=exportFlightLog(review,Confirm=confirm);
        if file~="" && action=="export-and-open", openFlightLogAnalyzer(file); end
    end
    reviews{end+1,1}=review; %#ok<AGROW>
    if options.AssignToBaseWorkspace
        runtime=struct;
        if evalin('base','exist(''simulation'',''var'')'), runtime=evalin('base','simulation'); end
        runtime.Results=review;
        assignin('base','simulation',runtime);
    end
end
fprintf(['\nReview does not save or submit the flight. Use saveFlightForAnalysis("Run_<ID>")\n' ...
    'to keep a session flight, or exportPostFlightResults(simulation.Results) for its report.\n']);
end
