function publishSubmissionAsset(source,relative,hash,replace,expected)
% Publish a byte-identical copy. Serialize writers and never silently replace.
root=WorkflowSupportInternal.packageProjectRoot;
paths=submissionAssetPaths;
assert(ismember(relative,paths.MissionFiles) || startsWith(relative,paths.ReportFolder+"/"));
packages=WorkflowSupportInternal.submissionFolder(root,paths.PackageFolder,true);
lock=fullfile(packages,'.asset-write-lock');
if ~WorkflowSupportInternal.LocalRuntime.createLock(lock)
    error('Submission:Busy','Another asset copy is active. Wait for it to finish.');
end
unlock=onCleanup(@()delete(lock));
folder=WorkflowSupportInternal.submissionFolder(root,string(fileparts(relative)),true);
target=fullfile(root,relative);
existing="";
if isfile(target), existing=submissionFileHash(relative); end
if strlength(existing)>0 && existing==hash
    return % Explicitly reselecting an identical file is read-only.
end
if strlength(existing)>0 && ~replace
    error('Submission:DestinationExists','A mission/report file already exists. Review it and confirm replacement.');
end
if existing~=expected
    error('Submission:AssetChanged','The destination changed after review. Refresh and select the file again.');
end
stage=string(tempname(packages))+".partial";
cleanup=onCleanup(@()removeStage(stage,packages));
copyfile(source,stage);
[~,copied]=WorkflowSupportInternal.submissionSourceFile(stage);
[~,current]=WorkflowSupportInternal.submissionSourceFile(source);
if copied~=hash || current~=hash
    error('Submission:SourceChanged','Source changed during copying. No mission/report copy was published.');
end
latest="";
if isfile(target), latest=submissionFileHash(relative); end
if latest~=existing, error('Submission:AssetChanged','Destination changed during copying. Retry after reviewing it.'); end
if strlength(existing)==0
    WorkflowSupportInternal.LocalRuntime.moveNew(stage,target);
else
    [ok,message]=movefile(stage,fullfile(folder,string(WorkflowSupportInternal.LocalRuntime.basename(char(target)))),'f');
    if ~ok, error('Submission:PublishFailed','Could not publish file: %s',message); end
end
end

function removeStage(file,parent)
if strcmpi(fileparts(file),parent) && isfile(file), delete(file); end
end
