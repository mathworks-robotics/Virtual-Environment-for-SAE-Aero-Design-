function value = parseValidationNumericInput(text)
%PARSEVALIDATIONNUMERICINPUT Parse numbers/JSON arrays without executing code.
arguments
    text {mustBeTextScalar}
end
if strlength(strip(string(text)))==0 || strip(string(text))=="null"
    value=NaN; return
end
try
    value=jsondecode(char(text));
catch
    value=NaN; return
end
if ~isnumeric(value) || ~isreal(value) || ~ismatrix(value) || ~all(isfinite(value),'all')
    value=NaN;
end
end
