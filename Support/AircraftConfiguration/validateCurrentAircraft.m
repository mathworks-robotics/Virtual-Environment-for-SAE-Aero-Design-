function configuration = validateCurrentAircraft(workflow, options)
%VALIDATECURRENTAIRCRAFT Snapshot and validate values from the existing setup.
% Run Excel/DATCOM setup first. This does not run scripts or save any files.
% configuration = validateCurrentAircraft("Excel",SourceFiles="Example/Example_AircraftData.xlsx");
% saveAircraftConfiguration(configuration) asks before saving locally.
arguments
    workflow {mustBeTextScalar,mustBeMember(workflow,["Excel","DATCOM"])}
    options.SourceFiles {mustBeText} = strings(0,1)
end
[aircraft,competition,missing]=readAircraftSetup;
if ~isempty(missing)
    error('AircraftConfiguration:MissingSetup','Complete setup and class validation first. Missing: %s',strjoin(missing,', '));
end
configuration=createAircraftConfiguration(aircraft,competition,workflow,SourceFiles=options.SourceFiles);
configuration=validateAircraftConfiguration(configuration);
aircraftConfigurationSession('set',configuration);
end
