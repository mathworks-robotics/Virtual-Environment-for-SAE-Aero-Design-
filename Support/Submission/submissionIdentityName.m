function name = submissionIdentityName(info)
%SUBMISSIONIDENTITYNAME Portable Event_Class_TeamNumber_TeamName filename stem.
arguments
    info (1,1) struct
end
info=WorkflowSupportInternal.normalizeSubmissionInfo(info);
if info.Competition.Name~="SAE AERO DESIGN" || ~ismember(info.Competition.Event,["East","West"])
    error('Submission:EventRequired','Select SAE Aero Design East or SAE Aero Design West.');
end
if ~ismember(info.Competition.Class,["Regular","Advanced","Micro"])
    error('Submission:ClassRequired','Select Regular, Advanced or Micro.');
end
name=join([info.Competition.Event,info.Competition.Class, ...
    filenameToken(info.Team.Number,"team number",16),filenameToken(info.Team.Name,"team name",64)],"_");
end

function token=filenameToken(value,label,maxLength)
token=regexprep(value,'[^A-Za-z0-9-]','');
if isempty(regexp(token,'[A-Za-z0-9]','once'))
    error('Submission:InvalidPackageIdentity','The %s must contain an ASCII letter or digit.',label);
end
if strlength(token)>maxLength, token=extractBefore(token,maxLength+1); end
end
