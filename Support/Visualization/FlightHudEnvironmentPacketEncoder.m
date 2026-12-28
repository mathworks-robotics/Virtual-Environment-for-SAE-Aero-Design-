classdef FlightHudEnvironmentPacketEncoder < FlightHudPacketEncoder
    % Environment-map v3/v4 adapter. Core airspeed metadata remains unchanged.
    % Wind and name arrive through the Environment bus; no workspace reads.
    properties (Nontunable)
        IncludeWindVector (1,1) logical = false
    end
    methods
        function obj=FlightHudEnvironmentPacketEncoder
            obj.ExtendedMap=true;
        end
    end
    methods (Access=protected)
        function [packet,mapPacket]=stepImpl(obj,time_s,airspeed,euler,throttle,elevator,aileron,rudder,positionUp,velocityNED,windSpeed,nameBytes,varargin)
            [packet,mapPacket]=stepImpl@FlightHudPacketEncoder(obj,time_s,airspeed,euler, ...
                throttle,elevator,aileron,rudder,positionUp,velocityNED);
            mapPacket=[mapPacket double(windSpeed) reshape(double(nameBytes),1,128)];
            mapPacket(1)=3;
            if obj.IncludeWindVector
                % Existing total wind is downwind, in body axes. Undo the
                % Earth-to-body DCM, then use the same map frame as position.
                windRunway=obj.NEDToRunway * double(varargin{2}).' * double(varargin{1}(:));
                mapPacket=[mapPacket reshape(windRunway,1,3)];
                mapPacket(1)=4;
            end
        end
        function validateInputsImpl(obj,time_s,airspeed,euler,throttle,elevator,aileron,rudder,positionUp,velocityNED,windSpeed,nameBytes,varargin)
            validateInputsImpl@FlightHudPacketEncoder(obj,time_s,airspeed,euler, ...
                throttle,elevator,aileron,rudder,positionUp,velocityNED);
            validateattributes(windSpeed,{'double','single'},{'real','scalar'});
            validateattributes(nameBytes,{'uint8'},{'vector','numel',128});
            if obj.IncludeWindVector
                validateattributes(varargin{1},{'double','single'},{'real','vector','numel',3});
                validateattributes(varargin{2},{'double','single'},{'real','size',[3 3]});
            end
        end
        function count=getNumInputsImpl(obj), count=11+2*double(obj.IncludeWindVector); end
        function [a,b]=getOutputSizeImpl(obj), a=[1 12]; b=[1 175+3*double(obj.IncludeWindVector)]; end
        function [a,b,c,d,e,f,g,h,i,j,k,l,m]=getInputNamesImpl(~)
            a='Time_s'; b='Airspeed_mps'; c='Euler_rad'; d='Throttle_pct';
            e='Elevator_deg'; f='Aileron_deg'; g='Rudder_deg';
            h='Position_up_m'; i='Velocity_NED_mps';
            j='WindSpeed_mps'; k='EnvironmentNameBytes';
            l='WindBody_mps'; m='DCM_EarthToBody';
        end
    end
end
