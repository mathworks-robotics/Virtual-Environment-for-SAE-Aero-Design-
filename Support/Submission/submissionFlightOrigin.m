function text = submissionFlightOrigin(record)
%SUBMISSIONFLIGHTORIGIN Describe evidence origin without inferring it from a name.
arguments
    record (1,1) struct
end
text = "Origin not recorded";
if isfield(record,'IsSynthetic') && isequal(record.IsSynthetic,true)
    text = "Synthetic - not verified flight evidence";
end
if isfield(record,'DataOrigin')
    detail = string(record.DataOrigin);
    if isscalar(detail) && ~ismissing(detail) && strlength(strip(detail))>0
        if text=="Origin not recorded"
            text = detail;
        else
            text = text+": "+detail;
        end
    end
end
end
