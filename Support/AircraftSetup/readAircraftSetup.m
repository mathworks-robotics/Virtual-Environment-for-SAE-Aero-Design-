function [aircraft, competition, missing] = readAircraftSetup(values)
%READAIRCRAFTSETUP Read the current setup workspace without running any script.
% Explicit values avoid base-workspace dependencies in native/helper execution.
WorkflowSupportInternal.packageProjectRoot;
aircraft=struct;
missing=strings(0,1);
names=["geometry","initial","propulsionData","aeroData", ...
    "mass","simulation","actuatorData", ...
    "actuatorInitial","contactParams","flightProtection"];
for name=names
    if nargin>0 && isfield(values,name)
        aircraft.(name)=values.(name);
    elseif nargin==0 && evalin('base',sprintf('exist(''%s'',''var'')',name))
        aircraft.(name)=evalin('base',char(name));
    elseif ismember(name,names(1:4))
        missing(end+1,1)=name; %#ok<AGROW>
    end
end
% Existing validation APIs take a legacy-shaped working copy. The live base
% workspace keeps only the canonical structures; conflicting aliases fail.
aircraft=aircraftParameterSchema(aircraft,"legacy");
competition=struct;
if nargin>0
    if isfield(values,'competition'), competition=values.competition; end
elseif evalin('base','exist(''competition'',''var'')')
    competition=evalin('base','competition');
end
if ~isstruct(competition) || ~isscalar(competition) || isempty(fieldnames(competition))
    missing(end+1,1)="competition";
    competition=struct;
end
end
