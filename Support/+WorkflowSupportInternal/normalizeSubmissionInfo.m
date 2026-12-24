function info = normalizeSubmissionInfo(info)
% Validate data shape only; a draft is permitted to have incomplete fields.
if ~isstruct(info) || ~isscalar(info) || ~isfield(info,'SchemaVersion') || ...
        ~any(arrayfun(@(v)isequal(info.SchemaVersion,v),1:4))
    error('Submission:UnsupportedSchema','Expected submission metadata SchemaVersion 1, 2, 3 or 4.');
end
required = {'Team','Competition','Configuration','Flights','SavedUTC'};
if info.SchemaVersion==1
    assertKnownFields(info,[{'SchemaVersion'},required],"submission");
    info.SchemaVersion=2;
    info.AircraftSetup=aircraftSetupReference;
end
required=[required,{'AircraftSetup'}];
if ~all(isfield(info,required))
    error('Submission:InvalidMetadata','Submission metadata is missing required sections.');
end
if info.SchemaVersion<4
    assertKnownFields(info,[{'SchemaVersion'},required],"submission");
    info.Assets=newSubmissionAssets;
else
    assertKnownFields(info,[{'SchemaVersion'},required,{'Assets'}],"submission");
    if ~isfield(info,'Assets'), error('Submission:InvalidMetadata','Submission asset receipts are missing.'); end
end
assertKnownFields(info.Team,{'Name','University','Country','Number'},"Team");
% Country is no longer collected. Older drafts still open; the value is dropped.
if isfield(info.Team,'Country'), info.Team=rmfield(info.Team,'Country'); end
if info.SchemaVersion==2
    assertKnownFields(info.Competition,{'Name','Class','Year'},"Competition");
    % Event cannot be inferred from selected flight environments (which may differ).
    info.Competition.Event="";
    info.SchemaVersion=3;
end
assertKnownFields(info.Competition,{'Name','Class','Year','Event'},"Competition");
assertKnownFields(info.Configuration,{'File','ID'},"Configuration");
assertKnownFields(info.AircraftSetup,{'Workflow','File','InputFiles','ModelFile','Subsystem'},"AircraftSetup");
assetFields=fieldnames(newSubmissionAssets);
assertKnownFields(info.Assets,assetFields,"Assets");
if ~isscalar(info.Assets) || ~all(isfield(info.Assets,assetFields))
    error('Submission:InvalidMetadata','Submission asset receipts are incomplete.');
end
for k=1:numel(assetFields)
    field=assetFields{k};
    info.Assets.(field)=scalarText(info.Assets.(field),"Assets."+field);
end
info.SchemaVersion=4;
groups = {"Team",["Name","University","Number"]; ...
    "Competition",["Name","Class","Event"]; "Configuration",["File","ID"]; ...
    "AircraftSetup",["Workflow","File","ModelFile","Subsystem"]};
for k=1:size(groups,1)
    group = groups{k,1};
    if ~isstruct(info.(group)) || ~isscalar(info.(group))
        error('Submission:InvalidMetadata','%s must be a scalar structure.',group);
    end
    for field = groups{k,2}
        if ~isfield(info.(group),field)
            error('Submission:InvalidMetadata','%s.%s is missing.',group,field);
        end
        info.(group).(field) = scalarText(info.(group).(field),group+"."+field);
    end
end
if ~isfield(info.AircraftSetup,'InputFiles') || ...
        ~(isstring(info.AircraftSetup.InputFiles) || iscellstr(info.AircraftSetup.InputFiles) || ...
        ischar(info.AircraftSetup.InputFiles) && isrow(info.AircraftSetup.InputFiles) || ...
        isempty(info.AircraftSetup.InputFiles))
    error('Submission:InvalidMetadata','AircraftSetup.InputFiles must be text paths.');
end
info.AircraftSetup.InputFiles=string(info.AircraftSetup.InputFiles);
info.AircraftSetup.InputFiles=info.AircraftSetup.InputFiles(:);
for k=1:numel(info.AircraftSetup.InputFiles)
    info.AircraftSetup.InputFiles(k)=scalarText(info.AircraftSetup.InputFiles(k),"AircraftSetup.InputFiles");
end
if ~isfield(info.Competition,'Year') || ~isnumeric(info.Competition.Year) || ...
        ~isscalar(info.Competition.Year) || ~isreal(info.Competition.Year) || ...
        ~isfinite(info.Competition.Year) || fix(info.Competition.Year)~=info.Competition.Year
    error('Submission:InvalidMetadata','Competition.Year must be an integer year.');
end
info.Competition.Name = upper(info.Competition.Name);
info.SavedUTC = scalarText(info.SavedUTC,"SavedUTC");
if isempty(info.Flights)
    info.Flights = struct('RunID',{},'File',{});
elseif ~isstruct(info.Flights) || ~all(isfield(info.Flights,{'RunID','File'}))
    error('Submission:InvalidMetadata','Flights must contain RunID and File references.');
else
    assertKnownFields(info.Flights,{'RunID','File'},"Flights");
    info.Flights = info.Flights(:);
    for k=1:numel(info.Flights)
        info.Flights(k).RunID = scalarText(info.Flights(k).RunID,"Flights.RunID");
        info.Flights(k).File = scalarText(info.Flights(k).File,"Flights.File");
    end
end
end

function assertKnownFields(value,allowed,name)
if ~isstruct(value) || ~all(ismember(fieldnames(value),allowed))
    error('Submission:InvalidMetadata','%s contains unsupported fields or data.',name);
end
end

function value = scalarText(value,name)
if ~(isstring(value) && isscalar(value) || ischar(value) && (isrow(value) || isempty(value)))
    error('Submission:InvalidMetadata','%s must be scalar text.',name);
end
value = strip(string(value));
if ismissing(value) || contains(value,char(0))
    error('Submission:InvalidMetadata','%s contains invalid text.',name);
end
end
