function value = validationNumeric(data, path, shape)
%VALIDATIONNUMERIC Read finite real numeric evidence; never convert text to numbers.
% Missing/malformed values return NaN. Explicit [] means an empty collection.
arguments
    data (1,1) struct
    path {mustBeTextScalar}
    shape {mustBeMember(shape,["scalar","vector","matrix"])} = "scalar"
end
value = data;
for field = split(string(path),'.').'
    if ~isstruct(value) || ~isscalar(value) || ~isfield(value,field)
        value = NaN; return
    end
    value = value.(field);
end
valid = isnumeric(value) && isreal(value) && all(isfinite(value),'all');
if valid
    switch shape
        case "scalar", valid = isscalar(value);
        case "vector", valid = isvector(value) || isempty(value);
        case "matrix", valid = ismatrix(value);
    end
end
if valid, value = double(value); else, value = NaN; end
end
