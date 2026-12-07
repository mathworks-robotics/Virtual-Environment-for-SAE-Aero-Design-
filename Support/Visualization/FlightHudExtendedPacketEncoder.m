classdef FlightHudExtendedPacketEncoder < FlightHudPacketEncoder
    % Versioned display adapter; preserves the original saved model adapter.
    methods
        function obj=FlightHudExtendedPacketEncoder
            obj.ExtendedMap=true;
        end
    end
end
