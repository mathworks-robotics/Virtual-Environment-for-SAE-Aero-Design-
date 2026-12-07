function values = rudderLookupData(aeroData, field)
%RUDDERLOOKUPDATA Supply three-dimensional rudder lookup parameters.
%   VALUES = RUDDERLOOKUPDATA(AERODATA, FIELD) returns a coefficient table
%   or Alpha breakpoints for the model's deflection/beta/alpha lookup.
%   A legacy single-alpha table is constant over the existing validated
%   alpha range. Its source values and recorded structure are not modified.
data=aeroData.rudderData;
multiAlpha=isfield(data,'Alpha') && numel(data.Alpha)>1;
if strcmp(field,'Alpha')
    if multiAlpha
        values=data.Alpha;
    else
        values=aeroData.validAlphaRange_deg(:);
        assert(numel(values)==2 && all(isfinite(values)) && values(2)>values(1), ...
            'RudderLookup:AlphaRange','Supply a finite increasing validAlphaRange_deg.');
    end
else
    values=data.(field);
    if ~multiAlpha
        assert(ismatrix(values),'RudderLookup:TableSize','Single-alpha rudder coefficients must be 2-D.');
        values=repmat(values,1,1,2);
    end
end
end
