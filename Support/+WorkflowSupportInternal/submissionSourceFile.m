function [file,hash] = submissionSourceFile(file)
% Resolve an explicitly chosen ordinary local file; never execute its content.
file=string(file);
if ~isscalar(file) || ismissing(file) || strlength(file)==0
    error('Submission:MissingSource','Select an existing saved file.');
end
if ~WorkflowSupportInternal.LocalRuntime.isAbsolute(char(file))
    file=fullfile(WorkflowSupportInternal.packageProjectRoot,file);
end
file=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(file)));
if ~isfile(file), error('Submission:MissingSource','Selected file does not exist: %s',file); end
physical=WorkflowSupportInternal.LocalRuntime.realPath(file,'Submission:RedirectedPath');
if ~strcmpi(physical,file), error('Submission:RedirectedPath','Select the original file, not a filesystem link.'); end
if nargout<2, return; end
fid=fopen(file,'rb');
if fid<0, error('Submission:ReadFailed','Cannot read the selected file: %s',file); end
closer=onCleanup(@()fclose(fid));
digest=WorkflowSupportInternal.Sha256;
while ~feof(fid), digest.update(fread(fid,1024*1024,'*uint8')); end
hash=lower(string(reshape(dec2hex(typecast(digest.digest(),'uint8'),2).',1,[])));
end
