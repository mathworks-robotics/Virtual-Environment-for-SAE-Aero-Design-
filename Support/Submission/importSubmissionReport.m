function [info,preview] = importSubmissionReport(info,file,options)
%IMPORTSUBMISSIONREPORT Copy one correctly named PDF; never parse its contents.
arguments
    info (1,1) struct
    file (1,1) string
    options.Confirm (1,1) string {mustBeMember(options.Confirm,["preview","copy","cancel"])} = "preview"
    options.Replace (1,1) logical = false
    options.ExpectedSourceSHA256 (1,1) string = ""
    options.ExpectedDestinationSHA256 (1,1) string = ""
end
preview=struct;
if options.Confirm=="cancel", return; end
info=WorkflowSupportInternal.normalizeSubmissionInfo(info);
expected=submissionIdentityName(info)+".pdf";
[source,hash]=WorkflowSupportInternal.submissionSourceFile(file);
[~,name,extension]=fileparts(source);
if name+extension~=expected
    error('Submission:ReportFilename', ...
        'Incorrect engineering report filename: "%s". Expected "%s" (Competition_Class_TeamNumber_TeamName.pdf). Rename the file and select it again.', ...
        name+extension,expected);
end
paths=submissionAssetPaths;
relative=paths.ReportFolder+"/"+expected;
destinationHash="";
if isfile(fullfile(WorkflowSupportInternal.packageProjectRoot,relative)), destinationHash=submissionFileHash(relative); end
preview=struct('Source',source,'File',relative,'SHA256',hash,'DestinationSHA256',destinationHash);
if options.Confirm=="preview", return; end
if strlength(options.ExpectedSourceSHA256)>0 && hash~=options.ExpectedSourceSHA256
    error('Submission:SourceChanged','The PDF changed after review. Select it again.');
end
folder=WorkflowSupportInternal.submissionFolder(WorkflowSupportInternal.packageProjectRoot,paths.ReportFolder,true);
entries=dir(folder); entries=entries(~ismember({entries.name},{'.','..'}));
if any(string({entries.name})~=expected)
    error('Submission:ReportContents','Engineering Report must contain only %s. Move other files or folders out first.',expected);
end
WorkflowSupportInternal.publishSubmissionAsset(source,relative,hash,options.Replace,options.ExpectedDestinationSHA256);
info.Assets.ReportFile=relative;
info.Assets.ReportSHA256=hash;
end
