function results=finalizePendingFlightRuns(model)
%FINALIZEPENDINGFLIGHTRUNS Recover stopped flights when timer callbacks lag.
% finalizePendingFlightRuns("FlightSimualtion") after sim returns, or run the
% Flight Analysis Report shortcut. With no argument, inspect all pending jobs
% belonging to the current project. No model is loaded, run, stopped or saved.
% One synchronous check per job: missing metadata stays pending (subject to
% the existing finalizer poll limit). Repeated calls do not duplicate records.
% Completed means record finalization, not mission pass/submission eligibility.
% Captured analysis options control text reports, figures and dialogs. This
% never saves candidate MAT files or submission assets. No base temporaries.
arguments
    model (1,1) string = ""
end
root=submissionProjectRoot;
results=WorkflowSupportInternal.FlightRunFinalizer.recover(string(root),model);
if nargout==0
    if isempty(results)
        fprintf('No pending flight finalizers for this project/model.\n');
    else
        disp(results);
    end
end
end
