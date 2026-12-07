function [info,preview] = importSubmissionMission(info,mission,file,options)
%IMPORTSUBMISSIONMISSION Explicitly copy a flight unchanged into a mission slot.
% Default is read-only. Confirm="copy" publishes; replacing requires Replace=true.
arguments
    info (1,1) struct
    mission (1,1) double {mustBeMember(mission,[1,2])}
    file (1,1) string
    options.Confirm (1,1) string {mustBeMember(options.Confirm,["preview","copy","cancel"])} = "preview"
    options.Replace (1,1) logical = false
    options.ExpectedSourceSHA256 (1,1) string = ""
    options.ExpectedDestinationSHA256 (1,1) string = ""
end
preview=struct;
if options.Confirm=="cancel", return; end
info=WorkflowSupportInternal.normalizeSubmissionInfo(info);
preview=inspectSubmissionMission(info,mission,file);
if options.Confirm=="preview", return; end
if strlength(options.ExpectedSourceSHA256)>0 && preview.SHA256~=options.ExpectedSourceSHA256
    error('Submission:SourceChanged','The candidate changed after review. Select it again.');
end
WorkflowSupportInternal.publishSubmissionAsset(preview.Source,preview.File,preview.SHA256, ...
    options.Replace,options.ExpectedDestinationSHA256);
% A legacy draft can contain arbitrary environment-folder selections. The
% first explicit mission choice replaces those references (never the files).
keep=ismember(string({info.Flights.File}),submissionAssetPaths().MissionFiles(3-mission));
info.Flights=[info.Flights(keep);struct('RunID',preview.RunID,'File',preview.File)];
info.Assets.(sprintf('Mission%02dSHA256',mission))=preview.SHA256;
info.Assets.(sprintf('Mission%02dSource',mission))=preview.SourceName;
end
