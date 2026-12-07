function varargout = checkProjectDependencies(options)
%CHECKPROJECTDEPENDENCIES Check software and offer MATLAB Add-Ons installation.
% checkProjectDependencies checks only; it never downloads or opens an installer.
% checkProjectDependencies(Mode="install") retries missing dependency setup.
% Startup uses Mode="startup": check every time, attempt setup once per session.
% Interactive startup initializes Java using the existing runtime/OpenJDK add-on.
% Batch modes check only. Products/OpenJDK require Add-Ons installation UI.
% An explicit output returns the report; no base-workspace variables are added.
arguments
    options.Mode (1,1) string {mustBeMember(options.Mode,["check","startup","install"])} = "check"
end
persistent startupAttempted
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
    if report.Ready
        fprintf('SAE Aero Design: required software dependencies are available (%s).\n',report.Release);
    else
        fprintf('SAE Aero Design: software dependencies need attention (%s).\n',report.Release);
        disp(report.Items(report.Items.Required & report.Items.Status~="Available", ...
            {'Name','Status','Action'}));
    end
    for index=1:numel(report.Messages)
        fprintf('%s\n',report.Messages(index));
    end
catch exception
    % Dependency discovery must not prevent opening the project or Overview.
    warning('VirtualEnvironment:DependencyCheckFailed', ...
        'Dependency check could not finish: %s. Use Home > Add-Ons, then run checkProjectDependencies.',exception.message);
    report=struct('Ready',false,'Release',string(version('-release')), ...
        'Items',table,'Messages',string(exception.message));
end
if nargout>0, varargout{1}=report; end
end
