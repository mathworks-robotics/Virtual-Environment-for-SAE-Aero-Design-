function file = submissionRelativePath(file)
%SUBMISSIONRELATIVEPATH Convert a file chooser selection to a safe reference.
arguments
    file {mustBeTextScalar}
end
root = WorkflowSupportInternal.packageProjectRoot;
file = replace(string(file),'\','/');
prefix = replace(root,'\','/')+"/";
if startsWith(file,prefix,'IgnoreCase',ispc)
    file = extractAfter(file,strlength(prefix));
end
file = WorkflowSupportInternal.packageRelativeFile(root,file);
end
