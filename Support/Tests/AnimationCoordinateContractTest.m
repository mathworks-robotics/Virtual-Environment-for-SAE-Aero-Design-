classdef AnimationCoordinateContractTest < matlab.unittest.TestCase
    % Display-only wiring contract; does not run or modify aircraft dynamics.
    methods (TestClassSetup)
        function inspectMainModel(testCase)
            wasLoaded=bdIsLoaded('FlightSimualtion');
            load_system(fullfile(currentProject().RootFolder,'Simulation','FlightSimualtion.slx'));
            testCase.addTeardown(@()closeIfOpened(wasLoaded));
        end
    end
    methods (Test)
        function altitudeUpBecomesDown(testCase)
            [adapter,~,~]=ports;
            conversion=slResolve(get_param(adapter,'Gain'),adapter);
            testCase.verifyEqual(get_param(adapter,'Multiplication'),'Matrix(K*u)');
            testCase.verifyEqual(conversion*[12 12 12;7 7 7;0 35 1500], ...
                [12 12 12;7 7 7;0 -35 -1500],'AbsTol',1e-12);
        end
        function quaternionRemainsNED(testCase)
            [~,selector,viewer]=ports;
            testCase.verifyEqual(get_param(Simulink.ID.getFullName('FlightSimualtion:3026'), ...
                'InertialZDirection'),'Down');
            testCase.verifyEqual(get_param(Simulink.ID.getFullName('FlightSimualtion:3026'), ...
                'RotationFormat'),'Quaternion');
            testCase.verifyEqual(get_param(get_param(viewer.Inport(2),'Line'), ...
                'SrcPortHandle'),selector.Outport(2));
        end
        function conversionIsOnlyOnDisplayBranch(testCase)
            [adapter,selector,viewer]=ports;
            conversion=get_param(adapter,'PortHandles');
            testCase.verifyEqual(get_param(get_param(conversion.Inport(1),'Line'), ...
                'SrcPortHandle'),selector.Outport(1));
            testCase.verifyEqual(get_param(get_param(conversion.Outport(1),'Line'), ...
                'DstPortHandle'),viewer.Inport(1));
            testCase.verifyEqual(get_param(conversion.Outport(1),'DataLogging'),'off');
        end
    end
end
function [adapter,selector,viewer]=ports
scope=Simulink.ID.getFullName('FlightSimualtion:3023');
found=find_system(scope,'SearchDepth',1,'BlockType','Gain','Name','NEAltitude_to_NED');
assert(isscalar(found),'AnimationContract:MissingAdapter','Expected one display frame adapter.');
adapter=found{1};
selector=get_param(Simulink.ID.getFullName('FlightSimualtion:3025'),'PortHandles');
viewer=get_param(Simulink.ID.getFullName('FlightSimualtion:3026'),'PortHandles');
end
function closeIfOpened(wasLoaded)
if ~wasLoaded, close_system('FlightSimualtion',0); end
end
