function file = writeFlightTextReport(review)
%WRITEFLIGHTTEXTREPORT Publish only the report; no MAT flight or submission.
% Existing identical text is reused. Different existing text is not overwritten.
arguments
    review (1,1) struct
end
assert(isfield(review,'ReviewSchemaVersion') && review.ReviewSchemaVersion==1, ...
    'PostFlight:InvalidReview','Use readPostFlightResults first.');
name=erase(flightCandidateFilename(string(review.Source.RunID)),'.mat');
root=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(submissionProjectRoot)));
folder=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(fullfile(root,'Results','Reports'))));
assert(startsWith(lower(folder),lower(root+filesep)), ...
    'PostFlight:OutsideProject','Reports must remain inside this project.');
if ~isfolder(folder), mkdir(folder); end
file=fullfile(folder,name+".txt");
if isfile(file)
    resolved=string(WorkflowSupportInternal.LocalRuntime.canonicalPath(char(file)));
    assert(startsWith(lower(resolved),lower(folder+filesep)), ...
        'PostFlight:OutsideProject','The report file is redirected outside its folder.');
    existing=strjoin(readlines(file,Encoding="UTF-8"),newline);
    if strip(existing)==strip(string(review.Report)), return; end
    file=fullfile(folder,name+"_"+erase(string(WorkflowSupportInternal.LocalRuntime.uuid),'-')+".txt");
end
temporary=string(tempname(folder))+".txt";
cleaner=onCleanup(@()removeTemporary(temporary));
writelines(review.Report,temporary,Encoding="UTF-8");
WorkflowSupportInternal.LocalRuntime.moveNew(temporary,file);
end

function removeTemporary(file)
if isfile(file), delete(file); end
end
