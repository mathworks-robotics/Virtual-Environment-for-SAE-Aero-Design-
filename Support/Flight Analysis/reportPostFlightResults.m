function review = reportPostFlightResults(record, options)
%REPORTPOSTFLIGHTRESULTS Present a recorded flight in the Command Window.
% WriteReport saves text only. The optional dialog explicitly saves candidates.
arguments
    record (1,1) struct
    options.ShowDialog (1,1) logical = false
    options.ShowPlots (1,1) logical = true
    options.AssignToBaseWorkspace (1,1) logical = false
    options.WriteReport (1,1) logical = false
    options.Progress = []
end
progress=options.Progress;
if isempty(progress)
    progress=WorkflowSupportInternal.PostProcessingClock(record.RunID);
end
assert(isa(progress,'WorkflowSupportInternal.PostProcessingClock') && ...
    ~progress.Finished && progress.RunID==string(record.RunID),'PostFlight:TimingRunMismatch', ...
    'The timing counter must be active and belong to this flight.');
cleanup=onCleanup(@()progress.finish("Interrupted or failed"));
completionStatus="Completed";
progress.stage("Preparing report");
progress.startCounter();
review=readPostFlightResults(record);
fprintf('\n%s\n',review.Report);
review.TextReport=struct('File',"",'Error',"");
if options.WriteReport
    progress.stage("Writing text report");
    try
        review.TextReport.File=writeFlightTextReport(review);
        fprintf('Text report: %s\n',review.TextReport.File);
    catch exception
        completionStatus="Completed with presentation warnings";
        review.TextReport.Error=string(exception.message);
        warning('PostFlight:TextReportFailed', ...
            'Run %s remains available; text report was not saved: %s',record.RunID,exception.message);
    end
end
if options.AssignToBaseWorkspace
    progress.stage("Publishing review");
    simulation=struct;
    if evalin('base','exist(''simulation'',''var'')'), simulation=evalin('base','simulation'); end
    simulation.Results=review;
    assignin('base','simulation',simulation);
end
if options.ShowPlots && ~isempty(review.FlightData)
    progress.stage("Creating flight performance plots");
    try
        plotPostFlightResults(review);
    catch exception
        completionStatus="Completed with presentation warnings";
        warning('PostFlight:PlotsFailed','The report and run remain available: %s',exception.message);
    end
end
dialog=[];
progress.stage("Checking results-window availability");
if options.ShowDialog && WorkflowSupportInternal.LocalRuntime.hasDesktop
    progress.stage("Creating results window");
    dialog=showFlightRunDialog(record,review);
end
if options.ShowPlots || ~isempty(dialog)
    progress.stage("Flushing UI updates (drawnow)");
    drawnow;
end
review.PostProcessing=progress.finish(completionStatus);
disp(review.PostProcessing.Stages);
if ~isempty(dialog) && isgraphics(dialog)
    dialog.UserData.PostProcessing=review.PostProcessing;
    % Also clean an existing dialog created before this display update.
    summary=findall(dialog,'Tag','FlightRunSummary');
    if ~isempty(summary)
        lines=string(summary.Value);
        summary.Value=cellstr(lines(~startsWith(lines,"Post-processing elapsed:")));
    end
end
if options.AssignToBaseWorkspace && evalin('base','exist(''simulation'',''var'')')
    % Preserve any newer result published by a re-entrant UI callback.
    simulation=evalin('base','simulation');
    if isfield(simulation,'Results') && isfield(simulation.Results,'Source') && ...
            isfield(simulation.Results.Source,'RunID') && ...
            string(simulation.Results.Source.RunID)==string(record.RunID)
        simulation.Results.PostProcessing=review.PostProcessing;
        assignin('base','simulation',simulation);
    end
end
end
