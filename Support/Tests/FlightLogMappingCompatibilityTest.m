classdef FlightLogMappingCompatibilityTest < matlab.unittest.TestCase
    % Viewer-boundary tests only: fixtures are not flight/submission evidence.
    properties (TestParameter)
        representation = struct('vector',"vector",'split',"split", ...
            'mixed',"mixed",'alias',"alias",'layout',"layout")
        conflict = struct('values',"values",'time',"time",'units',"units", ...
            'nan',"nan",'dimensions',"dimensions")
    end

    methods (Test)
        function enuPreservesNedAndNativePosition(testCase)
            original=recordFixture;
            [logData,mapper]=prepareFlightLog(original);
            ned=logData.Signals.LocalNED; enu=logData.Signals.LocalENU;
            testCase.verifyEqual(enu{:,:},[ned.Y,ned.X,-ned.Z],AbsTol=1e-12);
            testCase.verifyEqual(ned{:,:},[original.FlightData.North_m, ...
                original.FlightData.East_m,-original.FlightData.AltitudeAGL_m],AbsTol=1e-12);
            testCase.verifyEqual(enu.Time,ned.Time);
            testCase.verifyEqual(enu.Properties.VariableUnits,{'m','m','m'});
            testCase.verifyTrue(all(ismember(["LocalNED","LocalENU"],mapper.MappedSignals)));
            [~,errors]=checkSignal(mapper,logData);
            testCase.verifyEmpty(errors);
        end

        function unknownGroundDoesNotInventLocalHeight(testCase)
            original=recordFixture;
            data=original.FlightData;
            data.AltitudeAGL_m=[];
            [~,mapper]=prepareFlightLog(data);
            testCase.verifyFalse(any(ismember(["LocalNED","LocalENU"],mapper.MappedSignals)));
            testCase.verifyTrue(any(mapper.MappedSignals=="PositionMSL"));
        end

        function identicalNativeCopiesAreUsable(testCase,representation)
            original=recordFixture;
            native=nativeFixture;
            original.Signals=duplicateFixture(native,representation);
            [logData,mapper,review]=prepareFlightLog(original);
            testCase.verifyTrue(any(mapper.MappedSignals=="LocalNEDVel"));
            testCase.verifyEqual(logData.Signals.LocalNEDVel{:,:},native.Data,AbsTol=1e-12);
            testCase.verifyEqual(seconds(logData.Signals.LocalNEDVel.Time),native.Time_s,AbsTol=1e-12);
            testCase.verifyEqual(review.OriginalRecord,original);
            testCase.verifyEqual(review.Signals,original.Signals);
            testCase.verifyEqual(review.Analysis,original.Analysis);
        end

        function conflictingCopiesNeverFallBackToCanonical(testCase,conflict)
            original=recordFixture;
            native=nativeFixture;
            original.Signals=[native,changedCopy(native,conflict)];
            % Canonical velocity columns exist, but must not hide a conflict.
            [logData,mapper]=prepareFlightLog(original);
            testCase.verifyFalse(any(mapper.MappedSignals=="LocalNEDVel"));
            testCase.verifyTrue(any(startsWith(logData.UnavailableSignals.Signal,"LocalNEDVel")));
            testCase.verifyEqual(height(logData.Signals.LocalNED),height(original.FlightData));
        end

        function identicalUnitsConvertOnlyAfterAgreement(testCase)
            original=recordFixture;
            native=nativeFixture;
            native.Name="ACStates.AttitudeEuler_rad";
            native.Units="deg";
            original.Signals=[native,native];
            [logData,~]=prepareFlightLog(original);
            testCase.verifyEqual(logData.Signals.AttitudeEuler{:,:},deg2rad(native.Data),AbsTol=1e-12);
            testCase.verifyEqual(seconds(logData.Signals.AttitudeEuler.Time),native.Time_s,AbsTol=1e-12);
        end

        function duplicatedNamedControlComponentsAreUsable(testCase)
            original=recordFixture;
            native=nativeFixture;
            native.Name="ACStates.ControlCommands.Aileron(1)";
            native.Data=native.Data(:,1); native.Units="deg";
            original.Signals=[native,native,native];
            [logData,mapper]=prepareFlightLog(original);
            testCase.verifyTrue(any(mapper.MappedSignals=="CommandControls"));
            testCase.verifyEqual(logData.Signals.CommandControls.Aileron,native.Data,AbsTol=1e-12);
            testCase.verifyEqual(seconds(logData.Signals.CommandControls.Time),native.Time_s,AbsTol=1e-12);
        end

        function preparationHasNoWorkspaceOrRegistryEffects(testCase)
            original=recordFixture;
            native=nativeFixture;
            original.Signals=[native,native];
            names=evalin('base','who'); registry=listFlightRuns;
            prepareFlightLog(original);
            testCase.verifyEqual(evalin('base','who'),names);
            testCase.verifyEqual(listFlightRuns,registry);
        end
    end
end

function native=nativeFixture
% Deliberately different rate/time origin from canonical telemetry.
time=(0.15:0.2:9.95)';
native=struct('Name',"ACStates.VelocityNED_mps",'Time_s',time, ...
    'Data',[time+1,2*time+3,-time-2],'Units',"m/s");
end

function signals=duplicateFixture(native,representation)
signals=[native,native,native];
switch representation
    case "split"
        signals=repmat(native,1,6);
        for index=1:6
            component=mod(index-1,3)+1;
            signals(index).Name=native.Name+"("+component+")";
            signals(index).Data=native.Data(:,component);
        end
    case "mixed"
        signals=repmat(native,1,4);
        for component=1:3
            signals(component+1).Name=native.Name+"("+component+")";
            signals(component+1).Data=native.Data(:,component);
        end
    case "alias"
        signals(2).Name="ACStates.Ve";
    case "layout"
        signals(2).Data=reshape(native.Data',3,1,[]);
end
end

function changed=changedCopy(native,conflict)
changed=native;
switch conflict
    case "values"
        changed.Data(3,2)=changed.Data(3,2)+1;
    case "time"
        changed.Time_s=changed.Time_s+0.01;
    case "units"
        changed.Units=""; % Even unspecified versus explicit is not exact agreement.
    case "nan"
        changed.Data(3,2)=NaN;
    case "dimensions"
        changed.Data=changed.Data(:,1);
end
end

function original=recordFixture
time=(0:0.1:10)'; north=2*time; east=3*time;
altitude=zeros(size(time)); altitude(time>=2 & time<6)=2;
speed=ones(size(time))*2; speed(time>=8)=0;
data=table(time,north,east,altitude,altitude,speed,'VariableNames', ...
    {'Time_s','North_m','East_m','AltitudeMSL_m','AltitudeAGL_m','GroundSpeed_mps'});
data.VelocityEarthX_mps=speed;
data.VelocityEarthY_mps=zeros(size(time)); data.VelocityEarthZ_mps=zeros(size(time));
settings=defaultFlightAnalysisOptions;
settings.GroundElevation_m=0;
settings.Runway=struct('Enabled',true,'OriginNorth_m',0,'OriginEast_m',0, ...
    'Heading_deg',0,'Length_m',100,'HalfWidth_m',5);
snapshot=struct('RunID',"Run_ViewerUnitTest",'AnalysisOptions',settings, ...
    'Aircraft',struct,'Competition',struct, ...
    'Environment',struct('Name',"Unit test",'Multiplier',1, ...
    'Location',struct('Elevation_MSL_m',0)));
original=buildFlightRecord(data,snapshot,struct('Status',"Completed"));
end
