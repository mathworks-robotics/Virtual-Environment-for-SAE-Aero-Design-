classdef FlightHudPacketEncoder < matlab.System
    %FLIGHTHUDPACKETENCODER Read-only aircraft telemetry adapter for HUD v1.
    % All inputs are explicit. No base-workspace reads/writes or physics output.
    % Airspeed is the guarded model quantity; controls are PRE-actuator.
    properties (Nontunable)
        DisplaySampleTime (1,1) double {mustBePositive,mustBeFinite} = 0.02
        InitialPositionNED (1,3) double = [0 0 0]
        NEDToRunway (3,3) double = diag([1 1 -1])
        RunwayStart (1,3) double = [0 0 0]
        HeadingOffset (1,1) double = 0
        ExtendedMap (1,1) logical = false
    end
    properties (Access=private)
        Session = 1
        Sequence = 0
        Layout = struct
    end
    methods (Access=protected)
        function resetImpl(obj)
            % Lifecycle-owned identity, not a new flight-record identifier.
            obj.Session = max(obj.Session+1,floor(posixtime(datetime('now','TimeZone','UTC'))*1000));
            obj.Sequence = 0;
            obj.Layout = challenge2027Layout;
        end
        function [packet,mapPacket] = stepImpl(obj,time_s,airspeed,euler,throttle,elevator,aileron,rudder,positionUp,velocityNED)
            commands = struct('Throttle',double(throttle),'Elevator',double(elevator), ...
                'Aileron',double(aileron),'Rudder',double(rudder));
            packet = encodeFlightHudSample(double(time_s),obj.Session,obj.Sequence, ...
                double(airspeed),reshape(double(euler),1,3),commands);
            mapPacket = encodeFlightHudMap(packet(1:5),reshape(double(positionUp),1,3), ...
                reshape(double(euler),1,3),reshape(double(velocityNED),1,3), ...
                obj.InitialPositionNED,obj.NEDToRunway,obj.RunwayStart,obj.HeadingOffset,obj.Layout);
            if obj.ExtendedMap
                % v2 appends explicit existing Euler pitch and NED climb rate.
                mapPacket=[mapPacket rad2deg(double(euler(2))) -double(velocityNED(3))];
                mapPacket(1)=2;
            end
            obj.Sequence = obj.Sequence+1;
        end
        function validateInputsImpl(~,time_s,airspeed,euler,throttle,elevator,aileron,rudder,positionUp,velocityNED)
            validateattributes(time_s,{'double','single'},{'real','scalar','finite','nonnegative'});
            validateattributes(airspeed,{'double','single'},{'real','scalar'});
            validateattributes(euler,{'double','single'},{'real','vector','numel',3});
            validateattributes(throttle,{'double','single'},{'real','scalar'});
            validateattributes(elevator,{'double','single'},{'real','scalar'});
            validateattributes(aileron,{'double','single'},{'real','scalar'});
            validateattributes(rudder,{'double','single'},{'real','scalar'});
            validateattributes(positionUp,{'double','single'},{'real','vector','numel',3});
            validateattributes(velocityNED,{'double','single'},{'real','vector','numel',3});
        end
        function sampleTime = getSampleTimeImpl(obj)
            sampleTime = createSampleTime(obj,'Type','Discrete','SampleTime',obj.DisplaySampleTime);
        end
        function count = getNumInputsImpl(~), count = 9; end
        function count = getNumOutputsImpl(~), count = 2; end
        function [a,b] = getOutputSizeImpl(obj)
            a = [1 12]; b = [1 44+2*double(obj.ExtendedMap)];
        end
        function [a,b] = getOutputDataTypeImpl(~), a = 'double'; b = 'double'; end
        function [a,b] = isOutputComplexImpl(~), a = false; b = false; end
        function [a,b] = isOutputFixedSizeImpl(~), a = true; b = true; end
        function [a,b,c,d,e,f,g,h,i] = getInputNamesImpl(~)
            a='Time_s'; b='Airspeed_mps'; c='Euler_rad'; d='Throttle_pct';
            e='Elevator_deg'; f='Aileron_deg'; g='Rudder_deg';
            h='Position_up_m'; i='Velocity_NED_mps';
        end
        function [a,b] = getOutputNamesImpl(~), a = 'HudPacket'; b = 'MapPacket'; end
    end
    methods (Static, Access=protected)
        function mode = getSimulateUsingImpl, mode = 'Interpreted execution'; end
    end
end
