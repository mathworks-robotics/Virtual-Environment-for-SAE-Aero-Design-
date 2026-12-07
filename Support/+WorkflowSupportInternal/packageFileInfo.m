function entries = packageFileInfo(root, files)
% Hash the exact bytes copied; do not execute the packaged files.
files = files(:);
bytes = zeros(size(files));
hashes = strings(size(files));
for index=1:numel(files)
    file = WorkflowSupportInternal.packageRelativeFile(root,files(index));
    fid = fopen(fullfile(root,file),'rb');
    if fid<0, error('ProjectPackage:ReadFailed','Cannot read %s.',file); end
    closer = onCleanup(@() fclose(fid));
    digest = WorkflowSupportInternal.Sha256;
    while ~feof(fid)
        data = fread(fid,1024*1024,'*uint8');
        digest.update(data);
        bytes(index) = bytes(index)+numel(data);
    end
    hashes(index) = lower(string(reshape(dec2hex(typecast(digest.digest(),'uint8'),2)',1,[])));
    clear closer
end
entries = table(files,bytes,hashes,VariableNames={'Path','Bytes','SHA256'});
end
