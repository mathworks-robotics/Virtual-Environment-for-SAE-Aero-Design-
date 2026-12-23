function varargout = checkProjectDependencies(options)
%CHECKPROJECTDEPENDENCIES Check software and offer MATLAB Add-Ons installation.
% checkProjectDependencies checks only; it never downloads or opens an installer.
% checkProjectDependencies(Mode="install") retries missing dependency setup.
% Startup uses Mode="startup": check every time, attempt setup once per session.
% Interactive startup initializes Java using the existing runtime/OpenJDK add-on.
% Missing OpenJDK installs automatically on Windows (Windows may request permission).
% Batch modes check only. Missing licensed products use Add-Ons installation UI.
% Mode="details" shows the last check's diagnostics without retrying installation.
% An explicit output returns the report; no base-workspace variables are added.
arguments
    options.Mode (1,1) string {mustBeMember(options.Mode,["check","startup","install","details"])} = "check"
end
persistent startupAttempted lastReport
if options.Mode=="details"
    if isempty(lastReport)
        fprintf('Virtual Environment: no software setup report yet. Run checkProjectDependencies.\n');
    elseif isempty(lastReport.Messages)
        fprintf('Virtual Environment: no software setup errors recorded.\n');
    else
        fprintf('%s\n',lastReport.Messages);
    end
    if nargout>0, varargout{1}=lastReport; end
    return
end
if isempty(startupAttempted), startupAttempted=false; end
mode=options.Mode;
if mode=="startup"
    if batchStartupOptionUsed
        mode="check";
    elseif startupAttempted
        % A support package may have finished installing since the first open.
        % Initialize it without reopening installers or repeating downloads.
        mode="initialize";
    else
        startupAttempted=true;
        mode="install";
    end
end
try
    report=WorkflowSupportInternal.ProjectDependencies.run(mode);
    fprintf('%s\n',WorkflowSupportInternal.ProjectDependencies.summary(report));
catch exception
    % Dependency discovery must not prevent opening the project or Overview.
    fprintf('Virtual Environment - Software setup: check incomplete.\n');
    fprintf('  Action: Open Home > Add-Ons, then run checkProjectDependencies(Mode="install").\n');
    fprintf('  Details: checkProjectDependencies(Mode="details")\n');
    report=struct('Ready',false,'Release',string(version('-release')), ...
        'Items',table,'Messages',string(exception.message));
end
lastReport=report;
if nargout>0, varargout{1}=report; end
end
