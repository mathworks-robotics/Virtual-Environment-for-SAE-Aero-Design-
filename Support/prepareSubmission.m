function app = prepareSubmission(options)
%PREPARESUBMISSION Open the native submission wizard in the existing project.
% Open Virtual_Environment.prj first. This does not run setup, save flights, or upload data.
% prepareSubmission starts blank; saved drafts are never loaded automatically.
% prepareSubmission(DraftFile="Submission/submissionInfo.json") resumes that draft.
arguments
    options.DraftFile (1,1) string = ""
end
submissionProjectRoot;
virtualEnvironmentProjectInfo;
assertSubmissionDependencies;
draftFile = options.DraftFile;
if ismissing(draftFile) || draftFile~=""
    draftFile = submissionDraftPath(draftFile);
end
app = SubmissionWorkflow.Views.SubmissionProcess;
if isempty(app.UIFigure) || ~isvalid(app.UIFigure)
    delete(app);
    error('Submission:AppNotReady', ...
        'The submission app has not been saved as a runnable app. Open it in App Designer, save, and close it first.');
end
if draftFile~=""
    try
        app.openDraft(draftFile);
    catch exception
        close(app.UIFigure);
        rethrow(exception)
    end
end
% A shortcut/no-output launch keeps the app alive through its registered UI
% without leaving an app handle in the simulation workspace's ans variable.
if nargout==0, clear app; end
end
