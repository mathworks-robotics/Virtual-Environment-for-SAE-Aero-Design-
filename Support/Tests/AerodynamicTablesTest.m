classdef AerodynamicTablesTest < matlab.unittest.TestCase
    % Numerical interface tests; no aircraft realism or competition evidence.
    properties (TestParameter)
        badAxis = struct('single',-15,'empty',[], ...
            'duplicate',[-15 0 0],'descending',[15 0 -15], ...
            'nan',[-15 NaN 15],'inf',[-15 0 Inf], ...
            'complex',[-15 0 15+1i],'matrix',[-15 0;5 15], ...
            'text',"-15:3:15")
        badTable = struct('nan',[1 NaN 3;4 5 6], ...
            'inf',[1 Inf 3;4 5 6],'complex',ones(2,3)+1i, ...
            'text',"ones(2,3)",'array',ones(2,3,2))
        badSize = struct('transposed',ones(3,2),'wrongRows',ones(3,3), ...
            'wrongColumns',ones(2,4),'column',ones(2,1))
    end
    methods (Test)
        function acceptsValidTablesWithoutMutation(testCase)
            data=fixture;
            original=data; names=evalin('base','who');
            testCase.verifyWarningFree(@()validateAerodynamicTables(data));
            testCase.verifyEqual(data,original);
            testCase.verifyEqual(evalin('base','who'),names);
        end
        function acceptsRowAndColumnAxes(testCase)
            data=fixture;
            data.rudderData.Beta=data.rudderData.Beta';
            data.elevatorData.ControlDeflections=data.elevatorData.ControlDeflections';
            testCase.verifyWarningFree(@()validateAerodynamicTables(data));
        end
        function rejectsInvalidAxes(testCase,badAxis)
            data=fixture; data.rudderData.Beta=badAxis;
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:InvalidAxis');
        end
        function rejectsInvalidDeflectionAxis(testCase)
            data=fixture; data.aileronData.ControlDeflections=[0 0];
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:InvalidAxis');
        end
        function rejectsInvalidCoefficients(testCase,badTable)
            data=fixture; data.rudderData.Cn=badTable;
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:InvalidTable');
        end
        function rejectsWrongTableShape(testCase,badSize)
            data=fixture; data.elevatorData.CL=badSize;
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:TableSize');
        end
        function rejectsMissingRequiredCoefficient(testCase)
            data=fixture; data.rudderData=rmfield(data.rudderData,'Cn');
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:MissingField');
        end
        function rejectsMissingGroup(testCase)
            data=rmfield(fixture,'aileronData');
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:MissingField');
        end
        function rejectsInvalidGroup(testCase)
            data=fixture; data.aileronData=[];
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:InvalidGroup');
        end
        function rejectsMissingAxis(testCase)
            data=fixture; data.rudderData=rmfield(data.rudderData,'Beta');
            testCase.verifyError(@()validateAerodynamicTables(data),'AerodynamicTables:MissingField');
        end
        function doesNotRequireUnusedElevatorCoefficients(testCase)
            data=fixture;
            data.elevatorData=rmfield(data.elevatorData,{'CY','Cl','Cn'});
            testCase.verifyWarningFree(@()validateAerodynamicTables(data));
        end
        function failsBeforeChangingSetupReceipt(testCase)
            data=fixture; data.rudderData.Beta=-15;
            previousSetup=aircraftSetupSession('get');
            previousConfiguration=aircraftConfigurationSession('get');
            testCase.verifyError(@()prepareAircraftSetup("DATCOM", ...
                "SETUP/setupData_DATCOM.mlx",struct('aeroData',data)), ...
                'AerodynamicTables:InvalidAxis');
            testCase.verifyEqual(aircraftSetupSession('get'),previousSetup);
            testCase.verifyEqual(aircraftConfigurationSession('get'),previousConfiguration);
        end
        function reportsOffendingFieldAndRecovery(testCase)
            data=fixture; data.rudderData.Beta=-15;
            message=errorMessage(data);
            testCase.verifySubstring(message,'aeroData.rudderData.Beta');
            testCase.verifySubstring(message,'at least two');
            testCase.verifySubstring(message,'minimum:step:maximum');
        end
    end
end

function data=fixture
values=reshape(1:6,2,3);
surface=struct('ControlDeflections',[-20;20],'Alpha',[-15;0;15], ...
    'Beta',0,'CL',values,'CD',values,'Cm',values,'CY',values,'Cl',values,'Cn',values);
data=struct('elevatorData',surface,'aileronData',surface,'rudderData',surface);
data.rudderData.Alpha=0; data.rudderData.Beta=[-15;0;15];
end

function message=errorMessage(data)
message="";
try
    validateAerodynamicTables(data);
catch exception
    message=string(exception.message);
end
end
