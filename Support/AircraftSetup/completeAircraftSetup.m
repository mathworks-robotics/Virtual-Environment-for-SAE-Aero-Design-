function [geometry,mass,initial,aeroData,propulsionData,actuatorData,simulation,competition] = completeAircraftSetup(workflow,setupFile,geometry,initial,aeroData,propulsionData,actuatorData,sourceFiles)
%completeAircraftSetup - Prepare the eight student workflow structures
%   Compatibility adapter for legacy setup scripts. Current student scripts
%   pass one explicit aircraft structure to prepareAircraftSetup instead.
%   [...] = completeAircraftSetup(WORKFLOW,setupFile,GEOMETRY,INITIAL,aeroData,propulsionData,actuatorData,sourceFiles)
%   records the explicitly named setup, without opening validation, and returns
%   the canonical parameter structures. No caller workspace is modified.
%
%   See also prepareAircraftSetup, aircraftWorkspaceValues

aircraft=struct('geometry',geometry,'initial',initial, ...
    'propulsionData',propulsionData,'aeroData',aeroData,'actuatorData',actuatorData);
[aircraft,competition]=prepareAircraftSetup(workflow,setupFile,aircraft, ...
    SourceFiles=sourceFiles,OpenValidation=false);
[geometry,mass,initial,aeroData,propulsionData,actuatorData,simulation]= ...
    aircraftWorkspaceValues(aircraft);
end
