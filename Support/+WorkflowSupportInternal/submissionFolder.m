function folder = submissionFolder(root,relative,create)
% Resolve an ordinary project folder, rejecting junctions and symbolic links.
arguments
    root (1,1) string
    relative (1,1) string
    create (1,1) logical = false
end
assert(~ismissing(relative) && ~startsWith(relative,["/","\"]) && ...
    ~contains(relative,":") && ~any(ismember(split(replace(relative,'\','/'),'/'),["",".",".."])), ...
    'Submission:InvalidPath','Use an explicit project-relative folder.');
folder=fullfile(root,relative);
canonical=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(folder)));
if ~strcmpi(canonical,folder)
    error('Submission:RedirectedPath','Submission folders must not be redirected: %s',relative);
end
parent=folder;
while ~isfolder(parent)
    if isfile(parent), error('Submission:InvalidFolder','Expected a folder: %s',parent); end
    parent=fileparts(parent);
    if strlength(parent)==0, error('Submission:InvalidFolder','Project folder is missing.'); end
end
physical=WorkflowSupportInternal.LocalRuntime.realPath(parent,'Submission:RedirectedPath');
if ~strcmpi(physical,parent)
    error('Submission:RedirectedPath','Submission folders must not use links: %s',relative);
end
if create && ~isfolder(folder), mkdir(folder); end
end
