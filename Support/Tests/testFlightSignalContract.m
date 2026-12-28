function tests=testFlightSignalContract
% Only synthetic unit fixtures; no model channels or submission flights added.
tests=functiontests(localfunctions);
end

function testNamesAndPhysicalMeaning(testCase)
contract=flightSignalContract;
verifyEqual(testCase,contract.Version,2);
row=contract.Signals.LegacyName=="q";
verifyEqual(testCase,contract.Signals.Name(row),"AttitudeQuaternion");
verifyTrue(testCase,contains(contract.Signals.Meaning(row),"not pitch rate"));
verifyEqual(testCase,legacyFlightSignalName("ACStates.AttitudeQuaternion(2)"),"ACStates.q(2)");
verifyEqual(testCase,legacyFlightSignalName("ACStates.AngularRateBody_radps(2)"),"ACStates.wb(2)");
end

function testCanonicalAndLegacyStatesAgree(testCase)
[modern,old]=fixture;
actual=extractFlightData(modern,0); expected=extractFlightData(old,0);
verifyEqual(testCase,actual,expected);
verifyEqual(testCase,actual.Yaw_deg,rad2deg(old.Euler_angles.Data(:,3)),'AbsTol',1e-12);
verifyFalse(testCase,ismember('ActualThrottle_pct',actual.Properties.VariableNames));
verifyEqual(testCase,actual.CommandThrottle_pct,ones(height(actual),1)*30);
end

function testConflictingAliasesAreRejected(testCase)
[modern,~]=fixture;
modern.Xe=timeseries(ones(11,3),(0:10)');
verifyError(testCase,@()legacyAircraftStates(modern),'FlightAnalysis:ConflictingSignals');
end

function testYawWrapResamplesWithoutFalseTurn(testCase)
[modern,~]=fixture;
modern.AttitudeEuler_rad=timeseries([zeros(2,2) deg2rad([179;-179])],[0;10]);
data=extractFlightData(modern,0);
verifyEqual(testCase,data.Yaw_deg(6),180,'AbsTol',1e-10);
verifyLessThan(testCase,max(abs(diff(data.Yaw_deg))),1);
end

function testGuardedAirspeedNotMappedAsTrueAirspeed(testCase)
[modern,~]=fixture;
output=Simulink.SimulationOutput;
output.ACStates=modern;
output.FlightParameters=struct('AirspeedGuarded_mps',timeseries(ones(11,1)*2,(0:10)'));
[logData,mapper,review]=prepareFlightLog(output);
verifyTrue(testCase,isfield(logData.Signals,'GuardedAirspeed'));
verifyFalse(testCase,isfield(logData.Signals,'TrueAirspeed'));
verifyTrue(testCase,any(mapper.MappedSignals=="GuardedAirspeed"));
verifyTrue(testCase,any(string({review.Signals.Name})=="ACStates.PositionNEAltitude_m"));
verifyEqual(testCase,seconds(logData.Signals.AttitudeEuler.Time),(0:10)');
end

function testDirectFigureCanUseHistoricalNativeYaw(testCase)
[modern,~]=fixture;
review=readPostFlightResults(modern);
review.FlightData.Yaw_deg=[];
figureHandle=plotPostFlightResults(review,Visible="off");
testCase.addTeardown(@()close(figureHandle));
axesHandles=findall(figureHandle,'Type','axes');
for ax=axesHandles'
    if startsWith(string(ax.Title.String),"Aircraft heading")
        curve=findall(ax,'Type','line');
        verifyEqual(testCase,numel(curve),1);
        verifyEqual(testCase,curve.XData(:),(0:10)');
        verifyEqual(testCase,curve.YData(:),rad2deg((0:10)'*0.01),'AbsTol',1e-12);
    end
end
end

function [modern,old]=fixture
t=(0:10)';
old=struct('Xe',timeseries([t zeros(11,2)],t), ...
    'Ve',timeseries([ones(11,1) zeros(11,2)],t), ...
    'Euler_angles',timeseries([zeros(11,2) t*0.01],t), ...
    'wb',timeseries(zeros(11,3),t),'Vb',timeseries(ones(11,3),t), ...
    'q',timeseries([ones(11,1) zeros(11,3)],t));
old.ControlCommands=struct('Aileron',timeseries(zeros(11,1),t), ...
    'Elevator',timeseries(zeros(11,1),t),'Rudder',timeseries(zeros(11,1),t), ...
    'Throttle',timeseries(ones(11,1)*30,t));
modern=old;
rows=flightSignalContract().Signals;
for k=1:height(rows)
    if rows.Bus(k)=="ACStates" && isfield(modern,rows.LegacyName(k))
        modern.(rows.Name(k))=modern.(rows.LegacyName(k));
        modern=rmfield(modern,rows.LegacyName(k));
    end
end
end
