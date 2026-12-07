function info = virtualEnvironmentProjectInfo(root)
%VIRTUALENVIRONMENTPROJECTINFO Read project identity without executing setup.
% info = virtualEnvironmentProjectInfo uses this helper's project directory,
% never the current working folder. An explicit root must be absolute.
% The metadata is a compatibility contract, not a trust/security certificate.
arguments
    root {mustBeTextScalar} = fileparts(fileparts(mfilename('fullpath')))
end
root = string(root);
if ismissing(root) || strlength(root)==0 || ~WorkflowSupportInternal.LocalRuntime.isAbsolute(char(root))
    error('VirtualEnvironment:AbsoluteRootRequired','Select an absolute project directory.');
end
root = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(root)));
metadata = fullfile(root,'resources','virtualEnvironment.json');
if ~isfile(metadata)
    error('VirtualEnvironment:InvalidProject','Project identity is missing from: %s',root);
end
info = readstruct(metadata,FileType='json');
required = {'ProjectID','InterfaceVersion','ProjectFile','DisplayName','BackendVersion'};
if ~isscalar(info) || ~all(isfield(info,required)) || ...
        ~isequal(string(info.ProjectID),"AeroDesignVirtualEnvironment") || ...
        ~isequal(info.InterfaceVersion,1)
    error('VirtualEnvironment:IncompatibleProject','This project does not support submission interface version 1.');
end
name = string(info.ProjectFile);
if ~isscalar(name) || ismissing(name) || ...
        isempty(regexp(name,'^[A-Za-z][A-Za-z0-9_]*\.prj$','once')) || ...
        ~isfile(fullfile(root,name)) || ...
        ~isfolder(fullfile(root,'resources','project')) || ...
        ~isfile(fullfile(root,'Support','prepareSubmission.m'))
    error('VirtualEnvironment:InvalidProject','The selected project is incomplete: %s',root);
end
info.RootFolder = root;
info.ProjectFile = name;
info.ProjectPath = fullfile(root,name);
info.ArchivePrefix = erase(name,'.prj');
end
