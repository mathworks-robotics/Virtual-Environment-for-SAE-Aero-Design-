function fingerprint = configurationFingerprint(aircraft, competition, scope)
%CONFIGURATIONFINGERPRINT Stable, typed identity of setup-owned aircraft data.
% Team identity and environment-dependent initial pose do not affect identity.
% Numeric classes, dimensions, nonfinite values and table data are preserved.
arguments
    aircraft (1,1) struct
    competition (1,1) struct
    scope {mustBeTextScalar,mustBeMember(scope,["design","flight"])} = "flight"
end
% Normalize only the representation on a working copy. Legacy v1 values
% produce the identical hash; missing historical dynamics are not invented.
if isfield(aircraft,'mass') || isfield(aircraft,'simulation') || ...
        (isfield(aircraft,'initial') && isfield(aircraft.initial,'Actuators'))
    aircraft = aircraftParameterSchema(aircraft,"legacy");
end
names = ["geometry","initial","propulsionData","aeroData"];
if scope=="flight", names=[names,"actuatorInitial","contactParams","flightProtection","actuatorData"]; end
data = struct;
for name=names
    if isfield(aircraft,name), data.(name)=aircraft.(name); end
end
if isfield(data,'initial') && isstruct(data.initial)
    % These fields are assigned by Initialization from project/environment
    % settings. Keep all other initial fields, including Mass and Inertia.
    runtime = ["Heading","Roll","Pitch","Yaw","p","q","r","u","v","w", ...
        "Latitude","Longitude","Altitude_MSL","Altitude_AGL","CGInertial","Xe","Unreal"];
    data.initial=rmfield(data.initial,intersect(fieldnames(data.initial),cellstr(runtime)));
end
if isfield(competition,'Team'), competition=rmfield(competition,'Team'); end
if isfield(competition,'Name'), competition.Name=upper(strip(string(competition.Name))); end
if isfield(competition,'Class'), competition.Class=lower(strip(string(competition.Class))); end
digest=WorkflowSupportInternal.Sha256;
append("AircraftConfiguration-v1");
append(string(scope));
visit(data);
visit(competition);
fingerprint=lower(string(reshape(dec2hex(typecast(digest.digest(),'uint8'),2)',1,[])));

    function append(text)
        bytes=unicode2native(char(text),'UTF-8');
        digest.update(unicode2native(sprintf('%d:',numel(bytes)),'UTF-8'));
        if ~isempty(bytes), digest.update(bytes); end
    end
    function visit(value)
        append(string(class(value)));
        append(string(mat2str(size(value))));
        if isstruct(value)
            fields=sort(fieldnames(value));
            for item=1:numel(value)
                for k=1:numel(fields)
                    append(string(fields{k})); visit(value(item).(fields{k}));
                end
            end
        elseif istable(value) && ~istimetable(value)
            visit(value.Properties.VariableNames);
            visit(value.Properties.RowNames);
            visit(value.Properties.VariableUnits);
            for k=1:width(value), visit(value.(k)); end
        elseif iscell(value)
            for k=1:numel(value), visit(value{k}); end
        elseif isstring(value)
            for k=1:numel(value)
                if ismissing(value(k)), append("missing"); else, append("text"); append(value(k)); end
            end
        elseif ischar(value)
            append(string(reshape(value,1,[])));
        elseif isnumeric(value) || islogical(value)
            if issparse(value), value=full(value); end
            append(string(isreal(value)));
            bytes(real(value));
            if ~isreal(value), bytes(imag(value)); end
        else
            error('AircraftConfiguration:UnsupportedType', ...
                'Configuration contains unsupported type %s. Convert it to explicit data first.',class(value));
        end
        append("end-value");
    end
    function bytes(value)
        if islogical(value), value=uint8(value); end
        [~,~,endian]=computer;
        if endian=='B', value=swapbytes(value); end
        if ~isempty(value), digest.update(typecast(value(:),'uint8')); end
    end
end
