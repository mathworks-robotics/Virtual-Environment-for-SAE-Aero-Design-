function [root, project] = packageProjectRoot
% Require the real project, not an independently opened model or live script.
root = string(fileparts(fileparts(fileparts(mfilename('fullpath')))));
root = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(root)));
project = matlab.project.rootProject;
matches = false;
if ~isempty(project)
    actual = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(project.RootFolder)));
    if ispc, matches=strcmpi(actual,root); else, matches=strcmp(actual,root); end
end
if ~matches
    error('ProjectPackage:ProjectNotOpen','Open Virtual_Environment.prj before using the submission workflow.');
end
end
