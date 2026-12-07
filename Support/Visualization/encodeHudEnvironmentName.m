function bytes = encodeHudEnvironmentName(name)
%encodeHudEnvironmentName - Encode the resolved Environment name for HUD v3
%   BYTES = encodeHudEnvironmentName(NAME) returns a fixed 1-by-128 uint8
%   UTF-8 payload, padded with zero bytes. It does not select an environment.
arguments
    name {mustBeTextScalar}
end
text=string(name);
assert(~ismissing(text) && strlength(strtrim(text))>0, ...
    'FlightHUD:EnvironmentName','The active environment must have a name.');
data=unicode2native(char(text),'UTF-8');
assert(numel(data)<=128 && ~any(data==0), ...
    'FlightHUD:EnvironmentNameLength','The environment name must fit in 128 UTF-8 bytes and contain no null character.');
bytes=zeros(1,128,'uint8');
bytes(1:numel(data))=data;
end
