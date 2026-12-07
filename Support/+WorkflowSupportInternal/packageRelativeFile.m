function file = packageRelativeFile(root, file)
% Accept only project-relative, ordinary files. Reject links and junctions.
file = replace(string(file),'\','/');
if ~isscalar(file) || ismissing(file) || strlength(file)==0 || ...
        startsWith(file,'/') || contains(file,':') || ...
        any(ismember(split(file,'/'),["",".",".."])) || ...
        contains(file,'*') || contains(file,'?')
    error('ProjectPackage:InvalidPath','Use an explicit project-relative file path.');
end
expected = fullfile(root,file);
if any(strcmpi(split(file,'/'),"ParkedWork"))
    error('ProjectPackage:ExcludedPath','Parked work cannot be packaged: %s',file);
end
actual = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(expected)));
canonicalRoot = string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(root)));
if ~startsWith(lower(actual),lower(canonicalRoot+filesep)) || ...
        ~strcmpi(actual,expected)
    error('ProjectPackage:RedirectedPath','Linked or redirected package paths are not allowed: %s',file);
end
if ~isfile(expected)
    error('ProjectPackage:MissingFile','Required package file is missing: %s',file);
end
% Resolve existing filesystem links as well as lexical '..' components.
realPath = WorkflowSupportInternal.LocalRuntime.realPath(expected);
if ~strcmpi(realPath,actual)
    error('ProjectPackage:RedirectedPath','Linked package files are not allowed: %s',file);
end
end
