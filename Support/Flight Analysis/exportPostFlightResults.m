function folder = exportPostFlightResults(review, options)
%EXPORTPOSTFLIGHTRESULTS Explicitly export an analysis-only results bundle.
% Files are written to a new Results/PostFlight_<unique ID>/ directory. This
% never saves a submission, overwrites a flight, or changes the session registry.
arguments
    review (1,1) struct
    options.Confirm {mustBeMember(options.Confirm,["ask","export","cancel"])} = "ask"
    options.IncludeFigures (1,1) logical = true
end
folder = "";
root = submissionProjectRoot;
if options.Confirm == "cancel", return; end
if ~isfield(review,'ReviewSchemaVersion') || ~isequal(review.ReviewSchemaVersion,1) || ...
        ~all(isfield(review,{'FlightData','Summary','Events','Checks','MissingInputs','Report'}))
    error('PostFlight:InvalidReview','Export a review returned by readPostFlightResults.');
end
if options.Confirm == "ask"
    if ~WorkflowSupportInternal.LocalRuntime.hasDesktop
        error('PostFlight:ConfirmationRequired','Review the results, then specify Confirm="export".');
    end
    answer = questdlg('Save this review, telemetry and result tables to a new local Results folder? This does not submit the flight.', ...
        'Export Post-Flight Results','Export','Cancel','Cancel');
    if ~strcmp(answer,'Export'), return; end
end
parent = string(fullfile(root,'Results'));
canonical = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(parent)));
canonicalRoot = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(root)));
if ~startsWith(lower(canonical),lower(canonicalRoot+filesep))
    error('PostFlight:OutsideProject','Results must remain inside this project.');
end
if ~isfolder(parent), mkdir(parent); end
% Unique directory and no replace option; a prior export is never overwritten.
folder = fullfile(parent,"PostFlight_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-'));
assert(WorkflowSupportInternal.LocalRuntime.mkdirNew(folder),'PostFlight:DestinationExists','Output folder already exists.');
try
    postFlightResults = review;
    save(fullfile(folder,'postFlightResults.mat'),'postFlightResults','-v7.3');
    writetable(review.FlightData,fullfile(folder,'flightData.csv'));
    writetable(review.Summary,fullfile(folder,'summary.csv'));
    writetable(review.Events,fullfile(folder,'events.csv'));
    if width(review.Checks)>0
        writetable(review.Checks,fullfile(folder,'flightChecks.csv'));
    end
    writetable(review.MissingInputs,fullfile(folder,'missingInputs.csv'));
    writelines(review.Report,fullfile(folder,'report.txt'));
    if isfield(review,'Phases'), writetable(review.Phases,fullfile(folder,'phases.csv')); end
    if isfield(review,'Turns'), writetable(review.Turns,fullfile(folder,'turns.csv')); end
    if options.IncludeFigures && ~isempty(review.FlightData)
        figureHandle=plotPostFlightResults(review,Visible="off");
        closeFigure=onCleanup(@()close(figureHandle));
        exportgraphics(figureHandle,fullfile(folder,'flightPerformance.png'),'Resolution',150);
        clear closeFigure
    end
    % Written last: its presence distinguishes complete exports from interrupted ones.
    writelines("Complete analysis export. Not a submission flight.",fullfile(folder,'COMPLETE.txt'));
catch exception
    error('PostFlight:ExportFailed', ...
        'Export is incomplete. Partial files were retained at %s. Cause: %s',folder,exception.message);
end
fprintf('Post-flight analysis exported: %s\nNo submission was created.\n',folder);
end
