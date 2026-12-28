function file = postFlightSourceFile(file)
% Relative import paths are project-relative, independent of the current folder.
file=string(file);
if ~WorkflowSupportInternal.LocalRuntime.isAbsolute(file)
    file=fullfile(submissionProjectRoot,file);
end
file=WorkflowSupportInternal.LocalRuntime.canonicalPath(file);
end
