function [logData,mapper,metadata] = loadFlightLog(file)
%LOADFLIGHTLOG Read and validate a trusted exportFlightLog MAT file.
% No base-workspace assignments, app launch, resampling or reanalysis.
% Relative filenames resolve from the open project root, not the current folder.
arguments
    file (1,1) string
end
file=postFlightSourceFile(file);
assert(isfile(file),'FlightLog:FileNotFound','Analyzer file not found: %s',file);
assert(exist('flightLogSignalMapping','file')~=0,'FlightLog:ToolboxUnavailable', ...
    'UAV Toolbox is required to load the analyzer mapping.');
variables=string({whos('-file',file).name});
required=["saeFlightLog","saeFlightMapping","flightLogExport"];
assert(all(ismember(required,variables)),'FlightLog:InvalidExport', ...
    'Select a file created by exportFlightLog. Native app sessions use Open Session in the app.');
data=load(file,required{:});
logData=data.saeFlightLog; mapper=data.saeFlightMapping; metadata=data.flightLogExport;
assert(isstruct(metadata) && isscalar(metadata) && ...
    isfield(metadata,'ExportSchemaVersion') && isequal(metadata.ExportSchemaVersion,1), ...
    'FlightLog:InvalidExport','Unsupported analyzer export version.');
assert(isstruct(logData) && isscalar(logData) && ...
    all(isfield(logData,{'FlightLogSchemaVersion','RunID','Signals'})) && ...
    isequal(logData.FlightLogSchemaVersion,1) && ...
    isstruct(logData.Signals) && isscalar(logData.Signals) && ...
    isa(mapper,'flightLogSignalMapping') && isscalar(mapper), ...
    'FlightLog:InvalidExport','The saved log or mapping is not valid.');
assert(~isempty(fieldnames(logData.Signals)),'FlightLog:InvalidExport','No mapped signals were saved.');
for name=string(fieldnames(logData.Signals))'
    samples=logData.Signals.(name);
    assert(istimetable(samples) && height(samples)>=2 && isduration(samples.Properties.RowTimes), ...
        'FlightLog:InvalidExport','Signal %s must be a timetable with duration timestamps.',name);
    time=seconds(samples.Properties.RowTimes); values=samples{:,:};
    assert(all(isfinite(time)) && all(diff(time)>0) && isnumeric(values) && ...
        isreal(values) && all(isfinite(values),'all'), ...
        'FlightLog:InvalidExport','Signal %s has invalid times or values.',name);
end
mappingErrors=[];
evalc('[~,mappingErrors]=checkSignal(mapper,logData);');
assert(isempty(mappingErrors),'FlightLog:MappingFailed','The saved signal mapping failed validation.');
end
