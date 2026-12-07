function completeFlightRun(model)
%COMPLETEFLIGHTRUN StopFcn: finalize the exact run after recorder termination.
arguments
    model {mustBeTextScalar}
end
snapshot = flightRunSession('take',model);
if isempty(snapshot)
    return;
end
try
    run = Simulink.sdi.getCurrentSimulationRun(char(model));
    if isempty(run) || ~isvalid(run) || run.SignalCount == 0
        fprintf('\nThis attempt produced no flight log; no record available to save.\n');
        return;
    end
    if (isfinite(snapshot.CurrentSdiID) && double(run.id)~=snapshot.CurrentSdiID) || ...
            (~isfinite(snapshot.CurrentSdiID) && any(snapshot.SdiIDsAtStart==run.id))
        error('FlightRecord:StaleRun','The available SDI run does not belong to this attempt.');
    end
    root=currentProject().RootFolder;
    runID=run.id;
    progress=WorkflowSupportInternal.PostProcessingClock(snapshot.RunID);
    finalizer=WorkflowSupportInternal.FlightRunFinalizer( ...
        @()readTermination(root,runID,progress), ...
        @(termination)retainAndReport(root,runID,snapshot,termination,progress));
    WorkflowSupportInternal.FlightRunFinalizer.track(root,string(model),snapshot.RunID,finalizer);
    start(finalizer);
    fprintf('\nFinalizing recorded flight: %s\n',snapshot.RunID);
catch exception
    warning('FlightRecord:CompletionFailed', ...
        'Could not retain this flight: %s',exception.message);
end
end

function termination=readTermination(root,runID,progress)
assertProject(root);
progress.tick(false);
run=Simulink.sdi.getRun(runID); % Never use the latest/current run here.
termination=struct('Status',string(run.Status), ...
    'Message',string(run.StopEventDescription), ...
    'Errors',string(run.ExecutionErrors),'SdiRunID',runID);
end

function retainAndReport(root,runID,snapshot,termination,progress)
    cleanup=onCleanup(@()progress.finish("Interrupted or failed"));
    assertProject(root);
    progress.stage("Extracting logs and measuring flight");
    progress.startCounter();
    record=buildFlightRecord(Simulink.sdi.getRun(runID),snapshot,termination);
    progress.stage("Retaining flight record");
    published=flightRunSession('retain',"",record);
    if ~published.Added
        progress.finish("Already retained");
        return;
    end
    if snapshot.AnalysisOptions.Enabled
        options = snapshot.AnalysisOptions;
        showPlots=true;
        if isfield(options,'ShowPlots'), showPlots=options.ShowPlots; end
        try
            reportPostFlightResults(record,ShowDialog=options.ShowDialog,ShowPlots=showPlots, ...
                WriteReport=true,AssignToBaseWorkspace=options.AssignToBaseWorkspace && published.Latest, ...
                Progress=progress);
        catch presentationError
            progress.finish("Report presentation failed");
            % A presentation failure must not discard a captured flight or
            % make the preceding flight appear to be this attempt's result.
            warning('PostFlight:PresentationFailed', ...
                'Run %s is retained, but its report could not open: %s', ...
                record.RunID,presentationError.message);
        end
    end
    progress.finish("Completed");
    fprintf(['\nRun retained in memory: %s\n' ...
        'No submission files were created. Review the report and use Save candidate\n' ...
        'in the completion dialog, or use saveFlightForAnalysis.\n' ...
        'Use listFlightRuns to select an earlier run in this session.\n\n'],record.RunID);
end

function assertProject(root)
project=matlab.project.rootProject;
if isempty(project) || ~strcmpi(project.RootFolder,root)
    error('FlightRecord:ProjectChanged', ...
        'Project changed before finalization. No report was written into the new project.');
end
end
